// Resurfaced's backlit material with its serialised contrast/backlight maps.
Shader "Metal/Resurfaced/Standard (Backlit)"
{
    Properties
    {
        _Color ("Color", Color) = (1,1,1,1)
        _MainTex ("Albedo (RGB)", 2D) = "white" {}
        _Smoothness ("Smoothness", Range(0,1)) = 1.0
        _MetalAlbedoMultiplier ("Metal Albedo Multiplier", Range(0,1.5)) = 1.0
        _MetalMap ("Metal", 2D) = "white" {}
        _Metalness ("Metalness", Range(0,1)) = 1.0
        _Contrast ("Contrast", Range(0,2)) = 1.0
        _BumpMap ("Bumpmap", 2D) = "normal" {}
        _Emissive ("Emission", 2D) = "black" {}
        _EmissiveColor ("Emission Color", Color) = (0,0,0,0)
        _BacklightMap ("Backlight", 2D) = "black" {}
        _BacklightPower ("Backlight Power", Range(0.01,8)) = 1.0
        _RimColor ("Rim Color", Color) = (0,0,0,0)
        _TemperatureColor ("Temperature Color", Color) = (0,0,0,0)
    }
    SubShader
    {
        Tags { "RenderType"="Opaque" }
        LOD 200
        Stencil { Ref 1 Comp Always Pass Replace }
        CGPROGRAM
        #pragma surface surf Standard fullforwardshadows
        #pragma target 3.0
        sampler2D _MainTex, _MetalMap, _BumpMap, _Emissive, _BacklightMap;
        half _Smoothness, _MetalAlbedoMultiplier, _Metalness, _Contrast, _BacklightPower;
        fixed4 _Color, _EmissiveColor, _RimColor, _TemperatureColor;
        struct Input { float2 uv_MainTex; float2 uv_BumpMap; float2 uv_Emissive; float2 uv_BacklightMap; half4 color : COLOR; float3 viewDir; float3 worldNormal; };
        void surf(Input input, inout SurfaceOutputStandard output)
        {
            fixed4 albedo = tex2D(_MainTex, input.uv_MainTex) * _Color;
            fixed4 metal = tex2D(_MetalMap, input.uv_MainTex);
            fixed luminance = Luminance(albedo.rgb);
            fixed ramped = ((luminance - 0.1) * (0.25 - 0.1 * luminance)) / 0.16;
            output.Albedo = lerp(albedo.rgb, _MetalAlbedoMultiplier * albedo.rgb, metal.r) * input.color.rgb;
            fixed isScaled = step(output.Albedo, 0.25) * (1.0 - metal.r);
            output.Albedo *= isScaled * max(0, ramped) / max(1e-3, luminance) + (1 - isScaled);
            output.Albedo = saturate((output.Albedo - 0.5) * _Contrast + 0.5);
            output.Metallic = metal.r * _Metalness;
            output.Smoothness = albedo.a * _Smoothness;
            output.Normal = UnpackNormalDXT5nm(tex2D(_BumpMap, input.uv_BumpMap));
            half rim = 1.0 - saturate(dot(normalize(input.viewDir), output.Normal));
            half backlight = pow(saturate(-dot(normalize(input.worldNormal), normalize(_WorldSpaceLightPos0.xyz))), _BacklightPower);
            output.Emission = tex2D(_Emissive, input.uv_Emissive).rgb * _EmissiveColor.rgb * _EmissiveColor.a
                + tex2D(_BacklightMap, input.uv_BacklightMap).rgb * backlight
                + _RimColor.rgb * rim * 0.5 * _RimColor.a + _TemperatureColor.rgb * _TemperatureColor.a;
            output.Alpha = albedo.a;
        }
        ENDCG
    }
    Fallback "Diffuse"
}
