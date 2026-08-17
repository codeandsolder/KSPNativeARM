// Source-derived fallback for Conformal Decals' DecalBase.shader (Apache-2.0).
Shader "Metal/ConformalDecals/Decal/Base"
{
    Properties
    {
        _Cutoff ("Alpha cutoff", Range(0,1)) = 0.5
        _DecalOpacity("Opacity", Range(0,1)) = 1
        _Background("Background Color", Color) = (0.9,0.9,0.9,0.7)
        [Enum(UnityEngine.Rendering.CullMode)] _Cull ("Cull", int) = 2
        [Toggle] _ZWrite ("ZWrite", Float) = 1
        [Toggle(DECAL_PREVIEW)] _Preview ("Preview", int) = 0
        [PerRendererData]_Opacity("_Opacity", Range(0,1)) = 1
        [PerRendererData]_Color("_Color", Color) = (1,1,1,1)
        [PerRendererData]_RimFalloff("_RimFalloff", Range(0.01,5)) = 0.1
        [PerRendererData]_RimColor("_RimColor", Color) = (0,0,0,0)
        [PerRendererData]_UnderwaterFogFactor ("Underwater Fog Factor", Range(0,1)) = 0
    }
    SubShader
    {
        Tags { "Queue"="Geometry+100" "IgnoreProjector"="true" "DisableBatching"="true" }
        Cull [_Cull]
        Pass
        {
            ZWrite [_ZWrite] ZTest LEqual Blend SrcAlpha OneMinusSrcAlpha
            CGPROGRAM
            #pragma target 3.0
            #pragma vertex vert
            #pragma fragment frag
            #include "UnityCG.cginc"
            #include "ConformalDecalsCommon.cginc"
            float4x4 _ProjectionMatrix; float4 _Background,_Color; float _DecalOpacity,_Opacity;
            struct appdata { float4 vertex:POSITION; };
            struct v2f { float4 pos:SV_POSITION; float3 projected:TEXCOORD0; };
            v2f vert(appdata v) { v2f o; o.pos=UnityObjectToClipPos(v.vertex); o.projected=mul(_ProjectionMatrix,v.vertex).xyz; return o; }
            fixed4 frag(v2f i):SV_Target { fixed4 c=_Background*_Color; c.a*=CD_BoundsAlpha(i.projected)*_DecalOpacity*_Opacity; return c; }
            ENDCG
        }
    }
}
