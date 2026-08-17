// KSP/Alpha/Unlit Transparent compatibility shader.
//
// Keep the complete stock material contract: the maneuver-node/navball
// materials created by KSP set _Color after Aluminium replaces their shader.
Shader "Metal/KSP/Alpha/Unlit Transparent"
{
    Properties
    {
        [Header(Texture Maps)] _MainTex ("MainTex (RGB Alpha(A))", 2D) = "white" {}
        _Color ("_Color", Vector) = (1,1,1,1)
        [Header(Transparency)] [PerRendererData] _Opacity ("_Opacity", Range(0, 1)) = 1
        _Fresnel ("_Fresnel", Range(0, 10)) = 0
        [Header(Effects)] [PerRendererData] _RimFalloff ("_RimFalloff", Range(0.01, 5)) = 0.1
        [PerRendererData] _RimColor ("_RimColor", Vector) = (0,0,0,0)
        [PerRendererData] _TemperatureColor ("_TemperatureColor", Vector) = (0,0,0,0)
        [PerRendererData] _BurnColor ("Burn Color", Vector) = (1,1,1,1)
        [PerRendererData] _UnderwaterFogFactor ("Underwater Fog Factor", Range(0, 1)) = 0
    }

    SubShader
    {
        Tags { "Queue"="Transparent" "IgnoreProjector"="True" "RenderType"="Transparent" }
        LOD 200

        Pass
        {
            ZWrite Off
            ZTest LEqual
            Cull Off
            Blend SrcAlpha OneMinusSrcAlpha

            CGPROGRAM
            #pragma target 3.0
            #pragma vertex vert
            #pragma fragment frag
            #pragma multi_compile_fog

            #include "UnityCG.cginc"

            sampler2D _MainTex;
            float4 _MainTex_ST;
            fixed4 _Color;
            fixed _Opacity;

            struct appdata
            {
                float4 vertex : POSITION;
                float2 uv : TEXCOORD0;
            };

            struct v2f
            {
                float4 pos : SV_POSITION;
                float2 uv : TEXCOORD0;
                UNITY_FOG_COORDS(1)
            };

            v2f vert(appdata v)
            {
                v2f o;
                o.pos = UnityObjectToClipPos(v.vertex);
                o.uv = TRANSFORM_TEX(v.uv, _MainTex);
                UNITY_TRANSFER_FOG(o, o.pos);
                return o;
            }

            half4 frag(v2f i) : SV_Target
            {
                fixed4 color = tex2D(_MainTex, i.uv) * _Color;
                color.a *= _Opacity;
                UNITY_APPLY_FOG(i.fogCoord, color);
                return color;
            }
            ENDCG
        }
    }

    Fallback Off
}
