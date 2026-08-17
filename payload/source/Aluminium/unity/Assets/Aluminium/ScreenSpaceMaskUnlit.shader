Shader "Metal/KSP/ScreenSpaceMaskUnlit"
{
    Properties
    {
        _MainTex ("_MainTex (RGB)", 2D) = "white" {}
        _Color ("Color", Color) = (1,1,1,1)
        _Opacity ("_Opacity", Range(0,1)) = 1
        _RimFalloff ("_RimFalloff", Range(0.01,5)) = 0.1
        _RimColor ("_RimColor", Color) = (0,0,0,0)
        _TemperatureColor ("_TemperatureColor", Color) = (0,0,0,0)
        _BurnColor ("Burn Color", Color) = (1,1,1,1)
        _MinX ("MinX", Range(0,1)) = 0
        _MaxX ("MaxX", Range(0,1)) = 1
        _MinY ("MinY", Range(0,1)) = 0
        _MaxY ("MaxY", Range(0,1)) = 1
        _Multiplier ("Multiplier", Range(0,10)) = 2.25
    }

    SubShader
    {
        Tags { "Queue"="AlphaTest" "RenderType"="TransparentCutout" }
        Pass
        {
            CGPROGRAM
            #pragma vertex vert
            #pragma fragment frag
            #include "UnityCG.cginc"

            sampler2D _MainTex;
            float4 _Color, _BurnColor, _RimColor, _TemperatureColor;
            float _Opacity, _RimFalloff, _MinX, _MaxX, _MinY, _MaxY;

            struct appdata
            {
                float4 vertex : POSITION;
                float2 uv : TEXCOORD0;
            };

            struct v2f
            {
                float4 vertex : SV_POSITION;
                float2 uv : TEXCOORD0;
                float4 screenPos : TEXCOORD1;
                float3 viewDir : TEXCOORD2;
            };

            v2f vert(appdata v)
            {
                v2f o;
                float3 worldPos = mul(unity_ObjectToWorld, v.vertex).xyz;
                o.vertex = UnityObjectToClipPos(v.vertex);
                o.uv = v.uv;
                o.screenPos = ComputeScreenPos(o.vertex);
                o.viewDir = _WorldSpaceCameraPos.xyz - worldPos;
                return o;
            }

            fixed4 frag(v2f i) : SV_Target
            {
                float2 screenUV = i.screenPos.xy / i.screenPos.w;
                clip(screenUV.x - _MinX);
                clip(_MaxX - screenUV.x);
                clip(screenUV.y - _MinY);
                clip(_MaxY - screenUV.y);
                float rim = 1.0 - saturate(i.viewDir.z / length(i.viewDir));
                float3 rimColor = pow(rim, _RimFalloff) * _RimColor.rgb * _RimColor.a +
                                  _TemperatureColor.rgb * _TemperatureColor.a;
                fixed3 baseColor = tex2D(_MainTex, i.uv).rgb * _BurnColor.rgb;
                return fixed4(_Color.rgb * baseColor + rimColor, _Opacity);
            }
            ENDCG
        }
    }
}
