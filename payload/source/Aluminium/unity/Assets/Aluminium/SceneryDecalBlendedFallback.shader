Shader "Metal/KSP/Scenery/Decal/Blended"
{
    Properties
    {
        _MainTex ("MainTex (RGBA)", 2D) = "white" {}
        _Color ("Main Color", Color) = (1,1,1,1)
        _NearAlpha ("_NearAlpha", Range(0,1)) = 1
        _FarAlpha ("_FarAlpha", Range(0,1)) = 0
        _NearDistance ("_NearDistance", Float) = 10
        _FarDistance ("_FarDistance", Float) = 5000
        _Cutoff ("Alpha Cutoff", Range(0,1)) = 0.5
        _UnderwaterFogFactor ("Underwater Fog Factor", Range(0,1)) = 0
    }
    SubShader
    {
        Tags { "Queue"="Transparent" "RenderType"="Transparent" "IgnoreProjector"="True" }
        Offset -5, -1
        ZWrite Off
        Blend SrcAlpha OneMinusSrcAlpha
        ColorMask RGB

        Pass
        {
            CGPROGRAM
            #pragma target 3.0
            #pragma vertex vert
            #pragma fragment frag
            #pragma multi_compile_fog
            #include "UnityCG.cginc"
            #include "SceneryCore.cginc"

            sampler2D _MainTex;
            float4 _MainTex_ST;
            fixed4 _Color;
            float _NearAlpha, _FarAlpha, _NearDistance, _FarDistance, _Cutoff, _UnderwaterFogFactor;

            struct appdata
            {
                float4 vertex : POSITION;
                float2 uv : TEXCOORD0;
            };

            struct v2f
            {
                float4 pos : SV_POSITION;
                float2 uv : TEXCOORD0;
                float3 worldPos : TEXCOORD1;
                float distanceFade : TEXCOORD2;
                UNITY_FOG_COORDS(3)
            };

            v2f vert(appdata v)
            {
                v2f o;
                o.pos = UnityObjectToClipPos(v.vertex);
                o.uv = TRANSFORM_TEX(v.uv, _MainTex);
                o.worldPos = mul(unity_ObjectToWorld, v.vertex).xyz;
                float range = max(_FarDistance - _NearDistance, 0.0001);
                float viewDepth = -UnityObjectToViewPos(v.vertex).z;
                o.distanceFade = smoothstep(0, 1, (viewDepth - _NearDistance) / range);
                UNITY_TRANSFER_FOG(o, o.pos);
                return o;
            }

            fixed4 frag(v2f i) : SV_Target
            {
                fixed4 sample = tex2D(_MainTex, i.uv) * _Color;
                fixed3 color;
                float underwaterAlpha;
                KSPSceneryUnderwater(i.worldPos, _UnderwaterFogFactor, 1, sample.rgb, color, underwaterAlpha);
                float alpha = sample.a * lerp(_NearAlpha, _FarAlpha, i.distanceFade) * underwaterAlpha;
                // A zero cutoff is common on VAB decals. HLSL clip(0) survives,
                // so retain the authored cutoff while always rejecting truly
                // transparent texels before they can write white on Metal.
                clip(alpha - max(_Cutoff, 1.0 / 255.0));
                fixed4 output = fixed4(color, alpha);
                UNITY_APPLY_FOG(i.fogCoord, output);
                return output;
            }
            ENDCG
        }
    }
}
