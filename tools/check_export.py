#!/usr/bin/env python3
"""Sanity-check an exported build: make sure nothing that must NOT ship is in it.

The Release export is supposed to exclude tests/* and tools/* (see
export_presets.cfg). The PCK directory stores file paths as plain text, so a
byte search is enough to notice a leak -- this catches a broken exclude_filter
before a build gets shared.

Usage:
  python tools/check_export.py <exported.exe> [--expect-dev]

  --expect-dev   invert the check (for a Dev export, as a positive control
                 proving the search itself works).

Exit 0 = clean, 1 = leak found (or, with --expect-dev, marker missing).
"""
import sys
from pathlib import Path

FORBIDDEN = [b"res://tests/", b"res://tools/"]
DEV_MARKER = b"res://tests/screens_smoke_test"


def main() -> int:
    args = [a for a in sys.argv[1:] if not a.startswith("--")]
    expect_dev = "--expect-dev" in sys.argv
    if not args:
        print(__doc__)
        return 2
    exe = Path(args[0])
    if not exe.is_file():
        print(f"not found: {exe}")
        return 2

    data = exe.read_bytes()
    if expect_dev:
        found = DEV_MARKER in data
        print(f"{exe.name}: dev marker {'present (expected)' if found else 'MISSING -- the check itself is unreliable'}")
        return 0 if found else 1

    leaks = [m.decode() for m in FORBIDDEN if m in data]
    if leaks:
        print(f"LEAK in {exe.name}: found {leaks}")
        print("  -> check exclude_filter in export_presets.cfg for this preset")
        return 1
    print(f"{exe.name}: clean (no tests / tools inside)")
    return 0


if __name__ == "__main__":
    sys.exit(main())
