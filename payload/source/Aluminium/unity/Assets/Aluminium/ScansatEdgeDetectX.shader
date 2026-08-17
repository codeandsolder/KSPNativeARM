Shader "Metal/Hidden/Edge Detect X"
{
    Properties
    {
        _MainTex ("Main Texture", 2D) = "white" {}
        _Treshold ("Threshold", Float) = 0
    }
    SubShader
    {
        Cull Off ZWrite Off ZTest Always
        Pass
        {
            CGPROGRAM
            #pragma vertex vert
            #pragma fragment frag
            #include "UnityCG.cginc"
            sampler2D _MainTex;
            float4 _MainTex_TexelSize;
            float _Treshold;
            struct appdata { float4 vertex : POSITION; float2 uv : TEXCOORD0; };
            struct v2f { float4 vertex : SV_POSITION; float2 uv : TEXCOORD0; float2 upLeft : TEXCOORD1; float2 downRight : TEXCOORD2; };
            v2f vert(appdata input)
            {
                v2f output;
                output.vertex = UnityObjectToClipPos(input.vertex);
                output.uv = input.uv;
                output.upLeft = input.uv - _MainTex_TexelSize.xy;
                output.downRight = input.uv + float2(_MainTex_TexelSize.x, -_MainTex_TexelSize.y);
                return output;
            }
            fixed4 frag(v2f input) : SV_Target
            {
                fixed4 source = tex2D(_MainTex, input.uv);
                float3 diagonal = source.rgb * 2 - tex2D(_MainTex, input.upLeft).rgb - tex2D(_MainTex, input.downRight).rgb;
                return fixed4(dot(diagonal, diagonal) >= _Treshold ? 0 : source.rgb, source.a);
            }
            ENDCG
        }
    }
}
