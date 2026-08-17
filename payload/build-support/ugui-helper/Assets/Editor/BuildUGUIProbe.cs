using System;
using UnityEditor;
using UnityEditor.SceneManagement;
using UnityEngine;
using UnityEngine.SceneManagement;
using UnityEditor.Build;

public static class BuildUGUIProbe
{
    public static void Run()
    {
        var output = Environment.GetEnvironmentVariable("UGUI_PROBE_OUTPUT");
        if (string.IsNullOrEmpty(output))
            throw new Exception("UGUI_PROBE_OUTPUT is required");
        var scene = EditorSceneManager.NewScene(NewSceneSetup.EmptyScene, NewSceneMode.Single);
        new GameObject("ForceUGUI").AddComponent<ForceUGUI>();
        var scenePath = "Assets/UGUIProbe.unity";
        EditorSceneManager.SaveScene(scene, scenePath);
        PlayerSettings.SetManagedStrippingLevel(BuildTargetGroup.Standalone, ManagedStrippingLevel.Disabled);
        BuildPipeline.BuildPlayer(new[] { scenePath }, output, BuildTarget.StandaloneOSX, BuildOptions.None);
    }
}
