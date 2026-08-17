Shader "Metal/MechJeb/Self-IlluminSpecular"
{
    Properties
    {
        _Color ("Main Color", Color) = (1,1,1,1)
        _SpecColor ("Specular Color", Color) = (0.5,0.5,0.5,1)
        _Shininess ("Shininess", Range(0.03,1)) = 0.4
        _MainTex ("Base (RGB) Gloss (A)", 2D) = "white" {}
        _Illum ("Illumin (A)", 2D) = "black" {}
        _Emission ("Emission", Float) = 1
    }
    SubShader
    {
        Tags { "RenderType"="Opaque" }
        CGPROGRAM
        #pragma surface surf BlinnPhong
        sampler2D _MainTex;
        sampler2D _Illum;
        fixed4 _Color;
        half _Shininess;
        half _Emission;
        struct Input { float2 uv_MainTex; float2 uv_Illum; };
        void surf(Input input, inout SurfaceOutput output)
        {
            fixed4 color = tex2D(_MainTex, input.uv_MainTex) * _Color;
            output.Albedo = color.rgb;
            output.Gloss = color.a;
            output.Specular = _Shininess;
            output.Emission = color.rgb * tex2D(_Illum, input.uv_Illum).a * _Emission;
            output.Alpha = color.a;
        }
        ENDCG
    }
}
