// Source-derived from M1rageDev/Firefly.  Metal has no Unity 2019 geometry
// shader path, so this retains Firefly's mesh-shell glow pass only.
Shader "Metal/Firefly/Firefly"
{
    Properties
    {
        _AirstreamTex ("Airstream Texture", 2D) = "white" {}
        _NoiseTex ("Noise Texture", 2D) = "white" {}
        _DitherTex ("Dither Texture", 2D) = "white" {}
        _TrailAlphaMultiplier ("Trail Alpha Multiplier", Float) = 1
        _BlueMultiplier ("Blue Multiplier", Float) = 0.1
        _OpacityMultiplier ("Opacity Multiplier", Float) = 1
        _WrapFresnelModifier ("Wrap layer fresnel modifier", Float) = 0
        _StreakProbability ("Streak Probability", Float) = 0.1
        _StreakThreshold ("Streak Threshold", Float) = -0.2
    }
    SubShader
    {
        Tags { "Queue"="Transparent" "RenderType"="Transparent" "IgnoreProjector"="True" }
        LOD 100
        Pass
        {
            Name "Glow Pass"
            ZWrite Off
            Cull Off
            Blend SrcAlpha OneMinusSrcAlpha
            CGPROGRAM
            #pragma target 3.0
            #pragma vertex vert
            #pragma fragment frag
            #include "UnityCG.cginc"
            sampler2D _AirstreamTex;
            float _EntryStrength, _BlueMultiplier, _FxState, _GlowMultiplier;
            int _Hdr;
            float3 _EnvelopeScaleFactor, _Velocity;
            float4x4 _AirstreamVP;
            float4 _GlowColor, _HotGlowColor;
            struct appdata { float4 vertex : POSITION; float3 normal : NORMAL; };
            struct v2f { float4 pos : SV_POSITION; float3 normal : TEXCOORD0; float4 airstreamNDC : TEXCOORD1; };
            float Shadow(float3 ndc)
            {
                if (ndc.x < -1 || ndc.x > 1 || ndc.y < -1 || ndc.y > 1) return 1;
                float2 uv = ndc.xy * 0.5 + 0.5;
                #if UNITY_UV_STARTS_AT_TOP
                uv.y = 1 - uv.y;
                #endif
                #ifndef UNITY_REVERSED_Z
                ndc.z = -ndc.z * 0.5 + 0.5;
                #endif
                ndc.z += 0.003;
                float sum = 0;
                for (float y = -2; y <= 2; y++)
                    for (float x = -2; x <= 2; x++)
                    {
                        float sample = tex2D(_AirstreamTex, uv + float2(x, y) / 512).r;
                        #ifndef UNITY_REVERSED_Z
                        sample = 1 - sample;
                        #endif
                        sum += sample <= ndc.z ? 1.0 : 0.0;
                    }
                return saturate(sum / 25.0);
            }
            v2f vert(appdata input)
            {
                v2f output;
                float4 position = input.vertex * float4(_EnvelopeScaleFactor, 1);
                float3 worldPosition = mul(unity_ObjectToWorld, input.vertex).xyz;
                output.pos = UnityObjectToClipPos(position);
                output.normal = UnityObjectToWorldNormal(input.normal);
                float4 airstream = mul(_AirstreamVP, float4(worldPosition, 1));
                output.airstreamNDC = airstream / airstream.w;
                return output;
            }
            float4 EntryColor(float4 heat, float4 blue, float strength)
            {
                float whiteRatio = strength / 0.25;
                float4 color = lerp(heat, blue, strength);
                if (whiteRatio < 2) color = lerp(1, color, saturate(whiteRatio - 1) + _FxState);
                return color;
            }
            half4 frag(v2f input) : SV_Target
            {
                float shadow = Shadow(input.airstreamNDC.xyz);
                float entrySpeed = saturate(_EntryStrength / 4000);
                float whiteRatio = saturate(entrySpeed / 0.42);
                float faintRatio = saturate(entrySpeed / 0.5) / 2;
                float velocityDot = saturate(saturate(dot(input.normal, _Velocity)) + 0.2);
                float alpha = saturate(shadow * whiteRatio * _GlowMultiplier * velocityDot * _FxState);
                float3 heat = EntryColor(_GlowColor, _HotGlowColor, entrySpeed + _BlueMultiplier).rgb
                    * shadow * velocityDot * lerp(0, 4, faintRatio);
                heat = lerp(heat * alpha, heat, _Hdr);
                return float4(heat, alpha);
            }
            ENDCG
        }
    }
}
