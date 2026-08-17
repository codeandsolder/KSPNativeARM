#include "UnityCG.cginc"

sampler2D _lowTex;
#ifdef SMALL_BODY_NORMALS
sampler2D _BumpMap;
#endif

float _saturation;
float _contrast;
float4 _tintColor;
float _power;
float _powerNear;
float _powerFar;
float _groundTexStart;
float _groundTexEnd;
float _steepPower;
float _steepNearTiling;
float _steepTiling;
float _lowNearTiling;
float _lowMultiFactor;
float4 _lowColor;
float4 _midColor;
float4 _highColor;
float _lowStart;
float _lowEnd;
float _highStart;
float _highEnd;

float4 SampleSmallBodyTriplanar(sampler2D textureSampler, float3 position, float3 weights)
{
    return tex2D(textureSampler, position.xy) * weights.z +
        tex2D(textureSampler, position.zy) * weights.x +
        tex2D(textureSampler, position.zx) * weights.y;
}

#ifdef SMALL_BODY_NORMALS
float3 SampleSmallBodyNormal(sampler2D textureSampler, float3 position, float3 weights)
{
    return UnpackNormal(tex2D(textureSampler, position.xy)) * weights.z +
        UnpackNormal(tex2D(textureSampler, position.zy)) * weights.x +
        UnpackNormal(tex2D(textureSampler, position.zx)) * weights.y;
}
#endif

void SmallBodyBlendFactors(Input input, out float3 biome, out float4 factors, out float divisor)
{
    float low = smoothstep(_lowStart, _lowEnd, input.weightsHeight.w);
    float high = smoothstep(_highStart, _highEnd, input.weightsHeight.w);
    biome = float3(1.0 - low, low - high, high);

    float farBlend = smoothstep(_groundTexStart, _groundTexEnd, input.tintDistance.w);
    factors = float4(
        (1.0 - farBlend) * _powerNear,
        farBlend * _powerFar,
        (1.0 - farBlend) * input.directionSteep.w,
        farBlend * input.directionSteep.w);
    divisor = factors.x + factors.y + factors.z + factors.w;
}

float3 SamplePackedBiome(float3 position, float3 weights, float3 biome)
{
    float3 packed = SampleSmallBodyTriplanar(_lowTex, position, weights).rgb;
    return packed.r * biome.x * _lowColor.rgb +
        packed.g * biome.y * _midColor.rgb +
        packed.b * biome.z * _highColor.rgb;
}

float3 SamplePackedColour(Input input, float3 biome, float4 factors)
{
    float3 nearColour = SamplePackedBiome(
        input.directionSteep.xyz * _lowNearTiling, input.weightsHeight.xyz, biome);
    float3 farColour = SamplePackedBiome(
        input.directionSteep.xyz * _lowMultiFactor, input.weightsHeight.xyz, biome);
    float nearSteep = SampleSmallBodyTriplanar(
        _lowTex, input.directionSteep.xyz * _steepNearTiling, input.weightsHeight.xyz).a;
    float farSteep = SampleSmallBodyTriplanar(
        _lowTex, input.directionSteep.xyz * _steepTiling, input.weightsHeight.xyz).a;
    return nearColour * factors.x + farColour * factors.y +
        nearSteep * factors.z + farSteep * factors.w;
}

#ifdef SMALL_BODY_NORMALS
float3 SamplePackedNormal(Input input, float4 factors)
{
    return SampleSmallBodyNormal(
            _BumpMap, input.directionSteep.xyz * _lowNearTiling, input.weightsHeight.xyz) * factors.x +
        SampleSmallBodyNormal(
            _BumpMap, input.directionSteep.xyz * _lowMultiFactor, input.weightsHeight.xyz) * factors.y +
        SampleSmallBodyNormal(
            _BumpMap, input.directionSteep.xyz * _steepNearTiling, input.weightsHeight.xyz) * factors.z +
        SampleSmallBodyNormal(
            _BumpMap, input.directionSteep.xyz * _steepTiling, input.weightsHeight.xyz) * factors.w;
}
#endif
