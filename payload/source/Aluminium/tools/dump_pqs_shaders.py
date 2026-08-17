#!/usr/bin/env python3
"""Dump every stock KSP PQS shader and the recovered Windows decompilation."""

import argparse
import hashlib
import json
import re
import shutil
import struct
from pathlib import Path

import UnityPy
import lz4.block

ROOT = Path(__file__).resolve().parents[1]
DEFAULT_KSP = Path.home() / "Library/Application Support/Steam/steamapps/common/Kerbal Space Program"
PROGRAM_FIELDS = {
    "progVertex": "vertex",
    "progFragment": "fragment",
    "progGeometry": "geometry",
    "progHull": "hull",
    "progDomain": "domain",
}


def _sha256(data: bytes) -> str:
    return hashlib.sha256(data).hexdigest()


def _slug(name: str) -> str:
    return re.sub(r"[^a-z0-9]+", "-", name.lower()).strip("-")


def _i32(data: bytes, offset: int) -> tuple[int, int]:
    return struct.unpack_from("<i", data, offset)[0], offset + 4


def _string(data: bytes, offset: int) -> tuple[str, int]:
    size, offset = _i32(data, offset)
    return data[offset : offset + size].decode(), (offset + size + 3) & ~3


def _program(data: bytes, offset: int) -> dict:
    version, offset = _i32(data, offset)
    program_type, offset = _i32(data, offset)
    offset += 12
    if version >= 201608170:
        offset += 4
    keyword_count, offset = _i32(data, offset)
    keywords = []
    for _ in range(keyword_count):
        keyword, offset = _string(data, offset)
        keywords.append(keyword)
    local_keywords = []
    if 201806140 <= version < 202012090:
        keyword_count, offset = _i32(data, offset)
        for _ in range(keyword_count):
            keyword, offset = _string(data, offset)
            local_keywords.append(keyword)
    size, offset = _i32(data, offset)
    return {
        "version": version,
        "program_type": program_type,
        "keywords": keywords,
        "local_keywords": local_keywords,
        "code": data[offset : offset + size],
    }


def _stages(shader) -> dict[int, str]:
    result = {}
    for subshader in shader.m_ParsedForm.m_SubShaders:
        for shader_pass in subshader.m_Passes:
            for field, stage in PROGRAM_FIELDS.items():
                for subprogram in getattr(shader_pass, field).m_SubPrograms:
                    result.setdefault(subprogram.m_BlobIndex, stage)
    return result


def _dump_programs(shader, output: Path) -> list[dict]:
    stage_by_index = _stages(shader)
    compressed = bytes(shader.compressedBlob)
    manifest = []
    for platform_index, platform in enumerate(shader.platforms):
        platform_output = output / f"platform-{platform}"
        platform_output.mkdir(parents=True)
        for segment, source_offset in enumerate(shader.offsets[platform_index]):
            compressed_size = shader.compressedLengths[platform_index][segment]
            decompressed_size = shader.decompressedLengths[platform_index][segment]
            data = lz4.block.decompress(
                compressed[source_offset : source_offset + compressed_size],
                uncompressed_size=decompressed_size,
            )
            (platform_output / f"segment-{segment:03d}.bin").write_bytes(data)
            count, table = _i32(data, 0)
            for index in range(count):
                program_offset, table = _i32(data, table)
                record_size, table = _i32(data, table)
                program_segment, table = _i32(data, table)
                if program_segment != segment:
                    continue
                item = _program(data, program_offset)
                code = item.pop("code")
                stage = stage_by_index.get(index, "unknown")
                extension = "glsl" if code.lstrip().startswith(b"#") else "bin"
                filename = f"{index:03d}-{stage}.{extension}"
                (platform_output / filename).write_bytes(code)
                manifest.append({
                    "index": index,
                    "platform": platform,
                    "segment": segment,
                    "stage": stage,
                    "file": f"platform-{platform}/{filename}",
                    "record_size": record_size,
                    "byte_count": len(code),
                    "sha256": _sha256(code),
                    **item,
                })
    (output / "manifest.json").write_text(json.dumps(manifest, indent=2) + "\n")
    return manifest


def _donors() -> dict[str, Path]:
    result = {}
    for path in (ROOT / "unity/Assets/Aluminium").glob("*.shader"):
        match = re.search(r'^\s*Shader\s+"Metal/(Terrain/PQS/[^"]+)"', path.read_text(errors="replace"), re.MULTILINE)
        if match:
            result[match.group(1).strip()] = path
    return result


def _dump_shader(asset: Path, obj, output: Path, donor: Path | None) -> dict:
    shader = obj.read()
    name = shader.m_ParsedForm.m_Name.strip()
    folder = output / _slug(name.removeprefix("Terrain/PQS/"))
    stock = folder / "stock-macos"
    stock.mkdir(parents=True)

    compressed = bytes(shader.compressedBlob)
    raw = obj.get_raw_data()
    metadata = obj.read_typetree()
    metadata["compressedBlob"] = {
        "file": "compressed-programs.bin",
        "byte_count": len(compressed),
        "sha256": _sha256(compressed),
    }
    (stock / "compressed-programs.bin").write_bytes(compressed)
    (stock / "serialized-object.bin").write_bytes(raw)
    (stock / "metadata.json").write_text(json.dumps({
        "shader_name": name,
        "source_asset": str(asset),
        "path_id": obj.path_id,
        "serialized_object": {
            "file": "serialized-object.bin",
            "byte_count": len(raw),
            "sha256": _sha256(raw),
        },
        "type_tree": metadata,
    }, indent=2) + "\n")
    programs = _dump_programs(shader, stock / "programs")

    if donor:
        shutil.copy2(donor, folder / "Aluminium-donor.shader")
        meta = Path(f"{donor}.meta")
        if meta.exists():
            shutil.copy2(meta, folder / "Aluminium-donor.shader.meta")

    return {
        "shader_name": name,
        "folder": folder.name,
        "source_asset": str(asset),
        "path_id": obj.path_id,
        "platforms": list(shader.platforms),
        "stock_programs": sum(item["byte_count"] > 0 for item in programs),
        "stock_program_records": len(programs),
        "donor_source": str(donor) if donor else None,
        "windows_dxbc_programs": 0,
    }


def _readme(inventory: list[dict], ksp: Path) -> str:
    rows = ["| Stock shader | Asset | Path ID | GLCore sources | Serialized records | Windows DXBC programs |", "|---|---:|---:|---:|---:|---:|"]
    for item in inventory:
        rows.append(
            f'| [{item["shader_name"]}]({item["folder"]}) | {Path(item["source_asset"]).name} | '
            f'{item["path_id"]} | {item["stock_programs"]} | {item["stock_program_records"]} | '
            f'{item["windows_dxbc_programs"]} |'
        )
    return "\n".join([
        "# KSP PQS shader dump",
        "",
        f"Stock source: `{ksp}`",
        "",
        "Each shader folder contains the complete serialized Unity metadata, raw object, compressed program blob,",
        "decompressed platform segments, every GLCore variant, and the current Aluminium donor source.",
        "Run `recover_pqs_windows.py <folder>` for each inventory entry to add Windows DXBC, named Ruri HLSL,",
        "intermediate SPIR-V and reports, and SPIRV-Cross MSL for every available Windows variant.",
        "",
        *rows,
        "",
    ])


def _self_test() -> None:
    prefix = struct.pack("<ii", 201806140, 6) + bytes(16)
    keyword = struct.pack("<i", 3) + b"FOO\0"
    code = b"#version 330\n"
    parsed = _program(prefix + struct.pack("<i", 1) + keyword + struct.pack("<ii", 0, len(code)) + code, 0)
    assert parsed["keywords"] == ["FOO"]
    assert parsed["code"] == code
    assert _slug("PQS Main - Extras") == "pqs-main-extras"


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--ksp", type=Path, default=DEFAULT_KSP)
    parser.add_argument("--output", type=Path, default=ROOT / "build/PQS-Shaders")
    parser.add_argument("--self-test", action="store_true")
    args = parser.parse_args()
    if args.self_test:
        _self_test()
        return
    if args.output.exists() and any(args.output.iterdir()):
        raise ValueError(f"output directory is not empty: {args.output}")
    args.output.mkdir(parents=True, exist_ok=True)

    data = args.ksp / "KSP.app/Contents/Resources/Data"
    assets = [data / "resources.assets", data / "sharedassets9.assets"]
    donors = _donors()
    inventory = []
    for asset in assets:
        for obj in UnityPy.load(str(asset)).objects:
            if obj.type.name != "Shader":
                continue
            shader = obj.read()
            name = shader.m_ParsedForm.m_Name.strip()
            if name.startswith("Terrain/PQS/"):
                inventory.append(_dump_shader(asset, obj, args.output, donors.get(name)))
    inventory.sort(key=lambda item: item["shader_name"])

    shutil.copy2(ROOT / "Config/00-stock.cfg", args.output / "Aluminium-00-stock.cfg")
    (args.output / "inventory.json").write_text(json.dumps(inventory, indent=2) + "\n")
    (args.output / "README.md").write_text(_readme(inventory, args.ksp))
    print(f"Dumped {len(inventory)} PQS shaders to {args.output}")


if __name__ == "__main__":
    main()
