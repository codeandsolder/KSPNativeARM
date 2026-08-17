using UnityEditor;
using UnityEngine;

public static class PrepareNativeProject
{
    public static void Run()
    {
        RemapRecoveredScripts.Run();
        RemapFirstPassScripts.Run();
        AssetDatabase.SaveAssets();
        Debug.Log("KSP_NATIVE_PREPARE_COMPLETE");
    }
}

