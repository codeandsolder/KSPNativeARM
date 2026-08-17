#!/usr/bin/env python3
"""Make a recursive, hash-checked patch between two macOS app bundles."""

from __future__ import annotations

import argparse
import hashlib
import json
import os
import shlex
import shutil
import stat
import subprocess
import sys
from pathlib import Path


def digest_bytes(data: bytes) -> str:
    return hashlib.sha256(data).hexdigest()


def digest_file(path: Path) -> str:
    h = hashlib.sha256()
    with path.open("rb") as stream:
        for chunk in iter(lambda: stream.read(1024 * 1024), b""):
            h.update(chunk)
    return h.hexdigest()


def kind(path: Path) -> str:
    mode = path.lstat().st_mode
    if stat.S_ISLNK(mode):
        return "symlink"
    if stat.S_ISREG(mode):
        return "file"
    if stat.S_ISDIR(mode):
        return "dir"
    raise ValueError(f"unsupported bundle entry: {path}")


def entry_digest(path: Path, entry_kind: str | None = None) -> str:
    entry_kind = entry_kind or kind(path)
    if entry_kind == "file":
        return digest_file(path)
    if entry_kind == "symlink":
        return digest_bytes(b"SYMLINK\0" + os.fsencode(os.readlink(path)))
    return digest_bytes(b"DIRECTORY\0")


def snapshot(root: Path) -> dict[str, dict[str, object]]:
    entries: dict[str, dict[str, object]] = {}
    for current, directories, files in os.walk(root, topdown=True, followlinks=False):
        current_path = Path(current)
        for name in list(directories):
            path = current_path / name
            relative = path.relative_to(root).as_posix()
            if path.is_symlink():
                directories.remove(name)
                entry_kind = "symlink"
            else:
                entry_kind = "dir"
            entries[relative] = {
                "kind": entry_kind,
                "mode": stat.S_IMODE(path.lstat().st_mode),
                "target": os.readlink(path) if entry_kind == "symlink" else None,
                "sha256": entry_digest(path, entry_kind),
            }
        for name in files:
            path = current_path / name
            relative = path.relative_to(root).as_posix()
            entry_kind = kind(path)
            entries[relative] = {
                "kind": entry_kind,
                "mode": stat.S_IMODE(path.lstat().st_mode),
                "target": os.readlink(path) if entry_kind == "symlink" else None,
                "sha256": entry_digest(path, entry_kind),
                "size": path.stat().st_size if entry_kind == "file" else None,
            }
    return entries


def depth(path: str) -> int:
    return path.count("/")


def copy_artifact(source: Path, destination: Path) -> None:
    destination.parent.mkdir(parents=True, exist_ok=True)
    shutil.copy2(source, destination)


def shell_literal(value: str) -> str:
    return shlex.quote(value)


def emit_apply_script(output: Path, operations: list[dict[str, object]]) -> None:
    lines = [
        "#!/bin/sh",
        "set -eu",
        "",
        'PATCH_DIR=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)',
        'if [ "$#" -lt 2 ]; then',
        '    echo "usage: $0 OLD_APP NEW_APP [--resign]" >&2',
        "    exit 2",
        "fi",
        "SOURCE=$1",
        "DEST=$2",
        'if [ ! -d "$SOURCE" ]; then echo "missing source bundle: $SOURCE" >&2; exit 2; fi',
        'if [ -e "$DEST" ] || [ -L "$DEST" ]; then echo "destination already exists: $DEST" >&2; exit 2; fi',
        'ditto "$SOURCE" "$DEST"',
        "",
        "digest() {",
        '    target=$1',
        '    if [ -L "$target" ]; then',
        "        printf 'SYMLINK\\0%s' \"$(readlink \"$target\")\" | shasum -a 256 | awk '{print $1}'",
        '    elif [ -f "$target" ]; then',
        "        shasum -a 256 \"$target\" | awk '{print $1}'",
        '    elif [ -d "$target" ]; then',
        "        printf 'DIRECTORY\\0' | shasum -a 256 | awk '{print $1}'",
        "    else",
        "        return 1",
        "    fi",
        "}",
        "",
        "check_digest() {",
        '    expected=$1',
        '    target=$2',
        '    if ! actual=$(digest "$target"); then',
        '        echo "missing patched entry: $target" >&2',
        "        exit 1",
        "    fi",
        '    if [ "$actual" != "$expected" ]; then',
        '        echo "hash mismatch: $target" >&2',
        '        echo "expected $expected, got $actual" >&2',
        "        exit 1",
        "    fi",
        "}",
        "",
    ]

    for operation in operations:
        relative = shell_literal(str(operation["path"]))
        lines += [f"REL={relative}", 'TARGET="$DEST/$REL"']
        operation_name = operation["op"]
        if operation_name == "remove":
            lines += [
                f"check_digest {shell_literal(str(operation['old_sha256']))} \"$TARGET\"",
                'rm -rf "$TARGET"',
            ]
        elif operation_name == "mkdir":
            lines += [
                'mkdir -p "$TARGET"',
                f"chmod {int(operation['mode']):04o} \"$TARGET\"",
                f"check_digest {shell_literal(str(operation['new_sha256']))} \"$TARGET\"",
            ]
        elif operation_name == "symlink":
            lines += [
                'mkdir -p "$(dirname "$TARGET")"',
                f"ln -s {shell_literal(str(operation['target']))} \"$TARGET\"",
                f"check_digest {shell_literal(str(operation['new_sha256']))} \"$TARGET\"",
            ]
        elif operation_name in {"copy", "patch"}:
            lines += [
                'mkdir -p "$(dirname "$TARGET")"',
                f"check_digest {shell_literal(str(operation['old_sha256']))} \"$TARGET\"" if operation.get("old_sha256") else ":",
            ]
            artifact = f'"$PATCH_DIR/{operation["artifact"]}"'
            if operation_name == "copy":
                lines.append(f"cp {artifact} \"$TARGET\"")
            else:
                lines += [
                    'TMP="$TARGET.app-bundle-patch.$$"',
                    f"bspatch \"$TARGET\" \"$TMP\" {artifact}",
                    'mv "$TMP" "$TARGET"',
                ]
            lines += [
                f"chmod {int(operation['mode']):04o} \"$TARGET\"",
                f"check_digest {shell_literal(str(operation['new_sha256']))} \"$TARGET\"",
            ]
        elif operation_name == "chmod":
            lines += [
                f"check_digest {shell_literal(str(operation['old_sha256']))} \"$TARGET\"",
                f"chmod {int(operation['mode']):04o} \"$TARGET\"",
            ]
        else:
            raise ValueError(f"unknown operation {operation_name}")
        lines.append("")

    lines += [
        'if [ "${3-}" = "--resign" ]; then',
        '    codesign --force --deep --sign - "$DEST"',
        "fi",
        'echo "patched: $DEST"',
    ]
    script = output / "apply.sh"
    script.write_text("\n".join(lines) + "\n", encoding="utf-8")
    script.chmod(0o755)


def generate(old_root: Path, new_root: Path, output: Path, require_bsdiff: bool, no_bsdiff: bool) -> None:
    if not old_root.is_dir() or not new_root.is_dir():
        raise SystemExit("old and new inputs must be app-bundle directories")
    if output.exists():
        raise SystemExit(f"output already exists: {output}")

    bsdiff = None if no_bsdiff else shutil.which("bsdiff")
    if require_bsdiff and bsdiff is None:
        raise SystemExit("bsdiff not found; install it or omit --require-bsdiff")

    old_entries = snapshot(old_root)
    new_entries = snapshot(new_root)
    output.mkdir(parents=True)
    (output / "patches").mkdir()
    (output / "payload").mkdir()

    operations: list[dict[str, object]] = []
    patch_count = replacement_count = 0

    def add_remove(path: str) -> None:
        operations.append({"op": "remove", "path": path, "old_sha256": old_entries[path]["sha256"]})

    def add_new(path: str) -> None:
        entry = new_entries[path]
        entry_kind = str(entry["kind"])
        if entry_kind == "dir":
            operations.append({"op": "mkdir", "path": path, "mode": entry["mode"], "new_sha256": entry["sha256"]})
        elif entry_kind == "symlink":
            operations.append({"op": "symlink", "path": path, "target": entry["target"], "new_sha256": entry["sha256"]})
        else:
            artifact_id = f"{len(operations):05d}"
            artifact = f"payload/{artifact_id}.bin"
            copy_artifact(new_root / path, output / artifact)
            operations.append({
                "op": "copy", "path": path, "artifact": artifact,
                "mode": entry["mode"], "new_sha256": entry["sha256"],
            })

    old_paths = set(old_entries)
    new_paths = set(new_entries)
    removed = old_paths - new_paths
    added = new_paths - old_paths

    for path in sorted(removed, key=lambda value: (-depth(value), value)):
        add_remove(path)

    for path in sorted(old_paths & new_paths):
        old_entry, new_entry = old_entries[path], new_entries[path]
        if old_entry["kind"] != new_entry["kind"]:
            add_remove(path)
            added.add(path)
            continue
        if old_entry["kind"] == "symlink" and old_entry["target"] != new_entry["target"]:
            add_remove(path)
            added.add(path)
            continue
        if old_entry["kind"] == "file" and old_entry["sha256"] != new_entry["sha256"]:
            artifact_id = f"{len(operations):05d}"
            patch_path = output / "patches" / f"{artifact_id}.bsdiff"
            use_patch = bsdiff is not None
            if use_patch:
                subprocess.run([bsdiff, str(old_root / path), str(new_root / path), str(patch_path)], check=True)
                if patch_path.stat().st_size >= (new_root / path).stat().st_size:
                    patch_path.unlink()
                    use_patch = False
            if use_patch:
                artifact = f"patches/{artifact_id}.bsdiff"
                patch_count += 1
                operation_name = "patch"
            else:
                artifact = f"payload/{artifact_id}.bin"
                copy_artifact(new_root / path, output / artifact)
                replacement_count += 1
                operation_name = "copy"
            operations.append({
                "op": operation_name, "path": path, "artifact": artifact,
                "old_sha256": old_entry["sha256"], "new_sha256": new_entry["sha256"],
                "mode": new_entry["mode"],
            })
        elif old_entry["kind"] in {"file", "dir"} and old_entry["mode"] != new_entry["mode"]:
            operations.append({
                "op": "chmod", "path": path, "old_sha256": old_entry["sha256"],
                "new_sha256": new_entry["sha256"], "mode": new_entry["mode"],
            })

    for path in sorted(added, key=lambda value: (depth(value), value)):
        add_new(path)

    manifest = {
        "format": 1,
        "old_bundle": old_root.name,
        "new_bundle": new_root.name,
        "operations": operations,
        "summary": {
            "removed": len(removed),
            "added": len(added),
            "binary_patches": patch_count,
            "full_replacements": replacement_count,
        },
    }
    (output / "manifest.json").write_text(json.dumps(manifest, indent=2, sort_keys=True) + "\n", encoding="utf-8")
    emit_apply_script(output, operations)
    print(json.dumps(manifest["summary"], sort_keys=True))
    if bsdiff is None and not no_bsdiff and replacement_count:
        print("warning: bsdiff not found; changed files used full replacements", file=sys.stderr)


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("old_bundle", type=Path)
    parser.add_argument("new_bundle", type=Path)
    parser.add_argument("output", type=Path)
    parser.add_argument("--require-bsdiff", action="store_true", help="fail instead of using full replacements")
    parser.add_argument("--no-bsdiff", action="store_true", help="use full replacements; useful for testing")
    args = parser.parse_args()
    if args.require_bsdiff and args.no_bsdiff:
        parser.error("--require-bsdiff and --no-bsdiff are mutually exclusive")
    try:
        generate(args.old_bundle, args.new_bundle, args.output, args.require_bsdiff, args.no_bsdiff)
    except ValueError as error:
        parser.error(str(error))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
