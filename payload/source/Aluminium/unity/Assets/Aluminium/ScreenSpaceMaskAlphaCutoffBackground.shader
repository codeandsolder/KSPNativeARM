Shader "Metal/KSP/ScreenSpaceMaskAlphaCutoffBackground"
{
    Properties
    {
        _Color("Main Color", Color) = (1,1,1,1)
        _MainTex("Base (RGB) Trans (A)", 2D) = "white" {}
        _BackColor("Back Color", Color) = (1,1,1,1)
        _BackTex("Base (RGB) Trans (A)", 2D) = "white" {}
        _Cutoff("Alpha cutoff", Range(0,1)) = 0.5
        _RimFalloff("_RimFalloff", Range(0.01,5)) = 0.1
        _RimColor("_RimColor", Color) = (0,0,0,0)
        _TemperatureColor("_TemperatureColor", Color) = (0,0,0,0)
        _BurnColor("Burn Color", Color) = (1,1,1,1)
        _MinX("MinX", Range(0,1)) = 0
        _MaxX("MaxX", Range(0,1)) = 1
        _MinY("MinY", Range(0,1)) = 0
        _MaxY("MaxY", Range(0,1)) = 1
    }

    SubShader
    {
        LOD 300
        Tags { "Queue"="AlphaTest+50" "RenderType"="Transparent" }
        Cull Off

        CGPROGRAM
        #pragma surface surfBackground Lambert noshadow
        #pragma target 3.0

        sampler2D _BackTex;
        float4 _BackColor;
        float _RimFalloff;
        float4 _RimColor;
        float4 _TemperatureColor;
        float _MinX, _MaxX, _MinY, _MaxY;

        struct Input
        {
            float2 uv_BackTex;
            float3 viewDir;
            float4 screenPos;
            float facing : VFACE;
        };

        void surfBackground(Input IN, inout SurfaceOutput o)
        {
            float2 screenUV = IN.screenPos.xy / IN.screenPos.w;
            clip(screenUV.x - _MinX);
            clip(_MaxX - screenUV.x);
            clip(screenUV.y - _MinY);
            clip(_MaxY - screenUV.y);
            clip(_BackColor.a - 0.1h);

            float4 color = tex2D(_BackTex, IN.uv_BackTex);
            half rim = 1.0h - saturate(dot(normalize(IN.viewDir), o.Normal));
            float3 emission = _RimColor.rgb * pow(rim, _RimFalloff) * _RimColor.a;
            emission += _TemperatureColor.rgb * _TemperatureColor.a;

            o.Albedo = color.rgb;
            o.Emission = emission;
            o.Alpha = _BackColor.a;
            if (IN.facing < 0.5h)
                o.Normal.z *= -1.0h;
        }
        ENDCG

        CGPROGRAM
        #pragma surface surfFlag Lambert
        #pragma target 3.0

        sampler2D _MainTex;
        float _RimFalloff;
        float4 _RimColor;
        float4 _TemperatureColor;
        float _MinX, _MaxX, _MinY, _MaxY;

        struct Input
        {
            float2 uv_MainTex;
            float3 viewDir;
            float4 screenPos;
            float facing : VFACE;
        };

        void surfFlag(Input IN, inout SurfaceOutput o)
        {
            float2 screenUV = IN.screenPos.xy / IN.screenPos.w;
            clip(screenUV.x - _MinX);
            clip(_MaxX - screenUV.x);
            clip(screenUV.y - _MinY);
            clip(_MaxY - screenUV.y);

            float4 color = tex2D(_MainTex, IN.uv_MainTex);
            clip(color.a - 0.5h);
            half rim = 1.0h - saturate(dot(normalize(IN.viewDir), o.Normal));
            float3 emission = _RimColor.rgb * pow(rim, _RimFalloff) * _RimColor.a;
            emission += _TemperatureColor.rgb * _TemperatureColor.a;

            o.Albedo = color.rgb;
            o.Emission = emission;
            o.Alpha = color.a;
            if (IN.facing < 0.5h)
                o.Normal.z *= -1.0h;
        }
        ENDCG
    }
}
