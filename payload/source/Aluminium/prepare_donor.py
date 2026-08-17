#!/usr/bin/env python3
import argparse
import io
import shutil
import tarfile
import tempfile
from pathlib import Path, PurePosixPath


ROOT = Path(__file__).resolve().parent
UNITY_2019_REFERENCES = ROOT.parent / "Unity2019ShaderReferences"


def extract_shader_sources(package: Path, source_prefix: str, destination: Path) -> int:
    prefix = PurePosixPath(source_prefix).parts
    count = 0
    with tarfile.open(package, "r:gz") as archive:
        members = {member.name: member for member in archive.getmembers()}
        for name, member in members.items():
            if not name.endswith("/pathname"):
                continue
            path_file = archive.extractfile(member)
            if path_file is None:
                continue
            asset_path = PurePosixPath(path_file.read().decode().strip())
            if asset_path.parts[: len(prefix)] != prefix or asset_path.suffix not in {
                ".shader",
                ".cginc",
            }:
                continue
            if asset_path.is_absolute() or ".." in asset_path.parts:
                raise ValueError("unsafe package path: " + str(asset_path))

            relative = Path(*asset_path.parts[len(prefix) :])
            target = destination / relative
            asset_name = name[: -len("pathname")] + "asset"
            asset = archive.extractfile(members[asset_name])
            if asset is None:
                raise ValueError("missing asset for " + str(asset_path))
            target.parent.mkdir(parents=True, exist_ok=True)
            with target.open("wb") as output:
                shutil.copyfileobj(asset, output)
            count += 1
    return count


def prepare() -> None:
    assets = ROOT / "unity/Assets"
    required = (
        UNITY_2019_REFERENCES / "builtin-shaders/DefaultResourcesExtra",
        UNITY_2019_REFERENCES / "PartTools",
        UNITY_2019_REFERENCES
        / "textmeshpro/package/Package Resources/TMP Essential Resources.unitypackage",
    )
    for reference in required:
        if not reference.exists():
            raise FileNotFoundError(f"missing Unity 2019 shader reference: {reference}")

    shutil.copytree(
        UNITY_2019_REFERENCES / "builtin-shaders/DefaultResourcesExtra",
        assets / "BuiltinShaders",
        dirs_exist_ok=True,
    )
    shutil.copytree(
        UNITY_2019_REFERENCES / "PartTools",
        assets / "PartTools",
        dirs_exist_ok=True,
    )
    parttools = sum(
        path.suffix in {".shader", ".cginc"}
        for path in (assets / "PartTools").rglob("*")
        if path.is_file()
    )
    textmesh = extract_shader_sources(
        UNITY_2019_REFERENCES
        / "textmeshpro/package/Package Resources/TMP Essential Resources.unitypackage",
        "Assets/TextMesh Pro",
        assets / "TextMeshPro",
    )
    builtins = len(list((assets / "BuiltinShaders").rglob("*.shader")))
    print(f"prepared {builtins} Unity, {parttools} PartTools, and {textmesh} TextMesh Pro sources")


def self_test() -> None:
    with tempfile.TemporaryDirectory(prefix="aluminium-prepare-") as directory:
        root = Path(directory)
        package = root / "test.unitypackage"
        with tarfile.open(package, "w:gz") as archive:
            for name, data in {
                "abc/pathname": b"Assets/Test/Visible.shader",
                "abc/asset": b'Shader "Test/Visible" {}',
                "def/pathname": b"Assets/Test/Ignored.png",
                "def/asset": b"png",
            }.items():
                info = tarfile.TarInfo(name)
                info.size = len(data)
                archive.addfile(info, io.BytesIO(data))
        output = root / "output"
        assert extract_shader_sources(package, "Assets/Test", output) == 1
        assert (output / "Visible.shader").read_bytes().startswith(b"Shader")
        assert not (output / "Ignored.png").exists()
    print("self-test passed")


def main() -> None:
    parser = argparse.ArgumentParser(description="Prepare the exact KSP Metal donor project")
    parser.add_argument("--self-test", action="store_true")
    args = parser.parse_args()
    self_test() if args.self_test else prepare()


if __name__ == "__main__":
    main()
