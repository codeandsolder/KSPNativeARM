Shader "Metal/KSP/ScreenSpaceMaskNoAmbientHueBumped"
{
    Properties
    {
        _MainTex("MainTexture", 2D) = "white" {}
        _Color("Color", Color) = (1,1,1,1)
        _BumpMap("BumpMap", 2D) = "bump" {}
        _MinX("MinX", Range(0,1)) = 0
        _MaxX("MaxX", Range(0,1)) = 1
        _MinY("MinY", Range(0,1)) = 0
        _MaxY("MaxY", Range(0,1)) = 1
        _Multiplier("Multiplier", Range(0,10)) = 2.25
        _Cutoff("Alpha cutoff", Range(0,1)) = 0.5
    }

    SubShader
    {
        Tags { "Queue"="AlphaTest" "RenderType"="TransparentCutout" }

        CGPROGRAM
        #include "Lighting.cginc"
        #pragma surface surf ScreenSpaceMaskNoAmbientHue noforwardadd addshadow exclude_path:prepass exclude_path:deferred
        #pragma target 3.0

        sampler2D _MainTex;
        sampler2D _BumpMap;
        fixed4 _Color;
        half _MinX, _MaxX, _MinY, _MaxY;
        half _Multiplier;

        struct Input
        {
            float2 uv_MainTex;
            float2 uv_BumpMap;
            float4 screenPos;
        };

        inline fixed4 LightingScreenSpaceMaskNoAmbientHue(SurfaceOutput s, UnityGI gi)
        {
            fixed4 color = UnityLambertLight(s, gi.light);
            #ifdef UNITY_LIGHT_FUNCTION_APPLY_INDIRECT
                half ambient = dot(gi.indirect.diffuse, half3(1.0h / 3.0h, 1.0h / 3.0h, 1.0h / 3.0h));
                color.rgb += s.Albedo * ambient;
            #endif
            return color;
        }

        inline void LightingScreenSpaceMaskNoAmbientHue_GI(
            SurfaceOutput s, UnityGIInput data, inout UnityGI gi)
        {
            LightingLambert_GI(s, data, gi);
        }

        void surf(Input IN, inout SurfaceOutput o)
        {
            float2 screenUV = IN.screenPos.xy / IN.screenPos.w;
            clip(screenUV.x - _MinX);
            clip(_MaxX - screenUV.x);
            clip(screenUV.y - _MinY);
            clip(_MaxY - screenUV.y);

            o.Albedo = tex2D(_MainTex, IN.uv_MainTex).rgb * _Color.rgb * _Multiplier;
            o.Normal = UnpackNormalDXT5nm(tex2D(_BumpMap, IN.uv_BumpMap));
            o.Alpha = 1.0h;
        }
        ENDCG
    }
}
