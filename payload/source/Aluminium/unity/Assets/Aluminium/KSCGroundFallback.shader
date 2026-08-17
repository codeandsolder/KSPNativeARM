// Direct translation of KSP/Scenery/Diffuse Ground KSC's GLCore program.
Shader "Metal/KSP/Scenery/Diffuse Ground KSC"
{
    Properties
    {
        _NearGrassTexture ("Near Grass (RGB)", 2D) = "gray" {}
        _NearGrassTiling ("Near Grass Tiling", Float) = 1
        _FarGrassTexture ("Far Grass (RGB)", 2D) = "gray" {}
        _FarGrassTiling ("Far Grass Tiling", Float) = 1
        _FarGrassBlendDistance ("Far Grass Blend Distance", Float) = 5000
        _GrassColor ("Grass Color", Color) = (1,1,1,1)
        _BlendMaskTexture ("Blend Mask (RGB)", 2D) = "gray" {}
        _TarmacTexture ("Tarmac (RGB)", 2D) = "gray" {}
        _TarmacColor ("Tarmac Color", Color) = (1,1,1,1)
        _Opacity ("_Opacity", Range(0, 1)) = 1
        _RimFalloff ("_RimFalloff", Range(0.01, 5)) = 0.1
        _RimColor ("_RimColor", Color) = (0,0,0,0)
        _UnderwaterFogFactor ("Underwater Fog Factor", Range(0, 1)) = 0
    }

    SubShader
    {
        Tags { "RenderType"="Opaque" }
        Pass
        {
            Name "FORWARD"
            Tags { "LightMode"="ForwardBase" }
            CGPROGRAM
            #pragma target 3.0
            #pragma vertex vert
            #pragma fragment frag
            #pragma multi_compile __ LIGHTMAP_ON
            #include "UnityCG.cginc"
            #include "Lighting.cginc"

            sampler2D _NearGrassTexture, _FarGrassTexture, _BlendMaskTexture, _TarmacTexture;
            float4 _TarmacTexture_ST, _BlendMaskTexture_ST;
            float _NearGrassTiling, _FarGrassTiling, _FarGrassBlendDistance;
            float _Opacity, _RimFalloff, _UnderwaterFogFactor;
            float4 _GrassColor, _RimColor;
            float4 _LocalCameraPos, _LocalCameraDir, _UnderwaterFogColor;
            float _UnderwaterMinAlphaFogDistance, _UnderwaterMaxAlbedoFog, _UnderwaterMaxAlphaFog;
            float _UnderwaterAlbedoDistanceScalar, _UnderwaterAlphaDistanceScalar;

            struct appdata { float4 vertex : POSITION; float3 normal : NORMAL; float4 tangent : TANGENT; float2 uv : TEXCOORD0; float2 uv1 : TEXCOORD1; };
            struct v2f { float4 pos : SV_POSITION; float2 tarmacUV : TEXCOORD0; float2 maskUV : TEXCOORD1; float3 localPos : TEXCOORD2; float3 worldPos : TEXCOORD3; float3 normal : TEXCOORD4;
                #ifdef LIGHTMAP_ON
                float2 lightmapUV : TEXCOORD5;
                #endif
            };

            v2f vert(appdata v)
            {
                v2f o;
                o.pos = UnityObjectToClipPos(v.vertex);
                o.tarmacUV = TRANSFORM_TEX(v.uv, _TarmacTexture);
                o.maskUV = TRANSFORM_TEX(v.uv1, _BlendMaskTexture);
                o.localPos = v.vertex.xyz;
                o.worldPos = mul(unity_ObjectToWorld, v.vertex).xyz;
                o.normal = UnityObjectToWorldNormal(v.normal);
                #ifdef LIGHTMAP_ON
                o.lightmapUV = v.uv1 * unity_LightmapST.xy + unity_LightmapST.zw;
                #endif
                return o;
            }

            fixed4 frag(v2f i) : SV_Target
            {
                float distanceToCamera = distance(i.worldPos, _WorldSpaceCameraPos);
                float grassBlend = smoothstep(0, max(_FarGrassBlendDistance, 0.001), distanceToCamera);
                fixed3 grass = lerp(tex2D(_NearGrassTexture, i.localPos.xz * _NearGrassTiling).rgb,
                                    tex2D(_FarGrassTexture, i.localPos.xz * _FarGrassTiling).rgb,
                                    grassBlend) * _GrassColor.rgb;
                fixed3 albedo = lerp(grass, tex2D(_TarmacTexture, i.tarmacUV).rgb, tex2D(_BlendMaskTexture, i.maskUV).r);
                float underwater = _LocalCameraDir.w * _UnderwaterFogFactor;
                float localDistance = distance(i.worldPos, _LocalCameraPos.xyz);
                float albedoFog = saturate(localDistance * _UnderwaterAlbedoDistanceScalar) * _UnderwaterMaxAlbedoFog * underwater;
                albedo = lerp(albedo, _UnderwaterFogColor.rgb, albedoFog);
                float alphaFog = saturate((localDistance - _UnderwaterMinAlphaFogDistance) * _UnderwaterAlphaDistanceScalar) * _UnderwaterMaxAlphaFog;
                float alpha = _Opacity * (1 - underwater * alphaFog);
                fixed3 normal = normalize(i.normal);
                fixed3 rim = pow(1 - saturate(dot(normalize(_WorldSpaceCameraPos - i.worldPos), normal)), _RimFalloff) * _RimColor.rgb * _RimColor.a;
                #ifdef LIGHTMAP_ON
                fixed3 diffuse = albedo * DecodeLightmap(UNITY_SAMPLE_TEX2D(unity_Lightmap, i.lightmapUV));
                #else
                fixed3 ambient = ShadeSH9(float4(normal, 1));
                fixed3 diffuse = albedo * (ambient + _LightColor0.rgb * saturate(dot(normal, _WorldSpaceLightPos0.xyz)));
                #endif
                return fixed4(rim * alpha + diffuse, alpha);
            }
            ENDCG
        }
    }
}
