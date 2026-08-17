#!/usr/bin/env python3
"""Recover one PQS shader's Windows DXBC, HLSL, SPIR-V, and MSL."""

import argparse
import json
import shutil
import subprocess
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

from extract_unity_dxbc import extract


ROOT = Path(__file__).resolve().parents[1]
DEFAULT_WINDOWS_DATA = Path.home() / (
    "Library/Application Support/CrossOver/Bottles/KSP (Steam)/drive_c/"
    "Program Files (x86)/Steam/steamapps/common/Kerbal Space Program/KSP_x64_Data"
)


def _pick(inventory: list[dict], folder: str) -> dict:
    matches = [item for item in inventory if item["folder"] == folder]
    if len(matches) != 1:
        raise ValueError(f"expected one inventory entry for {folder!r}, found {len(matches)}")
    return matches[0]


def _run(command: list[str]) -> None:
    result = subprocess.run(command, capture_output=True, text=True)
    if result.returncode:
        detail = result.stderr.strip() or result.stdout.strip()
        raise RuntimeError(f"{Path(command[0]).name} failed: {detail}")


def recover(folder: str, source: Path, output: Path, jobs: int) -> dict:
    inventory = json.loads((output / "inventory.json").read_text())
    item = _pick(inventory, folder)
    asset = source / Path(item["source_asset"]).name
    if not asset.is_file():
        raise FileNotFoundError(asset)

    target = output / folder / "windows-dxbc"
    bytecode = target / "bytecode"
    manifest_path = target / "manifest.json"
    if not manifest_path.exists():
        bytecode.mkdir(parents=True, exist_ok=True)
        if any(bytecode.iterdir()):
            raise RuntimeError(f"incomplete extraction has no manifest: {bytecode}")
        extract(asset, item["path_id"], bytecode)
        (bytecode / "manifest.json").replace(manifest_path)

    manifest = json.loads(manifest_path.read_text())
    inputs = [bytecode / entry["file"] for entry in manifest]
    missing = [str(path) for path in inputs if not path.is_file()]
    if missing:
        raise RuntimeError(f"manifest references missing bytecode: {missing[0]}")

    ruri = shutil.which("ruri-shader-decompiler")
    spirv_cross = shutil.which("spirv-cross")
    if not ruri or not spirv_cross:
        raise RuntimeError("ruri-shader-decompiler and spirv-cross must be on PATH")

    hlsl = target / "hlsl"
    msl = target / "msl"
    debug = target / "spirv-debug"
    for path in (hlsl, msl, debug):
        path.mkdir(parents=True, exist_ok=True)

    def decompile(path: Path) -> None:
        stem = path.stem
        hlsl_path = hlsl / f"{stem}.hlsl"
        msl_path = msl / f"{stem}.metal"
        dump = debug / stem
        spirv = dump / f"{stem}.03.after-symbol-injection.spv"
        if hlsl_path.is_file() and msl_path.is_file() and spirv.is_file():
            return
        _run([ruri, str(path), str(hlsl_path), "--format", "dxbc", "--debug-dump", str(dump)])
        _run([spirv_cross, str(spirv), "--msl", "--msl-version", "23000", "--output", str(msl_path)])

    with ThreadPoolExecutor(max_workers=jobs) as pool:
        list(pool.map(decompile, inputs))

    summary = {
        "shader_name": item["shader_name"],
        "source_asset": str(asset),
        "path_id": item["path_id"],
        "programs": len(inputs),
        "dxbc": len(list(bytecode.glob("*.dxbc"))),
        "hlsl": len(list(hlsl.glob("*.hlsl"))),
        "msl": len(list(msl.glob("*.metal"))),
        "spirv_debug_files": len(list(debug.glob("**/*"))),
    }
    (target / "summary.json").write_text(json.dumps(summary, indent=2) + "\n")
    return summary


def _self_test() -> None:
    inventory = [{"folder": "one"}, {"folder": "two"}]
    assert _pick(inventory, "two")["folder"] == "two"
    try:
        _pick(inventory, "missing")
    except ValueError:
        pass
    else:
        raise AssertionError("missing shader was accepted")


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("folder", nargs="?")
    parser.add_argument("--source", type=Path, default=DEFAULT_WINDOWS_DATA)
    parser.add_argument("--output", type=Path, default=ROOT / "build/PQS-Shaders")
    parser.add_argument("--jobs", type=int, default=4)
    parser.add_argument("--self-test", action="store_true")
    args = parser.parse_args()
    if args.self_test:
        _self_test()
        return
    if not args.folder:
        parser.error("folder is required")
    if args.jobs < 1:
        parser.error("--jobs must be at least 1")
    print(json.dumps(recover(args.folder, args.source, args.output, args.jobs), indent=2))


if __name__ == "__main__":
    main()
