Shader "Metal/KSP/Scenery/Alpha/Cutoff"
{
    Properties
    {
        _Color ("Main Color", Color) = (1,1,1,1)
        _MainTex ("_MainTex (RGB Alpha(A))", 2D) = "white" {}
        _Cutoff ("Alpha cutoff", Range(0,1)) = 0.391
        _RimFalloff ("_RimFalloff", Range(0.01,5)) = 0.1
        _RimColor ("_RimColor", Color) = (0,0,0,0)
        _TemperatureColor ("_TemperatureColor", Color) = (0,0,0,0)
        _BurnColor ("Burn Color", Color) = (1,1,1,1)
        _UnderwaterFogFactor ("Underwater Fog Factor", Range(0,1)) = 0
    }
    SubShader { Tags { "Queue"="AlphaTest" "RenderType"="TransparentCutout" "IgnoreProjector"="True" } Pass { Tags { "LightMode"="ForwardBase" }
        CGPROGRAM
        #pragma target 3.0
        #pragma vertex vert
        #pragma fragment frag
        #pragma multi_compile_fwdbase
        #pragma multi_compile_fog
        #include "SceneryCore.cginc"
        sampler2D _MainTex; float4 _MainTex_ST; fixed4 _Color,_RimColor,_TemperatureColor,_BurnColor; float _Cutoff,_RimFalloff,_UnderwaterFogFactor;
        struct appdata { float4 vertex:POSITION; float3 normal:NORMAL; float4 tangent:TANGENT; float2 uv:TEXCOORD0; float2 uv1:TEXCOORD1; };
        struct v2f { float4 pos:SV_POSITION; float2 uv:TEXCOORD0; float2 lightmapUV:TEXCOORD1; float3 worldPos:TEXCOORD2; float3 normal:TEXCOORD3; UNITY_FOG_COORDS(4) };
        v2f vert(appdata v) { v2f o; o.pos=UnityObjectToClipPos(v.vertex); o.uv=TRANSFORM_TEX(v.uv,_MainTex); o.lightmapUV=v.uv1*unity_LightmapST.xy+unity_LightmapST.zw; o.worldPos=mul(unity_ObjectToWorld,v.vertex).xyz; o.normal=UnityObjectToWorldNormal(v.normal); UNITY_TRANSFER_FOG(o,o.pos); return o; }
        fixed4 frag(v2f i):SV_Target
        {
            fixed4 sample=tex2D(_MainTex,i.uv); clip(sample.a*_Color.a-_Cutoff); float3 n=normalize(i.normal); fixed3 baseColor=sample.rgb*_Color.rgb;
            fixed3 ambient=KSPSceneryAmbient(n,i.lightmapUV),direct=0;
            #ifndef LIGHTMAP_ON
            direct=_LightColor0.rgb*baseColor*max(dot(n,_WorldSpaceLightPos0.xyz),0);
            #endif
            fixed4 output=fixed4(baseColor*ambient+direct+KSPSceneryRim(dot(normalize(_WorldSpaceCameraPos.xyz-i.worldPos),n),_RimFalloff,_RimColor),sample.a*_Color.a);
            UNITY_APPLY_FOG(i.fogCoord,output); return output;
        }
        ENDCG
    }}
}
