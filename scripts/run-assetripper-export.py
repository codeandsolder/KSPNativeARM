#!/usr/bin/env python3
"""Drive AssetRipper 1.3.14's local HTTP API for a deterministic export."""

from __future__ import annotations

import argparse
import os
import socket
import subprocess
import threading
import time
import urllib.error
import urllib.parse
import urllib.request
from pathlib import Path


def free_port() -> int:
    with socket.socket() as sock:
        sock.bind(("127.0.0.1", 0))
        return int(sock.getsockname()[1])


def request(url: str, path: str, values: dict[str, str] | None = None) -> bytes:
    data = None if values is None else urllib.parse.urlencode(values).encode()
    req = urllib.request.Request(url + path, data=data, method="GET" if data is None else "POST")
    with urllib.request.urlopen(req, timeout=None) as response:
        return response.read()


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("assetripper", type=Path)
    parser.add_argument("data", type=Path)
    parser.add_argument("destination", type=Path)
    parser.add_argument("mode", choices=("Hybrid", "DllExportWithoutRenaming"))
    parser.add_argument("log", type=Path)
    args = parser.parse_args()

    for path, label in ((args.assetripper, "AssetRipper"), (args.data, "KSP Data")):
        if not path.exists():
            parser.error(f"{label} not found: {path}")
    if args.destination.exists():
        parser.error(f"destination already exists: {args.destination}")

    args.destination.parent.mkdir(parents=True, exist_ok=True)
    args.log.parent.mkdir(parents=True, exist_ok=True)
    port = free_port()
    base = f"http://127.0.0.1:{port}"

    with args.log.open("wb") as log:
        process = subprocess.Popen(
            [
                str(args.assetripper),
                "--headless=true",
                "--port",
                str(port),
                "--log=false",
            ],
            stdout=log,
            stderr=subprocess.STDOUT,
        )
        try:
            stop_heartbeat = threading.Event()

            def heartbeat() -> None:
                started = time.monotonic()
                while not stop_heartbeat.wait(30):
                    elapsed = int(time.monotonic() - started)
                    print(f"  AssetRipper still working: {elapsed // 60}m {elapsed % 60:02d}s elapsed", flush=True)

            if os.environ.get("KSP_NATIVE_ASSERTRIPPER_HEARTBEAT", "1") != "0":
                reporter = threading.Thread(target=heartbeat, daemon=True)
                reporter.start()
            for _ in range(240):
                if process.poll() is not None:
                    raise RuntimeError(f"AssetRipper exited early with status {process.returncode}")
                try:
                    request(base, "/")
                    break
                except (OSError, urllib.error.URLError):
                    time.sleep(0.25)
            else:
                raise RuntimeError("AssetRipper HTTP service did not start")

            request(
                base,
                "/Settings/Update",
                {
                    "DefaultVersion": "2019.4.18f1",
                    "TargetVersion": "2019.4.18f1",
                    "BundledAssetsExportMode": "DirectExport",
                    "ScriptContentLevel": "Level2",
                    "AudioExportFormat": "Default",
                    "ImageExportFormat": "Png",
                    "LightmapTextureExportFormat": "Yaml",
                    "SpriteExportMode": "Yaml",
                    "ShaderExportMode": "Dummy",
                    "TextExportMode": "Parse",
                    "ScriptLanguageVersion": "CSharp7_3",
                    "ScriptExportMode": args.mode,
                },
            )
            request(base, "/LoadFolder", {"path": str(args.data.resolve())})
            request(base, "/Export/UnityProject", {"path": str(args.destination.resolve())})
        finally:
            if "stop_heartbeat" in locals():
                stop_heartbeat.set()
            process.terminate()
            try:
                process.wait(timeout=20)
            except subprocess.TimeoutExpired:
                process.kill()
                process.wait()

    project = args.destination / "ExportedProject"
    if not (project / "Assets").is_dir() or not (project / "ProjectSettings").is_dir():
        raise RuntimeError(f"AssetRipper did not produce a Unity project at {project}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
