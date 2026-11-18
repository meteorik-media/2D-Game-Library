#!/usr/bin/env python3
"""Pack the git-tracked files of this checkout into a source zip for distribution.

Only tracked files go in (no .git, no .godot import cache, no local build output,
nothing untracked), under a single top-level folder so it unzips cleanly.

Usage:
  python tools/make_source_zip.py [output.zip]

Default output: build/TheLibrary-source.zip
"""
import subprocess
import sys
import zipfile
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
NAME = "TheLibrary"
# Store art and similar never ship inside the source zip.
EXCLUDE_PREFIXES = ("marketing/",)


def main() -> int:
    out = Path(sys.argv[1]) if len(sys.argv) > 1 else ROOT / "build" / f"{NAME}-source.zip"
    out.parent.mkdir(parents=True, exist_ok=True)
    listing = subprocess.run(
        ["git", "-C", str(ROOT), "ls-files", "-z"], capture_output=True, check=True
    ).stdout.decode("utf-8").split("\0")
    files = [f for f in listing if f and not f.startswith(EXCLUDE_PREFIXES)]
    with zipfile.ZipFile(out, "w", zipfile.ZIP_DEFLATED) as zf:
        for rel in files:
            src = ROOT / rel
            if src.is_file():
                zf.write(src, f"{NAME}/{rel}")
    print(f"{out}: {len(files)} files, {out.stat().st_size / 1024 / 1024:.1f} MB")
    return 0


if __name__ == "__main__":
    sys.exit(main())
