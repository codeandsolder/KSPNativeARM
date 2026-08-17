Shader "Metal/Shader Forge/Tumbler"
{
    Properties
    {
        _Color ("Color", Color) = (0.5, 0.5, 0.5, 1)
        _MainTexture ("MainTexture", 2D) = "white" {}
        _DotPower ("DotPower", Range(0, 10)) = 0
        _DotMult ("DotMult", Range(0, 10)) = 1
        _DotClamp ("DotClamp", Range(0, 1)) = 0.5213675
        _Alpha ("Alpha", Range(0, 1)) = 1
        _Cutoff ("Alpha cutoff", Range(0, 1)) = 0.5
    }

    SubShader
    {
        Tags { "IgnoreProjector"="True" "Queue"="Transparent" "RenderType"="Transparent" }
        Cull Back
        ZWrite Off
        Blend SrcAlpha OneMinusSrcAlpha

        Pass
        {
            CGPROGRAM
            #pragma vertex vert
            #pragma fragment frag
            #include "UnityCG.cginc"

            sampler2D _MainTexture;
            float4 _MainTexture_ST;
            fixed4 _Color;
            float _DotPower;
            float _DotMult;
            float _DotClamp;
            float _Alpha;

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
                float facing = dot(normalize(i.worldNormal), UNITY_MATRIX_V[2].xyz);
                facing = min(pow(max(facing, 0.01) * _DotMult, _DotPower), 1.0);
                fixed4 source = tex2D(_MainTexture, i.uv);
                source.rgb *= _Color.rgb;
                // Matches the stock GLCore branch: only the front-facing portion
                // at or beyond the clamp is visible (not the inverse).
                source.a *= (facing >= _DotClamp ? facing : 0.0) * _Color.a * _Alpha;
                return source;
            }
            ENDCG
        }
    }
}
