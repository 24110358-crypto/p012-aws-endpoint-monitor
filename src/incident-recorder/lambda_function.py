import json
import os
from datetime import datetime

import boto3
from boto3.dynamodb.conditions import Key
from botocore.exceptions import ClientError

TABLE_NAME = os.environ.get("TABLE_NAME", "p012-epmon-incident-history")
table = boto3.resource("dynamodb").Table(TABLE_NAME)

def get_type(alarm_name):
    if "high-latency" in alarm_name:
        return "SLOW"
    if "checker-errors" in alarm_name:
        return "CHECKER_ERROR"
    return "DOWN"

def parse_alarm(message):
    dims = {}
    for d in message.get("Trigger", {}).get("Dimensions", []):
        dims[d["name"]] = d["value"]

    region = message["AlarmArn"].split(":")[3]

    time = datetime.strptime(message["StateChangeTime"], "%Y-%m-%dT%H:%M:%S.%f%z")

    return {
        "alarmName": message["AlarmName"],
        "state": message["NewStateValue"],
        "time": time.strftime("%Y-%m-%dT%H:%M:%S+00:00"),
        # alarm checker-errors không có Endpoint
        "endpoint": dims.get("Endpoint") or dims.get("FunctionName", "unknown"),
        "checkerRegion": dims.get("CheckerRegion", region),
        "type": get_type(message["AlarmName"]),
        "reason": message.get("NewStateReason", "")[:500],
    }

def open_incident(info):
    try:
        table.put_item(
            Item={
                "endpoint": info["endpoint"],
                "startedAt": info["time"],
                "alarmName": info["alarmName"],
                "checkerRegion": info["checkerRegion"],
                "type": info["type"],
                "status": "OPEN",
                "reason": info["reason"],
            },
            ConditionExpression="attribute_not_exists(startedAt)",
        )
    except ClientError as e:
        if e.response["Error"]["Code"] == "ConditionalCheckFailedException":
            return {"action": "duplicate", "alarm": info["alarmName"]}
        raise
    return {"action": "opened", "endpoint": info["endpoint"], "startedAt": info["time"]}

def close_incident(info):
    items = table.query(
        KeyConditionExpression=Key("endpoint").eq(info["endpoint"]),
        ScanIndexForward=False,  
        Limit=20,
    )["Items"]

    for item in items:
        if item["status"] == "OPEN" and item["alarmName"] == info["alarmName"]:
            start = datetime.fromisoformat(item["startedAt"])
            end = datetime.fromisoformat(info["time"])
            duration = int((end - start).total_seconds())
            table.update_item(
                Key={"endpoint": item["endpoint"], "startedAt": item["startedAt"]},
                UpdateExpression="SET #s = :s, endedAt = :e, durationSec = :d",
                ExpressionAttributeNames={"#s": "status"}, 
                ExpressionAttributeValues={":s": "CLOSED", ":e": info["time"], ":d": duration},
            )
            return {"action": "closed", "endpoint": item["endpoint"], "durationSec": duration}

    return {"action": "ignored", "alarm": info["alarmName"]}

def lambda_handler(event, context):
    results = []
    for record in event["Records"]:
        message = json.loads(record["Sns"]["Message"])
        info = parse_alarm(message)

        if info["state"] == "ALARM":
            results.append(open_incident(info))
        elif info["state"] == "OK":
            results.append(close_incident(info))
        else:
            results.append({"action": "ignored", "state": info["state"]})

    print(json.dumps(results))
    return results
