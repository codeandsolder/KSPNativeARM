Shader "Metal/Hidden/Grayscale Effect"
{
    Properties
    {
        _MainTex ("Main Texture", 2D) = "white" {}
        _RampTex ("Ramp Texture", 2D) = "white" {}
        _RampOffset ("Ramp Offset", Float) = 0
    }
    SubShader
    {
        Cull Off ZWrite Off ZTest Always
        Pass
        {
            CGPROGRAM
            #pragma vertex vert_img
            #pragma fragment frag
            #include "UnityCG.cginc"
            sampler2D _MainTex, _RampTex;
            float _RampOffset;
            fixed4 frag(v2f_img input) : SV_Target
            {
                fixed4 source = tex2D(_MainTex, input.uv);
                float luminance = dot(source.rgb, float3(0.22, 0.707, 0.071)) + _RampOffset;
                return fixed4(tex2D(_RampTex, float2(luminance, 0.5)).rgb, source.a);
            }
            ENDCG
        }
    }
}
