Shader "Metal/PieChart"
{
    // Recovered from stock resources.assets:341.
    Properties
    {
        _Color ("Main Color", Color) = (1,1,1,1)
        _SpecColor ("Specular Color", Color) = (0.5,0.5,0.5,1)
        _Shininess ("Shininess", Range(0.01,1)) = 0.1
        _Gloss ("Gloss", Range(0.01,1)) = 0.5
        _Emission ("Emission", Range(0,1)) = 1
    }

    SubShader
    {
        CGPROGRAM
        #pragma target 3.0
        #pragma surface surf BlinnPhong

        fixed4 _Color;
        half _Shininess;
        half _Gloss;
        half _Emission;

        struct Input
        {
            float3 worldPos;
        };

        void surf(Input IN, inout SurfaceOutput o)
        {
            o.Albedo = _Color.rgb;
            o.Specular = _Shininess;
            o.Gloss = _Gloss;
            o.Emission = _Color.rgb * _Emission;
            o.Alpha = 1;
        }
        ENDCG
    }
}
