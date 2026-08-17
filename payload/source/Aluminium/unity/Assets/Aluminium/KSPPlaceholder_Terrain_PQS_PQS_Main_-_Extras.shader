Shader "Metal/Terrain/PQS/PQS Main - Extras"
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
        _lowBumpMap("Low Bump Map", 2D) = "bump" {}
        _lowNearTiling("Low Near Tiling", Float) = 1000
        _lowMultiFactor("Low Far Tiling", Float) = 10
        _lowBumpNearTiling("Low Bump Near Tiling", Float) = 1
        _lowBumpFarTiling("Low Bump Far Tiling", Float) = 1
        _midTex("Mid Texture", 2D) = "white" {}
        _midBumpMap("Mid Bump Map", 2D) = "bump" {}
        _midNearTiling("Mid Near Tiling", Float) = 1000
        _midMultiFactor("Mid Far Tiling", Float) = 10
        _midBumpNearTiling("Mid Bump Near Tiling", Float) = 1
        _midBumpFarTiling("Mid Bump Far Tiling", Float) = 1
        _highTex("High Texture", 2D) = "white" {}
        _highBumpMap("High Bump Map", 2D) = "bump" {}
        _highNearTiling("High Near Tiling", Float) = 1000
        _highMultiFactor("High Far Tiling", Float) = 10
        _highBumpNearTiling("High Bump Near Tiling", Float) = 1
        _highBumpFarTiling("High Bump Far Tiling", Float) = 1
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
        #include "UnityCG.cginc"

        sampler2D _lowTex, _midTex, _highTex, _steepTex;
        sampler2D _lowBumpMap, _midBumpMap, _highBumpMap, _steepBumpMap, _fogColorRamp;
        float4 _tintColor, _sunLightDirection;
        float _saturation, _contrast, _powerNear, _powerFar;
        float _groundTexStart, _groundTexEnd, _steepPower, _steepTexStart, _steepTexEnd;
        float _steepNearTiling, _steepTiling;
        float _lowNearTiling, _lowMultiFactor, _lowBumpNearTiling, _lowBumpFarTiling;
        float _midNearTiling, _midMultiFactor, _midBumpNearTiling, _midBumpFarTiling;
        float _highNearTiling, _highMultiFactor, _highBumpNearTiling, _highBumpFarTiling;
        float _lowStart, _lowEnd, _highStart, _highEnd;
        float _globalDensity, _PlanetOpacity, _oceanFogDistance;
        float _heightDensityAtViewer, _cameraAltitude;

        struct Input
        {
            float3 texturePosition;
            float3 axisWeights;
            float3 vertexTint;
            float viewDistance;
            float groundBlend;
            float slope;
            float terrainHeight;
            float sunDot;
            float pqsHeight;
        };

        float Transition(float start, float end, float value)
        {
            float t = saturate((value - start) / max(abs(end - start), 0.00001));
            return t * t * (3.0 - 2.0 * t);
        }

        float3 SampleTriplanar(sampler2D textureSampler, float3 position, float3 weights)
        {
            return tex2D(textureSampler, position.xy).rgb * weights.z +
                   tex2D(textureSampler, position.zy).rgb * weights.x +
                   tex2D(textureSampler, position.zx).rgb * weights.y;
        }

        float3 SampleTriplanarNormal(sampler2D textureSampler, float3 position, float3 weights)
        {
            return UnpackNormal(tex2D(textureSampler, position.xy)) * weights.z +
                   UnpackNormal(tex2D(textureSampler, position.zy)) * weights.x +
                   UnpackNormal(tex2D(textureSampler, position.zx)) * weights.y;
        }

        void vert(inout appdata_full vertex, out Input output)
        {
            UNITY_INITIALIZE_OUTPUT(Input, output);
            float luminance = dot(vertex.color.rgb, float3(0.299, 0.587, 0.114));
            float3 saturated = lerp(luminance.xxx, vertex.color.rgb, _saturation);
            output.vertexTint = (saturated - _tintColor.rgb * _tintColor.a) * _contrast + _tintColor.rgb * _tintColor.a;
            float3 sphereDirection = normalize(float3(vertex.texcoord.xy, vertex.texcoord1.x));
            output.texturePosition = mul((float3x3)unity_ObjectToWorld, vertex.vertex.xyz) * 0.00001;
            output.axisWeights = abs(sphereDirection);
            output.viewDistance = -UnityObjectToViewPos(vertex.vertex).z;
            output.groundBlend = Transition(_groundTexStart, _groundTexEnd, output.viewDistance);
            output.slope = vertex.texcoord1.y;
            output.terrainHeight = vertex.color.a;
            output.pqsHeight = vertex.texcoord3.x;
            output.sunDot = dot(_sunLightDirection.xyz, sphereDirection);
        }

        void surf(Input input, inout SurfaceOutput output)
        {
            float lowBlend = Transition(_lowStart, _lowEnd, input.terrainHeight);
            float highBlend = Transition(_highStart, _highEnd, input.terrainHeight);
            float3 biomeWeights = float3(1.0 - lowBlend, lowBlend - highBlend, highBlend);
            float nearFactor = (1.0 - input.groundBlend) * _powerNear;
            float farFactor = input.groundBlend * _powerFar;

            float3 nearColour =
                SampleTriplanar(_lowTex, input.texturePosition * _lowNearTiling, input.axisWeights) * biomeWeights.x +
                SampleTriplanar(_midTex, input.texturePosition * _midNearTiling, input.axisWeights) * biomeWeights.y +
                SampleTriplanar(_highTex, input.texturePosition * _highNearTiling, input.axisWeights) * biomeWeights.z;
            float3 farColour =
                SampleTriplanar(_lowTex, input.texturePosition * _lowMultiFactor, input.axisWeights) * biomeWeights.x +
                SampleTriplanar(_midTex, input.texturePosition * _midMultiFactor, input.axisWeights) * biomeWeights.y +
                SampleTriplanar(_highTex, input.texturePosition * _highMultiFactor, input.axisWeights) * biomeWeights.z;
            float3 detail = nearColour * nearFactor + farColour * farFactor;
            float3 albedo = lerp(input.vertexTint, input.vertexTint * detail, nearFactor + farFactor);

            float3 nearNormal =
                SampleTriplanarNormal(_lowBumpMap, input.texturePosition * _lowBumpNearTiling, input.axisWeights) * biomeWeights.x +
                SampleTriplanarNormal(_midBumpMap, input.texturePosition * _midBumpNearTiling, input.axisWeights) * biomeWeights.y +
                SampleTriplanarNormal(_highBumpMap, input.texturePosition * _highBumpNearTiling, input.axisWeights) * biomeWeights.z;
            float3 farNormal =
                SampleTriplanarNormal(_lowBumpMap, input.texturePosition * _lowBumpFarTiling, input.axisWeights) * biomeWeights.x +
                SampleTriplanarNormal(_midBumpMap, input.texturePosition * _midBumpFarTiling, input.axisWeights) * biomeWeights.y +
                SampleTriplanarNormal(_highBumpMap, input.texturePosition * _highBumpFarTiling, input.axisWeights) * biomeWeights.z;
            float3 terrainNormal = nearNormal * nearFactor + farNormal * farFactor;

            float steepFade = 1.0 - Transition(_steepTexStart, _steepTexEnd, input.viewDistance);
            float steepBlend = saturate(input.slope * _steepPower) * steepFade;
            float nearSteepAmount = steepBlend * (1.0 - input.groundBlend);
            float farSteepAmount = steepBlend * input.groundBlend;
            albedo = lerp(albedo, SampleTriplanar(_steepTex, input.texturePosition * _steepNearTiling, input.axisWeights), nearSteepAmount);
            albedo = lerp(albedo, SampleTriplanar(_steepTex, input.texturePosition * _steepTiling, input.axisWeights), farSteepAmount);
            terrainNormal = lerp(terrainNormal, SampleTriplanarNormal(_steepBumpMap, input.texturePosition * _steepNearTiling, input.axisWeights), nearSteepAmount);
            terrainNormal = lerp(terrainNormal, SampleTriplanarNormal(_steepBumpMap, input.texturePosition * _steepTiling, input.axisWeights), farSteepAmount);

            float fogAmount = max(1.0 - exp(input.viewDistance * _globalDensity * _heightDensityAtViewer), 0.0);
            albedo = lerp(albedo, tex2D(_fogColorRamp, float2(input.sunDot, 0.75)).rgb, fogAmount);
            if (_cameraAltitude <= 0.0)
                albedo = lerp(albedo, tex2D(_fogColorRamp, float2(-input.pqsHeight, 0.25)).rgb,
                    saturate(input.viewDistance / max(_oceanFogDistance, 0.00001)));

            output.Albedo = albedo;
            output.Normal = normalize(terrainNormal);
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
