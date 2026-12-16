import importlib.util
import json
import os
import pathlib
import threading
import unittest
from datetime import datetime, timezone
from http.server import BaseHTTPRequestHandler, HTTPServer

import boto3
from moto import mock_aws

ROOT = pathlib.Path(__file__).resolve().parents[1]
os.environ.update(AWS_DEFAULT_REGION="us-east-1", AWS_ACCESS_KEY_ID="test", AWS_SECRET_ACCESS_KEY="test")


def load(name):
    """Nạp src/<name>/lambda_function.py thành module riêng (4 file trùng tên)."""
    spec = importlib.util.spec_from_file_location(name.replace("-", "_"), ROOT / "src" / name / "lambda_function.py")
    mod = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(mod)
    return mod


def alarm_sns_event(state, alarm="p012-alarm-endpoint-down-usw2", region="us-west-2",
                    ts="2026-12-10T10:00:00.000+0000"):
    msg = {"AlarmName": alarm, "NewStateValue": state, "NewStateReason": "Threshold Crossed",
           "StateChangeTime": ts, "Region": "US West (Oregon)",
           "AlarmArn": f"arn:aws:cloudwatch:{region}:123456789012:alarm:{alarm}",
           "Trigger": {"Dimensions": [{"name": "Endpoint", "value": "target-site"},
                                      {"name": "CheckerRegion", "value": region}]}}
    return {"Records": [{"Sns": {"Message": json.dumps(msg)}}]}


class TargetSiteTest(unittest.TestCase):
    def call(self, mode, region="us-east-1"):
        os.environ["MODE"] = mode
        mod = load("target-site")
        return mod.lambda_handler({"headers": {"X-Checker-Region": region}}, None)["statusCode"]

    def test_modes(self):
        self.assertEqual(self.call("ok"), 200)
        self.assertEqual(self.call("down"), 503)
        self.assertEqual(self.call("down-us-west-2", "us-west-2"), 503)
        self.assertEqual(self.call("down-us-west-2", "us-east-1"), 200)   # Partial: chỉ 1 Region thấy Down
        os.environ["MODE"] = "ok"


class _Handler(BaseHTTPRequestHandler):
    def do_GET(self):
        self.send_response(503 if self.path == "/down" else 200)
        self.end_headers()
        self.wfile.write(b"x")

    def log_message(self, *a):
        pass


@mock_aws
class CheckerTest(unittest.TestCase):
    def test_up_and_down_metrics(self):
        srv = HTTPServer(("127.0.0.1", 0), _Handler)
        threading.Thread(target=srv.serve_forever, daemon=True).start()
        base = f"http://127.0.0.1:{srv.server_port}"
        cfg = {"endpoints": [{"name": "ok-site", "url": base + "/"},
                             {"name": "bad-site", "url": base + "/down"},
                             {"name": "dead-site", "url": "http://127.0.0.1:1/", "timeoutSec": 1}]}
        boto3.client("ssm").put_parameter(Name="/p012/epmon/endpoints-config", Type="String", Value=json.dumps(cfg))
        out = load("checker").lambda_handler({}, None)
        res = {r["endpoint"]: r for r in out["results"]}
        srv.shutdown()
        self.assertTrue(res["ok-site"]["up"])
        self.assertEqual(res["bad-site"]["status"], 503)
        self.assertFalse(res["bad-site"]["up"])
        self.assertFalse(res["dead-site"]["up"])
        self.assertIsNone(res["dead-site"]["latencyMs"])
        self.assertEqual(out["summary"]["up"], 1)
        names = {m["MetricName"] for m in boto3.client("cloudwatch").list_metrics(
            Namespace="P012/EndpointMonitor")["Metrics"]}
        self.assertEqual(names, {"EndpointUp", "LatencyMs"})


@mock_aws
class IncidentRecorderTest(unittest.TestCase):
    def setUp(self):
        boto3.client("dynamodb").create_table(
            TableName="p012-epmon-incident-history", BillingMode="PAY_PER_REQUEST",
            AttributeDefinitions=[{"AttributeName": "endpoint", "AttributeType": "S"},
                                  {"AttributeName": "startedAt", "AttributeType": "S"}],
            KeySchema=[{"AttributeName": "endpoint", "KeyType": "HASH"},
                       {"AttributeName": "startedAt", "KeyType": "RANGE"}])
        self.mod = load("incident-recorder")

    def test_open_then_close(self):
        self.assertEqual(self.mod.lambda_handler(alarm_sns_event("OK"), None)[0]["action"], "ignored")
        r1 = self.mod.lambda_handler(alarm_sns_event("ALARM"), None)[0]
        self.assertEqual(r1["action"], "opened")
        r2 = self.mod.lambda_handler(alarm_sns_event("OK", ts="2026-12-10T10:12:30.000+0000"), None)[0]
        self.assertEqual(r2, {"action": "closed", "endpoint": "target-site", "durationSec": 750})
        item = self.mod.table.scan()["Items"][0]
        self.assertEqual((item["status"], item["checkerRegion"], item["type"]), ("CLOSED", "us-west-2", "DOWN"))

    def test_alarm_type_from_name(self):
        p = self.mod.parse_alarm
        self.assertEqual(p({"AlarmName": "p012-alarm-endpoint-down-use1"})["type"], "DOWN")
        self.assertEqual(p({"AlarmName": "p012-alarm-high-latency-use1"})["type"], "SLOW")
        self.assertEqual(p({"AlarmName": "p012-alarm-checker-errors-usw2"})["type"], "CHECKER_ERROR")

    def test_duplicate_sns_and_same_second(self):
        r1 = self.mod.lambda_handler(alarm_sns_event("ALARM"), None)[0]
        r2 = self.mod.lambda_handler(alarm_sns_event("ALARM"), None)[0]          # SNS giao lặp
        self.assertEqual((r1["action"], r2["action"]), ("opened", "duplicate"))
        r3 = self.mod.lambda_handler(alarm_sns_event("ALARM", alarm="p012-alarm-endpoint-down-use1",
                                                     region="us-east-1"), None)[0]  # cùng giây, Region khác
        self.assertEqual(r3["action"], "opened")
        self.assertEqual(len(self.mod.table.scan()["Items"]), 2)


@mock_aws
class StatusPublisherTest(unittest.TestCase):
    def test_logic(self):
        mod = load("status-publisher")
        f = mod.overall_endpoint_status
        self.assertEqual(f(["up", "up"]), "operational")
        self.assertEqual(f(["up", "slow"]), "degraded")
        self.assertEqual(f(["up", "down"]), "partial_outage")
        self.assertEqual(f(["down", "down"]), "major_outage")
        self.assertEqual(f(["no_data", "no_data"]), "unknown")
        self.assertEqual(mod.region_status(1, 1500, 1000), "slow")

    def test_end_to_end_writes_status_json(self):
        boto3.client("ssm").put_parameter(Name="/p012/epmon/endpoints-config", Type="String", Value=json.dumps(
            {"endpoints": [{"name": "target-site", "url": "https://x", "latencyThresholdMs": 1000}]}))
        boto3.client("s3").create_bucket(Bucket="p012-status-page-test")
        boto3.client("dynamodb").create_table(
            TableName="p012-epmon-incident-history", BillingMode="PAY_PER_REQUEST",
            AttributeDefinitions=[{"AttributeName": "endpoint", "AttributeType": "S"},
                                  {"AttributeName": "startedAt", "AttributeType": "S"}],
            KeySchema=[{"AttributeName": "endpoint", "KeyType": "HASH"},
                       {"AttributeName": "startedAt", "KeyType": "RANGE"}])
        now = datetime.now(timezone.utc)
        for region, up in (("us-east-1", 1), ("us-west-2", 0)):
            boto3.client("cloudwatch", region_name=region).put_metric_data(Namespace="P012/EndpointMonitor", MetricData=[
                {"MetricName": "EndpointUp", "Value": up, "Timestamp": now, "Dimensions": [
                    {"Name": "Endpoint", "Value": "target-site"}, {"Name": "CheckerRegion", "Value": region}]}])
        os.environ["BUCKET_NAME"] = "p012-status-page-test"
        mod = load("status-publisher")
        mod.lambda_handler({}, None)
        body = json.loads(boto3.client("s3").get_object(Bucket="p012-status-page-test", Key="status.json")["Body"].read())
        self.assertEqual(body["overall"], "partial_outage")
        self.assertEqual([r["state"] for r in body["endpoints"][0]["regions"]], ["up", "down"])


if __name__ == "__main__":
    unittest.main()
