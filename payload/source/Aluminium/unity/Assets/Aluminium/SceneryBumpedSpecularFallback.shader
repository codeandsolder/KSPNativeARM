Shader "Metal/KSP/Scenery/Bumped Specular"
{
    Properties
    {
        _MainTex ("_MainTex (RGB spec(A))", 2D) = "gray" {}
        _BumpMap ("_BumpMap", 2D) = "bump" {}
        _Color ("Main Color", Color) = (1,1,1,1)
        _SpecColor ("Specular Color", Color) = (0.5,0.5,0.5,1)
        _Shininess ("Shininess", Range(0.03,1)) = 0.4
        _Opacity ("_Opacity", Range(0,1)) = 1
        _RimFalloff ("_RimFalloff", Range(0.01,5)) = 0.1
        _RimColor ("_RimColor", Color) = (0,0,0,0)
        _UnderwaterFogFactor ("Underwater Fog Factor", Range(0,1)) = 0
    }
    SubShader { Tags { "RenderType"="Opaque" } Pass { Tags { "LightMode"="ForwardBase" }
        CGPROGRAM
        #pragma target 3.0
        #pragma vertex vert
        #pragma fragment frag
        #pragma multi_compile_fwdbase
        #pragma multi_compile_fog
        #include "SceneryCore.cginc"
        sampler2D _MainTex,_BumpMap; float4 _MainTex_ST,_BumpMap_ST; fixed4 _Color,_RimColor; float _Shininess,_Opacity,_RimFalloff,_UnderwaterFogFactor;
        struct appdata { float4 vertex:POSITION; float3 normal:NORMAL; float4 tangent:TANGENT; float2 uv:TEXCOORD0; float2 uv1:TEXCOORD1; };
        struct v2f { float4 pos:SV_POSITION; float2 uv:TEXCOORD0; float2 bumpUV:TEXCOORD1; float2 lightmapUV:TEXCOORD2; float3 worldPos:TEXCOORD3; float3 normal:TEXCOORD4; float3 tangent:TEXCOORD5; float3 bitangent:TEXCOORD6; UNITY_FOG_COORDS(7) };
        v2f vert(appdata v) { v2f o; o.pos=UnityObjectToClipPos(v.vertex); o.uv=TRANSFORM_TEX(v.uv,_MainTex); o.bumpUV=TRANSFORM_TEX(v.uv,_BumpMap); o.lightmapUV=v.uv1*unity_LightmapST.xy+unity_LightmapST.zw; o.worldPos=mul(unity_ObjectToWorld,v.vertex).xyz; o.normal=UnityObjectToWorldNormal(v.normal); o.tangent=normalize(UnityObjectToWorldDir(v.tangent.xyz)); o.bitangent=cross(o.normal,o.tangent)*v.tangent.w*unity_WorldTransformParams.w; UNITY_TRANSFER_FOG(o,o.pos); return o; }
        fixed4 frag(v2f i):SV_Target
        {
            float3 tn=UnpackNormal(tex2D(_BumpMap,i.bumpUV)); float3 n=normalize(i.tangent*tn.x+i.bitangent*tn.y+i.normal*tn.z); float3 v=normalize(_WorldSpaceCameraPos.xyz-i.worldPos);
            fixed4 sample=tex2D(_MainTex,i.uv); fixed3 source=sample.rgb*_Color.rgb, baseColor; float alpha; KSPSceneryUnderwater(i.worldPos,_UnderwaterFogFactor,_Opacity,source,baseColor,alpha);
            fixed3 ambient=KSPSceneryAmbient(n,i.lightmapUV); fixed3 direct=0;
            #ifndef LIGHTMAP_ON
            float3 l=_WorldSpaceLightPos0.xyz; float diffuse=max(dot(n,l),0); float specular=pow(max(dot(n,normalize(v+l)),0),_Shininess*128)*sample.a*_Color.a;
            direct=_LightColor0.rgb*(baseColor*diffuse+_SpecColor.rgb*specular);
            #endif
            fixed4 output=fixed4(baseColor*ambient+direct+KSPSceneryRim(dot(v,n),_RimFalloff,_RimColor)*alpha,alpha+_LightColor0.a*_SpecColor.a); UNITY_APPLY_FOG(i.fogCoord,output); return output;
        }
        ENDCG
    }}
}
