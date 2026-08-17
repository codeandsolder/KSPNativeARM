Shader "Metal/Hidden/Highlighted/Blur"
{
    Properties
    {
        _MainTex ("", 2D) = "" {}
        _Intensity ("", Range(0.25, 0.5)) = 0.3
    }

    SubShader
    {
        Pass
        {
            ZTest Always
            ZWrite Off
            Cull Off

            CGPROGRAM
            #pragma vertex vert
            #pragma fragment frag
            #include "UnityCG.cginc"

            sampler2D _MainTex;
            float4 _MainTex_TexelSize;
            float _HighlightingBlurOffset;
            float _Intensity;

            struct appdata
            {
                float4 vertex : POSITION;
                float2 uv : TEXCOORD0;
            };

            struct v2f
            {
                float4 vertex : SV_POSITION;
                float2 uv0 : TEXCOORD0;
                float2 uv1 : TEXCOORD1;
                float2 uv2 : TEXCOORD2;
                float2 uv3 : TEXCOORD3;
            };

            v2f vert(appdata v)
            {
                v2f o;
                o.vertex = UnityObjectToClipPos(v.vertex);
                float2 offset = _HighlightingBlurOffset * _MainTex_TexelSize.xy;
                o.uv0 = v.uv - offset;
                o.uv1 = v.uv + float2(offset.x, -offset.y);
                o.uv2 = v.uv + offset;
                o.uv3 = v.uv + float2(-offset.x, offset.y);
                return o;
            }

            fixed4 frag(v2f i) : SV_Target
            {
                fixed4 c0 = tex2D(_MainTex, i.uv0);
                fixed4 c1 = tex2D(_MainTex, i.uv1);
                fixed4 c2 = tex2D(_MainTex, i.uv2);
                fixed4 c3 = tex2D(_MainTex, i.uv3);
                return fixed4(max(max(c0.rgb, c1.rgb), max(c2.rgb, c3.rgb)),
                    (c0.a + c1.a + c2.a + c3.a) * _Intensity);
            }
            ENDCG
        }
    }
}
