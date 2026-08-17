#!/usr/bin/env python3
"""Reject stock donor bundles that regress KSP's facility currency header."""

import argparse
from pathlib import Path

import UnityPy


ROOT = Path(__file__).resolve().parents[1]
SHADER_NAME = "Metal/UI/KSP/Default (Transparent +2)"
EVA_CANOPY_SHADER_NAME = "Metal/KSP/Bumped Specular (Stencil)"


def validate_reverse_alpha_surface_sources() -> None:
    failures = []
    for path in sorted((ROOT / "unity/Assets/Aluminium").glob("*.shader")):
        source = path.read_text(errors="replace")
        if "Blend OneMinusSrcAlpha SrcAlpha" not in source:
            continue
        for line_number, line in enumerate(source.splitlines(), 1):
            if "#pragma surface" in line and "keepalpha" not in line:
                failures.append(f"{path.name}:{line_number}")
    if failures:
        raise SystemExit(
            "reverse-alpha surface shaders must preserve _PlanetOpacity with "
            "keepalpha: " + ", ".join(failures)
        )
    print("validated reverse-alpha surface shaders: keepalpha present")


def validate_eva_canopy_shader(environment) -> None:
    matches = []
    for obj in environment.objects:
        if obj.type.name != "Shader":
            continue
        shader = obj.read()
        if shader.m_ParsedForm.m_Name == EVA_CANOPY_SHADER_NAME:
            matches.append(shader)
    if len(matches) != 1:
        raise SystemExit(
            f"expected exactly one {EVA_CANOPY_SHADER_NAME!r} shader, "
            f"found {len(matches)}"
        )

    parsed = matches[0].m_ParsedForm
    properties = {item.m_Name for item in parsed.m_PropInfo.m_Props}
    required = {"_MainTex", "_BumpMap", "_CutoffMap"}
    if not required.issubset(properties):
        raise SystemExit(
            f"{EVA_CANOPY_SHADER_NAME!r} lacks maps: "
            + ", ".join(sorted(required - properties))
        )

    passes = [item for subshader in parsed.m_SubShaders for item in subshader.m_Passes]
    if len(passes) != 1:
        raise SystemExit(f"{EVA_CANOPY_SHADER_NAME!r} must have one fabric pass")
    shader_pass = passes[0]
    if shader_pass.m_State.culling.val != 0.0 or shader_pass.m_State.zWrite.val != 1.0:
        raise SystemExit(
            f"{EVA_CANOPY_SHADER_NAME!r} must compile Cull Off and ZWrite On"
        )
    if not shader_pass.progVertex.m_SubPrograms or not shader_pass.progFragment.m_SubPrograms:
        raise SystemExit(f"{EVA_CANOPY_SHADER_NAME!r} has missing compiled programs")
    print("validated EVA canopy shader: three maps, Cull Off, ZWrite On")


def validate(path: Path) -> None:
    validate_reverse_alpha_surface_sources()
    environment = UnityPy.load(str(path))
    validate_eva_canopy_shader(environment)
    matches = []
    for obj in environment.objects:
        if obj.type.name != "Shader":
            continue
        shader = obj.read()
        if shader.m_ParsedForm.m_Name == SHADER_NAME:
            matches.append(shader)

    if len(matches) != 1:
        raise SystemExit(
            f"{path}: expected exactly one {SHADER_NAME!r} shader, found {len(matches)}"
        )

    parsed = matches[0].m_ParsedForm
    if len(parsed.m_SubShaders) != 1 or len(parsed.m_SubShaders[0].m_Passes) != 1:
        raise SystemExit(f"{path}: {SHADER_NAME!r} has an unexpected pass layout")

    zwrite = parsed.m_SubShaders[0].m_Passes[0].m_State.zWrite
    if zwrite.name != "<noninit>" or zwrite.val != 1.0:
        raise SystemExit(
            f"{path}: {SHADER_NAME!r} must compile with constant ZWrite On; "
            f"found name={zwrite.name!r}, value={zwrite.val!r}"
        )

    print(f"validated {SHADER_NAME}: ZWrite On")


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("bundle", type=Path)
    args = parser.parse_args()
    validate(args.bundle)


if __name__ == "__main__":
    main()
