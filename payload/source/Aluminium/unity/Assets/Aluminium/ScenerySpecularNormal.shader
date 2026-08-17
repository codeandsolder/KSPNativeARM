Shader "Metal/KSP/Scenery/Specular Normal"
{
    Properties
    {
        _MainTex ("_MainTex (RGB spec(A))", 2D) = "gray" {}
        _Normal ("Normal Map", 2D) = "gray" {}
        _Color ("Main Color", Color) = (1,1,1,1)
        _SpecularColor ("Specular Color", Color) = (0.5,0.5,0.5,1)
        _Opacity ("_Opacity", Range(0,1)) = 1
        _RimFalloff ("_RimFalloff", Range(0.01,5)) = 0.1
        _RimColor ("_RimColor", Color) = (0,0,0,0)
        _UnderwaterFogFactor ("Underwater Fog Factor", Range(0,1)) = 0
    }
    SubShader
    {
        Tags { "RenderType"="Opaque" }
        CGPROGRAM
        #pragma target 3.0
        #pragma surface surf StandardSpecular fullforwardshadows addshadow
        #include "SceneryCore.cginc"
        sampler2D _MainTex, _Normal;
        fixed4 _Color, _SpecularColor, _RimColor;
        float _Opacity, _RimFalloff, _UnderwaterFogFactor;
        struct Input { float2 uv_MainTex; float3 worldPos; float3 viewDir; };
        void surf(Input IN, inout SurfaceOutputStandardSpecular o)
        {
            fixed4 sample=tex2D(_MainTex,IN.uv_MainTex); o.Normal=UnpackNormal(tex2D(_Normal,IN.uv_MainTex));
            fixed3 source=sample.rgb*_Color.rgb,baseColor; float alpha;
            KSPSceneryUnderwater(IN.worldPos,_UnderwaterFogFactor,_Opacity,source,baseColor,alpha);
            o.Albedo=baseColor; o.Specular=_SpecularColor.rgb; o.Smoothness=sample.a*_Color.a; o.Alpha=alpha;
            o.Emission=KSPSceneryRim(dot(normalize(IN.viewDir),o.Normal),_RimFalloff,_RimColor)*alpha;
        }
        ENDCG
    }
    Fallback "Diffuse"
}
