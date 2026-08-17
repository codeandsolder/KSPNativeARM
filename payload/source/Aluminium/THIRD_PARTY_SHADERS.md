# Adding Metal support for a third-party mod

This is the small, repeatable path for a mod whose shader bundle has D3D11
and/or GLCore programs but no Metal program. It keeps mod support optional:
stock KSP always receives `Config/00-stock.cfg`; a mod receives no replacement
unless its own GameData folder is installed.

The MechJeb2 and SCANsat ports are the worked example. They add five donor
shaders and two opt-in configs:

| Mod | Original runtime shader | Donor shader |
| --- | --- | --- |
| MechJeb2 | `MechJeb/DiffuseAmbientIgnoreZ` | `Metal/MechJeb/DiffuseAmbientIgnoreZ` |
| MechJeb2 | `MechJeb/DiffuseAmbient` | `Metal/MechJeb/DiffuseAmbient` |
| MechJeb2 | `MechJeb/Self-IlluminSpecular` | `Metal/MechJeb/Self-IlluminSpecular` |
| SCANsat | `Hidden/Grayscale Effect` | `Metal/Hidden/Grayscale Effect` |
| SCANsat | `Hidden/Edge Detect X` | `Metal/Hidden/Edge Detect X` |

The same process now supports the useful Resurfaced/Technicolor PBR path:

| Mod | Original runtime shader | Donor shader |
| --- | --- | --- |
| Resurfaced | `Resurfaced/Standard` | `Metal/Resurfaced/Standard` |
| Resurfaced / Technicolor | `Resurfaced/Standard (TC)` | `Metal/Resurfaced/Standard (TC)` |
| Resurfaced | `Resurfaced/Standard (Backlit)` | `Metal/Resurfaced/Standard (Backlit)` |
| Resurfaced | `Resurfaced/StandardAlphaTest` | `Metal/Resurfaced/StandardAlphaTest` |
| Resurfaced | `Resurfaced/StandardDecalBlend` | `Metal/Resurfaced/StandardDecalBlend` |
| Resurfaced | `Resurfaced/PackedMetal` | `Metal/Resurfaced/PackedMetal` |
| Resurfaced | `Resurfaced/StandardAlphaBlend` | `Metal/Resurfaced/StandardAlphaBlend` |
| Resurfaced | `Resurfaced/ScreenSpaceIcon (TC)` | `Metal/Resurfaced/ScreenSpaceIcon (TC)` |
| Technicolor | `Resurfaced/Fairing (TC)` | `Metal/Resurfaced/Fairing (TC)` |
| Technicolor | `Resurfaced/Fairing Editor (TC)` | `Metal/Resurfaced/Fairing Editor (TC)` |

Resurfaced's public shader source was used for its eight material donors. They retain
the serialised texture/property contract and use Unity's forward `Standard`
surface lighting. That intentionally does not claim to port Resurfaced's
separate custom Deferred lighting path. The separate `90-resurfaced.cfg` and
`90-technicolor.cfg` files mean either mod can be installed or removed
independently.

Conformal Decals is the complete-source example. Its `conformaldecals.assetbundle`
and `conformaldecals.shab` contain thirteen D3D11/GLCore shader identities.
Eight are mod-owned and have source-derived `Metal/ConformalDecals/...` donors;
the bundled `Standard` and four TMP identities reuse the stock Metal donors.
`90-conformaldecals.cfg` maps all thirteen and therefore builds a separate
`conformaldecals.shab` whenever Aluminium is built, even if the mod is not
currently installed.

## 1. Find the shipped runtime shaders

Scan every plausible Unity asset bundle in the target mod rather than relying
on its extension. Several mods use extensionless files such as `.scan` or
`.ksp`.

```sh
KSP="$HOME/Library/Application Support/CrossOver/Bottles/KSP (Steam)/drive_c/Program Files (x86)/Steam/steamapps/common/Kerbal Space Program"
Aluminium/.venv/bin/python - <<'PY'
from pathlib import Path
import UnityPy

root = Path.home() / 'Library/Application Support/CrossOver/Bottles/KSP (Steam)/drive_c/Program Files (x86)/Steam/steamapps/common/Kerbal Space Program/GameData'
for mod in ('MechJeb2', 'SCANsat'):
    for path in (root / mod).rglob('*'):
        if not path.is_file() or path.stat().st_size < 256:
            continue
        try:
            environment = UnityPy.load(str(path))
            shaders = [obj.read() for obj in environment.objects if obj.type.name == 'Shader']
        except Exception:
            continue
        for shader in shaders:
            print(mod, path.relative_to(root), shader.m_ParsedForm.m_Name, shader.platforms)
PY
```

Unity platform IDs are useful only as inventory: `4` is D3D11, `14` is Metal,
and `15` is GLCore. A macOS-named bundle is not proof that it contains Metal;
inspect the shader platform list. Do not add a compatibility config for a mod
that already supplies a Metal variant.

For this example the inspection found MechJeb's three named material shaders
in `MechJeb2/Bundles/shaders.bundle`, and SCANsat's two post-processing shaders
in `SCANsat/Resources/scan_shaders.scan`. Neither bundle supplied platform 14.

## 2. Prefer source; otherwise recover the contract

Use the mod's matching Git tag/source release when it exists. It is the best
way to preserve blend state, render queue, passes, keywords, and unusual
coordinate conventions.

If source is unavailable or no longer matches the installed release, first
recover the *contract* from the installed Unity asset:

- exact shader name (`m_ParsedForm.m_Name`),
- material property names and types (`m_ParsedForm.m_PropInfo.m_Props`),
- backend/platform list, and
- pass count and render state.

For D3D11 assets, the repository's extractor can provide a local algorithm
oracle without committing the mod's binary data:

```sh
Aluminium/.venv/bin/python Aluminium/tools/extract_unity_dxbc.py \
  "$KSP/GameData/SCANsat/Resources/scan_shaders.scan" \
  -3087653899892617549 /tmp/scansat-grayscale
Aluminium/build/hlslcc/hlslcc_to_metal /tmp/scansat-grayscale/001-ps_4_0.dxbc
```

The SCANsat grayscale pass samples `_MainTex`, computes
`dot(rgb, (0.22, 0.707, 0.071)) + _RampOffset`, samples `_RampTex` at
`(luminance, 0.5)`, and retains the original alpha. Its edge pass compares the
centre pixel to its up-left and down-right neighbours and paints a black edge
when the squared RGB distance reaches `_Treshold`. Those details are preserved
in the two donor files, rather than being replaced by a generic blit.

MechJeb's recovered contract showed normal lit materials with `_MainTex`,
`_Color`, and `_SelfAmbiant`, plus a self-illuminated specular variant with
`_Illum`, `_SpecColor`, `_Shininess`, and `_Emission`. The small donor surface
shaders preserve those property names; the IgnoreZ variant also preserves the
key depth behaviour (`ZTest Always`, no depth writes).

Do not blindly decompile and redistribute an entire third-party shader bundle.
Use the project's compatible source where licensing permits it, or implement
the narrowly required material contract from observed behaviour and keep the
original mod bundle untouched.

### D3D11 + GLCore source: Firefly

The official Firefly 1.0.6 `fireflybundle.ksp` contains both D3D11 (`4`) and
GLCore (`15`) programs. The latter is why the original mod can run on an Intel
Mac using KSP's OpenGL renderer. Its public HLSL source and recovered GLCore
programs are both useful references. The two Metal donors preserve the exact
`Firefly/Firefly` and `Firefly/Particles` property contracts and are enabled
by `90-firefly.cfg` only when Firefly is installed.

The source effect's glow pass and particle pass translate directly to Unity
2019 Metal. Its trail and bowshock passes use geometry shaders in both the
D3D11 and GLCore variants. Unity 2019 does not compile that geometry-stage
path for Metal, so the `Metal/Firefly/Firefly` donor deliberately retains only
the glow shell instead of silently shipping a shader that cannot run. A full
visual match needs a separate CPU/compute mesh expansion implementation in
Firefly or a version-pinned companion; it is not a one-to-one shader
conversion. See `FIREFLY_TODO.md` for the companion design.

## 3. Add donor shaders using the original identity with `Metal/` prefixed

Create one ShaderLab asset under `unity/Assets/Aluminium/`, naming the shader
exactly `Metal/<original shader name>`. Preserve every serialized property that
the mod sets; Unity silently drops values for unknown properties, which often
looks like a bad lighting bug later.

For this example those assets are:

```text
unity/Assets/Aluminium/MechJebDiffuseAmbient.shader
unity/Assets/Aluminium/MechJebDiffuseAmbientIgnoreZ.shader
unity/Assets/Aluminium/MechJebSelfIlluminSpecular.shader
unity/Assets/Aluminium/ScansatGrayscaleEffect.shader
unity/Assets/Aluminium/ScansatEdgeDetectX.shader
```

Commit each `.shader.meta` alongside its source. The donor build places the
stock targets in `stock.shab` and each `90-<mod>.cfg` target in its own
`<mod>.shab`. Staging includes every bundle; `SHABBY:NEEDS[...]` decides which
shader mappings activate. Therefore write each target as its own `shader = ...`
line; do not compress it into a one-line ModuleManager node.

## 4. Add one conditional config per mod

Create `Config/90-<mod>.cfg`. Gate the entire Shabby mapping with the GameData
folder name used by ModuleManager, and route every original shader name to its
prefixed donor identity:

```cfg
SHABBY:NEEDS[SCANsat]
{
    REPLACE
    {
        name = Hidden/Grayscale Effect
        shader = Metal/Hidden/Grayscale Effect
    }
    REPLACE
    {
        name = Hidden/Edge Detect X
        shader = Metal/Hidden/Edge Detect X
    }
}
```

This means a bare stock install cannot accidentally take ownership of a mod
shader name, and a user can remove the mod without changing Aluminium. Keep
unrelated mod support in separate files; never grow `00-stock.cfg` for it.

## 5. Verify before launching

First verify that every configured donor name has a source asset:

```sh
Aluminium/.venv/bin/python - <<'PY'
from pathlib import Path
import re
root = Path('Aluminium')
names = {
    match.group(1)
    for path in (root / 'unity/Assets/Aluminium').glob('*.shader')
    for match in [re.search(r'^Shader\\s+"([^"\\n]+)"', path.read_text(), re.M)]
    if match
}
for config in (root / 'Config').glob('90-*.cfg'):
    for target in re.findall(r'^\\s*shader\\s*=\\s*(.+?)\\s*$', config.read_text(), re.M):
        assert target in names, f'{config}: missing {target}'
print('all optional mappings have donor assets')
PY
git diff --check
```

Then use the normal clean-tree regression flow:

```sh
git add Config/90-mechjeb2.cfg Config/90-scansat.cfg unity/Assets/Aluminium
git commit -m 'Add initial MechJeb and SCANsat Metal shaders'
./launch_regression.sh
```

It rebuilds/stages the donor and records hashes plus window captures beneath
`build/captures/<source commit>/<install commit>/...`. Test the actual mod UI:
MechJeb model overlays/panels and SCANsat map display. A successful load only
proves a shader stopped being magenta; inspect its blend/depth/colour result
against OpenGL before calling it a parity port.

## Common traps

- A `REPLACE` mapping is only a name lookup. It cannot restore a property that
  the donor failed to declare.
- The config may be correct while the asset is absent from the donor bundle.
  Keep the target `shader =` on its own line so `BuildDonor.cs` discovers it.
- `Hidden/...` shaders can be used by post-processing code. Preserve depth,
  culling, source alpha, texel-size direction, and the exact spelling of
  script-set uniforms such as SCANsat's `_Treshold`.
- Start with the narrowest complete pass. A faithful two-texture blit is safer
  than substituting a giant generic stock shader.
- Do not make an optional mapping unconditional just because the donor happens
  to contain its shader. Aluminium is intended to load a stock baseline plus
  only the installed mod's compatibility rules.
