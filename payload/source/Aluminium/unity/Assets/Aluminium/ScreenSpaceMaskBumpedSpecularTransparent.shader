Shader "Metal/KSP/ScreenSpaceMaskBumpedSpecular(Transparent)"
{
    Properties
    {
        [Header(Texture Maps)]
        _MainTex("_MainTex (RGB spec(A))", 2D) = "white" {}
        _BumpMap("_BumpMap", 2D) = "bump" {}
        _Color("_Color", Color) = (1,1,1,1)
        [Header(Specularity)]
        _SpecColor("_SpecColor", Color) = (0.5,0.5,0.5,1)
        _Shininess("_Shininess", Range(0.03,1)) = 0.4
        [Header(Transparency)]
        _Opacity("_Opacity", Range(0,1)) = 1
        _Fresnel("_Fresnel", Range(0,10)) = 0
        [Header(Effects)]
        _RimFalloff("_RimFalloff", Range(0.01,5)) = 0.1
        _RimColor("_RimColor", Color) = (0,0,0,0)
        _TemperatureColor("_TemperatureColor", Color) = (0,0,0,0)
        _BurnColor("Burn Color", Color) = (1,1,1,1)
        _UnderwaterFogFactor("Underwater Fog Factor", Range(0,1)) = 0
        _MinX("MinX", Range(0,1)) = 0
        _MaxX("MaxX", Range(0,1)) = 1
        _MinY("MinY", Range(0,1)) = 0
        _MaxY("MaxY", Range(0,1)) = 1
    }

    SubShader
    {
        Tags
        {
            "Queue"="Transparent"
            "IgnoreProjector"="True"
            "RenderType"="Transparent"
        }

        Pass
        {
            ZWrite On
            ColorMask 0
        }

        ZTest LEqual
        Blend SrcAlpha OneMinusSrcAlpha

        CGPROGRAM
        #include "../PartTools/LightingKSP.cginc"
        #pragma surface surf BlinnPhongSmooth alpha:fade
        #pragma target 3.0

        half _Shininess;
        sampler2D _MainTex;
        sampler2D _BumpMap;
        float4 _Color;
        float _Opacity;
        float _Fresnel;
        float _RimFalloff;
        float4 _RimColor;
        float4 _TemperatureColor;
        float4 _BurnColor;
        float _MinX, _MaxX, _MinY, _MaxY;

        struct Input
        {
            float2 uv_MainTex;
            float2 uv_BumpMap;
            float3 viewDir;
            float4 screenPos;
        };

        void surf(Input IN, inout SurfaceOutput o)
        {
            float2 screenUV = IN.screenPos.xy / IN.screenPos.w;
            clip(screenUV.x - _MinX);
            clip(_MaxX - screenUV.x);
            clip(screenUV.y - _MinY);
            clip(_MaxY - screenUV.y);

            float4 color = tex2D(_MainTex, IN.uv_MainTex) * _BurnColor;
            float3 normal = UnpackNormalDXT5nm(tex2D(_BumpMap, IN.uv_BumpMap));
            half rim = 1.0h - saturate(dot(normalize(IN.viewDir), normal));
            float fresnel = pow(1.0h - rim, _Fresnel);
            float3 emission = _RimColor.rgb * pow(rim, _RimFalloff) * _RimColor.a;
            emission += _TemperatureColor.rgb * _TemperatureColor.a;

            o.Albedo = color.rgb * _Color.rgb;
            o.Emission = emission * _Opacity;
            o.Gloss = color.a;
            o.Specular = _Shininess;
            o.Normal = normal;
            o.Alpha = _Opacity * color.a * fresnel;
        }
        ENDCG
    }
    Fallback "Standard"
}
