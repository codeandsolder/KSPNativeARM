using System;
using System.Collections.Generic;

// Stock KSP 1.12.5 veteran crew thumbnails, embedded so Aluminium can
// reconstruct the Unity 2021-incompatible 33x54 BC textures as RGBA32.
// Male PNG SHA-256: 1b2b1c945d77e266a7a4aeb02805134cef5ced733261a1283e4a974656acc51d
// Female PNG SHA-256: a922c1089ef63545ff11ada09839a2711cfc1efe7e3e2dbddcdd53ff2efbde17
internal static class StockKerbalIconData
{
    public const string MaleVeteran =
        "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" +
        "tRnGQ81nbAAAAABJRU5ErkJggg==";

    public const string FemaleVeteran =
        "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" +
        "BRgC+gAez/8BUcHxteLzEgMAAAAASUVORK5CYII=";

    private static readonly Dictionary<string, string> Payloads =
        new Dictionary<string, string>(StringComparer.Ordinal)
        {
            { "kerbalicon_suit_orange", MaleVeteran },
            { "kerbalicon_suit_orange_female", FemaleVeteran }
        };

    public static bool TryGet(string textureName, out string encoded)
    {
        return Payloads.TryGetValue(textureName, out encoded);
    }
}
