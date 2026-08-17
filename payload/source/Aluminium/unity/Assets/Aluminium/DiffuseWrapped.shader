Shader "Metal/Diffuse Wrapped"
{
    Properties
    {
        _MainTex ("Texture", 2D) = "white" {}
        _Color ("Main Color", Color) = (1,1,1,1)
        _Diff ("Diffuse", Float) = 2.0
        _UnderwaterFogFactor ("Underwater Fog Factor", Range(0, 1)) = 0.0
    }
    SubShader
    {
        Tags { "RenderType"="Opaque" }
        Pass
        {
            Name "FORWARD"
            Tags { "LIGHTMODE"="FORWARDBASE" "RenderType"="Opaque" "SHADOWSUPPORT"="true" }
            CGPROGRAM
            #pragma vertex vert
            #pragma fragment frag
            #pragma multi_compile_fwdbase
            #pragma multi_compile_fog
            #include "UnityCG.cginc"
            #include "Lighting.cginc"
            #include "AutoLight.cginc"

            sampler2D _MainTex;
            float4 _MainTex_ST;
            float4 _Color;
            float _Diff;
            float4 _LocalCameraPos;
            float4 _LocalCameraDir;
            float4 _UnderwaterFogColor;
            float _UnderwaterMaxAlbedoFog;
            float _UnderwaterAlbedoDistanceScalar;
            float _UnderwaterFogFactor;

            struct appdata
            {
                float4 vertex : POSITION;
                float3 normal : NORMAL;
                float2 uv : TEXCOORD0;
                float2 uv1 : TEXCOORD1;
            };

            struct v2f
            {
                float4 pos : SV_POSITION;
                float2 uv : TEXCOORD0;
                float3 worldNormal : TEXCOORD1;
                float3 worldPos : TEXCOORD2;
                float2 lightmapUV : TEXCOORD3;
                LIGHTING_COORDS(4, 5)
                UNITY_FOG_COORDS(6)
            };

            v2f vert(appdata v)
            {
                v2f o;
                o.pos = UnityObjectToClipPos(v.vertex);
                o.uv = TRANSFORM_TEX(v.uv, _MainTex);
                o.worldNormal = UnityObjectToWorldNormal(v.normal);
                o.worldPos = mul(unity_ObjectToWorld, v.vertex).xyz;
                o.lightmapUV = v.uv1 * unity_LightmapST.xy + unity_LightmapST.zw;
                TRANSFER_VERTEX_TO_FRAGMENT(o);
                UNITY_TRANSFER_FOG(o, o.pos);
                return o;
            }

            fixed4 frag(v2f i) : SV_Target
            {
                fixed3 albedo = tex2D(_MainTex, i.uv).rgb;
                // The compiled program uses _Color.a as the blend amount,
                // rather than multiplying the texture by the colour.
                albedo = lerp(albedo, _Color.rgb, _Color.a);
                float underwater = _LocalCameraDir.w * _UnderwaterFogFactor;
                float fogAmount = underwater * _UnderwaterMaxAlbedoFog * saturate(distance(i.worldPos, _LocalCameraPos.xyz) * _UnderwaterAlbedoDistanceScalar);
                albedo = lerp(albedo, _UnderwaterFogColor.rgb, fogAmount);

                half3 normal = normalize(i.worldNormal);
                half3 ambient = ShadeSH9(float4(normal, 1.0));
                #ifdef LIGHTMAP_ON
                ambient = DecodeLightmap(UNITY_SAMPLE_TEX2D(unity_Lightmap, i.lightmapUV));
                #endif
                half wrap = dot(normal, normalize(UnityWorldSpaceLightDir(i.worldPos))) * 0.5 + 0.5;
                half shadow = SHADOW_ATTENUATION(i);
                fixed4 output = fixed4(albedo * (ambient + _LightColor0.rgb * (wrap * shadow * _Diff)), 1.0);
                UNITY_APPLY_FOG(i.fogCoord, output);
                return output;
            }
            ENDCG
        }
    }
}
