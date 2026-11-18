#!/usr/bin/env python3
"""Run every headless test scene (tests/*_test.tscn) and report one verdict.

Each test is its own scene that prints PASS/FAIL lines and quits with a
non-zero exit code on failure. This runs them all (one process each, with a
timeout) and exits non-zero if any failed, timed out, crashed or printed a
script error -- so it can gate a commit locally or a CI job.

Usage:
  python tools/run_tests.py [--godot PATH] [--timeout SECONDS] [--only SUBSTR ...]
                            [--jobs N] [--list] [--verbose]

The Godot binary comes from --godot, else the GODOT environment variable, else
`godot` on PATH. --only keeps tests whose file name contains any given
substring (e.g. --only favor chat). --jobs runs N at once; keep it at 1 unless
the tests you pick do not share the user:// save files.

Exit 0 = all passed, 1 = at least one failed, 2 = usage/setup problem.
"""
import argparse
import os
import re
import shutil
import subprocess
import sys
import time
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
BAD_OUTPUT = re.compile(r"^(FAIL\b|SCRIPT ERROR|Parse Error)", re.MULTILINE)


def find_godot(explicit):
    candidate = explicit or os.environ.get("GODOT") or shutil.which("godot")
    if candidate and (Path(candidate).is_file() or shutil.which(candidate)):
        return candidate
    return None


def run_one(godot, scene, timeout):
    started = time.time()
    try:
        proc = subprocess.run(
            [godot, "--headless", "--path", str(ROOT), f"res://tests/{scene}"],
            capture_output=True, text=True, timeout=timeout, errors="replace",
        )
        output = proc.stdout + proc.stderr
        problems = BAD_OUTPUT.findall(output)
        if proc.returncode != 0:
            status = f"exit {proc.returncode}"
        elif problems:
            status = "bad output"
        else:
            status = "ok"
        return scene, status, time.time() - started, output
    except subprocess.TimeoutExpired as err:
        output = (err.stdout or b"").decode(errors="replace") if isinstance(err.stdout, bytes) else (err.stdout or "")
        return scene, f"timeout {timeout}s", time.time() - started, output


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--godot")
    parser.add_argument("--timeout", type=int, default=180)
    parser.add_argument("--only", nargs="*", default=[])
    parser.add_argument("--jobs", type=int, default=1)
    parser.add_argument("--list", action="store_true")
    parser.add_argument("--verbose", action="store_true", help="print the output of failing tests")
    args = parser.parse_args()

    scenes = sorted(p.name for p in (ROOT / "tests").glob("*_test.tscn"))
    if args.only:
        scenes = [s for s in scenes if any(o in s for o in args.only)]
    if args.list:
        print("\n".join(scenes))
        return 0
    if not scenes:
        print("No tests matched.")
        return 2

    godot = find_godot(args.godot)
    if godot is None:
        print("Godot not found: pass --godot PATH or set the GODOT environment variable.")
        return 2

    failed = []
    with ThreadPoolExecutor(max_workers=max(1, args.jobs)) as pool:
        for scene, status, seconds, output in pool.map(lambda s: run_one(godot, s, args.timeout), scenes):
            print(f"{'PASS' if status == 'ok' else 'FAIL'}  {scene:<40} {seconds:6.1f}s  {'' if status == 'ok' else status}", flush=True)
            if status != "ok":
                failed.append(scene)
                if args.verbose:
                    tail = "\n".join(output.strip().splitlines()[-25:])
                    print(f"----- {scene} (last lines)\n{tail}\n-----", flush=True)

    print(f"\n{len(scenes) - len(failed)}/{len(scenes)} test scenes passed.")
    if failed:
        print("Failed: " + ", ".join(failed))
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
