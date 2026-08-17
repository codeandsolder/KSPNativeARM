using System;
using System.Collections.Generic;
using System.IO;
using System.Linq;
using UnityEditor;
using UnityEngine;
using UnityEngine.Rendering;

public static class BuildDonor
{
    private static readonly string[] StockShaders =
    {
        "Hidden/BlitCopy", "Hidden/Internal-Flare", "KSP/Particles/Additive",
        "Legacy Shaders/Diffuse", "Legacy Shaders/Self-Illumin/VertexLit",
        "Legacy Shaders/Specular", "Legacy Shaders/Transparent/Cutout/Diffuse",
        "Legacy Shaders/Transparent/Cutout/VertexLit", "Legacy Shaders/Transparent/VertexLit",
        "Legacy Shaders/VertexLit", "Mobile/VertexLit", "Standard",
        "TextMeshPro/Distance Field", "TextMeshPro/Distance Field (Surface)",
        "TextMeshPro/Mobile/Distance Field (Surface)",
        "TextMeshPro/Mobile/Distance Field - Masking",
        "TextMeshPro/Mobile/Distance Field Overlay", "TextMeshPro/Mobile/Distance Field",
        "Unlit/Transparent"
    };

    public static void Run()
    {
        PlayerSettings.SetUseDefaultGraphicsAPIs(BuildTarget.StandaloneOSX, false);
        PlayerSettings.SetGraphicsAPIs(
            BuildTarget.StandaloneOSX,
            new[] { GraphicsDeviceType.Metal, GraphicsDeviceType.OpenGLCore });

        var root = Directory.GetParent(Application.dataPath).FullName;
        var configRoot = Path.Combine(root, "..", "Config");
        var optionalConfigs = Directory.EnumerateFiles(configRoot, "90-*.cfg", SearchOption.AllDirectories)
            .OrderBy(path => path)
            .ToDictionary(
                path => Path.GetFileNameWithoutExtension(path).Substring("90-".Length),
                ReadShaderNames,
                StringComparer.Ordinal);
        var optionalNames = new HashSet<string>(optionalConfigs.Values.SelectMany(names => names));
        var stockNames = ReadShaderNames(Path.Combine(configRoot, "00-stock.cfg"));
        stockNames.UnionWith(StockShaders);

        var shaderPaths = AssetDatabase.FindAssets("t:Shader", new[]
            {
                "Assets/BuiltinShaders", "Assets/Aluminium", "Assets/PartTools", "Assets/TextMeshPro"
            })
            .Select(AssetDatabase.GUIDToAssetPath)
            .Where(path => path.EndsWith(".shader", StringComparison.OrdinalIgnoreCase))
            .OrderBy(path => path)
            .ToArray();
        var shadersByName = shaderPaths
            .Select(path => new ShaderPath(path, AssetDatabase.LoadAssetAtPath<Shader>(path)))
            .Where(item => item.Shader != null)
            .ToDictionary(item => item.Shader.name, item => item, StringComparer.Ordinal);

        var stock = shadersByName.Values.Where(item =>
            stockNames.Contains(item.Shader.name) ||
            (item.Path.StartsWith("Assets/Aluminium/", StringComparison.Ordinal) && !optionalNames.Contains(item.Shader.name)))
            .OrderBy(item => item.Path)
            .ToArray();

        var output = Path.GetFullPath(Path.Combine(root, "..", "build", "donor"));
        Directory.CreateDirectory(output);
        BuildBundle(output, "stock", stock);
        foreach (var optional in optionalConfigs)
            BuildBundle(output, optional.Key, FindShaders(shadersByName, optional.Value));

        foreach (var shader in shadersByName.Values.Select(item => item.Shader)
            .Where(shader => shader.name.StartsWith("Metal/", StringComparison.Ordinal)))
        {
            foreach (var message in ShaderUtil.GetShaderMessages(shader)
                .Where(message => message.severity == UnityEditor.Rendering.ShaderCompilerMessageSeverity.Error))
                Debug.LogError($"{shader.name}:{message.line} [{message.platform}] {message.message}");
        }

        Debug.Log($"KSP Metal donor built: stock={stock.Length}, optional={optionalConfigs.Count} at {output}");
    }

    private static HashSet<string> ReadShaderNames(string config)
    {
        return new HashSet<string>(File.ReadLines(config)
            .Select(line => line.Trim())
            .Where(line => line.StartsWith("shader = ", StringComparison.Ordinal))
            .Select(line => line.Substring("shader = ".Length).Trim()), StringComparer.Ordinal);
    }

    private static ShaderPath[] FindShaders(Dictionary<string, ShaderPath> shadersByName, IEnumerable<string> names)
    {
        var missing = names.Where(name => !shadersByName.ContainsKey(name)).ToArray();
        if (missing.Length != 0)
            throw new InvalidOperationException("No donor shader for: " + string.Join(", ", missing));
        return names.Select(name => shadersByName[name]).OrderBy(item => item.Path).ToArray();
    }

    private static void BuildBundle(string output, string name, ShaderPath[] shaders)
    {
        if (shaders.Length == 0)
            throw new InvalidOperationException("No donor shaders for " + name);
        var bundle = Path.Combine(output, name + ".shab");
#pragma warning disable 0618
        var built = BuildPipeline.BuildAssetBundle(
            shaders[0].Shader,
            shaders.Select(item => (UnityEngine.Object)item.Shader).ToArray(),
            bundle,
            BuildAssetBundleOptions.DeterministicAssetBundle |
            BuildAssetBundleOptions.ForceRebuildAssetBundle,
            BuildTarget.StandaloneOSX);
#pragma warning restore 0618
        if (!built)
            throw new InvalidOperationException("Shader bundle build failed: " + name);
        File.WriteAllLines(Path.Combine(output, name + "-shader-assets.txt"), shaders.Select(item => item.Path));
    }

    private sealed class ShaderPath
    {
        public readonly string Path;
        public readonly Shader Shader;

        public ShaderPath(string path, Shader shader)
        {
            Path = path;
            Shader = shader;
        }
    }
}
