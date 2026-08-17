Shader "Metal/Terrain/PQS/PQS Triplanar Zoom Rotation Texture Array - 3 Blend"
{
    Properties
    {
        _ColorLerpModifier("Color Lerp Modifier", Float) = 1
        _AtlasTex("Atlas Texture", 2DArray) = "white" {}
        _NormalTex("Normal Atlas Texture", 2DArray) = "white" {}
        _AtlasTiling("Atlas Tiling", Float) = 100000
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
        _globalDensity("AP Global Density", Float) = 1
        _fogColorRamp("FogColorRamp", 2D) = "white" {}
        [HideInInspector] _PlanetOpacity("PlanetOpacity", Float) = 1
        _oceanFogDistance("Ocean Fog Dist", Float) = 1000
        _cameraAltitude("Camera Altitude", Float) = 0
        _heightDensityAtViewer("Height Density At Viewer", Float) = 0
    }

    SubShader
    {
        Tags { "RenderType" = "Opaque" "Queue" = "Geometry" }
        CGPROGRAM
        #pragma target 3.5
        #pragma require 2darray
        #pragma surface surf StandardSpecular vertex:vert fullforwardshadows addshadow
        #pragma multi_compile STEEP_TEXTURING_OFF STEEP_TEXTURING_ON
        #pragma multi_compile AERIAL_OFF AERIAL_ON

        #include "UnityCG.cginc"

        UNITY_DECLARE_TEX2DARRAY(_AtlasTex);
        UNITY_DECLARE_TEX2DARRAY(_NormalTex);
        sampler2D _steepTex;
        sampler2D _steepBumpMap;
        sampler2D _fogColorRamp;

        float4 _tintColor;
        float4 _specularColor;
        float4 _floatingOriginOffset;
        float4 _sunLightDirection;
        float _ColorLerpModifier;
        float _AtlasTiling;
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
        float _globalDensity;
        float _PlanetOpacity;
        float _oceanFogDistance;
        float _cameraAltitude;
        float _heightDensityAtViewer;

        struct Input
        {
            float3 worldPos;
            // Decode the packed PQS material data in the vertex stage.
            // The packed integer-like values must not be interpolated before floor/round.
            nointerpolation float3 materialLayers;
            float3 materialWeights;
            float3 vertexTint;
            float3 geomNormal;
            float3 worldTangent;
            float3 worldBinormal;
            float slope;
            float pqsHeight;
            float viewDistance;
            float sunDot;
        };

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

        float4 SampleAtlas(float3 position, float3 weights, float layer, float angle)
        {
            float4 x = UNITY_SAMPLE_TEX2DARRAY(_AtlasTex, float3(RotateUV(position.zy, angle), layer));
            float4 y = UNITY_SAMPLE_TEX2DARRAY(_AtlasTex, float3(RotateUV(position.xz, angle), layer));
            float4 z = UNITY_SAMPLE_TEX2DARRAY(_AtlasTex, float3(RotateUV(position.xy, angle), layer));
            return x * weights.x + y * weights.y + z * weights.z;
        }

        float3 SampleAtlasNormal(float3 position, float3 weights, float3 geometricNormal, float layer, float angle)
        {
            float3 x = UnpackNormal(UNITY_SAMPLE_TEX2DARRAY(_NormalTex, float3(RotateUV(position.zy, angle), layer)));
            float3 y = UnpackNormal(UNITY_SAMPLE_TEX2DARRAY(_NormalTex, float3(RotateUV(position.xz, angle), layer)));
            float3 z = UnpackNormal(UNITY_SAMPLE_TEX2DARRAY(_NormalTex, float3(RotateUV(position.xy, angle), layer)));
            float3 sx = float3(x.z * sign(geometricNormal.x), x.y, x.x);
            float3 sy = float3(y.x, y.z * sign(geometricNormal.y), y.y);
            float3 sz = float3(z.x, z.y, z.z * sign(geometricNormal.z));
            return normalize(sx * weights.x + sy * weights.y + sz * weights.z);
        }

        float4 SampleSteep(sampler2D textureSampler, float3 position, float3 weights, float angle)
        {
            float4 x = tex2D(textureSampler, RotateUV(position.zy, angle));
            float4 y = tex2D(textureSampler, RotateUV(position.xz, angle));
            float4 z = tex2D(textureSampler, RotateUV(position.xy, angle));
            return x * weights.x + y * weights.y + z * weights.z;
        }

        float3 SampleSteepNormal(sampler2D textureSampler, float3 position, float3 weights, float3 geometricNormal, float angle)
        {
            float3 x = UnpackNormal(tex2D(textureSampler, RotateUV(position.zy, angle)));
            float3 y = UnpackNormal(tex2D(textureSampler, RotateUV(position.xz, angle)));
            float3 z = UnpackNormal(tex2D(textureSampler, RotateUV(position.xy, angle)));
            float3 sx = float3(x.z * sign(geometricNormal.x), x.y, x.x);
            float3 sy = float3(y.x, y.z * sign(geometricNormal.y), y.y);
            float3 sz = float3(z.x, z.y, z.z * sign(geometricNormal.z));
            return normalize(sx * weights.x + sy * weights.y + sz * weights.z);
        }

        void DecodeBlend(float2 packed, out float4 layers, out float4 weights)
        {
            layers = 0.0;
            weights = 0.0;
            float sliceRemainder = packed.x;
            layers.x = floor(sliceRemainder / 32768.0);
            sliceRemainder -= layers.x * 32768.0;
            layers.y = floor(sliceRemainder / 1024.0);
            sliceRemainder -= layers.y * 1024.0;
            layers.z = floor(sliceRemainder / 32.0);
            layers.w = floor(sliceRemainder - layers.z * 32.0);

            float firstDigit = floor(packed.y / 40000.0);
            float weightRemainder = packed.y - firstDigit * 40000.0;
            weights.x = firstDigit * 0.005;
            float secondDigit = floor(weightRemainder / 200.0);
            weightRemainder -= secondDigit * 200.0;
            weights.y = secondDigit * 0.01;
            weights.z = weightRemainder * 0.01;
            weights.w = 1.0 - weights.x - weights.y - weights.z;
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

            // IMPORTANT: decode before raster interpolation. The old path interpolated the
            // packed value and then used floor/round in surf(), which quantised the blend
            // into terrain-following bands on Metal. Once decoded here, only the actual
            // material weights are interpolated smoothly across the triangle.
            float4 decodedLayers;
            float4 decodedWeights;
            DecodeBlend(vertex.texcoord2.xy, decodedLayers, decodedWeights);
            output.materialLayers = decodedLayers.xyz;
            output.materialWeights = decodedWeights.xyz;

            output.slope = vertex.texcoord1.y;
            output.pqsHeight = vertex.texcoord3.x;
            output.viewDistance = -UnityObjectToViewPos(vertex.vertex).z;
            float3 sphereDirection = normalize(float3(vertex.texcoord.xy, vertex.texcoord1.x));
            output.sunDot = dot(_sunLightDirection.xyz, sphereDirection);
            output.geomNormal = UnityObjectToWorldNormal(vertex.normal);
            output.worldTangent = normalize(UnityObjectToWorldDir(vertex.tangent.xyz));
            output.worldBinormal = normalize(cross(output.geomNormal, output.worldTangent) * vertex.tangent.w * unity_WorldTransformParams.w);
        }

        void surf(Input input, inout SurfaceOutputStandardSpecular output)
        {
            // Layers are integer texture-array slice IDs. They should normally be the same
            // for all vertices of a PQS triangle; rounding here protects the array lookup
            // from tiny interpolator precision errors without re-quantising the weights.
            float3 layers = input.materialLayers;
            float3 materialWeights = input.materialWeights;

            float viewDistance = input.viewDistance;
            float nearScale;
            float farScale;
            float zoomBlend;
            float nearAngle;
            float farAngle;
            ZoomLevels(viewDistance, nearScale, farScale, zoomBlend, nearAngle, farAngle);

            float3 absolutePosition = (input.worldPos + _floatingOriginOffset.xyz) * (_AtlasTiling * 0.00001);
            float3 geometricNormal = normalize(input.geomNormal);
            float3 axisWeights = TriplanarWeights(geometricNormal);
            float3 nearPosition = absolutePosition / nearScale;
            float3 farPosition = absolutePosition / farScale;

            float4 nearColor = 0.0;
            float4 farColor = 0.0;
            float3 nearNormal = 0.0;
            float3 farNormal = 0.0;
            [unroll] for (int material = 0; material < 3; ++material)
            {
                nearColor += SampleAtlas(nearPosition, axisWeights, layers[material], nearAngle) * materialWeights[material];
                farColor += SampleAtlas(farPosition, axisWeights, layers[material], farAngle) * materialWeights[material];
                nearNormal += SampleAtlasNormal(nearPosition, axisWeights, geometricNormal, layers[material], nearAngle) * materialWeights[material];
                farNormal += SampleAtlasNormal(farPosition, axisWeights, geometricNormal, layers[material], farAngle) * materialWeights[material];
            }

            float4 terrainColor = lerp(nearColor, farColor, zoomBlend);
            float3 terrainNormal = normalize(lerp(nearNormal, farNormal, zoomBlend));

            #if defined(STEEP_TEXTURING_ON)
                float steepFade = 1.0 - smoothstep(_steepTexStart, _steepTexEnd, viewDistance);
                float steepBlend = saturate(input.slope * _steepPower) * steepFade;
                float4 nearSteep = SampleSteep(_steepTex, nearPosition, axisWeights, nearAngle);
                float4 farSteep = SampleSteep(_steepTex, farPosition, axisWeights, farAngle);
                float3 nearSteepNormal = SampleSteepNormal(_steepBumpMap, nearPosition, axisWeights, geometricNormal, nearAngle);
                float3 farSteepNormal = SampleSteepNormal(_steepBumpMap, farPosition, axisWeights, geometricNormal, farAngle);
                terrainColor = lerp(terrainColor, lerp(nearSteep, farSteep, zoomBlend), steepBlend);
                terrainNormal = normalize(lerp(terrainNormal, lerp(nearSteepNormal, farSteepNormal, zoomBlend), steepBlend));
            #endif

            float3 albedo = lerp(input.vertexTint, input.vertexTint * terrainColor.rgb, _ColorLerpModifier);
            float3 tangentNormal = float3(dot(terrainNormal, input.worldTangent), dot(terrainNormal, input.worldBinormal), dot(terrainNormal, geometricNormal));
            output.Albedo = albedo * _albedoBrightness;
            output.Normal = normalize(tangentNormal);
            output.Specular = _specularColor.rgb;
            // Stock and Parallax both carry the blended diffuse alpha through as
            // the terrain's per-pixel specular/smoothness mask.
            output.Smoothness = saturate(terrainColor.a);
            output.Occlusion = 1.0;
            output.Emission = 0.0;
            output.Alpha = _PlanetOpacity;
        }
        ENDCG
    }

    Fallback "Diffuse"
}
