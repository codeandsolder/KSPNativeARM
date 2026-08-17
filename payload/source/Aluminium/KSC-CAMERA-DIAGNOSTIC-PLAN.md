# KSC camera-motion diagnostic plan

## Established facts

- The exact-mip KSPTextureLoader change fixes the half-quality pre-menu
  invalid-compressed-mip failure, but does not make KSC camera motion stable.
- A minimal Unity 2021 ARM runtime containing only Squad, Aluminium, Parallax,
  and their direct dependencies reproduces the KSC failure.
- With full texture quality, KSC can visibly load in that minimal runtime, then
  fails when the camera moves. This separates the live-render failure from
  startup texture creation.
- Removing Deferred reduces KSC memory pressure but does not eliminate the
  camera-motion failure.
- Full-texture KSC is stable when looking out to sea but becomes unstable when
  looking inland behind the starting camera. The visual precursor is violently
  flickering Kerbin Parallax scatter and an implausibly giant tree, consistent
  with an instanced-scatter LOD/transform failure.

## Instrumentation built

`AluminiumBootstrap` accepts two opt-in environment variables:

- `ALUMINIUM_CAMERA_TRACE_FILE=/absolute/path/trace.csv` writes an auto-flushed
  pre/post render record when a KSC camera pose changes. A trailing `pre`
  record without its matching `post` identifies the camera/render operation
  active at the freeze.
- `ALUMINIUM_DISABLE_SCALED_CAMERA_SYNC=1` disables only Aluminium's existing
  scaled-camera rotation sync. It is a diagnostic switch, not a fix.

Neither variable changes ordinary launches.

For a future GUI-app test, set the variables through the user launchd session
before using the required visible launch form, then clear them after KSP exits:

```sh
launchctl setenv ALUMINIUM_CAMERA_TRACE_FILE /absolute/path/trace.csv
open /absolute/path/KSP.app --args -AppleMagnifiedMode YES -force-metal
launchctl unsetenv ALUMINIUM_CAMERA_TRACE_FILE
```

Use `launchctl setenv ALUMINIUM_DISABLE_SCALED_CAMERA_SYNC 1` only for the
second A/B run; do not enable it for the first trace-only run.

## Ordered future experiments

The corrected trace run is now complete: it contains 3,098 records, and its
last changed-camera records have matching pre/post renders. Changing
Parallax's `Fade Out Start Range` then immediately crashed KSP. That setting
performs a global scatter normalisation and `RebuildSphere()` rather than a
uniform-only fade update, so it is an independent deterministic reproduction
of the scatter lifecycle failure. Do not change scatter controls live.

1. **Repeat required:** the initial scatter A/B with
   `ALUMINIUM_DISABLE_PARALLAX_SCATTERS=1`, the minimal full-texture runtime
   loaded KSC terrain and stock scatter, then remained stable while viewing the
   formerly failing inland mountains. The giant/flickering Parallax instances
   were absent. Saved log/trace are in `Parallax-Test-Logs` with prefix
   `2026-08-15-0756Z-minimal-fulltexture-scatter-bypass-inland-mountains`.
   However, it ran with three AluminiumBootstrap assemblies because preserved
   rollback artifacts still ended in `.dll` below `GameData`. They are now
   renamed `.dll.disabled`, leaving one active bootstrap. Repeat the exact
   inland turn before treating the result as causal; discard the later VAB
   transition crash as contaminated.
2. If the one-bootstrap scatter bypass repeats the stable inland result, do not
   use scaled-camera-sync-off as the next broad test. Keep that switch isolated
   only if a later scatter-specific shader fallback still fails.
3. Test one Parallax scatter shader-family fallback at a time while preserving
   its compute/instance contract. Retain the pre-change bundle and do not
   combine it with a texture-loader, KSC scenery, or camera hook change.

For usability, separately make Parallax's live scatter controls restart-only
on the Unity 2021 ARM experiment (persist valid values but do not invoke
`RebuildSphere()` in a live scene). That guard prevents the deterministic
configuration crash but is not the rendering cure.

Do not retry the previously reverted unified-camera or multi-shader KSC
experiments; their history is retained in `KSC_WHITE_TEXTURES.md`.
