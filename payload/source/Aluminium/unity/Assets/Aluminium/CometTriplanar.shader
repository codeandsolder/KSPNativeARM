Shader "Metal/Comet Triplanar"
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
        _lowTex("Texture (RGB-diffuse A-smoothness)", 2D) = "white" {}
        _lowNearTiling("Near Tiling", Float) = 1000
        _lowMultiFactor("Far Tiling", Float) = 10
        _BumpMap("_BumpMap", 2D) = "bump" {}
        _specularColor("Specular Color", Color) = (0.2, 0.2, 0.2, 0.2)
        _alpha("Alpha", Float) = 1
    }

    SubShader
    {
        Tags { "RenderType" = "Opaque" }

        CGPROGRAM
        #pragma target 3.0
        #pragma surface surf StandardSpecular vertex:vert nometa
        #include "UnityCG.cginc"

        sampler2D _lowTex;
        sampler2D _BumpMap;
        float _saturation;
        float _contrast;
        float4 _tintColor;
        float _power;
        float _powerNear;
        float _powerFar;
        float _groundTexStart;
        float _groundTexEnd;
        float _lowNearTiling;
        float _lowMultiFactor;
        float4 _specularColor;
        float4 _cometOriginOffset;

        struct Input
        {
            float3 worldPos;
            float3 geomNormal;
            float viewDistance;
            float3 vertexTint;
        };

        void vert(inout appdata_full vertex, out Input output)
        {
            UNITY_INITIALIZE_OUTPUT(Input, output);
            output.geomNormal = normalize(UnityObjectToWorldNormal(vertex.normal));
            output.viewDistance = -UnityObjectToViewPos(vertex.vertex).z;
            float luminance = dot(vertex.color.rgb, float3(0.299, 0.587, 0.114));
            float3 saturated = lerp(luminance.xxx, vertex.color.rgb, _saturation);
            output.vertexTint = (saturated - _tintColor.rgb * _tintColor.a) * _contrast +
                _tintColor.rgb * _tintColor.a;
        }

        float3 TriplanarWeights(float3 normal)
        {
            float3 weights = pow(max(abs(normal), 0.00001), 10.0);
            return weights / (weights.x + weights.y + weights.z);
        }

        float4 TriplanarColour(float3 position, float3 weights)
        {
            return tex2D(_lowTex, position.xy) * weights.z +
                tex2D(_lowTex, position.zy) * weights.x +
                tex2D(_lowTex, position.zx) * weights.y;
        }

        void TriplanarNormalSamples(float3 position, out float3 x, out float3 y, out float3 z)
        {
            x = UnpackNormal(tex2D(_BumpMap, position.zy));
            y = UnpackNormal(tex2D(_BumpMap, position.xz));
            z = UnpackNormal(tex2D(_BumpMap, position.xy));
        }

        float3 ReorientProjection(float3 geometricNormal, float3 sampledNormal, int axis)
        {
            float3 signedSample = sampledNormal * float3(-1.0, -1.0, 1.0);
            float denominator;
            float3 basis;
            if (axis == 0)
            {
                denominator = abs(geometricNormal.x) + 1.0;
                basis = float3(geometricNormal.z, geometricNormal.y, denominator);
            }
            else if (axis == 1)
            {
                denominator = abs(geometricNormal.y) + 1.0;
                basis = float3(geometricNormal.x, geometricNormal.z, denominator);
            }
            else
            {
                denominator = abs(geometricNormal.z) + 1.0;
                basis = float3(geometricNormal.x, geometricNormal.y, denominator);
            }

            float3 projected = -signedSample + basis * dot(basis, signedSample) / denominator;
            if (axis == 0)
                return float3(sign(geometricNormal.x) * projected.z, projected.y, projected.x);
            if (axis == 1)
                return float3(projected.x, sign(geometricNormal.y) * projected.z, projected.y);
            return float3(projected.x, projected.y, sign(geometricNormal.z) * projected.z);
        }

        void surf(Input input, inout SurfaceOutputStandardSpecular output)
        {
            float3 position = input.worldPos - _cometOriginOffset.xyz;
            float3 weights = TriplanarWeights(input.geomNormal);
            float farBlend = smoothstep(_groundTexStart, _groundTexEnd, input.viewDistance);
            float nearFactor = (1.0 - farBlend) * _powerNear;
            float farFactor = farBlend * _powerFar;
            float divisor = nearFactor + farFactor;

            float3 nearX;
            float3 nearY;
            float3 nearZ;
            float3 farX;
            float3 farY;
            float3 farZ;
            TriplanarNormalSamples(position * _lowNearTiling, nearX, nearY, nearZ);
            TriplanarNormalSamples(position * _lowMultiFactor, farX, farY, farZ);
            float3 xNormal = nearX * nearFactor + farX * farFactor;
            float3 yNormal = nearY * nearFactor + farY * farFactor;
            float3 zNormal = nearZ * nearFactor + farZ * farFactor;
            float3 terrainNormal = normalize(
                ReorientProjection(input.geomNormal, xNormal, 0) * weights.x +
                ReorientProjection(input.geomNormal, yNormal, 1) * weights.y +
                ReorientProjection(input.geomNormal, zNormal, 2) * weights.z);

            float4 terrain = (
                TriplanarColour(position * _lowNearTiling, weights) * nearFactor +
                TriplanarColour(position * _lowMultiFactor, weights) * farFactor) / divisor;
            output.Albedo = lerp(input.vertexTint, input.vertexTint * terrain.rgb, _power);
            output.Normal = terrainNormal;
            output.Specular = _specularColor.rgb;
            output.Smoothness = terrain.a;
            output.Occlusion = 1.0;
            output.Alpha = 1.0;
        }
        ENDCG
    }

    Fallback "Standard"
}
