#!/usr/bin/env python3
"""Flatten ILSpy namespace folders to the layout required by Unity remapping."""

from __future__ import annotations

import argparse
import re
import shutil
from pathlib import Path

NAMESPACE = re.compile(r"^namespace\s+([A-Za-z_][A-Za-z0-9_.]*)\s*$", re.MULTILINE)


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("source", type=Path)
    args = parser.parse_args()
    root = args.source.resolve()
    if not root.is_dir():
        parser.error(f"source directory not found: {root}")

    duplicate_assembly_info = root / "Properties" / "AssemblyInfo.cs"
    if duplicate_assembly_info.exists():
        duplicate_assembly_info.unlink()

    for source in list(root.rglob("*.cs")):
        text = source.read_text(encoding="utf-8-sig")
        match = NAMESPACE.search(text)
        relative = Path(match.group(1)) / source.name if match else Path(source.name)
        destination = root / relative
        if source == destination:
            continue
        destination.parent.mkdir(parents=True, exist_ok=True)
        if destination.exists():
            raise RuntimeError(f"normalization collision: {destination}")
        shutil.move(source, destination)

    for project_file in list(root.glob("*.csproj")) + list(root.glob("*.sln")):
        project_file.unlink()
    for directory in sorted((p for p in root.rglob("*") if p.is_dir()), key=lambda p: len(p.parts), reverse=True):
        try:
            directory.rmdir()
        except OSError:
            pass

    count = sum(1 for _ in root.rglob("*.cs"))
    if count != 3299:
        raise RuntimeError(f"expected 3299 normalized ILSpy source files, found {count}")
    print(f"normalized {count} ILSpy files")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
