Shader "Metal/KSP/Scenery/Specular"
{
    Properties
    {
        _MainTex ("_MainTex (RGB spec(A))", 2D) = "gray" {}
        _Color ("Main Color", Color) = (1,1,1,1)
        _SpecColor ("Specular Color", Color) = (0.5,0.5,0.5,1)
        _Shininess ("Shininess", Range(0.03,1)) = 0.4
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
            #include "UnityCG.cginc"
            #include "Lighting.cginc"

            sampler2D _MainTex;
            float4 _MainTex_ST;
            fixed4 _Color, _RimColor;
            float _Shininess, _Opacity, _RimFalloff, _UnderwaterFogFactor;
            float4 _LocalCameraPos, _LocalCameraDir, _UnderwaterFogColor;
            float _UnderwaterMinAlphaFogDistance, _UnderwaterMaxAlbedoFog;
            float _UnderwaterMaxAlphaFog, _UnderwaterAlbedoDistanceScalar;
            float _UnderwaterAlphaDistanceScalar;

            struct appdata
            {
                float4 vertex : POSITION;
                float3 normal : NORMAL;
                float4 tangent : TANGENT;
                float2 uv : TEXCOORD0;
                float2 uv1 : TEXCOORD1;
            };
            struct v2f
            {
                float4 pos : SV_POSITION;
                float2 uv : TEXCOORD0;
                float2 lightmapUV : TEXCOORD1;
                float3 worldPos : TEXCOORD2;
                float3 normal : TEXCOORD3;
                float3 tangent : TEXCOORD4;
                float3 bitangent : TEXCOORD5;
                UNITY_FOG_COORDS(6)
            };
            v2f vert(appdata v)
            {
                v2f o;
                o.pos = UnityObjectToClipPos(v.vertex);
                o.uv = TRANSFORM_TEX(v.uv, _MainTex);
                o.lightmapUV = v.uv1 * unity_LightmapST.xy + unity_LightmapST.zw;
                o.worldPos = mul(unity_ObjectToWorld, v.vertex).xyz;
                o.normal = UnityObjectToWorldNormal(v.normal);
                o.tangent = normalize(UnityObjectToWorldDir(v.tangent.xyz));
                o.bitangent = cross(o.normal, o.tangent) * v.tangent.w * unity_WorldTransformParams.w;
                UNITY_TRANSFER_FOG(o, o.pos);
                return o;
            }
            fixed4 frag(v2f i) : SV_Target
            {
                float3 normal = normalize(i.normal);
                float3 viewDir = normalize(_WorldSpaceCameraPos.xyz - i.worldPos);
                float3 viewTangent = float3(dot(viewDir, i.tangent), dot(viewDir, i.bitangent), dot(viewDir, normal));
                float3 rim = pow(1 - saturate(viewTangent.z), _RimFalloff) * _RimColor.rgb * _RimColor.a;

                fixed4 sample = tex2D(_MainTex, i.uv);
                fixed3 baseColor = sample.rgb * _Color.rgb;
                float underwater = _LocalCameraDir.w * _UnderwaterFogFactor;
                float localDistance = distance(i.worldPos, _LocalCameraPos.xyz);
                float albedoFog = underwater * saturate(localDistance * _UnderwaterAlbedoDistanceScalar) * _UnderwaterMaxAlbedoFog;
                float alphaFog = saturate((localDistance - _UnderwaterMinAlphaFogDistance) * _UnderwaterAlphaDistanceScalar) * _UnderwaterMaxAlphaFog;
                float alpha = (1 - underwater * alphaFog) * _Opacity;
                fixed3 underwaterColor = lerp(baseColor, _UnderwaterFogColor.rgb, albedoFog);

                fixed3 ambient = ShadeSH9(float4(normal, 1));
                #ifdef LIGHTMAP_ON
                ambient = DecodeLightmap(UNITY_SAMPLE_TEX2D(unity_Lightmap, i.lightmapUV));
                #endif

                fixed3 direct = 0;
                #ifndef LIGHTMAP_ON
                float3 lightDir = _WorldSpaceLightPos0.xyz;
                float diffuse = max(dot(normal, lightDir), 0);
                float specular = pow(max(dot(normal, normalize(viewDir + lightDir)), 0), _Shininess * 128) * sample.a * _Color.a;
                direct = _LightColor0.rgb * (baseColor * diffuse + _SpecColor.rgb * specular);
                #endif
                fixed4 output = fixed4(rim * alpha + underwaterColor * ambient + direct, alpha + _LightColor0.a * _SpecColor.a);
                UNITY_APPLY_FOG(i.fogCoord, output);
                return output;
            }
            ENDCG
        }

        // Stock's generated surface shader includes this pass.  VAB props use
        // local lights and have no lightmap, so the base pass alone is black.
        Pass
        {
            Tags { "LightMode"="ForwardAdd" }
            Blend One One
            ZWrite Off

            CGPROGRAM
            #pragma target 3.0
            #pragma vertex vertAdd
            #pragma fragment fragAdd
            #pragma multi_compile_fwdadd_fullshadows
            #include "UnityCG.cginc"
            #include "Lighting.cginc"
            #include "AutoLight.cginc"

            sampler2D _MainTex;
            float4 _MainTex_ST;
            fixed4 _Color;
            float _Shininess, _Opacity;

            struct appdataAdd
            {
                float4 vertex : POSITION;
                float3 normal : NORMAL;
                float2 uv : TEXCOORD0;
            };
            struct v2fAdd
            {
                float4 pos : SV_POSITION;
                float2 uv : TEXCOORD0;
                float3 worldNormal : TEXCOORD1;
                float3 worldPos : TEXCOORD2;
                LIGHTING_COORDS(3, 4)
            };
            v2fAdd vertAdd(appdataAdd v)
            {
                v2fAdd o;
                o.pos = UnityObjectToClipPos(v.vertex);
                o.uv = TRANSFORM_TEX(v.uv, _MainTex);
                o.worldNormal = UnityObjectToWorldNormal(v.normal);
                o.worldPos = mul(unity_ObjectToWorld, v.vertex).xyz;
                TRANSFER_VERTEX_TO_FRAGMENT(o);
                return o;
            }
            fixed4 fragAdd(v2fAdd i) : SV_Target
            {
                UNITY_LIGHT_ATTENUATION(attenuation, i, i.worldPos);
                float3 normal = normalize(i.worldNormal);
                float3 lightDir = normalize(UnityWorldSpaceLightDir(i.worldPos));
                float3 viewDir = normalize(UnityWorldSpaceViewDir(i.worldPos));
                fixed4 sample = tex2D(_MainTex, i.uv);
                fixed diffuse = saturate(dot(normal, lightDir));
                fixed specular = pow(saturate(dot(normal, normalize(lightDir + viewDir))), _Shininess * 128)
                    * sample.a * _Color.a;
                fixed3 color = sample.rgb * _Color.rgb * diffuse;
                color += _SpecColor.rgb * specular;
                return fixed4(color * _LightColor0.rgb * attenuation, 0);
            }
            ENDCG
        }
    }
}
