using System;
using System.Collections;
using System.Collections.Generic;
using System.IO;
using System.Linq;
using System.Reflection;
using System.Reflection.Emit;
using System.Runtime.InteropServices;
using System.Threading;
using HarmonyLib;
using UnityEngine;
using UnityEngine.Rendering;

[assembly: KSPAssemblyDependency("0Harmony", 0, 0)]
[assembly: KSPAssemblyDependency("Shabby", 0, 4)]

[KSPAddon(KSPAddon.Startup.Instantly, true)]
// Core lifecycle, donor-shader routing, and stock scene/material repair.
public sealed partial class AluminiumBootstrap : MonoBehaviour
{
    [StructLayout(LayoutKind.Sequential, CharSet = CharSet.Ansi)]
    private struct Utsname
    {
        [MarshalAs(UnmanagedType.ByValTStr, SizeConst = 256)] public string sysname;
        [MarshalAs(UnmanagedType.ByValTStr, SizeConst = 256)] public string nodename;
        [MarshalAs(UnmanagedType.ByValTStr, SizeConst = 256)] public string release;
        [MarshalAs(UnmanagedType.ByValTStr, SizeConst = 256)] public string version;
        [MarshalAs(UnmanagedType.ByValTStr, SizeConst = 256)] public string machine;
    }

    [DllImport("libSystem.B.dylib", CharSet = CharSet.Ansi)]
    private static extern int uname(out Utsname name);

    private const float KscLocalLightScale = 0.25f;
    private const float KscLocalLightMaxIntensity = 0.25f;
    private const string KopernicusHarmonyId = "Aluminium.KopernicusTextureAtlas";
    private const string ParallaxSubdivisionCleanupHarmonyId = "Aluminium.ParallaxSubdivisionCleanup";
    private const string ParallaxMainMenuScatterHarmonyId = "Aluminium.ParallaxMainMenuScatter";
    private const string ParallaxScatterBufferHarmonyId = "Aluminium.ParallaxScatterBuffer";
    private const string ParallaxStallDiagnosticHarmonyId = "Aluminium.ParallaxStallDiagnostic";
    private const string ParallaxShaderAuditHarmonyId = "Aluminium.ParallaxShaderAudit";
    private const string ParallaxScatterEvaluateHarmonyId = "Aluminium.ParallaxScatterEvaluate";
    private const string ParallaxMapScatterDrawHarmonyId = "Aluminium.ParallaxMapScatterDraw";
    private const string ParallaxMainMenuCleanupHarmonyId = "Aluminium.ParallaxMainMenuCleanup";
    private const string ParallaxMainMenuScaledManagerHarmonyId = "Aluminium.ParallaxMainMenuScaledManager";
    private const string ParallaxMainMenuSkyboxHarmonyId = "Aluminium.ParallaxMainMenuSkybox";
    private const string VabOrganizerRefreshHarmonyId = "Aluminium.VabOrganizerRefresh";
    private const string ShabbyShaderFindOverrideHarmonyId = "Aluminium.ShabbyShaderFindOverride";
    private const string DeferredShaderBundleHarmonyId = "Aluminium.DeferredShaderBundles";
    private const string TextureReplacerOverrideHarmonyId = "Aluminium.TextureReplacerOverride";
    private const string KspBurstCompatibilityHarmonyId = "Aluminium.KspBurstCompatibility";
    private const string KspTextureLoaderHGlobalHarmonyId = "Aluminium.KspTextureLoaderHGlobal";
    private const string CachedKerbalIconHarmonyId = "Aluminium.CachedKerbalIcon";
    private const string InvalidStockDdsHarmonyId = "Aluminium.InvalidStockDds";
    private const string PartIconMaterialHarmonyId = "Aluminium.PartIconMaterial";
    private const string SoftMaskMaterialHarmonyId = "Aluminium.SoftMaskMaterial";
    private const string MetalPqsTextureArrayShader =
        "Metal/Terrain/PQS/PQS Triplanar Zoom Rotation Texture Array";
    private readonly HashSet<string> missingShaders = new HashSet<string>();
    private readonly HashSet<int> errorMaterials = new HashSet<int>();
    private readonly HashSet<int> scaledKscLights = new HashSet<int>();
    private readonly HashSet<string> forcedTransitions = new HashSet<string>();
    private readonly List<ForcedShaderRule> forcedShaderRules = new List<ForcedShaderRule>();
    private static bool kopernicusMetalAliasObserved;
    private static bool kopernicusTextureArrayPatchInstalled;
    private static bool kopernicusTextureArrayPatchFailureLogged;
    private static bool parallaxSubdivisionCleanupGuardInstalled;
    private static bool parallaxMainMenuScatterGuardInstalled;
    private static bool parallaxMainMenuScatterPauseLogged;
    private static bool parallaxScatterBufferGuardInstalled;
    private static FieldInfo parallaxScatterRendererScatter;
    private static FieldInfo parallaxScatterIsShared;
    private static FieldInfo[] parallaxScatterOutputBuffers;
    private static FieldInfo[] parallaxScatterIndirectBuffers;
    private static FieldInfo[] parallaxScatterDataBuffers;
    private static FieldInfo[] parallaxScatterQuadBuffers;
    private static bool parallaxStallDiagnosticInstalled;
    private static volatile string parallaxStallStage;
    private static long parallaxStallStageStarted;
    private static int parallaxStallStageGeneration;
    private static int parallaxStallReportedGeneration;
    private static long parallaxMainThreadHeartbeat;
    private static int parallaxMainThreadHeartbeatGeneration;
    private static int parallaxMainThreadHeartbeatReportedGeneration;
    private static volatile bool parallaxDiagnosticTerrainScene;
    private static volatile string parallaxLastCompletedStage;
    private static long parallaxLastCompletedStageTimestamp;
    private static Timer parallaxStallTimer;
    private static string parallaxStallLogPath;
    private static bool parallaxShaderAuditInstalled;
    private static bool parallaxScatterEvaluateBypassInstalled;
    private static bool parallaxScatterEvaluateBypassLogged;
    private static FieldInfo parallaxScatterDataCount;
    private static bool parallaxMapScatterDrawGuardInstalled;
    private static bool parallaxMainMenuCleanupGuardInstalled;
    private static bool parallaxMainMenuCleanupNullLogged;
    private static bool parallaxMainMenuScaledManagerGuardInstalled;
    private static bool parallaxMainMenuSkyboxGuardInstalled;
    private static bool vabOrganizerRefreshGuardInstalled;
    private static bool shabbyShaderFindOverrideInstalled;
    private static bool shabbyShaderFindCallSitesPatched;
    private static bool shabbyShaderFindOverrideFailureLogged;
    private static Harmony shabbyShaderFindOverrideHarmony;
    private static MethodInfo shabbyOriginalShaderFind;
    private static MethodInfo shabbyReplacementShaderFind;
    private static bool deferredShaderBundleOverrideInstalled;
    private static bool deferredReplacementShadersRegistered;
    private static Harmony deferredShaderBundleHarmony;
    private static bool textureReplacerOverrideInstalled;
    private static bool textureReplacerOverrideLogged;
    private static bool kspBurstCompatibilityInstalled;
    private static bool kspBurstCompatibilityApplied;
    private static bool kspBurstCompatibilityLogged;
    private static Type kspBurstType;
    private static Type kspBurstPathUtilType;
    private static FieldInfo kspBurstMainThread;
    private static FieldInfo kspBurstInstance;
    private static FieldInfo kspBurstHarmony;
    private static MethodInfo kspBurstInitializePaths;
    private static PropertyInfo kspBurstKspDirectory;
    private static PropertyInfo kspBurstExtractDirectory;
    private static PropertyInfo kspBurstStatus;
    private static PropertyInfo kspBurstCompilerTask;
    private static bool kspTextureLoaderHGlobalGuardInstalled;
    private static FieldInfo kspTextureLoaderLargeNativeArrayData;
    private static FieldInfo kspTextureLoaderLargeNativeArrayAllocator;
    private static FieldInfo kspTextureLoaderNativeArrayData;
    private static FieldInfo kspTextureLoaderNativeArrayAllocator;
    private static bool cachedKerbalIconRepairInstalled;
    private static readonly Dictionary<string, Texture2D> cachedStockTextureRepairs =
        new Dictionary<string, Texture2D>(StringComparer.Ordinal);
    private static bool invalidStockDdsRepairInstalled;
    private static FieldInfo stockDdsIsNormalMap;
    private static bool partIconMaterialRepairInstalled;
    private static int partIconMaterialCopies;
    private static int partIconMaterialRepairs;
    private static int partIconMaterialMissingAlbedo;
    private static bool softMaskMaterialRepairInstalled;
    private static readonly HashSet<int> repairedSoftMaskMaterials = new HashSet<int>();
    private static readonly string[] PartIconAlbedoProperties =
    {
        "_MainTex", "_BaseMap", "_BaseColorMap", "_BaseColorTexture",
        "_Albedo", "_AlbedoMap", "_DiffuseTex", "_DiffuseMap"
    };
    private bool donorReady;
    private bool experimentalNoticeShown;
    private string captureDirectory;
    private string captureRequest;
    private string autoLoadSave;
    private bool autoLoadAttempted;
    private GameScenes captureScene = (GameScenes)(-1);
    private int captureFrame = -1;
    private GameScenes diagnosticScene = (GameScenes)(-1);
    private FXCamera patchedFxCamera;
    private Type deferredSmaaType;

    private void Awake()
    {
        DontDestroyOnLoad(gameObject);
        string architecture;
        if (!IsNativeAppleSiliconKsp(out architecture))
        {
            Debug.Log("[Aluminium] Disabled: requires a native macOS arm64 KSP process; detected " + architecture);
            enabled = false;
            return;
        }
        if (typeof(Harmony).Assembly.GetName().Version < new Version(2, 4, 2))
        {
            Debug.LogError("[Aluminium] Harmony 2.4.2 or newer is required for native Apple Silicon detours");
            enabled = false;
            return;
        }
        TryInstallKspBurstCompatibilityOverride();
        TryInstallKspTextureLoaderHGlobalDisposalGuard();
        TryInstallCachedKerbalIconRepair();
        TryInstallInvalidStockDdsRepair();
        TryInstallPartIconMaterialRepair();
        TryInstallSoftMaskMaterialRepair();
        TryInstallTextureReplacerOverride();
        TryInstallDeferredShaderBundleOverride();
        TryInstallShabbyShaderFindOverride();
        TryInstallKopernicusTextureArrayPatch();
        TryInstallParallaxSubdivisionCleanupGuard();
        TryInstallParallaxMainMenuScatterGuard();
        TryInstallParallaxScatterBufferGuard();
        TryInstallParallaxStallDiagnostic();
        TryInstallParallaxShaderAudit();
        TryInstallParallaxScatterEvaluateBypass();
        TryInstallParallaxMapScatterDrawGuard();
        TryInstallParallaxMainMenuCleanupGuard();
        TryInstallParallaxMainMenuMemoryGuards();
        TryInstallVabOrganizerRefreshGuard();
        captureDirectory = Environment.GetEnvironmentVariable("ALUMINIUM_CAPTURE_DIR");
        captureRequest = Environment.GetEnvironmentVariable("ALUMINIUM_CAPTURE_REQUEST");
        autoLoadSave = Environment.GetEnvironmentVariable("ALUMINIUM_AUTOLOAD_SAVE");
        Debug.Log("[Aluminium] Unsupported-material replacement active");
    }

    private static void TryInstallSoftMaskMaterialRepair()
    {
        if (softMaskMaterialRepairInstalled)
            return;
        var softMaskableType = AccessTools.TypeByName("SoftMasking.SoftMaskable");
        var getModifiedMaterial = softMaskableType == null
            ? null
            : AccessTools.Method(softMaskableType, "GetModifiedMaterial", new[] { typeof(Material) });
        var postfix = AccessTools.Method(typeof(AluminiumBootstrap), nameof(RepairSoftMaskMaterial));
        if (getModifiedMaterial == null || postfix == null)
        {
            Debug.LogError("[Aluminium] Could not install runtime SoftMask material repair");
            return;
        }
        new Harmony(SoftMaskMaterialHarmonyId).Patch(
            getModifiedMaterial,
            postfix: new HarmonyMethod(postfix));
        softMaskMaterialRepairInstalled = true;
        Debug.Log("[Aluminium] Runtime SoftMask material repair installed");
    }

    private static void RepairSoftMaskMaterial(Material __result)
    {
        if (__result == null || __result.shader == null)
            return;
        string donorName;
        switch (__result.shader.name)
        {
            case "Hidden/UI Default (Soft Masked)":
                donorName = "Metal/Hidden/UI Default (Soft Masked)";
                break;
            case "Hidden/UI Default ETC1 (Soft Masked)":
                donorName = "Metal/Hidden/UI Default ETC1 (Soft Masked)";
                break;
            default:
                return;
        }
        var donor = global::Shabby.Shabby.FindShader(donorName);
        if (donor == null || !donor.isSupported || donor == __result.shader)
            return;
        var previous = __result.shader.name;
        __result.shader = donor;
        if (repairedSoftMaskMaterials.Add(__result.GetInstanceID()))
        {
            Debug.Log("[Aluminium] Repaired runtime SoftMask material: " +
                __result.name + ": " + previous + " -> " + donor.name +
                ", keywords=" + string.Join(",", __result.shaderKeywords));
        }
    }

    private static bool IsNativeAppleSiliconKsp(out string architecture)
    {
        architecture = Application.platform.ToString();
        if (Application.platform != RuntimePlatform.OSXPlayer)
            return false;
        try
        {
            Utsname system;
            if (uname(out system) != 0 || string.IsNullOrEmpty(system.machine))
                return false;
            architecture = system.machine;
            return string.Equals(system.machine, "arm64", StringComparison.Ordinal);
        }
        catch (Exception error)
        {
            architecture = "architecture probe failed: " + error.GetType().Name;
            return false;
        }
    }

    private void OnEnable()
    {
        Camera.onPreCull += SyncGalaxyCamera;
        GameEvents.OnGameDatabaseLoaded.Add(OnGameDatabaseLoaded);
        GameEvents.OnPartLoaderLoaded.Add(OnPartLoaderLoaded);
        GameEvents.onLevelWasLoadedGUIReady.Add(OnSceneReady);
        GameEvents.onFlightReady.Add(OnFlightReady);
        GameEvents.OnPQSStarting.Add(OnPqsStarting);
    }

    private void OnDisable()
    {
        Camera.onPreCull -= SyncGalaxyCamera;
        GameEvents.OnGameDatabaseLoaded.Remove(OnGameDatabaseLoaded);
        GameEvents.OnPartLoaderLoaded.Remove(OnPartLoaderLoaded);
        GameEvents.onLevelWasLoadedGUIReady.Remove(OnSceneReady);
        GameEvents.onFlightReady.Remove(OnFlightReady);
        GameEvents.OnPQSStarting.Remove(OnPqsStarting);
    }

    // The galaxy camera needs the active camera orientation outside map view.
    // Do not touch ScaledCamera.cam: KSP owns map-camera orientation.
    private static void SyncGalaxyCamera(Camera camera)
    {
        if (MapView.MapIsEnabled)
            return;
        var scaled = ScaledCamera.Instance;
        if (scaled == null || camera != scaled.galaxyCamera)
            return;
        var active = CameraManager.GetCurrentCamera();
        if (active != null)
            camera.transform.rotation = active.transform.rotation;
    }

    private void LateUpdate()
    {
        RecordParallaxMainThreadHeartbeat();
        CaptureRequestedFrame();
        CaptureSceneWhenReady();
        TryAutoLoadSave();
    }

    private void OnGameDatabaseLoaded()
    {
        TryInstallKspTextureLoaderHGlobalDisposalGuard();
        TryInstallKopernicusTextureArrayPatch();
        TryInstallParallaxSubdivisionCleanupGuard();
        TryInstallParallaxScatterBufferGuard();
        TryInstallParallaxStallDiagnostic();
        TryInstallParallaxMainMenuCleanupGuard();
        TryInstallParallaxMainMenuMemoryGuards();
        PreserveFlagTextureResolution();
        TryRegisterDeferredReplacementShaders();
        TryInitializeDonor();
    }

    private void OnPartLoaderLoaded()
    {
        Debug.Log("[Aluminium] Part-icon material copies: " + partIconMaterialCopies +
            ", albedos restored: " + partIconMaterialRepairs +
            ", sources without a declared albedo: " + partIconMaterialMissingAlbedo);
        if (TryInitializeDonor())
            PatchAllMaterials("part-loader");
    }

    private void OnSceneReady(GameScenes scene)
    {
        if (scene == GameScenes.LOADING || !TryInitializeDonor())
            return;
        TryInstallParallaxSubdivisionCleanupGuard();
        scaledKscLights.Clear();
        PatchAllMaterials("scene-ready");
        SetupScene();
    }

    private void OnFlightReady()
    {
        if (!TryInitializeDonor())
            return;
        PatchAllMaterials("flight-ready");
        SetupScene();
    }

    private void OnPqsStarting(PQS pqs)
    {
        TryInstallKopernicusTextureArrayPatch();
        TryInstallParallaxSubdivisionCleanupGuard();
        if (!TryInitializeDonor())
            return;
        PatchMaterial(pqs.lowQualitySurfaceMaterial);
        PatchMaterial(pqs.mediumQualitySurfaceMaterial);
        PatchMaterial(pqs.highQualitySurfaceMaterial);
        PatchMaterial(pqs.ultraQualitySurfaceMaterial);
        PatchMaterial(pqs.surfaceMaterial);
        PatchMaterial(pqs.fallbackMaterial);
        foreach (var material in pqs.materialsForUpdates)
            PatchMaterial(material);
    }

    private bool TryInitializeDonor()
    {
        if (donorReady)
            return true;
        var sentinel = global::Shabby.Shabby.FindShader("Metal/Hidden/CustomScreenSpaceShadows");
        if (sentinel == null || !sentinel.isSupported)
            return false;
        donorReady = true;
        LoadForcedShaderRules();
        InstallBuiltinShader(BuiltinShaderType.ScreenSpaceShadows, "Metal/Hidden/CustomScreenSpaceShadows");
        InstallBuiltinShader(BuiltinShaderType.LensFlare, "Hidden/Internal-Flare");
        Debug.Log("[Aluminium] Metal shader donor ready");
        return true;
    }

    private struct ParallaxStallState
    {
        public string Stage;
        public long Started;
    }

    private void PatchAllMaterials(string reason)
    {
        var materials = Resources.FindObjectsOfTypeAll<Material>();
        var replaced = 0;
        foreach (var material in materials)
            replaced += PatchMaterial(material);
        Debug.Log("[Aluminium] Material sweep " + reason + ": " + materials.Length + " checked, " + replaced + " replaced");
    }

    private int PatchMaterial(Material material)
    {
        if (material == null || material.shader == null)
            return 0;
        var current = material.shader;
        var forcedName = ForcedShaderName(material.name);
        if (forcedName != null)
        {
            var forced = global::Shabby.Shabby.FindShader(forcedName);
            if (forced != null && forced.isSupported && current != forced)
            {
                var transition = material.name + ": " + current.name + " -> " + forcedName;
                if (forcedTransitions.Add(transition))
                    Debug.Log("[Aluminium] Forced material shader: " + transition);
                material.shader = forced;
                return 1;
            }
            return 0;
        }
        var replacementName = current.name;
        if (replacementName == "Terrain/PQS/Ocean Surface Quad")
            replacementName = "Metal/Terrain/PQS/Ocean Surface Quad";
        else if (replacementName == "Terrain/PQS/Ocean Surface Quad (Fallback)")
            replacementName = "Metal/Terrain/PQS/Ocean Surface Quad (Fallback)";
        var replacement = global::Shabby.Shabby.FindShader(replacementName);
        if (replacement != null && replacement.isSupported && replacement != current &&
            (!current.isSupported || ShouldPreferDonor(current.name)))
        {
            var transition = material.name + ": " + current.name + " -> " + replacement.name;
            if (forcedTransitions.Add(transition))
                Debug.Log("[Aluminium] Replaced material shader: " + transition);
            material.shader = replacement;
            return 1;
        }
        if (current.name == "Hidden/InternalErrorShader")
        {
            if (HighLogic.LoadedScene != GameScenes.LOADING && errorMaterials.Add(material.GetInstanceID()))
                LogErrorMaterial(material);
            return 0;
        }
        if (!current.isSupported && (replacement == null || !replacement.isSupported))
        {
            if (HighLogic.LoadedScene != GameScenes.LOADING && missingShaders.Add(current.name))
            {
                Debug.Log("[Aluminium] No Metal replacement for shader: " + current.name);
            }
        }
        return 0;
    }

    private void SetupScene()
    {
        ShowExperimentalNotice();
        InstallDeferredSmaa();
        ScaleKscLocalLights();
        var fxCamera = FXCamera.Instance;
        if (fxCamera != null && fxCamera != patchedFxCamera)
        {
            PatchFXShaders(fxCamera);
            patchedFxCamera = fxCamera;
        }
        if (diagnosticScene != HighLogic.LoadedScene)
        {
            diagnosticScene = HighLogic.LoadedScene;
            LogSceneMaterials();
        }
    }

    // ponytail: KSC is the reported broken scene; broaden only when another scene has matching evidence.
    private void ScaleKscLocalLights()
    {
        if (HighLogic.LoadedScene != GameScenes.SPACECENTER)
            return;
        foreach (var light in FindObjectsOfType<Light>())
        {
            if (light.type == LightType.Directional || (light.cullingMask & (1 << 15)) == 0 ||
                !scaledKscLights.Add(light.GetInstanceID()))
                continue;
            var original = light.intensity;
            light.intensity = Mathf.Min(original * KscLocalLightScale, KscLocalLightMaxIntensity);
            Debug.Log("[Aluminium] Scaled KSC local light: " + light.name + " " + original + " -> " + light.intensity);
        }
    }

    private void InstallDeferredSmaa()
    {
        if (deferredSmaaType == null)
            deferredSmaaType = Type.GetType("Deferred.SubpixelMorphologicalAntialiasing, Deferred");
        if (deferredSmaaType == null)
            return;
        foreach (var camera in Camera.allCameras)
        {
            if (camera.name != "Camera 00" || camera.GetComponent(deferredSmaaType) != null)
                continue;
            camera.gameObject.AddComponent(deferredSmaaType);
            Debug.Log("[Aluminium] Enabled Deferred SMAA on " + camera.name);
        }
    }

    private static void InstallBuiltinShader(BuiltinShaderType type, string name)
    {
        var shader = global::Shabby.Shabby.FindShader(name);
        if (shader == null || !shader.isSupported)
        {
            Debug.LogError("[Aluminium] Built-in shader unavailable: " + type + " -> " + name);
            return;
        }

        GraphicsSettings.SetShaderMode(type, BuiltinShaderMode.UseCustom);
        GraphicsSettings.SetCustomShader(type, shader);
        var installed = GraphicsSettings.GetCustomShader(type);
        Debug.Log("[Aluminium] Built-in shader " + type + ": mode=" +
            GraphicsSettings.GetShaderMode(type) + ", shader=" +
            (installed == null ? "<null>" : installed.name) + ", supported=" +
            (installed != null && installed.isSupported));
    }

    private void ShowExperimentalNotice()
    {
        if (experimentalNoticeShown || HighLogic.LoadedScene != GameScenes.MAINMENU)
            return;
        experimentalNoticeShown = true;
        PopupDialog.SpawnPopupDialog(
            new Vector2(0.5f, 0.5f), new Vector2(0.5f, 0.5f),
            new MultiOptionDialog(
                "AluminiumExperimentalNotice",
                "Experimental Metal Build",
                "This KSP installation uses experimental native Metal shader replacements.\n\n" +
                "Graphics issues are expected. Please do not report them to KSP or mod authors; " +
                "report them to the Aluminium project instead.",
                HighLogic.UISkin,
                new DialogGUIButton("I understand", delegate { }, true)),
            false, HighLogic.UISkin);
    }

    private void CaptureRequestedFrame()
    {
        if (string.IsNullOrEmpty(captureDirectory) || string.IsNullOrEmpty(captureRequest) || !File.Exists(captureRequest))
            return;
        try
        {
            var name = Path.GetFileName(File.ReadAllText(captureRequest).Trim());
            File.Delete(captureRequest);
            if (name.Length == 0)
                return;
            Directory.CreateDirectory(captureDirectory);
            var path = Path.Combine(captureDirectory, name);
            ScreenCapture.CaptureScreenshot(path);
            Debug.Log("[Aluminium] Captured requested frame: " + path);
        }
        catch (Exception error)
        {
            Debug.LogWarning("[Aluminium] Capture request failed: " + error.Message);
        }
    }

    private static void LogSceneMaterials()
    {
        var logged = 0;
        foreach (var renderer in Resources.FindObjectsOfTypeAll<Renderer>())
        {
            foreach (var material in renderer.sharedMaterials)
            {
                if (material == null || !IsDiagnosticMaterial(renderer.gameObject.name, material.name))
                    continue;
                var main = material.HasProperty("_MainTex") && material.mainTexture != null ? material.mainTexture.name : "-";
                var illum = material.HasProperty("_Illum") && material.GetTexture("_Illum") != null ? material.GetTexture("_Illum").name : "-";
                Debug.Log("[Aluminium] Scene material: owner=" + renderer.gameObject.name +
                    " material=" + material.name + " shader=" + material.shader.name +
                    " supported=" + material.shader.isSupported + " lightmap=" + renderer.lightmapIndex +
                    " main=" + main + " illum=" + illum);
                if (++logged == 80)
                    return;
            }
        }
    }

    private static bool IsDiagnosticMaterial(string owner, string material)
    {
        var value = (owner + " " + material).ToLowerInvariant();
        return value.Contains("vab") || value.Contains("ksc_exterior_terrain") || value.Contains("atmosphere") ||
            value.Contains("kerbol") || value.Contains("sun");
    }

    private void CaptureSceneWhenReady()
    {
        if (string.IsNullOrEmpty(captureDirectory))
            return;
        if (captureScene != HighLogic.LoadedScene)
        {
            captureScene = HighLogic.LoadedScene;
            captureFrame = Time.frameCount + 360;
        }
        if (captureFrame < 0 || Time.frameCount < captureFrame)
            return;
        Directory.CreateDirectory(captureDirectory);
        var path = Path.Combine(captureDirectory, captureScene + ".png");
        ScreenCapture.CaptureScreenshot(path);
        Debug.Log("[Aluminium] Captured scene: " + path);
        captureFrame = -1;
    }

    private void TryAutoLoadSave()
    {
        if (autoLoadAttempted || string.IsNullOrEmpty(autoLoadSave) || !donorReady ||
            HighLogic.LoadedScene != GameScenes.MAINMENU || captureFrame >= 0)
            return;
        autoLoadAttempted = true;
        try
        {
            var save = autoLoadSave;
            autoLoadSave = null;
            var game = GamePersistence.LoadGame("persistent", save, true, false);
            if (game == null)
            {
                Debug.LogWarning("[Aluminium] Could not auto-load save: " + save);
                return;
            }
            HighLogic.CurrentGame = game;
            GamePersistence.UpdateScenarioModules(game);
            game.startScene = GameScenes.SPACECENTER;
            GameEvents.onGameStatePostLoad.Fire(game.config);
            HighLogic.SaveFolder = save;
            Debug.Log("[Aluminium] Auto-loading save: " + save);
            game.Start();
        }
        catch (Exception error)
        {
            Debug.LogWarning("[Aluminium] Auto-load failed: " + error.Message);
        }
    }

    private void LoadForcedShaderRules()
    {
        var roots = GameDatabase.Instance.GetConfigNodes("ALUMINIUM");
        foreach (var root in roots)
        {
            foreach (var node in root.GetNodes("FORCE"))
            {
                var name = node.GetValue("name");
                var prefix = node.GetValue("prefix");
                var contains = node.GetValue("contains");
                var shader = node.GetValue("shader");
                var matchers = (string.IsNullOrEmpty(name) ? 0 : 1) +
                    (string.IsNullOrEmpty(prefix) ? 0 : 1) +
                    (string.IsNullOrEmpty(contains) ? 0 : 1);
                if (string.IsNullOrEmpty(shader) || matchers != 1)
                {
                    Debug.LogWarning("[Aluminium] Ignoring malformed ALUMINIUM/FORCE node");
                    continue;
                }
                forcedShaderRules.Add(new ForcedShaderRule(name, prefix, contains, shader));
            }
        }
        Debug.Log("[Aluminium] Loaded " + forcedShaderRules.Count + " material shader rules");
    }

    private string ForcedShaderName(string materialName)
    {
        foreach (var rule in forcedShaderRules)
            if (rule.Matches(materialName))
                return rule.Shader;
        return null;
    }

    private sealed class ForcedShaderRule
    {
        private readonly string name;
        private readonly string prefix;
        private readonly string contains;
        public readonly string Shader;

        public ForcedShaderRule(string name, string prefix, string contains, string shader)
        {
            this.name = name;
            this.prefix = prefix;
            this.contains = contains;
            Shader = shader;
        }

        public bool Matches(string materialName)
        {
            if (!string.IsNullOrEmpty(prefix))
                return materialName.StartsWith(prefix, StringComparison.Ordinal);
            if (!string.IsNullOrEmpty(contains))
                return materialName.IndexOf(contains, StringComparison.Ordinal) >= 0;
            return MaterialNameIs(materialName, name);
        }
    }

    private static bool MaterialNameIs(string actual, string expected)
    {
        return actual == expected ||
            (actual.Length > expected.Length + 1 &&
                actual.StartsWith(expected) &&
                actual[expected.Length] == ' ' &&
                actual[expected.Length + 1] == '(');
    }

    private static bool ShouldPreferDonor(string shaderName)
    {
        return shaderName == "UI/Default" ||
            shaderName.StartsWith("UI/KSP/") ||
            shaderName.StartsWith("TextMeshPro/") ||
            shaderName.StartsWith("Sprites/") ||
            shaderName == "MaskedTexture" ||
            shaderName == "Depth Mask" ||
            shaderName == "Terrain/Gas Giant" ||
            shaderName.StartsWith("Terrain/PQS/") ||
            shaderName.StartsWith("Resurfaced/") ||
            shaderName.StartsWith("KSP/") ||
            shaderName.StartsWith("Legacy Shaders/") ||
            shaderName.StartsWith("Mobile/") ||
            shaderName.StartsWith("Unlit/") ||
            shaderName.StartsWith("Hidden/UI Default") ||
            shaderName == "UnlitAlpha" ||
            shaderName == "Solid Color (Alpha)";
    }

    private static void LogErrorMaterial(Material material)
    {
        // ponytail: one diagnostic global scan per broken material; replace with hooks only if needed.
        var owners = "";
        var count = 0;
        foreach (var renderer in Resources.FindObjectsOfTypeAll<Renderer>())
        {
            foreach (var shared in renderer.sharedMaterials)
            {
                if (shared != material)
                    continue;
                if (count < 8)
                    owners += (owners.Length == 0 ? "" : ", ") + renderer.gameObject.name;
                count++;
                break;
            }
        }
        foreach (var renderer in Resources.FindObjectsOfTypeAll<CanvasRenderer>())
        {
            for (var index = 0; index < renderer.materialCount; index++)
            {
                if (renderer.GetMaterial(index) != material)
                    continue;
                if (count < 8)
                    owners += (owners.Length == 0 ? "" : ", ") + renderer.gameObject.name;
                count++;
                break;
            }
        }
        Debug.Log("[Aluminium] Error material: " + material.name + " | owners: " + owners + " | owner count: " + count);
    }

    private void PatchFXShaders(FXCamera fxCam)
    {
        if (fxCam.ReplacementShaders != null && fxCam.ReplacementShaders.Length != 0)
        {
            var anyPatched = false;
            for (var i = 0; i < fxCam.ReplacementShaders.Length; i++)
            {
                var current = fxCam.ReplacementShaders[i];
                if (current == null || current.name == "Hidden/InternalErrorShader")
                    continue;
                var metal = global::Shabby.Shabby.FindShader(current.name);
                if (metal != null && metal.isSupported && metal != current)
                {
                    fxCam.ReplacementShaders[i] = metal;
                    anyPatched = true;
                    Debug.Log("[Aluminium] Patched FXCamera shader: " + current.name + " -> " + metal.name);
                }
                else
                {
                    Debug.Log("[Aluminium] No Metal replacement for FXCamera shader: " + current.name);
                }
            }
            if (anyPatched)
            {
                var cam = fxCam.GetComponent<Camera>();
                if (cam != null)
                {
                    var lod = Mathf.Clamp(fxCam.shaderLOD, 0, fxCam.ReplacementShaders.Length - 1);
                    cam.SetReplacementShader(fxCam.ReplacementShaders[lod], "RenderType");
                    Debug.Log("[Aluminium] Re-applied FXCamera replacement shader");
                }
            }
        }

        foreach (var fxDepthCam in Resources.FindObjectsOfTypeAll<FXDepthCamera>())
        {
            var current = fxDepthCam.ReplacementShader;
            if (current == null || current.name == "Hidden/InternalErrorShader")
                continue;
            var metal = global::Shabby.Shabby.FindShader(current.name);
            if (metal == null || !metal.isSupported || metal == current)
            {
                Debug.Log("[Aluminium] No Metal replacement for FXDepthCamera shader: " + current.name);
                continue;
            }
            fxDepthCam.ReplacementShader = metal;
            if (fxDepthCam.depthCamera != null)
                fxDepthCam.depthCamera.SetReplacementShader(metal, "RenderType");
            Debug.Log("[Aluminium] Patched FXDepthCamera shader: " + current.name + " -> " + metal.name);
        }
    }
}
