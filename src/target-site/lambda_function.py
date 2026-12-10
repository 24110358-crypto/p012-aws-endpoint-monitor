"""p012 target-site: "website của nhóm" chạy bằng Lambda Function URL – là endpoint được giám sát.

Biến môi trường MODE dùng để GIẢ LẬP SỰ CỐ (Tuần 4):
  ok                    trả 200 bình thường (mặc định)
  down                  trả 503 cho mọi request  -> Major Outage (cả 2 Region thấy Down)
  slow                  ngủ SLOW_MS ms rồi trả 200 -> Degraded (độ trễ vượt ngưỡng)
  down-<region>         chỉ trả 503 cho checker ở Region đó, ví dụ down-us-west-2 -> Partial Outage
                        (checker gửi header X-Checker-Region)
"""
import json
import os
import time
from datetime import datetime, timezone


def lambda_handler(event, context):
    mode = os.environ.get("MODE", "ok").strip().lower()
    headers = {k.lower(): v for k, v in (event.get("headers") or {}).items()}
    caller_region = headers.get("x-checker-region", "browser")
    now = datetime.now(timezone.utc).isoformat(timespec="seconds")

    if mode == "slow":
        time.sleep(int(os.environ.get("SLOW_MS", "1500")) / 1000)

    down = mode == "down" or (mode.startswith("down-") and mode[5:] == caller_region)
    status = 503 if down else 200

    body = {
        "service": "p012 target-site",
        "status": "DOWN (giả lập)" if down else "OK",
        "mode": mode,
        "callerRegion": caller_region,
        "time": now,
    }
    print(json.dumps({"mode": mode, "caller": caller_region, "status": status}))
    return {
        "statusCode": status,
        "headers": {"Content-Type": "application/json; charset=utf-8", "Cache-Control": "no-store"},
        "body": json.dumps(body, ensure_ascii=False),
    }
