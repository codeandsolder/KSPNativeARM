#ifndef ALUMINIUM_SCENERY_CORE_INCLUDED
#define ALUMINIUM_SCENERY_CORE_INCLUDED

#include "UnityCG.cginc"
#include "Lighting.cginc"

float4 _LocalCameraPos, _LocalCameraDir, _UnderwaterFogColor;
float _UnderwaterMinAlphaFogDistance, _UnderwaterMaxAlbedoFog;
float _UnderwaterMaxAlphaFog, _UnderwaterAlbedoDistanceScalar;
float _UnderwaterAlphaDistanceScalar;

inline void KSPSceneryUnderwater(float3 worldPos, float underwaterFactor, float opacity,
    fixed3 source, out fixed3 color, out float alpha)
{
    float underwater = _LocalCameraDir.w * underwaterFactor;
    float distanceFromCamera = distance(worldPos, _LocalCameraPos.xyz);
    float albedoFog = underwater * saturate(distanceFromCamera * _UnderwaterAlbedoDistanceScalar) * _UnderwaterMaxAlbedoFog;
    float alphaFog = saturate((distanceFromCamera - _UnderwaterMinAlphaFogDistance) * _UnderwaterAlphaDistanceScalar) * _UnderwaterMaxAlphaFog;
    color = lerp(source, _UnderwaterFogColor.rgb, albedoFog);
    alpha = (1 - underwater * alphaFog) * opacity;
}

inline fixed3 KSPSceneryAmbient(float3 normal, float2 lightmapUV)
{
    fixed3 ambient = ShadeSH9(float4(normalize(normal), 1));
    #ifdef LIGHTMAP_ON
    ambient = DecodeLightmap(UNITY_SAMPLE_TEX2D(unity_Lightmap, lightmapUV));
    #endif
    return ambient;
}

inline fixed3 KSPSceneryRim(float viewZ, float falloff, fixed4 color)
{
    return pow(1 - saturate(viewZ), falloff) * color.rgb * color.a;
}

#endif
