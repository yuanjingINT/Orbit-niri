#!/usr/bin/env python3
# 显示名称：压图兜底
# Id: basalt_image_shrink
# Description: Shrink an image before sending it to the local basalt vision backend, which refuses big images when its expert cache is tight. Use before vision_analyze on any image when basalt reports "expert-cache slots" errors.
# Timeout: 60
# Parameters: {"type":"object","properties":{"path":{"type":"string","description":"absolute path of the image file"},"max_long_side":{"type":"integer","description":"longest side in pixels after shrinking, default 768"},"format":{"type":"string","enum":["png","jpeg"],"description":"output format, default png"}},"required":["path"]}
import base64
import json
import os
import sys
import urllib.request

BASE = "http://127.0.0.1:8082"


def fail(error, fix=None, code=2):
    print(json.dumps({"ok": False, "error": error, "fix": fix}, ensure_ascii=False))
    sys.exit(code)


def main():
    # Miyu mode: JSON on stdin / MIYU_ARGS_JSON. CLI mode: plain argv, e.g.
    # basalt-image-shrink.py /path/img.png [max_long_side] [jpeg|png]
    raw = os.environ.get("MIYU_ARGS_JSON")
    if raw:
        try:
            args = json.loads(raw)
        except json.JSONDecodeError:
            fail("arguments are not valid JSON")
    elif len(sys.argv) > 1:
        args = {"path": sys.argv[1]}
        if len(sys.argv) > 2:
            args["max_long_side"] = int(sys.argv[2])
        if len(sys.argv) > 3:
            args["format"] = sys.argv[3]
    else:
        raw = sys.stdin.read() if not sys.stdin.isatty() else ""
        try:
            args = json.loads(raw or "{}")
        except json.JSONDecodeError:
            fail("arguments are not valid JSON")
    path = args.get("path")
    if not path or not os.path.isfile(path):
        fail(f"file not found: {path}")
    max_side = int(args.get("max_long_side") or 768)
    fmt = (args.get("format") or "png").lower()

    with open(path, "rb") as f:
        b64 = base64.b64encode(f.read()).decode()
    body = {"image": b64, "max_long_side": max_side, "format": fmt}
    req = urllib.request.Request(BASE + "/v1/images/shrink",
                                 data=json.dumps(body).encode(),
                                 headers={"Content-Type": "application/json"})
    try:
        resp = json.load(urllib.request.urlopen(req, timeout=60))
    except Exception as e:
        fail(f"basalt 压缩端点连不上（{e}）", "确认 basalt 服务在 8082 上跑着")

    base, _ = os.path.splitext(path)
    ext = resp.get("format", fmt)
    if ext.startswith("data:"):
        ext = ext.split(";")[0].split("/")[1]
    out_path = base + f"_shrunk.{ext.replace('jpeg', 'jpg')}"
    with open(out_path, "wb") as f:
        f.write(base64.b64decode(resp["image"]))

    print(json.dumps({"ok": True, "path": out_path, "original": resp["original"],
                      "size": resp["size"], "shrunk": resp["original"] != resp["size"],
                      "bytes": os.path.getsize(out_path)}, ensure_ascii=False))


if __name__ == "__main__":
    main()
