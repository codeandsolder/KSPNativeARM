// Source-derived from Conformal Decals' DecalBack.shader (Apache-2.0).
Shader "Metal/ConformalDecals/Decal Back"
{
    Properties
    {
        _MainTex("Main Tex (RGB spec(A))", 2D) = "gray" {}
        _BumpMap("Normal Map", 2D) = "bump" {}
        _Color ("Color", Color) = (1,1,1,1)
        _RowOffset("Row Offset", Range(0,1)) = 0.5
        _SpecColor ("_SpecColor", Color) = (0.5,0.5,0.5,1)
        _Shininess ("Shininess", Range(0.03,10)) = 0.4
        [PerRendererData]_Opacity("_Opacity", Range(0,1)) = 1
        [PerRendererData]_RimFalloff("_RimFalloff", Range(0.01,5)) = 0.1
        [PerRendererData]_RimColor("_RimColor", Color) = (0,0,0,0)
        [PerRendererData]_UnderwaterFogFactor ("Underwater Fog Factor", Range(0,1)) = 0
    }
    SubShader
    {
        Tags { "RenderType"="Opaque" }
        ZWrite On ZTest LEqual
        CGPROGRAM
        #pragma target 3.0
        #pragma surface surf BlinnPhong
        sampler2D _MainTex,_BumpMap; fixed4 _Color,_RimColor; half _RowOffset,_Shininess; float _Opacity,_RimFalloff;
        struct Input { float2 uv_MainTex; float2 uv_BumpMap; float3 viewDir; };
        void surf(Input i,inout SurfaceOutput o)
        {
            float2 uv=float2(i.uv_MainTex.x-i.uv_MainTex.y,(i.uv_MainTex.x+i.uv_MainTex.y)*2); uv.x+=floor(uv.y)*_RowOffset;
            fixed4 c=_Color*tex2D(_MainTex,uv); o.Albedo=c.rgb; o.Gloss=c.a; o.Specular=_Shininess; o.Normal=UnpackNormal(tex2D(_BumpMap,i.uv_BumpMap));
            float rim=pow(1-saturate(dot(normalize(i.viewDir),o.Normal)),_RimFalloff); o.Emission=_RimColor.rgb*_RimColor.a*rim*_Opacity; o.Alpha=_Opacity;
        }
        ENDCG
    }
}
