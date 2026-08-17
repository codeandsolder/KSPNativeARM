#!/bin/sh
set -eu

if [ "$#" -ne 1 ]; then
    echo "usage: $0 /path/to/Kerbal\ Space\ Program" >&2
    exit 2
fi

TOOL_ROOT=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
KSP_ROOT=$1
MANAGED="$KSP_ROOT/KSP.app/Contents/Resources/Data/Managed"
HARMONY=${ALUMINIUM_HARMONY:-$KSP_ROOT/GameData/000_Harmony/0Harmony.dll}
SHABBY=${ALUMINIUM_SHABBY:-$KSP_ROOT/GameData/Shabby/Shabby.dll}
OUTPUT="$TOOL_ROOT/build/plugin"
TEMP_OUTPUT="$OUTPUT/AluminiumBootstrap.dll.tmp"
mkdir -p "$OUTPUT"

if [ ! -f "$HARMONY" ]; then
    echo "missing Harmony dependency: $HARMONY" >&2
    exit 1
fi
if [ ! -f "$SHABBY" ]; then
    echo "missing Shabby dependency: $SHABBY" >&2
    exit 1
fi

mcs \
    -unsafe \
    -target:library \
    -out:"$TEMP_OUTPUT" \
    -r:"$MANAGED/Assembly-CSharp.dll" \
    -r:"$MANAGED/UnityEngine.dll" \
    -r:"$MANAGED/UnityEngine.CoreModule.dll" \
    -r:"$MANAGED/UnityEngine.ImageConversionModule.dll" \
    -r:"$MANAGED/UnityEngine.ScreenCaptureModule.dll" \
    -r:"$MANAGED/UnityEngine.UIModule.dll" \
    -r:"$HARMONY" \
    -r:"$SHABBY" \
    "$TOOL_ROOT/plugin/AluminiumBootstrap.cs" \
    "$TOOL_ROOT/plugin/AluminiumTextureFixes.cs" \
    "$TOOL_ROOT/plugin/AluminiumModCompatibility.cs" \
    "$TOOL_ROOT/plugin/StockKerbalIconData.cs"
mv "$TEMP_OUTPUT" "$OUTPUT/AluminiumBootstrap.dll"
