Shader "Metal/Transparent/Cutout/DiffuseBack" {
    Properties {
        _Color ("Main Color", Color) = (1,1,1,1)
        _MainTex ("Base (RGB) Trans (A)", 2D) = "white" {}
        _Cutoff ("Alpha cutoff", Range(0, 1)) = 0.5
        _UnderwaterFogFactor ("Underwater Fog Factor", Range(0, 1)) = 0.0
    }

    SubShader {
        LOD 200
        Tags { "IgnoreProjector" = "true" "Queue" = "AlphaTest" "RenderType" = "TransparentCutout" }
        Cull Front

        CGPROGRAM
        #pragma surface surf Lambert alphatest:_Cutoff

        sampler2D _MainTex;
        fixed4 _Color;
        half _UnderwaterFogFactor;
        float4 _LocalCameraPos;
        float4 _LocalCameraDir;
        fixed4 _UnderwaterFogColor;
        half _UnderwaterMinAlphaFogDistance;
        half _UnderwaterMaxAlbedoFog;
        half _UnderwaterMaxAlphaFog;
        half _UnderwaterAlbedoDistanceScalar;
        half _UnderwaterAlphaDistanceScalar;

        struct Input {
            float2 uv_MainTex;
            float3 worldPos;
        };

        void surf (Input IN, inout SurfaceOutput o) {
            fixed4 color = tex2D(_MainTex, IN.uv_MainTex) * _Color;
            half distanceToCamera = distance(IN.worldPos, _LocalCameraPos.xyz);
            half underwater = _LocalCameraDir.w * _UnderwaterFogFactor;
            half albedoFog = saturate(distanceToCamera * _UnderwaterAlbedoDistanceScalar) * _UnderwaterMaxAlbedoFog * underwater;
            half alphaFog = saturate((distanceToCamera - _UnderwaterMinAlphaFogDistance) * _UnderwaterAlphaDistanceScalar) * _UnderwaterMaxAlphaFog * underwater;
            o.Albedo = lerp(color.rgb, _UnderwaterFogColor.rgb, albedoFog);
            o.Alpha = color.a * (1.0 - alphaFog);
        }
        ENDCG
    }

    Fallback "Metal/Legacy Shaders/Transparent/Cutout/VertexLit"
}
