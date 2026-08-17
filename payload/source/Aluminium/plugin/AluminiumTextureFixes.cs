using System;
using System.Collections.Generic;
using System.IO;
using System.Reflection;
using HarmonyLib;
using UnityEngine;

// Texture decoding and texture-bearing stock UI/material repair.
public sealed partial class AluminiumBootstrap
{

    // PartLoader and KSP Community Fixes both construct catalogue-icon
    // materials by copying properties between different shader families.
    // Unity does not guarantee that the conventional albedo texture survives
    // that cross-shader copy. Repair the common preview boundary itself so all
    // parts benefit, independent of their names or the mod that supplied them.
    private static void TryInstallPartIconMaterialRepair()
    {
        if (partIconMaterialRepairInstalled)
            return;
        try
        {
            var target = AccessTools.Method(
                typeof(Material), nameof(Material.CopyPropertiesFromMaterial),
                new[] { typeof(Material) });
            if (target == null)
                throw new MissingMethodException(typeof(Material).FullName,
                    nameof(Material.CopyPropertiesFromMaterial));
            new Harmony(PartIconMaterialHarmonyId).Patch(
                target,
                postfix: new HarmonyMethod(typeof(AluminiumBootstrap),
                    nameof(RepairCopiedPartIconMaterial)));
            partIconMaterialRepairInstalled = true;
            Debug.Log("[Aluminium] Installed cross-shader part-icon material repair");
        }
        catch (Exception error)
        {
            Debug.LogWarning("[Aluminium] Could not install cross-shader part-icon material repair: " + error);
        }
    }

    private static void RepairCopiedPartIconMaterial(Material __instance, Material __0)
    {
        var other = __0;
        if (__instance == null || other == null || __instance.shader == null || other.shader == null)
            return;
        var destinationShader = __instance.shader.name;
        if (destinationShader.IndexOf("ScreenSpaceMask", StringComparison.OrdinalIgnoreCase) < 0 &&
            destinationShader.IndexOf("ScreenSpaceIcon", StringComparison.OrdinalIgnoreCase) < 0)
            return;

        partIconMaterialCopies++;
        Texture sourceAlbedo = null;
        string sourceProperty = null;
        foreach (var property in PartIconAlbedoProperties)
        {
            if (!other.HasProperty(property))
                continue;
            sourceAlbedo = other.GetTexture(property);
            if (sourceAlbedo == null)
                continue;
            sourceProperty = property;
            break;
        }

        var before = __instance.HasProperty("_MainTex")
            ? __instance.GetTexture("_MainTex")
            : null;
        if (__instance.HasProperty("_MainTex") && sourceAlbedo != null && before != sourceAlbedo)
        {
            __instance.SetTexture("_MainTex", sourceAlbedo);
            __instance.SetTextureScale("_MainTex", other.GetTextureScale(sourceProperty));
            __instance.SetTextureOffset("_MainTex", other.GetTextureOffset(sourceProperty));
            partIconMaterialRepairs++;
        }
        else if (sourceAlbedo == null)
            partIconMaterialMissingAlbedo++;
    }

    // AssetRipper retained the stock 33x54 veteran thumbnails as BC-compressed
    // textures. Unity 2021 rejects block compression when either dimension is
    // not divisible by four, leaving AssetBase's cached textures white. Decode
    // only those two stock icons into ordinary RGBA textures and let every
    // stock consumer (Astronaut Complex, crew assignment, mission summary)
    // continue using AssetBase.GetTexture normally.
    private static void TryInstallCachedKerbalIconRepair()
    {
        if (cachedKerbalIconRepairInstalled)
            return;
        try
        {
            var target = AccessTools.Method(typeof(AssetBase), "GetTexture", new[] { typeof(string) });
            if (target == null)
                throw new MissingMethodException(typeof(AssetBase).FullName, "GetTexture(string)");
            new Harmony(CachedKerbalIconHarmonyId).Patch(
                target,
                prefix: new HarmonyMethod(typeof(AluminiumBootstrap), nameof(GetCachedKerbalIcon)));
            cachedKerbalIconRepairInstalled = true;
            Debug.Log("[Aluminium] Installed cached stock Kerbal thumbnail repair");
        }
        catch (Exception error)
        {
            Debug.LogWarning("[Aluminium] Could not install cached stock Kerbal thumbnail repair: " + error);
        }
    }

    private static bool GetCachedKerbalIcon(string textureName, ref Texture2D __result)
    {
        string encoded;
        if (!StockKerbalIconData.TryGet(textureName, out encoded))
            return true;

        if (!cachedStockTextureRepairs.TryGetValue(textureName, out __result) || __result == null)
        {
            __result = DecodeCachedKerbalIcon(textureName, encoded);
            if (__result != null)
                cachedStockTextureRepairs[textureName] = __result;
        }

        return __result == null;
    }

    private static Texture2D DecodeCachedKerbalIcon(string textureName, string encoded)
    {
        var texture = new Texture2D(2, 2, TextureFormat.RGBA32, false);
        if (!ImageConversion.LoadImage(texture, Convert.FromBase64String(encoded), true))
        {
            Destroy(texture);
            Debug.LogWarning("[Aluminium] Could not decode cached stock Kerbal thumbnail: " + textureName);
            return null;
        }
        texture.name = textureName + " (Aluminium RGBA repair)";
        texture.filterMode = FilterMode.Bilinear;
        texture.wrapMode = TextureWrapMode.Clamp;
        DontDestroyOnLoad(texture);
        Debug.Log("[Aluminium] Repaired cached stock Kerbal thumbnail: " + textureName +
            " -> " + texture.width + "x" + texture.height + " " + texture.format);
        return texture;
    }

    // KSP's loose-DDS loader constructs BC1/BC3 Texture2D objects directly.
    // Unity 2021 rejects dimensions outside complete 4x4 blocks, even though
    // DDS stores the edge block padded. Decode only that invalid subset to a
    // single RGBA32 mip and leave every block-aligned DDS on the stock path.
    private static void TryInstallInvalidStockDdsRepair()
    {
        if (invalidStockDdsRepairInstalled)
            return;
        try
        {
            var type = typeof(DatabaseLoaderTexture_DDS);
            var target = AccessTools.Method(type, "Read", new[] { typeof(string) });
            stockDdsIsNormalMap = AccessTools.Field(type, "isNormalMap");
            if (target == null || stockDdsIsNormalMap == null)
                throw new MissingMemberException(type.FullName, "Read(string)/isNormalMap");
            new Harmony(InvalidStockDdsHarmonyId).Patch(
                target,
                prefix: new HarmonyMethod(typeof(AluminiumBootstrap), nameof(ReadInvalidStockDds)));
            invalidStockDdsRepairInstalled = true;
            Debug.Log("[Aluminium] Installed non-block-aligned stock DDS loader repair");
        }
        catch (Exception error)
        {
            Debug.LogWarning("[Aluminium] Could not install non-block-aligned stock DDS loader repair: " + error);
        }
    }

    private static bool ReadInvalidStockDds(
        DatabaseLoaderTexture_DDS __instance, string filename, ref Texture2D __result)
    {
        try
        {
            var data = File.ReadAllBytes(filename);
            if (data.Length < 128 || ReadUInt32(data, 0) != 0x20534444)
                return true;

            var height = (int)ReadUInt32(data, 12);
            var width = (int)ReadUInt32(data, 16);
            if (width <= 0 || height <= 0 || (width % 4 == 0 && height % 4 == 0))
                return true;

            var fourCc = ReadUInt32(data, 84);
            var dxt1 = fourCc == 0x31545844;
            var dxt5 = fourCc == 0x35545844;
            if (!dxt1 && !dxt5)
                return true;

            var pixelFlags = ReadUInt32(data, 80);
            stockDdsIsNormalMap.SetValue(
                __instance, (pixelFlags & 0x00080000) != 0 || (pixelFlags & 0x80000000) != 0);
            __result = DecodeDxtTopMip(data, 128, width, height, dxt5);
            __result.name = Path.GetFileNameWithoutExtension(filename) + " (Aluminium RGBA repair)";
            Debug.Log("[Aluminium] Decoded non-block-aligned DDS as RGBA32: " +
                filename + " (" + width + "x" + height + " " + (dxt5 ? "DXT5" : "DXT1") + ")");
            return false;
        }
        catch (Exception error)
        {
            Debug.LogWarning("[Aluminium] Non-block-aligned DDS repair failed for " + filename + ": " + error);
            return true;
        }
    }

    private static Texture2D DecodeDxtTopMip(
        byte[] data, int offset, int width, int height, bool hasExplicitAlpha)
    {
        var blockSize = hasExplicitAlpha ? 16 : 8;
        var blocksWide = (width + 3) / 4;
        var blocksHigh = (height + 3) / 4;
        var required = offset + blocksWide * blocksHigh * blockSize;
        if (data.Length < required)
            throw new InvalidDataException("DDS top mip is truncated");

        var pixels = new Color32[width * height];
        for (var blockY = 0; blockY < blocksHigh; blockY++)
        {
            for (var blockX = 0; blockX < blocksWide; blockX++)
            {
                var block = offset + (blockY * blocksWide + blockX) * blockSize;
                var colorOffset = hasExplicitAlpha ? block + 8 : block;
                var color0 = ReadUInt16(data, colorOffset);
                var color1 = ReadUInt16(data, colorOffset + 2);
                var colors = new Color32[4];
                colors[0] = DecodeRgb565(color0);
                colors[1] = DecodeRgb565(color1);
                if (hasExplicitAlpha || color0 > color1)
                {
                    colors[2] = InterpolateColor(colors[0], colors[1], 2, 1, 3);
                    colors[3] = InterpolateColor(colors[0], colors[1], 1, 2, 3);
                }
                else
                {
                    colors[2] = InterpolateColor(colors[0], colors[1], 1, 1, 2);
                    colors[3] = new Color32(0, 0, 0, 0);
                }

                var colorBits = ReadUInt32(data, colorOffset + 4);
                var alpha0 = hasExplicitAlpha ? data[block] : (byte)255;
                var alpha1 = hasExplicitAlpha ? data[block + 1] : (byte)255;
                var alphas = BuildDxt5AlphaPalette(alpha0, alpha1);
                ulong alphaBits = 0;
                if (hasExplicitAlpha)
                    for (var index = 0; index < 6; index++)
                        alphaBits |= (ulong)data[block + 2 + index] << (8 * index);

                for (var y = 0; y < 4; y++)
                {
                    var pixelY = blockY * 4 + y;
                    if (pixelY >= height)
                        continue;
                    for (var x = 0; x < 4; x++)
                    {
                        var pixelX = blockX * 4 + x;
                        if (pixelX >= width)
                            continue;
                        var local = y * 4 + x;
                        var color = colors[(int)((colorBits >> (2 * local)) & 3)];
                        if (hasExplicitAlpha)
                            color.a = alphas[(int)((alphaBits >> (3 * local)) & 7)];
                        pixels[pixelY * width + pixelX] = color;
                    }
                }
            }
        }

        var texture = new Texture2D(width, height, TextureFormat.RGBA32, false);
        texture.SetPixels32(pixels);
        texture.Apply(false, true);
        return texture;
    }

    private static byte[] BuildDxt5AlphaPalette(byte alpha0, byte alpha1)
    {
        var values = new byte[8];
        values[0] = alpha0;
        values[1] = alpha1;
        if (alpha0 > alpha1)
        {
            for (var index = 1; index <= 6; index++)
                values[index + 1] = (byte)(((7 - index) * alpha0 + index * alpha1) / 7);
        }
        else
        {
            for (var index = 1; index <= 4; index++)
                values[index + 1] = (byte)(((5 - index) * alpha0 + index * alpha1) / 5);
            values[6] = 0;
            values[7] = 255;
        }
        return values;
    }

    private static Color32 DecodeRgb565(ushort value)
    {
        return new Color32(
            (byte)((((value >> 11) & 31) * 255 + 15) / 31),
            (byte)((((value >> 5) & 63) * 255 + 31) / 63),
            (byte)(((value & 31) * 255 + 15) / 31),
            255);
    }

    private static Color32 InterpolateColor(
        Color32 first, Color32 second, int firstWeight, int secondWeight, int divisor)
    {
        return new Color32(
            (byte)((first.r * firstWeight + second.r * secondWeight) / divisor),
            (byte)((first.g * firstWeight + second.g * secondWeight) / divisor),
            (byte)((first.b * firstWeight + second.b * secondWeight) / divisor),
            255);
    }

    private static ushort ReadUInt16(byte[] data, int offset)
    {
        return (ushort)(data[offset] | data[offset + 1] << 8);
    }

    private static uint ReadUInt32(byte[] data, int offset)
    {
        return (uint)(data[offset] | data[offset + 1] << 8 |
            data[offset + 2] << 16 | data[offset + 3] << 24);
    }

    private static void PreserveFlagTextureResolution()
    {
        var database = GameDatabase.Instance;
        if (database == null)
            return;
        var preserved = 0;
        foreach (var info in database.databaseTexture)
        {
            if (info == null || info.texture == null || string.IsNullOrEmpty(info.name))
                continue;
            var path = info.name.Replace('\\', '/');
            if (path.IndexOf("/Flags/", StringComparison.OrdinalIgnoreCase) < 0 &&
                !path.StartsWith("Flags/", StringComparison.OrdinalIgnoreCase))
                continue;
            info.texture.ignoreMipmapLimit = true;
            preserved++;
        }
        Debug.Log("[Aluminium] Preserved full resolution for " + preserved + " flag textures");
    }
}
