using System;
using System.Collections.Generic;
using System.Globalization;
using System.IO;
using System.Linq;
using System.Text;
using AssetsTools.NET;
using AssetsTools.NET.Extra;

const uint ExpectedOriginalSize = 9936;
const int ExpectedCustomStyles = 7;
string[] StandardFields =
{
    "m_box", "m_button", "m_toggle", "m_label", "m_textField", "m_textArea", "m_window",
    "m_horizontalSlider", "m_horizontalSliderThumb", "m_verticalSlider", "m_verticalSliderThumb",
    "m_horizontalScrollbar", "m_horizontalScrollbarThumb", "m_horizontalScrollbarLeftButton",
    "m_horizontalScrollbarRightButton", "m_verticalScrollbar", "m_verticalScrollbarThumb",
    "m_verticalScrollbarUpButton", "m_verticalScrollbarDownButton", "m_ScrollView"
};

if (Args.Count < 2 || Args.Count > 3)
{
    Console.Error.WriteLine(
        "usage: csi /r:AssetsTools.NET.dll tools/restore-kspskin.csx " +
        "classdata.tpk /path/to/original/KSP.app/Contents/Resources/Data [--apply|/path/to/built/sharedassets0.assets]");
    Environment.Exit(64);
}

string classData = Path.GetFullPath(Args[0]);
string originalData = Path.GetFullPath(Args[1]);
bool apply = Args.Count == 3 && Args[2] == "--apply";
string builtAssets = Args.Count == 3 && !apply ? Path.GetFullPath(Args[2]) : "";
string project = Path.GetFullPath(Path.Combine(Path.GetDirectoryName(GetScriptPath()), ".."));
string target = Path.Combine(project, "Assets", "MonoBehaviour", "KSPSkin.guiskin");
string sharedAssets = Path.Combine(originalData, "sharedassets0.assets");

if (!File.Exists(classData) || !File.Exists(sharedAssets) || !File.Exists(target) ||
    (builtAssets != "" && !File.Exists(builtAssets)))
    Fail("class database, original sharedassets0.assets, or target KSPSkin.guiskin not found");

var manager = new AssetsManager();
manager.LoadClassPackage(classData);
AssetsFileInstance sourceFile = manager.LoadAssetsFile(sharedAssets, true);
manager.LoadClassDatabaseFromPackage(sourceFile.file.Metadata.UnityVersion);
AssetFileInfo skinInfo = sourceFile.file.AssetInfos
    .Where(item => item.TypeId == (int)AssetClassID.MonoBehaviour)
    .Single(item => manager.GetBaseField(sourceFile, item)["m_Name"].AsString == "KSPSkin");

if (skinInfo.ByteSize != ExpectedOriginalSize)
    Fail($"expected stock KSPSkin size {ExpectedOriginalSize}, found {skinInfo.ByteSize}");

Stream sourceStream = sourceFile.file.Reader.BaseStream;
sourceStream.Position = skinInfo.AbsoluteByteStart;
byte[] bytes = new byte[skinInfo.ByteSize];
if (sourceStream.Read(bytes, 0, bytes.Length) != bytes.Length)
    Fail("could not read the complete stock KSPSkin object");

var skinReader = new SkinReader(bytes);
Skin skin = skinReader.Read();
if (skin.Name != "KSPSkin" || skin.Styles.Count != StandardFields.Length ||
    !skin.Styles.Select(style => style.Name).SequenceEqual(
        StandardFields.Select(field => field.Substring(2)), StringComparer.OrdinalIgnoreCase) ||
    skin.CustomStyles.Count != ExpectedCustomStyles || !skinReader.HasOnlyZeroPadding)
    Fail($"stock KSPSkin did not match the expected complete serialized shape: " +
         $"name={skin.Name}, standard={skin.Styles.Count}, custom={skin.CustomStyles.Count}, " +
         $"styles={string.Join(",", skin.Styles.Select(style => style.Name))}, trailing={skinReader.TrailingHex}");

string rendered = RenderSkin(skin);
string[] stockReferences = References(skin).Select(pointer => ReferenceName(sourceFile, pointer)).ToArray();
string current = File.ReadAllText(target);
if (current != rendered && !apply)
    Fail("KSPSkin.guiskin requires restoration; rerun with --apply");
if (apply && current != rendered)
    File.WriteAllText(target, rendered, new UTF8Encoding(false));

Console.WriteLine(
    $"verified complete KSPSkin: {skin.Styles.Count} standard styles, " +
    $"{skin.CustomStyles.Count} custom styles{(apply && current != rendered ? "; restored source asset" : "")}");

if (builtAssets != "")
{
    AssetsFileInstance builtFile = manager.LoadAssetsFile(builtAssets, true);
    manager.LoadClassDatabaseFromPackage(builtFile.file.Metadata.UnityVersion);
    AssetFileInfo builtSkin = builtFile.file.AssetInfos
        .Where(item => item.TypeId == (int)AssetClassID.MonoBehaviour)
        .Single(item => manager.GetBaseField(builtFile, item)["m_Name"].AsString == "KSPSkin");
    if (builtSkin.ByteSize != ExpectedOriginalSize)
        Fail($"built KSPSkin is incomplete: expected {ExpectedOriginalSize} bytes, found {builtSkin.ByteSize}");
    builtFile.file.Reader.BaseStream.Position = builtSkin.AbsoluteByteStart;
    byte[] builtBytes = new byte[builtSkin.ByteSize];
    if (builtFile.file.Reader.BaseStream.Read(builtBytes, 0, builtBytes.Length) != builtBytes.Length)
        Fail("could not read the complete built KSPSkin object");
    var builtReader = new SkinReader(builtBytes);
    Skin rebuilt = builtReader.Read();
    if (!builtReader.HasOnlyZeroPadding || ScalarSnapshot(rebuilt) != ScalarSnapshot(skin) ||
        !References(rebuilt).Select(pointer => ReferenceName(builtFile, pointer)).SequenceEqual(
            stockReferences))
        Fail("built KSPSkin does not match the stock style values and resolved references");
    Console.WriteLine($"verified built KSPSkin payload: {builtSkin.ByteSize} bytes in Unity {builtFile.file.Metadata.UnityVersion}");
}

IEnumerable<PPtr> References(Skin skin)
{
    yield return skin.Font;
    foreach (Style style in skin.Styles.Concat(skin.CustomStyles))
    {
        yield return style.Font;
        foreach (State state in style.States)
            yield return state.Background;
    }
}

string ReferenceName(AssetsFileInstance file, PPtr pointer)
{
    if (pointer.PathId == 0)
        return "null";
    if (pointer.FileId != 0)
        return $"external:{pointer.FileId}:{pointer.PathId}";
    AssetFileInfo info = file.file.GetAssetInfo(pointer.PathId);
    return info == null ? $"missing:{pointer.PathId}" :
        $"{info.TypeId}:{manager.GetBaseField(file, info)["m_Name"].AsString}";
}

string ScalarSnapshot(Skin skin)
{
    var text = new StringBuilder(skin.Name);
    foreach (Style style in skin.Styles.Concat(skin.CustomStyles))
    {
        text.Append('|').Append(style.Name);
        foreach (State state in style.States)
            foreach (float value in state.TextColor)
                text.Append(':').Append(Bits(value));
        foreach (int value in style.Border.Concat(style.Margin).Concat(style.Padding).Concat(style.Overflow))
            text.Append(':').Append(value);
        text.Append(':').Append(style.FontSize).Append(':').Append(style.FontStyle)
            .Append(':').Append(style.Alignment).Append(':').Append(style.WordWrap)
            .Append(':').Append(style.RichText).Append(':').Append(style.TextClipping)
            .Append(':').Append(style.ImagePosition);
        foreach (float value in style.ContentOffset.Concat(new[] { style.FixedWidth, style.FixedHeight }))
            text.Append(':').Append(Bits(value));
        text.Append(':').Append(style.StretchWidth).Append(':').Append(style.StretchHeight);
    }
    text.Append('|').Append(skin.Settings.DoubleClickSelectsWord)
        .Append(':').Append(skin.Settings.TripleClickSelectsLine);
    foreach (float value in skin.Settings.CursorColor.Concat(new[] { skin.Settings.CursorFlashSpeed }).Concat(skin.Settings.SelectionColor))
        text.Append(':').Append(Bits(value));
    return text.ToString();
}

string RenderSkin(Skin skin)
{
    var text = new StringBuilder();
    text.AppendLine("%YAML 1.1");
    text.AppendLine("%TAG !u! tag:unity3d.com,2011:");
    text.AppendLine("--- !u!114 &11400000");
    text.AppendLine("MonoBehaviour:");
    text.AppendLine("  m_ObjectHideFlags: 0");
    text.AppendLine("  m_CorrespondingSourceObject: {fileID: 0}");
    text.AppendLine("  m_PrefabInstance: {fileID: 0}");
    text.AppendLine("  m_PrefabAsset: {fileID: 0}");
    text.AppendLine("  m_GameObject: {fileID: 0}");
    text.AppendLine("  m_Enabled: 1");
    text.AppendLine("  m_EditorHideFlags: 0");
    text.AppendLine("  m_Script: {fileID: 12001, guid: 0000000000000000e000000000000000, type: 0}");
    text.AppendLine("  m_Name: KSPSkin");
    text.AppendLine("  m_EditorClassIdentifier:");
    text.AppendLine($"  m_Font: {Reference(skin.Font)}");
    for (int index = 0; index < StandardFields.Length; index++)
    {
        text.AppendLine($"  {StandardFields[index]}:");
        WriteStyle(text, skin.Styles[index], 4, false);
    }
    text.AppendLine("  m_CustomStyles:");
    foreach (Style style in skin.CustomStyles)
        WriteStyle(text, style, 2, true);
    text.AppendLine("  m_Settings:");
    text.AppendLine($"    m_DoubleClickSelectsWord: {B(skin.Settings.DoubleClickSelectsWord)}");
    text.AppendLine($"    m_TripleClickSelectsLine: {B(skin.Settings.TripleClickSelectsLine)}");
    text.AppendLine($"    m_CursorColor: {Color(skin.Settings.CursorColor)}");
    text.AppendLine($"    m_CursorFlashSpeed: {F(skin.Settings.CursorFlashSpeed)}");
    text.AppendLine($"    m_SelectionColor: {Color(skin.Settings.SelectionColor)}");
    return text.ToString();
}

void WriteStyle(StringBuilder text, Style style, int indent, bool listItem)
{
    string first = new string(' ', indent);
    int fieldIndent = listItem ? indent + 2 : indent;
    string field = new string(' ', fieldIndent);
    text.AppendLine(listItem ? $"{first}- m_Name: {style.Name}" : $"{field}m_Name: {style.Name}");
    string[] stateNames =
    {
        "m_Normal", "m_Hover", "m_Active", "m_Focused",
        "m_OnNormal", "m_OnHover", "m_OnActive", "m_OnFocused"
    };
    for (int index = 0; index < stateNames.Length; index++)
    {
        State state = style.States[index];
        text.AppendLine($"{field}{stateNames[index]}:");
        text.AppendLine($"{field}  m_Background: {Reference(state.Background)}");
        text.AppendLine($"{field}  m_ScaledBackgrounds: []");
        text.AppendLine($"{field}  m_TextColor: {Color(state.TextColor)}");
    }
    WriteOffset(text, field, "m_Border", style.Border);
    WriteOffset(text, field, "m_Margin", style.Margin);
    WriteOffset(text, field, "m_Padding", style.Padding);
    WriteOffset(text, field, "m_Overflow", style.Overflow);
    text.AppendLine($"{field}m_Font: {Reference(style.Font)}");
    text.AppendLine($"{field}m_FontSize: {style.FontSize}");
    text.AppendLine($"{field}m_FontStyle: {style.FontStyle}");
    text.AppendLine($"{field}m_Alignment: {style.Alignment}");
    text.AppendLine($"{field}m_WordWrap: {B(style.WordWrap)}");
    text.AppendLine($"{field}m_RichText: {B(style.RichText)}");
    text.AppendLine($"{field}m_TextClipping: {style.TextClipping}");
    text.AppendLine($"{field}m_ImagePosition: {style.ImagePosition}");
    text.AppendLine($"{field}m_ContentOffset: {{x: {F(style.ContentOffset[0])}, y: {F(style.ContentOffset[1])}}}");
    text.AppendLine($"{field}m_FixedWidth: {F(style.FixedWidth)}");
    text.AppendLine($"{field}m_FixedHeight: {F(style.FixedHeight)}");
    text.AppendLine($"{field}m_StretchWidth: {B(style.StretchWidth)}");
    text.AppendLine($"{field}m_StretchHeight: {B(style.StretchHeight)}");
}

void WriteOffset(StringBuilder text, string indent, string name, int[] value)
{
    text.AppendLine($"{indent}{name}:");
    text.AppendLine($"{indent}  m_Left: {value[0]}");
    text.AppendLine($"{indent}  m_Right: {value[1]}");
    text.AppendLine($"{indent}  m_Top: {value[2]}");
    text.AppendLine($"{indent}  m_Bottom: {value[3]}");
}

string Reference(PPtr pointer)
{
    if (pointer.PathId == 0)
        return "{fileID: 0}";
    if (pointer.FileId == 2)
        return $"{{fileID: {pointer.PathId}, guid: 0000000000000000e000000000000000, type: 0}}";
    if (pointer.FileId != 0)
        Fail($"unsupported external KSPSkin reference {pointer.FileId}:{pointer.PathId}");

    AssetFileInfo info = sourceFile.file.GetAssetInfo(pointer.PathId);
    if (info == null)
        Fail($"unresolved local KSPSkin reference {pointer.PathId}");
    string name = manager.GetBaseField(sourceFile, info)["m_Name"].AsString;
    string assetPath;
    long fileId;
    if (info.TypeId == (int)AssetClassID.Texture2D)
    {
        assetPath = Path.Combine(project, "Assets", "Texture2D", name + ".png");
        fileId = 2800000;
    }
    else if (info.TypeId == (int)AssetClassID.Font)
    {
        assetPath = Path.Combine(project, "Assets", "Font", name + ".ttf");
        fileId = 12800000;
    }
    else
    {
        Fail($"unsupported KSPSkin reference type {info.TypeId} ({name})");
        return "";
    }
    string meta = assetPath + ".meta";
    if (!File.Exists(assetPath) || !File.Exists(meta))
        Fail($"recovered KSPSkin dependency not found: {assetPath}");
    string guid = File.ReadLines(meta).Single(line => line.StartsWith("guid: ")).Substring(6);
    return $"{{fileID: {fileId}, guid: {guid}, type: 3}}";
}

string Color(float[] value) => $"{{r: {F(value[0])}, g: {F(value[1])}, b: {F(value[2])}, a: {F(value[3])}}}";
int Bits(float value) => BitConverter.ToInt32(BitConverter.GetBytes(value), 0);
string F(float value) => value == 0f ? "0" : value == 1f ? "1" : value.ToString("R", CultureInfo.InvariantCulture);
string B(bool value) => value ? "1" : "0";

string GetScriptPath()
{
    string command = Environment.GetCommandLineArgs().FirstOrDefault(item => item.EndsWith(".csx"));
    return command == null ? GetType().Assembly.Location : Path.GetFullPath(command);
}

void Fail(string message)
{
    Console.Error.WriteLine(message);
    Environment.Exit(1);
}

sealed class SkinReader
{
    readonly BinaryReader reader;
    readonly long length;
    public bool HasOnlyZeroPadding { get; private set; }
    public string TrailingHex { get; private set; } = "";

    public SkinReader(byte[] data)
    {
        reader = new BinaryReader(new MemoryStream(data), Encoding.UTF8);
        length = data.Length;
    }

    public Skin Read()
    {
        ReadPPtr();
        reader.ReadByte();
        Align();
        ReadPPtr();
        var skin = new Skin { Name = ReadString(), Font = ReadPPtr() };
        for (int index = 0; index < 20; index++)
            skin.Styles.Add(ReadStyle());
        int customCount = reader.ReadInt32();
        for (int index = 0; index < customCount; index++)
            skin.CustomStyles.Add(ReadStyle());
        skin.Settings.DoubleClickSelectsWord = reader.ReadByte() != 0;
        Align();
        skin.Settings.TripleClickSelectsLine = reader.ReadByte() != 0;
        Align();
        skin.Settings.CursorColor = ReadFloats(4);
        skin.Settings.CursorFlashSpeed = reader.ReadSingle();
        skin.Settings.SelectionColor = ReadFloats(4);
        byte[] trailing = reader.ReadBytes((int)(length - reader.BaseStream.Position));
        TrailingHex = BitConverter.ToString(trailing);
        HasOnlyZeroPadding = trailing.All(value => value == 0);
        return skin;
    }

    Style ReadStyle()
    {
        var style = new Style { Name = ReadString() };
        for (int index = 0; index < 8; index++)
            style.States.Add(new State { Background = ReadPPtr(), TextColor = ReadFloats(4) });
        style.Border = ReadInts(4);
        style.Margin = ReadInts(4);
        style.Padding = ReadInts(4);
        style.Overflow = ReadInts(4);
        style.Font = ReadPPtr();
        style.FontSize = reader.ReadInt32();
        style.FontStyle = reader.ReadInt32();
        style.Alignment = reader.ReadInt32();
        style.WordWrap = reader.ReadByte() != 0;
        style.RichText = reader.ReadByte() != 0;
        Align();
        style.TextClipping = reader.ReadInt32();
        style.ImagePosition = reader.ReadInt32();
        style.ContentOffset = ReadFloats(2);
        style.FixedWidth = reader.ReadSingle();
        style.FixedHeight = reader.ReadSingle();
        style.StretchWidth = reader.ReadByte() != 0;
        style.StretchHeight = reader.ReadByte() != 0;
        Align();
        return style;
    }

    PPtr ReadPPtr() => new PPtr(reader.ReadInt32(), reader.ReadInt64());
    float[] ReadFloats(int count) => Enumerable.Range(0, count).Select(_ => reader.ReadSingle()).ToArray();
    int[] ReadInts(int count) => Enumerable.Range(0, count).Select(_ => reader.ReadInt32()).ToArray();

    string ReadString()
    {
        int count = reader.ReadInt32();
        string value = Encoding.UTF8.GetString(reader.ReadBytes(count));
        Align();
        return value;
    }

    void Align()
    {
        while ((reader.BaseStream.Position & 3) != 0)
            reader.ReadByte();
    }
}

sealed class Skin
{
    public string Name = "";
    public PPtr Font;
    public List<Style> Styles = new List<Style>();
    public List<Style> CustomStyles = new List<Style>();
    public SkinSettings Settings = new SkinSettings();
}

sealed class Style
{
    public string Name = "";
    public List<State> States = new List<State>();
    public int[] Border = Array.Empty<int>();
    public int[] Margin = Array.Empty<int>();
    public int[] Padding = Array.Empty<int>();
    public int[] Overflow = Array.Empty<int>();
    public PPtr Font;
    public int FontSize;
    public int FontStyle;
    public int Alignment;
    public bool WordWrap;
    public bool RichText;
    public int TextClipping;
    public int ImagePosition;
    public float[] ContentOffset = Array.Empty<float>();
    public float FixedWidth;
    public float FixedHeight;
    public bool StretchWidth;
    public bool StretchHeight;
}

sealed class State
{
    public PPtr Background;
    public float[] TextColor = Array.Empty<float>();
}

sealed class SkinSettings
{
    public bool DoubleClickSelectsWord;
    public bool TripleClickSelectsLine;
    public float[] CursorColor = Array.Empty<float>();
    public float CursorFlashSpeed;
    public float[] SelectionColor = Array.Empty<float>();
}

struct PPtr
{
    public int FileId;
    public long PathId;
    public PPtr(int fileId, long pathId) { FileId = fileId; PathId = pathId; }
}
