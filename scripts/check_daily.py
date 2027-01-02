#!/usr/bin/env python3
"""检查 Selah/Content/daily.json 能不能发布。

用法: python3 scripts/check_daily.py [已发布文件的网址]
给出网址时，还会检查改过内容之后版本号有没有调大。
"""
import json
import sys
import urllib.error
import urllib.request
from pathlib import Path

FILE = Path(__file__).parent.parent / "Selah/Content/daily.json"
STOPS = ["morning", "midday", "afternoon", "evening", "bedtime"]
ENDS = {
    "en": ("Heavenly Father,", "In Jesus’ name, Amen."),
    "zh-Hans": ("亲爱的天父：", "奉主耶稣基督的名祷告，阿们。"),
}


def problems(content):
    version, days = content.get("version"), content.get("daily")
    if type(version) is not int or version < 1:
        yield "version 要是大于 0 的整数"
    if not isinstance(days, list) or not days:
        yield "daily 里没有祷告词"
        return
    for number, day in enumerate(days, 1):
        if set(day) != set(STOPS):
            yield f"第 {number} 组要正好有这五个时段：{', '.join(STOPS)}"
            continue
        for stop in STOPS:
            if set(day[stop]) != set(ENDS):
                yield f"第 {number} 组 {stop} 要正好有这些语言：{', '.join(ENDS)}"
                continue
            for language, (first, last) in ENDS.items():
                where, lines = f"第 {number} 组 {stop} {language}", day[stop][language]
                if not isinstance(lines, list) or not all(isinstance(x, str) and x.strip() for x in lines):
                    yield f"{where}：每一句都要是文字，不能为空"
                elif len(lines) < 3 or lines[0] != first or lines[-1] != last:
                    yield f"{where}：第一句要是“{first}”，最后一句要是“{last}”，中间要有正文"


def published(url):
    try:
        with urllib.request.urlopen(url, timeout=30) as response:
            return json.load(response)
    except urllib.error.HTTPError as error:
        if error.code == 404:  # Nothing has been published yet.
            return None
        raise


def main():
    try:
        content = json.loads(FILE.read_text(encoding="utf-8"))
    except json.JSONDecodeError as error:
        sys.exit(f"daily.json 第 {error.lineno} 行附近格式有误，常见原因是少了逗号或引号：{error.msg}")
    found = list(problems(content))
    if not found and len(sys.argv) > 1:
        live = published(sys.argv[1])
        if live and live != content and content["version"] <= live["version"]:
            found.append(f"内容改了，请把 version 调大，至少是 {live['version'] + 1}，否则手机不会更新")
    if found:
        sys.exit("\n".join(found))
    print(f"没有问题：第 {content['version']} 版，共 {len(content['daily'])} 组")


if __name__ == "__main__":
    main()
