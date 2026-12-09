#!/usr/bin/env python3
# 显示名称：B站视频查看
# Id: bilibili_view
# Description: Fetch Bilibili video info or subtitles for a BV link. Use when asked about a bilibili video: title, UP, views, description, and subtitle text (auto/subtitles need no login).
# Timeout: 120
# Parameters: {"type":"object","properties":{"url":{"type":"string","description":"bilibili URL or bare BV id, e.g. BV1GJ411x7h7"},"action":{"type":"string","enum":["info","subtitles","subtitles_list"],"description":"info (default): metadata+description; subtitles_list: available subtitle langs; subtitles: fetch subtitle text (pick lang with lang)"}, "lang":{"type":"string","description":"subtitle language code like ai-zh or zh-CN, default first available"},"max_desc_chars":{"type":"integer","description":"max description characters returned, default 1500"},"max_text_chars":{"type":"integer","description":"max subtitle text characters, default 6000"}},"required":["url"]}
import json
import os
import re
import subprocess
import sys

YTDLP = os.path.expanduser("~/.local/bin/yt-dlp")


def fail(error, fix=None, code=2):
    print(json.dumps({"ok": False, "error": error, "fix": fix}, ensure_ascii=False))
    sys.exit(code)


def run_ytdlp(args, timeout):
    try:
        p = subprocess.run([YTDLP, "--no-update"] + args,
                           capture_output=True, text=True, timeout=timeout)
    except subprocess.TimeoutExpired:
        fail("yt-dlp 超时", "稍后再试或检查网络")
    return p


def normalize(url):
    url = url.strip()
    m = re.search(r"(BV[0-9A-Za-z]{10})", url)
    if m:
        return f"https://www.bilibili.com/video/{m.group(1)}"
    if url.startswith("b23.tv"):
        return "https://" + url
    if "bilibili.com" not in url:
        fail(f"不像 B 站链接: {url}", "给我 BV 号或 bilibili.com 链接")
    return url


def main():
    raw = os.environ.get("MIYU_ARGS_JSON") or sys.stdin.read() or "{}"
    try:
        args = json.loads(raw)
    except json.JSONDecodeError:
        fail("arguments are not valid JSON")
    url = normalize(args.get("url") or fail("url is required"))
    action = args.get("action") or "info"
    max_desc = int(args.get("max_desc_chars") or 1500)
    max_text = int(args.get("max_text_chars") or 6000)

    if action == "info":
        keys = ["title", "uploader", "duration_string", "view_count",
                "like_count", "upload_date", "description"]
        p = run_ytdlp(["--skip-download", "--no-warnings",
                       "--print", "\n".join("%(" + k + ")s" for k in keys),
                       url], 60)
        if p.returncode != 0:
            fail(p.stderr.strip()[-500:] or "解析失败", "确认链接有效；大会员/付费视频解析不了")
        lines = p.stdout.strip().split("\n")
        if len(lines) < 7:
            fail("解析结果异常", p.stdout[-300:])
        desc = "\n".join(lines[6:]).strip()
        if len(desc) > max_desc:
            desc = desc[:max_desc] + "…"
        print(json.dumps({
            "ok": True, "title": lines[0], "up": lines[1],
            "duration": lines[2], "views": lines[3], "likes": lines[4],
            "upload_date": lines[5], "description": desc,
        }, ensure_ascii=False))
        return

    # subtitles actions: list the catalog via --list-subs
    p = run_ytdlp(["--skip-download", "--no-warnings", "--list-subs", url], 60)
    listing = p.stdout + p.stderr
    catalog = []
    in_sub = False
    for line in listing.splitlines():
        low = line.lower()
        if "available subtitles" in low or "available auto-generated" in low:
            in_sub = True
            continue
        if in_sub:
            if not line.strip() or line.startswith(("[info", "Analysing")):
                in_sub = False
                continue
            if line.strip().startswith("Language"):
                continue
            m = re.match(r"\s*([\w-]+)\s+(\S.*)$", line)
            if m:
                catalog.append({"lang": m.group(1), "note": m.group(2).strip()})
    if not catalog:
        print(json.dumps({"ok": True, "has_subtitles": False,
                          "note": "此视频没有字幕文件", "langs": []}, ensure_ascii=False))
        return
    if action == "subtitles_list":
        print(json.dumps({"ok": True, "has_subtitles": True, "langs": catalog},
                         ensure_ascii=False))
        return

    lang = args.get("lang") or catalog[0]["lang"]
    if lang not in [c["lang"] for c in catalog]:
        fail(f"没有 {lang} 字幕", f"可用: {', '.join(c['lang'] for c in catalog)}")
    outdir = os.path.join(os.environ.get("MIYU_SCRIPT_CACHE_DIR")
                          or os.path.expanduser("~/.cache/miyu"), "bili-subs")
    os.makedirs(outdir, exist_ok=True)
    p = run_ytdlp(["--skip-download", "--no-warnings", "--sub-langs", lang,
                   "--sub-format", "json3/srt/vtt", "--write-subs",
                   "--paths", outdir, "-o", "%(id)s.%(ext)s", url], 90)
    got = [f for f in os.listdir(outdir) if f.startswith("BV") or f.startswith("av")]
    if not got:
        fail("字幕写入失败", p.stderr.strip()[-300:])
    path = os.path.join(outdir, got[0])
    text = open(path, encoding="utf-8", errors="replace").read()
    # flatten to plain text
    text = re.sub(r"<[^>]+>", "", text)
    text = re.sub(r"\d{2}:\d{2}:\d{2}[.,]\d{3} --> [^\n]+", "", text)
    text = re.sub(r"^\d+$", "", text, flags=re.M)
    text = re.sub(r"\n{2,}", "\n", text).strip()
    if len(text) > max_text:
        text = text[:max_text] + "…"
    os.remove(path)
    print(json.dumps({"ok": True, "lang": lang, "text": text}, ensure_ascii=False))


if __name__ == "__main__":
    main()
