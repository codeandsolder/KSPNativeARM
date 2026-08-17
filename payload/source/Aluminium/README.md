# KSP Metal port prototype

Reversible tooling for running stock macOS KSP 1.12.5 with Metal, plus an
exact-Unity-version donor project and a tiny runtime shader replacement plugin.
Recovered stock shaders are named `Metal/<original shader path>`.

The definitive Git worktree for this mod is
`~/Developer/Kerbal/Aluminium`.

## Local installs

- `~/Library/Application Support/Steam/steamapps/common/Kerbal Space Program ARM`
  is the Metal-patched Apple-Silicon test install.
- `~/Library/Application Support/Steam/steamapps/common/Kerbal Space Program`
  is the Intel/macOS install.
- `~/kerbal/KSP-ILSpy-2021-ARM-Run` is the recovered-source ARM64 install.

## Prepare and build the donor

The definitive local Unity 2019 shader inputs live in the sibling
`~/Developer/Kerbal/Unity2019ShaderReferences` bundle: official
Unity 2019.4.18f1 built-in shaders, the retained Squad PartTools shader
snapshot, and TextMesh Pro 2.1.6. `prepare_donor.py` recreates the ignored
Unity asset folders exclusively from that bundle. The exact editor package is
extracted under `build/unity-extracted` when it is not installed through Unity
Hub.

```sh
python3 prepare_donor.py --self-test
python3 prepare_donor.py
./build_donor.sh

KSP=~/Library/Application\ Support/Steam/steamapps/common/Kerbal\ Space\ Program\ ARM
./build_plugin.sh "$KSP"
```

Unity 2019.4's legacy licensing code expects the standard directory
`/Library/Application Support/Unity` to exist. Create it once as root-owned
mode `755`; do not use the old installer's world-writable permissions.

The build produces `build/donor/stock.shab`, one `build/donor/<mod>.shab` per
optional support config, and `build/plugin/AluminiumBootstrap.dll`. Staging
installs every bundle; the existing `SHABBY:NEEDS[...]` config gates whether a
mod's shader names are ever mapped. Shabby handles bundle loading and
`Shader.Find`; the tiny bootstrap fixes already-serialized unsupported
materials and Unity's built-in screen-shadow/lens-flare shader slots.
`build_donor.sh` also replaces `GameData/000_Aluminium` in all three local installs
listed above with the newly staged mod.

Deferred itself remains the pinned, unmodified upstream release. On native ARM,
Aluminium redirects Deferred's two private bundle lookups to the Metal builds
under `Shaders/Deferred`, then registers the supported replacement set with
Shabby after its normal GameDatabase scan. Staging requires and copies both
Aluminium-owned bundles.
Squad's compiled GLCore programs are recovered with UnityPy, checked through
ANGLE's Metal backend, and reconstructed in the donor project with their stock
material property and coordinate contracts.

`Config/00-stock.cfg` is loaded unconditionally and contains the complete
stock baseline: loading/UI, KSC/VAB, terrain, planets, and material repairs.
Optional packs live in their own cfg, gated by ModuleManager. The donor builder
and staging step read/copy every `Config/**/*.cfg` file. Parallax Continued is
not among them: its official macOS bundles already include Metal programs.

See [THIRD_PARTY_SHADERS.md](THIRD_PARTY_SHADERS.md) for the complete worked
MechJeb2/SCANsat example: shader inventory, source/recovery, a Metal donor,
conditional config, and regression verification.

Material-specific repairs live in `ALUMINIUM/FORCE` nodes, not in the bootstrap.
Rules are evaluated top-to-bottom and use exactly one matcher: `name` matches
the material and Unity's usual parenthesized instance suffix, `prefix` matches
the beginning of the material name, and `contains` matches anywhere in it.
Add a rule there when a serialized material needs a donor shader before its
original shader-name replacement can run.

## Reproducible regression launches

Commit every shader experiment, then launch it with:

```sh
./launch_regression.sh
```

The launcher refuses a dirty worktree or an existing KSP process, rebuilds and
stages the plugin and donor, then stores captures under
`build/captures/<source commit>/<install commit>/<UTC run>/` with both commit
records and binary hashes. The separate `~/kerbal/AluminiumInstall`
repository snapshots only the files and links changed in the live KSP install.
Never compare screenshots from an uncommitted manual launch.

## Recurring failure patterns

- Shabby loads every shader in every `.shab` bundle eagerly. Keep donor bundles trimmed instead of bundling Unity's full shader tree, and never run Unity beside KSP: on this Rosetta/Metal build KSP's settled menu used roughly 4.3 GB of driver graphics memory plus 2.8 GB of Unity asset memory.

- Shader replacement runs after part loading and at scene/flight readiness, and directly when a PQS starts. Shabby handles later `Shader.Find` calls; hook a specific runtime asset loader if it introduces serialized materials after those events.

- **Trim roots, but retain ShaderLab fallback providers explicitly.** `Fallback`
  stores a shader name rather than an asset reference, so the bundle builder may
  not pull that provider in automatically. Keep the small transitive fallback
  closure instead of restoring whole PartTools, TMP, or built-in shader trees.

- **An alias can be correct and still never run.** Serialized stock shaders are
  deserialized before Shabby receives ModuleManager's `SHABBY/REPLACE` table.
  Unity may already have changed the material to `Hidden/InternalErrorShader`,
  losing the original shader name. The bootstrap therefore force-routes known
  materials by stable material name before trying a shader-name lookup. Route
  each quality/planet variant to its matching `Metal/<original>` target; a broad
  family route silently recreates the same generic-fallback visual defects.
- **An alias to another unsupported stock shader only moves the magenta.** UI,
  sprite, particle, and mask routes must end at a donor-supported
  `Metal/<original>` shader; verify the final material, not just the config key.
- **Unity resets some built-in materials after replacement.** Screen-space
  shadows and lens flares repeatedly reverted to their unsupported defaults,
  causing two repairs every scan. Install their donor shaders once through
  `GraphicsSettings.SetCustomShader`; material mutation cannot fix an engine-owned
  slot at the root.
- **One shader family causes failures in several scenes.** `Shader Forge/Tumbler`
  drives altitude, funds, reputation, and flight tumblers. `Diffuse Ground KSC`
  drives both the Space Center ground/runway and the giant VAB exterior floor.
  Fix the shared family rather than each visible object.
- **A late-swapped scenery material may miss Unity's `LIGHTPROBE_SH` variant.**
  Treat spherical-harmonic ambient light as the unlightmapped default and let
  `LIGHTMAP_ON` override it; starting at black makes VAB shells and props vanish.
- **KSP classifies Metal as OpenGL in the highlighting package.** Its fullscreen
  cut quad is back-facing and vertically inverted on Metal; disable culling and
  flip the cut-pass UV once instead of weakening every object's highlight.
- **A generic diffuse substitute hides magenta but destroys the contract.** KSP
  scenery and PQS shaders use extra textures, UV1 masks, local-XZ or world-space
  coordinates, distance blends, normal maps, rim lighting, and underwater fog.
  Missing those inputs produces flat ground, absent runways, or textures that
  swim as the camera moves. Preserve the recovered stock properties and spaces.
- **Do nonlinear coordinate work on the same side of interpolation as stock.**
  Moving `abs`, normalization, or triplanar weights from vertex to fragment can
  cancel signed values across coarse PQS triangles and turn a valid texture
  nearly black.
- **Quality siblings are separate shader contracts.** The low-quality ocean
  fallback is not the full ocean shader with fewer keywords. Route the active
  material to its exact donor instead of sharing whichever family member first
  stopped rendering magenta.
- **`UsePass` can disguise the same generic fallback.** A wrapper may expose the
  right shader name and properties while delegating to a pass that never reads
  its zoom, rotation, packed blend, or aerial inputs. Confirm every distinctive
  serialized property is consumed by the implementation.
- **Similarly named variants are not necessarily interchangeable.** The KSC
  base, Specular, and Specular Far Fix programs differ; the two specular variants
  even sample the far normal map with different tiling. Keep separate
  `Metal/<original>` targets when the recovered programs differ materially.
- **Coordinate/sign conventions create plausible but wrong output.** The first
  tumbler reconstruction inverted the stock view-normal cutoff, while early PQS
  work used unstable coordinates. Treat recovered GLCore plus ANGLE-generated
  Metal as the oracle instead of guessing from the property names.
- **Output alpha is part of the recovered contract.** Stock atmosphere programs
  copy blue scattering into alpha (`.xyzz`); forcing alpha to one turns the
  local sky into an opaque black layer and the map halo into an opaque white
  shell. Preserve channel swizzles as carefully as the RGB math.
- **Early log errors do not prove the final material is still broken.** Messages
  such as `Desired shader compiler platform 14 is not available` describe the
  original GLCore-only blob during asset load. Persistent magenta after the
  bootstrap scan is the actionable failure; record its material and owner.
- **UI errors may have no `Renderer` owner.** Canvas UI uses `CanvasRenderer`, so
  diagnostics must inspect both renderer types. A magenta preview rectangle can
  be its display material or skybox path, not a missing vessel texture.
- **Generated previews are cached.** Part icons and craft thumbnails can survive
  several donor rebuilds. Regenerate both the broken item and a known-good
  control before attributing a preview-only fault to the current shader bundle.

## Patch and verify KSP

```sh
python3 -m venv .venv
.venv/bin/pip install -r requirements.txt

KSP=~/Library/Application\ Support/Steam/steamapps/common/Kerbal\ Space\ Program\ ARM
.venv/bin/python aluminium.py self-test --ksp "$KSP"
.venv/bin/python aluminium.py patch --ksp "$KSP"
.venv/bin/python aluminium.py install-mods --base-only --ksp "$KSP" --donor-game-data /path/to/GameData
"$KSP/KSP.app/Contents/MacOS/KSP" -force-metal
.venv/bin/python aluminium.py verify-log --ksp "$KSP"
.venv/bin/python aluminium.py restore --ksp "$KSP"
```

For a non-Retina window when launching through macOS `open`, use:

```sh
open "$KSP/KSP.app" --args -force-metal -AppleMagnifiedMode YES
```

`patch` refuses unknown KSP builds and preserves an exact checked backup under
`AluminiumState`. `restore` refuses to overwrite files changed after patching.
