// Shared stock KSP particle helpers.  The particle shaders deliberately use
// KSP's underwater fog rather than Unity's normal scene fog.
#ifndef ALUMINIUM_PARTICLE_COMMON_INCLUDED
#define ALUMINIUM_PARTICLE_COMMON_INCLUDED

float4 _LocalCameraPos;
float4 _LocalCameraDir;
float4 _UnderwaterFogColor;
float _UnderwaterMinAlphaFogDistance;
float _UnderwaterMaxAlbedoFog;
float _UnderwaterMaxAlphaFog;
float _UnderwaterAlbedoDistanceScalar;
float _UnderwaterAlphaDistanceScalar;

float4 KSPParticleUnderwaterFog(float3 worldPos, float3 colour)
{
    float distanceToPixel = length(worldPos - _LocalCameraPos.xyz);
    float underwater = _LocalCameraDir.w;
    float albedo = underwater * (_UnderwaterMaxAlbedoFog * saturate(distanceToPixel * _UnderwaterAlbedoDistanceScalar));
    float alpha = 1.0 - underwater * (_UnderwaterMaxAlphaFog * saturate((distanceToPixel - _UnderwaterMinAlphaFogDistance) * _UnderwaterAlphaDistanceScalar));
    return float4(lerp(colour, _UnderwaterFogColor.rgb, albedo), alpha);
}

#endif
