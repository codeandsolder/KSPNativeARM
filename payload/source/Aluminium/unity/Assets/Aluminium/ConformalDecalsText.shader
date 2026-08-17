// Source-derived from Conformal Decals' TextDecal.decalshader (Apache-2.0).
Shader "Metal/ConformalDecals/Decal/Text"
{
    Properties
    {
        [Toggle(DECAL_FILL)] _Fill ("Fill", int) = 0
        _Decal("Decal Texture", 2D) = "gray" {}
        _DecalColor("Decal Color", Color) = (1,1,1,1)
        _Weight("Text Weight", Range(0,1)) = 0
        [Toggle(DECAL_OUTLINE)] _Outline ("Outline", int) = 0
        _OutlineColor("Outline Color", Color) = (0,0,0,1)
        _OutlineWidth("Outline Width", Range(0,1)) = 0.1
        [Toggle(DECAL_BASE_NORMAL)] _BaseNormal ("Use Base Normal", int) = 0
        _BumpMap("Bump Map", 2D) = "bump" {}
        _EdgeWearStrength("Edge Wear Strength", Range(0,500)) = 100
        _EdgeWearOffset("Edge Wear Offset", Range(0,1)) = 0.1
        [Toggle(DECAL_SPECMAP)] _Decal_SpecMap ("Has SpecMap", int) = 0
        _SpecMap("Specular Map", 2D) = "black" {}
        _SpecColor ("_SpecColor", Color) = (0.25,0.25,0.25,1)
        _Shininess ("Shininess", Range(0.03,10)) = 0.3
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
            Tags { "LightMode"="ForwardBase" }
            ZWrite [_ZWrite] ZTest LEqual Blend SrcAlpha OneMinusSrcAlpha
            CGPROGRAM
            #pragma target 3.0
            #pragma vertex vert
            #pragma fragment frag
            #pragma multi_compile_local __ DECAL_FILL
            #pragma multi_compile_local __ DECAL_OUTLINE
            #include "UnityCG.cginc"
            #include "Lighting.cginc"
            #include "ConformalDecalsCommon.cginc"
            sampler2D _Decal; float4 _Decal_ST,_DecalColor,_OutlineColor,_Color,_RimColor; float4x4 _ProjectionMatrix; float _OutlineWidth,_Weight,_Cutoff,_DecalOpacity,_Opacity,_RimFalloff;
            struct appdata { float4 vertex:POSITION; float3 normal:NORMAL; };
            struct v2f { float4 pos:SV_POSITION; float3 projected:TEXCOORD0; float3 normal:TEXCOORD1; float3 view:TEXCOORD2; };
            v2f vert(appdata v) { v2f o; float3 world=mul(unity_ObjectToWorld,v.vertex).xyz; o.pos=UnityObjectToClipPos(v.vertex); o.projected=mul(_ProjectionMatrix,v.vertex).xyz; o.normal=UnityObjectToWorldNormal(v.normal); o.view=normalize(_WorldSpaceCameraPos-world); return o; }
            fixed4 frag(v2f i):SV_Target
            {
                float2 uv=TRANSFORM_TEX(i.projected.xy,_Decal); float sdf=tex2D(_Decal,uv).r-_Cutoff; fixed4 color=_DecalColor*_Color;
                #ifdef DECAL_OUTLINE
                float outline=smoothstep(-_OutlineWidth,0,sdf);
                #ifdef DECAL_FILL
                color=lerp(_OutlineColor,color,outline);
                #else
                sdf=abs(sdf)-_OutlineWidth*0.5; color=_OutlineColor;
                #endif
                #endif
                float alpha=CD_BoundsAlpha(i.projected)*smoothstep(-fwidth(sdf),fwidth(sdf),sdf)*_DecalOpacity*_Opacity;
                fixed3 light=ShadeSH9(float4(normalize(i.normal),1))+_LightColor0.rgb*saturate(dot(normalize(i.normal),_WorldSpaceLightPos0.xyz));
                float rim=pow(1-saturate(dot(i.view,normalize(i.normal))),_RimFalloff);
                return fixed4(color.rgb*light+_RimColor.rgb*_RimColor.a*rim,alpha*color.a);
            }
            ENDCG
        }
    }
}
