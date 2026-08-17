// Source-derived from M1rageDev/Firefly's D3D11 particle pass.
Shader "Metal/Firefly/Particles"
{
    Properties
    {
        _MainTex ("Texture", 2D) = "white" {}
        _Color ("Color", Color) = (0,0,0,0)
        _EmissionMap ("Emission Texture", 2D) = "white" {}
        _EmissionColor ("Emission", Color) = (0,0,0,0)
        _Blending ("Blend: Additive<->Multiply", Range(0,1)) = 0
        _AirstreamBlending ("Airstream Blending", Range(0,1)) = 1
        _AirstreamTex ("Airstream Texture", 2D) = "white" {}
    }
    SubShader
    {
        Tags { "RenderType"="Transparent" "Queue"="Transparent" }
        LOD 100
        BlendOp Add
        Blend SrcAlpha OneMinusSrcAlpha
        ZWrite Off
        Pass
        {
            CGPROGRAM
            #pragma target 3.0
            #pragma vertex vert
            #pragma fragment frag
            #include "UnityCG.cginc"
            sampler2D _MainTex, _EmissionMap, _AirstreamTex;
            fixed4 _Color, _EmissionColor;
            half _Blending, _AirstreamBlending;
            float4x4 _AirstreamVP;
            struct appdata { float4 vertex : POSITION; float3 uv : TEXCOORD0; float center : TEXCOORD1; half4 color : COLOR; };
            struct v2f { float4 pos : SV_POSITION; float2 uv : TEXCOORD0; half4 color : COLOR; float shadow : TEXCOORD1; float lifetime : TEXCOORD2; };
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
                return tex2Dlod(_AirstreamTex, float4(uv, 0, 0)).r <= ndc.z ? 1.0 : 0.0;
            }
            v2f vert(appdata input)
            {
                v2f output;
                output.pos = UnityObjectToClipPos(input.vertex);
                output.uv = input.uv.xy;
                output.color = input.color;
                float3 worldPosition = mul(unity_ObjectToWorld, input.vertex).xyz;
                float4 airstream = mul(_AirstreamVP, float4(worldPosition, 1));
                output.shadow = saturate(1 - Shadow(airstream.xyz / airstream.w));
                output.lifetime = input.uv.z;
                return output;
            }
            half4 frag(v2f input) : SV_Target
            {
                half4 color = tex2D(_MainTex, input.uv) * _Color;
                color.a *= input.color.a;
                color.a *= lerp(1.0, lerp(input.shadow, 1.0, saturate(input.lifetime)), _AirstreamBlending);
                color.rgb = lerp(color.rgb + input.color.rgb, color.rgb * input.color.rgb, _Blending);
                color.rgb += tex2D(_EmissionMap, input.uv).rgb * _EmissionColor.rgb;
                return color;
            }
            ENDCG
        }
    }
}
