"""p012 status-updater: đọc CloudWatch của 2 Region + DynamoDB, sinh status.json lên S3.

Biến môi trường:
  BUCKET_NAME     bucket Status Page
  TABLE_NAME      bảng lịch sử sự cố
  SSM_PARAM       parameter cấu hình endpoint (đọc ở Region đang chạy)
  REGIONS         danh sách Region checker, mặc định "us-east-1,us-west-2"
  LOOKBACK_MIN    số phút nhìn lại để lấy giá trị mới nhất (mặc định 15)

Suy luận trạng thái mỗi endpoint:
  mọi Region Up, độ trễ <= ngưỡng   -> operational
  mọi Region Up, có Region quá ngưỡng -> degraded
  một phần Region Down              -> partial_outage
  mọi Region (có dữ liệu) Down      -> major_outage
  không Region nào có dữ liệu       -> unknown
"""
import json
import os
from datetime import datetime, timedelta, timezone
from decimal import Decimal

import boto3
from boto3.dynamodb.conditions import Key

NAMESPACE = os.environ.get("METRIC_NAMESPACE", "P012/EndpointMonitor")
BUCKET_NAME = os.environ.get("BUCKET_NAME", "")
TABLE_NAME = os.environ.get("TABLE_NAME", "p012-epmon-incident-history")
SSM_PARAM = os.environ.get("SSM_PARAM", "/p012/epmon/endpoints-config")
REGIONS = [r.strip() for r in os.environ.get("REGIONS", "us-east-1,us-west-2").split(",") if r.strip()]
LOOKBACK_MIN = int(os.environ.get("LOOKBACK_MIN", "15"))

SEVERITY = ["operational", "degraded", "unknown", "partial_outage", "major_outage"]


def region_status(up, latency, threshold):
    if up is None:
        return "no_data"
    if up < 1:
        return "down"
    if latency is not None and latency > threshold:
        return "slow"
    return "up"


def overall_endpoint_status(region_states):
    """region_states: list các giá trị 'up' | 'slow' | 'down' | 'no_data'."""
    known = [s for s in region_states if s != "no_data"]
    if not known:
        return "unknown"
    downs = sum(1 for s in known if s == "down")
    if downs == len(known) and downs == len(region_states):
        return "major_outage"
    if downs:
        return "partial_outage"
    if any(s == "slow" for s in known):
        return "degraded"
    if len(known) < len(region_states):
        return "partial_outage"   # một Region mất dữ liệu (checker hỏng) -> cảnh báo nhẹ
    return "operational"


def load_endpoints():
    value = boto3.client("ssm").get_parameter(Name=SSM_PARAM)["Parameter"]["Value"]
    return json.loads(value)["endpoints"]


def latest_metrics(region, endpoints):
    """Trả về {endpoint_name: {"up": float|None, "latency": float|None, "time": str|None}}."""
    cw = boto3.client("cloudwatch", region_name=region)
    end = datetime.now(timezone.utc) + timedelta(minutes=1)   # EndTime không bao gồm -> cộng 1 phút
    start = end - timedelta(minutes=LOOKBACK_MIN + 1)
    queries = []
    for i, ep in enumerate(endpoints):
        dims = [{"Name": "Endpoint", "Value": ep["name"]}, {"Name": "CheckerRegion", "Value": region}]
        for metric, qid in (("EndpointUp", f"up{i}"), ("LatencyMs", f"lat{i}")):
            queries.append({"Id": qid, "ReturnData": True, "MetricStat": {
                "Metric": {"Namespace": NAMESPACE, "MetricName": metric, "Dimensions": dims},
                "Period": 60, "Stat": "Average"}})
    out = {ep["name"]: {"up": None, "latency": None, "time": None} for ep in endpoints}
    try:
        resp = cw.get_metric_data(MetricDataQueries=queries, StartTime=start, EndTime=end,
                                  ScanBy="TimestampDescending")
    except Exception as e:
        print(json.dumps({"cloudwatchError": region, "error": str(e)}))
        return out
    for r in resp.get("MetricDataResults", []):
        if not r.get("Values"):
            continue
        idx = int(r["Id"].lstrip("uplat"))
        name = endpoints[idx]["name"]
        if r["Id"].startswith("up"):
            out[name]["up"] = r["Values"][0]
            out[name]["time"] = r["Timestamps"][0].isoformat(timespec="seconds")
        else:
            out[name]["latency"] = round(r["Values"][0])
    return out


def recent_incidents(endpoints, limit=10):
    table = boto3.resource("dynamodb").Table(TABLE_NAME)
    items = []
    for ep in endpoints:
        try:
            resp = table.query(KeyConditionExpression=Key("endpoint").eq(ep["name"]),
                               ScanIndexForward=False, Limit=limit)
            items.extend(resp.get("Items", []))
        except Exception as e:
            print(json.dumps({"dynamodbError": str(e)}))
    items.sort(key=lambda x: x.get("startedAt", ""), reverse=True)
    return [{k: (int(v) if isinstance(v, Decimal) else v) for k, v in it.items()} for it in items[:limit]]


def build_status(endpoints, metrics_by_region, incidents):
    result = []
    for ep in endpoints:
        threshold = float(ep.get("latencyThresholdMs", 1000))
        regions = []
        for region in REGIONS:
            m = metrics_by_region.get(region, {}).get(ep["name"], {})
            regions.append({"region": region, "up": m.get("up"), "latencyMs": m.get("latency"),
                            "lastCheck": m.get("time"),
                            "state": region_status(m.get("up"), m.get("latency"), threshold)})
        result.append({"name": ep["name"], "url": ep["url"], "latencyThresholdMs": threshold,
                       "status": overall_endpoint_status([r["state"] for r in regions]),
                       "regions": regions})
    overall = max((e["status"] for e in result), key=SEVERITY.index, default="unknown")
    return {
        "generatedAt": datetime.now(timezone.utc).isoformat(timespec="seconds"),
        "overall": overall,
        "endpoints": result,
        "incidents": incidents,
    }


def lambda_handler(event, context):
    endpoints = load_endpoints()
    metrics = {region: latest_metrics(region, endpoints) for region in REGIONS}
    status = build_status(endpoints, metrics, recent_incidents(endpoints))
    boto3.client("s3").put_object(
        Bucket=BUCKET_NAME, Key="status.json",
        Body=json.dumps(status, ensure_ascii=False, indent=2).encode("utf-8"),
        ContentType="application/json; charset=utf-8",
        CacheControl="no-cache, max-age=0",
    )
    print(json.dumps({"overall": status["overall"], "endpoints": len(endpoints)}))
    return status
