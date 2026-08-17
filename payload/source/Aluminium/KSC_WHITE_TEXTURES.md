# KSC white-texture investigation

Status: **open; all experimental shader changes are rolled back**.

This tracks the stock Kerbal Space Center surfaces that render as solid white
on the ARM64 Metal build. It is separate from Deferred support: the clean
reproduction below did not have the Deferred assembly installed.

## Symptoms

- Random parts of several KSC buildings render as flat, clipped white.
- The VAB is the clearest example, but the problem also affects other KSC
  buildings and small structural details.
- It happens during the day as well as at night.
- Some panels show their texture up close and become white at a distance.
  Different parts of the same building can therefore be dark and white at the
  same camera angle.
- Some surfaces remain white at every tested angle.
- Normal window illumination changes with time of day, while adjacent broken
  white strips do not necessarily change with it.
- The problem existed to some degree in stock forward rendering before
  Deferred, but the Metal replacements must still match the stock shader
  contract before changing exposure or lighting globally.

## Reproduction context

- KSP 1.12.5 ARM64 player using Metal.
- Minimal GameData during the automated capture:
  `000_Harmony`, `Aluminium`, `Shabby`, `Squad`, and `SquadExpansion`.
- No Deferred assembly was loaded. `Config/99-deferred.cfg` was present but
  inactive because its `:NEEDS[Deferred]` condition was false.
- Test save: `Apple`, Space Center at Year 1, Day 5, 00:50.
- The live KSC material sweep included:
  - 39 `Metal/KSP/Scenery/Diffuse` materials;
  - 34 `Metal/KSP/Scenery/Specular` materials; and
  - 15 `Metal/KSP/Scenery/Emissive/Specular` materials.
- Relevant VAB materials include:
  - `model_vab_exterior_tile_00` and `_01`: `KSP/Scenery/Specular`;
  - `model_vab_exterior_details_01`: `KSP/Scenery/Diffuse`; and
  - `model_vab_exterior_details_01_0`:
    `KSP/Scenery/Emissive/Specular`.

## Confirmed evidence

### The source textures and mip chains are valid

The stock BC7 textures were decoded directly from `sharedassets9.assets`.
The VAB tile, detail, prop, roof, and glass textures all contain valid mip
chains. For example, `model_vab_exterior_tile_00` is a 512x512 BC7 texture
with ten valid mips. Its lower mips average to a light grey, not corrupt or
missing solid-white data.

This rules out the initial theory that Metal was reaching corrupt stock mip
levels. Mip or LOD selection may still expose a shader/material mismatch, but
the underlying texture bytes are not missing.

### The affected materials are using supported Metal donors

Runtime logging showed the affected VAB materials bound to the expected
`Metal/KSP/Scenery/*` shaders with their main and emissive textures present.
They were not using `Hidden/InternalErrorShader`, and `shader.isSupported`
was true.

### The stock GLCore programs are available as an oracle

The original compiled GLCore variants were extracted from the stock assets
for:

- `KSP/Scenery/Diffuse`;
- `KSP/Scenery/Specular`; and
- `KSP/Scenery/Emissive/Specular`.

They should be treated as the rendering contract. Two differences from the
current handwritten donors were confirmed:

1. Stock emissive scenery multiplies the emissive texture by both
   `_EmissiveColor.rgb` **and** `_EmissiveColor.a`.
2. Stock forward-base directional variants apply Unity shadow/occlusion
   attenuation to their direct light.

Neither difference, as tested so far, is the complete white-surface fix.

## Attempts and outcomes

| Attempt | Result | Current state |
| --- | --- | --- |
| Decode and inspect stock mip chains | Mips were valid; disproved corrupt-texture theory. | Evidence only. |
| Clamp KSC point/spot lights | Spotlights such as 11.5 intensity were clamped to 0.25, but the white surfaces remained. | Existing Aluminium behaviour; not the root cause. |
| Only evaluate `ShadeSH9` under `LIGHTPROBE_SH` | Produced effectively no visual change. Runtime was evidently selecting the light-probe variant for these renderers. | Reverted. |
| Restore `_EmissiveColor.a` multiplication | In the automated overview, exact-white pixels dropped from 3,998 to 3,166. It improved part of the VAB strip but did not solve the general problem. It was not accepted as a fix without close-range user validation. | Reverted with the rest of the experiment. Retest only in isolation. |
| Add forward-base shadow coordinates and attenuation to the three live KSC donor paths | Only reduced exact-white pixels from 3,166 to 3,152 in the overview. The user then found roughly half the buildings transparent. | **Failed and fully reverted. Do not retry in this form.** |
| Replace `Scenery/Decal/Multiply`'s single `Blend Zero SrcColor` pass with three per-channel alpha-blended passes | The multiply decal was also observed as a white KSC texture. The RGB `ColorMask` workaround did not fix it and added three custom passes without establishing parity with stock. | **Failed and fully reverted. Do not retry in this form.** |
| Force the unified-camera approach | KSP crashed while loading the Space Center in native Unity/Metal code. | **Failed and reverted. Do not retry.** |

The shadow attempt used `UNITY_SHADOW_COORDS`, `UNITY_TRANSFER_SHADOW`, and
`UNITY_LIGHT_ATTENUATION` in the handwritten forward-base passes. Although
the bundle built and the three shaders reported as supported, the deployed
variants caused the transparency regression. The existing
`ScenerySpecularFallback.shader` forward-add pass also reports an
`_ShadowCoord` compiler error in some variants. Any future shadow work must
first reconcile the complete stock pass layout and Unity 2019 macro variant
contract instead of adding interpolators to the current approximations.

## Current rolled-back state

- All changes from the ambient, emissive-alpha, and shadow experiments have
  been removed from source.
- The experimental three-pass `SceneryDecalMultiplyFallback.shader` change
  has also been removed. Source is back to the original single multiply pass.
- The active install and both local staged `stock.shab` files were restored to
  the pre-experiment SHA-256:
  `56919add18a97a04cc6cbc6be84187e36e489150bc37499e3aabf690ba508474`.
- A KSP process that was already running during rollback still held the bad
  shader variants in memory and required one restart.

## Safest next investigation

1. Reproduce at close range and identify the exact renderer, material, active
   shader keywords, render queue, light-probe usage, and LOD for one white VAB
   panel and one correctly rendered adjacent panel.
2. Compare the complete original GLCore pass contract for that one shader:
   tags, blend state, ZWrite, variants, interpolators, vertex lighting,
   light-probe occlusion, fragment math, and forward-add passes.
3. Test one donor shader at a time in an isolated bundle. Do not change the
   shared scenery include or camera path while identifying the first bad
   material.
4. Retest the missing emissive-alpha factor by itself on
   `SceneryEmissiveSpecularFallback.shader`; it had measurable benefit and did
   not require shadow or camera changes.
5. Investigate KSC LOD/material transitions and runtime sampler state for the
   distance-dependent panels, despite the source mip data being valid.
6. Consider directional-light or ambient exposure tuning only after the
   active donor matches stock. Global brightness changes would hide a shader
   parity bug rather than identify it.

## Do not combine on the next test

Do not bundle emissive-alpha, shadow, camera, and lighting changes together.
The previous combined test made it impossible for the user-visible
transparency regression to be attributed from the final build alone. The next
test should alter one shader and one contract difference, with a pre-change
bundle retained for immediate rollback.
