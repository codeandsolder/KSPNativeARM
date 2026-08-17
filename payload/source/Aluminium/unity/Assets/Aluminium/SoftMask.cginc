#ifndef ALUMINIUM_SOFTMASK_INCLUDED
#define ALUMINIUM_SOFTMASK_INCLUDED

// Soft Mask 1.4 shader-side implementation. KSP's bundled SoftMasking C#
// writes these exact properties and keywords to each replacement material.
#include "UnityUI.cginc"

#if defined(SOFTMASK_SIMPLE) || defined(SOFTMASK_SLICED) || defined(SOFTMASK_TILED)
#   define ALUMINIUM_SOFTMASK_ENABLE
#   if defined(SOFTMASK_SLICED) || defined(SOFTMASK_TILED)
#       define ALUMINIUM_SOFTMASK_USE_BORDER
#   endif
#endif

#ifdef ALUMINIUM_SOFTMASK_ENABLE

# define SOFTMASK_COORDS(idx)                  float4 maskPosition : TEXCOORD ## idx;
# define SOFTMASK_CALCULATE_COORDS(OUT, pos)   (OUT).maskPosition = mul(_SoftMask_WorldToMask, pos);
# define SOFTMASK_GET_MASK(IN)                 SoftMask_GetMask((IN).maskPosition.xy)

sampler2D _SoftMask;
float4 _SoftMask_Rect;
float4 _SoftMask_UVRect;
float4x4 _SoftMask_WorldToMask;
float4 _SoftMask_ChannelWeights;
# ifdef ALUMINIUM_SOFTMASK_USE_BORDER
float4 _SoftMask_BorderRect;
float4 _SoftMask_UVBorderRect;
# endif
# ifdef SOFTMASK_TILED
float2 _SoftMask_TileRepeat;
# endif
bool _SoftMask_InvertMask;
bool _SoftMask_InvertOutsides;

inline float2 AluminiumSoftMaskInset(
    float2 a, float2 a1, float2 a2, float2 u1, float2 u2, float2 repeat)
{
    float2 w = a2 - a1;
    float2 d = (a - a1) / w;
    return lerp(u1, u2, (w * repeat != 0.0f ? frac(d * repeat) : d));
}

inline float2 AluminiumSoftMaskInset(
    float2 a, float2 a1, float2 a2, float2 u1, float2 u2)
{
    float2 w = a2 - a1;
    return lerp(u1, u2, (w != 0.0f ? (a - a1) / w : 0.0f));
}

# ifdef ALUMINIUM_SOFTMASK_USE_BORDER
inline float2 AluminiumSoftMaskXY2UV(
    float2 a,
    float2 a1, float2 a2, float2 a3, float2 a4,
    float2 u1, float2 u2, float2 u3, float2 u4)
{
    float2 s1 = step(a2, a);
    float2 s2 = step(a3, a);
    float2 s1i = 1 - s1;
    float2 s2i = 1 - s2;
    float2 s12 = s1 * s2;
    float2 s12i = s1 * s2i;
    float2 s1i2i = s1i * s2i;
    float2 aa1 = a1 * s1i2i + a2 * s12i + a3 * s12;
    float2 aa2 = a2 * s1i2i + a3 * s12i + a4 * s12;
    float2 uu1 = u1 * s1i2i + u2 * s12i + u3 * s12;
    float2 uu2 = u2 * s1i2i + u3 * s12i + u4 * s12;
    return AluminiumSoftMaskInset(a, aa1, aa2, uu1, uu2
#   ifdef SOFTMASK_TILED
        , s12i * _SoftMask_TileRepeat
#   endif
    );
}

inline float2 SoftMask_GetMaskUV(float2 maskPosition)
{
    return AluminiumSoftMaskXY2UV(
        maskPosition,
        _SoftMask_Rect.xy, _SoftMask_BorderRect.xy,
        _SoftMask_BorderRect.zw, _SoftMask_Rect.zw,
        _SoftMask_UVRect.xy, _SoftMask_UVBorderRect.xy,
        _SoftMask_UVBorderRect.zw, _SoftMask_UVRect.zw);
}
# else
inline float2 SoftMask_GetMaskUV(float2 maskPosition)
{
    return AluminiumSoftMaskInset(
        maskPosition,
        _SoftMask_Rect.xy, _SoftMask_Rect.zw,
        _SoftMask_UVRect.xy, _SoftMask_UVRect.zw);
}
# endif

inline float SoftMask_GetMask(float2 maskPosition)
{
    float2 uv = SoftMask_GetMaskUV(maskPosition);
    float4 sampledMask = tex2D(_SoftMask, uv);
    float weightedMask = dot(sampledMask * _SoftMask_ChannelWeights, 1);
    float maskInsideRect = _SoftMask_InvertMask ? 1 - weightedMask : weightedMask;
    float maskOutsideRect = _SoftMask_InvertOutsides;
    float isInsideRect = UnityGet2DClipping(maskPosition, _SoftMask_Rect);
    return lerp(maskOutsideRect, maskInsideRect, isInsideRect);
}

#else

# define SOFTMASK_COORDS(idx)
# define SOFTMASK_CALCULATE_COORDS(OUT, pos)
# define SOFTMASK_GET_MASK(IN)                 (1.0f)

#endif

#endif
