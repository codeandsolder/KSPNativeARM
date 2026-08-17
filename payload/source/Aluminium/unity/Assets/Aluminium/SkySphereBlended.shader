Shader "Metal/SkySphereBlended" {
    Properties {
        _Color ("Color Night", Color) = (1,1,1,1)
        _Color1 ("Color Day", Color) = (1,1,1,1)
        _Color2 ("Color Space", Color) = (1,1,1,1)
        _MainTex ("Night", 2D) = "white" {}
        _dayTex ("Day", 2D) = "white" {}
        _spaceTex ("Space", 2D) = "white" {}
        _dayNightBlend ("Day / Night blend", Range(0, 1)) = 0.0
        _spaceBlend ("Surface / Space blend", Range(0, 1)) = 0.0
    }

    SubShader {
        LOD 400
        Tags { "Queue" = "Background-100" }
        Pass {
            Name "FORWARD"
            Tags { "LightMode" = "ForwardBase" "Queue" = "Background-100" }

            CGPROGRAM
            #pragma vertex vert
            #pragma fragment frag
            #include "UnityCG.cginc"

            sampler2D _MainTex;
            sampler2D _dayTex;
            sampler2D _spaceTex;
            float4 _MainTex_ST;
            fixed4 _Color;
            fixed4 _Color1;
            fixed4 _Color2;
            half _dayNightBlend;
            half _spaceBlend;

            struct appdata {
                float4 vertex : POSITION;
                float2 uv : TEXCOORD0;
            };

            struct v2f {
                float4 vertex : SV_POSITION;
                float2 uv : TEXCOORD0;
            };

            v2f vert (appdata v) {
                v2f o;
                o.vertex = UnityObjectToClipPos(v.vertex);
                o.uv = TRANSFORM_TEX(v.uv, _MainTex);
                return o;
            }

            fixed4 frag (v2f i) : SV_Target {
                fixed3 night = tex2D(_MainTex, i.uv).rgb * _Color.rgb;
                fixed3 day = tex2D(_dayTex, i.uv).rgb * _Color1.rgb;
                fixed3 surface = lerp(day, night, _dayNightBlend);
                fixed3 space = tex2D(_spaceTex, i.uv).rgb * _Color2.rgb;
                return fixed4(lerp(surface, space, _spaceBlend), 1);
            }
            ENDCG
        }
    }
}
