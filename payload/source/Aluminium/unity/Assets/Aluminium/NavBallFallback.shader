Shader "Metal/UI/KSP/UnlitMeshStencil"
{
    // Recovered from stock globalgamemanagers.assets:15.  _StencilRef,
    // _StencilRMask and _Cutoff are part of the serialized material ABI but the
    // compiled GLCore pass does not consume them or install stencil/clip state.
    Properties
    {
        _MainTexture ("MainTexture", 2D) = "white" {}
        _DotPower ("DotPower", Range(0, 10)) = 0
        _DotMult ("DotMult", Range(0, 10)) = 1.282052
        _DotClamp ("DotClamp", Range(0, 1)) = 0.5213675
        _TintColor ("TintColor", Color) = (1, 1, 1, 1)
        _FadeColor ("FadeColor", Color) = (0.5, 0.5, 0.5, 1)
        _Opacity ("Alpha", Range(0, 1)) = 1
        _StencilRef ("Stencil Ref", Float) = 4
        _StencilRMask ("Stencil ReadMask", Float) = 255
        [HideInInspector] _Cutoff ("Alpha cutoff", Range(0, 1)) = 0.5
    }

    SubShader
    {
        Tags { "Queue"="Transparent" "IgnoreProjector"="True" "RenderType"="Transparent" }
        Cull Back
        ZWrite Off
        Blend SrcAlpha OneMinusSrcAlpha

        Pass
        {
            Name "FORWARD"
            Tags { "LightMode"="ForwardBase" }
            CGPROGRAM
            #pragma vertex vert
            #pragma fragment frag
            #include "UnityCG.cginc"

            sampler2D _MainTexture;
            float4 _MainTexture_ST;
            float _DotPower;
            float _DotMult;
            float _DotClamp;
            fixed4 _TintColor;
            fixed4 _FadeColor;
            float _Opacity;

            struct appdata
            {
                float4 vertex : POSITION;
                float3 normal : NORMAL;
                float2 uv : TEXCOORD0;
            };

            struct v2f
            {
                float4 vertex : SV_POSITION;
                float2 uv : TEXCOORD0;
                float3 worldNormal : TEXCOORD1;
            };

            v2f vert(appdata v)
            {
                v2f o;
                o.vertex = UnityObjectToClipPos(v.vertex);
                o.uv = TRANSFORM_TEX(v.uv, _MainTexture);
                o.worldNormal = UnityObjectToWorldNormal(v.normal);
                return o;
            }

            fixed4 frag(v2f i) : SV_Target
            {
                float viewDot = dot(normalize(i.worldNormal), UNITY_MATRIX_V[2].xyz);
                float fade = 1.0 - min(pow(viewDot * _DotMult, _DotPower), 1.0);
                fixed4 source = tex2D(_MainTexture, i.uv);
                fixed4 color;
                color.rgb = lerp(source.rgb, _FadeColor.rgb, fade) * _TintColor.rgb;
                color.a = source.a * _TintColor.a * _Opacity
                    * (((1.0 - viewDot) <= _DotClamp) ? 1.0 : 0.0);
                return color;
            }
            ENDCG
        }
    }
    Fallback "Diffuse"
}
