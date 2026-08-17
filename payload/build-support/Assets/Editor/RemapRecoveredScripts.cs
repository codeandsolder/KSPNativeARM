using System;
using System.Collections.Generic;
using System.Globalization;
using System.IO;
using System.Security.Cryptography;
using System.Text;
using System.Text.RegularExpressions;
using UnityEditor;
using UnityEngine;

public static class RemapRecoveredScripts
{
    private const string OldGuid = "06dd3d5416bf43ea368cc39ff96e6d5a";
    private static readonly Regex ScriptReference = new Regex(
        @"m_Script:\s*\{fileID:\s*(-?\d+),\s*guid:\s*" + OldGuid + @",\s*type:\s*3\}");

    public static void Run()
    {
        if (DllFileId("KSP.UI", "AlarmClockUIAddPane") != 1274620605)
            throw new InvalidOperationException("Unity DLL fileID calculation changed");

        var scripts = new Dictionary<int, string>();
        foreach (MonoScript script in MonoImporter.GetAllRuntimeMonoScripts())
        {
            Type type = script.GetClass();
            string path = AssetDatabase.GetAssetPath(script);
            if (type == null || !path.StartsWith("Assets/Scripts/Recovered/", StringComparison.Ordinal))
                continue;
            string expectedPath = "Assets/Scripts/Recovered/"
                + (string.IsNullOrEmpty(type.Namespace) ? string.Empty : type.Namespace + "/")
                + type.Name + ".cs";
            if (path != expectedPath)
                continue;

            int oldFileId = DllFileId(type.Namespace, type.Name);
            string newGuid = AssetDatabase.AssetPathToGUID(path);
            string existing;
            if (scripts.TryGetValue(oldFileId, out existing) && existing != newGuid)
                throw new InvalidOperationException("DLL fileID collision for " + type.FullName);
            scripts[oldFileId] = newGuid;
        }

        int replacements = 0;
        var unresolved = new HashSet<int>();
        string[] extensions = { "*.unity", "*.prefab", "*.asset" };
        foreach (string extension in extensions)
        {
            foreach (string path in Directory.GetFiles(Application.dataPath, extension, SearchOption.AllDirectories))
            {
                string original = File.ReadAllText(path);
                string updated = ScriptReference.Replace(original, match =>
                {
                    int oldFileId = int.Parse(match.Groups[1].Value, CultureInfo.InvariantCulture);
                    string newGuid;
                    if (!scripts.TryGetValue(oldFileId, out newGuid))
                    {
                        unresolved.Add(oldFileId);
                        return match.Value;
                    }
                    replacements++;
                    return "m_Script: {fileID: 11500000, guid: " + newGuid + ", type: 3}";
                });
                if (updated != original)
                    File.WriteAllText(path, updated, new UTF8Encoding(false));
            }
        }

        const int ExpectedReferences = 5413;
        string reportPath = Path.Combine(Directory.GetParent(Application.dataPath).FullName,
            "script-remap-report.txt");
        string previousReport = File.Exists(reportPath) ? File.ReadAllText(reportPath) : string.Empty;
        bool alreadyComplete = replacements == 0 && unresolved.Count == 0
            && previousReport.Contains("replaced references: " + ExpectedReferences)
            && previousReport.Contains("unresolved fileIDs: 0");
        string report = alreadyComplete ? previousReport : "mapped source scripts: " + scripts.Count + Environment.NewLine
            + "replaced references: " + replacements + Environment.NewLine
            + "unresolved fileIDs: " + unresolved.Count + Environment.NewLine
            + string.Join(Environment.NewLine, unresolved);
        File.WriteAllText(reportPath, report, new UTF8Encoding(false));
        AssetDatabase.Refresh(ImportAssetOptions.ForceSynchronousImport);
        if ((replacements != ExpectedReferences || unresolved.Count != 0) && !alreadyComplete)
            throw new InvalidOperationException("Expected " + ExpectedReferences
                + " recovered script references and no unresolved fileIDs; found replacements="
                + replacements + ", unresolved=" + unresolved.Count);
        Debug.Log("SCRIPT_REMAP " + report.Replace(Environment.NewLine, "; "));
    }

    private static int DllFileId(string typeNamespace, string typeName)
    {
        byte[] input = Encoding.UTF8.GetBytes("s\0\0\0" + (typeNamespace ?? string.Empty) + typeName);
        using (HashAlgorithm md4 = (HashAlgorithm)Activator.CreateInstance(
            Type.GetType("Mono.Security.Cryptography.MD4Managed, Mono.Security", true)))
            return BitConverter.ToInt32(md4.ComputeHash(input), 0);
    }
}
