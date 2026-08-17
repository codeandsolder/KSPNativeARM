Shader "Metal/Hidden/Highlighted/Opaque"
{
    Properties
    {
        _ZTest ("", Float) = 8
        _StencilRef ("", Float) = 1
    }

    SubShader
    {
        Pass
        {
            ZTest [_ZTest]
            ZWrite [_HighlightingZWrite]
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

            fixed4 _Outline;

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
                o.vertex = UnityObjectToClipPos(v.vertex);
                return o;
            }

            fixed4 frag(v2f i) : SV_Target
            {
                return _Outline;
            }
            ENDCG
        }
    }
}
