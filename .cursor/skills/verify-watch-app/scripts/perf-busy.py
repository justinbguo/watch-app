#!/usr/bin/env python3
"""Reads a `sample` file: main-thread busy ms without idle waits and without XCTest's own snapshots.

perf-busy.py <sample.txt> [--top N]   --top lists app functions by the busy time spent inside them.
"""
import collections
import re
import sys

LINE = re.compile(r"^(?P<lead>[\s+!:|]*)(?P<count>\d+) (?P<name>.+)$")
SKIP = ("mach_msg2_trap", "__XCTPerformOnMainRunLoop", "_AXXMIG", "XCTAutomationSupport", "UIAccessibility)")


def main_thread(path):
    inside = False
    for line in open(path, errors="replace"):
        if re.match(r"\s+\d+ Thread_", line):
            if inside:
                return
            inside = "Main Thread" in line or "main-thread" in line
        elif inside and not line.strip():
            return
        if inside and (match := LINE.match(line)):
            yield len(match["lead"]), int(match["count"]), match["name"]


def measure(path):
    total = skipped = 0
    skip_depth = None
    app = collections.Counter()
    stack = []
    rows = list(main_thread(path))
    for depth, count, name in rows:
        if not total:
            total = count
        if skip_depth is not None and depth > skip_depth:
            continue
        skip_depth = None
        while stack and stack[-1][0] >= depth:
            stack.pop()
        if any(word in name for word in SKIP):
            skipped += count
            skip_depth = depth
            for symbol in {symbol for _, symbol in stack if symbol}:
                app[symbol] -= count
            continue
        symbol = name.split("  (in ")[0] if re.search(r"\(in WatchApp(\.debug\.dylib)?\)", name) else None
        if symbol and symbol not in {seen for _, seen in stack}:
            app[symbol] += count
        elif symbol:
            symbol = None
        stack.append((depth, symbol))
    return total - skipped, total, app


busy, total, app = measure(sys.argv[1])
print(busy, total, round(100 * busy / max(total, 1), 1))
if "--top" in sys.argv:
    for symbol, count in app.most_common(int(sys.argv[sys.argv.index("--top") + 1])):
        print(f"{count:6} {symbol[:150]}")
