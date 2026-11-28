#!/usr/bin/env python3
"""Reject Click stages containing ELF payloads for a different architecture."""
import argparse
import json
from pathlib import Path

parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument("stage", type=Path)
parser.add_argument("architecture", choices=("arm64", "amd64"))
args = parser.parse_args()
machine = {"arm64": 183, "amd64": 62}[args.architecture]
manifest = json.loads((args.stage / "manifest.json").read_text())
if manifest["architecture"] != args.architecture:
    raise SystemExit("Click manifest architecture does not match the target")
count = 0
for path in (args.stage / "app").rglob("*"):
    if not path.is_file() or path.is_symlink():
        continue
    with path.open("rb") as stream:
        header = stream.read(20)
    if header[:4] != b"\x7fELF":
        continue
    count += 1
    if len(header) < 20 or header[4:6] != b"\x02\x01" or int.from_bytes(header[18:20], "little") != machine:
        raise SystemExit(f"Wrong ELF architecture: {path}")
for relative in ("Rambutan.App", "tools/ffmpeg/ffmpeg", "tools/ffmpeg/ffprobe", "tools/yt-dlp",
                 "tools/deno", "tools/browser/rambutan-browser", "tools/browser/rambutan-file-picker"):
    path = args.stage / "app" / relative
    if not path.is_file():
        raise SystemExit(f"Missing required executable: {path}")
    with path.open("rb") as stream:
        if stream.read(4) != b"\x7fELF":
            raise SystemExit(f"Required executable is not ELF: {path}")
print(f"Verified {count} ELF files for {args.architecture}; manifest and required tools match.")
