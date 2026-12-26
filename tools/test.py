#!/usr/bin/env python3
"""Runs the tests side by side, and only those that a change could break.

    python3 tools/test.py                  what the uncommitted changes could break
    python3 tools/test.py --since=main     the same, for everything since a commit or branch
    python3 tools/test.py --all            every test
    python3 tools/test.py war fields       tests with these in their names
    python3 tools/test.py --list           only say which would run

A test could break if it loads a file that changed, or loads something that does, and so on.
Every test loads the simulation, so a change there runs all of them. How long each file took
is kept in .godot/, to split the slow ones into parts and start the longest first.
"""

import argparse
import json
import math
import os
import re
import subprocess
import sys
import time
from concurrent.futures import ThreadPoolExecutor, as_completed
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
GODOT = os.environ.get("GODOT", "/Applications/Godot.app/Contents/MacOS/Godot")
TIMES = ROOT / ".godot" / "test_times.json"
PART_SECONDS = 20  # About how long a part of a slow file should take.
GUESS_SECONDS = 3  # For each test in a file that has never been timed.
TIMEOUT = 300
LOADS = re.compile(r'res://([\w/.-]+\.\w+)')
CODE = {".gd", ".tscn", ".tres", ".gdshader", ".gdshaderinc", ".godot"}
FOR_ALL = {"project.godot", "tests/test_case.gd"}


def git(*words):
    done = subprocess.run(["git", *words], cwd=ROOT, capture_output=True, text=True)
    if done.returncode != 0:
        sys.exit(done.stderr.strip())
    return [line for line in done.stdout.splitlines() if line]


def changed_files(since):
    """Uncommitted changes, new files and, if asked, whatever changed since a commit."""
    names = set(git("diff", "--name-only", "--no-renames", "HEAD"))
    names |= set(git("ls-files", "--others", "--exclude-standard"))
    if since:
        names |= set(git("diff", "--name-only", "--no-renames", f"{since}...HEAD"))
    return {name for name in names if Path(name).suffix in CODE}


def loads(name, known={}):
    """The files that a file names, whether or not they still exist."""
    if name not in known:
        path = ROOT / name
        is_code = path.suffix in CODE and path.is_file()
        known[name] = set(LOADS.findall(path.read_text(errors="replace"))) if is_code else set()
    return known[name]


def everything_under(name):
    seen, waiting = set(), [name]
    while waiting:
        each = waiting.pop()
        if each not in seen:
            seen.add(each)
            waiting.extend(loads(each))
    return seen


def choose(options, every):
    if options.names:
        return [test for test in every if any(name in Path(test).stem for name in options.names)]
    if options.all:
        return every
    changed = changed_files(options.since)
    if not changed:
        return []
    print("Changed:", ", ".join(sorted(changed)[:8]) + (f" and {len(changed) - 8} more" if len(changed) > 8 else ""))
    if changed & FOR_ALL:
        return every
    return [test for test in every if everything_under(test) & changed]


def split(test, times):
    """The parts to run a file in, each with about how long it takes."""
    count = max(1, len(re.findall(r"^func test_", (ROOT / test).read_text(), re.M)))
    seconds = times.get(test, count * GUESS_SECONDS)
    parts = min(count, max(1, math.ceil(seconds / PART_SECONDS)))
    return [(seconds / parts, test, part + 1, parts) for part in range(parts)]


def run(test, part, parts):
    start = time.time()
    order = [GODOT, "--headless", "--path", str(ROOT), "--script", f"res://{test}", "--", f"--part={part}/{parts}"]
    try:
        done = subprocess.run(order, capture_output=True, text=True, errors="replace", timeout=TIMEOUT)
        said, is_ok = done.stdout + done.stderr, done.returncode == 0
    except subprocess.TimeoutExpired:
        said, is_ok = f"FAIL took more than {TIMEOUT} seconds", False
    # A script that can't be read makes no checks, and may still exit as if all were well.
    is_ok = is_ok and " checks, 0 failed" in said
    return is_ok, said, time.time() - start


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("names", nargs="*")
    parser.add_argument("--all", action="store_true")
    parser.add_argument("--since")
    parser.add_argument("--list", action="store_true")
    parser.add_argument("--jobs", type=int, default=max(1, (os.cpu_count() or 4) - 2))
    options = parser.parse_args()

    every = sorted(str(path.relative_to(ROOT)) for path in ROOT.glob("tests/test_*.gd") if path.name != "test_case.gd")
    tests = choose(options, every)
    if not tests:
        print("No test has a name like that." if options.names else "Nothing changed that a test could notice.")
        return 1 if options.names else 0
    print(f"{len(tests)} of {len(every)} test files")
    if options.list:
        print("\n".join(tests))
        return 0

    try:
        times = json.loads(TIMES.read_text())
    except (OSError, ValueError):
        times = {}
    parts = sorted((part for test in tests for part in split(test, times)), reverse=True)
    start, took, failed = time.time(), {}, []
    with ThreadPoolExecutor(options.jobs) as pool:
        waiting = {pool.submit(run, *part[1:]): part for part in parts}
        for each in as_completed(waiting):
            _guess, test, part, of = waiting[each]
            is_ok, said, seconds = each.result()
            took[test] = took.get(test, 0) + seconds
            if not is_ok:
                failed.append(f"{test} --part={part}/{of}")
                print(f"\nFAILED {failed[-1]}")
                told = [line for line in said.splitlines() if re.search(r"FAIL|SCRIPT ERROR|Parse Error", line)]
                print("\n".join(told[:20] or said.splitlines()[-10:]), flush=True)
    if TIMES.parent.is_dir():
        TIMES.write_text(json.dumps({**times, **{test: round(seconds, 1) for test, seconds in took.items()}}, indent="\t"))
    print(f"\n{len(parts) - len(failed)} of {len(parts)} parts passed, in {time.time() - start:.0f} seconds")
    return 1 if failed else 0


if __name__ == "__main__":
    sys.exit(main())
