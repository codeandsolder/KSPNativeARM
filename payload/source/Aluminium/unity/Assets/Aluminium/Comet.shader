Shader "Metal/Comet"
{
    Properties
    {
        _saturation("Saturation", Float) = 1
        _contrast("Contrast", Float) = 1
        _tintColor("Colour Unsaturation (A = Factor)", Color) = (1, 1, 1, 0)
        _power("Texture Blend", Float) = 0.5
        _powerNear("Near Blend", Float) = 0.5
        _powerFar("Far Blend", Float) = 0.5
        _groundTexStart("NearFar Start", Float) = 2000
        _groundTexEnd("NearFar End", Float) = 10000
        _steepPower("Steep Power", Float) = 1
        _steepNearTiling("Steep Near Tiling", Float) = 1
        _steepTiling("Steep Far Tiling", Float) = 1
        _lowTex("Texture (RGB-low/mid/high A-steep)", 2D) = "white" {}
        _lowNearTiling("Near Tiling", Float) = 1000
        _lowMultiFactor("Far Tiling", Float) = 10
        _BumpMap("_BumpMap", 2D) = "bump" {}
        _lowColor("Low Color", Color) = (1, 1, 1, 0)
        _midColor("Mid Color", Color) = (1, 1, 1, 0)
        _highColor("High Color", Color) = (1, 1, 1, 0)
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

        #define SMALL_BODY_NORMALS
        #include "SmallBodyPacked.cginc"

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

        void surf(Input input, inout SurfaceOutput output)
        {
            float3 biome;
            float4 factors;
            float divisor;
            SmallBodyBlendFactors(input, biome, factors, divisor);
            float3 terrain = SamplePackedColour(input, biome, factors) / divisor;
            output.Albedo = lerp(input.tintDistance.xyz, input.tintDistance.xyz * terrain, _power);
            output.Normal = SamplePackedNormal(input, factors) / divisor;
            output.Alpha = 1.0;
        }
        ENDCG
    }

    Fallback "Standard"
}
