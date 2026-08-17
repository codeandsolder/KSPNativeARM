// Reconstructed from the stock GLCore Terrain/Scaled Planet (RimAerial) program.
Shader "Metal/Terrain/Scaled Planet (RimAerial)"
{
    Properties
    {
        _Color ("Main Color", Color) = (1,1,1,1)
        _SpecColor ("Specular Color", Color) = (.5,.5,.5,1)
        _Shininess ("Shininess", Range(.03,1)) = .078125
        _MainTex ("Base (RGB) Gloss (A)", 2D) = "white" {}
        _BumpMap ("Normalmap", 2D) = "bump" {}
        _Opacity ("Opacity", Range(0,1)) = 1
        _rimPower ("Rim Power", Float) = 3
        _rimBlend ("Rim Blend", Float) = 1
        _rimColorRamp ("RimColorRamp", 2D) = "white" {}
        _localLightDirection ("LightDirection", Vector) = (1,0,0,0)
        _ResourceMap ("Resource Map (RGB)", 2D) = "black" {}
    }
    SubShader
    {
        LOD 400
        Tags { "RenderType"="Opaque" }
        Pass
        {
            Name "FORWARD"
            Tags { "LightMode"="ForwardBase" }
            LOD 400
            CGPROGRAM
            #pragma target 3.0
            #pragma vertex vert
            #pragma fragment frag
            #pragma multi_compile_fwdbase
            #pragma multi_compile_fog
            #include "UnityCG.cginc"
            #include "Lighting.cginc"
            #include "AutoLight.cginc"

            sampler2D _MainTex, _BumpMap, _rimColorRamp, _ResourceMap;
            float4 _MainTex_ST, _BumpMap_ST, _ResourceMap_ST;
            fixed4 _Color;
            float _Shininess, _Opacity, _rimPower, _rimBlend;
            float4 _localLightDirection;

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
                float4 uv : TEXCOORD0;
                float2 resourceUV : TEXCOORD1;
                float3 worldPos : TEXCOORD2;
                float3 worldNormal : TEXCOORD3;
                float3 worldTangent : TEXCOORD4;
                float3 worldBitangent : TEXCOORD5;
                float2 lightmapUV : TEXCOORD6;
                float rimRampU : TEXCOORD7;
                UNITY_LIGHTING_COORDS(8, 9)
                UNITY_FOG_COORDS(10)
            };
            v2f vert(appdata v)
            {
                v2f o;
                o.pos = UnityObjectToClipPos(v.vertex);
                o.uv.xy = TRANSFORM_TEX(v.uv, _MainTex);
                o.uv.zw = TRANSFORM_TEX(v.uv, _BumpMap);
                o.resourceUV = TRANSFORM_TEX(v.uv, _ResourceMap);
                o.worldPos = mul(unity_ObjectToWorld, v.vertex).xyz;
                o.worldNormal = normalize(UnityObjectToWorldNormal(v.normal));
                o.worldTangent = normalize(UnityObjectToWorldDir(v.tangent.xyz));
                o.worldBitangent = normalize(cross(o.worldNormal, o.worldTangent)
                    * v.tangent.w * unity_WorldTransformParams.w);
                o.lightmapUV = v.uv1 * unity_LightmapST.xy + unity_LightmapST.zw;
                // Stock looks up the ramp with the original object-space normal.
                o.rimRampU = dot(_localLightDirection.xyz, v.normal);
                UNITY_TRANSFER_LIGHTING(o, o.lightmapUV);
                UNITY_TRANSFER_FOG(o, o.pos);
                return o;
            }
            float ProbeOcclusion(float3 worldPos)
            {
                float3 pos = worldPos;
                if (unity_ProbeVolumeParams.y == 1.0)
                    pos = mul(unity_ProbeVolumeWorldToObject, float4(pos, 1)).xyz;
                float3 uv = (pos - unity_ProbeVolumeMin) * unity_ProbeVolumeSizeInv;
                float packedX = max(uv.x * 0.25 + 0.75,
                    unity_ProbeVolumeParams.z * 0.5 + 0.75);
                return saturate(dot(UNITY_SAMPLE_TEX3D_SAMPLER(unity_ProbeVolumeSH,
                    unity_ProbeVolumeSH, float3(packedX, uv.y, uv.z)),
                    unity_OcclusionMaskSelector));
            }
            fixed4 frag(v2f i) : SV_Target
            {
                fixed4 albedoSample = tex2D(_MainTex, i.uv.xy);
                fixed3 albedo = albedoSample.rgb * _Color.rgb;
                half3 normalTS = UnpackNormalDXT5nm(tex2D(_BumpMap, i.uv.zw));
                half3 normal = normalize(i.worldTangent * normalTS.x
                    + i.worldBitangent * normalTS.y + i.worldNormal * normalTS.z);
                half3 viewDirection = normalize(UnityWorldSpaceViewDir(i.worldPos));
                half3 lightDirection = normalize(UnityWorldSpaceLightDir(i.worldPos));
                half diffuse = saturate(dot(normal, lightDirection));
                half specular = pow(saturate(dot(normal, normalize(lightDirection + viewDirection))),
                    _Shininess * 128) * albedoSample.a;

                // The stock rim uses geometric-normal view angle, not the normal map.
                half viewRim = pow(1.0 - saturate(dot(viewDirection, i.worldNormal)), _rimPower);
                fixed3 rim = tex2D(_rimColorRamp, float2(i.rimRampU, 1)).rgb
                    * (_rimBlend * _Opacity * viewRim);
                fixed4 resource = tex2D(_ResourceMap, i.resourceUV);
                rim = rim * (1.0 - resource.a) + resource.rgb * resource.a;

                UNITY_LIGHT_ATTENUATION(attenuation, i, i.worldPos);
                half occlusion = 1.0;
                #if !defined(LIGHTMAP_ON)
                    occlusion = unity_ProbeVolumeParams.x == 1.0
                        ? ProbeOcclusion(i.worldPos) : 1.0;
                #endif
                fixed3 lit = (albedo * diffuse + _SpecColor.rgb * specular)
                    * _LightColor0.rgb * attenuation * occlusion;
                #if defined(LIGHTMAP_ON)
                    fixed4 lightmap = UNITY_SAMPLE_TEX2D(unity_Lightmap, i.lightmapUV);
                    lit += albedo * lightmap.rgb * (lightmap.a * unity_Lightmap_HDR.x);
                #endif
                #if defined(LIGHTPROBE_SH)
                    lit += albedo * ShadeSH9(float4(normal, 1));
                #endif
                lit += rim;
                UNITY_APPLY_FOG(i.fogCoord, lit);
                return fixed4(lit, 1);
            }
            ENDCG
        }
    }
}
