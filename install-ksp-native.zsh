#!/bin/zsh
set -euo pipefail

readonly SCRIPT_DIR=${0:A:h}
readonly PAYLOAD="$SCRIPT_DIR/payload"
readonly ALUMINIUM_PAYLOAD="$PAYLOAD/Aluminium"
readonly ALUMINIUM_GAME_DATA_NAME="000_Aluminium"
readonly ALUMINIUM_TEXTURE_LOADER_PAYLOAD="$PAYLOAD/AluminiumTextureLoader"
readonly ALUMINIUM_TEXTURE_LOADER_GAME_DATA_NAME="000_AluminiumTextureLoader"
readonly BUILD_SUPPORT="$PAYLOAD/build-support"
readonly PATCHES="$PAYLOAD/patches"
readonly SCRIPTS="$SCRIPT_DIR/scripts"
readonly DOWNLOADS="$SCRIPT_DIR/downloads"
readonly RISK_ACK='I understand that mods will probably not work and there will be severe crashes that will reboot my mac'
readonly RISK_MARKER="$HOME/Library/Application Support/KSPNative Reconstruction/accepted-risk-v1"

readonly EXPECTED_BUILD_ID="03190"
readonly EXPECTED_STOCK_ASSEMBLY_SHA256="8a20892953fc14c02f352b393eb6712c665156d94a7d846d16c20a7de3e22f27"
readonly EXPECTED_STOCK_ICON_SHA256="a86ece83d811a974e45f8321d832e4acd0fc1df8faeccfde2c0360f13592ec5a"
readonly EXPECTED_UGUI_2021_NORMALIZED_SHA256="a600670bef9cf969ab10c4d24fe37b7fb086592ee503764d5af887968c58dff5"
readonly EXPECTED_UGUI_PATCHED_SHA256="c22f43632fd931d2f9101758636f16b821eaa3491cfbdf61917c79c2be70dc67"
readonly EXPECTED_HARMONY_UNPATCHED_SHA256="7b9e756306fa3d7620e02a857c8927a6ab04973f9bd8a77d3866700a6deac55c"
readonly EXPECTED_HARMONY_CHECKER_SHA256="f11e659e91a52c21c5bda78e52b82a7bdc246bcab6a999733af3c69a11a9dc0e"
readonly EXPECTED_HARMONY_PATCHER_SHA256="4fb2c1905ff3cbfe9229682fa4671f44b95d77011fe918a137efefe31c08e329"
readonly EXPECTED_SHABBY_UNPATCHED_SHA256="d1cb357322afb1874528a452a6b57bc74f3cf1c64865680dd0d64fd0468854c9"
readonly EXPECTED_SHABBY_PATCHED_SHA256="0c1961134177c886bc8b0529e3174c68ab89194230227eefdd631dc7a783eb48"
readonly EXPECTED_MODULEMANAGER_SHA256="95847827ab293b9e82a19b7efb97ffea3e98cc03b181862536ac8eb572e30d7d"
readonly EXPECTED_ALUMINIUM_TEXTURE_LOADER_SHA256="02484a6af4b1e9de79d777fe76266c59968d30b6846cbe0fa027fbce6c44626d"
readonly EXPECTED_ALUMINIUM_DEFERRED_SHADERS_SHA256="5356cdcde4990e00fc835898923b59e745de333faa11f0bb57d492ec5f57dc7a"
readonly EXPECTED_ALUMINIUM_DEFERRED_REPLACEMENTS_SHA256="530f3ac4fa998fc148930e3f5fcfa168a33c885094fa13a088594e34100b7180"
readonly DEFAULT_UNITY="/Applications/Unity/Hub/Editor/2021.3.45f2/Unity.app"
# Completed-reference artifact sizes, rounded up to leave room for small Unity
# version and filesystem differences. These drive per-stage progress bars.
readonly EXPECTED_ASSETRIPPER_EXPORT_KIB=4500000
readonly EXPECTED_ILSPY_KIB=200000
readonly EXPECTED_UGUI_KIB=250000
readonly EXPECTED_IMPORT_LIBRARY_KIB=4000000
# Conservative peak budgets derived from the clean reconstruction. The work
# volume holds both AssetRipper exports, the recovered project, Unity Library,
# the built player, unpacked tools, and download cache. The destination volume
# simultaneously holds the hidden staging runtime until its atomic rename.
readonly REQUIRED_WORK_AND_DOWNLOAD_KIB=$((33 * 1024 * 1024))
readonly REQUIRED_DESTINATION_KIB=$((12 * 1024 * 1024))
readonly REQUIRED_DOWNLOAD_ONLY_KIB=$((1 * 1024 * 1024))

readonly ASSETRIPPER_URL="https://github.com/AssetRipper/AssetRipper/releases/download/1.3.14/AssetRipper_mac_arm64.zip"
readonly ASSETRIPPER_SHA256="680890b97c58be02075438814b3f41ec2a928ae0be8e94fa24ad51faa81078aa"
readonly ILSPY_URL="https://api.nuget.org/v3-flatcontainer/ilspycmd/11.0.0.9335-rc/ilspycmd.11.0.0.9335-rc.nupkg"
readonly ILSPY_SHA256="9e336464fb5554cf1ed1ac50bb41db2ce369ad875670b6024bc49123d063c816"
readonly DOTNET_URL="https://builds.dotnet.microsoft.com/dotnet/Runtime/10.0.10/dotnet-runtime-10.0.10-osx-arm64.tar.gz"
readonly DOTNET_SHA512="79cbc64bfeb806d5f2a9e0a2a2ed336c7aa275b0438bbd88d36236a1b6203950546b49ff307cc5067c89434ffe22c021a594b2f8adad71146a5ece825652bd85"
readonly UABEA_URL="https://github.com/nesrak1/UABEA/releases/download/v8/uabea-ubuntu.zip"
readonly UABEA_SHA256="c542dd3b5b091b34645ee1c7180df7138f9f3fe5253222f151d7185e542402b2"
readonly HARMONYKSP_URL="https://github.com/KSPModdingLibs/HarmonyKSP/releases/download/2.2.1.0/HarmonyKSP_2.2.1.0_for_KSP1.8%2B.zip"
readonly HARMONYKSP_SHA256="51d63f6739eaf22f12ce9456adace54385520c67cc13735d5300d5aa15c79476"
readonly LIBHARMONY_URL="https://api.nuget.org/v3-flatcontainer/lib.harmony/2.4.2/lib.harmony.2.4.2.nupkg"
readonly LIBHARMONY_SHA256="d64592e53090464559fce48612c9ca7c8dc73113841376b7aa3455f46fc5d579"
readonly SHABBY_URL="https://github.com/KSPModdingLibs/Shabby/releases/download/0.4.2/Shabby.zip"
readonly SHABBY_SHA256="65a1bc1763c973623e6aad1452db913fb3ef1fb92d2854a199b95fdc71ba0031"
readonly MODULEMANAGER_URL="https://ksp.sarbian.com/jenkins/job/ModuleManager/163/artifact/ModuleManager-4.2.3.zip"
readonly MODULEMANAGER_SHA256="9109bced44de83aa0cf1540faf09d7f6fea2615145b3ae7c4266dac21f5245d3"
readonly DEFERRED_VERSION="1.3.5.0"
readonly DEFERRED_URL="https://github.com/LGhassen/Deferred/releases/download/1.3.5.0/Deferred_1.3.5.0.zip"
readonly DEFERRED_SHA256="2edeff1db6beee70b72d8a616e54f036bd49399867f908d0a575205b4f07365b"

source_root=""
unity_app="${UNITY_2021_APP:-$DEFAULT_UNITY}"
destination=""
check_only=0
download_only=0
launch_after=0
keep_work=0
repair_harmony=0

usage() {
  print -r -- 'Usage: ./install-ksp-native.zsh [options]

Options:
  --source PATH       Intel KSP root, or its KSP.app
  --unity PATH        Unity 2021.3.45f2 Unity.app
  --destination PATH  New sibling runtime (default: KSPNative)
  --check             Validate pack, KSP, Unity, disk space; do not download/build
  --download-only     Validate and download the free tools; do not export/build
  --launch            Launch KSPNative after a successful install
  --keep-work         Keep the recovered Unity projects and logs
  --repair-harmony    Restore only the pinned ARM Harmony loader in an
                      existing --destination runtime
  -h, --help          Show this help

For a normal reconstruction, the destination must not exist. There is
deliberately no overwrite switch. --repair-harmony is the sole
exception: it requires an existing destination and makes a recoverable backup
of GameData/000_Harmony before replacing it.'
}

banner() {
  [[ -t 1 ]] && print -n -- $'\e[1;36m'
  /bin/cat <<'KSP_NATIVE_BANNER'

       .              +                   o              .              +
  +              .             .                +              o

 ##   ##  ######  ######       ##   ##    ##  ######## #### ##    ## ########
 ##  ##  ##       ##   ##      ###  ##   ####    ##     ##  ##    ## ##
 #####    #####   ######       ## # ##  ##  ##   ##     ##  ##    ## ######
 ##  ##       ##  ##           ##  ### ########   ##     ##   ##  ##  ##
 ##   ## ######   ##           ##   ## ##    ##   ##    ####   ####   ########
 ::::::::::::::::::::::::::::[ KSPNATIVE BBS ]::::::::::::::::::::::::::::::
                 -=< node arm64 // carrier metal // 1337 baud >=-

      SYSOP: JEBEDIAH KERMAN                     .:'      APPLE SILICON
      BOARD: KSP 1.12.5 / 03190              __ :'__      WAREZ: ABSOLUTELY NOT
      RATIO: NO OVERWRITE                  .-'  `-'  `-.
      UL/DL: ILSPY + ASSETRIPPER          /              \
                                         |                |
             .-""""""-.                  |             _.'
           .'  .-==-.  `.                |            (__
          /   / _  _ \   \                \              `-.
         |   | (o)(o) |   |                `._          _.'
         |   |    ^   |   |                   `--....--'
          \   \  ==  /   /                  -=< ARM64 >=-
           `._ `----' _.'
              `-|  |-'
           .-===|  |===-.       FULL AXxS UP/DOWNLOAD -- NO RATIO
          /____/|__|\____\       [x] RECOVER  [x] PATCH  [x] ALUMINIUM
             _/ JEB  \_          [ ] IMPORT   [ ] BUILD  [ ] ORBIT
            /__________\

  >>> RUNNING ON UNITY 2021.3.45f2 <<<       THE KRAKEN PHREAK ELITE
  >>> TARGET DIRECTORY: KSPNATIVE  <<<       NO EXISTING ARM KSP TOUCHED

       o            +              .                    o              +
  +         .                    [ NO CARRIER LOST ]              .
KSP_NATIVE_BANNER
  [[ -t 1 ]] && print -n -- $'\e[0m'
  return 0
}

die() {
  print -u2 -r -- "ERROR: $*"
  exit 1
}

step() {
  print -- ""
  print -r -- "==> $*"
}

format_kib() {
  local kib=$1
  if (( kib >= 1024 * 1024 )); then
    /usr/bin/awk -v value="$kib" 'BEGIN { printf "%.1f GiB", value / 1024 / 1024 }'
  elif (( kib >= 1024 )); then
    /usr/bin/awk -v value="$kib" 'BEGIN { printf "%.1f MiB", value / 1024 }'
  else
    print -r -- "${kib} KiB"
  fi
}

stage_progress_bar() {
  local used_kib=$1 expected_kib=$2 width=20 filled i bar=""
  (( used_kib > expected_kib )) && used_kib=$expected_kib
  filled=$(( used_kib * width / expected_kib ))
  for (( i = 0; i < width; i++ )); do
    if (( i < filled )); then
      bar+="#"
    else
      bar+="-"
    fi
  done
  print -r -- "$bar"
}

progress_line() {
  local label=$1 started=$2 stage_label=$3 stage_path=$4 expected_kib=$5 elapsed used_kib used_human expected_human bar
  elapsed=$(( $(epoch_seconds) - started ))
  used_kib=0
  [[ -d "$stage_path" ]] && used_kib=$(/usr/bin/du -sk "$stage_path" 2>/dev/null | /usr/bin/awk '{print $1}')
  used_human=$(format_kib "$used_kib")
  expected_human=$(format_kib "$expected_kib")
  bar=$(stage_progress_bar "$used_kib" "$expected_kib")
  print -r -- "  [$label] [$bar] $(( elapsed / 60 ))m $(( elapsed % 60 ))s — $stage_label $used_human / $expected_human"
}

finished_progress_line() {
  local label=$1 elapsed=$2
  local bar
  bar=$(stage_progress_bar 1 1)
  print -r -- "  [$label] [$bar] finished in $(( elapsed / 60 ))m $(( elapsed % 60 ))s"
}

timed_run() {
  local label=$1 estimate=$2 log_path=$3 stage_label=$4 stage_path=$5 expected_kib=$6
  shift 6
  print -r -- "  Estimate: $estimate"
  [[ -z "$log_path" ]] || print -r -- "  Detailed log: $log_path"
  local started=$(epoch_seconds)
  "$@" &
  local child=$!
  while /bin/kill -0 "$child" 2>/dev/null; do
    /bin/sleep 15
    if /bin/kill -0 "$child" 2>/dev/null; then
      progress_line "$label" "$started" "$stage_label" "$stage_path" "$expected_kib"
    fi
  done
  wait "$child"
  local exit_code=$?
  local elapsed=$(( $(epoch_seconds) - started ))
  finished_progress_line "$label" "$elapsed"
  return $exit_code
}

unity_progress_run() {
  local label=$1 estimate=$2 project_path=$3 method=$4 log_path=$5 stage_label=$6 stage_path=$7 expected_kib=$8
  shift 8
  print -r -- "  Estimate: $estimate"
  print -r -- "  Detailed log: $log_path"
  local started=$(epoch_seconds)
  unity_batch "$project_path" "$method" "$log_path" "$@" &
  local child=$!
  while /bin/kill -0 "$child" 2>/dev/null; do
    /bin/sleep 15
    if /bin/kill -0 "$child" 2>/dev/null; then
      progress_line "$label" "$started" "$stage_label" "$stage_path" "$expected_kib"
    fi
  done
  wait "$child"
  local exit_code=$?
  local elapsed=$(( $(epoch_seconds) - started ))
  finished_progress_line "$label" "$elapsed"
  return $exit_code
}

unity_timed_no_progress() {
  local label=$1 estimate=$2 project_path=$3 method=$4 log_path=$5
  shift 5
  print -r -- "  Estimate: $estimate"
  print -r -- "  Detailed log: $log_path"
  local started=$(epoch_seconds)
  unity_batch "$project_path" "$method" "$log_path" "$@" &
  local child=$!
  wait "$child"
  local exit_code=$?
  local elapsed=$(( $(epoch_seconds) - started ))
  print -r -- "  [$label] finished in $(( elapsed / 60 ))m $(( elapsed % 60 ))s"
  return $exit_code
}

sha256() {
  /usr/bin/shasum -a 256 "$1" | /usr/bin/awk '{print $1}'
}

sha512() {
  /usr/bin/shasum -a 512 "$1" | /usr/bin/awk '{print $1}'
}

epoch_seconds() {
  /bin/date +%s
}

canonical_source() {
  local value=$1
  if [[ ${value:t} == "KSP.app" ]]; then
    value=${value:h}
  fi
  [[ -d "$value" ]] || die "KSP source directory not found: $value"
  print -r -- "${value:A}"
}

detect_source() {
  local common="$HOME/Library/Application Support/Steam/steamapps/common/Kerbal Space Program"
  if [[ -d "$common/KSP.app" ]]; then
    print -r -- "$common"
    return
  fi
  print -u2 -- "Enter the folder containing the original Intel KSP.app:"
  local entered
  IFS= read -r entered
  [[ -n "$entered" ]] || die "No Intel KSP path was supplied."
  print -r -- "$entered"
}

validate_pack() {
  local required=(
    "$PATCHES/KSP-1.12.5-ilspy-11.0.0.9335-to-native.patch"
    "$PATCHES/UnityEngine.UI-2021.3.45f2-to-legacy-compat.bsdiff"
    "$PATCHES/KSP-1.12.5-unity-2021-compat.patch"
    "$PATCHES/KSP-1.12.5-unity-2021-prefab-repair.patch"
    "$PATCHES/KSP-1.12.5-unity-2021-maneuver-editor.patch"
    "$PATCHES/KSP-1.12.5-unity-2021-eva-chute.patch"
    "$PATCHES/KSP-1.12.5-unity-2021-ui-transparent-plus2.patch"
    "$PATCHES/sanitize-decompiler-output.py"
    "$PATCHES/ksptextureloader-unity2021.patch"
    "$PATCHES/ksptextureloader-native-arm.patch"
    "$PATCHES/Deferred-1.3.5.0-deferredshaders-to-metal.bsdiff"
    "$PATCHES/Deferred-1.3.5.0-replacementshaders-to-metal.bsdiff"
    "$PATCHES/Shabby-0.4.2-to-0.4.2-arm.bsdiff"
    "$PATCHES/Shabby-0.4.2-to-arm-source.patch"
    "$PATCHES/SHABBY-PATCH-SOURCE.md"
    "$PATCHES/stamp-shabby-arm-version.csx"
    "$PATCHES/FILEIO-Skin-recovery.patch"
    "$PATCHES/fix-recovered-animation-names.py"
    "$PATCHES/fix-recovered-sprite-metadata.csx"
    "$PATCHES/restore-kspskin.csx"
    "$PATCHES/patch-legacy-metadata.csx"
    "$SCRIPTS/run-assetripper-export.py"
    "$SCRIPTS/remap_ksp_scripts.py"
    "$SCRIPTS/normalize-ilspy-source.py"
    "$SCRIPTS/patch-firstpass-assets.py"
    "$BUILD_SUPPORT/Assets/Editor/BuildArm64.cs"
    "$BUILD_SUPPORT/Assets/Editor/ImportNativeProject.cs"
    "$BUILD_SUPPORT/Assets/Editor/PrepareNativeProject.cs"
    "$BUILD_SUPPORT/Assets/Editor/RemapRecoveredScripts.cs"
    "$BUILD_SUPPORT/Assets/Editor/RemapFirstPassScripts.cs"
    "$BUILD_SUPPORT/Assets/Scripts/RecoveredFirstPass/ParticleScaler.cs"
    "$BUILD_SUPPORT/Assets/Scripts/RecoveredFirstPass/RecoveredVectorObject2D.cs"
    "$BUILD_SUPPORT/tools/UnityEngine.TextCoreModule.Forwarders.cs"
    "$BUILD_SUPPORT/tools/build-textcore-forwarder.sh"
    "$BUILD_SUPPORT/ugui-helper/Assets/Editor/BuildUGUIProbe.cs"
    "$ALUMINIUM_PAYLOAD/Plugins/AluminiumBootstrap.dll"
    "$ALUMINIUM_PAYLOAD/Shaders/stock.shab"
    "$ALUMINIUM_PAYLOAD/Shaders/Deferred/deferredshaders.aluminium"
    "$ALUMINIUM_PAYLOAD/Shaders/Deferred/replacementshaders.aluminium"
    "$ALUMINIUM_TEXTURE_LOADER_PAYLOAD/Plugins/KSPTextureLoader.dll"
    "$ALUMINIUM_TEXTURE_LOADER_PAYLOAD/Plugins/KSPTextureLoader.Burst.dll"
    "$ALUMINIUM_TEXTURE_LOADER_PAYLOAD/Plugins/SharpDX.dll"
    "$ALUMINIUM_TEXTURE_LOADER_PAYLOAD/Plugins/SharpDX.DXGI.dll"
    "$ALUMINIUM_TEXTURE_LOADER_PAYLOAD/Plugins/SharpDX.Direct3D11.dll"
    "$PAYLOAD/source/Aluminium/SOURCE-REVISION.txt"
    "$PAYLOAD/source/Aluminium/plugin/AluminiumBootstrap.cs"
    "$PAYLOAD/source/Aluminium/unity/Assets/Editor/BuildDonor.cs"
    "$SCRIPT_DIR/PAYLOAD-SHA256.txt"
  )
  local required_file
  for required_file in $required; do
    [[ -f "$required_file" ]] || die "Installer payload is incomplete: $required_file"
  done
  [[ "$(sha256 "$ALUMINIUM_TEXTURE_LOADER_PAYLOAD/Plugins/KSPTextureLoader.dll")" ==
    "$EXPECTED_ALUMINIUM_TEXTURE_LOADER_SHA256" ]] || die "Bundled AluminiumTextureLoader checksum mismatch."
  [[ "$(sha256 "$ALUMINIUM_PAYLOAD/Shaders/Deferred/deferredshaders.aluminium")" ==
    "$EXPECTED_ALUMINIUM_DEFERRED_SHADERS_SHA256" ]] || die "Bundled Aluminium Deferred shader checksum mismatch."
  [[ "$(sha256 "$ALUMINIUM_PAYLOAD/Shaders/Deferred/replacementshaders.aluminium")" ==
    "$EXPECTED_ALUMINIUM_DEFERRED_REPLACEMENTS_SHA256" ]] || die "Bundled Aluminium Deferred replacement checksum mismatch."
  local checksum_report
  checksum_report=$(cd "$SCRIPT_DIR" && /usr/bin/shasum -a 256 -c PAYLOAD-SHA256.txt 2>&1) || {
    print -r -- "$checksum_report" | /usr/bin/awk '!/: OK$/' >&2
    die "Installer payload checksum verification failed."
  }
  print -r -- "Payload integrity: $(/usr/bin/wc -l < "$SCRIPT_DIR/PAYLOAD-SHA256.txt" | /usr/bin/tr -d ' ') files verified."
}

validate_harmony_repair_pack() {
  [[ -f "$PATCHES/patch-legacy-metadata.csx" ]] \
    || die "Harmony repair patcher is missing: $PATCHES/patch-legacy-metadata.csx"
  [[ "$(sha256 "$PATCHES/patch-legacy-metadata.csx")" == "$EXPECTED_HARMONY_PATCHER_SHA256" ]] \
    || die "Harmony repair patcher checksum mismatch."
  print -- "Harmony repair payload verified."
}

validate_unity() {
  if [[ ! -d "$unity_app" ]]; then
    print -u2 -r -- "
Unity 2021.3.45f2 is required but was not found at:
  $unity_app

Install Unity 2021.3.45f2 yourself through Unity Hub, including Mac Build
Support, and complete Unity's own license/sign-in flow. This pack will not
download Unity or accept its terms. Then rerun this installer, or pass:
  --unity /path/to/2021.3.45f2/Unity.app"
    exit 2
  fi
  [[ -x "$unity_app/Contents/MacOS/Unity" ]] || die "Unity executable is missing."
  [[ -d "$unity_app/Contents/PlaybackEngines/MacStandaloneSupport" ]] \
    || die "Unity Mac Build Support is missing. Add it in Unity Hub."
  [[ -f "$unity_app/Contents/MonoBleedingEdge/lib/mono/msbuild/Current/bin/Roslyn/csi.exe" ]] \
    || die "Unity's bundled C# scripting host is missing."
  local version
  version=$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' "$unity_app/Contents/Info.plist" 2>/dev/null || true)
  version=${version#Unity version }
  [[ "$version" == "2021.3.45f2" ]] || die "Unity 2021.3.45f2 is required; selected app reports '$version'."
}

validate_source() {
  local app="$source_root/KSP.app"
  local executable="$app/Contents/MacOS/KSP"
  local assembly="$app/Contents/Resources/Data/Managed/Assembly-CSharp.dll"
  local icon="$app/Contents/Resources/PlayerIcon.icns"
  [[ -d "$app" ]] || die "No KSP.app exists in $source_root"
  [[ -f "$source_root/buildID.txt" ]] || die "No buildID.txt exists in $source_root"
  [[ -d "$source_root/GameData/Squad" ]] || die "Stock GameData/Squad is missing."
  [[ -f "$executable" && -f "$assembly" && -f "$icon" ]] || die "The Intel KSP app is incomplete."
  /usr/bin/grep -q "build id = $EXPECTED_BUILD_ID" "$source_root/buildID.txt" \
    || die "Only KSP 1.12.5 build $EXPECTED_BUILD_ID is supported."
  local architecture
  architecture=$(/usr/bin/file "$executable")
  [[ "$architecture" == *"x86_64"* && "$architecture" != *"arm64"* ]] \
    || die "Select the original Intel-only KSP, not an ARM rebuild: $architecture"
  local actual
  actual=$(sha256 "$assembly")
  [[ "$actual" == "$EXPECTED_STOCK_ASSEMBLY_SHA256" ]] \
    || die "Stock Assembly-CSharp.dll is modified or unsupported (got $actual)."
  actual=$(sha256 "$icon")
  [[ "$actual" == "$EXPECTED_STOCK_ICON_SHA256" ]] \
    || die "Stock PlayerIcon.icns is modified or unsupported (got $actual)."
}

validate_destination() {
  [[ "$destination" == /* ]] || die "Destination must be absolute."
  [[ ! -e "$destination" && ! -L "$destination" ]] \
    || die "Destination already exists; refusing to overwrite it: $destination"
  [[ "${destination:h}" == "${source_root:h}" ]] \
    || die "Destination must be parallel to the Intel KSP folder (same parent)."
}

validate_space() {
  local mode=${1:-full}
  local script_device script_available destination_device destination_available
  IFS=$'\t' read -r script_device script_available <<< \
    "$(/bin/df -Pk "$SCRIPT_DIR" | /usr/bin/awk 'NR==2 {print $1 "\t" $4}')"
  [[ -n "$script_device" && "$script_available" == <-> ]] \
    || die "Could not determine free space for installer workspace: $SCRIPT_DIR"

  print -- "Disk-space budget (free space is checked before any build files are created):"
  if [[ "$mode" == download-only ]]; then
    printf '  %-29s need %5.1f GiB; have %5.1f GiB  %s\n' \
      "Tool download cache:" \
      "$(( REQUIRED_DOWNLOAD_ONLY_KIB / 1024.0 / 1024.0 ))" \
      "$(( script_available / 1024.0 / 1024.0 ))" "$SCRIPT_DIR"
    (( script_available >= REQUIRED_DOWNLOAD_ONLY_KIB )) \
      || die "Not enough free space for tool downloads at $SCRIPT_DIR (need 1 GiB)."
    print -- "Disk space: PASS for download-only mode."
    return
  fi

  IFS=$'\t' read -r destination_device destination_available <<< \
    "$(/bin/df -Pk "${destination:h}" | /usr/bin/awk 'NR==2 {print $1 "\t" $4}')"
  [[ -n "$destination_device" && "$destination_available" == <-> ]] \
    || die "Could not determine free space for destination staging: ${destination:h}"

  if [[ "$script_device" == "$destination_device" ]]; then
    local combined_required=$((REQUIRED_WORK_AND_DOWNLOAD_KIB + REQUIRED_DESTINATION_KIB))
    printf '  %-29s need %5.1f GiB; have %5.1f GiB  %s\n' \
      "All temporary + final files:" \
      "$(( combined_required / 1024.0 / 1024.0 ))" \
      "$(( script_available / 1024.0 / 1024.0 ))" "$SCRIPT_DIR"
    (( script_available >= combined_required )) \
      || die "Not enough free space on $script_device: the workspace, downloads, hidden staging runtime, and final KSPNative need 45 GiB together."
  else
    printf '  %-29s need %5.1f GiB; have %5.1f GiB  %s\n' \
      "Exports/project/build/tools:" \
      "$(( REQUIRED_WORK_AND_DOWNLOAD_KIB / 1024.0 / 1024.0 ))" \
      "$(( script_available / 1024.0 / 1024.0 ))" "$SCRIPT_DIR"
    printf '  %-29s need %5.1f GiB; have %5.1f GiB  %s\n' \
      "Hidden staging + KSPNative:" \
      "$(( REQUIRED_DESTINATION_KIB / 1024.0 / 1024.0 ))" \
      "$(( destination_available / 1024.0 / 1024.0 ))" "${destination:h}"
    (( script_available >= REQUIRED_WORK_AND_DOWNLOAD_KIB )) \
      || die "Not enough free space for exports, Unity caches, tools, and the player build at $SCRIPT_DIR (need 33 GiB)."
    (( destination_available >= REQUIRED_DESTINATION_KIB )) \
      || die "Not enough free space for the hidden staging runtime and KSPNative at ${destination:h} (need 12 GiB)."
  fi
  print -- "Disk space: PASS for AssetRipper exports, ILSpy output, Unity caches, build products, staging, and the final runtime."
}

require_risk_acknowledgement() {
  if [[ -f "$RISK_MARKER" ]] && /usr/bin/grep -Fxq "$RISK_ACK" "$RISK_MARKER"; then
    print -- "Saved first-run crash/mod risk acknowledgement found."
    return
  fi
  print -u2 -r -- "
WARNING: this is an experimental reconstructed game. Third-party mods are not
copied by this installer and will probably be incompatible. Severe native,
Unity, driver, or mod failures may crash or reboot the Mac.

To continue, type this sentence exactly:
$RISK_ACK"
  local entered
  IFS= read -r entered
  [[ "$entered" == "$RISK_ACK" ]] || die "Risk acknowledgement did not match exactly; nothing was downloaded or built."
  /bin/mkdir -p "${RISK_MARKER:h}"
  print -r -- "$RISK_ACK" > "$RISK_MARKER"
  print -r -- "Accepted: $(/bin/date -u '+%Y-%m-%dT%H:%M:%SZ')" >> "$RISK_MARKER"
}

download_sha256() {
  local label=$1 url=$2 expected=$3 output=$4
  if [[ -f "$output" && "$(sha256 "$output")" == "$expected" ]]; then
    print -r -- "Using cached $label"
    return
  fi
  local partial="$output.partial-$$"
  /usr/bin/curl --fail --location --retry 3 --continue-at - --output "$partial" "$url"
  [[ "$(sha256 "$partial")" == "$expected" ]] || die "$label download checksum mismatch."
  /bin/mv "$partial" "$output"
}

download_sha512() {
  local label=$1 url=$2 expected=$3 output=$4
  if [[ -f "$output" && "$(sha512 "$output")" == "$expected" ]]; then
    print -r -- "Using cached $label"
    return
  fi
  local partial="$output.partial-$$"
  /usr/bin/curl --fail --location --retry 3 --continue-at - --output "$partial" "$url"
  [[ "$(sha512 "$partial")" == "$expected" ]] || die "$label download checksum mismatch."
  /bin/mv "$partial" "$output"
}

unity_batch() {
  local project=$1 method=$2 log=$3
  shift 3
  "$unity_app/Contents/MacOS/Unity" -batchmode -quit -nographics -disable-assembly-updater \
    -projectPath "$project" -executeMethod "$method" -logFile "$log" "$@"
}

unity_timed() {
  local label=$1 estimate=$2 project_path=$3 method=$4 log_path=$5 stage_label=$6 stage_path=$7 expected_kib=$8
  shift 8
  unity_progress_run "$label" "$estimate" "$project_path" "$method" "$log_path" "$stage_label" "$stage_path" "$expected_kib" "$@"
}

copy_if_present() {
  local relative=$1
  if [[ -e "$source_root/$relative" ]]; then
    /usr/bin/ditto "$source_root/$relative" "$staging/$relative"
  fi
}

install_optional_deferred() {
  local target=$1 temporary_root=$2 receipt_path=$3
  local reply="" archive="$DOWNLOADS/Deferred-$DEFERRED_VERSION.zip" unpacked="$temporary_root/deferred"

  print -- ""
  print -- "Optional graphics: Deferred adds high-quality deferred lighting."
  print -- "Its HarmonyKSP and Shabby dependencies are already installed from their pinned upstream releases."
  if [[ ! -t 0 ]]; then
    print -- "Skipping optional Deferred install because standard input is not interactive."
    return 0
  fi
  print -n -- "Install Deferred $DEFERRED_VERSION from GitHub now? [y/N] "
  read -r reply || reply=""
  case "$reply" in
    [Yy]|[Yy][Ee][Ss]) ;;
    *) print -- "Deferred not installed."; return 0 ;;
  esac

  if [[ ! -f "$target/GameData/000_Harmony/0Harmony.dll" || ! -f "$target/GameData/Shabby/Shabby.dll" ]]; then
    print -u2 -- "ERROR: Deferred dependencies are missing from $target; Deferred was not installed."
    return 1
  fi
  download_sha256 "Deferred $DEFERRED_VERSION" "$DEFERRED_URL" "$DEFERRED_SHA256" "$archive"
  /bin/mkdir -p "$unpacked"
  /usr/bin/ditto -x -k "$archive" "$unpacked"
  if [[ ! -f "$unpacked/GameData/zzz_Deferred/Deferred.dll" || ! -d "$unpacked/GameData/zzz_Deferred/Shaders" ]]; then
    print -u2 -- "ERROR: Deferred release archive has an unexpected layout; Deferred was not installed."
    return 1
  fi
  /usr/bin/ditto "$unpacked/GameData/zzz_Deferred" "$target/GameData/zzz_Deferred"
  print -- "Installed Deferred $DEFERRED_VERSION from its GitHub release."
  {
    print -r -- "Deferred $DEFERRED_VERSION: $(sha256 "$target/GameData/zzz_Deferred/Deferred.dll")"
    print -r -- "Deferred release archive: $DEFERRED_SHA256"
  } >> "$receipt_path"
}

validate_harmony_repair_target() {
  [[ "$destination" == /* ]] || die "Repair destination must be absolute."
  [[ -d "$destination" && ! -L "$destination" ]] \
    || die "Harmony repair requires an existing KSPNative runtime: $destination"
  [[ -d "$destination/KSP.app" && -d "$destination/GameData" ]] \
    || die "Repair destination is not a KSP runtime: $destination"
  [[ -f "$destination/KSP.app/Contents/Resources/Data/Managed/Assembly-CSharp.dll" ]] \
    || die "Repair destination has no reconstructed Assembly-CSharp.dll."
  [[ -f "$destination/KSP.app/Contents/Resources/Data/Managed/Mono.Cecil.dll" ]] \
    || die "Repair destination has no Mono.Cecil.dll needed for the Harmony metadata bridge."
}

repair_harmony_loader() {
  local target=$1
  local mono="$unity_app/Contents/MonoBleedingEdge/bin/mono"
  local csi="$unity_app/Contents/MonoBleedingEdge/lib/mono/msbuild/Current/bin/Roslyn/csi.exe"
  local netstandard="$unity_app/Contents/MonoBleedingEdge/lib/mono/4.7.1-api/Facades/netstandard.dll"
  local target_cecil="$target/KSP.app/Contents/Resources/Data/Managed/Mono.Cecil.dll"
  local stamp repair_root backup_root receipt repaired_harmony moved=0

  validate_harmony_repair_target
  validate_unity
  [[ -x "$mono" && -f "$csi" && -f "$netstandard" ]] \
    || die "Unity's managed repair tools are incomplete."
  if /usr/bin/pgrep -f "$target/KSP.app/Contents/MacOS/KSP" >/dev/null 2>&1; then
    die "Quit KSPNative before repairing Harmony: $target"
  fi

  print -r -- "Repair target: $target"
  print -r -- "Unity repair host: $unity_app"

  step "2/2 Restore the pinned ARM Harmony loader"
  /bin/mkdir -p "$DOWNLOADS"
  download_sha256 "HarmonyKSP 2.2.1 loader layout" "$HARMONYKSP_URL" "$HARMONYKSP_SHA256" "$DOWNLOADS/HarmonyKSP-2.2.1.0.zip"
  download_sha256 "Lib.Harmony 2.4.2" "$LIBHARMONY_URL" "$LIBHARMONY_SHA256" "$DOWNLOADS/lib.harmony.2.4.2.nupkg"

  repair_root=$(/usr/bin/mktemp -d "${target:h}/.KSPNative-harmony-repair.XXXXXX") \
    || die "Could not create a local Harmony-repair workspace."
  /bin/mkdir -p "$repair_root/harmonyksp" "$repair_root/libharmony" \
    "$repair_root/prepared/GameData"
  /usr/bin/ditto -x -k "$DOWNLOADS/HarmonyKSP-2.2.1.0.zip" "$repair_root/harmonyksp"
  /usr/bin/ditto -x -k "$DOWNLOADS/lib.harmony.2.4.2.nupkg" "$repair_root/libharmony"
  [[ "$(sha256 "$repair_root/libharmony/lib/net472/0Harmony.dll")" == "$EXPECTED_HARMONY_UNPATCHED_SHA256" ]] \
    || die "Lib.Harmony repair input is not the audited 2.4.2 assembly."
  [[ "$(sha256 "$repair_root/harmonyksp/GameData/000_Harmony/HarmonyInstallChecker.dll")" == "$EXPECTED_HARMONY_CHECKER_SHA256" ]] \
    || die "HarmonyKSP repair input has an unexpected install checker."

  repaired_harmony="$repair_root/0Harmony.armcompat.dll"
  "$mono" "$csi" /r:"$netstandard" /r:"$target_cecil" -- \
    "$PATCHES/patch-legacy-metadata.csx" "$repair_root/libharmony/lib/net472/0Harmony.dll" "$repaired_harmony"

  /usr/bin/ditto "$repair_root/harmonyksp/GameData/000_Harmony" "$repair_root/prepared/GameData/000_Harmony"
  /bin/cp "$repaired_harmony" "$repair_root/prepared/GameData/000_Harmony/0Harmony.dll"

  stamp=$(/bin/date '+%Y%m%d-%H%M%S')
  backup_root="$target/.KSPNative-harmony-backup-$stamp-$$"
  [[ ! -e "$backup_root" && ! -L "$backup_root" ]] || die "Harmony repair backup path already exists: $backup_root"
  /bin/mkdir "$backup_root"
  if [[ -e "$target/GameData/000_Harmony" || -L "$target/GameData/000_Harmony" ]]; then
    /bin/mv "$target/GameData/000_Harmony" "$backup_root/000_Harmony"
    moved=1
  fi
  /bin/mv "$repair_root/prepared/GameData/000_Harmony" "$target/GameData/000_Harmony"
  if (( ! moved )); then /bin/rmdir "$backup_root"; fi

  receipt="$target/KSPNative-harmony-repair.txt"
  {
    print -- "Harmony repair: $(/bin/date -u '+%Y-%m-%dT%H:%M:%SZ')"
    print -r -- "Harmony 2.4.2 ARM bridge: $(sha256 "$target/GameData/000_Harmony/0Harmony.dll")"
    print -r -- "Harmony install checker: $(sha256 "$target/GameData/000_Harmony/HarmonyInstallChecker.dll")"
    if (( moved )); then print -r -- "Previous Harmony backup: $backup_root"; fi
    print -- ""
  } >> "$receipt"
  case "$repair_root" in
    "${target:h}"/.KSPNative-harmony-repair.*) /bin/rm -rf -- "$repair_root" ;;
    *) die "Refusing unexpected Harmony-repair cleanup path: $repair_root" ;;
  esac
  print -- "Harmony repair complete."
  if (( moved )); then print -r -- "Previous Harmony loader was moved to: $backup_root"; fi
  print -r -- "Repair receipt: $receipt"
  /usr/bin/shasum -a 256 "$target/GameData/000_Harmony/0Harmony.dll"
}

while (( $# )); do
  case "$1" in
    --source) (( $# >= 2 )) || die "--source needs a path"; source_root=$2; shift 2 ;;
    --unity) (( $# >= 2 )) || die "--unity needs a path"; unity_app=$2; shift 2 ;;
    --destination) (( $# >= 2 )) || die "--destination needs a path"; destination=$2; shift 2 ;;
    --check) check_only=1; shift ;;
    --download-only) download_only=1; shift ;;
    --launch) launch_after=1; shift ;;
    --keep-work) keep_work=1; shift ;;
    --repair-harmony) repair_harmony=1; shift ;;
    -h|--help) usage; exit 0 ;;
    *) die "Unknown option: $1" ;;
  esac
done

if (( repair_harmony )); then
  [[ -z "$source_root" ]] || die "--repair-harmony does not use --source."
  (( ! check_only && ! download_only && ! launch_after && ! keep_work )) \
    || die "--repair-harmony cannot be combined with --check, --download-only, --launch, or --keep-work."
  [[ -n "$destination" ]] || die "--repair-harmony requires --destination /path/to/existing/KSPNative."
  destination=${destination:A}
  banner
  step "1/2 Validate the repair pack, existing KSPNative runtime, and Unity repair host"
  validate_harmony_repair_pack
  repair_harmony_loader "$destination"
  exit 0
fi

banner

step "1/13 Validate this reconstruction pack"
validate_pack

step "2/13 Locate and validate the owned Intel KSP 1.12.5 install"
if [[ -z "$source_root" ]]; then source_root=$(detect_source); fi
source_root=$(canonical_source "$source_root")
validate_source
if [[ -z "$destination" ]]; then destination="${source_root:h}/KSPNative"; else destination="${destination:A}"; fi
validate_destination
print -r -- "Intel source: $source_root"
print -r -- "New runtime:  $destination"

step "3/13 Check Unity and build capacity"
if (( download_only )) && [[ ! -d "$unity_app" ]]; then
  print -u2 -- "Unity is not installed yet. Tool downloads may continue, but a build cannot."
  print -u2 -- "Install Unity 2021.3.45f2 plus Mac Build Support yourself before the real run."
else
  validate_unity
  print -r -- "Unity:       $unity_app"
  print -- "Unity was only checked; it was not downloaded or licensed by this script."
fi
if (( download_only )); then validate_space download-only; else validate_space full; fi
if (( check_only )); then
  print -u2 -r -- "First real build will require typing exactly:
  $RISK_ACK"
  print -- "CHECK PASSED: nothing was downloaded, exported, built, or installed."
  exit 0
fi

(( download_only )) || require_risk_acknowledgement

step "4/13 Download and verify freely downloadable reconstruction tools"
/bin/mkdir -p "$DOWNLOADS"
download_sha256 "AssetRipper 1.3.14 ARM64" "$ASSETRIPPER_URL" "$ASSETRIPPER_SHA256" "$DOWNLOADS/AssetRipper-1.3.14-mac-arm64.zip"
download_sha256 "ILSpy command line 11.0.0.9335-rc" "$ILSPY_URL" "$ILSPY_SHA256" "$DOWNLOADS/ilspycmd.11.0.0.9335-rc.nupkg"
download_sha512 ".NET runtime 10.0.10 ARM64" "$DOTNET_URL" "$DOTNET_SHA512" "$DOWNLOADS/dotnet-runtime-10.0.10-osx-arm64.tar.gz"
download_sha256 "UABEA v8 asset library" "$UABEA_URL" "$UABEA_SHA256" "$DOWNLOADS/uabea-v8-ubuntu.zip"
download_sha256 "HarmonyKSP 2.2.1 loader layout" "$HARMONYKSP_URL" "$HARMONYKSP_SHA256" "$DOWNLOADS/HarmonyKSP-2.2.1.0.zip"
download_sha256 "Lib.Harmony 2.4.2" "$LIBHARMONY_URL" "$LIBHARMONY_SHA256" "$DOWNLOADS/lib.harmony.2.4.2.nupkg"
download_sha256 "Shabby 0.4.2" "$SHABBY_URL" "$SHABBY_SHA256" "$DOWNLOADS/Shabby-0.4.2.zip"
download_sha256 "ModuleManager 4.2.3" "$MODULEMANAGER_URL" "$MODULEMANAGER_SHA256" "$DOWNLOADS/ModuleManager-4.2.3.zip"
if (( download_only )); then
  print -r -- "DOWNLOADS READY: $DOWNLOADS"
  exit 0
fi

local_stamp=$(/bin/date +%Y%m%d-%H%M%S)
work_root="$SCRIPT_DIR/work/rebuild-$local_stamp-$$"
tools_root="$work_root/tools"
hybrid_root="$work_root/assetripper-hybrid"
dll_root="$work_root/assetripper-dll"
project="$hybrid_root/ExportedProject"
recovered="$work_root/Recovered"
built_app="$work_root/KSP.app"
staging="${destination:h}/.${destination:t}.installing-$local_stamp-$$"
[[ ! -e "$work_root" && ! -e "$staging" ]] || die "Unexpected temporary path collision."
/bin/mkdir -p "$tools_root/assetripper" "$tools_root/ilspy" "$tools_root/dotnet" "$tools_root/uabea" \
  "$tools_root/mods/harmonyksp" "$tools_root/mods/libharmony" \
  "$tools_root/mods/shabby" "$tools_root/mods/modulemanager"

step "5/13 Unpack the downloaded tools into an isolated workspace"
/usr/bin/ditto -x -k "$DOWNLOADS/AssetRipper-1.3.14-mac-arm64.zip" "$tools_root/assetripper"
/bin/chmod +x "$tools_root/assetripper/AssetRipper.GUI.Free"
/usr/bin/ditto -x -k "$DOWNLOADS/ilspycmd.11.0.0.9335-rc.nupkg" "$tools_root/ilspy"
/usr/bin/tar -xzf "$DOWNLOADS/dotnet-runtime-10.0.10-osx-arm64.tar.gz" -C "$tools_root/dotnet"
/usr/bin/unzip -q -j "$DOWNLOADS/uabea-v8-ubuntu.zip" AssetsTools.NET.dll classdata.tpk -d "$tools_root/uabea"
/usr/bin/ditto -x -k "$DOWNLOADS/HarmonyKSP-2.2.1.0.zip" "$tools_root/mods/harmonyksp"
/usr/bin/ditto -x -k "$DOWNLOADS/lib.harmony.2.4.2.nupkg" "$tools_root/mods/libharmony"
/usr/bin/ditto -x -k "$DOWNLOADS/Shabby-0.4.2.zip" "$tools_root/mods/shabby"
/usr/bin/ditto -x -k "$DOWNLOADS/ModuleManager-4.2.3.zip" "$tools_root/mods/modulemanager"
[[ -x "$tools_root/dotnet/dotnet" && -f "$tools_root/ilspy/tools/net10.0/any/ilspycmd.dll" ]] \
  || die "Downloaded tool extraction was incomplete."
[[ "$(sha256 "$tools_root/mods/libharmony/lib/net472/0Harmony.dll")" == "$EXPECTED_HARMONY_UNPATCHED_SHA256" ]] \
  || die "Lib.Harmony net472 input is not the audited 2.4.2 assembly."
[[ "$(sha256 "$tools_root/mods/harmonyksp/GameData/000_Harmony/HarmonyInstallChecker.dll")" == "$EXPECTED_HARMONY_CHECKER_SHA256" ]] \
  || die "HarmonyKSP install-checker checksum mismatch."
[[ "$(sha256 "$tools_root/mods/shabby/GameData/Shabby/Shabby.dll")" == "$EXPECTED_SHABBY_UNPATCHED_SHA256" ]] \
  || die "Shabby patch input checksum mismatch."
[[ "$(sha256 "$tools_root/mods/modulemanager/ModuleManager.4.2.3.dll")" == "$EXPECTED_MODULEMANAGER_SHA256" ]] \
  || die "ModuleManager assembly checksum mismatch."

step "6/13 Recover two clean Unity projects from the Intel KSP data"
timed_run "AssetRipper Hybrid" "about 2–8 minutes" "$work_root/assetripper-hybrid.log" \
  "export" "$hybrid_root/ExportedProject" "$EXPECTED_ASSETRIPPER_EXPORT_KIB" \
  /usr/bin/env KSP_NATIVE_ASSERTRIPPER_HEARTBEAT=0 python3 "$SCRIPTS/run-assetripper-export.py" "$tools_root/assetripper/AssetRipper.GUI.Free" \
  "$source_root/KSP.app/Contents/Resources/Data" "$hybrid_root" Hybrid "$work_root/assetripper-hybrid.log"
timed_run "AssetRipper DLL map" "about 2–8 minutes" "$work_root/assetripper-dll.log" \
  "export" "$dll_root/ExportedProject" "$EXPECTED_ASSETRIPPER_EXPORT_KIB" \
  /usr/bin/env KSP_NATIVE_ASSERTRIPPER_HEARTBEAT=0 python3 "$SCRIPTS/run-assetripper-export.py" "$tools_root/assetripper/AssetRipper.GUI.Free" \
  "$source_root/KSP.app/Contents/Resources/Data" "$dll_root" DllExportWithoutRenaming "$work_root/assetripper-dll.log"
python3 "$SCRIPTS/remap_ksp_scripts.py" "$project/Assets" "$dll_root/ExportedProject/Assets" --apply

step "7/13 Decompile the stock game code with ILSpy and apply the ARM patch set"
timed_run "ILSpy" "about 15–60 seconds" "" \
  "recovered source" "$recovered" "$EXPECTED_ILSPY_KIB" \
  "$tools_root/dotnet/dotnet" "$tools_root/ilspy/tools/net10.0/any/ilspycmd.dll" \
  -p --nested-directories -lv CSharp7_3 \
  -r "$source_root/KSP.app/Contents/Resources/Data/Managed" -o "$recovered" \
  "$source_root/KSP.app/Contents/Resources/Data/Managed/Assembly-CSharp.dll"
python3 "$SCRIPTS/normalize-ilspy-source.py" "$recovered"
/usr/bin/patch --batch --forward --silent -p1 -d "$recovered" < "$PATCHES/KSP-1.12.5-ilspy-11.0.0.9335-to-native.patch"
python3 "$PATCHES/sanitize-decompiler-output.py" --apply "$recovered"
/usr/bin/patch --batch --forward --silent -p1 -d "$recovered" < "$PATCHES/KSP-1.12.5-unity-2021-compat.patch"
[[ $(find "$recovered" -type f -name '*.cs' | /usr/bin/wc -l | /usr/bin/tr -d ' ') == 3301 ]] \
  || die "Patched recovered source count is not 3301."

step "8/13 Assemble and repair the clean Unity source project"
/usr/bin/ditto "$BUILD_SUPPORT/Assets" "$project/Assets"
/usr/bin/ditto "$source_root/KSP.app/Contents/Resources/Data/Managed/Assembly-CSharp-firstpass.dll" \
  "$project/Assets/Plugins/Assembly-CSharp-firstpass.dll"
/usr/bin/ditto "$dll_root/ExportedProject/Assets/Plugins/Assembly-CSharp-firstpass.dll.meta" \
  "$project/Assets/Plugins/Assembly-CSharp-firstpass.dll.meta"
/bin/mkdir -p "$project/Assets/Scripts/Recovered" "$project/tools"
/usr/bin/ditto "$BUILD_SUPPORT/tools" "$project/tools"
/usr/bin/ditto "$recovered" "$project/Assets/Scripts/Recovered"
/usr/bin/patch --batch --forward --silent -p1 -d "$project" \
  < "$PATCHES/KSP-1.12.5-unity-2021-maneuver-editor.patch"
/usr/bin/patch --batch --forward --silent -p1 -d "$project" \
  < "$PATCHES/KSP-1.12.5-unity-2021-eva-chute.patch"
/bin/cp "$PATCHES/fix-recovered-animation-names.py" "$PATCHES/fix-recovered-sprite-metadata.csx" \
  "$PATCHES/restore-kspskin.csx" "$PATCHES/patch-legacy-metadata.csx" "$project/tools/"
for obsolete in "$project/Assets/Plugins/Assembly-CSharp.dll" "$project/Assets/Plugins/Assembly-CSharp.dll.meta" \
  "$project/Assets/Scripts/Assembly-CSharp" "$project/Assets/Scripts/Assembly-CSharp.meta" \
  "$project/Assets/Plugins/Assembly-CSharp-firstpass" "$project/Assets/Plugins/Assembly-CSharp-firstpass.meta"; do
  if [[ -e "$obsolete" ]]; then /bin/mv "$obsolete" "$work_root/${obsolete:t}.removed"; fi
done
python3 "$SCRIPTS/patch-firstpass-assets.py" "$project/Assets"
/usr/bin/patch --batch --forward --silent -p1 -d "$project" < "$PATCHES/FILEIO-Skin-recovery.patch"
/usr/bin/patch --batch --forward --silent -p1 -d "$project/Assets/GameObject" \
  < "$PATCHES/KSP-1.12.5-unity-2021-prefab-repair.patch"
/usr/bin/patch --batch --forward --silent -p1 -d "$project/Assets/Resources/shaders/ui shaders" \
  < "$PATCHES/KSP-1.12.5-unity-2021-ui-transparent-plus2.patch"
for scaled_space_texture in KerbinScaledSpace300.png Eve2_00.png NewMunSurfaceMap00.png \
  newoceanmoon00.png snowydwarfplanet00.png moho01.png; do
  texture_meta="$project/Assets/Texture2D/$scaled_space_texture.meta"
  [[ -f "$texture_meta" && $(/usr/bin/grep -c '^  alphaIsTransparency: 1$' "$texture_meta") == 1 ]] \
    || die "$scaled_space_texture importer metadata did not match the clean export."
  /usr/bin/sed -i '' 's/^  alphaIsTransparency: 1$/  alphaIsTransparency: 0/' "$texture_meta"
done

mono="$unity_app/Contents/MonoBleedingEdge/bin/mono"
csi="$unity_app/Contents/MonoBleedingEdge/lib/mono/msbuild/Current/bin/Roslyn/csi.exe"
assets_tools="$tools_root/uabea/AssetsTools.NET.dll"
classdata="$tools_root/uabea/classdata.tpk"
netstandard="$unity_app/Contents/MonoBleedingEdge/lib/mono/4.7.1-api/Facades/netstandard.dll"
"$mono" "$csi" /r:"$netstandard" /r:"$assets_tools" -- "$project/tools/fix-recovered-sprite-metadata.csx" \
  "$classdata" "$source_root/KSP.app/Contents/Resources/Data" --apply
"$mono" "$csi" /r:"$netstandard" /r:"$assets_tools" -- "$project/tools/restore-kspskin.csx" \
  "$classdata" "$source_root/KSP.app/Contents/Resources/Data" --apply

step "9/13 Generate Unity 2021 UGUI and apply the audited legacy ABI bridge"
ugui_workspace=$(/usr/bin/mktemp -d /tmp/kspnative-ugui.XXXXXXXXXX)
ugui_helper="$ugui_workspace/project"
/usr/bin/ditto "$BUILD_SUPPORT/ugui-helper" "$ugui_helper"
ugui_probe="$ugui_workspace/UGUIProbe.app"
UGUI_PROBE_OUTPUT="$ugui_probe" unity_timed "Unity UGUI helper" "about 30–90 seconds" \
  "$ugui_helper" BuildUGUIProbe.Run "$work_root/ugui-helper.log" \
  "UGUI probe" "$ugui_probe" "$EXPECTED_UGUI_KIB"
ugui_source="$ugui_probe/Contents/Resources/Data/Managed/UnityEngine.UI.dll"
python3 "$PATCHES/normalize-unity-ugui-probe.py" "$ugui_source"
ugui_source_hash="$(sha256 "$ugui_source")"
[[ "$ugui_source_hash" == "$EXPECTED_UGUI_2021_NORMALIZED_SHA256" ]] \
  || die "Normalized Unity 2021 UGUI checksum mismatch (got $ugui_source_hash; expected $EXPECTED_UGUI_2021_NORMALIZED_SHA256)."
/usr/bin/bspatch "$ugui_source" "$work_root/UnityEngine.UI.dll" "$PATCHES/UnityEngine.UI-2021.3.45f2-to-legacy-compat.bsdiff"
[[ "$(sha256 "$work_root/UnityEngine.UI.dll")" == "$EXPECTED_UGUI_PATCHED_SHA256" ]] \
  || die "Patched UGUI assembly checksum mismatch."
/bin/cp "$work_root/UnityEngine.UI.dll" "$project/Assets/Plugins/UnityEngine.UI.dll"

step "10/13 Import the clean Unity project"
unity_timed "Unity clean project import" "usually 5–10 minutes after source sanitization" \
  "$project" ImportNativeProject.Run "$work_root/import-native-project.log" \
  "Unity Library" "$project/Library" "$EXPECTED_IMPORT_LIBRARY_KIB"
/usr/bin/grep -q 'KSP_NATIVE_IMPORT_COMPLETE' "$work_root/import-native-project.log" \
  || die "Unity clean import did not reach its completion marker."
python3 "$project/tools/fix-recovered-animation-names.py" --apply
python3 "$project/tools/fix-recovered-animation-names.py"

step "11/13 Remap and audit recovered serialized scripts"
unity_timed "Recovered script remap" "usually 1–5 minutes after the clean import" \
  "$project" PrepareNativeProject.Run "$work_root/prepare-native-project.log" \
  "Unity Library" "$project/Library" "$EXPECTED_IMPORT_LIBRARY_KIB"
/usr/bin/grep -q 'replaced references: 5413' "$project/script-remap-report.txt" \
  || die "Recovered game script remap did not reach the audited 5413 references."
/usr/bin/grep -q 'ParticleScaler references replaced: 170' "$project/firstpass-remap-report.txt" \
  || die "Firstpass script remap did not reach the audited 170 references."

step "12/13 Build the 18-scene Universal KSP player"
KSP_ARM_OUTPUT="$built_app" unity_timed_no_progress "Unity 18-scene player build" "usually 2–5 minutes after import" \
  "$project" BuildArm64.Run "$work_root/build-arm64-player.log"
[[ -f "$built_app/Contents/MacOS/KSP" ]] || die "Unity did not produce KSP.app."
architecture=$(/usr/bin/file "$built_app/Contents/MacOS/KSP")
[[ "$architecture" == *"arm64"* && "$architecture" == *"x86_64"* ]] \
  || die "Unity output is not Universal: $architecture"
built_dll="$built_app/Contents/Resources/Data/Managed/Assembly-CSharp.dll"
patched_dll="$work_root/Assembly-CSharp.armcompat.dll"
"$mono" "$csi" /r:"$netstandard" /r:"$project/Assets/Plugins/Mono.Cecil.dll" -- \
  "$project/tools/patch-legacy-metadata.csx" "$built_dll" "$patched_dll"
/bin/mv "$patched_dll" "$built_dll"
"$mono" "$csi" /r:"$netstandard" /r:"$assets_tools" -- \
  "$project/tools/fix-recovered-sprite-metadata.csx" "$classdata" \
  "$source_root/KSP.app/Contents/Resources/Data" \
  --built-data="$built_app/Contents/Resources/Data"
"$mono" "$csi" /r:"$netstandard" /r:"$assets_tools" -- \
  "$project/tools/restore-kspskin.csx" "$classdata" \
  "$source_root/KSP.app/Contents/Resources/Data" \
  "$built_app/Contents/Resources/Data/sharedassets0.assets"

step "13/13 Create, sign, and verify the parallel KSPNative game with Aluminium"
/bin/cp "$tools_root/mods/libharmony/lib/net472/0Harmony.dll" "$work_root/0Harmony.unpatched.dll"
"$mono" "$csi" /r:"$netstandard" /r:"$project/Assets/Plugins/Mono.Cecil.dll" -- \
  "$project/tools/patch-legacy-metadata.csx" "$work_root/0Harmony.unpatched.dll" "$work_root/0Harmony.armcompat.dll"
/usr/bin/bspatch "$tools_root/mods/shabby/GameData/Shabby/Shabby.dll" \
  "$work_root/Shabby.armcompat.dll" "$PATCHES/Shabby-0.4.2-to-0.4.2-arm.bsdiff"
[[ "$(sha256 "$work_root/Shabby.armcompat.dll")" == "$EXPECTED_SHABBY_PATCHED_SHA256" ]] \
  || die "Patched Shabby checksum mismatch."
/usr/bin/sed -i '' 's/"VERSION": "0.4.2.0"/"VERSION": "0.4.2-arm"/' \
  "$tools_root/mods/shabby/GameData/Shabby/Shabby.version"
/bin/mkdir -p "$staging/GameData"
for item in Internals Missions Parts Plugins Resources Ships sounds thumbs UserLoadingScreens \
  LegalNotice.txt Physics.cfg SteamDep.txt buildID.txt readme.txt settings.cfg saves; do
  copy_if_present "$item"
done
/usr/bin/ditto "$source_root/GameData/Squad" "$staging/GameData/Squad"
if [[ -d "$source_root/GameData/SquadExpansion" ]]; then
  /usr/bin/ditto "$source_root/GameData/SquadExpansion" "$staging/GameData/SquadExpansion"
fi
/usr/bin/ditto "$built_app" "$staging/KSP.app"
/bin/cp "$source_root/KSP.app/Contents/Resources/PlayerIcon.icns" \
  "$staging/KSP.app/Contents/Resources/PlayerIcon.icns"
/usr/bin/ditto "$tools_root/mods/harmonyksp/GameData/000_Harmony" "$staging/GameData/000_Harmony"
/bin/cp "$work_root/0Harmony.armcompat.dll" "$staging/GameData/000_Harmony/0Harmony.dll"
/usr/bin/ditto "$tools_root/mods/shabby/GameData/Shabby" "$staging/GameData/Shabby"
/bin/cp "$work_root/Shabby.armcompat.dll" "$staging/GameData/Shabby/Shabby.dll"
/usr/bin/ditto "$ALUMINIUM_PAYLOAD" "$staging/GameData/$ALUMINIUM_GAME_DATA_NAME"
/usr/bin/ditto "$ALUMINIUM_TEXTURE_LOADER_PAYLOAD" \
  "$staging/GameData/$ALUMINIUM_TEXTURE_LOADER_GAME_DATA_NAME"
/bin/cp "$tools_root/mods/modulemanager/ModuleManager.4.2.3.dll" "$staging/GameData/ModuleManager.4.2.3.dll"
/usr/bin/codesign --force --deep --sign - "$staging/KSP.app"
/usr/bin/codesign --verify --deep --strict "$staging/KSP.app"
receipt="$staging/KSPNative-install.txt"
{
  print -- "KSPNative clean-room reconstruction receipt"
  print -- "Installed: $(/bin/date -u '+%Y-%m-%dT%H:%M:%SZ')"
  print -r -- "Intel source: $source_root"
  print -r -- "Unity: $unity_app"
  print -r -- "KSP executable: $(sha256 "$staging/KSP.app/Contents/MacOS/KSP")"
  print -r -- "Assembly-CSharp.dll: $(sha256 "$staging/KSP.app/Contents/Resources/Data/Managed/Assembly-CSharp.dll")"
  print -r -- "Intel KSP icon: $(sha256 "$staging/KSP.app/Contents/Resources/PlayerIcon.icns")"
  print -r -- "Harmony 2.4.2 ARM bridge: $(sha256 "$staging/GameData/000_Harmony/0Harmony.dll")"
  print -r -- "Harmony install checker: $(sha256 "$staging/GameData/000_Harmony/HarmonyInstallChecker.dll")"
  print -r -- "Shabby 0.4.2-arm: $(sha256 "$staging/GameData/Shabby/Shabby.dll")"
  print -r -- "ModuleManager 4.2.3: $(sha256 "$staging/GameData/ModuleManager.4.2.3.dll")"
  print -r -- "Aluminium bootstrap: $(sha256 "$staging/GameData/$ALUMINIUM_GAME_DATA_NAME/Plugins/AluminiumBootstrap.dll")"
  print -r -- "Aluminium stock shaders: $(sha256 "$staging/GameData/$ALUMINIUM_GAME_DATA_NAME/Shaders/stock.shab")"
  print -r -- "Aluminium Deferred custom shaders: $(sha256 "$staging/GameData/$ALUMINIUM_GAME_DATA_NAME/Shaders/Deferred/deferredshaders.aluminium")"
  print -r -- "Aluminium Deferred replacements: $(sha256 "$staging/GameData/$ALUMINIUM_GAME_DATA_NAME/Shaders/Deferred/replacementshaders.aluminium")"
  print -r -- "AluminiumTextureLoader: $(sha256 "$staging/GameData/$ALUMINIUM_TEXTURE_LOADER_GAME_DATA_NAME/Plugins/KSPTextureLoader.dll")"
} > "$receipt"
[[ ! -e "$destination" ]] || die "Destination appeared during build; staging remains at $staging"
/bin/mv "$staging" "$destination"
receipt="$destination/KSPNative-install.txt"

print -- ""
print -- "Final verification:"
/usr/bin/file "$destination/KSP.app/Contents/MacOS/KSP"
/usr/bin/codesign --verify --deep --strict --verbose=2 "$destination/KSP.app"
/usr/bin/shasum -a 256 "$destination/GameData/ModuleManager.4.2.3.dll" \
  "$destination/GameData/000_Harmony/0Harmony.dll" "$destination/GameData/Shabby/Shabby.dll" \
  "$destination/GameData/$ALUMINIUM_GAME_DATA_NAME/Plugins/AluminiumBootstrap.dll" \
  "$destination/GameData/$ALUMINIUM_GAME_DATA_NAME/Shaders/stock.shab" \
  "$destination/GameData/$ALUMINIUM_GAME_DATA_NAME/Shaders/Deferred/deferredshaders.aluminium" \
  "$destination/GameData/$ALUMINIUM_GAME_DATA_NAME/Shaders/Deferred/replacementshaders.aluminium" \
  "$destination/GameData/$ALUMINIUM_TEXTURE_LOADER_GAME_DATA_NAME/Plugins/KSPTextureLoader.dll"

install_optional_deferred "$destination" "$work_root" "$receipt" || \
  print -u2 -- "WARNING: KSPNative was installed, but the optional Deferred install did not complete."

case "$ugui_workspace" in
  /tmp/kspnative-ugui.*) /bin/rm -rf -- "$ugui_workspace" ;;
  *) die "Refusing unexpected UGUI workspace cleanup path: $ugui_workspace" ;;
esac

if (( keep_work )); then
  print -r -- "Recovery workspace retained at: $work_root"
else
  case "$work_root" in
    "$SCRIPT_DIR"/work/rebuild-*) /bin/rm -rf -- "$work_root" ;;
    *) die "Refusing unexpected cleanup path: $work_root" ;;
  esac
fi

print -- ""
print -r -- "INSTALLED: $destination"
print -- "The Intel KSP and every pre-existing ARM install were left untouched."
print -- "Launch with:"
print -r -- "  open '$destination/KSP.app' --args -AppleMagnifiedMode YES -force-metal"
if (( launch_after )); then
  /usr/bin/open "$destination/KSP.app" --args -AppleMagnifiedMode YES -force-metal
fi
