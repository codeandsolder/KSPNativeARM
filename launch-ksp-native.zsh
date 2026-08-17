#!/bin/zsh
set -euo pipefail

if (( $# != 1 )); then
  print -u2 "usage: $0 /path/to/KSPNative"
  exit 64
fi

runtime=${1:A}
[[ -d "$runtime/KSP.app" ]] || {
  print -u2 "KSP.app not found in $runtime"
  exit 1
}

/usr/bin/open "$runtime/KSP.app" --args -AppleMagnifiedMode YES -force-metal

