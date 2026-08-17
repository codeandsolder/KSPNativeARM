Shader "Metal/Hidden/Highlighted/Cut"
{
    SubShader
    {
        Cull Off

        Pass
        {
            ZTest Always
            ZWrite Off
            Stencil
            {
                Ref 1
                Comp NotEqual
            }

            CGPROGRAM
            #pragma vertex vert
            #pragma fragment frag

            sampler2D _HighlightingBlurred;

            struct appdata
            {
                float4 vertex : POSITION;
                float2 uv : TEXCOORD0;
            };

            struct v2f
            {
                float4 vertex : SV_POSITION;
                float2 uv : TEXCOORD0;
            };

            v2f vert(appdata v)
            {
                v2f o;
                o.vertex = v.vertex;
                o.uv = float2(v.uv.x, 1 - v.uv.y);
                return o;
            }

            fixed4 frag(v2f i) : SV_Target
            {
                return tex2D(_HighlightingBlurred, i.uv);
            }
            ENDCG
        }

        Pass
        {
            ZTest Always
            ZWrite Off
            Stencil
            {
                Ref 1
                Comp Equal
            }

            CGPROGRAM
            #pragma vertex vert
            #pragma fragment frag

            struct appdata
            {
                float4 vertex : POSITION;
            };

            struct v2f
            {
                float4 vertex : SV_POSITION;
            };

            v2f vert(appdata v)
            {
                v2f o;
                o.vertex = v.vertex;
                return o;
            }

            fixed4 frag(v2f i) : SV_Target
            {
                return fixed4(0, 0, 0, 0);
            }
            ENDCG
        }
    }
}
