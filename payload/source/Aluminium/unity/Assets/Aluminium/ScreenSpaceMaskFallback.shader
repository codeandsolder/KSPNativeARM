Shader "Metal/KSP/ScreenSpaceMask"
{
    Properties
    {
        _MainTex("MainTexture", 2D) = "white" {}
        _Color("Color", Color) = (1,1,1,1)
        _MinX("MinX", Range(0,1)) = 0
        _MaxX("MaxX", Range(0,1)) = 1
        _MinY("MinY", Range(0,1)) = 0
        _MaxY("MaxY", Range(0,1)) = 1
        _Multiplier("Multiplier", Range(0,10)) = 2.25
    }

    SubShader
    {
        Tags { "Queue"="AlphaTest" "RenderType"="TransparentCutout" }

        CGPROGRAM
        #pragma surface surf Lambert noforwardadd addshadow exclude_path:prepass exclude_path:deferred
        #pragma target 3.0

        sampler2D _MainTex;
        fixed4 _Color;
        half _MinX, _MaxX, _MinY, _MaxY;
        half _Multiplier;

        struct Input
        {
            float2 uv_MainTex;
            float4 screenPos;
        };

        void surf(Input IN, inout SurfaceOutput o)
        {
            float2 screenUV = IN.screenPos.xy / IN.screenPos.w;
            clip(screenUV.x - _MinX);
            clip(_MaxX - screenUV.x);
            clip(screenUV.y - _MinY);
            clip(_MaxY - screenUV.y);

            o.Albedo = tex2D(_MainTex, IN.uv_MainTex).rgb * _Color.rgb * _Multiplier;
            o.Alpha = 1.0h;
        }
        ENDCG
    }
}
