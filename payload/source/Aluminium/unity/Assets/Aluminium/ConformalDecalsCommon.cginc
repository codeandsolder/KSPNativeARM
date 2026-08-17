// Source-derived helpers from drewcassidy/KSP-Conformal-Decals (Apache-2.0).
#ifndef ALUMINIUM_CONFORMAL_DECALS_COMMON_INCLUDED
#define ALUMINIUM_CONFORMAL_DECALS_COMMON_INCLUDED

inline float3 CD_HSVToRGB(float3 c)
{
    float4 k = float4(1.0, 2.0 / 3.0, 1.0 / 3.0, 3.0);
    float3 p = abs(frac(c.xxx + k.xyz) * 6.0 - k.www);
    return c.z * lerp(k.xxx, saturate(p - k.xxx), c.y);
}

inline float CD_RoundedUVBox(float2 uv, float radius)
{
    float2 pixel = abs(float2(1.0 / ddx(uv.x), 1.0 / ddy(uv.y)));
    float2 halfSize = pixel * 0.5;
    float2 q = abs(pixel * uv - halfSize) - halfSize + radius;
    return min(max(q.x, q.y), 0.0) + length(max(q, 0.0)) - radius;
}

inline float CD_BoundsAlpha(float3 projected)
{
    float3 d = abs(projected - 0.5) - 0.5;
    return saturate(0.5 - max(max(d.x, d.y), d.z) * 10.0);
}
#endif
