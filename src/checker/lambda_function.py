"""p012 checker: đọc danh sách endpoint từ SSM Parameter Store, kiểm tra, đẩy CloudWatch Custom Metrics.

Biến môi trường:
  SSM_PARAM       tên parameter cấu hình (mặc định /p012/epmon/endpoints-config)
  CHECKER_REGION  nhãn Region của bản checker (mặc định lấy AWS_REGION)
  ENDPOINTS       (tùy chọn) JSON dự phòng nếu không đọc được SSM

Cấu hình trong SSM (JSON):
  {"endpoints":[{"name":"target-site","url":"https://...","timeoutSec":5,"latencyThresholdMs":1000}]}

Metric (namespace UptimeMonitor; dimension Endpoint + CheckerRegion):
  Up         1 nếu HTTP < 400, ngược lại 0 (kể cả timeout / lỗi mạng)
  LatencyMs  chỉ đẩy khi nhận được phản hồi HTTP
"""
import json
import os
import time
import urllib.error
import urllib.request

import boto3

NAMESPACE = "UptimeMonitor"
SSM_PARAM = os.environ.get("SSM_PARAM", "/p012/epmon/endpoints-config")
CHECKER_REGION = os.environ.get("CHECKER_REGION") or os.environ.get("AWS_REGION", "unknown")

ssm = boto3.client("ssm")
cloudwatch = boto3.client("cloudwatch")


def load_endpoints():
    """Ưu tiên SSM; nếu lỗi thì dùng biến ENDPOINTS (dự phòng)."""
    try:
        value = ssm.get_parameter(Name=SSM_PARAM)["Parameter"]["Value"]
        return json.loads(value)["endpoints"]
    except Exception as e:
        print(json.dumps({"ssmError": f"{type(e).__name__}: {e}"}))
        fallback = os.environ.get("ENDPOINTS")
        if fallback:
            return json.loads(fallback)
        raise


def check_endpoint(url, timeout):
    """Trả về (up, status_code, latency_ms, error)."""
    start = time.perf_counter()
    try:
        req = urllib.request.Request(url, headers={"User-Agent": "p012-checker/1.0",
                                                   "X-Checker-Region": CHECKER_REGION})
        with urllib.request.urlopen(req, timeout=timeout) as resp:
            code = resp.status
    except urllib.error.HTTPError as e:      # 4xx/5xx vẫn là có phản hồi
        code = e.code
    except Exception as e:                   # timeout, DNS, SSL, từ chối kết nối...
        return False, None, None, f"{type(e).__name__}: {e}"
    latency_ms = (time.perf_counter() - start) * 1000
    return code < 400, code, latency_ms, None


def lambda_handler(event, context):
    metric_data, results = [], []
    for ep in load_endpoints():
        up, code, latency, error = check_endpoint(ep["url"], float(ep.get("timeoutSec", 5)))
        dims = [{"Name": "Endpoint", "Value": ep["name"]},
                {"Name": "CheckerRegion", "Value": CHECKER_REGION}]
        metric_data.append({"MetricName": "Up", "Dimensions": dims, "Value": 1 if up else 0, "Unit": "Count"})
        if latency is not None:
            metric_data.append({"MetricName": "LatencyMs", "Dimensions": dims, "Value": latency, "Unit": "Milliseconds"})
        results.append({"endpoint": ep["name"], "region": CHECKER_REGION, "up": up, "status": code,
                        "latencyMs": None if latency is None else round(latency), "error": error})
    try:
        cloudwatch.put_metric_data(Namespace=NAMESPACE, MetricData=metric_data)
    except Exception as e:
        print(json.dumps({"metricError": str(e)}))
        raise  # để metric AWS/Lambda Errors tăng -> Alarm lambda-errors phát hiện checker hỏng
    print(json.dumps(results))
    return results
