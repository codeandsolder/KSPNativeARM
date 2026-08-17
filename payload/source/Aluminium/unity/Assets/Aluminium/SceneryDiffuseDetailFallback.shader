Shader "Metal/KSP/Scenery/Diffuse Detail"
{
    Properties
    {
        _Color ("Main Color", Color) = (1,1,1,1)
        _DetailColor ("Detail Color", Color) = (1,1,1,1)
        _BaseTex ("Base (RGB)", 2D) = "white" {}
        _MainTex ("Detail (RGBA)", 2D) = "gray" {}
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
        sampler2D _BaseTex,_MainTex; float4 _BaseTex_ST,_MainTex_ST; fixed4 _Color,_DetailColor; float _UnderwaterFogFactor;
        struct appdata { float4 vertex:POSITION; float3 normal:NORMAL; float2 uv:TEXCOORD0; float2 uv1:TEXCOORD1; };
        struct v2f { float4 pos:SV_POSITION; float2 baseUV:TEXCOORD0; float2 detailUV:TEXCOORD1; float2 lightmapUV:TEXCOORD2; float3 worldPos:TEXCOORD3; float3 normal:TEXCOORD4; UNITY_FOG_COORDS(5) };
        v2f vert(appdata v) { v2f o; o.pos=UnityObjectToClipPos(v.vertex); o.baseUV=TRANSFORM_TEX(v.uv,_BaseTex); o.detailUV=TRANSFORM_TEX(v.uv,_MainTex); o.lightmapUV=v.uv1*unity_LightmapST.xy+unity_LightmapST.zw; o.worldPos=mul(unity_ObjectToWorld,v.vertex).xyz; o.normal=UnityObjectToWorldNormal(v.normal); UNITY_TRANSFER_FOG(o,o.pos); return o; }
        fixed4 frag(v2f i):SV_Target
        {
            fixed3 baseColor=tex2D(_BaseTex,i.baseUV).rgb*_Color.rgb; fixed4 detail=tex2D(_MainTex,i.detailUV)*_DetailColor;
            baseColor=lerp(baseColor,baseColor*detail.rgb,detail.a); fixed3 water; float unused;
            KSPSceneryUnderwater(i.worldPos,_UnderwaterFogFactor,1,baseColor,water,unused);
            float3 n=normalize(i.normal); fixed3 ambient=KSPSceneryAmbient(n,i.lightmapUV),direct=0;
            #ifndef LIGHTMAP_ON
            direct=_LightColor0.rgb*water*max(dot(n,_WorldSpaceLightPos0.xyz),0);
            #endif
            fixed4 output=fixed4(water*ambient+direct,1); UNITY_APPLY_FOG(i.fogCoord,output); return output;
        }
        ENDCG
    }}
}
