#!/usr/bin/env python3
"""Convert a DXBC RDEF chunk to Ruri.ShaderDecompiler symbol sidecars."""

import argparse
import json
import struct
from pathlib import Path


PARAM_TYPES = {1: "Bool", 2: "Int", 3: "Float", 19: "UInt"}
TEXTURE_DIMS = {4: 2, 8: 3, 9: 4, 5: 5, 10: 6}


def _cstring(data: bytes, offset: int) -> str:
    if not 0 <= offset < len(data):
        raise ValueError(f"invalid RDEF string offset {offset}")
    return data[offset : data.index(b"\0", offset)].decode("utf-8")


def _rdef(dxbc: bytes) -> bytes:
    if len(dxbc) < 32 or dxbc[:4] != b"DXBC":
        raise ValueError("not a DXBC container")
    count = struct.unpack_from("<I", dxbc, 28)[0]
    if 32 + count * 4 > len(dxbc):
        raise ValueError("truncated DXBC chunk table")
    chunks = []
    for offset in struct.unpack_from(f"<{count}I", dxbc, 32):
        if offset + 8 > len(dxbc):
            raise ValueError(f"invalid DXBC chunk offset {offset}")
        size = struct.unpack_from("<I", dxbc, offset + 4)[0]
        if offset + 8 + size > len(dxbc):
            raise ValueError("truncated DXBC chunk")
        if dxbc[offset : offset + 4] == b"RDEF":
            chunks.append(dxbc[offset + 8 : offset + 8 + size])
    if not chunks:
        raise ValueError("DXBC has no RDEF chunk")
    return chunks[-1]


def symbols(dxbc: bytes) -> dict:
    data = _rdef(dxbc)
    if len(data) < 24:
        raise ValueError("truncated RDEF header")
    cb_count, cb_offset, resource_count, resource_offset = struct.unpack_from("<4I", data)
    constant_buffers = []
    for index in range(cb_count):
        offset = cb_offset + index * 24
        name, variable_count, variable_offset, size, _, _ = struct.unpack_from("<6I", data, offset)
        vectors, matrices = [], []
        for variable_index in range(variable_count):
            offset = variable_offset + variable_index * 24
            variable_name, start, _, _, type_offset, _ = struct.unpack_from("<6I", data, offset)
            cls, kind, rows, columns, elements, _, _ = struct.unpack_from("<6HI", data, type_offset)
            item = {
                "Name": _cstring(data, variable_name),
                "NameIndex": -1,
                "Index": start,
                "ArraySize": elements,
                "Type": PARAM_TYPES.get(kind, "Float"),
                "RowCount": rows if cls in (2, 3) else columns,
                "ColumnCount": columns if cls in (2, 3) else 1,
                "IsMatrix": cls in (2, 3),
            }
            (matrices if item["IsMatrix"] else vectors).append(item)
        constant_buffers.append({
            "Name": _cstring(data, name),
            "NameIndex": -1,
            "MatrixParameters": matrices,
            "VectorParameters": vectors,
            # ponytail: KSP's injected RDEF is flat; add struct parsing if a future asset needs it.
            "StructParameters": [],
            "Size": size,
            "IsPartialCB": False,
        })

    resources = []
    for index in range(resource_count):
        offset = resource_offset + index * 32
        name, kind, _, dimension, _, binding, _, _ = struct.unpack_from("<8I", data, offset)
        resources.append((_cstring(data, name), kind, dimension, binding))
    samplers = {name: binding for name, kind, _, binding in resources if kind == 3}

    return {
        "VectorParameters": [],
        "MatrixParameters": [],
        "TextureParameters": [
            {
                "Name": name,
                "NameIndex": -1,
                "Index": binding,
                "SamplerIndex": samplers.get(f"sampler{name}", -1),
                "MultiSampled": False,
                "Dim": TEXTURE_DIMS.get(dimension, 0),
            }
            for name, kind, dimension, binding in resources if kind == 2
        ],
        "BufferParameters": [],
        "ConstantBufferParameters": constant_buffers,
        "BufferBindingParameters": [
            {"Name": name, "NameIndex": -1, "Index": binding, "ArraySize": 0}
            for name, kind, _, binding in resources if kind == 0
        ],
        "UAVParameters": [],
        "SamplerParameters": [
            {"Sampler": 0, "BindPoint": binding, "Name": name}
            for name, kind, _, binding in resources if kind == 3
        ],
        "DescriptorSetParameters": [],
        "EntryPoint": "main",
        "UsedMaterials": [],
    }


def _fixture() -> bytes:
    data = bytearray(120)

    def add_string(value: str) -> int:
        offset = len(data)
        data.extend(value.encode() + b"\0")
        while len(data) % 4:
            data.append(0)
        return offset

    cb_name = add_string("Globals")
    value_name = add_string("value")
    struct.pack_into("<6I", data, 0, 1, 24, 1, 48, 0, 0)
    struct.pack_into("<6I", data, 24, cb_name, 1, 80, 16, 0, 0)
    struct.pack_into("<8I", data, 48, cb_name, 0, 0, 0, 0, 2, 1, 0)
    struct.pack_into("<6I", data, 80, value_name, 0, 16, 0, 104, 0)
    struct.pack_into("<6HI", data, 104, 1, 3, 1, 4, 0, 0, 0)
    chunk = b"RDEF" + struct.pack("<I", len(data)) + data
    total = 36 + len(chunk)
    return b"DXBC" + bytes(16) + struct.pack("<III", 1, total, 1) + struct.pack("<I", 36) + chunk


def _self_test() -> None:
    result = symbols(_fixture())
    assert result["BufferBindingParameters"][0]["Index"] == 2
    assert result["ConstantBufferParameters"][0]["VectorParameters"][0]["Name"] == "value"


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("inputs", nargs="*", type=Path)
    parser.add_argument("--self-test", action="store_true")
    args = parser.parse_args()
    if args.self_test:
        _self_test()
        return
    if not args.inputs:
        parser.error("at least one DXBC input is required")
    for path in args.inputs:
        output = Path(f"{path}.metadata.json")
        output.write_text(json.dumps(symbols(path.read_bytes()), indent=2) + "\n")
        print(output)


if __name__ == "__main__":
    main()
