# Mod shader support

This is the native-Metal work list from the CrossOver installs. Counts are
compiled shader assets, not a promise that every shader is used in normal play.

## Priority

- [x] **MechJeb2** — 3 shaders; Metal donors added from the D3D11/GLCore/Vulkan contract.
- [x] **SCANsat** — 2 shaders; Metal donors added from the D3D11/GLCore contract.
- [x] **Resurfaced** — all eight runtime material identities have
  source-derived Metal donors: `Standard`, `Standard (TC)`, `Standard
  (Backlit)`, `StandardAlphaTest`, `StandardDecalBlend`, `PackedMetal`,
  `StandardAlphaBlend`, and `ScreenSpaceIcon (TC)`. Required by ReStockPBR.
- [x] **Technicolor** — its sole custom material identity,
  `Resurfaced/Standard (TC)`, plus both fairing recolour variants have Metal
  donors. Its bundled `Skybox/Cubemap`, `Standard`, and `UI/Color Overlay`
  identities are Unity built-ins already served by the stock/engine path.
  Required for ReStock PBR recolouring.

## Graphics mods

- [x] **Deferred** (`zzz_Deferred`) — all 53 official shaders rebuilt for Metal
  as Aluminium-owned bundles. The 2026-08-17 runtime passed Main Menu, Space
  Center, and editor transitions with both bundle redirects active and no
  custom-render-path or invalid-pass errors; upstream Deferred remained
  unmodified.

- [~] **Firefly** — official D3D11 + GLCore source-derived glow and particle
  donors are done. Its GLCore geometry-shader trail and bowshock passes cannot
  compile for Unity 2019 Metal.
- [ ] **Environmental Visual Enhancements** — 45 shaders; D3D11 and GLCore.
- [ ] **Scatterer** — 51 runtime shaders per platform; D3D11 or GLCore only.
- [ ] **TUFX** — 59 shaders; D3D11 and GLCore.

## Other installed shader mods without Metal

- [x] **Conformal Decals** — 13 shaders; eight source-derived Metal donors,
  plus `Standard` and four TMP donors already provided by the stock bundle.

## Already has Metal support

- [x] **DuckweedUtils / VertexColorMapEmissive** — macOS bundle.
- [x] **Kerbalism** — macOS bundle.
- [x] **Kopernicus** — macOS bundle. Its bundled Scatterer compatibility
  shaders are still GLCore-only.
- [x] **KopernicusExpansion** — macOS bundles.
- [x] **KronalVesselViewer** — macOS bundle.
- [x] **ParallaxContinued** — macOS bundles.
- [x] **Singularity** — macOS bundle.
- [x] **TextureReplacer** — macOS bundle.
- [x] **Waterfall** — macOS bundle.

ReStockPBR, ReStockPlusPBR, and BetterKerbol have no compiled shader assets of
their own: they route to Resurfaced, Kopernicus, and/or Scatterer.
