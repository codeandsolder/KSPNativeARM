#!/usr/bin/env python3
import argparse
import re
from pathlib import Path


YAML_SUFFIXES = {".asset", ".controller", ".overrideController", ".prefab", ".unity"}
BLOCK_RE = re.compile(r"(?ms)^--- !u!114 &(-?\d+)\nMonoBehaviour:\n(.*?)(?=^--- !u!|\Z)")
SCRIPT_RE = re.compile(
    r"(?m)^(?P<indent>\s*)m_Script: \{fileID: (?P<file>-?\d+), "
    r"guid: (?P<guid>[0-9a-f]{32}), type: 3\}\s*$"
)
GUID_RE = re.compile(r"(?m)^guid: ([0-9a-f]{32})$")


def yaml_files(root):
    return (path for path in root.rglob("*") if path.is_file() and path.suffix in YAML_SUFFIXES)


def script_ref(text):
    match = SCRIPT_RE.search(text)
    return (match.group("file"), match.group("guid")) if match else None


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("hybrid_assets", type=Path)
    parser.add_argument("dll_assets", type=Path)
    parser.add_argument("--apply", action="store_true")
    args = parser.parse_args()

    source_guids = set()
    for meta in args.hybrid_assets.rglob("*.cs.meta"):
        match = GUID_RE.search(meta.read_text(errors="ignore"))
        if match:
            source_guids.add(match.group(1))

    mapping = {}
    for hybrid_path in yaml_files(args.hybrid_assets):
        dll_path = args.dll_assets / hybrid_path.relative_to(args.hybrid_assets)
        if not dll_path.exists():
            continue
        hybrid_blocks = {object_id: script_ref(body) for object_id, body in BLOCK_RE.findall(hybrid_path.read_text(errors="ignore"))}
        dll_blocks = {object_id: script_ref(body) for object_id, body in BLOCK_RE.findall(dll_path.read_text(errors="ignore"))}
        for object_id, hybrid_ref in hybrid_blocks.items():
            if not hybrid_ref or hybrid_ref[1] not in source_guids:
                continue
            dll_ref = dll_blocks.get(object_id)
            if not dll_ref:
                continue
            previous = mapping.setdefault(hybrid_ref[1], dll_ref)
            if previous != dll_ref:
                raise SystemExit(f"conflicting mapping for {hybrid_ref[1]}: {previous} vs {dll_ref}")

    occurrences = 0
    unmapped = set()
    changed_files = 0
    for path in yaml_files(args.hybrid_assets):
        text = path.read_text(errors="ignore")

        def replace(match):
            nonlocal occurrences
            guid = match.group("guid")
            if guid not in source_guids:
                return match.group(0)
            target = mapping.get(guid)
            if not target:
                unmapped.add(guid)
                return match.group(0)
            occurrences += 1
            return f'{match.group("indent")}m_Script: {{fileID: {target[0]}, guid: {target[1]}, type: 3}}'

        rewritten = SCRIPT_RE.sub(replace, text)
        if args.apply and rewritten != text:
            path.write_text(rewritten)
            changed_files += 1

    print(f"source GUIDs: {len(source_guids)}")
    print(f"mapped GUIDs: {len(mapping)}")
    print(f"script references: {occurrences}")
    print(f"unmapped referenced GUIDs: {len(unmapped)}")
    if unmapped:
        raise SystemExit("unmapped script references remain")
    if args.apply:
        print(f"changed files: {changed_files}")


if __name__ == "__main__":
    main()
