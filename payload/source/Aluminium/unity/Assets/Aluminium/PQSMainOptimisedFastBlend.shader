Shader "Metal/Terrain/PQS/PQS Main - Optimised With Fast Blend"
{
    Properties
    {
        _saturation("Saturation", Float) = 1
        _contrast("Contrast", Float) = 1
        _tintColor("Colour Unsaturation (A = Factor)", Color) = (1, 1, 1, 0)
        _powerNear("Near Blend", Float) = 0.5
        _powerFar("Far Blend", Float) = 0.5
        _groundTexStart("NearFar Start", Float) = 2000
        _groundTexEnd("NearFar End", Float) = 10000
        _steepPower("Steep Blend", Float) = 1
        _steepTexStart("Steep Fade Start", Float) = 20000
        _steepTexEnd("Steep Fade End", Float) = 30000
        _steepTex("Steep Texture", 2D) = "white" {}
        _steepBumpMap("Steep Bump Map", 2D) = "bump" {}
        _steepNearTiling("Steep Near Tiling", Float) = 1
        _steepTiling("Steep Far Tiling", Float) = 1
        _lowTex("Low Texture", 2D) = "white" {}
        _lowNearTiling("Low Near Tiling", Float) = 1000
        _lowMultiFactor("Low Far Tiling", Float) = 10
        _midTex("Mid Texture", 2D) = "white" {}
        _midBumpMap("Mid Bump Map", 2D) = "bump" {}
        _midNearTiling("Mid Near Tiling", Float) = 1000
        _midMultiFactor("Mid Far Tiling", Float) = 10
        _midBumpNearTiling("Mid Bump Near Tiling", Float) = 1
        _highTex("High Texture", 2D) = "white" {}
        _highNearTiling("High Near Tiling", Float) = 1000
        _highMultiFactor("High Far Tiling", Float) = 10
        _lowStart("Low Transition Start", Float) = 0
        _lowEnd("Low Transition End", Float) = 0.3
        _highStart("High Transition Start", Float) = 0.8
        _highEnd("High Transition End", Float) = 1
        _globalDensity("AP Global Density", Float) = 1
        _fogColorRamp("FogColorRamp", 2D) = "white" {}
        _PlanetOpacity("PlanetOpacity", Float) = 1
        _oceanFogDistance("Ocean Fog Dist", Float) = 1000
    }

    SubShader
    {
        Tags { "RenderType" = "Opaque" "Queue" = "Geometry" }

        CGPROGRAM
        #pragma target 3.5
        #pragma surface surf Lambert vertex:vert fullforwardshadows addshadow
        #define KSP_FAST_BLEND 1

        #include "UnityCG.cginc"

        sampler2D _lowTex;
        sampler2D _midTex;
        sampler2D _highTex;
        sampler2D _midBumpMap;
        sampler2D _steepTex;
        sampler2D _steepBumpMap;
        sampler2D _fogColorRamp;

        float4 _tintColor;
        float4 _floatingOriginOffset;
        float4 _sunLightDirection;
        float _saturation;
        float _contrast;
        float _powerNear;
        float _powerFar;
        float _groundTexStart;
        float _groundTexEnd;
        float _steepPower;
        float _steepTexStart;
        float _steepTexEnd;
        float _steepNearTiling;
        float _steepTiling;
        float _lowNearTiling;
        float _lowMultiFactor;
        float _midNearTiling;
        float _midMultiFactor;
        float _midBumpNearTiling;
        float _highNearTiling;
        float _highMultiFactor;
        float _lowStart;
        float _lowEnd;
        float _highStart;
        float _highEnd;
        float _globalDensity;
        float _PlanetOpacity;
        float _oceanFogDistance;
        float _heightDensityAtViewer;
        float _cameraAltitude;

        struct Input
        {
            float3 worldPos;
            float3 sphereDirection;
            float3 vertexTint;
            float3 geomNormal;
            float3 worldTangent;
            float3 worldBinormal;
            float viewDistance;
            float slope;
            float terrainHeight;
            float sunDot;
            float pqsHeight;
        };

        float Transition(float start, float end, float value)
        {
            float width = max(abs(end - start), 0.00001);
            float t = saturate((value - start) / width);
            return t * t * (3.0 - 2.0 * t);
        }

        float3 TriplanarWeights(float3 normal)
        {
            #if KSP_FAST_BLEND
                float3 weights = pow(max(abs(normal), 0.00001), 20.0);
                return weights / max(weights.x + weights.y + weights.z, 0.00001);
            #else
                return abs(normal);
            #endif
        }

        float3 SampleTriplanar(sampler2D textureSampler, float3 position, float3 weights)
        {
            float3 x = tex2D(textureSampler, position.zy).rgb;
            float3 y = tex2D(textureSampler, position.xz).rgb;
            float3 z = tex2D(textureSampler, position.xy).rgb;
            return x * weights.x + y * weights.y + z * weights.z;
        }

        float3 SampleTerrainNormal(sampler2D textureSampler, float3 position, float3 weights, float3 geometricNormal)
        {
            float3 x = UnpackNormal(tex2D(textureSampler, position.zy));
            float3 y = UnpackNormal(tex2D(textureSampler, position.xz));
            float3 z = UnpackNormal(tex2D(textureSampler, position.xy));
            #if KSP_FAST_BLEND
                float3 sx = float3(x.z * sign(geometricNormal.x), x.y, x.x);
                float3 sy = float3(y.x, y.z * sign(geometricNormal.y), y.y);
                float3 sz = float3(z.x, z.y, z.z * sign(geometricNormal.z));
                return normalize(sx * weights.x + sy * weights.y + sz * weights.z);
            #else
                return normalize(x * weights.x + y * weights.y + z * weights.z);
            #endif
        }

        void vert(inout appdata_full vertex, out Input output)
        {
            UNITY_INITIALIZE_OUTPUT(Input, output);
            float luminance = dot(vertex.color.rgb, float3(0.299, 0.587, 0.114));
            float3 saturated = lerp(luminance.xxx, vertex.color.rgb, _saturation);
            output.vertexTint = (saturated - _tintColor.rgb * _tintColor.a) * _contrast + _tintColor.rgb * _tintColor.a;
            output.sphereDirection = normalize(float3(vertex.texcoord.xy, vertex.texcoord1.x));
            output.viewDistance = -UnityObjectToViewPos(vertex.vertex).z;
            output.slope = vertex.texcoord1.y;
            output.terrainHeight = vertex.color.a;
            output.pqsHeight = vertex.texcoord3.x;
            output.sunDot = dot(_sunLightDirection.xyz, output.sphereDirection);
            output.geomNormal = UnityObjectToWorldNormal(vertex.normal);
            output.worldTangent = normalize(UnityObjectToWorldDir(vertex.tangent.xyz));
            output.worldBinormal = normalize(cross(output.geomNormal, output.worldTangent) * vertex.tangent.w * unity_WorldTransformParams.w);
        }

        void surf(Input input, inout SurfaceOutput output)
        {
            float lowBlend = Transition(_lowStart, _lowEnd, input.terrainHeight);
            float highBlend = Transition(_highStart, _highEnd, input.terrainHeight);
            float3 biomeWeights = float3(1.0 - lowBlend, lowBlend - highBlend, highBlend);

            float groundBlend = Transition(_groundTexStart, _groundTexEnd, input.viewDistance);
            float nearFactor = (1.0 - groundBlend) * _powerNear;
            float farFactor = groundBlend * _powerFar;
            float textureStrength = nearFactor + farFactor;

            float3 absolutePosition = (input.worldPos + _floatingOriginOffset.xyz) * 0.00001;
            float3 geometricNormal = normalize(input.geomNormal);
            float3 axisWeights = TriplanarWeights(geometricNormal);
            float3 nearTexture =
                SampleTriplanar(_lowTex, absolutePosition * _lowNearTiling, axisWeights) * biomeWeights.x +
                SampleTriplanar(_midTex, absolutePosition * _midNearTiling, axisWeights) * biomeWeights.y +
                SampleTriplanar(_highTex, absolutePosition * _highNearTiling, axisWeights) * biomeWeights.z;
            float3 farTexture =
                SampleTriplanar(_lowTex, absolutePosition * _lowMultiFactor, axisWeights) * biomeWeights.x +
                SampleTriplanar(_midTex, absolutePosition * _midMultiFactor, axisWeights) * biomeWeights.y +
                SampleTriplanar(_highTex, absolutePosition * _highMultiFactor, axisWeights) * biomeWeights.z;

            float3 weightedTexture = nearTexture * nearFactor + farTexture * farFactor;
            float3 albedo = lerp(input.vertexTint, input.vertexTint * weightedTexture, textureStrength);

            float3 terrainNormal = SampleTerrainNormal(_midBumpMap, absolutePosition * _midBumpNearTiling, axisWeights, geometricNormal);
            float steepFade = 1.0 - Transition(_steepTexStart, _steepTexEnd, input.viewDistance);
            float steepBlend = saturate(input.slope * _steepPower) * steepFade;
            float3 nearSteep = SampleTriplanar(_steepTex, absolutePosition * _steepNearTiling, axisWeights);
            float3 farSteep = SampleTriplanar(_steepTex, absolutePosition * _steepTiling, axisWeights);
            float3 nearSteepNormal = SampleTerrainNormal(_steepBumpMap, absolutePosition * _steepNearTiling, axisWeights, geometricNormal);
            float3 farSteepNormal = SampleTerrainNormal(_steepBumpMap, absolutePosition * _steepTiling, axisWeights, geometricNormal);
            albedo = lerp(albedo, nearSteep, steepBlend * (1.0 - groundBlend));
            albedo = lerp(albedo, farSteep, steepBlend * groundBlend);
            terrainNormal = normalize(lerp(terrainNormal, nearSteepNormal, steepBlend * (1.0 - groundBlend)));
            terrainNormal = normalize(lerp(terrainNormal, farSteepNormal, steepBlend * groundBlend));

            float3 aerialFog = tex2D(_fogColorRamp, float2(input.sunDot, 0.75)).rgb;
            float fogAmount = saturate(1.0 - exp(input.viewDistance * _globalDensity * _heightDensityAtViewer));
            albedo = lerp(albedo, aerialFog, fogAmount);
            if (_cameraAltitude <= 0.0)
            {
                float3 oceanFog = tex2D(_fogColorRamp, float2(-input.pqsHeight, 0.25)).rgb;
                albedo = lerp(albedo, oceanFog, saturate(input.viewDistance / max(_oceanFogDistance, 0.00001)));
            }

            #if KSP_FAST_BLEND
                float3 tangentNormal = float3(dot(terrainNormal, input.worldTangent), dot(terrainNormal, input.worldBinormal), dot(terrainNormal, geometricNormal));
                output.Normal = normalize(tangentNormal);
            #else
                output.Normal = terrainNormal;
            #endif
            output.Albedo = albedo;
            output.Emission = 0.0;
            output.Specular = 0.0;
            output.Gloss = 0.0;
            output.Alpha = _PlanetOpacity;
            if (_cameraAltitude <= 0.0)
                output.Alpha += (1.0 - _PlanetOpacity) * max(saturate(input.viewDistance / max(2.0 * _oceanFogDistance, 0.00001)) - 0.01, 0.0);
        }
        ENDCG
    }

    Fallback "Diffuse"
}
