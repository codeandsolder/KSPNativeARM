#!/bin/zsh
set -eu

if (( $# != 2 )); then
  print -u2 "usage: $0 UNITY_2021_MANAGED_DIR OUTPUT_DLL"
  exit 64
fi

managed_dir=$1
output_dll=$2
script_dir=${0:A:h}
unity=/Applications/Unity/Hub/Editor/2021.3.45f2/Unity.app
mono="$unity/Contents/MonoBleedingEdge/bin/mono"
csc="$unity/Contents/MonoBleedingEdge/lib/mono/msbuild/Current/bin/Roslyn/csc.exe"

test -f "$managed_dir/UnityEngine.TextCoreFontEngineModule.dll"
test -x "$mono"
test -f "$csc"
mkdir -p "${output_dll:h}"

"$mono" "$csc" \
  -nologo \
  -target:library \
  -out:"$output_dll" \
  -reference:"$managed_dir/UnityEngine.TextCoreFontEngineModule.dll" \
  -reference:"$managed_dir/UnityEngine.CoreModule.dll" \
  "$script_dir/UnityEngine.TextCoreModule.Forwarders.cs"
