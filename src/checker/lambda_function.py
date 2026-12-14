import json
import os
import time
import urllib.error
import urllib.request
from datetime import datetime, timezone

import boto3

NAMESPACE = os.environ.get("METRIC_NAMESPACE", "P012/EndpointMonitor")
SSM_PARAM = os.environ.get("SSM_PARAM", "/p012/epmon/endpoints-config")
CHECKER_REGION = os.environ.get("CHECKER_REGION") or os.environ.get("AWS_REGION", "unknown")
MAX_TIMEOUT_SEC = 10

ssm = boto3.client("ssm")
cloudwatch = boto3.client("cloudwatch")


def load_endpoints():
    try:
        value = ssm.get_parameter(Name=SSM_PARAM)["Parameter"]["Value"]
        endpoints = json.loads(value)["endpoints"]
    except Exception as e:
        print(json.dumps({"ssmError": f"{type(e).__name__}: {e}"}))
        fallback = os.environ.get("ENDPOINTS")
        if not fallback:
            raise
        endpoints = json.loads(fallback)

    valid = [ep for ep in endpoints
             if ep.get("name") and str(ep.get("url", "")).startswith(("http://", "https://"))]
    if len(valid) != len(endpoints):
        print(json.dumps({"warning": "skip endpoint sai cau hinh",
                          "skipped": len(endpoints) - len(valid)}))
    return valid


def check_endpoint(url, timeout):
    start = time.perf_counter()
    try:
        req = urllib.request.Request(url, headers={"User-Agent": "p012-checker/1.1",
                                                   "X-Checker-Region": CHECKER_REGION})
        with urllib.request.urlopen(req, timeout=timeout) as resp:
            code = resp.status
    except urllib.error.HTTPError as e:
        code = e.code  # 4xx/5xx van tinh latency
    except Exception as e:
        return False, None, None, f"{type(e).__name__}: {e}"
    latency_ms = (time.perf_counter() - start) * 1000
    return code < 400, code, latency_ms, None


def build_metrics(ep_name, up, latency, now):
    dims = [{"Name": "Endpoint", "Value": ep_name},
            {"Name": "CheckerRegion", "Value": CHECKER_REGION}]
    data = [{"MetricName": "EndpointUp", "Dimensions": dims, "Timestamp": now,
             "Value": 1 if up else 0, "Unit": "Count"}]
    if latency is not None:
        data.append({"MetricName": "LatencyMs", "Dimensions": dims, "Timestamp": now,
                     "Value": latency, "Unit": "Milliseconds"})
    return data


def lambda_handler(event, context):
    now = datetime.now(timezone.utc)
    metric_data, results = [], []

    for ep in load_endpoints():
        timeout = min(float(ep.get("timeoutSec", 5)), MAX_TIMEOUT_SEC)
        up, code, latency, error = check_endpoint(ep["url"], timeout)
        metric_data.extend(build_metrics(ep["name"], up, latency, now))
        result = {"endpoint": ep["name"], "region": CHECKER_REGION, "up": up, "status": code,
                  "latencyMs": None if latency is None else round(latency), "error": error}
        print(json.dumps(result, ensure_ascii=False))
        results.append(result)

    try:
        for i in range(0, len(metric_data), 500):
            cloudwatch.put_metric_data(Namespace=NAMESPACE, MetricData=metric_data[i:i + 500])
    except Exception as e:
        print(json.dumps({"metricError": str(e)}))
        raise

    summary = {"checkedAt": now.isoformat(timespec="seconds"), "region": CHECKER_REGION,
               "namespace": NAMESPACE, "total": len(results),
               "up": sum(r["up"] for r in results)}
    print(json.dumps(summary))
    return {"summary": summary, "results": results}
