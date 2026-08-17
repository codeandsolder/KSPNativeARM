Kerbal space program is one of my favourite games, but it runs like a dog on a
mac. Eventually with rosetta going away (and yes i know apple says they'll
support games) it will one day stop working. Losing KSP would be a huge blow and
even though i'm struggling a bit with if i should release this or not i feel
that it's probably worth at least recording my progress. Warning: A LOT OF
THINGS WILL NOT WORK - eve, scatterer, blackrack's fancy clouds, firefly... YOU
HAVE BEEN WARNED. Never bitch to mod creators about their mods not working.

# KSPNative clean-room Apple Silicon reconstruction pack

This pack starts with a legally owned **Intel macOS KSP 1.12.5 build 03190**
and reconstructs a playable Universal/Apple Silicon KSP in a new sibling folder
named `KSPNative`. It also installs the validated ModuleManager, Harmony, Shabby,
Aluminium, and `000_AluminiumTextureLoader` baseline.

## Mods that probably work

The following mods are present in the current tested `KSP ARM Modded/GameData`
install. This is a compatibility lead, not a guarantee that every feature works.
Stock `Squad` folders, Aluminium itself, and generated cache/config files are
excluded from the list.

- `000_ClickThroughBlocker`
- `000_Harmony`
- `000_KSPBurst`
- `000_NiakoUtils`
- `000_Toolbar`
- `001_DuckweedUtils`
- `001_ToolbarControl`
- `ARPIcons`
- `Astrogator`
- `AutoQuickSaveSystem`
- `B9PartSwitch`
- `BetterBurnTime`
- `BetterLoadSaveGame`
- `BetterTimeWarp`
- `BonVoyage`
- `CTTP`
- `Chatterer`
- `CommunityCategoryKit`
- `CommunityResourcePack`
- `CommunityTechTree`
- `ConformalDecals`
- `ContractConfigurator`
- `ContractPacks`
- `CrewRandR`
- `CustomBarnKit`
- `DMagicOrbitalScience`
- `DatedQuickSaves`
- `DistantObject`
- `EasyVesselSwitch`
- `ExtraplanetaryLaunchpads`
- `HUDReplacer`
- `KAS`
- `KGEx`
- `KRASH`
- `KSPCommunityFixes`
- `KSPTextureLoader`
- `KSP_PartVolume`
- `Kartographer`
- `KcalbelohSystem`
- `KcalbelohTextures`
- `KerbalConstructionTime`
- `KerbalEngineer`
- `KerbalJointReinforcement`
- `Kerbalism`
- `KerbalismConfig`
- `KerbalismLabExperimentsExpandedContinued`
- `Kopernicus`
- `KopernicusExpansion`
- `MPE`
- `MagiCore`
- `MechJeb2`
- `MechJeb2Patch`
- `ModularFlightIntegrator`
- `ModuleManager 4.2.3`
- `MunksFixes`
- `NavBallTextureChanger`
- `NavyFish`
- `NearFutureProps`
- `OPM`
- `ParallaxContinued`
- `Parallax_StockPlanetTextures`
- `Parallax_StockScatterTextures`
- `Parallax_StockTerrainTextures`
- `PersistentRotation`
- `PlanetaryBaseInc`
- `ProbesBeforeCrew`
- `ProbesBeforeCrewPatch`
- `RCSBuildAid`
- `REPOSoftTech`
- `RationalResources`
- `RationalResourcesCompanion`
- `RationalResourcesKerbalism`
- `ReStock`
- `ReStockPBR`
- `ReStockPlus`
- `ReStockPlusPBR`
- `ResearchBodiesRediscovered`
- `Resurfaced`
- `SCANsat`
- `Shabby`
- `ShaderInspector`
- `Sigma`
- `SimpleConstruction`
- `SmokeScreen`
- `SpaceTuxLibrary`
- `StageRecovery`
- `StationPartsExpansionRedux`
- `SurfaceLights`
- `TacFuelBalancer`
- `Technicolor`
- `TextureRamAudit`
- `TrackingStationEvolved`
- `Trajectories`
- `TriggerTech`
- `VABOrganizer`
- `VABOrganizer-Sheepdog`
- `VABOrganizerJade`
- `WaypointManager`
- `WildBlueIndustries`
- `zzz_Deferred`

It does **not** contain or copy the prepared recovery project from the machine
where the port was developed. The installer downloads AssetRipper, ILSpy, a
standalone .NET runtime, UABEA, HarmonyKSP, Lib.Harmony, Shabby, and
ModuleManager from their pinned upstream endpoints, then decompiles, patches,
repairs, imports, and builds from the selected Intel KSP on the machine where it
is run. Aluminium and its compiled texture-loader fork are the bundled mod
payloads. Aluminium's complete tracked source and Unity project are included
under `payload/source/Aluminium`; only generated
caches, build output, virtual environments, Git internals, and machine-local
paths are excluded.

The definitive editable worktrees are
`~/Developer/Kerbal/Aluminium` and
`~/Developer/Kerbal/AluminiumTextureLoader`. The payload source
tree and patches are clean-rebuild mirrors, not competing canonical sources.
The local-only Unity 2019 shader inputs live at
`~/Developer/Kerbal/Unity2019ShaderReferences`; those proprietary
reference assets are not part of this distributable payload, whose compiled
Aluminium bundles remain self-contained.

At the end of an interactive install, the script offers to add the optional
**Deferred** graphics mod for better lighting. If accepted, it downloads the
hash-pinned Deferred `1.3.5.0` release directly from its official GitHub
release and installs `GameData/zzz_Deferred`. Its required HarmonyKSP and
Shabby dependencies are already reconstructed as part of the baseline install;
Aluminium's Deferred shader routing is gated on that folder being present.
Deferred remains byte-for-byte upstream: Aluminium redirects its runtime lookups
to separately owned Metal bundles under `GameData/000_Aluminium`.

## One prerequisite you install yourself

Install **Unity 2021.3.45f2** through Unity Hub, including **Mac Build Support**,
and finish Unity's own sign-in/license flow. The installer checks Unity but does
not download it or accept its terms.

Nothing else needs to be preinstalled beyond macOS and the Intel KSP. Other
reconstruction tools are downloaded from their official release endpoints and
checked against pinned cryptographic hashes.

Allow at least **45 GiB free** when the pack and destination are on one
filesystem. Before creating anything, the script measures the actual free space
where its files will land: 33 GiB is reserved for downloads, unpacked tools,
both AssetRipper exports, ILSpy output, the recovered Unity project and
`Library`, and build products; another 12 GiB is reserved beside the Intel KSP
for the hidden staging runtime and final `KSPNative`. If those locations are on
different filesystems, each is checked against its own budget. Download-only
mode separately requires 1 GiB for the tool cache.

A first clean reconstruction commonly takes about **1.5–4 hours**, mostly for
Unity's one-time texture import and player build. The script prints estimates,
15-second heartbeats, the active log path, and an approximate Unity import
percentage calibrated against this pack's finished clean-import cache (about
3.8 GiB). Import and serialized remapping are shown as separate stages.

The first Unity import alone can take **1–3 hours** while remaining almost
silent. High CPU use, an increasing `Library` size, and changing last-log-line
activity are normal. Do not stop it merely because Unity has printed nothing to
the terminal.

## Run it

Read-only prerequisite check:

```zsh
cd ~/Developer/Kerbal/ARM
./install-ksp-native.zsh --check \
  --source "/path/to/Kerbal Space Program"
```

Download and verify the free tools without starting the reconstruction:

```zsh
./install-ksp-native.zsh --download-only \
  --source "/path/to/Kerbal Space Program"
```

`--download-only` is allowed before Unity is installed. It prints the Unity
requirement and fetches everything else without entering Unity's license flow.

Complete reconstruction and install:

```zsh
./install-ksp-native.zsh \
  --source "/path/to/Kerbal Space Program"
```

On the first real build for a macOS user account, the installer requires the
user to type this sentence exactly and records that acknowledgement under
`~/Library/Application Support/KSPNative Reconstruction/`:

```text
I understand that mods will probably not work and there will be severe crashes that will reboot my mac
```

The default result is:

```text
parent/
  Kerbal Space Program/    original Intel install; never changed
  KSPNative/               new native game
    KSP.app
    GameData/
      Squad/
      SquadExpansion/      only when owned/installed
      000_Harmony/
      Shabby/
      000_Aluminium/
      ModuleManager.4.2.3.dll
```

`KSPNative` must not already exist. There is deliberately no force, replace, or
update option. A custom `--destination` is permitted only under the same parent
folder as the Intel install and also must not exist.

## Repair only Harmony

If CKAN or another mod-manager operation replaces `GameData/000_Harmony`,
restore just the pinned ARM-compatible Harmony loader without
recovering, importing, building, signing, or launching KSP:

```zsh
./install-ksp-native.zsh --repair-harmony \
  --destination "/path/to/KSPNative"
```

Quit KSP first. This narrow mode needs the same installed Unity 2021.3.45f2
editor only for its bundled C# metadata tool; it does not start Unity. It
downloads only the two hash-pinned HarmonyKSP and Lib.Harmony archives (or uses
their verified cache), regenerates the audited Harmony bridge, and replaces
only `GameData/000_Harmony`. The previous folder is moved outside `GameData` to
a timestamped `.KSPNative-harmony-backup-*` directory in the target so it cannot
be loaded; the repair receipt is `KSPNative-harmony-repair.txt`. Shabby and all
other mods and game files are left untouched.

## What the reconstruction does

1. Validates Intel-only KSP 1.12.5 build 03190 and the stock game assembly.
2. Checks Unity 2021.3.45f2 and Mac Build Support.
3. Downloads and hash-verifies AssetRipper 1.3.14 ARM64, ILSpy command line
   11.0.0.9335-rc, .NET runtime 10.0.10 ARM64, UABEA v8, HarmonyKSP 2.2.1,
   Lib.Harmony 2.4.2, Shabby 0.4.2, and ModuleManager 4.2.3.
4. Makes Hybrid and DLL-identity AssetRipper exports directly from Intel KSP.
5. Decompiles stock `Assembly-CSharp.dll` with ILSpy C# 7.3, applies the
   reviewed Apple Silicon source patch, sanitizes the decompiler patterns that
   make Unity 2021 Roslyn pathologically slow, and applies the retained Unity
   2021 game/mod compatibility overlays.
6. Restores 5,413 serialized game-script references and 170 ParticleScaler
   references, plus the four Vectrosity bridges.
7. Restores 100 animation names, audits/repairs 476 Sprite metadata records,
   restores `KSPSkin` and `FILEIO_Skin`, and disables destructive alpha-as-
   transparency processing for the scaled-space textures of Kerbin, Eve, Mun,
   Laythe, Eeloo, and Moho.
8. Generates Unity 2021 UGUI locally, applies the audited legacy ABI bridge,
   installs the Unity 2021 TextCore facade, imports the project, and builds all
   18 KSP scenes as a Universal
   macOS player.
9. Applies the legacy KSP metadata bridge, reconstructs the mod-loader baseline
   from the downloaded upstream archives, installs Aluminium, ad-hoc signs, and
   verifies the new runtime. Before signing, it restores the exact
   `PlayerIcon.icns` from the validated Intel KSP app because Unity's rebuilt
   app declares that icon filename but does not emit the original KSP artwork.

## Loader reconstruction and patch provenance

The pack does not carry prebuilt Harmony or ModuleManager assemblies.
It obtains them during the run as follows:

- The official HarmonyKSP 2.2.1 archive supplies `000_Harmony`'s KSP loader,
  install checker, version metadata, and readme.
- Official Lib.Harmony 2.4.2 from NuGet supplies `lib/net472/0Harmony.dll`.
  The readable, fail-closed `patch-legacy-metadata.csx` post-processor restores
  the single audited `CecilILGenerator.IL` metadata name needed by older KSP
  mods. It rejects an unknown, missing, or already-patched input.
- ModuleManager 4.2.3 is installed unchanged from its hash-pinned official
  Jenkins archive.

Aluminium is included because this reconstruction depends on the port's exact
audited Metal shader set and bootstrap. Its source revision is
`a2b211ac73a073e3981f510d8fd1b96eea3549f9`, recorded in
`payload/source/Aluminium/SOURCE-REVISION.txt`. The package uses only the
Aluminium identity and does not migrate its former mod name.

`000_AluminiumTextureLoader` is the compiled Aluminium fork of upstream
KSPTextureLoader v1.0.36 commit
`cda0e0fea05c372369b8464c01035616501d8d28`. The installer carries and checks
the ready-to-copy package; its readable Unity 2021 and native ARM source patches
remain under `payload/patches`. The definitive patched worktree is
`~/Developer/Kerbal/AluminiumTextureLoader`, branch
`aluminium-unity2021-arm`, commit
`0ed8b2e8c50fc30ec77248cc30ee4601a7b9985e`.

## Launch and troubleshooting

Use:

```zsh
./launch-ksp-native.zsh "/path/to/KSPNative"
```

or pass `--launch` to the installer. Launches use Launch Services with
`-AppleMagnifiedMode YES -force-metal`.

Use `--keep-work` to retain exports, the reconstructed Unity project, and logs.
Without it, failed runs are intentionally left in `work/rebuild-*` for diagnosis;
successful runs remove their disposable workspace. Downloaded tools remain in
`downloads/` so reruns do not download them again.

The pack intentionally excludes a general ARM development/bootstrap stack,
CKAN, unrelated mods, diagnostics, and prepared game/project assets. Do not
redistribute reconstructed KSP assets or the built application.

## Validation performed on this pack

A complete clean invocation on 2026-08-16 passed all 13 stages from the pinned
Intel KSP input, including both AssetRipper exports, ILSpy patching, canonical
Sprite repair, fixed-path UGUI bridge generation, Unity import, serialized
script remapping, and the 18-scene player build. It installed a code-signed
Universal x86_64/arm64 app at `KSPNative/KSP.app` with the exact packaged
`000_Aluminium` bootstrap and stock shader hashes.

A disposable runtime assembled from the clean reconstruction and the exact
downloaded/patched loader outputs reached `LOADING → MAINMENU → SPACECENTER →
EDITOR → FLIGHT` with Aluminium actively replacing supported scene materials.
After restoring the Intel `PlayerIcon.icns` and re-signing, the exact
icon-complete app launched again and reached GUI-ready `MAINMENU` in 70 seconds.
On 2026-08-17 the rebuilt stock aerodynamic bundle rendered the white
airflow/shock shell in `FLIGHT` at 658.6 m/s in dense Kerbin atmosphere; its
SHA-256 is retained in `PAYLOAD-SHA256.txt`. The optimized Unity 2021 player
also passed maneuver-node creation and editing with working input, correctly
shaped handles, and a clipped burn gauge using Aluminium's runtime SoftMask
repair. The same runtime subsequently confirmed Aluminium's final
double-sided geometric-lighting replacement for `KSP/Bumped Specular
(Stencil)`: the Kerbal EVA ram-air canopy renders its stock fabric correctly,
retains the separate mission-flag decal, and shows none of the superseded
normal/specular pass's black-and-white Metal aliasing. The rebuilt EVA
parachute controller also passed sustained and changing steering inputs after
compound-rate normalization, an independently limited angular command, and a
PhysX angular-speed cap stabilized the controller. The remaining
full-deployment failure was isolated to the two EVA lifting surfaces becoming
active at 1,000 m; their unchanged aerodynamic force is now applied at the
rigidbody centre of mass for EVA parachutes only. This removes the unintended
rotational moment without changing ordinary wings or the canopy's
translational steering authority.
The disposable runtime is not part of this pack.
