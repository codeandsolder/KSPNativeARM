#!/usr/bin/env python3
"""Apply the Vectrosity serialization bridge after source-script remapping."""

from __future__ import annotations

import argparse
from pathlib import Path

VECTOR_OLD = "m_Script: {fileID: -453220092, guid: a6a460bc9cda68a8c89553f1ec5be757, type: 3}"
VECTOR_NEW = "m_Script: {fileID: 11500000, guid: d13bbd39a2304ab19595cc7194940c22, type: 3}"


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("assets", type=Path)
    args = parser.parse_args()
    root = args.assets.resolve()
    if not root.is_dir():
        parser.error(f"Assets directory not found: {root}")

    screen = root / "GameObject" / "ScreenPerformance.prefab"
    text = screen.read_text(encoding="utf-8")
    vector_count = text.count(VECTOR_OLD)
    field_count = text.count("  vectorLine:\n")
    if vector_count != 4 or field_count != 4:
        raise RuntimeError(f"expected four VectorObject2D records, found refs={vector_count}, fields={field_count}")
    text = text.replace(VECTOR_OLD, VECTOR_NEW).replace("  vectorLine:\n", "  recoveredVectorLine:\n")
    screen.write_text(text, encoding="utf-8")
    print("repaired 4 VectorObject2D references; ParticleScaler remains for the Unity remap pass")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
