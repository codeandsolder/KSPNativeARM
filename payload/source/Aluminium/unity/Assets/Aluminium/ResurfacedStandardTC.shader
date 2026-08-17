// Derived from Tantares/Resurfaced StandardTC.shader.  This is the material
// path used by ReStockPBR and ReStockPlusPBR's Technicolor recolouring patches.
Shader "Metal/Resurfaced/Standard (TC)"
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
        _TeamColorMap ("Team Color", 2D) = "black" {}
        _TC1Color ("TC 1", Color) = (0,0,0,0)
        _TC1Metalness ("TC 1 Metal", Range(0,1)) = 1.0
        _TC1Smoothness ("TC 1 Smooth", Range(0,1)) = 1.0
        _TC1MetalBlend ("TC 1 Metal Blend", Range(0,1)) = 0.0
        _TC1SmoothBlend ("TC 1 Smooth Blend", Range(0,1)) = 0.0
        _TC2Color ("TC 2", Color) = (0,0,0,0)
        _TC2Metalness ("TC 2 Metal", Range(0,1)) = 1.0
        _TC2Smoothness ("TC 2 Smooth", Range(0,1)) = 1.0
        _TC2MetalBlend ("TC 2 Metal Blend", Range(0,1)) = 0.0
        _TC2SmoothBlend ("TC 2 Smooth Blend", Range(0,1)) = 0.0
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
        sampler2D _MainTex, _MetalMap, _BumpMap, _Emissive, _TeamColorMap;
        half _Smoothness, _MetalAlbedoMultiplier, _Metalness;
        fixed4 _Color, _EmissiveColor, _RimColor, _TemperatureColor;
        fixed4 _TC1Color, _TC2Color;
        half _TC1Metalness, _TC1Smoothness, _TC1MetalBlend, _TC1SmoothBlend;
        half _TC2Metalness, _TC2Smoothness, _TC2MetalBlend, _TC2SmoothBlend;
        struct Input
        {
            float2 uv_MainTex;
            float2 uv_Emissive;
            float2 uv_BumpMap;
            half4 color : COLOR;
            float3 viewDir;
        };
        fixed3 Overlay(fixed3 baseColor, fixed3 tint)
        {
            half threshold = step((baseColor.r + baseColor.g + baseColor.b) / 3.0, 0.5);
            fixed3 multiply = 2.0 * baseColor * tint;
            fixed3 screen = 1.0 - 2.0 * (1.0 - baseColor) * (1.0 - tint);
            return lerp(multiply, screen, threshold);
        }
        void surf(Input input, inout SurfaceOutputStandard output)
        {
            fixed4 albedo = tex2D(_MainTex, input.uv_MainTex) * _Color;
            fixed4 metal = tex2D(_MetalMap, input.uv_MainTex);
            fixed4 team = tex2D(_TeamColorMap, input.uv_MainTex);
            fixed3 colored = lerp(albedo.rgb, _MetalAlbedoMultiplier * albedo.rgb, metal.r) * input.color.rgb;
            output.Albedo = lerp(colored, Overlay(colored, _TC1Color.rgb), team.r * _TC1Color.a);
            output.Albedo = lerp(output.Albedo, Overlay(colored, _TC2Color.rgb), team.g * _TC2Color.a);
            output.Metallic = lerp(metal.r * _Metalness, lerp(metal.r * _TC1Metalness, team.a * _TC1Metalness, _TC1MetalBlend), team.r * _TC1Color.a);
            output.Metallic = lerp(output.Metallic, lerp(metal.r * _TC2Metalness, team.a * _TC2Metalness, _TC2MetalBlend), team.g * _TC2Color.a);
            output.Smoothness = lerp(albedo.a * _Smoothness, lerp(albedo.a * _TC1Smoothness, team.b * _TC1Smoothness, _TC1SmoothBlend), team.r * _TC1Color.a);
            output.Smoothness = lerp(output.Smoothness, lerp(albedo.a * _TC2Smoothness, team.b * _TC2Smoothness, _TC2SmoothBlend), team.g * _TC2Color.a);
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
