Shader "Metal/Terrain/PQS/PQS Main Shader - Triplanar Zoom Rotation"
{
    // Property ABI recovered from stock GLCore sharedassets9:2376.  Keep this
    // list byte-for-byte compatible with the material, rather than borrowing
    // the near/far PQS Main Shader's unrelated controls.
    Properties
    {
        _factor ("Factor", Float) = 10.0
        _factorBlendWidth ("Factor Blend Width", Range(0, 0.5)) = 0.10000000149011612
        _factorRotation ("Factor Rotation", Float) = 30.0
        _saturation ("Saturation", Float) = 1.0
        _contrast ("Contrast", Float) = 1.0
        _tintColor ("Colour Unsaturation (A = Factor)", Color) = (1,1,1,0)
        _specularColor ("Specular Color", Color) = (0.2,0.2,0.2,0.2)
        _albedoBrightness ("Brightness", Float) = 2.0
        _steepPower ("Steep Blend", Float) = 1.0
        _steepTex ("Steep Texture", 2D) = "white" {}
        _steepTiling ("Steep Tiling", Float) = 100000.0
        _steepBumpMap ("Steep Bump Map", 2D) = "bump" {}
        _steepBumpTiling ("Steep Bump Tiling", Float) = 100000.0
        _lowTex ("Low Texture", 2D) = "white" {}
        _lowTiling ("Low Tiling", Float) = 100000.0
        _lowBumpMap ("Low Bump Map", 2D) = "bump" {}
        _lowBumpTiling ("Low Bump Tiling", Float) = 100000.0
        _midTex ("Mid Texture", 2D) = "white" {}
        _midTiling ("Mid Tiling", Float) = 100000.0
        _midBumpMap ("Mid Bump Map", 2D) = "bump" {}
        _midBumpTiling ("Mid Bump Tiling", Float) = 100000.0
        _highTex ("High Texture", 2D) = "white" {}
        _highTiling ("High Tiling", Float) = 100000.0
        _highBumpMap ("High Bump Map", 2D) = "bump" {}
        _highBumpTiling ("High Bump Tiling", Float) = 100000.0
        _lowStart ("Low Transition Start", Float) = 0.0
        _lowEnd ("Low Transition End", Float) = 0.30000001192092896
        _highStart ("High Transition Start", Float) = 0.800000011920929
        _highEnd ("High Transition End", Float) = 1.0
        _globalDensity ("AP Global Density", Float) = 1.0
        _fogColorRamp ("FogColorRamp", 2D) = "white" {}
        _PlanetOpacity ("PlanetOpacity", Float) = 1.0
        _oceanFogDistance ("Ocean Fog Dist", Float) = 1000.0
    }

    SubShader
    {
        Tags { "RenderType"="Opaque" }
        Pass
        {
            Name "FORWARD"
            Tags { "LightMode"="ForwardBase" "ShadowSupport"="true" }
            CGPROGRAM
            #pragma target 3.0
            #pragma vertex vert
            #pragma fragment frag
            #pragma multi_compile_fwdbase
            #include "UnityCG.cginc"
            #include "Lighting.cginc"

            sampler2D _lowTex, _midTex, _highTex, _steepTex;
            sampler2D _lowBumpMap, _midBumpMap, _highBumpMap, _steepBumpMap, _fogColorRamp;
            float _factor, _factorBlendWidth, _factorRotation;
            float _saturation, _contrast, _albedoBrightness, _steepPower;
            float _steepTiling, _steepBumpTiling, _lowTiling, _lowBumpTiling;
            float _midTiling, _midBumpTiling, _highTiling, _highBumpTiling;
            float _lowStart, _lowEnd, _highStart, _highEnd, _globalDensity;
            float _PlanetOpacity, _oceanFogDistance, _heightDensityAtViewer, _cameraAltitude;
            float4 _tintColor, _specularColor, _floatingOriginOffset, _sunLightDirection;

            struct appdata
            {
                float4 vertex : POSITION;
                float4 tangent : TANGENT;
                float3 normal : NORMAL;
                float4 uv : TEXCOORD0;
                float4 uv1 : TEXCOORD1;
                float4 uv3 : TEXCOORD3;
                fixed4 color : COLOR;
            };

            struct v2f
            {
                float4 pos : SV_POSITION;
                float3 world : TEXCOORD0;
                float3 normal : TEXCOORD1;
                float3 tangent : TEXCOORD2;
                float3 bitangent : TEXCOORD3;
                float3 triWeights : TEXCOORD4;
                float distance : TEXCOORD5;
                float slope : TEXCOORD6;
                float height : TEXCOORD7;
                float sunDot : TEXCOORD8;
                float fogCoordinate : TEXCOORD9;
                fixed3 tint : COLOR0;
            };

            // Recovered DXBC raises each absolute world-normal component to
            // the tenth power, floors it, then normalizes the three weights.
            float3 TriWeights(float3 normal)
            {
                float3 w = max(pow(abs(normal), 10.0), 1e-5);
                return w / max(w.x + w.y + w.z, 1e-5);
            }

            float2 RotateProjection(float2 p, float radians)
            {
                float s, c;
                sincos(radians, s, c);
                return float2(c * p.x + s * p.y, c * p.y - s * p.x);
            }

            float3 Triplanar(sampler2D tex, float3 p, float3 w, float rotation)
            {
                return tex2D(tex, RotateProjection(p.xy, rotation)).rgb * w.z +
                       tex2D(tex, RotateProjection(p.zy, rotation)).rgb * w.x +
                       tex2D(tex, RotateProjection(p.zx, rotation)).rgb * w.y;
            }

            float3 UnpackPQSNormal(fixed4 s)
            {
                float2 xy = s.ag * 2.0 - 1.0;
                return float3(xy, sqrt(saturate(1.0 - dot(xy, xy))));
            }

            float3 TriplanarNormal(sampler2D tex, float3 p, float3 w, float rotation)
            {
                return UnpackPQSNormal(tex2D(tex, RotateProjection(p.xy, rotation))) * w.z +
                       UnpackPQSNormal(tex2D(tex, RotateProjection(p.zy, rotation))) * w.x +
                       UnpackPQSNormal(tex2D(tex, RotateProjection(p.zx, rotation))) * w.y;
            }

            void TerrainAtScale(float3 p, float3 w, float height, float slope, float scale, float rotation,
                out float3 colour, out float3 normal)
            {
                float low = smoothstep(_lowStart, _lowEnd, height);
                float high = smoothstep(_highStart, _highEnd, height);
                float3 layer = float3(1.0 - low, low - high, high);

                colour = Triplanar(_lowTex, p * _lowTiling / scale, w, rotation) * layer.x +
                         Triplanar(_midTex, p * _midTiling / scale, w, rotation) * layer.y +
                         Triplanar(_highTex, p * _highTiling / scale, w, rotation) * layer.z;
                normal = TriplanarNormal(_lowBumpMap, p * _lowBumpTiling / scale, w, rotation) * layer.x +
                         TriplanarNormal(_midBumpMap, p * _midBumpTiling / scale, w, rotation) * layer.y +
                         TriplanarNormal(_highBumpMap, p * _highBumpTiling / scale, w, rotation) * layer.z;

                colour = lerp(colour, Triplanar(_steepTex, p * _steepTiling / scale, w, rotation), slope);
                normal = lerp(normal, TriplanarNormal(_steepBumpMap, p * _steepBumpTiling / scale, w, rotation), slope);
            }

            v2f vert(appdata v)
            {
                v2f o;
                o.pos = UnityObjectToClipPos(v.vertex);
                o.world = mul(unity_ObjectToWorld, v.vertex).xyz;
                o.normal = normalize(UnityObjectToWorldNormal(v.normal));
                o.tangent = normalize(UnityObjectToWorldDir(v.tangent.xyz));
                o.bitangent = normalize(cross(o.normal, o.tangent)) * v.tangent.w * unity_WorldTransformParams.w;
                o.triWeights = TriWeights(o.normal);
                o.distance = -mul(UNITY_MATRIX_V, float4(o.world, 1)).z;
                o.slope = saturate(v.uv1.y * _steepPower);
                o.height = v.color.a;
                o.sunDot = dot(_sunLightDirection.xyz, normalize(float3(v.uv.xy, v.uv1.x)));
                o.fogCoordinate = v.uv3.x;
                float luminance = dot(v.color.rgb, fixed3(.299, .587, .114));
                float3 saturated = lerp(luminance.xxx, v.color.rgb, _saturation);
                o.tint = (saturated - _tintColor.rgb * _tintColor.a) * _contrast + _tintColor.rgb * _tintColor.a;
                return o;
            }

            fixed4 frag(v2f i) : SV_Target
            {
                float factor = max(_factor, 1.0001);
                float distance = max(i.distance, 0.0);
                float lowerScale = 1.0;
                float upperScale = 1.0;
                float level = 0.0;
                [loop] for (int n = 0; n < 15 && upperScale < distance; ++n)
                {
                    lowerScale = upperScale;
                    upperScale *= factor;
                    level += 1.0;
                }
                float blendPosition = distance / max(lowerScale, 1e-4);
                float blend = smoothstep(_factorBlendWidth * factor, (1.0 - _factorBlendWidth) * factor, blendPosition);
                if (distance < 1.0) blend = distance;

                float3 p = (i.world + _floatingOriginOffset.xyz) * 1e-5;
                float3 c0, n0, c1, n1;
                TerrainAtScale(p, i.triWeights, i.height, i.slope, lowerScale, (level - 1.0) * _factorRotation * UNITY_PI / 180.0, c0, n0);
                TerrainAtScale(p, i.triWeights, i.height, i.slope, lowerScale * (distance < 1.0 ? 1.0 : factor), level * _factorRotation * UNITY_PI / 180.0, c1, n1);
                float3 detail = lerp(c0, c1, blend) * _albedoBrightness;
                float3 tangentNormal = normalize(lerp(n0, n1, blend));
                float3 normal = normalize(i.tangent * tangentNormal.x + i.bitangent * tangentNormal.y + i.normal * tangentNormal.z);

                // The original uses the AP ramp for atmospheric and ocean fog.
                float fog = saturate(1.0 - exp2(i.distance * _globalDensity * _heightDensityAtViewer * 1.442695));
                detail = lerp(detail, tex2D(_fogColorRamp, float2(i.sunDot, .5)).rgb, fog);
                if (_cameraAltitude <= 0.0)
                    detail = lerp(detail, tex2D(_fogColorRamp, float2(-i.fogCoordinate, .25)).rgb, saturate(i.distance / _oceanFogDistance));

                float3 albedo = i.tint * detail;
                float3 light = max(0.0, ShadeSH9(float4(normal, 1.0))) + _LightColor0.rgb * saturate(dot(normal, _WorldSpaceLightPos0.xyz));
                float3 viewDir = normalize(_WorldSpaceCameraPos - i.world);
                float3 halfDir = normalize(viewDir + _WorldSpaceLightPos0.xyz);
                float3 specular = _specularColor.rgb * pow(saturate(dot(normal, halfDir)), 32.0) * _LightColor0.rgb;
                float alpha = _PlanetOpacity;
                if (_cameraAltitude <= 0.0)
                    alpha += (1.0 - _PlanetOpacity) * max(saturate(i.distance / max(2.0 * _oceanFogDistance, 0.00001)) - 0.01, 0.0);
                return fixed4(albedo * light + specular, alpha);
            }
            ENDCG
        }
    }
}
