Shader "Metal/KSP/ScreenSpaceMaskSpecular"
{
    Properties
    {
        _MainTex("MainTexture", 2D) = "white" {}
        _Color("Color", Color) = (1,1,1,1)
        _BumpMap("BumpMap", 2D) = "bump" {}
        [Header(Specularity)]
        _SpecMap("Specular Map", 2D) = "white" {}
        _SpecTint("Specular Tint", Range(0,0.1)) = 0.05
        _Shininess("Shininess", Range(0.03,1)) = 0.4
        [Header(Effects)]
        _Opacity("_Opacity", Range(0,1)) = 1
        _RimFalloff("_RimFalloff", Range(0.01,5)) = 0.1
        _RimColor("_RimColor", Color) = (0,0,0,0)
        _TemperatureColor("_TemperatureColor", Color) = (0,0,0,0)
        _BurnColor("Burn Color", Color) = (1,1,1,1)
        _UnderwaterFogFactor("Underwater Fog Factor", Range(0,1)) = 0
        _MinX("MinX", Range(0,1)) = 0
        _MaxX("MaxX", Range(0,1)) = 1
        _MinY("MinY", Range(0,1)) = 0
        _MaxY("MaxY", Range(0,1)) = 1
        _SpecularAmbientBoostEmissive("Specular Boost", Range(0,1)) = 0.3
        _Cutoff("Alpha cutoff", Range(0,1)) = 0.5
    }

    SubShader
    {
        Tags { "RenderType"="Opaque" }

        CGPROGRAM
        #include "../PartTools/LightingKSP.cginc"
        #pragma surface surf StandardSpecular keepalpha
        #pragma target 3.0

        sampler2D _MainTex;
        sampler2D _BumpMap;
        sampler2D _SpecMap;
        half _SpecTint;
        half _Shininess;
        float _Opacity;
        float _RimFalloff;
        float4 _RimColor;
        float4 _TemperatureColor;
        float4 _BurnColor;
        float _SpecularAmbientBoostEmissive;
        float _MinX, _MaxX, _MinY, _MaxY;

        struct Input
        {
            float2 uv_MainTex;
            float2 uv_BumpMap;
            float2 uv_SpecMap;
            float3 viewDir;
            float4 screenPos;
            float4 color : COLOR;
        };

        void surf(Input IN, inout SurfaceOutputStandardSpecular o)
        {
            float2 screenUV = IN.screenPos.xy / IN.screenPos.w;
            clip(screenUV.x - _MinX);
            clip(_MaxX - screenUV.x);
            clip(screenUV.y - _MinY);
            clip(_MaxY - screenUV.y);

            float4 color = tex2D(_MainTex, IN.uv_MainTex) * _BurnColor * IN.color;
            float3 normal = UnpackNormalDXT5nm(tex2D(_BumpMap, IN.uv_BumpMap));
            float3 specularMap = tex2D(_SpecMap, IN.uv_SpecMap).rgb;
            half rim = 1.0h - saturate(dot(normalize(IN.viewDir), normal));
            float3 emission = _RimColor.rgb * pow(rim, _RimFalloff) * _RimColor.a;
            emission += _TemperatureColor.rgb * _TemperatureColor.a;
            emission += specularMap * _SpecTint;
            emission += color.rgb * _SpecularAmbientBoostEmissive;

            o.Albedo = color.rgb;
            o.Emission = emission * _Opacity;
            o.Smoothness = _Shininess;
            o.Specular = specularMap;
            o.Normal = normal;
            o.Alpha = _Opacity;
        }
        ENDCG
    }
    Fallback "Standard"
}
