using System;
using System.Collections.Generic;
using System.Globalization;
using System.IO;
using System.Linq;
using System.Text.RegularExpressions;
using AssetsTools.NET;
using AssetsTools.NET.Extra;

const int ExpectedRepairs = 476;
const int ExpectedOriginalSprites = 1276;
const int ExpectedOriginalNames = 1232;
const int ExpectedRecoveredSprites = 1259;
const int ExpectedCanonicalDirectMatches = 1259;
const int ExpectedCanonicalNumericAliases = 0;
const int ExpectedCanonicalBenignSuffixAliases = 0;
const int ExpectedSuffixedDirectMatches = 1220;
const int ExpectedSuffixedNumericAliases = 39;
const int ExpectedSuffixedBenignSuffixAliases = 33;
const string Number = @"([-+0-9.eE]+)";

if (Args.Count < 2 || Args.Count > 3 ||
    (Args.Count == 3 && Args[2] != "--apply" && !Args[2].StartsWith("--built-data=")))
{
    Console.Error.WriteLine(
        "usage: csi /r:/path/to/AssetsTools.NET.dll tools/fix-recovered-sprite-metadata.csx " +
        "/path/to/classdata.tpk /path/to/original/KSP.app/Contents/Resources/Data " +
        "[--apply|--built-data=/path/to/rebuilt/KSP.app/Contents/Resources/Data]");
    Environment.Exit(64);
}

string classData = Path.GetFullPath(Args[0]);
string originalData = Path.GetFullPath(Args[1]);
bool apply = Args.Count == 3 && Args[2] == "--apply";
string builtData = Args.Count == 3 && Args[2].StartsWith("--built-data=")
    ? Path.GetFullPath(Args[2].Substring("--built-data=".Length))
    : "";
string project = Path.GetFullPath(Path.Combine(Path.GetDirectoryName(GetScriptPath()), ".."));
string spriteDirectory = Path.Combine(project, "Assets", "Sprite");

if (!File.Exists(classData) || !Directory.Exists(originalData) || !Directory.Exists(spriteDirectory))
    Fail("class database, original Data directory, or project Assets/Sprite directory not found");

var originals = LoadOriginalSprites(classData, originalData);
int originalSprites = originals.Values.Sum(items => items.Count);
if (originalSprites != ExpectedOriginalSprites || originals.Count != ExpectedOriginalNames)
    Fail($"expected {ExpectedOriginalSprites} stock Sprite records with {ExpectedOriginalNames} unique names, found " +
         $"{originalSprites} records with {originals.Count} names");
var originalNameAliases = new Dictionary<string, string>(StringComparer.Ordinal)
{
    ["ledOff_0"] = "ledOff",
    ["ledOff_1"] = "ledOff",
    ["ledGreen_0"] = "ledGreen",
    ["ledGreen_1"] = "ledGreen",
    ["ledYellow_0"] = "ledYellow",
    ["ledYellow_1"] = "ledYellow",
};
var repairs = new List<(string Path, string Text)>();
var conflicts = new List<string>();
var unallowlistedRepairAliases = new List<string>();
var benignSuffixAliases = new List<string>();
var unresolvedSuffixNames = new List<string>();
var expectedBuiltRepairs = new Dictionary<string, SpriteData>(StringComparer.Ordinal);
int affected = 0;
int restored = 0;
int matched = 0;
int suffixMatches = 0;
int recoveredSprites = 0;

foreach (string path in Directory.GetFiles(spriteDirectory, "*.asset", SearchOption.AllDirectories))
{
    string text = File.ReadAllText(path);
    SpriteData current = ParseYaml(text, path);
    recoveredSprites++;
    string originalName = current.Name;
    if (originalNameAliases.TryGetValue(current.Name, out string alias))
        originalName = alias;
    if (!originals.TryGetValue(originalName, out List<SpriteData> named))
    {
        Match suffix = Regex.Match(current.Name, @"^(.+)_([0-9]+)$");
        if (suffix.Success && originals.TryGetValue(suffix.Groups[1].Value, out List<SpriteData> inferred))
        {
            List<SpriteData> cropMatches = inferred.Where(item => Same(current.TextureRect, item.TextureRect)).ToList();
            string inferredAlias = $"{current.Name}->{suffix.Groups[1].Value}";
            SpriteData currentMatch = cropMatches.FirstOrDefault(item => LogicalMetadataMatches(current, item));
            bool sameLogicalMetadata = cropMatches.Count != 0 &&
                cropMatches.Skip(1).All(item => LogicalMetadataMatches(item, cropMatches[0]));
            SpriteData inferredOriginal = currentMatch ?? (sameLogicalMetadata ? cropMatches[0] : null);
            if (inferredOriginal == null)
                unresolvedSuffixNames.Add(inferredAlias);
            else if (Same(inferredOriginal.Rect, inferredOriginal.TextureRect))
                benignSuffixAliases.Add(inferredAlias);
            else
                unallowlistedRepairAliases.Add(inferredAlias);
            suffixMatches++;
        }
        else if (suffix.Success)
            unresolvedSuffixNames.Add($"{current.Name}->{suffix.Groups[1].Value}");
        continue;
    }
    List<SpriteData> matchesByCrop = named.Where(item => Same(current.TextureRect, item.TextureRect)).ToList();
    if (matchesByCrop.Count == 0)
        continue;
    SpriteData original = matchesByCrop[0];
    if (matchesByCrop.Skip(1).Any(item => !LogicalMetadataMatches(item, original)))
    {
        SpriteData currentMatch = matchesByCrop.FirstOrDefault(item => LogicalMetadataMatches(current, item));
        if (currentMatch == null)
        {
            conflicts.Add(Path.GetFileName(path) + " current=" + MetadataText(current) + " stock=" +
                string.Join("/", matchesByCrop.Select(MetadataText).Distinct()));
            continue;
        }
        original = currentMatch;
    }
    if (current.Name == originalName)
        matched++;
    else
        suffixMatches++;
    if (Same(original.Rect, original.TextureRect))
        continue;
    affected++;
    expectedBuiltRepairs[current.Name] = original;
    bool knownRect = Same(current.Rect, original.Rect) || Same(current.Rect, original.TextureRect);
    if (!knownRect)
    {
        conflicts.Add(Path.GetFileName(path));
        continue;
    }
    if (LogicalMetadataMatches(current, original))
    {
        restored++;
        continue;
    }
    string patched = Patch(text, original, path);
    if (!LogicalMetadataMatches(ParseYaml(patched, path), original))
        Fail($"repair did not validate in memory: {path}");
    repairs.Add((path, patched));
}

if (unallowlistedRepairAliases.Count != 0)
    Fail($"unallowlisted AssetRipper suffix aliases requiring repair: " +
         $"{string.Join(", ", unallowlistedRepairAliases)}; no files changed");
if (unresolvedSuffixNames.Count != 0)
    Fail($"AssetRipper suffix aliases have no safe inferred stock-name match: " +
         $"{string.Join(", ", unresolvedSuffixNames)}; no files changed");
bool canonicalNameProfile = matched == ExpectedCanonicalDirectMatches &&
    suffixMatches == ExpectedCanonicalNumericAliases &&
    benignSuffixAliases.Count == ExpectedCanonicalBenignSuffixAliases;
bool suffixedNameProfile = matched == ExpectedSuffixedDirectMatches &&
    suffixMatches == ExpectedSuffixedNumericAliases &&
    benignSuffixAliases.Count == ExpectedSuffixedBenignSuffixAliases;
if (recoveredSprites != ExpectedRecoveredSprites || (!canonicalNameProfile && !suffixedNameProfile) ||
    affected != ExpectedRepairs || conflicts.Count != 0)
{
    string detail = conflicts.Count == 0 ? "" : $"; conflicts: {string.Join(", ", conflicts)}";
    Fail($"sprite audit mismatch: recovered={recoveredSprites}/{ExpectedRecoveredSprites}, direct={matched}, " +
         $"suffix={suffixMatches}, benign suffix={benignSuffixAliases.Count}; expected canonical " +
         $"{ExpectedCanonicalDirectMatches}/{ExpectedCanonicalNumericAliases}/{ExpectedCanonicalBenignSuffixAliases} or suffixed " +
         $"{ExpectedSuffixedDirectMatches}/{ExpectedSuffixedNumericAliases}/{ExpectedSuffixedBenignSuffixAliases}, " +
         $"logical canvases={affected}/{ExpectedRepairs}{detail}; no files changed");
}

if (!apply && repairs.Count != 0)
    Fail($"{repairs.Count} recovered Sprite assets require repair; rerun with --apply");

if (apply)
    foreach (var repair in repairs)
        File.WriteAllText(repair.Path, repair.Text);

Console.WriteLine(
    $"verified {ExpectedRepairs} recovered Sprite assets; " +
    $"{(apply ? repairs.Count + " repaired, " : "")}{restored + repairs.Count} retain the original logical canvas");
Console.WriteLine(
    $"audited AssetRipper suffix aliases: {originalNameAliases.Count} repair aliases are allowlisted; " +
    $"{benignSuffixAliases.Count} additional aliases need no logical-canvas repair; " +
    $"{unresolvedSuffixNames.Count} suffix names have no safe inferred stock-name match");

if (builtData != "")
{
    if (!Directory.Exists(builtData))
        Fail($"rebuilt player Data directory not found: {builtData}");
    IEnumerable<string> aliasNames = originalNameAliases.Keys.Any(expectedBuiltRepairs.ContainsKey)
        ? originalNameAliases.Keys
        : originalNameAliases.Values.Distinct();
    string[] changedNames = aliasNames.Concat(new[] { "disabled" }).ToArray();
    var built = LoadOriginalSprites(classData, builtData);
    foreach (string name in changedNames)
    {
        if (!expectedBuiltRepairs.TryGetValue(name, out SpriteData expected))
            Fail($"source audit is missing repaired Sprite {name}");
        if (!built.TryGetValue(name, out List<SpriteData> candidates))
            Fail($"rebuilt player is missing repaired Sprite {name}");
        List<SpriteData> cropMatches = candidates.Where(item => Same(item.TextureRect, expected.TextureRect)).ToList();
        if (cropMatches.Count == 0 || cropMatches.Any(item => !LogicalMetadataMatches(item, expected)))
            Fail($"rebuilt player Sprite does not retain repaired metadata: {name}");
    }
    Console.WriteLine($"verified {changedNames.Length} repaired Sprite assets in rebuilt player data");
}

string GetScriptPath()
{
    string path = GetType().Assembly.Location;
    string command = Environment.GetCommandLineArgs().FirstOrDefault(item => item.EndsWith(".csx"));
    return command == null ? path : Path.GetFullPath(command);
}

Dictionary<string, List<SpriteData>> LoadOriginalSprites(string classPackage, string dataDirectory)
{
    var result = new Dictionary<string, List<SpriteData>>(StringComparer.Ordinal);
    var manager = new AssetsManager();
    manager.LoadClassPackage(classPackage);
    var files = Directory.GetFiles(dataDirectory, "*.assets", SearchOption.TopDirectoryOnly)
        .Where(path => Path.GetFileName(path) == "resources.assets" ||
                       Path.GetFileName(path).StartsWith("sharedassets", StringComparison.Ordinal))
        .OrderBy(path => path);

    foreach (string path in files)
    {
        AssetsFileInstance instance = manager.LoadAssetsFile(path, true);
        manager.LoadClassDatabaseFromPackage(instance.file.Metadata.UnityVersion);
        foreach (AssetFileInfo info in instance.file.AssetInfos.Where(item => item.TypeId == (int)AssetClassID.Sprite))
        {
            AssetTypeValueField field = manager.GetBaseField(instance, info);
            var sprite = new SpriteData
            {
                Name = field["m_Name"].AsString,
                Rect = Rect(field["m_Rect"]),
                Offset = Vector(field["m_Offset"]),
                Pivot = Vector(field["m_Pivot"]),
                TextureRect = Rect(field["m_RD"]["textureRect"]),
                TextureRectOffset = Vector(field["m_RD"]["textureRectOffset"]),
            };
            if (!result.TryGetValue(sprite.Name, out List<SpriteData> entries))
                result[sprite.Name] = entries = new List<SpriteData>();
            entries.Add(sprite);
        }
        manager.UnloadAssetsFile(instance);
    }
    return result;
}

SpriteData ParseYaml(string text, string path)
{
    Match name = MatchOne(text, @"(?m)^  m_Name: (.+)\r?$", path, "m_Name");
    Match rect = MatchOne(text,
        @"(?m)^  m_Rect:\r?\n    serializedVersion: 2\r?\n    x: " + Number +
        @"\r?\n    y: " + Number + @"\r?\n    width: " + Number + @"\r?\n    height: " + Number + @"\r?$",
        path, "m_Rect");
    Match textureRect = MatchOne(text,
        @"(?m)^    textureRect:\r?\n      serializedVersion: 2\r?\n      x: " + Number +
        @"\r?\n      y: " + Number + @"\r?\n      width: " + Number + @"\r?\n      height: " + Number + @"\r?$",
        path, "m_RD.textureRect", expectedMatches: 2);
    return new SpriteData
    {
        Name = name.Groups[1].Value,
        Rect = Values(rect, 1, 4),
        Offset = ParseVector(text, "  m_Offset", path),
        Pivot = ParseVector(text, "  m_Pivot", path),
        TextureRect = Values(textureRect, 1, 4),
        TextureRectOffset = ParseVector(text, "    textureRectOffset", path, expectedMatches: 2),
    };
}

string Patch(string text, SpriteData original, string path)
{
    string newline = text.Contains("\r\n") ? "\r\n" : "\n";
    var rectPattern = new Regex(
        @"(?m)^  m_Rect:\r?\n    serializedVersion: 2\r?\n    x: " + Number +
        @"\r?\n    y: " + Number + @"\r?\n    width: " + Number + @"\r?\n    height: " + Number + @"\r?$");
    text = ReplaceFirst(rectPattern, text,
        "  m_Rect:" + newline + "    serializedVersion: 2" + newline +
        $"    x: {F(original.Rect[0])}" + newline + $"    y: {F(original.Rect[1])}" + newline +
        $"    width: {F(original.Rect[2])}" + newline + $"    height: {F(original.Rect[3])}", path);
    text = ReplaceFirst(VectorRegex("  m_Offset"), text, VectorText("  m_Offset", original.Offset), path);
    text = ReplaceFirst(VectorRegex("  m_Pivot"), text, VectorText("  m_Pivot", original.Pivot), path);
    text = ReplaceFirst(VectorRegex("    textureRectOffset"), text,
        VectorText("    textureRectOffset", original.TextureRectOffset), path, expectedMatches: 2);
    return text;
}

Match MatchOne(string text, string pattern, string path, string field, int expectedMatches = 1)
{
    MatchCollection matches = Regex.Matches(text, pattern);
    if (matches.Count != expectedMatches)
        Fail($"expected {expectedMatches} {field} field(s), found {matches.Count}: {path}");
    return matches[0];
}

float[] ParseVector(string text, string field, string path, int expectedMatches = 1)
{
    Match match = MatchOne(text, @"(?m)^" + Regex.Escape(field) + @": \{x: " + Number + @", y: " + Number + @"\}\r?$",
        path, field.Trim(), expectedMatches);
    return Values(match, 1, 2);
}

Regex VectorRegex(string field) => new Regex(
    @"(?m)^" + Regex.Escape(field) + @": \{x: " + Number + @", y: " + Number + @"\}\r?$");

string VectorText(string field, float[] value) => $"{field}: {{x: {F(value[0])}, y: {F(value[1])}}}";

string ReplaceFirst(Regex regex, string text, string replacement, string path, int expectedMatches = 1)
{
    if (regex.Matches(text).Count != expectedMatches)
        Fail($"unexpected repair field count in {path}");
    return regex.Replace(text, replacement, 1);
}

float[] Rect(AssetTypeValueField field) => new[]
{
    field["x"].AsFloat, field["y"].AsFloat, field["width"].AsFloat, field["height"].AsFloat
};

float[] Vector(AssetTypeValueField field) => new[] { field["x"].AsFloat, field["y"].AsFloat };

float[] Values(Match match, int first, int count) => Enumerable.Range(first, count)
    .Select(index => float.Parse(match.Groups[index].Value, CultureInfo.InvariantCulture)).ToArray();

bool LogicalMetadataMatches(SpriteData current, SpriteData original) =>
    Same(current.Rect, original.Rect) && Same(current.Offset, original.Offset) &&
    Same(current.Pivot, original.Pivot) && Same(current.TextureRectOffset, original.TextureRectOffset);

bool Same(float[] left, float[] right) => left.Length == right.Length &&
    left.Zip(right, (a, b) => Math.Abs(a - b) <= 0.0001f).All(equal => equal);

string F(float value) => value.ToString("R", CultureInfo.InvariantCulture);

string MetadataText(SpriteData value) =>
    $"rect({string.Join(",", value.Rect.Select(F))})/offset({string.Join(",", value.Offset.Select(F))})/" +
    $"pivot({string.Join(",", value.Pivot.Select(F))})/cropOffset({string.Join(",", value.TextureRectOffset.Select(F))})";

void Fail(string message)
{
    Console.Error.WriteLine(message);
    Environment.Exit(1);
}

sealed class SpriteData
{
    public string Name = "";
    public float[] Rect = Array.Empty<float>();
    public float[] Offset = Array.Empty<float>();
    public float[] Pivot = Array.Empty<float>();
    public float[] TextureRect = Array.Empty<float>();
    public float[] TextureRectOffset = Array.Empty<float>();
}
