# Firefly Metal follow-up

This is the full visual-parity follow-up for the official Firefly mod. It is
separate from the initial shader-only compatibility support, which already
renders Firefly's glow shell and particles on Metal.

## What is missing

The official Firefly shader has three passes:

| Pass | Current Metal support | Why |
| --- | --- | --- |
| Glow | Done | Ordinary vertex/fragment shader. |
| Effects (plasma trail) | Missing | Geometry shader emits up to 12 vertices per source triangle. |
| Bowshock | Missing | Geometry shader emits up to 9 vertices per source triangle. |

This is not a Metal capability problem. Metal has no geometry shader stage,
but the effect can be represented as ordinary geometry. Apple Metal Shader
Converter can emulate the source geometry stage and is useful as an algorithm
reference; its `metallib` output cannot be placed in a Unity 2019 `.shab`.

## Sources inspected

- Firefly: `M1rageDev/Firefly` at
  `df228d8425826fe21b94f531640ee8a26aca66a2`.
- FireflyAPI: `M1rageDev/FireflyAPI` at
  `db85c8021da6a4aae63788ae6aa28b2b643ee541`.
- Firefly's HLSL geometry functions are in
  `Unity/Assets/Firefly/Shaders/EffectPasses/MainPass.cginc` and
  `BowshockPass.cginc`.

The release bundle contains D3D11 and GLCore programs. The GLCore program is
why Firefly works with KSP's old Intel-macOS OpenGL renderer; it does not mean
the same geometry-stage source is directly compilable by Unity 2019 Metal.

## No Firefly source patch required

`FireflyAPI` is deliberately small. It exposes effect overrides and reload
commands, but not meshes, renderers, materials, command buffers, or the
airstream texture. Its `TryFindModule` boolean is inverted in the inspected
revision (`return module == null`), so do not treat `true` as success.

The concrete `Firefly.AtmoFxModule` exposes the data a companion needs:

- public `fxVessel`, containing the active `CommandBuffer`, material,
  airstream camera/texture, vessel bounds, and envelope list;
- public `fxEnvelope` entries containing the source `Renderer`, part name,
  model scale, and envelope scale;
- public `currentBody`; and
- public `ConfigManager.Instance.partConfigs` for part-specific colours.

Firefly builds its own command buffer at `CameraEvent.AfterForwardAlpha`, sets
per-envelope colours/scales, then calls `DrawRenderer`. Each physics update it
updates the material's velocity, entry strength, airstream matrix, effect
state, angle of attack, length, opacity, glow, and streak inputs. A companion
can read the same public material and config state rather than reimplementing
flight physics.

## Recommended companion design

Create an optional `FireflyMetal` KSP plugin, installed only alongside
Firefly, FireflyAPI, and Aluminium. It references the exact Firefly DLL version
and uses ordinary Unity Metal shaders from Aluminium's existing `firefly.shab`
bundle.

1. In the flight scene, find loaded `Firefly.AtmoFxModule` instances. Skip
   modules without an initialized `fxVessel`.
2. For every Firefly envelope mesh, build and cache two expanded meshes:
   trail geometry and bowshock geometry. Each output vertex stores its source
   triangle's three positions/normals plus its emitted-vertex role in UV
   channels. Do this when the envelope mesh changes, not every frame.
3. Port `gs_geom`'s position, colour, UV, and discard calculations into normal
   vertex shaders. Preserve the existing fragment code as closely as possible.
   The shaders have no geometry pragma and therefore build into a normal
   FireflyMetal `.shab` through Unity 2019.
4. Add a companion command buffer after Firefly's `AfterForwardAlpha` buffer.
   Draw the cached meshes with `CommandBuffer.DrawMesh`, a per-envelope
   `MaterialPropertyBlock`, and the original renderer transform.
5. Copy dynamic values from `fxVessel.material` each update. Recreate static
   body and part colour overrides from `currentBody.colors` and
   `ConfigManager.Instance.partConfigs`; they are command-buffer globals in
   Firefly rather than persistent material properties.
6. Watch for Firefly reloads, vessel unloads, SOI changes, and destroyed
   renderers. Remove and rebuild only the companion command buffer/cache; do
   not alter Firefly's original glow/particle renderer.

This lets current Aluminium's normal Firefly glow donor keep rendering while
the companion adds just the trail and bowshock. It avoids native plugins,
Apple-specific mesh shaders, and per-frame compute dispatch.

## Compute alternative

Unity 2019 exposes `ComputeShader`, `ComputeBuffer`,
`CommandBuffer.DispatchCompute`, and `CommandBuffer.DrawProcedural` on Metal.
A compute kernel could emit the same vertices into a buffer every frame, then
draw them procedurally. Use this only if the pre-expanded-mesh vertex shader
cannot retain enough source-triangle attributes or fails visual parity; it is
more moving parts with no expected benefit for this static topology.

Metal mesh/object shaders and Apple-converted `metallib` output are not useful
inside KSP's Unity 2019 renderer: Unity has no path to attach either to a
`Shader` asset in a `.shab`.

## Validation checklist

- Test a normal vessel, a multi-part vessel, a skinned/animated part, and a
  custom Firefly effect-envelope config.
- Compare glow, main trail, wrap layer, streaks, bowshock, depth occlusion,
  and HDR/non-HDR rendering against the official OpenGL build.
- Test atmosphere entry, exit, SOI change, quickload, vessel switch, and
  Firefly's effect-editor reload.
- Confirm no duplicate glow: Firefly owns glow/particles; FireflyMetal owns
  only the two former geometry passes.
- Keep Firefly's GPL license and corresponding source/distribution obligations
  with any derivative companion release.
