// Derived from Tantares/Resurfaced Standard.shader.  The stock Standard surface
// lighting is deliberate: Deferred's custom lighting remains a separate mod port.
Shader "Metal/Resurfaced/Standard"
{
    Properties
    {
        _Color ("Color", Color) = (1,1,1,1)
        _MainTex ("Albedo (RGB)", 2D) = "white" {}
        _Smoothness ("Smoothness", Range(0,1)) = 1.0
        _MetalAlbedoMultiplier ("Metal Albedo Multiplier", Range(0,1.5)) = 1.0
        _MetalMap ("Metal", 2D) = "white" {}
        _Metalness ("Metalness", Range(0,1)) = 1.0
        _BumpMap ("Bumpmap", 2D) = "normal" {}
        _Emissive ("Emission", 2D) = "black" {}
        _EmissiveColor ("Emission Color", Color) = (0,0,0,0)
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
        sampler2D _MainTex, _MetalMap, _BumpMap, _Emissive;
        half _Smoothness, _MetalAlbedoMultiplier, _Metalness;
        fixed4 _Color, _EmissiveColor, _RimColor, _TemperatureColor;
        struct Input
        {
            float2 uv_MainTex;
            float2 uv_Emissive;
            float2 uv_BumpMap;
            half4 color : COLOR;
            float3 viewDir;
        };
        void surf(Input input, inout SurfaceOutputStandard output)
        {
            fixed4 albedo = tex2D(_MainTex, input.uv_MainTex) * _Color;
            fixed4 metal = tex2D(_MetalMap, input.uv_MainTex);
            fixed luminance = Luminance(albedo.rgb);
            fixed ramped = ((luminance - 0.1) * (0.25 - 0.1 * luminance)) / 0.16;
            output.Albedo = lerp(albedo.rgb, _MetalAlbedoMultiplier * albedo.rgb, metal.r) * input.color.rgb;
            fixed isScaled = step(output.Albedo, 0.25) * (1.0 - metal.r);
            output.Albedo *= isScaled * max(0, ramped) / max(1e-3, luminance) + (1 - isScaled);
            output.Metallic = metal.r * _Metalness;
            output.Smoothness = albedo.a * _Smoothness;
            output.Normal = UnpackNormalDXT5nm(tex2D(_BumpMap, input.uv_BumpMap));
            half rim = 1.0 - saturate(dot(normalize(input.viewDir), output.Normal));
            output.Emission = tex2D(_Emissive, input.uv_Emissive).rgb * _EmissiveColor.rgb * _EmissiveColor.a
                + _RimColor.rgb * rim * 0.5 * _RimColor.a
                + _TemperatureColor.rgb * _TemperatureColor.a;
            output.Alpha = albedo.a;
        }
        ENDCG
    }
    Fallback "Diffuse"
}
