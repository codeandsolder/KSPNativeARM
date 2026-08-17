Shader "Metal/KSP/Scenery/Flag"
{
    Properties { _Color ("Main Color", Color) = (1,1,1,1) _MainTex ("Flag (RGBA)", 2D) = "white" {} _DetailTex ("Detail (RGB)", 2D) = "white" {} _UnderwaterFogFactor ("Underwater Fog Factor", Range(0,1)) = 0 }
    SubShader { Tags { "RenderType"="Opaque" } Pass { Tags { "LightMode"="ForwardBase" }
        CGPROGRAM
        #pragma target 3.0
        #pragma vertex vert
        #pragma fragment frag
        #pragma multi_compile_fwdbase
        #include "UnityCG.cginc"
        #include "Lighting.cginc"
        sampler2D _MainTex,_DetailTex; float4 _MainTex_ST,_DetailTex_ST; fixed4 _Color;
        struct appdata { float4 vertex:POSITION; float3 normal:NORMAL; float2 uv:TEXCOORD0; float2 uv1:TEXCOORD1; };
        struct v2f { float4 pos:SV_POSITION; float2 flagUV:TEXCOORD0; float2 detailUV:TEXCOORD1; float2 lightmapUV:TEXCOORD2; float3 normal:TEXCOORD3; };
        v2f vert(appdata v) { v2f o; o.pos=UnityObjectToClipPos(v.vertex); o.flagUV=TRANSFORM_TEX(v.uv,_MainTex); o.detailUV=TRANSFORM_TEX(v.uv,_DetailTex); o.lightmapUV=v.uv1*unity_LightmapST.xy+unity_LightmapST.zw; o.normal=UnityObjectToWorldNormal(v.normal); return o; }
        fixed4 frag(v2f i):SV_Target
        {
            fixed3 detail=tex2D(_DetailTex,i.detailUV).rgb*_Color.rgb; fixed4 flag=tex2D(_MainTex,i.flagUV); fixed3 color=lerp(detail,detail*flag.rgb,flag.a); fixed3 ambient=ShadeSH9(float4(normalize(i.normal),1));
            #ifdef LIGHTMAP_ON
            ambient=DecodeLightmap(UNITY_SAMPLE_TEX2D(unity_Lightmap,i.lightmapUV));
            #endif
            color=color*(ambient+_LightColor0.rgb*max(dot(normalize(i.normal),_WorldSpaceLightPos0.xyz),0)); return fixed4(color,1);
        }
        ENDCG
    }}
}
