Shader "Metal/Terrain/PQS/PQS Triplanar Zoom Rotation"
{
    Properties
    {
        _factor("Factor", Float) = 10
        _factorBlendWidth("Factor Blend Width", Range(0, 0.5)) = 0.1
        _factorRotation("Factor Rotation", Float) = 30
        _saturation("Saturation", Float) = 1
        _contrast("Contrast", Float) = 1
        _tintColor("Colour Unsaturation (A = Factor)", Color) = (1, 1, 1, 0)
        _specularColor("Specular Color", Color) = (0.2, 0.2, 0.2, 0.2)
        _albedoBrightness("Brightness", Float) = 2
        _steepPower("Steep Blend", Float) = 1
        _steepTexStart("Steep Fade Start", Float) = 20000
        _steepTexEnd("Steep Fade End", Float) = 30000
        _steepTex("Steep Texture", 2D) = "white" {}
        _steepBumpMap("Steep Bump Map", 2D) = "bump" {}
        _steepNearTiling("Steep Near Tiling", Float) = 1
        _steepTiling("Steep Far Tiling", Float) = 1
        _lowTex("Low Texture", 2D) = "white" {}
        _lowTiling("Low Tiling", Float) = 100000
        _midTex("Mid Texture", 2D) = "white" {}
        _midTiling("Mid Tiling", Float) = 100000
        _midBumpMap("Mid Bump Map", 2D) = "bump" {}
        _midBumpTiling("Mid Bump Tiling", Float) = 100000
        _highTex("High Texture", 2D) = "white" {}
        _highTiling("High Tiling", Float) = 100000
        _lowStart("Low Transition Start", Float) = 0
        _lowEnd("Low Transition End", Float) = 0.3
        _highStart("High Transition Start", Float) = 0.8
        _highEnd("High Transition End", Float) = 1
        _globalDensity("AP Global Density", Float) = 1
        _fogColorRamp("FogColorRamp", 2D) = "white" {}
        [HideInInspector] _PlanetOpacity("PlanetOpacity", Float) = 1
        _oceanFogDistance("Ocean Fog Dist", Float) = 1000
    }

    SubShader
    {
        Tags { "RenderType" = "Opaque" "Queue" = "Geometry" }
        CGPROGRAM
        #pragma target 3.5
        #pragma surface surf StandardSpecular vertex:vert fullforwardshadows addshadow
        #pragma multi_compile LOW_TEXTURING_OFF LOW_TEXTURING_ON
        #pragma multi_compile HIGH_TEXTURING_OFF HIGH_TEXTURING_ON
        #pragma multi_compile STEEP_TEXTURING_OFF STEEP_TEXTURING_ON
        #pragma multi_compile AERIAL_OFF AERIAL_ON

        #include "UnityCG.cginc"

        sampler2D _lowTex;
        sampler2D _midTex;
        sampler2D _highTex;
        sampler2D _midBumpMap;
        sampler2D _steepTex;
        sampler2D _steepBumpMap;
        sampler2D _fogColorRamp;

        float4 _tintColor;
        float4 _specularColor;
        float4 _floatingOriginOffset;
        float4 _sunLightDirection;
        float _factor;
        float _factorBlendWidth;
        float _factorRotation;
        float _saturation;
        float _contrast;
        float _albedoBrightness;
        float _steepPower;
        float _steepTexStart;
        float _steepTexEnd;
        float _steepNearTiling;
        float _steepTiling;
        float _lowTiling;
        float _midTiling;
        float _midBumpTiling;
        float _highTiling;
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

        float2 RotateUV(float2 uv, float angle)
        {
            float s;
            float c;
            sincos(angle, s, c);
            return float2(c * uv.x - s * uv.y, s * uv.x + c * uv.y);
        }

        float3 TriplanarWeights(float3 normal)
        {
            float3 weights = pow(max(abs(normal), 0.00001), 10.0);
            return weights / max(weights.x + weights.y + weights.z, 0.00001);
        }

        float4 SampleTriplanar(sampler2D textureSampler, float3 position, float3 weights, float angle)
        {
            float4 x = tex2D(textureSampler, RotateUV(position.zy, angle));
            float4 y = tex2D(textureSampler, RotateUV(position.xz, angle));
            float4 z = tex2D(textureSampler, RotateUV(position.xy, angle));
            return x * weights.x + y * weights.y + z * weights.z;
        }

        float3 SampleWorldNormal(sampler2D textureSampler, float3 position, float3 weights, float3 geometricNormal, float angle)
        {
            float3 x = UnpackNormal(tex2D(textureSampler, RotateUV(position.zy, angle)));
            float3 y = UnpackNormal(tex2D(textureSampler, RotateUV(position.xz, angle)));
            float3 z = UnpackNormal(tex2D(textureSampler, RotateUV(position.xy, angle)));
            float3 sx = float3(x.z * sign(geometricNormal.x), x.y, x.x);
            float3 sy = float3(y.x, y.z * sign(geometricNormal.y), y.y);
            float3 sz = float3(z.x, z.y, z.z * sign(geometricNormal.z));
            return normalize(sx * weights.x + sy * weights.y + sz * weights.z);
        }

        void ZoomLevels(float distanceToCamera, out float nearScale, out float farScale, out float blend, out float nearAngle, out float farAngle)
        {
            float zoomFactor = max(_factor, 1.0001);
            nearScale = 1.0;
            float level = 0.0;
            [unroll] for (int index = 0; index < 15; ++index)
            {
                if (nearScale * zoomFactor >= max(distanceToCamera, 1.0)) break;
                nearScale *= zoomFactor;
                level += 1.0;
            }
            farScale = nearScale * zoomFactor;
            float ratio = distanceToCamera / nearScale;
            blend = smoothstep(zoomFactor * _factorBlendWidth, zoomFactor * (1.0 - _factorBlendWidth), ratio);
            nearAngle = radians(_factorRotation * level);
            farAngle = radians(_factorRotation * (level + 1.0));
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

        void surf(Input input, inout SurfaceOutputStandardSpecular output)
        {
            float lowBlend = Transition(_lowStart, _lowEnd, input.terrainHeight);
            float highBlend = Transition(_highStart, _highEnd, input.terrainHeight);
            float3 biomeWeights = float3(1.0 - lowBlend, lowBlend - highBlend, highBlend);

            float nearScale;
            float farScale;
            float zoomBlend;
            float nearAngle;
            float farAngle;
            ZoomLevels(input.viewDistance, nearScale, farScale, zoomBlend, nearAngle, farAngle);

            float3 absolutePosition = (input.worldPos + _floatingOriginOffset.xyz) * 0.00001;
            float3 geometricNormal = normalize(input.geomNormal);
            float3 axisWeights = TriplanarWeights(geometricNormal);

            float4 nearColor = SampleTriplanar(_midTex, absolutePosition * (_midTiling / nearScale), axisWeights, nearAngle) * biomeWeights.y;
            float4 farColor = SampleTriplanar(_midTex, absolutePosition * (_midTiling / farScale), axisWeights, farAngle) * biomeWeights.y;
            #if defined(LOW_TEXTURING_ON)
                nearColor += SampleTriplanar(_lowTex, absolutePosition * (_lowTiling / nearScale), axisWeights, nearAngle) * biomeWeights.x;
                farColor += SampleTriplanar(_lowTex, absolutePosition * (_lowTiling / farScale), axisWeights, farAngle) * biomeWeights.x;
            #endif
            #if defined(HIGH_TEXTURING_ON)
                nearColor += SampleTriplanar(_highTex, absolutePosition * (_highTiling / nearScale), axisWeights, nearAngle) * biomeWeights.z;
                farColor += SampleTriplanar(_highTex, absolutePosition * (_highTiling / farScale), axisWeights, farAngle) * biomeWeights.z;
            #endif

            float3 nearMidNormal = SampleWorldNormal(_midBumpMap, absolutePosition * (_midBumpTiling / nearScale), axisWeights, geometricNormal, nearAngle);
            float3 farMidNormal = SampleWorldNormal(_midBumpMap, absolutePosition * (_midBumpTiling / farScale), axisWeights, geometricNormal, farAngle);
            float3 nearNormal = normalize(lerp(geometricNormal, nearMidNormal, saturate(biomeWeights.y)));
            float3 farNormal = normalize(lerp(geometricNormal, farMidNormal, saturate(biomeWeights.y)));

            float4 terrainColor = lerp(nearColor, farColor, zoomBlend);
            float3 terrainNormal = normalize(lerp(nearNormal, farNormal, zoomBlend));

            #if defined(STEEP_TEXTURING_ON)
                float steepFade = 1.0 - Transition(_steepTexStart, _steepTexEnd, input.viewDistance);
                float steepBlend = saturate(input.slope * _steepPower) * steepFade;
                float3 steepWeights = abs(input.sphereDirection);
                steepWeights /= max(steepWeights.x + steepWeights.y + steepWeights.z, 0.00001);
                float4 nearSteep = SampleTriplanar(_steepTex, input.sphereDirection * _steepNearTiling, steepWeights, 0.0);
                float4 farSteep = SampleTriplanar(_steepTex, input.sphereDirection * _steepTiling, steepWeights, 0.0);
                float3 nearSteepNormal = SampleWorldNormal(_steepBumpMap, input.sphereDirection * _steepNearTiling, steepWeights, geometricNormal, 0.0);
                float3 farSteepNormal = SampleWorldNormal(_steepBumpMap, input.sphereDirection * _steepTiling, steepWeights, geometricNormal, 0.0);
                terrainColor = lerp(terrainColor, lerp(nearSteep, farSteep, zoomBlend), steepBlend);
                terrainNormal = normalize(lerp(terrainNormal, lerp(nearSteepNormal, farSteepNormal, zoomBlend), steepBlend));
            #endif

            float3 albedo = input.vertexTint * terrainColor.rgb;
            float alpha = _PlanetOpacity;
            #if defined(AERIAL_ON)
                float3 fogColor = tex2D(_fogColorRamp, float2(input.sunDot, 0.75)).rgb;
                float fogAmount = saturate(1.0 - exp(input.viewDistance * _globalDensity * _heightDensityAtViewer));
                albedo = lerp(albedo, fogColor, fogAmount);
                if (_cameraAltitude <= 0.0)
                {
                    float oceanDistance = input.viewDistance / max(_oceanFogDistance, 0.00001);
                    float3 oceanFog = tex2D(_fogColorRamp, float2(-input.pqsHeight, 0.25)).rgb;
                    albedo = lerp(albedo, oceanFog, saturate(oceanDistance));
                    alpha = lerp(alpha, 1.0, max(saturate(oceanDistance * 0.5) - 0.01, 0.0));
                }
            #endif

            float3 tangentNormal = float3(dot(terrainNormal, input.worldTangent), dot(terrainNormal, input.worldBinormal), dot(terrainNormal, geometricNormal));
            output.Albedo = albedo * _albedoBrightness;
            output.Normal = normalize(tangentNormal);
            output.Specular = _specularColor.rgb;
            // Stock and Parallax both carry the blended diffuse alpha through as
            // the terrain's per-pixel specular/smoothness mask.
            output.Smoothness = saturate(terrainColor.a);
            output.Occlusion = 1.0;
            output.Emission = 0.0;
            output.Alpha = alpha;
        }
        ENDCG
    }

    Fallback "Diffuse"
}
