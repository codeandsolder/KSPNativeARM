Shader "Metal/KSP/EditorGizmos (Emissive)"
{
    Properties
    {
        _Color ("Main Color", Color) = (1,1,1,1)
        _SpecColor ("Specular Color", Color) = (0.5,0.5,0.5,1)
        _Shininess ("Shininess", Range(0.03,1)) = 0.078125
        _MainTex ("Base (RGB) Gloss (A)", 2D) = "white" {}
        _BumpMap ("Normalmap", 2D) = "bump" {}
        _Opacity ("Opacity", Range(0,1)) = 1
        _RimColor ("Rim Color", Color) = (0.26,0.19,0.16,0)
        _RimPower ("Rim Power", Range(0.5,8)) = 3
        _Fill ("Self-Illumination", Range(0,1)) = 0.1
    }
    SubShader
    {
        Tags { "Queue"="Transparent" "RenderType"="Transparent" "IgnoreProjector"="True" }
        Blend SrcAlpha OneMinusSrcAlpha
        ZWrite Off
        CGPROGRAM
        #include "../PartTools/LightingKSP.cginc"
        #pragma surface surf BlinnPhongSmooth alpha:fade keepalpha
        #pragma target 3.0

        sampler2D _MainTex, _BumpMap;
        fixed4 _Color, _SpecColor, _RimColor;
        half _Shininess, _Opacity, _RimPower, _Fill;

        struct Input { float2 uv_MainTex; float2 uv_BumpMap; float3 viewDir; };

        void surf(Input IN, inout SurfaceOutput o)
        {
            fixed4 baseColor = tex2D(_MainTex, IN.uv_MainTex) * _Color;
            o.Albedo = baseColor.rgb;
            o.Gloss = baseColor.a;
            o.Specular = _Shininess;
            o.Normal = UnpackNormal(tex2D(_BumpMap, IN.uv_BumpMap));
            half rim = pow(1.0 - saturate(dot(normalize(IN.viewDir), o.Normal)), _RimPower);
            o.Emission = baseColor.rgb * _Fill + _RimColor.rgb * rim * _RimColor.a;
            o.Alpha = baseColor.a * _Opacity;
        }
        ENDCG
    }
    Fallback "Specular"
}
