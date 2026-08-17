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

// Optional-mod compatibility. Keep each adapter reflection-gated so Aluminium
// still loads when its target mod is absent.
public sealed partial class AluminiumBootstrap
{

    // Deferred stays byte-identical to its pinned upstream release. On native
    // ARM, redirect only its two shader-bundle lookups to Aluminium-owned Metal
    // builds, then register the replacement set with Shabby after its normal
    // GameDatabase scan has loaded the unsupported upstream bundle.
    private void TryInstallDeferredShaderBundleOverride()
    {
        if (deferredShaderBundleOverrideInstalled)
            return;
        try
        {
            var loader = AccessTools.TypeByName("Deferred.ShaderLoader");
            if (loader == null)
                return;
            var getBundlePath = AccessTools.Method(loader, "GetBundlePath", new[] { typeof(string) });
            if (getBundlePath == null)
            {
                Debug.LogWarning("[Aluminium] Deferred 1.3.5.0 shader loader shape was not found; leaving it unchanged");
                return;
            }
            deferredShaderBundleHarmony = new Harmony(DeferredShaderBundleHarmonyId);
            deferredShaderBundleHarmony.Patch(
                getBundlePath,
                prefix: new HarmonyMethod(typeof(AluminiumBootstrap), nameof(DeferredBundlePathPrefix)));
            deferredShaderBundleOverrideInstalled = true;
            Debug.Log("[Aluminium] Installed Deferred Metal shader-bundle redirect");
        }
        catch (Exception error)
        {
            Debug.LogWarning("[Aluminium] Could not install Deferred shader-bundle redirect: " + error);
        }
    }

    private static bool DeferredBundlePathPrefix(string bundleName, ref string __result)
    {
        string aluminiumName;
        if (string.Equals(bundleName, "deferredshaders", StringComparison.Ordinal))
            aluminiumName = "deferredshaders.aluminium";
        else if (string.Equals(bundleName, "replacementshaders.shab", StringComparison.Ordinal))
            aluminiumName = "replacementshaders.aluminium";
        else
            return true;

        var path = Path.Combine(
            KSPUtil.ApplicationRootPath,
            "GameData", "000_Aluminium", "Shaders", "Deferred", aluminiumName);
        if (!File.Exists(path))
        {
            Debug.LogError("[Aluminium] Missing Deferred Metal shader bundle: " + path);
            return true;
        }
        __result = path;
        Debug.Log("[Aluminium] Redirected Deferred shader bundle " + bundleName + " -> " + path);
        return false;
    }

    private static void TryRegisterDeferredReplacementShaders()
    {
        if (deferredReplacementShadersRegistered)
            return;
        try
        {
            var loader = AccessTools.TypeByName("Deferred.ShaderLoader");
            var property = loader == null ? null : AccessTools.Property(loader, "ReplacementShaders");
            var replacements = property == null ? null : property.GetValue(null, null) as IDictionary;
            if (replacements == null || replacements.Count == 0)
                return;
            var registered = 0;
            foreach (DictionaryEntry replacement in replacements)
            {
                var shader = replacement.Value as Shader;
                if (shader == null || !shader.isSupported)
                    continue;
                global::Shabby.Shabby.AddShader(shader);
                registered++;
            }
            if (registered == 0)
            {
                Debug.LogError("[Aluminium] Deferred Metal replacement bundle contained no supported shaders");
                return;
            }
            deferredReplacementShadersRegistered = true;
            Debug.Log("[Aluminium] Registered " + registered + " Deferred Metal replacement shaders with Shabby");
        }
        catch (Exception error)
        {
            Debug.LogWarning("[Aluminium] Could not register Deferred Metal shaders with Shabby: " + error);
        }
    }

    // KSPBurst 1.7.4.10 normally moves a generated native Burst plugin out of
    // the signed application bundle, then unpacks/runs its compiler. Aluminium
    // owns the ARM equivalent: preserve KSPBurst's singleton/path setup and its
    // Harmony patches, but mark compilation complete and never invoke either
    // native operation. This lets the KSPBurst DLL remain byte-identical to the
    // upstream release.
    private static void TryInstallKspBurstCompatibilityOverride()
    {
        if (kspBurstCompatibilityInstalled)
            return;
        try
        {
            kspBurstType = AccessTools.TypeByName("KSPBurst.KSPBurst");
            kspBurstPathUtilType = AccessTools.TypeByName("KSPBurst.PathUtil");
            if (kspBurstType == null || kspBurstPathUtilType == null)
                return;

            var awake = AccessTools.Method(kspBurstType, "Awake", Type.EmptyTypes);
            var start = AccessTools.Method(kspBurstType, "Start", Type.EmptyTypes);
            kspBurstMainThread = AccessTools.Field(kspBurstType, "_mainThread");
            kspBurstInstance = AccessTools.Field(kspBurstType, "_instance");
            kspBurstHarmony = AccessTools.Field(kspBurstType, "Harmony");
            kspBurstInitializePaths = AccessTools.Method(kspBurstPathUtilType, "Initialize", Type.EmptyTypes);
            kspBurstKspDirectory = AccessTools.Property(kspBurstPathUtilType, "KspDir");
            kspBurstExtractDirectory = AccessTools.Property(kspBurstType, "ExtractDir");
            kspBurstStatus = AccessTools.Property(kspBurstType, "Status");
            kspBurstCompilerTask = AccessTools.Property(kspBurstType, "CompilerTask");
            if (awake == null || start == null || kspBurstMainThread == null || kspBurstInstance == null ||
                kspBurstHarmony == null || kspBurstInitializePaths == null || kspBurstKspDirectory == null ||
                kspBurstExtractDirectory == null || kspBurstStatus == null || kspBurstCompilerTask == null ||
                !kspBurstExtractDirectory.CanWrite || !kspBurstStatus.CanWrite || !kspBurstCompilerTask.CanWrite)
            {
                Debug.LogWarning("[Aluminium] Detected KSPBurst, but its 1.7.4.10 compatibility shape was not found; leaving it unchanged");
                return;
            }

            var harmony = new Harmony(KspBurstCompatibilityHarmonyId);
            harmony.Patch(awake, prefix: new HarmonyMethod(typeof(AluminiumBootstrap), nameof(KspBurstAwakePrefix)));
            harmony.Patch(start, prefix: new HarmonyMethod(typeof(AluminiumBootstrap), nameof(KspBurstStartPrefix)));
            kspBurstCompatibilityInstalled = true;
            Debug.Log("[Aluminium] Installed KSPBurst native-compiler compatibility override");
        }
        catch (Exception error)
        {
            Debug.LogWarning("[Aluminium] Could not install KSPBurst compatibility override: " + error);
        }
    }

    private static bool KspBurstAwakePrefix(object __instance)
    {
        try
        {
            kspBurstMainThread.SetValue(null, System.Threading.Thread.CurrentThread);
            kspBurstInstance.SetValue(null, __instance);
            kspBurstInitializePaths.Invoke(null, null);
            var kspDirectory = kspBurstKspDirectory.GetValue(null, null) as string;
            if (string.IsNullOrEmpty(kspDirectory))
                throw new InvalidOperationException("KSPBurst PathUtil.KspDir was empty");
            kspBurstExtractDirectory.SetValue(null, Path.Combine(kspDirectory, "PluginData"), null);
            kspBurstStatus.SetValue(null, Enum.Parse(kspBurstStatus.PropertyType, "Completed"), null);
            var completedTask = typeof(System.Threading.Tasks.Task).GetProperty("CompletedTask");
            if (completedTask == null)
                throw new MissingMemberException("System.Threading.Tasks.Task", "CompletedTask");
            kspBurstCompilerTask.SetValue(null, completedTask.GetValue(null, null), null);

            var burstHarmony = kspBurstHarmony.GetValue(null) as Harmony;
            if (burstHarmony == null)
                throw new InvalidOperationException("KSPBurst Harmony instance was unavailable");
            // PatchAll() without an assembly derives its target from the caller
            // stack frame. Called from this bridge, that would scan Aluminium
            // rather than KSPBurst and silently omit KSPBurst's own Harmony
            // compatibility patches.
            burstHarmony.PatchAll(kspBurstType.Assembly);
            kspBurstCompatibilityApplied = true;
            if (!kspBurstCompatibilityLogged)
            {
                kspBurstCompatibilityLogged = true;
                Debug.Log("[Aluminium] KSPBurst native generation disabled; preserving signed KSP.app while retaining managed Harmony patches");
            }
            return false;
        }
        catch (Exception error)
        {
            Debug.LogWarning("[Aluminium] KSPBurst compatibility initialization failed; allowing upstream KSPBurst Awake: " + error);
            return true;
        }
    }

    private static bool KspBurstStartPrefix()
    {
        return !kspBurstCompatibilityApplied;
    }

    // The ARM-only direct bundle reader in the deployed KSPTextureLoader makes
    // its byte buffers with Marshal.AllocHGlobal, but its NativeArray wrappers
    // normally dispose through UnsafeUtility.Free. Unity 2021 does not release
    // that custom allocator label on macOS, leaving one native region per
    // completed bundle read. Patch only HGlobal-backed byte wrappers and return
    // their memory to the matching allocator. The
    // third-party loader DLL stays unmodified.
    private static void TryInstallKspTextureLoaderHGlobalDisposalGuard()
    {
        if (kspTextureLoaderHGlobalGuardInstalled)
            return;
        var genericArray = AccessTools.TypeByName("KSPTextureLoader.Utils.LargeNativeArray`1");
        if (genericArray == null)
            return;
        try
        {
            var byteArray = genericArray.MakeGenericType(typeof(byte));
            var dispose = AccessTools.Method(byteArray, "Dispose", Type.EmptyTypes);
            kspTextureLoaderLargeNativeArrayData = AccessTools.Field(byteArray, "data");
            kspTextureLoaderLargeNativeArrayAllocator = AccessTools.Field(byteArray, "allocator");
            if (dispose == null || kspTextureLoaderLargeNativeArrayData == null ||
                kspTextureLoaderLargeNativeArrayAllocator == null)
                return;

            new Harmony(KspTextureLoaderHGlobalHarmonyId).Patch(
                dispose,
                prefix: new HarmonyMethod(typeof(AluminiumBootstrap), nameof(DisposeKspTextureLoaderHGlobalArray)));

            var nativeArrayGeneric = AccessTools.TypeByName("Unity.Collections.NativeArray`1");
            if (nativeArrayGeneric == null)
                return;
            var nativeByteArray = nativeArrayGeneric.MakeGenericType(typeof(byte));
            var nativeDispose = AccessTools.Method(nativeByteArray, "Dispose", Type.EmptyTypes);
            kspTextureLoaderNativeArrayData = AccessTools.Field(nativeByteArray, "m_Buffer");
            kspTextureLoaderNativeArrayAllocator = AccessTools.Field(nativeByteArray, "m_AllocatorLabel");
            if (nativeDispose == null || kspTextureLoaderNativeArrayData == null ||
                kspTextureLoaderNativeArrayAllocator == null)
                return;
            new Harmony(KspTextureLoaderHGlobalHarmonyId).Patch(
                nativeDispose,
                prefix: new HarmonyMethod(typeof(AluminiumBootstrap), nameof(DisposeKspTextureLoaderHGlobalNativeArray)));
            kspTextureLoaderHGlobalGuardInstalled = true;
            Debug.Log("[Aluminium] Installed KSPTextureLoader native bundle-buffer disposal guards");
        }
        catch (Exception error)
        {
            Debug.LogWarning("[Aluminium] Could not install KSPTextureLoader native bundle-buffer disposal guard: " + error);
        }
    }

    private static unsafe bool DisposeKspTextureLoaderHGlobalArray(object __instance)
    {
        return DisposeKspTextureLoaderHGlobalBuffer(
            __instance, kspTextureLoaderLargeNativeArrayData, kspTextureLoaderLargeNativeArrayAllocator);
    }

    private static unsafe bool DisposeKspTextureLoaderHGlobalNativeArray(object __instance)
    {
        return DisposeKspTextureLoaderHGlobalBuffer(
            __instance, kspTextureLoaderNativeArrayData, kspTextureLoaderNativeArrayAllocator);
    }

    private static unsafe bool DisposeKspTextureLoaderHGlobalBuffer(
        object __instance, FieldInfo dataField, FieldInfo allocatorField)
    {
        // AllocatorUtil.HGlobal is the private allocator label 32. Let the
        // original dispose all normal Unity-allocator buffers.
        if (__instance == null || Convert.ToInt32(allocatorField.GetValue(__instance)) != 32)
            return true;
        var boxedPointer = dataField.GetValue(__instance);
        if (boxedPointer == null)
            return false;
        var pointer = boxedPointer is IntPtr
            ? (IntPtr)boxedPointer
            : new IntPtr(Pointer.Unbox(boxedPointer));
        if (pointer != IntPtr.Zero)
            Marshal.FreeHGlobal(pointer);
        return false;
    }

    // This is an Aluminium-owned replacement policy. ModuleManager can control
    // config passes but cannot stop another plugin's KSPAddon callbacks, so the
    // bootstrap suppresses TextureReplacer's lifecycle before those callbacks run.
    private void TryInstallTextureReplacerOverride()
    {
        if (textureReplacerOverrideInstalled || !IsTextureReplacerOverrideEnabled())
            return;
        var activatorType = Type.GetType("TextureReplacer.TRActivator, TextureReplacer", false);
        var guiType = Type.GetType("TextureReplacer.TRGui, TextureReplacer", false);
        if (activatorType == null && guiType == null)
            return;
        try
        {
            var harmony = new Harmony(TextureReplacerOverrideHarmonyId);
            var prefix = new HarmonyMethod(
                typeof(AluminiumBootstrap), nameof(TextureReplacerLifecyclePrefix));
            var patched = 0;
            patched += PatchTextureReplacerLifecycle(harmony, activatorType, "Start", prefix);
            patched += PatchTextureReplacerLifecycle(harmony, guiType, "Awake", prefix);
            patched += PatchTextureReplacerLifecycle(harmony, guiType, "Start", prefix);
            if (patched == 0)
            {
                Debug.LogWarning("[Aluminium] Detected TextureReplacer, but found no supported lifecycle callbacks to disable");
                return;
            }
            textureReplacerOverrideInstalled = true;
            Debug.Log("[Aluminium] Detected competing TextureReplacer; disabling " + patched +
                      " lifecycle callbacks so Aluminium owns texture replacement");
        }
        catch (Exception error)
        {
            Debug.LogWarning("[Aluminium] Could not install TextureReplacer override: " + error);
        }
    }

    private static int PatchTextureReplacerLifecycle(
        Harmony harmony, Type type, string methodName, HarmonyMethod prefix)
    {
        if (type == null)
            return 0;
        var target = AccessTools.Method(type, methodName);
        if (target == null)
            return 0;
        harmony.Patch(target, prefix: prefix);
        return 1;
    }

    private static bool IsTextureReplacerOverrideEnabled()
    {
        var database = GameDatabase.Instance;
        if (database == null)
            return true;
        foreach (var node in database.GetConfigNodes("ALUMINIUM_TEXTURE_REPLACER_OVERRIDE"))
        {
            bool enabled;
            if (bool.TryParse(node.GetValue("enabled"), out enabled))
                return enabled;
        }
        return true;
    }

    private static bool TextureReplacerLifecyclePrefix(MethodBase __originalMethod)
    {
        if (!textureReplacerOverrideLogged)
        {
            textureReplacerOverrideLogged = true;
            Debug.Log("[Aluminium] Disabled TextureReplacer callback " +
                      __originalMethod.DeclaringType + "." + __originalMethod.Name +
                      "; using Aluminium texture replacement instead");
        }
        return false;
    }

    // Shabby 0.4.2 performs this replacement through an in-place Cecil scan from
    // Shabby.Start. On native ARM it is safer to leave the upstream DLL intact
    // and make the same, narrowly scoped call-site replacement from Aluminium.
    private void TryInstallShabbyShaderFindOverride()
    {
        if (shabbyShaderFindOverrideInstalled)
            return;
        try
        {
            var shabbyType = typeof(global::Shabby.Shabby);
            var start = AccessTools.Method(shabbyType, "Start");
            shabbyOriginalShaderFind = AccessTools.Method(typeof(Shader), nameof(Shader.Find));
            shabbyReplacementShaderFind = AccessTools.Method(
                shabbyType, nameof(global::Shabby.Shabby.FindShader), new[] { typeof(string) });
            if (start == null || shabbyOriginalShaderFind == null || shabbyReplacementShaderFind == null)
            {
                Debug.LogWarning("[Aluminium] Could not locate Shabby 0.4.2 Shader.Find override targets");
                return;
            }

            shabbyShaderFindOverrideHarmony = new Harmony(ShabbyShaderFindOverrideHarmonyId);
            shabbyShaderFindOverrideHarmony.Patch(
                start,
                prefix: new HarmonyMethod(typeof(AluminiumBootstrap), nameof(ShabbyStartPrefix)));
            shabbyShaderFindOverrideInstalled = true;
            Debug.Log("[Aluminium] Installed upstream-Shabby Shader.Find override");
        }
        catch (Exception error)
        {
            Debug.LogWarning("[Aluminium] Could not install upstream-Shabby Shader.Find override: " + error);
        }
    }

    private static bool ShabbyStartPrefix()
    {
        if (shabbyShaderFindCallSitesPatched)
            return false;
        try
        {
            var callSites = new List<MethodBase>();
            foreach (AssemblyLoader.LoadedAssembly kspAssembly in AssemblyLoader.loadedAssemblies)
            {
                if (kspAssembly.assembly == typeof(global::Shabby.Shabby).Assembly)
                    continue;
                foreach (var type in kspAssembly.assembly.GetTypes())
                {
                    var methods = type.GetMethods(
                        BindingFlags.Public | BindingFlags.NonPublic | BindingFlags.Instance |
                        BindingFlags.Static | BindingFlags.DeclaredOnly);
                    foreach (var method in methods)
                    {
                        try
                        {
                            if (method.GetMethodBody() == null || method.ContainsGenericParameters ||
                                method.IsGenericMethod)
                                continue;
                            foreach (var instruction in PatchProcessor.ReadMethodBody(method))
                            {
                                if (instruction.Key == OpCodes.Call &&
                                    ReferenceEquals(instruction.Value, shabbyOriginalShaderFind))
                                {
                                    callSites.Add(method);
                                    break;
                                }
                            }
                        }
                        catch (Exception error)
                        {
                            Debug.LogWarning("[Aluminium] Could not inspect Shader.Find call site " +
                                             method.DeclaringType + "." + method.Name + ": " + error.Message);
                        }
                    }
                }
            }

            foreach (var callSite in callSites)
            {
                try
                {
                    shabbyShaderFindOverrideHarmony.Patch(
                        callSite,
                        transpiler: new HarmonyMethod(
                            typeof(AluminiumBootstrap), nameof(ShabbyShaderFindCallSiteTranspiler)));
                }
                catch (Exception error)
                {
                    Debug.LogWarning("[Aluminium] Could not patch Shader.Find call site " +
                                     callSite.DeclaringType + "." + callSite.Name + ": " + error.Message);
                }
            }
            shabbyShaderFindCallSitesPatched = true;
            Debug.Log("[Aluminium] Replaced " + callSites.Count +
                      " Shabby Shader.Find call sites with Harmony");
        }
        catch (Exception error)
        {
            if (!shabbyShaderFindOverrideFailureLogged)
            {
                shabbyShaderFindOverrideFailureLogged = true;
                Debug.LogWarning("[Aluminium] Upstream-Shabby Shader.Find override failed: " + error);
            }
        }
        return false;
    }

    private static IEnumerable<CodeInstruction> ShabbyShaderFindCallSiteTranspiler(
        IEnumerable<CodeInstruction> instructions)
    {
        foreach (var instruction in instructions)
        {
            if (instruction.opcode == OpCodes.Call &&
                ReferenceEquals(instruction.operand, shabbyOriginalShaderFind))
                instruction.operand = shabbyReplacementShaderFind;
            yield return instruction;
        }
    }

    private void TryInstallKopernicusTextureArrayPatch()
    {
        if (kopernicusTextureArrayPatchInstalled)
            return;
        var loader = Type.GetType(
            "Kopernicus.Configuration.MaterialLoader.PQSTriplanarZoomRotationTextureArrayLoader, Kopernicus",
            false);
        if (loader == null)
            return;
        try
        {
            var target = loader.GetMethod(
                "UsesSameShader",
                BindingFlags.Public | BindingFlags.NonPublic | BindingFlags.Static,
                null,
                new[] { typeof(Material) },
                null);
            var postfix = typeof(AluminiumBootstrap).GetMethod(
                "AcceptMetalPqsTextureArrayShader",
                BindingFlags.NonPublic | BindingFlags.Static);
            if (target == null || postfix == null)
                throw new MissingMethodException(loader.FullName, "UsesSameShader(Material)");
            new Harmony(KopernicusHarmonyId).Patch(
                target, null, new HarmonyMethod(postfix), null, null);
            kopernicusTextureArrayPatchInstalled = true;
            Debug.Log("[Aluminium] Enabled Kopernicus Ultra PQS shader aliases");
        }
        catch (Exception error)
        {
            if (!kopernicusTextureArrayPatchFailureLogged)
            {
                kopernicusTextureArrayPatchFailureLogged = true;
                Debug.LogWarning("[Aluminium] Could not enable Kopernicus Ultra PQS shader aliases: " + error);
            }
        }
    }

    // Parallax calls this only from JobifiedSubdivision.Cleanup(). On the
    // Unity 2021 Metal player, PQS OnDisable can destroy the native mesh
    // buffer first; uploading completed job data then faults in Unity's
    // SetVertexBufferData path. Retain Cleanup's job/native-resource disposal.
    private static void TryInstallParallaxSubdivisionCleanupGuard()
    {
        if (parallaxSubdivisionCleanupGuardInstalled)
            return;
        var subdivision = AccessTools.TypeByName("Parallax.JobifiedSubdivision");
        if (subdivision == null)
            return;
        var resetMesh = AccessTools.Method(subdivision, "ResetMesh");
        if (resetMesh == null)
        {
            Debug.LogWarning("[Aluminium] Could not locate Parallax.JobifiedSubdivision.ResetMesh for cleanup guard");
            return;
        }
        try
        {
            var prefix = new HarmonyMethod(typeof(AluminiumBootstrap), nameof(SkipParallaxSubdivisionResetMesh));
            new Harmony(ParallaxSubdivisionCleanupHarmonyId).Patch(resetMesh, prefix, null, null, null);
            parallaxSubdivisionCleanupGuardInstalled = true;
            Debug.Log("[Aluminium] Installed Parallax subdivision cleanup mesh-upload guard");
        }
        catch (Exception error)
        {
            Debug.LogWarning("[Aluminium] Could not install Parallax subdivision cleanup guard: " + error);
        }
    }

    private static bool SkipParallaxSubdivisionResetMesh()
    {
        return false;
    }

    // ScatterManager is created during PSystemSpawn and deliberately survives
    // scene changes. Only FLIGHT and SPACECENTER own local-space PQS cameras;
    // every other scene leaves Parallax submitting stale or invisible indirect
    // scatter draws to Metal. Pause the inherited render loop outside those two
    // terrain scenes and resume it without changing Parallax's gameplay state.
    private static void TryInstallParallaxMainMenuScatterGuard()
    {
        if (parallaxMainMenuScatterGuardInstalled)
            return;
        var scatterManager = AccessTools.TypeByName("Parallax.ScatterManager");
        var lateUpdate = scatterManager == null ? null : AccessTools.Method(scatterManager, "LateUpdate", Type.EmptyTypes);
        if (lateUpdate == null)
            return;
        try
        {
            var prefix = new HarmonyMethod(typeof(AluminiumBootstrap), nameof(AllowParallaxScatterUpdate));
            new Harmony(ParallaxMainMenuScatterHarmonyId).Patch(lateUpdate, prefix, null, null, null);
            parallaxMainMenuScatterGuardInstalled = true;
            Debug.Log("[Aluminium] Installed Parallax non-terrain persistent-scatter guard");
        }
        catch (Exception error)
        {
            Debug.LogWarning("[Aluminium] Could not install Parallax non-terrain persistent-scatter guard: " + error);
        }
    }

    private static bool AllowParallaxScatterUpdate()
    {
        if (HighLogic.LoadedScene == GameScenes.FLIGHT ||
            HighLogic.LoadedScene == GameScenes.SPACECENTER)
            return true;
        if (!parallaxMainMenuScatterPauseLogged)
        {
            parallaxMainMenuScatterPauseLogged = true;
            Debug.Log("[Aluminium] Paused persistent Parallax scatter rendering outside terrain scenes");
        }
        return false;
    }

    // Why this substitution exists:
    //
    // Parallax's distribution pass copies its append-buffer count to the GPU
    // objectLimits buffer, reads that count back, computes ceil(realCount / 32),
    // stores the result in ScatterData.count[0], and uploads those same three
    // integers to dispatchArgs. Evaluate then uses DispatchIndirect only to read
    // that uploaded group count back from dispatchArgs. Calling Dispatch with
    // count[0], 1, 1 therefore runs the same kernel with the same group count;
    // it removes only Unity's indirect argument-buffer dispatch mechanism.
    //
    // The isolation tests were decisive on Unity 2021.3.45f2 ARM64/Metal:
    //  * removing only DrawMeshInstancedIndirect did not prevent distant-load
    //    stalls, so final mesh submission was not the cause;
    //  * skipping all ScatterData.Evaluate calls prevented the stalls;
    //  * running every Evaluate buffer binding and parameter update while
    //    suppressing only DispatchIndirect also survived repeated planet jumps;
    //  * running the evaluation kernel through direct Dispatch survived repeated
    //    terrain relocations, proving the kernel and its bound data are valid.
    // The incompatible boundary is consequently Unity/Metal DispatchIndirect,
    // not Parallax terrain, distribution, colliders, evaluation data, or drawing.
    //
    // Keep the upstream Parallax DLL byte-identical. AssemblyLoader deliberately
    // recognizes its release hash before applying separate Unity API repairs;
    // editing the DLL on disk would bypass that gate and confound this fix. This
    // Harmony transpiler changes only the already-loaded Evaluate call site.
    private static void TryInstallParallaxScatterEvaluateBypass()
    {
        if (parallaxScatterEvaluateBypassInstalled)
            return;
        var scatterData = AccessTools.TypeByName("Parallax.ScatterData");
        var evaluate = scatterData == null ? null :
            AccessTools.Method(scatterData, "Evaluate", Type.EmptyTypes);
        if (evaluate == null)
            return;
        try
        {
            parallaxScatterDataCount = AccessTools.Field(scatterData, "count");
            if (parallaxScatterDataCount == null)
                throw new MissingFieldException(scatterData.FullName, "count");
            var transpiler = new HarmonyMethod(typeof(AluminiumBootstrap),
                nameof(BypassParallaxScatterEvaluateDispatch));
            new Harmony(ParallaxScatterEvaluateHarmonyId).Patch(
                evaluate, null, null, transpiler, null);
            parallaxScatterEvaluateBypassInstalled = true;
            Debug.Log("[Aluminium] Installed Parallax flight direct scatter-evaluation dispatch A/B");
        }
        catch (Exception error)
        {
            Debug.LogWarning("[Aluminium] Could not install Parallax scatter-evaluation compute bypass: " + error);
        }
    }

    private static IEnumerable<CodeInstruction> BypassParallaxScatterEvaluateDispatch(
        IEnumerable<CodeInstruction> instructions)
    {
        var dispatch = AccessTools.Method(typeof(ComputeShader),
            nameof(ComputeShader.DispatchIndirect),
            new[] { typeof(int), typeof(ComputeBuffer), typeof(uint) });
        var replacement = AccessTools.Method(typeof(AluminiumBootstrap),
            nameof(DispatchParallaxScatterEvaluate));
        foreach (var instruction in instructions)
        {
            if (dispatch != null && replacement != null && instruction.Calls(dispatch))
            {
                // The original instance-call stack already contains shader,
                // kernel, argsBuffer, and argsOffset. Add ScatterData `this` so
                // the wrapper can read the managed count used to populate the
                // indirect argument buffer, then replace only the call itself.
                yield return new CodeInstruction(OpCodes.Ldarg_0);
                instruction.opcode = OpCodes.Call;
                instruction.operand = replacement;
            }
            yield return instruction;
        }
    }

    private static void DispatchParallaxScatterEvaluate(ComputeShader shader,
        int kernelIndex, ComputeBuffer argsBuffer, uint argsOffset,
        object scatterData)
    {
        if (HighLogic.LoadedScene == GameScenes.FLIGHT)
        {
            // count[0] is already a thread-group count, not an object count;
            // OnDistributeComplete divided realCount by the kernel width (32)
            // before storing it and uploading the identical dispatchArgs data.
            var counts = parallaxScatterDataCount.GetValue(scatterData) as int[];
            var threadGroups = counts == null || counts.Length == 0 ? 0 : counts[0];
            if (!parallaxScatterEvaluateBypassLogged)
            {
                parallaxScatterEvaluateBypassLogged = true;
                Debug.Log("[Aluminium] Replacing Parallax ScatterData.Evaluate DispatchIndirect with direct Dispatch in FLIGHT; first groups=" +
                    threadGroups);
            }
            if (threadGroups > 0)
                shader.Dispatch(kernelIndex, threadGroups, 1, 1);
            return;
        }
        // Limit the compatibility change to the reproduced surface-flight path.
        shader.DispatchIndirect(kernelIndex, argsBuffer, argsOffset);
    }

    // SharedScatter renderers borrow their parent's three append buffers, but
    // upstream ReleaseBuffers disposes those borrowed buffers as if it owned
    // them. A same-body PQS restart therefore releases each live Metal buffer
    // once for the parent and again for every shared scatter while indirect
    // draws and async readbacks may still reference it. Per-quad ScatterData
    // has the same problem when Pause is followed by Cleanup during rapid PQS
    // churn. Make both paths ownership-aware and idempotent without changing
    // the Parallax assembly.
    private static void TryInstallParallaxScatterBufferGuard()
    {
        if (parallaxScatterBufferGuardInstalled)
            return;
        var renderer = AccessTools.TypeByName("Parallax.ScatterRenderer");
        var scatter = AccessTools.TypeByName("Parallax.Scatter");
        var scatterData = AccessTools.TypeByName("Parallax.ScatterData");
        var quadData = AccessTools.TypeByName("Parallax.ScatterSystemQuadData");
        var release = renderer == null ? null : AccessTools.Method(renderer, "ReleaseBuffers", Type.EmptyTypes);
        var pause = scatterData == null ? null : AccessTools.Method(scatterData, "Pause", Type.EmptyTypes);
        var cleanup = scatterData == null ? null : AccessTools.Method(scatterData, "Cleanup", Type.EmptyTypes);
        var quadCleanup = quadData == null ? null : AccessTools.Method(quadData, "Cleanup", Type.EmptyTypes);
        if (release == null || scatter == null || pause == null || cleanup == null || quadCleanup == null)
            return;
        try
        {
            parallaxScatterRendererScatter = AccessTools.Field(renderer, "scatter");
            parallaxScatterIsShared = AccessTools.Field(scatter, "isShared");
            parallaxScatterOutputBuffers = new[]
            {
                AccessTools.Field(renderer, "outputLOD0"),
                AccessTools.Field(renderer, "outputLOD1"),
                AccessTools.Field(renderer, "outputLOD2")
            };
            parallaxScatterIndirectBuffers = new[]
            {
                AccessTools.Field(renderer, "indirectArgsLOD0"),
                AccessTools.Field(renderer, "indirectArgsLOD1"),
                AccessTools.Field(renderer, "indirectArgsLOD2")
            };
            parallaxScatterDataBuffers = new[]
            {
                AccessTools.Field(scatterData, "outputScatterDataBuffer"),
                AccessTools.Field(scatterData, "dispatchArgs"),
                AccessTools.Field(scatterData, "objectLimits")
            };
            parallaxScatterQuadBuffers = new[]
            {
                AccessTools.Field(quadData, "sourceVertsBuffer"),
                AccessTools.Field(quadData, "sourceNormalsBuffer"),
                AccessTools.Field(quadData, "sourceTrianglesBuffer"),
                AccessTools.Field(quadData, "sourceColorsBuffer"),
                AccessTools.Field(quadData, "sourceUVsBuffer"),
                AccessTools.Field(quadData, "sourceDirsFromCenterBuffer")
            };
            if (parallaxScatterRendererScatter == null || parallaxScatterIsShared == null ||
                parallaxScatterOutputBuffers.Any(field => field == null) ||
                parallaxScatterIndirectBuffers.Any(field => field == null) ||
                parallaxScatterDataBuffers.Any(field => field == null) ||
                parallaxScatterQuadBuffers.Any(field => field == null))
                throw new MissingFieldException(renderer.FullName, "scatter buffer ownership fields");

            var harmony = new Harmony(ParallaxScatterBufferHarmonyId);
            var prefix = new HarmonyMethod(typeof(AluminiumBootstrap),
                nameof(ReleaseParallaxScatterBuffersOnce));
            var clearData = new HarmonyMethod(typeof(AluminiumBootstrap),
                nameof(ClearReleasedParallaxScatterDataBuffers));
            var clearQuad = new HarmonyMethod(typeof(AluminiumBootstrap),
                nameof(ClearReleasedParallaxScatterQuadBuffers));
            harmony.Patch(release, prefix, null, null, null);
            harmony.Patch(pause, null, clearData, null, null);
            harmony.Patch(cleanup, null, clearData, null, null);
            harmony.Patch(quadCleanup, null, clearQuad, null, null);
            parallaxScatterBufferGuardInstalled = true;
            Debug.Log("[Aluminium] Installed Parallax compute-buffer ownership and idempotency guard");
        }
        catch (Exception error)
        {
            Debug.LogWarning("[Aluminium] Could not install Parallax compute-buffer lifetime guard: " + error);
        }
    }

    private static bool ReleaseParallaxScatterBuffersOnce(object __instance)
    {
        if (__instance == null)
            return false;

        var scatter = parallaxScatterRendererScatter.GetValue(__instance);
        var shared = scatter != null && Convert.ToBoolean(parallaxScatterIsShared.GetValue(scatter));

        // Every renderer owns its indirect-argument buffers.
        foreach (var field in parallaxScatterIndirectBuffers)
            ReleaseParallaxComputeBuffer(__instance, field, true);

        // Shared renderers only borrow the parent's append buffers. Clear their
        // references but leave disposal to the owning parent renderer.
        foreach (var field in parallaxScatterOutputBuffers)
            ReleaseParallaxComputeBuffer(__instance, field, !shared);

        return false;
    }

    private static void ReleaseParallaxComputeBuffer(object owner, FieldInfo field, bool dispose)
    {
        var buffer = field.GetValue(owner) as ComputeBuffer;
        field.SetValue(owner, null);
        if (dispose && buffer != null && buffer.IsValid())
            buffer.Dispose();
    }

    private static void ClearReleasedParallaxScatterDataBuffers(object __instance)
    {
        ClearParallaxComputeBufferReferences(__instance, parallaxScatterDataBuffers);
    }

    private static void ClearReleasedParallaxScatterQuadBuffers(object __instance)
    {
        ClearParallaxComputeBufferReferences(__instance, parallaxScatterQuadBuffers);
    }

    private static void ClearParallaxComputeBufferReferences(object owner, FieldInfo[] fields)
    {
        if (owner == null || fields == null)
            return;
        foreach (var field in fields)
            field.SetValue(owner, null);
    }

    // Keep the deployed Parallax assembly pristine while retaining a breadcrumb
    // if Unity's main thread stops returning from the terrain/scatter pipeline.
    // The timer writes directly to a separate file because Debug.Log cannot run
    // after the main thread has wedged. Slow calls are also copied into KSP.log.
    private static void TryInstallParallaxStallDiagnostic()
    {
        if (parallaxStallDiagnosticInstalled)
            return;

        var targets = new List<MethodBase>();
        AddParallaxDiagnosticTargets(targets, "PQ",
            "Build", "Subdivide", "Collapse", "UpdateSubdivision",
            "SetVisible", "SetInvisible");
        AddParallaxDiagnosticTargets(targets, "PQS",
            "BuildQuad", "UpdateQuads", "UpdateQuadsInit", "RebuildSphere",
            "ResetSphere", "SetVisible");
        AddParallaxDiagnosticTargets(targets, "Parallax.PQSMod_Parallax",
            "OnQuadBuilt", "OnQuadUpdateNormals", "OnQuadDestroy");
        AddParallaxDiagnosticTargets(targets, "Parallax.TerrainShaderQuadData",
            "Initialize", "RangeCheck", "UpdateMesh", "CreateFakeQuad",
            "SwapMaterial", "OutOfRange", "Cleanup");
        AddParallaxDiagnosticTargets(targets, "Parallax.ScatterComponent",
            "OnQuadVisibleBuilt", "OnQuadVisible", "OnQuadInvisible",
            "OnQuadDestroyed");
        AddParallaxDiagnosticTargets(targets, "Parallax.CollisionManager",
            "Update", "AddQueuedData", "RemoveQueuedData", "UpdateCraftData",
            "UpdateQuadData", "SetupColliderJob", "DispatchQuadJob",
            "DispatchColliderJob", "DisableInvalidColliders",
            "EnableValidColliders", "CompleteColliderJob", "CreateGameObject",
            "Cleanup");
        AddParallaxDiagnosticTargets(targets, "Parallax.ScatterData",
            "Start", "Initialize", "InitializeDistribute", "Distribute",
            "ComputeDispatchArgs", "OnDistributeComplete", "ImmediateReadback",
            "OnColliderReadbackComplete", "DirectColliderReadback", "Evaluate",
            "Pause", "Resume", "Cleanup");
        AddParallaxDiagnosticTargets(targets, "Parallax.ScatterSystemQuadData",
            "Initialize", "Reinitialize", "DetermineScatters", "StartScatter",
            "EvaluateQuad", "Cleanup");
        AddParallaxDiagnosticTargets(targets, "Parallax.ScatterManager", "LateUpdate");
        AddParallaxDiagnosticTargets(targets, "Parallax.ScatterRenderer",
            "PreRender", "Render", "RenderInCameras", "Cleanup", "ReleaseBuffers");
        AddParallaxDiagnosticTargets(targets, "Parallax.JobifiedSubdivision",
            "Update", "DispatchSubdivision", "CompleteSubdivision",
            "DispatchVertexPairRemoval", "CompleteVertexPairRemoval",
            "DispatchMeshGeneration", "DispatchTriangleReadback",
            "CompleteTriangleReadback", "BuildMesh", "ResetMesh", "Cleanup",
            "OnDisable");
        AddParallaxDiagnosticTargets(targets, "Parallax.EventHandler", "FixedUpdate");
        AddParallaxDiagnosticTargets(targets, "Parallax.RuntimeOperations", "Update");
        if (targets.Count == 0)
            return;

        try
        {
            var harmony = new Harmony(ParallaxStallDiagnosticHarmonyId);
            var prefix = new HarmonyMethod(typeof(AluminiumBootstrap), nameof(EnterParallaxStallStage));
            var postfix = new HarmonyMethod(typeof(AluminiumBootstrap), nameof(ExitParallaxStallStage));
            foreach (var target in targets.Distinct())
                harmony.Patch(target, prefix, postfix, null, null);

            parallaxStallLogPath = Path.Combine(KSPUtil.ApplicationRootPath,
                "Logs", "Aluminium-Parallax-Stall.log");
            Directory.CreateDirectory(Path.GetDirectoryName(parallaxStallLogPath));
            File.AppendAllText(parallaxStallLogPath,
                DateTime.Now.ToString("O") + " diagnostic installed; pid=" +
                System.Diagnostics.Process.GetCurrentProcess().Id + "; targets=" +
                targets.Distinct().Count() + "\n");
            RecordParallaxMainThreadHeartbeat();
            parallaxStallTimer = new Timer(WriteParallaxStallBreadcrumb, null, 1000, 1000);
            parallaxStallDiagnosticInstalled = true;
            Debug.Log("[Aluminium] Installed Parallax stall timing diagnostic (" +
                targets.Count + " methods)");
        }
        catch (Exception error)
        {
            Debug.LogWarning("[Aluminium] Could not install Parallax stall diagnostic: " + error);
        }
    }

    private static void AddParallaxDiagnosticTargets(List<MethodBase> targets,
        string typeName, params string[] methodNames)
    {
        var type = AccessTools.TypeByName(typeName);
        if (type == null)
            return;
        foreach (var methodName in methodNames)
        {
            foreach (var method in AccessTools.GetDeclaredMethods(type))
            {
                if (method.Name == methodName)
                    targets.Add(method);
            }
        }
    }

    private static void EnterParallaxStallStage(MethodBase __originalMethod,
        out ParallaxStallState __state)
    {
        __state = new ParallaxStallState
        {
            Stage = parallaxStallStage,
            Started = Interlocked.Read(ref parallaxStallStageStarted)
        };
        Interlocked.Exchange(ref parallaxStallStageStarted,
            System.Diagnostics.Stopwatch.GetTimestamp());
        parallaxStallStage = __originalMethod.DeclaringType.Name + "." + __originalMethod.Name;
        Interlocked.Increment(ref parallaxStallStageGeneration);
    }

    private static void ExitParallaxStallStage(MethodBase __originalMethod,
        ParallaxStallState __state)
    {
        var elapsed = (System.Diagnostics.Stopwatch.GetTimestamp() -
            Interlocked.Read(ref parallaxStallStageStarted)) /
            (double)System.Diagnostics.Stopwatch.Frequency;
        if (elapsed >= 0.1)
            Debug.LogWarning("[Aluminium] Slow Parallax stage " +
                __originalMethod.DeclaringType.Name + "." + __originalMethod.Name +
                ": " + elapsed.ToString("F3") + " s");

        parallaxLastCompletedStage = __originalMethod.DeclaringType.Name + "." +
            __originalMethod.Name;
        Interlocked.Exchange(ref parallaxLastCompletedStageTimestamp,
            System.Diagnostics.Stopwatch.GetTimestamp());

        parallaxStallStage = __state.Stage;
        Interlocked.Exchange(ref parallaxStallStageStarted, __state.Started);
        Interlocked.Increment(ref parallaxStallStageGeneration);
    }

    private static void WriteParallaxStallBreadcrumb(object ignored)
    {
        try
        {
            var stage = parallaxStallStage;
            var started = Interlocked.Read(ref parallaxStallStageStarted);
            var generation = Interlocked.CompareExchange(
                ref parallaxStallStageGeneration, 0, 0);
            if (!string.IsNullOrEmpty(stage) && started != 0 &&
                generation != Interlocked.CompareExchange(
                    ref parallaxStallReportedGeneration, 0, 0))
            {
                var elapsed = (System.Diagnostics.Stopwatch.GetTimestamp() - started) /
                    (double)System.Diagnostics.Stopwatch.Frequency;
                if (elapsed >= 1.0)
                {
                    Interlocked.Exchange(ref parallaxStallReportedGeneration, generation);
                    File.AppendAllText(parallaxStallLogPath,
                        DateTime.Now.ToString("O") + " main thread in " + stage +
                        " for " + elapsed.ToString("F3") + " s\n");
                    return;
                }
            }

            var heartbeat = Interlocked.Read(ref parallaxMainThreadHeartbeat);
            var heartbeatGeneration = Interlocked.CompareExchange(
                ref parallaxMainThreadHeartbeatGeneration, 0, 0);
            if (!parallaxDiagnosticTerrainScene || heartbeat == 0 ||
                heartbeatGeneration == Interlocked.CompareExchange(
                    ref parallaxMainThreadHeartbeatReportedGeneration, 0, 0))
                return;

            var heartbeatElapsed = (System.Diagnostics.Stopwatch.GetTimestamp() - heartbeat) /
                (double)System.Diagnostics.Stopwatch.Frequency;
            if (heartbeatElapsed < 1.0)
                return;

            Interlocked.Exchange(ref parallaxMainThreadHeartbeatReportedGeneration,
                heartbeatGeneration);
            var lastStage = parallaxLastCompletedStage;
            var lastStageTimestamp = Interlocked.Read(ref parallaxLastCompletedStageTimestamp);
            var lastStageAge = lastStageTimestamp == 0 ? -1.0 :
                (System.Diagnostics.Stopwatch.GetTimestamp() - lastStageTimestamp) /
                (double)System.Diagnostics.Stopwatch.Frequency;
            File.AppendAllText(parallaxStallLogPath,
                DateTime.Now.ToString("O") + " main-thread heartbeat stopped for " +
                heartbeatElapsed.ToString("F3") + " s; last completed stage=" +
                (string.IsNullOrEmpty(lastStage) ? "none" : lastStage) +
                (lastStageAge < 0 ? "" : "; stage age=" + lastStageAge.ToString("F3") + " s") +
                "\n");
        }
        catch
        {
            // Diagnostics must never become a new failure mode.
        }
    }

    private static void RecordParallaxMainThreadHeartbeat()
    {
        if (!parallaxStallDiagnosticInstalled)
            return;
        parallaxDiagnosticTerrainScene = HighLogic.LoadedScene == GameScenes.FLIGHT ||
            HighLogic.LoadedScene == GameScenes.SPACECENTER;
        Interlocked.Exchange(ref parallaxMainThreadHeartbeat,
            System.Diagnostics.Stopwatch.GetTimestamp());
        Interlocked.Increment(ref parallaxMainThreadHeartbeatGeneration);
    }

    // Log the final ModuleManager-resolved scatter bundle paths and the exact
    // shader objects Parallax loaded from them. This is intentionally audit
    // only: it changes neither bundle selection nor Parallax behavior.
    private static void TryInstallParallaxShaderAudit()
    {
        if (parallaxShaderAuditInstalled)
            return;
        var loader = AccessTools.TypeByName("Parallax.AssetBundleLoader");
        if (loader == null)
            return;
        var initialize = AccessTools.Method(loader, "Initialize", Type.EmptyTypes);
        if (initialize == null)
        {
            Debug.LogWarning("[Aluminium] Could not locate Parallax asset-bundle initializer for audit");
            return;
        }
        try
        {
            var postfix = new HarmonyMethod(typeof(AluminiumBootstrap), nameof(LogResolvedParallaxScatterShaders));
            new Harmony(ParallaxShaderAuditHarmonyId).Patch(initialize, null, postfix, null, null);
            parallaxShaderAuditInstalled = true;
            Debug.Log("[Aluminium] Installed Parallax scatter-shader audit");
        }
        catch (Exception error)
        {
            Debug.LogWarning("[Aluminium] Could not install Parallax scatter-shader audit: " + error);
        }
    }

    private static void LogResolvedParallaxScatterShaders()
    {
        try
        {
            var configs = GameDatabase.Instance.GetConfigs("ParallaxAssetBundleList");
            if (configs == null || configs.Length != 1)
            {
                Debug.LogWarning("[Aluminium] Parallax scatter audit found " +
                    (configs == null ? 0 : configs.Length) + " ParallaxAssetBundleList nodes");
                return;
            }
            var scatterNode = configs[0].config.GetNode("ScatterShaders");
            var paths = scatterNode == null ? new string[0] : scatterNode.GetValues("path");
            Debug.Log("[Aluminium] Parallax resolved ScatterShaders paths: " + string.Join(", ", paths));

            var loader = AccessTools.TypeByName("Parallax.AssetBundleLoader");
            var field = loader == null ? null : AccessTools.Field(loader, "parallaxScatterShaders");
            var shaders = field == null ? null : field.GetValue(null) as IDictionary;
            if (shaders == null)
            {
                Debug.LogWarning("[Aluminium] Parallax scatter audit could not read loaded shader dictionary");
                return;
            }
            var names = new List<string>();
            foreach (DictionaryEntry entry in shaders)
            {
                var shader = entry.Value as Shader;
                names.Add(entry.Key + "=" + (shader == null ? "null" : shader.name + " supported=" + shader.isSupported));
            }
            names.Sort(StringComparer.Ordinal);
            Debug.Log("[Aluminium] Parallax loaded scatter shaders (" + names.Count + "): " + string.Join("; ", names));
        }
        catch (Exception error)
        {
            Debug.LogWarning("[Aluminium] Parallax scatter-shader audit failed: " + error);
        }
    }

    // KSP's map has no surface scatters, but Parallax's non-D3D11 renderer
    // continues to submit them through every FlightCamera. Skip only that
    // pointless map pass; normal surface rendering remains enabled in FLIGHT.
    private static void TryInstallParallaxMapScatterDrawGuard()
    {
        if (parallaxMapScatterDrawGuardInstalled)
            return;
        var renderer = AccessTools.TypeByName("Parallax.ScatterRenderer");
        if (renderer == null)
            return;
        var renderInCameras = AccessTools.Method(renderer, "RenderInCameras");
        if (renderInCameras == null)
        {
            Debug.LogWarning("[Aluminium] Could not locate Parallax ScatterRenderer.RenderInCameras for map draw guard");
            return;
        }
        try
        {
            var prefix = new HarmonyMethod(typeof(AluminiumBootstrap), nameof(SkipParallaxScatterDrawInMapView));
            new Harmony(ParallaxMapScatterDrawHarmonyId).Patch(renderInCameras, prefix, null, null, null);
            parallaxMapScatterDrawGuardInstalled = true;
            Debug.Log("[Aluminium] Installed Parallax map scatter draw guard");
        }
        catch (Exception error)
        {
            Debug.LogWarning("[Aluminium] Could not install Parallax map scatter draw guard: " + error);
        }
    }

    private static bool SkipParallaxScatterDrawInMapView()
    {
        return !MapView.MapIsEnabled;
    }

    // The unmodified main-menu teardown can run after scaled shadows failed to
    // initialize. Preserve its normal cleanup but suppress that one partial-
    // initialization null reference instead of aborting the scene transition.
    private static void TryInstallParallaxMainMenuCleanupGuard()
    {
        if (parallaxMainMenuCleanupGuardInstalled)
            return;
        var scaledMainMenu = AccessTools.TypeByName("Parallax.Scaled_System.ScaledMainMenu");
        if (scaledMainMenu == null)
            return;
        var target = AccessTools.Method(scaledMainMenu, "OnDisable");
        if (target == null)
        {
            Debug.LogWarning("[Aluminium] Could not locate Parallax scaled-main-menu cleanup guard target");
            return;
        }
        try
        {
            var finalizer = new HarmonyMethod(typeof(AluminiumBootstrap), nameof(SuppressParallaxMainMenuCleanupNull));
            new Harmony(ParallaxMainMenuCleanupHarmonyId).Patch(target, null, null, null, finalizer);
            parallaxMainMenuCleanupGuardInstalled = true;
            Debug.Log("[Aluminium] Installed Parallax scaled-main-menu cleanup guard");
        }
        catch (Exception error)
        {
            Debug.LogWarning("[Aluminium] Could not install Parallax scaled-main-menu cleanup guard: " + error);
        }
    }

    private static Exception SuppressParallaxMainMenuCleanupNull(Exception __exception)
    {
        if (!(__exception is NullReferenceException))
            return __exception;
        if (!parallaxMainMenuCleanupNullLogged)
        {
            parallaxMainMenuCleanupNullLogged = true;
            Debug.LogWarning("[Aluminium] Suppressed Parallax scaled-main-menu partial-initialization cleanup null reference");
        }
        return null;
    }

    // ScaledMainMenu handles the single displayed menu planet itself.  The
    // general ScaledManager nevertheless starts in MAINMENU and attaches a
    // ScaledOnDemandComponent to every configured body, creating needless
    // per-frame scaled-space work and native allocations.  Keep it intact in
    // flight and tracking station; suppress only its redundant menu Start.
    // Also free the old persistent reflection cubemap before Parallax replaces
    // it on a return to Main Menu.
    private static void TryInstallParallaxMainMenuMemoryGuards()
    {
        if (!parallaxMainMenuScaledManagerGuardInstalled)
        {
            var manager = AccessTools.TypeByName("Parallax.Scaled_System.ScaledManager");
            var start = manager == null ? null : AccessTools.Method(manager, "Start", Type.EmptyTypes);
            if (start != null)
            {
                try
                {
                    var prefix = new HarmonyMethod(typeof(AluminiumBootstrap), nameof(AllowParallaxScaledManagerStart));
                    new Harmony(ParallaxMainMenuScaledManagerHarmonyId).Patch(start, prefix, null, null, null);
                    parallaxMainMenuScaledManagerGuardInstalled = true;
                    Debug.Log("[Aluminium] Installed Parallax Main Menu scaled-manager guard");
                }
                catch (Exception error)
                {
                    Debug.LogWarning("[Aluminium] Could not install Parallax Main Menu scaled-manager guard: " + error);
                }
            }
        }

        if (parallaxMainMenuSkyboxGuardInstalled)
            return;
        var skybox = AccessTools.TypeByName("Parallax.Scaled_System.SkyboxControl");
        var extract = skybox == null ? null : AccessTools.Method(skybox, "ExtractSkyboxFrom");
        if (extract == null)
            return;
        try
        {
            var prefix = new HarmonyMethod(typeof(AluminiumBootstrap), nameof(CaptureParallaxSkybox));
            var postfix = new HarmonyMethod(typeof(AluminiumBootstrap), nameof(ReleaseReplacedParallaxSkybox));
            new Harmony(ParallaxMainMenuSkyboxHarmonyId).Patch(extract, prefix, postfix, null, null);
            parallaxMainMenuSkyboxGuardInstalled = true;
            Debug.Log("[Aluminium] Installed Parallax Main Menu skybox lifetime guard");
        }
        catch (Exception error)
        {
            Debug.LogWarning("[Aluminium] Could not install Parallax Main Menu skybox lifetime guard: " + error);
        }
    }

    private static bool AllowParallaxScaledManagerStart()
    {
        return HighLogic.LoadedScene != GameScenes.MAINMENU;
    }

    private static void CaptureParallaxSkybox(MethodBase __originalMethod, out Cubemap __state)
    {
        var field = AccessTools.Field(__originalMethod.DeclaringType, "cubeMap");
        __state = field == null ? null : field.GetValue(null) as Cubemap;
    }

    private static void ReleaseReplacedParallaxSkybox(MethodBase __originalMethod, Cubemap __state)
    {
        if (__state == null)
            return;
        var field = AccessTools.Field(__originalMethod.DeclaringType, "cubeMap");
        var replacement = field == null ? null : field.GetValue(null) as Cubemap;
        if (replacement != null && replacement != __state)
            UnityEngine.Object.Destroy(__state);
    }

    // VAB Organizer 1.1.0's AdvancedSorting.Refresh() indexes the first
    // categorizer filter during editor startup. On the ARM port that first
    // refresh can precede creation of the list and abort KerbalFSM.StartFSM.
    // Keep VAB Organizer's DLL byte-identical and defer only that premature
    // refresh; all later calls run its original method unchanged.
    private static void TryInstallVabOrganizerRefreshGuard()
    {
        if (vabOrganizerRefreshGuardInstalled)
            return;
        var advancedSorting = AccessTools.TypeByName("VABOrganizer.AdvancedSorting");
        if (advancedSorting == null)
            return;
        var refresh = AccessTools.Method(advancedSorting, "Refresh", Type.EmptyTypes);
        var uiPartList = AccessTools.Field(advancedSorting, "uiPartList");
        if (refresh == null || uiPartList == null)
        {
            Debug.LogWarning("[Aluminium] Could not locate VAB Organizer AdvancedSorting.Refresh guard target");
            return;
        }
        try
        {
            var prefix = new HarmonyMethod(typeof(AluminiumBootstrap), nameof(VabOrganizerRefreshIsReady));
            new Harmony(VabOrganizerRefreshHarmonyId).Patch(refresh, prefix, null, null, null);
            vabOrganizerRefreshGuardInstalled = true;
            Debug.Log("[Aluminium] Installed VAB Organizer early-refresh guard");
        }
        catch (Exception error)
        {
            Debug.LogWarning("[Aluminium] Could not install VAB Organizer early-refresh guard: " + error);
        }
    }

    private static bool VabOrganizerRefreshIsReady()
    {
        var advancedSorting = AccessTools.TypeByName("VABOrganizer.AdvancedSorting");
        var uiPartListField = advancedSorting == null ? null : AccessTools.Field(advancedSorting, "uiPartList");
        var uiPartList = uiPartListField == null ? null : uiPartListField.GetValue(null);
        if (uiPartList == null)
            return false;
        var filtersField = AccessTools.Field(uiPartList.GetType(), "CategorizerFilters");
        var filters = filtersField == null ? null : filtersField.GetValue(uiPartList) as IList;
        return filters != null && filters.Count > 0 && filters[0] != null;
    }

    private static void AcceptMetalPqsTextureArrayShader(Material __0, ref bool __result)
    {
        if (__result || __0 == null || __0.shader == null ||
            !IsMetalPqsTextureArrayShader(__0.shader.name))
            return;
        __result = true;
        if (!kopernicusMetalAliasObserved)
        {
            kopernicusMetalAliasObserved = true;
            Debug.Log("[Aluminium] Kopernicus accepted Ultra PQS shader alias: " + __0.shader.name);
        }
    }

    private static bool IsMetalPqsTextureArrayShader(string shaderName)
    {
        if (shaderName == MetalPqsTextureArrayShader)
            return true;
        for (var blends = 1; blends <= 4; blends++)
            if (shaderName == MetalPqsTextureArrayShader + " - " + blends + " Blend")
                return true;
        return false;
    }
}
