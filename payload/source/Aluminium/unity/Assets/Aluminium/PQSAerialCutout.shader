Shader "Metal/Terrain/PQS/Aerial Cutout"
{
    Properties
    {
        _Color ("Main Color", Color) = (1,1,1,1)
        _MainTex ("Base (RGB) Trans (A)", 2D) = "white" {}
        _texCutoff ("Alpha cutoff", Range(0,1)) = 0.391
        _fogColor ("AP Fog Color", Color) = (0,0,1,1)
        _heightFallOff ("AP Height Fall Off", Float) = 1
        _globalDensity ("AP Global Density", Float) = 1
        _atmosphereDepth ("AP Atmosphere Depth", Float) = 1
        _UnderwaterFogFactor ("Underwater Fog Factor", Range(0,1)) = 0
    }

    SubShader
    {
        Tags { "Queue"="AlphaTest" "RenderType"="TransparentCutout" "IgnoreProjector"="true" }

        CGPROGRAM
        #pragma target 3.0
        #pragma surface surf Lambert vertex:vert alphatest:_texCutoff fullforwardshadows addshadow keepalpha
        #include "UnityCG.cginc"

        sampler2D _MainTex;
        fixed4 _Color;
        fixed4 _fogColor;
        fixed4 _UnderwaterFogColor;
        float4 _LocalCameraPos;
        float4 _LocalCameraDir;
        float _globalDensity;
        float _heightDensityAtViewer;
        float _UnderwaterMinAlphaFogDistance;
        float _UnderwaterMaxAlbedoFog;
        float _UnderwaterMaxAlphaFog;
        float _UnderwaterAlbedoDistanceScalar;
        float _UnderwaterAlphaDistanceScalar;
        float _UnderwaterFogFactor;

        struct Input
        {
            float2 uv_MainTex;
            float3 worldPosition;
            float viewDistance;
        };

        void vert(inout appdata_full vertex, out Input output)
        {
            UNITY_INITIALIZE_OUTPUT(Input, output);
            float4 worldPosition = mul(unity_ObjectToWorld, vertex.vertex);
            output.worldPosition = worldPosition.xyz;
            output.viewDistance = -mul(UNITY_MATRIX_V, worldPosition).z;
        }

        void surf(Input input, inout SurfaceOutput output)
        {
            fixed4 textureColor = tex2D(_MainTex, input.uv_MainTex);
            fixed3 color = lerp(textureColor.rgb, _Color.rgb, _Color.a);

            float aerialFog = 1.0 - exp(input.viewDistance * _globalDensity * _heightDensityAtViewer);
            color = lerp(color, _fogColor.rgb, aerialFog);

            float underwaterDistance = distance(input.worldPosition, _LocalCameraPos.xyz);
            float underwaterFactor = _LocalCameraDir.w * _UnderwaterFogFactor;
            float underwaterAlbedoFog = saturate(underwaterDistance * _UnderwaterAlbedoDistanceScalar)
                * _UnderwaterMaxAlbedoFog * underwaterFactor;
            float underwaterAlphaFog = saturate((underwaterDistance - _UnderwaterMinAlphaFogDistance)
                * _UnderwaterAlphaDistanceScalar) * _UnderwaterMaxAlphaFog * underwaterFactor;

            output.Albedo = lerp(color, _UnderwaterFogColor.rgb, underwaterAlbedoFog);
            output.Alpha = textureColor.a * (1.0 - underwaterAlphaFog);
        }
        ENDCG
    }
}
