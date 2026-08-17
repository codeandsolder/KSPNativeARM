using UnityEditor;
using UnityEngine;

public static class ImportNativeProject
{
    public static void Run()
    {
        AssetDatabase.Refresh(ImportAssetOptions.ForceSynchronousImport);
        AssetDatabase.SaveAssets();
        Debug.Log("KSP_NATIVE_IMPORT_COMPLETE");
    }
}
