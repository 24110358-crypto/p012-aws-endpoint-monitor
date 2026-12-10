"""p012 incident-recorder: nhận thông báo CloudWatch Alarm qua SNS (từ cả us-east-1 và us-west-2),
ghi lịch sử sự cố vào DynamoDB.

  ALARM -> mở sự cố mới   (status = OPEN)
  OK    -> đóng sự cố đang mở cùng alarm, tính durationSec (status = CLOSED)

Bảng DynamoDB (biến TABLE_NAME): PK endpoint (S), SK startedAt (S, ISO-8601 UTC).
"""
import json
import os
from datetime import datetime, timezone

import boto3
from boto3.dynamodb.conditions import Key

TABLE_NAME = os.environ.get("TABLE_NAME", "p012-epmon-incident-history")
table = boto3.resource("dynamodb").Table(TABLE_NAME)

# CloudWatch ghi Region dạng tên đầy đủ trong message SNS
REGION_NAMES = {"US East (N. Virginia)": "us-east-1", "US West (Oregon)": "us-west-2"}


def _iso(ts):
    """'2026-12-10T10:00:00.000+0000' -> datetime (UTC)."""
    for fmt in ("%Y-%m-%dT%H:%M:%S.%f%z", "%Y-%m-%dT%H:%M:%S%z"):
        try:
            return datetime.strptime(ts, fmt).astimezone(timezone.utc)
        except (TypeError, ValueError):
            pass
    return datetime.now(timezone.utc)


def parse_alarm(message):
    """Trích thông tin cần thiết từ message JSON của CloudWatch Alarm."""
    dims = {d.get("name") or d.get("Name"): d.get("value") or d.get("Value")
            for d in message.get("Trigger", {}).get("Dimensions", [])}
    arn_region = message.get("AlarmArn", "::::").split(":")[3] if message.get("AlarmArn") else None
    name = message.get("AlarmName", "unknown")
    if "-slow-" in name:
        kind = "SLOW"
    elif "-lambda-errors-" in name:
        kind = "CHECKER_ERROR"
    else:
        kind = "DOWN"
    return {
        "alarmName": name,
        "state": message.get("NewStateValue"),
        "time": _iso(message.get("StateChangeTime")),
        "endpoint": dims.get("Endpoint") or dims.get("FunctionName") or "unknown",
        "checkerRegion": dims.get("CheckerRegion") or arn_region
                         or REGION_NAMES.get(message.get("Region"), message.get("Region")),
        "type": kind,
        "reason": message.get("NewStateReason", "")[:500],
    }


def open_incident(info):
    started = info["time"].isoformat(timespec="seconds")
    table.put_item(Item={
        "endpoint": info["endpoint"],
        "startedAt": started,
        "alarmName": info["alarmName"],
        "checkerRegion": info["checkerRegion"],
        "type": info["type"],
        "status": "OPEN",
        "reason": info["reason"],
    })
    return {"action": "opened", "endpoint": info["endpoint"], "startedAt": started}


def close_incident(info):
    resp = table.query(KeyConditionExpression=Key("endpoint").eq(info["endpoint"]),
                       ScanIndexForward=False, Limit=50)
    for item in resp.get("Items", []):
        if item.get("status") == "OPEN" and item.get("alarmName") == info["alarmName"]:
            started = datetime.fromisoformat(item["startedAt"])
            duration = max(0, int((info["time"] - started).total_seconds()))
            table.update_item(
                Key={"endpoint": item["endpoint"], "startedAt": item["startedAt"]},
                UpdateExpression="SET #s = :c, endedAt = :e, durationSec = :d",
                ExpressionAttributeNames={"#s": "status"},
                ExpressionAttributeValues={":c": "CLOSED",
                                           ":e": info["time"].isoformat(timespec="seconds"),
                                           ":d": duration},
            )
            return {"action": "closed", "endpoint": item["endpoint"], "durationSec": duration}
    # OK lần đầu (INSUFFICIENT_DATA -> OK) không có sự cố đang mở: bỏ qua
    return {"action": "ignored", "reason": "no open incident", "alarm": info["alarmName"]}


def lambda_handler(event, context):
    results = []
    for record in event.get("Records", []):
        try:
            message = json.loads(record["Sns"]["Message"])
        except (KeyError, json.JSONDecodeError):
            print(json.dumps({"skip": "message không phải JSON của CloudWatch Alarm"}))
            continue
        info = parse_alarm(message)
        if info["state"] == "ALARM":
            results.append(open_incident(info))
        elif info["state"] == "OK":
            results.append(close_incident(info))
        else:
            results.append({"action": "ignored", "state": info["state"]})
    print(json.dumps(results, default=str))
    return results
