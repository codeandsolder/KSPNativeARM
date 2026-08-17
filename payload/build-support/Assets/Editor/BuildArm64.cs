using System;
using System.Diagnostics;
using System.IO;
using System.Linq;
using UnityEditor;
using UnityEditor.Build.Reporting;

public static class BuildArm64
{
    [MenuItem("KSP/Build ARM64 Player")]
    public static void Run()
    {
        PlayerSettings.SetScriptingBackend(BuildTargetGroup.Standalone, ScriptingImplementation.Mono2x);
        PlayerSettings.SetArchitecture(BuildTargetGroup.Standalone, 2);

        var outputPath = Environment.GetEnvironmentVariable("KSP_ARM_OUTPUT")
            ?? Path.Combine(
                Environment.GetFolderPath(Environment.SpecialFolder.UserProfile),
                "kerbal/KSP-ILSpy-2021-ARM-Source.app");
        var report = BuildPipeline.BuildPlayer(new BuildPlayerOptions
        {
            scenes = EditorBuildSettings.scenes.Where(scene => scene.enabled).Select(scene => scene.path).ToArray(),
            locationPathName = outputPath,
            target = BuildTarget.StandaloneOSX,
            options = BuildOptions.None
        });

        if (report.summary.result != BuildResult.Succeeded)
            throw new Exception("ARM64 source build failed: " + report.summary.result);

        var managedPath = Path.Combine(outputPath, "Contents/Resources/Data/Managed");
        var projectPath = Path.GetFullPath(Path.Combine(UnityEngine.Application.dataPath, ".."));
        Run("/bin/zsh", Path.Combine(projectPath, "tools/build-textcore-forwarder.sh"), managedPath,
            Path.Combine(managedPath, "UnityEngine.TextCoreModule.dll"));
        Run("/usr/bin/codesign", "--force", "--deep", "--sign", "-", outputPath);
        Run("/usr/bin/codesign", "--verify", "--deep", "--strict", outputPath);
    }

    private static void Run(string executable, params string[] arguments)
    {
        var startInfo = new ProcessStartInfo(executable)
        {
            UseShellExecute = false,
            RedirectStandardOutput = true,
            RedirectStandardError = true
        };
        foreach (var argument in arguments)
            startInfo.ArgumentList.Add(argument);

        using (var process = Process.Start(startInfo))
        {
            var stdout = process.StandardOutput.ReadToEnd();
            var stderr = process.StandardError.ReadToEnd();
            process.WaitForExit();
            if (!string.IsNullOrEmpty(stdout)) UnityEngine.Debug.Log(stdout);
            if (!string.IsNullOrEmpty(stderr)) UnityEngine.Debug.Log(stderr);
            if (process.ExitCode != 0)
                throw new Exception(executable + " failed with exit code " + process.ExitCode);
        }
    }
}
