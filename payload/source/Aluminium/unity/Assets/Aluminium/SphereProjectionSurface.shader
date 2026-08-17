Shader "Metal/Terrain/PQS/Sphere Projection SURFACE QUAD"
{
    Properties
    {
        _saturation ("Saturation", Float) = 1
        _contrast ("Contrast", Float) = 1
        _tintColor ("Colour Unsaturation (A = Factor)", Color) = (1,1,1,0)
        _texTiling ("Near Tiling", Float) = 1000
        _texPower ("Near Blend", Float) = 0.5
        _multiPower ("Far Blend", Float) = 0.5
        _groundTexStart ("NearFar Start", Float) = 2000
        _groundTexEnd ("NearFar Start", Float) = 10000
        _steepTiling ("Steep Tiling", Float) = 1
        _steepPower ("Steep Blend", Float) = 1
        _steepTexStart ("Steep Fade Start", Float) = 20000
        _steepTexEnd ("Steep Fade End", Float) = 30000
        _deepTex ("Deep ground", 2D) = "white" {}
        _deepMultiTex ("Deep MT", 2D) = "white" {}
        _deepMultiFactor ("Deep MT Tiling", Float) = 1
        _mainTex ("Main Texture", 2D) = "white" {}
        _mainMultiTex ("Main MT", 2D) = "white" {}
        _mainMultiFactor ("Main MT Tiling", Float) = 1
        _highTex ("High Ground", 2D) = "white" {}
        _highMultiTex ("High MT", 2D) = "white" {}
        _highMultiFactor ("High MT Tiling", Float) = 1
        _snowTex ("Snow", 2D) = "white" {}
        _snowMultiTex ("Snow MT", 2D) = "white" {}
        _snowMultiFactor ("Snow MT Tiling", Float) = 1
        _steepTex ("Steep Texture", 2D) = "white" {}
        _deepStart ("Deep Start", Float) = 0
        _deepEnd ("Deep End", Float) = 0.3
        _mainLoStart ("Main lower boundary start", Float) = 0
        _mainLoEnd ("Main lower boundary end", Float) = 0.5
        _mainHiStart ("Main upper boundary start", Float) = 0.3
        _mainHiEnd ("Main upper boundary end", Float) = 0.5
        _hiLoStart ("High lower boundary start", Float) = 0.6
        _hiLoEnd ("High lower boundary end", Float) = 0.6
        _hiHiStart ("High upper boundary start", Float) = 0.6
        _hiHiEnd ("High upper boundary end", Float) = 0.9
        _snowStart ("Snow Start", Float) = 0.9
        _snowEnd ("Snow End", Float) = 1
        _PlanetOpacity ("PlanetOpacity", Float) = 1
    }

    SubShader
    {
        Blend OneMinusSrcAlpha SrcAlpha

        CGPROGRAM
        #pragma target 3.5
        // The stock reverse-alpha terrain fade treats _PlanetOpacity as
        // transparency (0 = local PQS visible, 1 = scaled-space visible).
        // Opaque surface shaders otherwise force the fragment alpha to 1.
        #pragma surface surf Lambert vertex:vert fullforwardshadows addshadow keepalpha
        #include "UnityCG.cginc"

        sampler2D _deepTex, _deepMultiTex;
        sampler2D _mainTex, _mainMultiTex;
        sampler2D _highTex, _highMultiTex;
        sampler2D _snowTex, _snowMultiTex;
        sampler2D _steepTex;
        float4 _tintColor;
        float3 _floatingOriginOffset;
        float _saturation, _contrast;
        float _texTiling, _texPower, _multiPower;
        float _groundTexStart, _groundTexEnd;
        float _steepTiling, _steepPower, _steepTexStart, _steepTexEnd;
        float _deepMultiFactor, _mainMultiFactor, _highMultiFactor, _snowMultiFactor;
        float _deepStart, _deepEnd, _mainLoStart, _mainLoEnd, _mainHiStart, _mainHiEnd;
        float _hiLoStart, _hiLoEnd, _hiHiStart, _hiHiEnd, _snowStart, _snowEnd;
        float _PlanetOpacity;

        struct Input
        {
            float3 samplePosition;
            float3 axisWeights;
            float3 vertexTint;
            float viewDistance;
            float terrainHeight;
            float steepness;
        };

        float Transition(float start, float end, float value)
        {
            float t = saturate((value - start) / max(abs(end - start), 0.00001));
            return t * t * (3.0 - 2.0 * t);
        }

        float3 SampleTriplanar(sampler2D textureSampler, float3 position, float3 weights)
        {
            return tex2D(textureSampler, position.xy).rgb * weights.z
                + tex2D(textureSampler, position.zy).rgb * weights.x
                + tex2D(textureSampler, position.zx).rgb * weights.y;
        }

        void vert(inout appdata_full vertex, out Input output)
        {
            UNITY_INITIALIZE_OUTPUT(Input, output);
            float3 worldPosition = mul(unity_ObjectToWorld, vertex.vertex).xyz;
            output.samplePosition = (worldPosition + _floatingOriginOffset) * 0.00001;
            output.axisWeights = abs(mul((float3x3)unity_ObjectToWorld, vertex.normal));
            output.viewDistance = -UnityObjectToViewPos(vertex.vertex).z;
            output.terrainHeight = vertex.color.a;
            output.steepness = saturate(vertex.texcoord1.y * _steepPower);

            float luminance = dot(vertex.color.rgb, float3(0.299, 0.587, 0.114));
            float3 saturated = lerp(luminance.xxx, vertex.color.rgb, _saturation);
            output.vertexTint = (saturated - _tintColor.rgb * _tintColor.a) * _contrast
                + _tintColor.rgb * _tintColor.a;
        }

        void surf(Input input, inout SurfaceOutput output)
        {
            float deepWeight = 1.0 - Transition(_deepStart, _deepEnd, input.terrainHeight);
            float mainWeight = Transition(_mainLoStart, _mainLoEnd, input.terrainHeight)
                - Transition(_mainHiStart, _mainHiEnd, input.terrainHeight);
            float highWeight = Transition(_hiLoStart, _hiLoEnd, input.terrainHeight)
                - Transition(_hiHiStart, _hiHiEnd, input.terrainHeight);
            float snowWeight = Transition(_snowStart, _snowEnd, input.terrainHeight);

            float3 nearPosition = input.samplePosition * _texTiling;
            float3 nearTexture = SampleTriplanar(_deepTex, nearPosition, input.axisWeights) * deepWeight
                + SampleTriplanar(_mainTex, nearPosition, input.axisWeights) * mainWeight
                + SampleTriplanar(_highTex, nearPosition, input.axisWeights) * highWeight
                + SampleTriplanar(_snowTex, nearPosition, input.axisWeights) * snowWeight;
            float3 farTexture = SampleTriplanar(_deepMultiTex, input.samplePosition * _deepMultiFactor, input.axisWeights) * deepWeight
                + SampleTriplanar(_mainMultiTex, input.samplePosition * _mainMultiFactor, input.axisWeights) * mainWeight
                + SampleTriplanar(_highMultiTex, input.samplePosition * _highMultiFactor, input.axisWeights) * highWeight
                + SampleTriplanar(_snowMultiTex, input.samplePosition * _snowMultiFactor, input.axisWeights) * snowWeight;

            float groundBlend = Transition(_groundTexStart, _groundTexEnd, input.viewDistance);
            float nearBlend = (1.0 - groundBlend) * _texPower;
            float farBlend = groundBlend * _multiPower;
            float blendPower = nearBlend + farBlend;
            float3 textureColor = nearTexture * nearBlend + farTexture * farBlend;
            float3 albedo = lerp(input.vertexTint, input.vertexTint * textureColor, blendPower);

            float steepFade = 1.0 - Transition(_steepTexStart, _steepTexEnd, input.viewDistance);
            float3 steepTexture = SampleTriplanar(_steepTex, input.samplePosition * _steepTiling, input.axisWeights);
            output.Albedo = lerp(albedo, steepTexture, input.steepness * steepFade);
            output.Alpha = _PlanetOpacity;
        }
        ENDCG
    }
}
