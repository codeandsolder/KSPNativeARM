#!/usr/bin/env python3
"""Remove two pathological ILSpy constructs from recovered Unity C# sources.

The transformations are deliberately narrow:

* expand identifier-only assignment chains ending in ``0.0``;
* delete exact opaque ``while (true)`` / constant ``switch`` no-op blocks when
  the switch constant is nonzero and the only case is ``case 0: continue``.

Without --apply, files are inspected but not changed.
"""

from __future__ import annotations

import argparse
import re
from pathlib import Path


CHAIN_LINE = re.compile(
    r"^(?P<indent>[ \t]*)(?P<expression>[A-Za-z_]\w*\s*=\s*\(.+=.+\));(?P<ending>\r?\n|$)",
    re.MULTILINE,
)
CHAIN_LAYER = re.compile(r"^(?P<name>[A-Za-z_]\w*)\s*=\s*\((?P<inner>.*)\)$")
CHAIN_END = re.compile(r"^(?P<name>[A-Za-z_]\w*)\s*=\s*0\.0$")

OPAQUE_NOOP = re.compile(
    r"(?m)"
    r"^(?P<indent>[ \t]*)while \(true\)\r?\n"
    r"(?P=indent)\{\r?\n"
    r"[ \t]+switch \((?P<constant>[1-9][0-9]*)\)\r?\n"
    r"[ \t]+\{\r?\n"
    r"[ \t]+case 0:\r?\n"
    r"[ \t]+continue;\r?\n"
    r"[ \t]+\}\r?\n"
    r"[ \t]+break;\r?\n"
    r"(?P=indent)\}\r?\n?"
)

OPAQUE_SWITCH = re.compile(
    r"(?m)"
    r"^(?P<indent>[ \t]*)switch \((?P<constant>[1-9][0-9]*)\)\r?\n"
    r"(?P=indent)\{\r?\n"
    r"[ \t]+case 0:\r?\n"
    r"[ \t]+continue;\r?\n"
    r"(?P=indent)\}\r?\n?"
)

UNREACHABLE_MEMBER_TOKEN = re.compile(
    r"(?m)"
    r"^(?P<indent>[ \t]*)if \(1 == 0\)\r?\n"
    r"(?P=indent)\{\r?\n"
    r"[ \t]+/\*OpCode not supported: LdMemberToken\*/;\r?\n"
    r"(?P=indent)\}\r?\n?"
)


def expand_chain(match: re.Match[str]) -> str:
    expression = match.group("expression")
    names: list[str] = []
    while layer := CHAIN_LAYER.fullmatch(expression):
        names.append(layer.group("name"))
        expression = layer.group("inner")
    end = CHAIN_END.fullmatch(expression)
    if end is None:
        return match.group(0)
    names.append(end.group("name"))
    if len(names) < 3:
        return match.group(0)
    indent = match.group("indent")
    newline = "\r\n" if match.group("ending") == "\r\n" else "\n"
    return "".join(f"{indent}{name} = 0.0;{newline}" for name in names)


def sanitize(text: str) -> tuple[str, int, int, int, int]:
    text, chain_count = CHAIN_LINE.subn(expand_chain, text)
    text, noop_count = OPAQUE_NOOP.subn("", text)
    text, switch_count = OPAQUE_SWITCH.subn("", text)
    text, member_token_count = UNREACHABLE_MEMBER_TOKEN.subn("", text)
    return text, chain_count, noop_count, switch_count, member_token_count


def iter_sources(paths: list[Path]):
    seen: set[Path] = set()
    for path in paths:
        if path.is_file():
            candidates = [path] if path.suffix == ".cs" else []
        elif path.is_dir():
            candidates = path.rglob("*.cs")
        else:
            raise FileNotFoundError(path)
        for source in candidates:
            source = source.resolve()
            if source not in seen:
                seen.add(source)
                yield source


def self_test() -> None:
    sample = (
        "\tfoo = (bar = (baz = 0.0));\n"
        "\twhile (true)\n"
        "\t{\n"
        "\t\tswitch (7)\n"
        "\t\t{\n"
        "\t\tcase 0:\n"
        "\t\t\tcontinue;\n"
        "\t\t}\n"
        "\t\tbreak;\n"
        "\t}\n"
        "\tif (1 == 0)\n"
        "\t{\n"
        "\t\t/*OpCode not supported: LdMemberToken*/;\n"
        "\t}\n"
    )
    expected = "\tfoo = 0.0;\n\tbar = 0.0;\n\tbaz = 0.0;\n"
    actual, chains, noops, switches, member_tokens = sanitize(sample)
    assert (actual, chains, noops, switches, member_tokens) == (expected, 1, 1, 0, 1)

    dangerous = sample.replace("switch (7)", "switch (0)")
    actual, chains, noops, switches, member_tokens = sanitize(dangerous)
    assert "while (true)" in actual and (chains, noops, switches, member_tokens) == (1, 0, 0, 1)

    short_switch = "\t\tswitch (2)\n\t\t{\n\t\tcase 0:\n\t\t\tcontinue;\n\t\t}\n"
    actual, chains, noops, switches, member_tokens = sanitize(short_switch)
    assert actual == "" and (chains, noops, switches, member_tokens) == (0, 0, 1, 0)


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("paths", nargs="*", type=Path)
    parser.add_argument("--apply", action="store_true", help="write changes")
    parser.add_argument("--self-test", action="store_true")
    parser.add_argument(
        "--verbose",
        action="store_true",
        help="report each changed source file (normally only print the total)",
    )
    args = parser.parse_args()

    if args.self_test:
        self_test()
        print("self-test passed")
        if not args.paths:
            return 0
    if not args.paths:
        parser.error("provide at least one C# file or source directory")

    changed = total_chains = total_noops = total_switches = total_member_tokens = 0
    for source in iter_sources(args.paths):
        original = source.read_text(encoding="utf-8-sig")
        cleaned, chains, noops, switches, member_tokens = sanitize(original)
        if cleaned == original:
            continue
        changed += 1
        total_chains += chains
        total_noops += noops
        total_switches += switches
        total_member_tokens += member_tokens
        if args.verbose:
            action = "updated" if args.apply else "would update"
            print(
                f"{action}: {source} (chains={chains}, opaque-noops={noops}, "
                f"opaque-switches={switches}, member-tokens={member_tokens})"
            )
        if args.apply:
            source.write_text(cleaned, encoding="utf-8", newline="")

    print(
        f"files={changed} chains={total_chains} opaque-noops={total_noops} "
        f"opaque-switches={total_switches} "
        f"member-tokens={total_member_tokens} "
        f"mode={'apply' if args.apply else 'check'}"
    )
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
