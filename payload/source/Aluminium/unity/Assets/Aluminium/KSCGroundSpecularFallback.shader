// Direct translation of KSP/Scenery/Diffuse Ground KSC Specular's GLCore program.
Shader "Metal/KSP/Scenery/Diffuse Ground KSC Specular"
{
    Properties
    {
        _NearGrassTexture ("Near Grass (RGB)", 2D) = "gray" {}
        _NearGrassNormal ("Near Grass Normal", 2D) = "gray" {}
        _NearGrassTiling ("Near Grass Tiling", Float) = 1
        _MidGrassTexture ("Mid Grass (RGB)", 2D) = "gray" {}
        _MidGrassNormal ("Mid Grass Normal", 2D) = "gray" {}
        _MidGrassTiling ("Mid Grass Tiling", Float) = 1
        _MidGrassBlendDistance ("Mid Grass Blend Distance", Float) = 5000
        _FarGrassTexture ("Far Grass (RGB)", 2D) = "gray" {}
        _FarGrassNormal ("Far Grass Normal", 2D) = "gray" {}
        _FarGrassTiling ("Far Grass Tiling", Float) = 1
        _FarGrassBlendDistance ("Far Grass Blend Distance", Float) = 10000
        _GrassColor ("Grass Color", Color) = (1,1,1,1)
        _BlendMaskTexture ("Blend Mask (RGB)", 2D) = "gray" {}
        _TarmacTexture ("Tarmac (RGB)", 2D) = "gray" {}
        _TarmacNormal ("Tarmac Normal", 2D) = "gray" {}
        _TarmacColor ("Tarmac Color", Color) = (1,1,1,1)
        _SpecularColor ("Specular Color", Color) = (0.5,0.5,0.5,1)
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

            sampler2D _NearGrassTexture, _NearGrassNormal, _MidGrassTexture, _MidGrassNormal;
            sampler2D _FarGrassTexture, _FarGrassNormal, _TarmacTexture, _TarmacNormal, _BlendMaskTexture;
            float4 _TarmacTexture_ST, _BlendMaskTexture_ST;
            float _NearGrassTiling, _MidGrassTiling, _FarGrassTiling, _MidGrassBlendDistance, _FarGrassBlendDistance;
            float _Opacity, _RimFalloff, _UnderwaterFogFactor;
            float4 _GrassColor, _RimColor, _SpecularColor;
            float4 _LocalCameraPos, _LocalCameraDir, _UnderwaterFogColor;
            float _UnderwaterMinAlphaFogDistance, _UnderwaterMaxAlbedoFog, _UnderwaterMaxAlphaFog;
            float _UnderwaterAlbedoDistanceScalar, _UnderwaterAlphaDistanceScalar;

            struct appdata { float4 vertex : POSITION; float3 normal : NORMAL; float4 tangent : TANGENT; float2 uv : TEXCOORD0; float2 uv1 : TEXCOORD1; };
            struct v2f { float4 pos : SV_POSITION; float2 tarmacUV : TEXCOORD0; float2 maskUV : TEXCOORD1; float3 localPos : TEXCOORD2; float3 worldPos : TEXCOORD3; float3 normal : TEXCOORD4; float3 tangent : TEXCOORD5; float3 bitangent : TEXCOORD6;
                #ifdef LIGHTMAP_ON
                float2 lightmapUV : TEXCOORD7;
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
                o.tangent = UnityObjectToWorldDir(v.tangent.xyz);
                o.bitangent = cross(o.normal, o.tangent) * (v.tangent.w * unity_WorldTransformParams.w);
                #ifdef LIGHTMAP_ON
                o.lightmapUV = v.uv1 * unity_LightmapST.xy + unity_LightmapST.zw;
                #endif
                return o;
            }

            fixed3 packedNormal(sampler2D map, float2 uv) { return UnpackNormal(tex2D(map, uv)); }

            fixed4 frag(v2f i) : SV_Target
            {
                float d = distance(i.worldPos, _WorldSpaceCameraPos);
                float mid = smoothstep(0, max(_MidGrassBlendDistance, 0.001), d);
                float far = smoothstep(_MidGrassBlendDistance, max(_FarGrassBlendDistance, _MidGrassBlendDistance + 0.001), d);
                float2 localXZ = i.localPos.xz;
                fixed4 nearGrass = tex2D(_NearGrassTexture, localXZ * _NearGrassTiling);
                fixed4 midGrass = tex2D(_MidGrassTexture, localXZ * _MidGrassTiling);
                fixed4 farGrass = tex2D(_FarGrassTexture, localXZ * _FarGrassTiling);
                fixed3 nearNormal = packedNormal(_NearGrassNormal, localXZ * _NearGrassTiling);
                fixed3 midNormal = packedNormal(_MidGrassNormal, localXZ * _MidGrassTiling);
                // The original Specular program samples the far normal at near tiling.
                fixed3 farNormal = packedNormal(_FarGrassNormal, localXZ * _NearGrassTiling);
                fixed4 grass = lerp(lerp(nearGrass, midGrass, mid), farGrass, far) * _GrassColor;
                fixed3 tangentNormal = normalize(lerp(lerp(nearNormal, midNormal, mid), farNormal, far));
                fixed4 tarmac = tex2D(_TarmacTexture, i.tarmacUV);
                fixed mask = tex2D(_BlendMaskTexture, i.maskUV).r;
                fixed4 surface = lerp(grass, tarmac, mask);
                tangentNormal = normalize(lerp(tangentNormal, packedNormal(_TarmacNormal, i.tarmacUV), mask));
                fixed3 normal = normalize(normalize(i.tangent) * tangentNormal.x + normalize(i.bitangent) * tangentNormal.y + normalize(i.normal) * tangentNormal.z);
                fixed3 viewDir = normalize(_WorldSpaceCameraPos - i.worldPos);
                float underwater = _LocalCameraDir.w * _UnderwaterFogFactor;
                float localDistance = distance(i.worldPos, _LocalCameraPos.xyz);
                float albedoFog = saturate(localDistance * _UnderwaterAlbedoDistanceScalar) * _UnderwaterMaxAlbedoFog * underwater;
                fixed3 albedo = lerp(surface.rgb, _UnderwaterFogColor.rgb, albedoFog);
                float alphaFog = saturate((localDistance - _UnderwaterMinAlphaFogDistance) * _UnderwaterAlphaDistanceScalar) * _UnderwaterMaxAlphaFog;
                float alpha = _Opacity * (1 - underwater * alphaFog);
                float nl = saturate(dot(normal, _WorldSpaceLightPos0.xyz));
                float nh = saturate(dot(normal, normalize(viewDir + _WorldSpaceLightPos0.xyz)));
                float smoothness = 1 - surface.a;
                #ifdef LIGHTMAP_ON
                fixed3 ambient = DecodeLightmap(UNITY_SAMPLE_TEX2D(unity_Lightmap, i.lightmapUV));
                #else
                fixed3 ambient = ShadeSH9(float4(normal, 1));
                #endif
                fixed3 diffuse = albedo * (1 - max(max(_SpecularColor.r, _SpecularColor.g), _SpecularColor.b)) * (ambient + _LightColor0.rgb * nl);
                fixed3 specular = _SpecularColor.rgb * _LightColor0.rgb * nl * pow(nh, lerp(1, 2048, smoothness));
                fixed3 rim = pow(1 - saturate(dot(viewDir, normal)), _RimFalloff) * _RimColor.rgb * _RimColor.a;
                return fixed4(rim * alpha + diffuse + specular, alpha);
            }
            ENDCG
        }
    }
}
