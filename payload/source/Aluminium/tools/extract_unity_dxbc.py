#!/usr/bin/env python3
"""Extract raw D3D11 shader programs from a Unity 2019 Shader asset."""

import argparse
import json
import struct
from pathlib import Path

import UnityPy
import lz4.block

from rdef_to_ruri_symbols import symbols as ruri_symbols


D3D11_PLATFORM = 4
PROGRAM_TYPES = {
    15: "vs_4_0",
    16: "vs_5_0",
    17: "ps_4_0",
    18: "ps_5_0",
    19: "gs_4_0",
    20: "gs_5_0",
    21: "hs_5_0",
    22: "ds_5_0",
}

PROGRAM_FIELDS = ("progVertex", "progFragment", "progGeometry", "progHull", "progDomain")


def _i32(data: bytes, offset: int) -> tuple[int, int]:
    return struct.unpack_from("<i", data, offset)[0], offset + 4


def _aligned_string(data: bytes, offset: int) -> tuple[str, int]:
    size, offset = _i32(data, offset)
    value = data[offset : offset + size].decode("utf-8")
    return value, (offset + size + 3) & ~3


def _parse_program(data: bytes, offset: int) -> dict:
    version, offset = _i32(data, offset)
    program_type, offset = _i32(data, offset)
    offset += 12
    if version >= 201608170:
        offset += 4

    keyword_count, offset = _i32(data, offset)
    keywords = []
    for _ in range(keyword_count):
        keyword, offset = _aligned_string(data, offset)
        keywords.append(keyword)

    local_keywords = []
    if 201806140 <= version < 202012090:
        keyword_count, offset = _i32(data, offset)
        for _ in range(keyword_count):
            keyword, offset = _aligned_string(data, offset)
            local_keywords.append(keyword)

    size, offset = _i32(data, offset)
    code = data[offset : offset + size]
    dxbc = code.find(b"DXBC")
    if dxbc < 0:
        raise ValueError(f"program type {program_type} has no DXBC payload")
    return {
        "version": version,
        "program_type": program_type,
        "keywords": keywords,
        "local_keywords": local_keywords,
        "code": code[dxbc:],
    }


def _shader_type(param_type: int) -> int:
    return {0: 3, 1: 2, 2: 19, 3: 1}.get(param_type, 3)


def _reflection(shader) -> dict[int, tuple[object, dict[int, str]]]:
    result = {}
    for subshader in shader.m_ParsedForm.m_SubShaders:
        for shader_pass in subshader.m_Passes:
            names = {index: name for name, index in shader_pass.m_NameIndices}
            for field in PROGRAM_FIELDS:
                for subprogram in getattr(shader_pass, field).m_SubPrograms:
                    result.setdefault(subprogram.m_BlobIndex, (subprogram, names))
    return result


def _rdef(subprogram, names: dict[int, str]) -> bytes:
    buffers = []
    for binding in subprogram.m_ConstantBufferBindings:
        buffer = subprogram.m_ConstantBuffers[binding.m_Index]
        variables = []
        for param in buffer.m_VectorParams:
            elements = param.m_ArraySize
            size = param.m_Dim * 4
            if elements:
                size = ((size + 15) & ~15) * elements
            variables.append(
                (names[param.m_NameIndex], param.m_Index, size, 1 if param.m_Dim > 1 else 0,
                 1, param.m_Dim, elements, _shader_type(param.m_Type))
            )
        for param in buffer.m_MatrixParams:
            elements = param.m_ArraySize
            size = param.m_RowCount * 16 * max(elements, 1)
            variables.append(
                (names[param.m_NameIndex], param.m_Index, size, 2,
                 param.m_RowCount, param.m_RowCount, elements, _shader_type(param.m_Type))
            )
        buffers.append((binding.m_Index, names[buffer.m_NameIndex], buffer.m_Size, sorted(variables, key=lambda v: v[1])))

    resources = [(name, 0, 0, 0, 0xFFFFFFFF, binding, 1, 0) for binding, name, _, _ in buffers]
    dimensions = {2: 4, 3: 8, 4: 9, 5: 5, 6: 10}
    samplers = {}
    for texture in subprogram.m_TextureParams:
        name = names[texture.m_NameIndex]
        resources.append((name, 2, 5, dimensions.get(texture.m_Dim, 0), 0xFFFFFFFF, texture.m_Index, 1, 0))
        if texture.m_SamplerIndex >= 0:
            samplers.setdefault(texture.m_SamplerIndex, f"sampler{name}")
    resources.extend((name, 3, 0, 0, 0, index, 1, 0) for index, name in samplers.items())

    payload = bytearray(24 + len(buffers) * 24 + len(resources) * 32)
    struct.pack_into("<6I", payload, 0, len(buffers), 24, len(resources), 24 + len(buffers) * 24, 0, 0)
    string_offsets = {}

    def string_offset(value: str) -> int:
        if value not in string_offsets:
            string_offsets[value] = len(payload)
            payload.extend(value.encode("utf-8") + b"\0")
            while len(payload) % 4:
                payload.append(0)
        return string_offsets[value]

    for index, (_, name, size, variables) in enumerate(buffers):
        variable_offset = len(payload)
        payload.extend(bytes(24 * len(variables)))
        type_offsets = []
        for variable in variables:
            type_offsets.append(len(payload))
            _, _, _, variable_class, rows, columns, elements, variable_type = variable
            payload.extend(struct.pack("<6HI", variable_class, variable_type, rows, columns, elements, 0, 0))
        for variable_index, variable in enumerate(variables):
            variable_name, start, variable_size, *_ = variable
            struct.pack_into(
                "<6I", payload, variable_offset + variable_index * 24,
                string_offset(variable_name), start, variable_size, 0, type_offsets[variable_index], 0,
            )
        struct.pack_into(
            "<6I", payload, 24 + index * 24,
            string_offset(name), len(variables), variable_offset, size, 0, 0,
        )

    resource_offset = 24 + len(buffers) * 24
    for index, resource in enumerate(resources):
        name, resource_type, return_type, dimension, samples, binding, count, flags = resource
        struct.pack_into(
            "<8I", payload, resource_offset + index * 32,
            string_offset(name), resource_type, return_type, dimension, samples, binding, count, flags,
        )
    return bytes(payload)


def _with_rdef(dxbc: bytes, rdef: bytes) -> bytes:
    if dxbc[:4] != b"DXBC":
        raise ValueError("not a DXBC container")
    chunk_count = struct.unpack_from("<I", dxbc, 28)[0]
    old_offsets = struct.unpack_from(f"<{chunk_count}I", dxbc, 32)
    chunks = []
    for offset in old_offsets:
        size = struct.unpack_from("<I", dxbc, offset + 4)[0]
        chunks.append(dxbc[offset : offset + 8 + size])
    chunks.append(b"RDEF" + struct.pack("<I", len(rdef)) + rdef)

    header_size = 32 + 4 * len(chunks)
    offsets = []
    cursor = header_size
    for chunk in chunks:
        offsets.append(cursor)
        cursor += len(chunk)
    header = b"DXBC" + bytes(16) + dxbc[20:24] + struct.pack("<II", cursor, len(chunks))
    return header + struct.pack(f"<{len(offsets)}I", *offsets) + b"".join(chunks)


def extract(asset: Path, path_id: int, output: Path) -> list[dict]:
    shader = next(
        (obj.read() for obj in UnityPy.load(str(asset)).objects if obj.path_id == path_id),
        None,
    )
    if shader is None:
        raise ValueError(f"path ID {path_id} not found in {asset}")
    if D3D11_PLATFORM not in shader.platforms:
        raise ValueError(f"shader has no D3D11 program: platforms={shader.platforms}")

    platform = shader.platforms.index(D3D11_PLATFORM)
    reflection = _reflection(shader)
    blob = bytes(shader.compressedBlob)
    programs = {}
    for segment, source_offset in enumerate(shader.offsets[platform]):
        compressed_size = shader.compressedLengths[platform][segment]
        decompressed_size = shader.decompressedLengths[platform][segment]
        data = lz4.block.decompress(
            blob[source_offset : source_offset + compressed_size],
            uncompressed_size=decompressed_size,
        )
        count, table = _i32(data, 0)
        entries = []
        for _ in range(count):
            program_offset, table = _i32(data, table)
            _, table = _i32(data, table)  # record length
            program_segment, table = _i32(data, table)
            entries.append((program_offset, program_segment))
        for index, (program_offset, program_segment) in enumerate(entries):
            if program_segment == segment:
                programs[index] = _parse_program(data, program_offset)

    output.mkdir(parents=True, exist_ok=True)
    manifest = []
    for index, program in sorted(programs.items()):
        stage = PROGRAM_TYPES.get(program["program_type"], f"type-{program['program_type']}")
        filename = f"{index:03d}-{stage}.dxbc"
        code = program.pop("code")
        if index in reflection:
            subprogram, names = reflection[index]
            code = _with_rdef(code, _rdef(subprogram, names))
        (output / filename).write_bytes(code)
        (output / f"{filename}.metadata.json").write_text(
            json.dumps(ruri_symbols(code), indent=2) + "\n"
        )
        manifest.append({"index": index, "file": filename, **program})
    (output / "manifest.json").write_text(json.dumps(manifest, indent=2) + "\n")
    return manifest


def _self_test() -> None:
    prefix = struct.pack("<ii", 201806140, 15) + bytes(16)
    keyword = struct.pack("<i", 3) + b"FOO" + b"\0"
    code = bytes(6) + b"DXBC" + bytes(12)
    record = prefix + struct.pack("<i", 1) + keyword + struct.pack("<ii", 0, len(code)) + code
    parsed = _parse_program(record, 0)
    assert parsed["program_type"] == 15
    assert parsed["keywords"] == ["FOO"]
    assert parsed["code"].startswith(b"DXBC")

    empty = b"DXBC" + bytes(16) + struct.pack("<III", 1, 44, 1) + struct.pack("<I", 36) + b"SHDR\0\0\0\0"
    patched = _with_rdef(empty, bytes(24))
    assert struct.unpack_from("<I", patched, 28)[0] == 2
    assert b"RDEF" in patched


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("asset", nargs="?", type=Path)
    parser.add_argument("path_id", nargs="?", type=int)
    parser.add_argument("output", nargs="?", type=Path)
    parser.add_argument("--self-test", action="store_true")
    args = parser.parse_args()
    if args.self_test:
        _self_test()
        return
    if None in (args.asset, args.path_id, args.output):
        parser.error("asset, path_id, and output are required")
    manifest = extract(args.asset, args.path_id, args.output)
    print(f"extracted {len(manifest)} DXBC programs to {args.output}")


if __name__ == "__main__":
    main()
