#!/bin/sh
set -eu

TOOL_ROOT=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
UNITY=${UNITY:-/Applications/Unity/Hub/Editor/2019.4.18f1/Unity.app/Contents/MacOS/Unity}
if [ ! -x "$UNITY" ]; then
    UNITY="$TOOL_ROOT/build/unity-extracted/Unity/Unity.app/Contents/MacOS/Unity"
fi
arch -x86_64 "$UNITY" \
    -quit -batchmode -accept-apiupdate \
    -projectPath "$TOOL_ROOT/unity" \
    -executeMethod BuildDonor.Run \
    -logFile "$TOOL_ROOT/build/donor-build.log"

"$TOOL_ROOT/.venv/bin/python" "$TOOL_ROOT/tools/validate_stock_bundle.py" \
    "$TOOL_ROOT/build/donor/stock.shab"

for KSP_ROOT in \
    "$HOME/Library/Application Support/Steam/steamapps/common/KSPNative" \
    "$HOME/Library/Application Support/Steam/steamapps/common/KSP ARM Modded" \
    "$HOME/Library/Application Support/Steam/steamapps/common/Kerbal Space Program" \
    "$HOME/kerbal/KSP-ILSpy-2021-ARM-Run"
do
    "$TOOL_ROOT/.venv/bin/python" "$TOOL_ROOT/aluminium.py" --ksp "$KSP_ROOT" deploy-mod
done
