Shader "Metal/Hidden/Highlighted/Transparent"
{
    Properties
    {
        _MainTex ("", 2D) = "" {}
        _Cutoff ("", Float) = 0.5
        _ZTest ("", Float) = 8
        _StencilRef ("", Float) = 1
        _Cull ("", Float) = 2
    }

    SubShader
    {
        Pass
        {
            ZTest [_ZTest]
            ZWrite [_HighlightingZWrite]
            Cull [_Cull]
            Offset [_HighlightingOffsetFactor], [_HighlightingOffsetUnits]
            Stencil
            {
                Ref [_StencilRef]
                Comp Always
                Pass Replace
            }

            CGPROGRAM
            #pragma vertex vert
            #pragma fragment frag
            #include "UnityCG.cginc"

            sampler2D _MainTex;
            float4 _MainTex_ST;
            fixed4 _Outline;
            float _Cutoff;

            struct appdata
            {
                float4 vertex : POSITION;
                float2 uv : TEXCOORD0;
                fixed4 color : COLOR;
            };

            struct v2f
            {
                float4 vertex : SV_POSITION;
                float2 uv : TEXCOORD0;
                fixed alpha : TEXCOORD1;
            };

            v2f vert(appdata v)
            {
                v2f o;
                o.vertex = UnityObjectToClipPos(v.vertex);
                o.uv = TRANSFORM_TEX(v.uv, _MainTex);
                o.alpha = v.color.a;
                return o;
            }

            fixed4 frag(v2f i) : SV_Target
            {
                clip(tex2D(_MainTex, i.uv).a - _Cutoff);
                return fixed4(_Outline.rgb, i.alpha * _Outline.a);
            }
            ENDCG
        }
    }
}
