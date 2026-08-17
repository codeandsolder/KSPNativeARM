Shader "Metal/Self-Illumin/Transparent" {
    Properties {
        _Color ("Main Color", Color) = (1,1,1,1)
        _MainTex ("Base (RGB) Gloss (A)", 2D) = "white" {}
        _Illum ("Illumin (A)", 2D) = "white" {}
        _EmissionLM ("Emission (Lightmapper)", Float) = 0.0
    }

    SubShader {
        LOD 200
        Tags { "IgnoreProjector" = "true" "Queue" = "Transparent" "RenderType" = "Transparent" }

        CGPROGRAM
        #pragma surface surf Lambert

        sampler2D _MainTex;
        sampler2D _Illum;
        fixed4 _Color;

        struct Input {
            float2 uv_MainTex;
            float2 uv_Illum;
        };

        void surf (Input IN, inout SurfaceOutput o) {
            fixed4 baseColor = tex2D(_MainTex, IN.uv_MainTex) * _Color;
            o.Albedo = baseColor.rgb;
            o.Emission = baseColor.rgb * tex2D(_Illum, IN.uv_Illum).a;
            o.Alpha = 1;
        }
        ENDCG
    }
}
