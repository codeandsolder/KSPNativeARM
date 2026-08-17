#!/usr/bin/env python3
"""Remove Unity's per-workspace debug identities from a UGUI probe DLL.

Unity 2021 embeds a PE timestamp, a managed metadata GUID, and a CodeView/PDB
record containing the temporary reconstruction path.  They change every fresh
probe build but have no bearing on the runtime assembly.  Canonicalizing them,
together with the installer's fixed-length probe workspace, lets the retained
ABI bridge apply to a fresh build reproducibly.  The fixed path length matters
because it also determines structural pointers into the debug tail.
"""

from __future__ import annotations

import argparse
import struct
from pathlib import Path


def u16(data: bytes | bytearray, offset: int) -> int:
    return struct.unpack_from("<H", data, offset)[0]


def u32(data: bytes | bytearray, offset: int) -> int:
    return struct.unpack_from("<I", data, offset)[0]


def normalize(path: Path) -> None:
    data = bytearray(path.read_bytes())
    if data[:2] != b"MZ":
        raise ValueError("not a PE file")
    pe = u32(data, 0x3C)
    if data[pe : pe + 4] != b"PE\0\0":
        raise ValueError("missing PE signature")

    section_count = u16(data, pe + 6)
    optional_size = u16(data, pe + 20)
    optional = pe + 24
    magic = u16(data, optional)
    if magic not in (0x10B, 0x20B):
        raise ValueError(f"unsupported PE optional-header magic {magic:#x}")

    sections: list[tuple[int, int, int, int]] = []
    for index in range(section_count):
        section = optional + optional_size + index * 40
        virtual_size, virtual_address, raw_size, raw_offset = struct.unpack_from(
            "<IIII", data, section + 8
        )
        sections.append((virtual_address, virtual_size, raw_offset, raw_size))

    def rva_to_offset(rva: int) -> int:
        for virtual_address, virtual_size, raw_offset, raw_size in sections:
            if virtual_address <= rva < virtual_address + max(virtual_size, raw_size):
                return raw_offset + rva - virtual_address
        raise ValueError(f"RVA {rva:#x} is outside the PE sections")

    # IMAGE_FILE_HEADER.TimeDateStamp.
    data[pe + 8 : pe + 12] = b"\0" * 4

    # IMAGE_DEBUG_DIRECTORY.TimeDateStamp.  Unity writes this beside the
    # CodeView record, before the record's section tail.
    data_directory = optional + (96 if magic == 0x10B else 112)
    debug_rva, debug_size = struct.unpack_from("<II", data, data_directory + 6 * 8)
    if debug_rva:
        if debug_size % 28:
            raise ValueError("invalid PE debug-directory size")
        debug = rva_to_offset(debug_rva)
        for entry in range(debug_size // 28):
            offset = debug + entry * 28
            data[offset + 4 : offset + 8] = b"\0" * 4

    # The first GUID heap entry is the managed module MVID.  Zeroing the whole
    # heap is safe here because this intermediate DLL is immediately converted
    # to the audited legacy assembly by BSDIFF.
    cli_rva = u32(data, data_directory + 14 * 8)
    if not cli_rva:
        raise ValueError("missing CLR header")
    cli = rva_to_offset(cli_rva)
    metadata = rva_to_offset(u32(data, cli + 8))
    if data[metadata : metadata + 4] != b"BSJB":
        raise ValueError("missing CLR metadata signature")
    version_length = u32(data, metadata + 12)
    streams = metadata + 16 + version_length
    streams = (streams + 3) & ~3
    stream_count = u16(data, streams + 2)
    cursor = streams + 4
    guid_stream: tuple[int, int] | None = None
    for _ in range(stream_count):
        offset, size = struct.unpack_from("<II", data, cursor)
        cursor += 8
        end = data.index(0, cursor)
        name = bytes(data[cursor:end])
        cursor = (end + 4) & ~3
        if name == b"#GUID":
            guid_stream = (metadata + offset, size)
    if guid_stream is None:
        raise ValueError("missing CLR GUID heap")
    guid_offset, guid_size = guid_stream
    data[guid_offset : guid_offset + guid_size] = b"\0" * guid_size

    # The CodeView record and its PDB checksum sit in the final portion of the
    # containing section.  Remove the entire tail so varying absolute paths,
    # GUIDs, timestamps, and checksums cannot affect the bridge input.
    codeview = data.find(b"RSDS")
    if codeview < 0 or data.find(b"RSDS", codeview + 1) >= 0:
        raise ValueError("expected exactly one CodeView RSDS record")
    for _, _, raw_offset, raw_size in sections:
        if raw_offset <= codeview < raw_offset + raw_size:
            data[codeview : raw_offset + raw_size] = b"\0" * (raw_offset + raw_size - codeview)
            break
    else:
        raise ValueError("CodeView record is outside the PE sections")

    path.write_bytes(data)


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("assembly", type=Path)
    args = parser.parse_args()
    normalize(args.assembly)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
