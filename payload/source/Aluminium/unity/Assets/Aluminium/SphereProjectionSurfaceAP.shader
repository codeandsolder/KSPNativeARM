Shader "Metal/Terrain/PQS/Sphere Projection SURFACE QUAD (AP)"
{
    Properties
    {
        _saturation("Saturation", Float) = 1
        _contrast("Contrast", Float) = 1
        _tintColor("Colour Unsaturation (A = Factor)", Color) = (1, 1, 1, 0)
        _texTiling("Near Tiling", Float) = 1000
        _texPower("Near Blend", Float) = 0.5
        _multiPower("Far Blend", Float) = 0.5
        _groundTexStart("NearFar Start", Float) = 2000
        _groundTexEnd("NearFar Start", Float) = 10000
        _steepTiling("Steep Tiling", Float) = 1
        _steepPower("Steep Blend", Float) = 1
        _steepTexStart("Steep Fade Start", Float) = 20000
        _steepTexEnd("Steep Fade End", Float) = 30000
        _deepTex("Deep ground", 2D) = "white" {}
        _deepMultiTex("Deep MT", 2D) = "white" {}
        _deepMultiFactor("Deep MT Tiling", Float) = 1
        _mainTex("Main Texture", 2D) = "white" {}
        _mainMultiTex("Main MT", 2D) = "white" {}
        _mainMultiFactor("Main MT Tiling", Float) = 1
        _highTex("High Ground", 2D) = "white" {}
        _highMultiTex("High MT", 2D) = "white" {}
        _highMultiFactor("High MT Tiling", Float) = 1
        _snowTex("Snow", 2D) = "white" {}
        _snowMultiTex("Snow MT", 2D) = "white" {}
        _snowMultiFactor("Snow MT Tiling", Float) = 1
        _steepTex("Steep Texture", 2D) = "white" {}
        _deepStart("Deep Start", Float) = 0
        _deepEnd("Deep End", Float) = 0.3
        _mainLoStart("Main lower boundary start", Float) = 0
        _mainLoEnd("Main lower boundary end", Float) = 0.5
        _mainHiStart("Main upper boundary start", Float) = 0.3
        _mainHiEnd("Main upper boundary end", Float) = 0.5
        _hiLoStart("High lower boundary start", Float) = 0.6
        _hiLoEnd("High lower boundary end", Float) = 0.6
        _hiHiStart("High upper boundary start", Float) = 0.6
        _hiHiEnd("High upper boundary end", Float) = 0.9
        _snowStart("Snow Start", Float) = 0.9
        _snowEnd("Snow End", Float) = 1
        _fogColor("AP Fog Color", Color) = (0, 0, 1, 1)
        _heightFallOff("AP Height Fall Off", Float) = 1
        _globalDensity("AP Global Density", Float) = 1
        _atmosphereDepth("AP Atmosphere Depth", Float) = 1
        _fogColorRamp("FogColorRamp", 2D) = "white" {}
        _PlanetOpacity("PlanetOpacity", Float) = 1
    }

    SubShader
    {
        Tags { "RenderType" = "Opaque" "Queue" = "Geometry" }
        Blend OneMinusSrcAlpha SrcAlpha

        CGPROGRAM
        #pragma target 3.5
        // Preserve the stock reverse-alpha _PlanetOpacity fade. Without
        // keepalpha Unity forces opaque surface-shader output alpha to 1,
        // which makes every local PQS quad disappear with this blend mode.
        #pragma surface surf Lambert vertex:vert fullforwardshadows addshadow keepalpha

        #include "UnityCG.cginc"

        sampler2D _deepTex;
        sampler2D _deepMultiTex;
        sampler2D _mainTex;
        sampler2D _mainMultiTex;
        sampler2D _highTex;
        sampler2D _highMultiTex;
        sampler2D _snowTex;
        sampler2D _snowMultiTex;
        sampler2D _steepTex;
        sampler2D _fogColorRamp;

        float4 _tintColor;
        float4 _fogColor;
        float4 _sunLightDirection;
        float _saturation;
        float _contrast;
        float _texTiling;
        float _texPower;
        float _multiPower;
        float _groundTexStart;
        float _groundTexEnd;
        float _steepTiling;
        float _steepPower;
        float _steepTexStart;
        float _steepTexEnd;
        float _deepMultiFactor;
        float _mainMultiFactor;
        float _highMultiFactor;
        float _snowMultiFactor;
        float _deepStart;
        float _deepEnd;
        float _mainLoStart;
        float _mainLoEnd;
        float _mainHiStart;
        float _mainHiEnd;
        float _hiLoStart;
        float _hiLoEnd;
        float _hiHiStart;
        float _hiHiEnd;
        float _snowStart;
        float _snowEnd;
        float _heightFallOff;
        float _globalDensity;
        float _atmosphereDepth;
        float _PlanetOpacity;
        float _heightDensityAtViewer;

        struct Input
        {
            float3 sphereDirection;
            float3 vertexTint;
            float viewDistance;
            float terrainHeight;
            float steepness;
            float sunDot;
        };

        float Transition(float start, float end, float value)
        {
            float width = max(abs(end - start), 0.00001);
            float t = saturate((value - start) / width);
            return t * t * (3.0 - 2.0 * t);
        }

        float3 SampleTriplanar(sampler2D textureSampler, float3 position, float3 weights)
        {
            float3 x = tex2D(textureSampler, position.zy).rgb;
            float3 y = tex2D(textureSampler, position.xz).rgb;
            float3 z = tex2D(textureSampler, position.xy).rgb;
            return x * weights.x + y * weights.y + z * weights.z;
        }

        void vert(inout appdata_full vertex, out Input output)
        {
            UNITY_INITIALIZE_OUTPUT(Input, output);
            float luminance = dot(vertex.color.rgb, float3(0.299, 0.587, 0.114));
            float3 saturated = lerp(luminance.xxx, vertex.color.rgb, _saturation);
            output.vertexTint = (saturated - _tintColor.rgb * _tintColor.a) * _contrast + _tintColor.rgb * _tintColor.a;
            output.sphereDirection = normalize(float3(vertex.texcoord.xy, vertex.texcoord1.x));
            output.viewDistance = -UnityObjectToViewPos(vertex.vertex).z;
            output.terrainHeight = vertex.color.a;
            output.steepness = saturate(vertex.texcoord1.y * _steepPower);
            output.sunDot = dot(_sunLightDirection.xyz, output.sphereDirection);
        }

        void surf(Input input, inout SurfaceOutput output)
        {
            float deepWeight = 1.0 - Transition(_deepStart, _deepEnd, input.terrainHeight);
            float mainWeight = Transition(_mainLoStart, _mainLoEnd, input.terrainHeight) - Transition(_mainHiStart, _mainHiEnd, input.terrainHeight);
            float highWeight = Transition(_hiLoStart, _hiLoEnd, input.terrainHeight) - Transition(_hiHiStart, _hiHiEnd, input.terrainHeight);
            float snowWeight = Transition(_snowStart, _snowEnd, input.terrainHeight);

            float3 axisWeights = abs(input.sphereDirection);
            float3 nearPosition = input.sphereDirection * _texTiling;
            float3 nearTexture =
                SampleTriplanar(_deepTex, nearPosition, axisWeights) * deepWeight +
                SampleTriplanar(_mainTex, nearPosition, axisWeights) * mainWeight +
                SampleTriplanar(_highTex, nearPosition, axisWeights) * highWeight +
                SampleTriplanar(_snowTex, nearPosition, axisWeights) * snowWeight;

            float3 farTexture =
                SampleTriplanar(_deepMultiTex, input.sphereDirection * _deepMultiFactor, axisWeights) * deepWeight +
                SampleTriplanar(_mainMultiTex, input.sphereDirection * _mainMultiFactor, axisWeights) * mainWeight +
                SampleTriplanar(_highMultiTex, input.sphereDirection * _highMultiFactor, axisWeights) * highWeight +
                SampleTriplanar(_snowMultiTex, input.sphereDirection * _snowMultiFactor, axisWeights) * snowWeight;

            float groundBlend = Transition(_groundTexStart, _groundTexEnd, input.viewDistance);
            float3 nearColor = lerp(input.vertexTint, input.vertexTint * nearTexture, _texPower);
            float3 farColor = lerp(input.vertexTint, input.vertexTint * farTexture, _multiPower);
            float3 albedo = lerp(nearColor, farColor, groundBlend);

            float steepFade = 1.0 - Transition(_steepTexStart, _steepTexEnd, input.viewDistance);
            float steepBlend = input.steepness * steepFade;
            float3 steepTexture = SampleTriplanar(_steepTex, input.sphereDirection * _steepTiling, axisWeights);
            albedo = lerp(albedo, steepTexture, steepBlend);

            float3 rampFog = tex2D(_fogColorRamp, float2(input.sunDot, 0.5)).rgb;
            float aerialFog = saturate(1.0 - exp(input.viewDistance * _globalDensity * _heightDensityAtViewer));
            albedo = lerp(albedo, rampFog, aerialFog);

            output.Albedo = albedo;
            output.Normal = float3(0.0, 0.0, 1.0);
            output.Emission = 0.0;
            output.Specular = 0.0;
            output.Gloss = 0.0;
            output.Alpha = _PlanetOpacity;
        }
        ENDCG
    }

    Fallback "Diffuse"
}
