#!/usr/bin/env python3
import argparse
import hashlib
import json
import os
import plistlib
import shutil
import stat
import sys
import tempfile
from pathlib import Path


METAL = 16
OPENGL_CORE = 17
ORIGINAL_APIS = [OPENGL_CORE]
PATCHED_APIS = [METAL, OPENGL_CORE]
MOD_LINKS = (
    "000_Harmony",
    "000_KSPBurst",
    "KSPTextureLoader",
    "Kopernicus",
    "ModularFlightIntegrator",
    "ParallaxContinued",
    "Parallax_StockPlanetTextures",
    "Parallax_StockScatterTextures",
    "Parallax_StockTerrainTextures",
    "Shabby",
    "ModuleManager.4.2.3.dll",
)
MOD_LINK_DESTINATIONS = {
    # Load before KSPBurst while retaining the donor's canonical source folder.
    "KSPTextureLoader": "000_AluminiumTextureLoader",
}
BASE_MOD_LINKS = ("000_Harmony", "Shabby", "ModuleManager.4.2.3.dll")
MODULE_MANAGER_CACHES = (
    "ModuleManager.ConfigCache",
    "ModuleManager.ConfigSHA",
    "ModuleManager.Physics",
    "ModuleManager.TechTree",
)
ALUMINIUM_GAME_DATA_NAME = "000_Aluminium"
# These are intentionally disabled while Aluminium is deployed. They are moved
# recoverably into AluminiumState, never deleted.
MANAGED_DISABLED_GAME_DATA = ("TextureReplacer",)


class PortError(RuntimeError):
    pass


def sha256(path: Path) -> str:
    digest = hashlib.sha256()
    with path.open("rb") as source:
        for chunk in iter(lambda: source.read(1024 * 1024), b""):
            digest.update(chunk)
    return digest.hexdigest()


def load_asset(path: Path):
    try:
        import UnityPy
    except ImportError as error:
        raise PortError("UnityPy is required: python -m pip install -r requirements.txt") from error

    environment = UnityPy.load(str(path))
    if len(environment.files) != 1:
        raise PortError(f"Expected one serialized file in {path}, found {len(environment.files)}")
    asset = next(iter(environment.files.values()))
    settings = next(
        (obj for obj in asset.objects.values() if obj.type.name == "BuildSettings"),
        None,
    )
    if settings is None:
        raise PortError(f"BuildSettings not found in {path}")
    return asset, settings


def graphics_apis(path: Path) -> list[int]:
    _, settings = load_asset(path)
    return settings.read_typetree()["m_GraphicsAPIs"]


def write_graphics_apis(source: Path, destination: Path, apis: list[int]) -> None:
    asset, settings = load_asset(source)
    tree = settings.read_typetree()
    tree["m_GraphicsAPIs"] = apis
    settings.save_typetree(tree)
    destination.write_bytes(asset.save())
    os.chmod(destination, stat.S_IMODE(source.stat().st_mode))
    if graphics_apis(destination) != apis:
        raise PortError(f"Failed to verify graphics APIs in {destination}")


def info_plist_for(target: Path) -> Path:
    info = target.parents[2] / "Info.plist"
    if not info.is_file():
        raise PortError(f"KSP Info.plist not found at {info}")
    return info


def high_resolution_capable(path: Path):
    with path.open("rb") as source:
        return plistlib.load(source).get("NSHighResolutionCapable")


def write_high_resolution_capable(source: Path, destination: Path) -> None:
    with source.open("rb") as stream:
        info = plistlib.load(stream)
    info["NSHighResolutionCapable"] = False
    with destination.open("wb") as stream:
        plistlib.dump(info, stream, fmt=plistlib.FMT_BINARY, sort_keys=False)
    os.chmod(destination, stat.S_IMODE(source.stat().st_mode))
    if high_resolution_capable(destination) is not False:
        raise PortError(f"Failed to verify NSHighResolutionCapable in {destination}")


def atomic_copy(source: Path, destination: Path) -> None:
    destination.parent.mkdir(parents=True, exist_ok=True)
    descriptor, temporary_name = tempfile.mkstemp(prefix=".aluminium-", dir=destination.parent)
    os.close(descriptor)
    temporary = Path(temporary_name)
    try:
        shutil.copy2(source, temporary)
        os.replace(temporary, destination)
    finally:
        temporary.unlink(missing_ok=True)


def atomic_json(data: dict, destination: Path) -> None:
    destination.parent.mkdir(parents=True, exist_ok=True)
    descriptor, temporary_name = tempfile.mkstemp(prefix=".aluminium-", dir=destination.parent)
    os.close(descriptor)
    temporary = Path(temporary_name)
    try:
        temporary.write_text(json.dumps(data, indent=2) + "\n")
        os.replace(temporary, destination)
    finally:
        temporary.unlink(missing_ok=True)


def patch_target(target: Path, state_dir: Path) -> dict:
    info = info_plist_for(target)
    current_apis = graphics_apis(target)
    backup = state_dir / "globalgamemanagers.original"
    info_backup = state_dir / "Info.plist.original"
    metadata_path = state_dir / "metadata.json"
    if current_apis == PATCHED_APIS:
        if not backup.exists() or not metadata_path.exists():
            raise PortError("File is already Metal-patched, but no safe backup is available")
        metadata = json.loads(metadata_path.read_text())
        if sha256(target) != metadata["patched_sha256"] or sha256(backup) != metadata["original_sha256"]:
            raise PortError("Existing Metal patch state failed checksum verification")
        if "info_original_sha256" not in metadata:
            original_info_hash = sha256(info)
            if not info_backup.exists():
                shutil.copy2(info, info_backup)
            elif sha256(info_backup) != original_info_hash:
                raise PortError("Existing Info.plist backup does not match this KSP build")
            descriptor, temporary_name = tempfile.mkstemp(prefix=".Info.plist-", dir=info.parent)
            os.close(descriptor)
            temporary = Path(temporary_name)
            try:
                write_high_resolution_capable(info, temporary)
                metadata.update(
                    info_original_sha256=original_info_hash,
                    info_patched_sha256=sha256(temporary),
                    ns_high_resolution_capable=False,
                )
                atomic_json(metadata, metadata_path)
                os.replace(temporary, info)
            finally:
                temporary.unlink(missing_ok=True)
        elif (
            sha256(info) != metadata["info_patched_sha256"]
            or sha256(info_backup) != metadata["info_original_sha256"]
            or high_resolution_capable(info) is not False
        ):
            raise PortError("Existing Info.plist patch state failed checksum verification")
        return {"status": "already-patched", "sha256": metadata["patched_sha256"]}
    if current_apis != ORIGINAL_APIS:
        raise PortError(f"Refusing to patch unexpected graphics API list: {current_apis}")

    state_dir.mkdir(parents=True, exist_ok=True)
    original_hash = sha256(target)
    if backup.exists() and sha256(backup) != original_hash:
        raise PortError("Existing backup does not match this KSP build")
    if not backup.exists():
        shutil.copy2(target, backup)
    original_info_hash = sha256(info)
    if info_backup.exists() and sha256(info_backup) != original_info_hash:
        raise PortError("Existing Info.plist backup does not match this KSP build")
    if not info_backup.exists():
        shutil.copy2(info, info_backup)

    descriptor, temporary_name = tempfile.mkstemp(prefix=".globalgamemanagers-", dir=target.parent)
    os.close(descriptor)
    temporary = Path(temporary_name)
    descriptor, info_temporary_name = tempfile.mkstemp(prefix=".Info.plist-", dir=info.parent)
    os.close(descriptor)
    info_temporary = Path(info_temporary_name)
    try:
        write_graphics_apis(target, temporary, PATCHED_APIS)
        write_high_resolution_capable(info, info_temporary)
        patched_hash = sha256(temporary)
        metadata = {
            "original_sha256": original_hash,
            "patched_sha256": patched_hash,
            "graphics_apis": PATCHED_APIS,
            "info_original_sha256": original_info_hash,
            "info_patched_sha256": sha256(info_temporary),
            "ns_high_resolution_capable": False,
        }
        atomic_json(metadata, metadata_path)
        os.replace(temporary, target)
        os.replace(info_temporary, info)
    finally:
        temporary.unlink(missing_ok=True)
        info_temporary.unlink(missing_ok=True)

    return {"status": "patched", **metadata}


def restore_target(target: Path, state_dir: Path) -> dict:
    info = info_plist_for(target)
    backup = state_dir / "globalgamemanagers.original"
    info_backup = state_dir / "Info.plist.original"
    metadata_path = state_dir / "metadata.json"
    if not backup.exists() or not metadata_path.exists():
        raise PortError(f"No complete backup found in {state_dir}")

    metadata = json.loads(metadata_path.read_text())
    if "info_original_sha256" not in metadata:
        return restore_target_legacy(target, backup, metadata)
    if not info_backup.exists():
        raise PortError(f"No complete Info.plist backup found in {state_dir}")
    current_hash = sha256(target)
    current_info_hash = sha256(info)
    if current_hash == metadata["original_sha256"] and current_info_hash == metadata["info_original_sha256"]:
        return {"status": "already-restored", "sha256": current_hash}
    if current_hash != metadata["patched_sha256"] or current_info_hash != metadata["info_patched_sha256"]:
        raise PortError("Installed file changed after patching; refusing to overwrite it")
    if sha256(backup) != metadata["original_sha256"] or sha256(info_backup) != metadata["info_original_sha256"]:
        raise PortError("Backup checksum mismatch")

    atomic_copy(backup, target)
    atomic_copy(info_backup, info)
    restored_hash = sha256(target)
    if (
        restored_hash != metadata["original_sha256"]
        or sha256(info) != metadata["info_original_sha256"]
        or graphics_apis(target) != ORIGINAL_APIS
    ):
        raise PortError("Restore verification failed")
    return {"status": "restored", "sha256": restored_hash}


def restore_target_legacy(target: Path, backup: Path, metadata: dict) -> dict:
    current_hash = sha256(target)
    if current_hash == metadata["original_sha256"]:
        return {"status": "already-restored", "sha256": current_hash}
    if current_hash != metadata["patched_sha256"]:
        raise PortError("Installed file changed after patching; refusing to overwrite it")
    if sha256(backup) != metadata["original_sha256"]:
        raise PortError("Backup checksum mismatch")

    atomic_copy(backup, target)
    restored_hash = sha256(target)
    if restored_hash != metadata["original_sha256"] or graphics_apis(target) != ORIGINAL_APIS:
        raise PortError("Restore verification failed")
    return {"status": "restored", "sha256": restored_hash}


def target_for(ksp: Path) -> Path:
    target = ksp / "KSP.app/Contents/Resources/Data/globalgamemanagers"
    if not target.is_file():
        raise PortError(f"KSP globalgamemanagers not found at {target}")
    return target


def state_for(ksp: Path) -> Path:
    return ksp / "AluminiumState"


def disable_conflicting_mods(ksp: Path) -> dict[str, str]:
    game_data = ksp / "GameData"
    disabled_root = state_for(ksp) / "Aluminium-managed-overrides"
    disabled = {}
    for name in MANAGED_DISABLED_GAME_DATA:
        source = game_data / name
        if not source.exists() and not source.is_symlink():
            continue
        destination = disabled_root / name
        if destination.exists() or destination.is_symlink():
            raise PortError("Managed override backup already exists: " + str(destination))
        disabled_root.mkdir(parents=True, exist_ok=True)
        shutil.move(str(source), str(destination))
        disabled[name] = str(destination)
    return disabled


def restore_disabled_mods(ksp: Path, disabled: dict[str, str]) -> None:
    game_data = ksp / "GameData"
    for name, source in disabled.items():
        destination = game_data / name
        backup = Path(source)
        if destination.exists() or destination.is_symlink():
            raise PortError("Refusing to restore over GameData entry: " + str(destination))
        if not backup.exists() and not backup.is_symlink():
            raise PortError("Managed override backup is missing: " + str(backup))
    for name, source in disabled.items():
        shutil.move(source, str(game_data / name))


def stage_mod() -> Path:
    root = Path(__file__).resolve().parent
    plugin = root / "build/plugin/AluminiumBootstrap.dll"
    donors = root / "build/donor"
    stock_bundle = donors / "stock.shab"
    parallax_scatter_bundle = root / "Shaders/ParallaxScatters-macosx.unity3d"
    deferred_bundles = root / "Shaders/Deferred"
    configs = root / "Config"
    licenses = root / "LICENSES"
    if (not plugin.is_file() or not stock_bundle.is_file() or
            not parallax_scatter_bundle.is_file() or
            not (deferred_bundles / "deferredshaders.aluminium").is_file() or
            not (deferred_bundles / "replacementshaders.aluminium").is_file() or
            not configs.is_dir() or not licenses.is_dir()):
        raise PortError("Build the donor bundle and plugin before staging the mod")
    staged = root / "build/GameData" / ALUMINIUM_GAME_DATA_NAME
    staged_configs = staged / "Config"
    staged_licenses = staged / "LICENSES"
    staged_shaders = staged / "Shaders"
    (staged / "Aluminium.cfg").unlink(missing_ok=True)
    shutil.rmtree(staged_configs, ignore_errors=True)
    shutil.rmtree(staged_licenses, ignore_errors=True)
    shutil.rmtree(staged_shaders, ignore_errors=True)
    shutil.copytree(configs, staged_configs)
    shutil.copytree(licenses, staged_licenses)
    staged_shaders.mkdir(parents=True)
    atomic_copy(stock_bundle, staged_shaders / "stock.shab")
    for bundle in sorted(donors.glob("*.shab")):
        atomic_copy(bundle, staged_shaders / bundle.name)
    atomic_copy(parallax_scatter_bundle, staged_shaders / parallax_scatter_bundle.name)
    shutil.copytree(deferred_bundles, staged_shaders / "Deferred")
    atomic_copy(plugin, staged / "Plugins/AluminiumBootstrap.dll")
    return staged


def deploy_mod(ksp: Path) -> Path:
    staged = stage_mod()
    destination = ksp / "GameData" / ALUMINIUM_GAME_DATA_NAME
    if destination.is_symlink() or destination.is_file():
        destination.unlink()
    else:
        shutil.rmtree(destination, ignore_errors=True)
    shutil.copytree(staged, destination)
    return destination


def install_mods(
    ksp: Path,
    donor_game_data: Path,
    staged: Path,
    mod_links: tuple[str, ...] = MOD_LINKS,
) -> dict:
    game_data = ksp / "GameData"
    if not game_data.is_dir() or not donor_game_data.is_dir() or not staged.is_dir():
        raise PortError("KSP, donor GameData, or staged Aluminium mod is missing")

    links = {
        MOD_LINK_DESTINATIONS.get(name, name): donor_game_data / name
        for name in mod_links
    }
    links[ALUMINIUM_GAME_DATA_NAME] = staged
    missing = [str(source) for source in links.values() if not source.exists()]
    if missing:
        raise PortError("Missing mod sources: " + ", ".join(missing))

    metadata_path = state_for(ksp) / "mods.json"
    if metadata_path.exists():
        metadata = json.loads(metadata_path.read_text())
        if all(
            (game_data / name).is_symlink()
            and (game_data / name).resolve() == Path(source).resolve()
            for name, source in metadata["links"].items()
        ):
            disabled = disable_conflicting_mods(ksp)
            if disabled:
                metadata.setdefault("managed_disabled", {}).update(disabled)
                atomic_json(metadata, metadata_path)
                return {"status": "managed-overrides-updated", "links": len(metadata["links"])}
            return {"status": "already-installed", "links": len(metadata["links"])}
        raise PortError("Existing mod deployment state does not match GameData")

    collisions = [str(game_data / name) for name in links if (game_data / name).exists()]
    if collisions:
        raise PortError("Refusing to overwrite existing GameData entries: " + ", ".join(collisions))

    metadata = {
        "links": {name: str(source.resolve()) for name, source in links.items()},
        "remove_generated_caches": [
            name for name in MODULE_MANAGER_CACHES if not (game_data / name).exists()
        ],
    }
    disabled = disable_conflicting_mods(ksp)
    if disabled:
        metadata["managed_disabled"] = disabled
    created = []
    try:
        for name, source in links.items():
            destination = game_data / name
            destination.symlink_to(source.resolve(), target_is_directory=source.is_dir())
            created.append(destination)
        atomic_json(metadata, metadata_path)
    except OSError:
        for destination in reversed(created):
            destination.unlink(missing_ok=True)
        restore_disabled_mods(ksp, disabled)
        raise
    return {"status": "installed", "links": len(links)}


def restore_mods(ksp: Path) -> dict:
    game_data = ksp / "GameData"
    metadata_path = state_for(ksp) / "mods.json"
    if not metadata_path.is_file():
        raise PortError("No mod deployment state is available")
    metadata = json.loads(metadata_path.read_text())

    for name, source in metadata["links"].items():
        destination = game_data / name
        if not destination.is_symlink() or destination.resolve() != Path(source).resolve():
            raise PortError("Refusing to remove changed GameData entry: " + str(destination))
    for name in metadata["links"]:
        (game_data / name).unlink()
    for name in metadata["remove_generated_caches"]:
        cache = game_data / name
        if cache.is_file() or cache.is_symlink():
            cache.unlink()
    restore_disabled_mods(ksp, metadata.get("managed_disabled", {}))
    metadata_path.unlink()
    return {"status": "restored", "links": len(metadata["links"])}


def verify_log(log: Path, require_parallax: bool) -> None:
    text = log.read_text(errors="replace")
    required = ["Forcing GfxDevice: Metal", "Initializing Metal device caps:"]
    if require_parallax:
        required += [
            "[Parallax] Renderer Name: Metal",
            "[Parallax] Supports Compute Shaders: True",
            "[Parallax] Supports Async Readback: True",
        ]
    missing = [line for line in required if line not in text]
    if missing:
        raise PortError("Missing log evidence: " + ", ".join(missing))


def self_test(source: Path) -> None:
    original_hash = sha256(source)
    with tempfile.TemporaryDirectory(prefix="aluminium-test-") as directory:
        root = Path(directory)
        target = root / "KSP.app/Contents/Resources/Data/globalgamemanagers"
        target.parent.mkdir(parents=True)
        shutil.copy2(source, target)
        info = root / "KSP.app/Contents/Info.plist"
        with info.open("wb") as stream:
            plistlib.dump({"CFBundleName": "KSP"}, stream)
        original_info_hash = sha256(info)
        result = patch_target(target, root / "state")
        assert result["status"] == "patched"
        assert graphics_apis(target) == PATCHED_APIS
        assert high_resolution_capable(info) is False
        result = restore_target(target, root / "state")
        assert result["status"] == "restored"
        assert sha256(target) == original_hash
        assert sha256(info) == original_info_hash

        ksp = root / "KSP"
        donor = root / "donor"
        staged = root / "staged"
        (ksp / "GameData").mkdir(parents=True)
        staged.mkdir()
        for name in MOD_LINKS:
            path = donor / name
            path.parent.mkdir(parents=True, exist_ok=True)
            path.mkdir() if "." not in name else path.write_bytes(b"mod")
        result = install_mods(ksp, donor, staged)
        assert result["status"] == "installed"
        assert (ksp / "GameData" / ALUMINIUM_GAME_DATA_NAME).is_symlink()
        (ksp / "GameData/ModuleManager.ConfigCache").write_bytes(b"cache")
        (ksp / "GameData/TextureReplacer").mkdir()
        (ksp / "GameData/TextureReplacer/TextureReplacer.dll").write_bytes(b"test")
        result = install_mods(ksp, donor, staged)
        assert result["status"] == "managed-overrides-updated"
        assert not (ksp / "GameData/TextureReplacer").exists()
        result = restore_mods(ksp)
        assert result["status"] == "restored"
        assert (ksp / "GameData/TextureReplacer/TextureReplacer.dll").is_file()
        shutil.rmtree(ksp / "GameData/TextureReplacer")
        assert list((ksp / "GameData").iterdir()) == []

        result = install_mods(ksp, donor, staged, BASE_MOD_LINKS)
        assert result["status"] == "installed" and result["links"] == 4
        assert restore_mods(ksp)["status"] == "restored"


def parse_args() -> argparse.Namespace:
    parser = argparse.ArgumentParser(description="Reversible KSP 1.12.5 Metal player patch")
    parser.add_argument(
        "command",
        choices=(
            "status",
            "patch",
            "restore",
            "self-test",
            "verify-log",
            "stage-mod",
            "deploy-mod",
            "install-mods",
            "restore-mods",
        ),
    )
    parser.add_argument("--ksp", type=Path, required=True, help="Kerbal Space Program install directory")
    parser.add_argument(
        "--log",
        type=Path,
        default=Path.home() / "Library/Logs/Squad/KSP/Player.log",
    )
    parser.add_argument("--parallax", action="store_true", help="Require Parallax Metal capability evidence")
    parser.add_argument("--donor-game-data", type=Path, help="GameData containing Parallax and dependencies")
    parser.add_argument("--base-only", action="store_true", help="Install only Harmony, Shabby, and Aluminium")
    return parser.parse_args()


def main() -> int:
    args = parse_args()
    try:
        target = target_for(args.ksp)
        if args.command == "status":
            print(json.dumps({"graphics_apis": graphics_apis(target), "sha256": sha256(target)}, indent=2))
        elif args.command == "patch":
            print(json.dumps(patch_target(target, state_for(args.ksp)), indent=2))
        elif args.command == "restore":
            print(json.dumps(restore_target(target, state_for(args.ksp)), indent=2))
        elif args.command == "self-test":
            source = target
            if graphics_apis(source) == PATCHED_APIS:
                source = state_for(args.ksp) / "globalgamemanagers.original"
                if not source.is_file():
                    raise PortError("Metal-patched KSP has no original file for self-test")
            self_test(source)
            print("self-test passed")
        elif args.command == "stage-mod":
            print(stage_mod())
        elif args.command == "deploy-mod":
            print(deploy_mod(args.ksp))
        elif args.command == "install-mods":
            if args.donor_game_data is None:
                raise PortError("--donor-game-data is required")
            print(
                json.dumps(
                    install_mods(
                        args.ksp,
                        args.donor_game_data,
                        stage_mod(),
                        BASE_MOD_LINKS if args.base_only else MOD_LINKS,
                    ),
                    indent=2,
                )
            )
        elif args.command == "restore-mods":
            print(json.dumps(restore_mods(args.ksp), indent=2))
        else:
            verify_log(args.log, args.parallax)
            print("Metal log verification passed")
    except (OSError, KeyError, ValueError, PortError) as error:
        print(f"error: {error}", file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
