#!/bin/sh
set -eu

TOOL_ROOT=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
DEFAULT_KSP_ROOT="$HOME/Library/Application Support/Steam/steamapps/common/Kerbal Space Program ARM"
KSP_ROOT=${1:-$DEFAULT_KSP_ROOT}
INSTALL_TRACKER=${ALUMINIUM_INSTALL_TRACKER:-$HOME/kerbal/AluminiumInstall}

if [ -n "$(git -C "$TOOL_ROOT" status --porcelain)" ]; then
    echo "refusing to launch KSP from a dirty worktree" >&2
    exit 1
fi
if pgrep -f '/KSP.app/Contents/MacOS/KSP' >/dev/null; then
    echo "refusing to launch while another KSP process is running" >&2
    exit 1
fi

REVISION=$(git -C "$TOOL_ROOT" rev-parse HEAD)
"$TOOL_ROOT/build_plugin.sh" "$KSP_ROOT"
"$TOOL_ROOT/build_donor.sh"
"$TOOL_ROOT/.venv/bin/python" "$TOOL_ROOT/aluminium.py" --ksp "$KSP_ROOT" --base-only stage-mod

if [ -n "$(git -C "$TOOL_ROOT" status --porcelain)" ]; then
    echo "build changed tracked source; commit it before launching" >&2
    exit 1
fi

INSTALL_REVISION=$("$INSTALL_TRACKER/snapshot_install.sh" "$KSP_ROOT" "$TOOL_ROOT" "$REVISION")
RUN_ID=$(date -u +%Y%m%dT%H%M%SZ)
CAPTURE_DIR="$TOOL_ROOT/build/captures/$REVISION/$INSTALL_REVISION/$RUN_ID"
mkdir -p "$CAPTURE_DIR"
git -C "$TOOL_ROOT" show -s --format=fuller "$REVISION" > "$CAPTURE_DIR/COMMIT.txt"
git -C "$INSTALL_TRACKER" show -s --format=fuller "$INSTALL_REVISION" > "$CAPTURE_DIR/INSTALL_COMMIT.txt"
{
    shasum -a 256 "$TOOL_ROOT/build/GameData/000_Aluminium/Plugins/AluminiumBootstrap.dll"
    find "$TOOL_ROOT/build/GameData/000_Aluminium/Shaders" -type f -print0 | sort -z | xargs -0 shasum -a 256
} > "$CAPTURE_DIR/BINARIES.sha256"

echo "$CAPTURE_DIR"
exec env \
    ALUMINIUM_CAPTURE_DIR="$CAPTURE_DIR" \
    ALUMINIUM_AUTOLOAD_SAVE=default \
    "$KSP_ROOT/KSP.app/Contents/MacOS/KSP" \
    -force-metal -screen-width 1600 -screen-height 900 -screen-fullscreen 0
