using System;
using System.Globalization;
using System.IO;
using System.Text;
using System.Text.RegularExpressions;
using UnityEditor;
using UnityEngine;

public static class RemapFirstPassScripts
{
    private const string OldGuid = "a6a460bc9cda68a8c89553f1ec5be757";
    private const int ParticleScalerFileId = 2135992310;
    private static readonly Regex ScriptReference = new Regex(
        @"m_Script:\s*\{fileID:\s*(-?\d+),\s*guid:\s*" + OldGuid + @",\s*type:\s*3\}");

    public static void Run()
    {
        const string scriptPath = "Assets/Scripts/RecoveredFirstPass/ParticleScaler.cs";
        string newGuid = AssetDatabase.AssetPathToGUID(scriptPath);
        if (string.IsNullOrEmpty(newGuid))
            throw new InvalidOperationException("ParticleScaler source has no Unity GUID");

        int replacements = 0;
        string[] extensions = { "*.unity", "*.prefab", "*.asset" };
        foreach (string extension in extensions)
        {
            foreach (string path in Directory.GetFiles(Application.dataPath, extension, SearchOption.AllDirectories))
            {
                string original = File.ReadAllText(path);
                string updated = ScriptReference.Replace(original, match =>
                {
                    int oldFileId = int.Parse(match.Groups[1].Value, CultureInfo.InvariantCulture);
                    if (oldFileId != ParticleScalerFileId)
                        return match.Value;
                    replacements++;
                    return "m_Script: {fileID: 11500000, guid: " + newGuid + ", type: 3}";
                });
                if (updated != original)
                    File.WriteAllText(path, updated, new UTF8Encoding(false));
            }
        }

        File.WriteAllText(
            Path.Combine(Directory.GetParent(Application.dataPath).FullName, "firstpass-remap-report.txt"),
            "ParticleScaler references replaced: " + replacements + Environment.NewLine,
            new UTF8Encoding(false));
        AssetDatabase.Refresh(ImportAssetOptions.ForceSynchronousImport);
        if (replacements != 170)
            throw new InvalidOperationException("Expected 170 ParticleScaler references; found " + replacements);
        Debug.Log("FIRSTPASS_REMAP ParticleScaler references replaced: " + replacements);
    }
}
