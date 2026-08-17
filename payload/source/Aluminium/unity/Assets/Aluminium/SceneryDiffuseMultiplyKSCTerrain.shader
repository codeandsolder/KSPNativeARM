Shader "Metal/KSP/Scenery/Diffuse Multiply KSC Terrain"
{
    Properties
    {
        _Color ("Color", Color) = (1,1,1,1)
        _MainTex ("Base (RGB)", 2D) = "white" {}
        _Tiling ("Tiling", Float) = 1
        _UnderwaterFogFactor ("Underwater Fog Factor", Range(0,1)) = 0
    }
    SubShader
    {
        LOD 250
        Tags { "RenderType"="Opaque" }
        Pass
        {
            Tags { "LightMode"="ForwardBase" }
            CGPROGRAM
            #pragma target 3.0
            #pragma vertex vert
            #pragma fragment frag
            #pragma multi_compile_fwdbase
            #pragma multi_compile_fog
            #include "SceneryCore.cginc"
            sampler2D _MainTex;
            float4 _MainTex_ST;
            fixed4 _Color;
            float _Tiling, _UnderwaterFogFactor;
            struct appdata { float4 vertex:POSITION; float3 normal:NORMAL; float2 uv:TEXCOORD0; float2 uv1:TEXCOORD1; };
            struct v2f { float4 pos:SV_POSITION; float2 uv:TEXCOORD0; float2 lightmapUV:TEXCOORD1; float3 worldPos:TEXCOORD2; float3 normal:TEXCOORD3; UNITY_FOG_COORDS(4) };
            v2f vert(appdata v)
            {
                v2f o; o.pos=UnityObjectToClipPos(v.vertex); o.uv=TRANSFORM_TEX(v.uv,_MainTex);
                o.lightmapUV=v.uv1*unity_LightmapST.xy+unity_LightmapST.zw; o.worldPos=mul(unity_ObjectToWorld,v.vertex).xyz;
                o.normal=UnityObjectToWorldNormal(v.normal); UNITY_TRANSFER_FOG(o,o.pos); return o;
            }
            fixed4 frag(v2f i):SV_Target
            {
                fixed3 source=lerp(_Color.rgb,tex2D(_MainTex,i.uv).rgb,_Color.a),baseColor; float ignoredAlpha;
                KSPSceneryUnderwater(i.worldPos,_UnderwaterFogFactor,1,source,baseColor,ignoredAlpha);
                float3 n=normalize(i.normal); fixed3 lighting=KSPSceneryAmbient(n,i.lightmapUV);
                #ifndef LIGHTMAP_ON
                lighting+=_LightColor0.rgb*max(dot(n,_WorldSpaceLightPos0.xyz),0);
                #endif
                fixed4 output=fixed4(baseColor*lighting,1); UNITY_APPLY_FOG(i.fogCoord,output); return output;
            }
            ENDCG
        }
    }
    Fallback "Standard"
}
