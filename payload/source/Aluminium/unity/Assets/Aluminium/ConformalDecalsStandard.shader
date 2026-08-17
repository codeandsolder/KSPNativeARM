// Source-derived from Conformal Decals' Standard.decalshader (Apache-2.0).
Shader "Metal/ConformalDecals/Decal/Standard"
{
    Properties
    {
        _Decal("Decal Texture", 2D) = "gray" {}
        [Toggle(DECAL_SDF_ALPHA)] _Decal_SDF_Alpha ("SDF in Alpha", int) = 0
        [Toggle(DECAL_BASE_NORMAL)] _BaseNormal ("Use Base Normal", int) = 0
        [Toggle(DECAL_BUMPMAP)] _Decal_BumpMap ("Has BumpMap", int) = 0
        _BumpMap("Bump Map", 2D) = "bump" {}
        _EdgeWearStrength("Edge Wear Strength", Range(0,500)) = 100
        _EdgeWearOffset("Edge Wear Offset", Range(0,1)) = 0.1
        [Toggle(DECAL_SPECMAP)] _Decal_SpecMap ("Has SpecMap", int) = 0
        _SpecMap("Specular Map", 2D) = "black" {}
        _SpecColor ("_SpecColor", Color) = (0.25,0.25,0.25,1)
        _Shininess ("Shininess", Range (0.03,10)) = 0.3
        [Toggle(DECAL_EMISSIVE)] _Decal_Emissive ("Has Emissive", int) = 0
        _Emissive("_Emissive", 2D) = "black" {}
        _EmissiveColor("_EmissiveColor", Color) = (0,0,0,1)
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
            #pragma multi_compile_local __ DECAL_BUMPMAP
            #pragma multi_compile_local __ DECAL_SPECMAP
            #pragma multi_compile_local __ DECAL_EMISSIVE
            #include "UnityCG.cginc"
            #include "Lighting.cginc"
            #include "ConformalDecalsCommon.cginc"
            sampler2D _Decal,_BumpMap,_SpecMap,_Emissive; float4 _Decal_ST,_SpecMap_ST,_Emissive_ST,_Color,_EmissiveColor,_RimColor;
            float4x4 _ProjectionMatrix; float _DecalOpacity,_Opacity,_Shininess,_RimFalloff;
            struct appdata { float4 vertex:POSITION; float3 normal:NORMAL; };
            struct v2f { float4 pos:SV_POSITION; float3 projected:TEXCOORD0; float3 normal:TEXCOORD1; float3 view:TEXCOORD2; };
            v2f vert(appdata v) { v2f o; float3 world=mul(unity_ObjectToWorld,v.vertex).xyz; o.pos=UnityObjectToClipPos(v.vertex); o.projected=mul(_ProjectionMatrix,v.vertex).xyz; o.normal=UnityObjectToWorldNormal(v.normal); o.view=normalize(_WorldSpaceCameraPos-world); return o; }
            fixed4 frag(v2f i):SV_Target
            {
                float alpha=CD_BoundsAlpha(i.projected); float2 uv=TRANSFORM_TEX(i.projected.xy,_Decal); fixed4 decal=tex2D(_Decal,uv)*_Color; alpha*=decal.a*_DecalOpacity*_Opacity;
                #ifdef DECAL_BUMPMAP
                i.normal=normalize(i.normal+UnpackNormal(tex2D(_BumpMap,uv))*0.35);
                #endif
                fixed3 light=ShadeSH9(float4(normalize(i.normal),1))+_LightColor0.rgb*saturate(dot(normalize(i.normal),_WorldSpaceLightPos0.xyz));
                fixed3 color=decal.rgb*light;
                #ifdef DECAL_SPECMAP
                color+=tex2D(_SpecMap,TRANSFORM_TEX(i.projected.xy,_SpecMap)).rgb*_SpecColor.rgb*_Shininess;
                #endif
                #ifdef DECAL_EMISSIVE
                color+=tex2D(_Emissive,TRANSFORM_TEX(i.projected.xy,_Emissive)).rgb*_EmissiveColor.rgb*_EmissiveColor.a;
                #endif
                float rim=pow(1-saturate(dot(i.view,normalize(i.normal))),_RimFalloff); color+=_RimColor.rgb*_RimColor.a*rim;
                return fixed4(color,alpha);
            }
            ENDCG
        }
    }
}
