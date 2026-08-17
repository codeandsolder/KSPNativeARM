Shader "Metal/Asteroid Emissive"
{
    Properties
    {
        _saturation("Saturation", Float) = 1
        _contrast("Contrast", Float) = 1
        _tintColor("Colour Unsaturation (A = Factor)", Color) = (1, 1, 1, 0)
        _emissiveColor("Emissive (A = Boost)", Color) = (0, 0, 0, 0)
        _power("Texture Blend", Float) = 0.5
        _powerNear("Near Blend", Float) = 0.5
        _powerFar("Far Blend", Float) = 0.5
        _groundTexStart("NearFar Start", Float) = 2000
        _groundTexEnd("NearFar End", Float) = 10000
        _steepPower("Steep Power", Float) = 1
        _steepTex("Steep Texture", 2D) = "white" {}
        _steepNearTiling("Steep Near Tiling", Float) = 1
        _steepTiling("Steep Far Tiling", Float) = 1
        _lowTex("Low Texture", 2D) = "white" {}
        _lowNearTiling("Low Near Tiling", Float) = 1000
        _lowMultiFactor("Low Far Tiling", Float) = 10
        _midTex("Mid Texture", 2D) = "white" {}
        _midNearTiling("Mid Near Tiling", Float) = 1000
        _midMultiFactor("Mid Far Tiling", Float) = 10
        _highTex("High Texture", 2D) = "white" {}
        _highNearTiling("High Near Tiling", Float) = 1000
        _highMultiFactor("High Far Tiling", Float) = 10
        _lowStart("Low Transition Start", Float) = 0
        _lowEnd("Low Transition End", Float) = 0.3
        _highStart("High Transition Start", Float) = 0.8
        _highEnd("High Transition End", Float) = 1
    }

    SubShader
    {
        Tags { "RenderType" = "Opaque" }

        CGPROGRAM
        #pragma target 3.0
        #pragma surface surf Lambert vertex:vert nometa

        struct Input
        {
            float4 directionSteep;
            float4 weightsHeight;
            float4 tintDistance;
        };

        #include "SmallBodyPacked.cginc"

        sampler2D _steepTex;
        sampler2D _midTex;
        sampler2D _highTex;
        float4 _emissiveColor;
        float _midNearTiling;
        float _midMultiFactor;
        float _highNearTiling;
        float _highMultiFactor;

        void vert(inout appdata_full vertex, out Input output)
        {
            UNITY_INITIALIZE_OUTPUT(Input, output);
            float inverseLength = rsqrt(dot(vertex.vertex, vertex.vertex));
            float3 direction = vertex.vertex.xyz * inverseLength;
            output.directionSteep = float4(direction, saturate(vertex.texcoord1.y * _steepPower));
            output.weightsHeight = float4(abs(direction), vertex.color.a);
            float luminance = dot(vertex.color.rgb, float3(0.299, 0.587, 0.114));
            float3 saturated = lerp(luminance.xxx, vertex.color.rgb, _saturation);
            float3 tint = (saturated - _tintColor.rgb * _tintColor.a) * _contrast +
                _tintColor.rgb * _tintColor.a;
            output.tintDistance = float4(tint, -UnityObjectToViewPos(vertex.vertex).z);
        }

        float4 SampleEmissiveBiomes(float3 position, float3 weights, float3 biome, float3 tiling)
        {
            return SampleSmallBodyTriplanar(_lowTex, position * tiling.x, weights) * biome.x +
                SampleSmallBodyTriplanar(_midTex, position * tiling.y, weights) * biome.y +
                SampleSmallBodyTriplanar(_highTex, position * tiling.z, weights) * biome.z;
        }

        void surf(Input input, inout SurfaceOutput output)
        {
            float3 biome;
            float4 factors;
            float divisor;
            SmallBodyBlendFactors(input, biome, factors, divisor);

            float4 terrain =
                SampleEmissiveBiomes(input.directionSteep.xyz, input.weightsHeight.xyz, biome,
                    float3(_lowNearTiling, _midNearTiling, _highNearTiling)) * factors.x +
                SampleEmissiveBiomes(input.directionSteep.xyz, input.weightsHeight.xyz, biome,
                    float3(_lowMultiFactor, _midMultiFactor, _highMultiFactor)) * factors.y +
                SampleSmallBodyTriplanar(_steepTex,
                    input.directionSteep.xyz * _steepNearTiling, input.weightsHeight.xyz) * factors.z +
                SampleSmallBodyTriplanar(_steepTex,
                    input.directionSteep.xyz * _steepTiling, input.weightsHeight.xyz) * factors.w;
            terrain /= divisor;

            output.Albedo = lerp(input.tintDistance.xyz, input.tintDistance.xyz * terrain.rgb, _power);
            output.Emission = saturate(lerp(input.tintDistance.xyz,
                input.tintDistance.xyz * terrain.a, _power)) * _emissiveColor.rgb * (1.0 + _emissiveColor.a);
            output.Normal = float3(0.0, 0.0, 1.0);
            output.Alpha = 1.0;
        }
        ENDCG
    }

    Fallback "Standard"
}
