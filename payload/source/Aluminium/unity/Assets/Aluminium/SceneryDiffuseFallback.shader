Shader "Metal/KSP/Scenery/Diffuse"
{
    Properties
    {
        _MainTex ("_MainTex (RGB)", 2D) = "gray" {}
        _Color ("Main Color", Color) = (1,1,1,1)
        _Opacity ("_Opacity", Range(0,1)) = 1
        _RimFalloff ("_RimFalloff", Range(0.01,5)) = 0.1
        _RimColor ("_RimColor", Color) = (0,0,0,0)
        _UnderwaterFogFactor ("Underwater Fog Factor", Range(0,1)) = 0
    }
    SubShader
    {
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
            fixed4 _Color, _RimColor;
            float _Opacity, _RimFalloff, _UnderwaterFogFactor;
            struct appdata { float4 vertex:POSITION; float3 normal:NORMAL; float4 tangent:TANGENT; float2 uv:TEXCOORD0; float2 uv1:TEXCOORD1; };
            struct v2f { float4 pos:SV_POSITION; float2 uv:TEXCOORD0; float2 lightmapUV:TEXCOORD1; float3 worldPos:TEXCOORD2; float3 normal:TEXCOORD3; float3 tangent:TEXCOORD4; float3 bitangent:TEXCOORD5; UNITY_FOG_COORDS(6) };
            v2f vert(appdata v)
            {
                v2f o; o.pos=UnityObjectToClipPos(v.vertex); o.uv=TRANSFORM_TEX(v.uv,_MainTex);
                o.lightmapUV=v.uv1*unity_LightmapST.xy+unity_LightmapST.zw; o.worldPos=mul(unity_ObjectToWorld,v.vertex).xyz;
                o.normal=UnityObjectToWorldNormal(v.normal); o.tangent=normalize(UnityObjectToWorldDir(v.tangent.xyz));
                o.bitangent=cross(o.normal,o.tangent)*v.tangent.w*unity_WorldTransformParams.w; UNITY_TRANSFER_FOG(o,o.pos); return o;
            }
            fixed4 frag(v2f i):SV_Target
            {
                float3 n=normalize(i.normal), viewDir=normalize(_WorldSpaceCameraPos.xyz-i.worldPos);
                fixed3 source=tex2D(_MainTex,i.uv).rgb*_Color.rgb, baseColor; float alpha;
                KSPSceneryUnderwater(i.worldPos,_UnderwaterFogFactor,_Opacity,source,baseColor,alpha);
                fixed3 ambient=KSPSceneryAmbient(n,i.lightmapUV);
                fixed3 direct=0;
                #ifndef LIGHTMAP_ON
                direct=_LightColor0.rgb*baseColor*max(dot(n,_WorldSpaceLightPos0.xyz),0);
                #endif
                float viewZ=dot(viewDir,n);
                fixed4 output=fixed4(baseColor*ambient+direct+KSPSceneryRim(viewZ,_RimFalloff,_RimColor)*alpha,alpha);
                UNITY_APPLY_FOG(i.fogCoord,output); return output;
            }
            ENDCG
        }
    }
}
