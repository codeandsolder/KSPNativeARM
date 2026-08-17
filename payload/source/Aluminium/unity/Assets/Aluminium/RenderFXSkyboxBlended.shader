Shader "Metal/RenderFX/Skybox Blended" {
    Properties {
        _Tint ("Tint Color", Color) = (0.5,0.5,0.5,0.5)
        _Blend ("Blend", Range(0, 1)) = 0.5
        _FrontTex ("Front (+Z)", 2D) = "white" {}
        _BackTex ("Back (-Z)", 2D) = "white" {}
        _LeftTex ("Left (+X)", 2D) = "white" {}
        _RightTex ("Right (-X)", 2D) = "white" {}
        _UpTex ("Up (+Y)", 2D) = "white" {}
        _DownTex ("Down (-Y)", 2D) = "white" {}
        _FrontTex2 ("2 Front (+Z)", 2D) = "white" {}
        _BackTex2 ("2 Back (-Z)", 2D) = "white" {}
        _LeftTex2 ("2 Left (+X)", 2D) = "white" {}
        _RightTex2 ("2 Right (-X)", 2D) = "white" {}
        _UpTex2 ("2 Up (+Y)", 2D) = "white" {}
        _DownTex2 ("2 Down (-Y)", 2D) = "white" {}
    }

    SubShader {
        Tags { "Queue" = "Background" }
        Cull Off
        ZWrite Off

        Pass {
            Name "FORWARD"
            Tags { "LightMode" = "ForwardBase" "Queue" = "Background" }

            CGPROGRAM
            #pragma vertex vert
            #pragma fragment frag
            #include "UnityCG.cginc"

            sampler2D _FrontTex, _BackTex, _LeftTex, _RightTex, _UpTex, _DownTex;
            sampler2D _FrontTex2, _BackTex2, _LeftTex2, _RightTex2, _UpTex2, _DownTex2;
            float4 _FrontTex_ST, _BackTex_ST, _LeftTex_ST, _RightTex_ST, _UpTex_ST, _DownTex_ST;
            fixed4 _Tint;
            half _Blend;

            struct appdata {
                float4 vertex : POSITION;
                float2 uv : TEXCOORD0;
            };

            struct v2f {
                float4 vertex : SV_POSITION;
                float2 frontUV : TEXCOORD0;
                float2 backUV : TEXCOORD1;
                float2 leftUV : TEXCOORD2;
                float2 rightUV : TEXCOORD3;
                float2 upUV : TEXCOORD4;
                float2 downUV : TEXCOORD5;
            };

            v2f vert (appdata v) {
                v2f o;
                o.vertex = UnityObjectToClipPos(v.vertex);
                o.frontUV = TRANSFORM_TEX(v.uv, _FrontTex);
                o.backUV = TRANSFORM_TEX(v.uv, _BackTex);
                o.leftUV = TRANSFORM_TEX(v.uv, _LeftTex);
                o.rightUV = TRANSFORM_TEX(v.uv, _RightTex);
                o.upUV = TRANSFORM_TEX(v.uv, _UpTex);
                o.downUV = TRANSFORM_TEX(v.uv, _DownTex);
                return o;
            }

            fixed4 BlendFace (sampler2D a, sampler2D b, float2 uv) {
                return lerp(tex2D(a, uv), tex2D(b, uv), _Blend);
            }

            fixed4 Over (fixed4 under, fixed4 over, fixed3 tintOffset) {
                fixed4 result = over * over.a + under * (1.0 - over.a);
                result.rgb += tintOffset;
                return result;
            }

            fixed4 frag (v2f i) : SV_Target {
                fixed3 tintOffset = _Tint.rgb - 0.5;
                fixed4 front = BlendFace(_FrontTex, _FrontTex2, i.frontUV);
                front.rgb += tintOffset;
                fixed4 composite = front * front.a + BlendFace(_BackTex, _BackTex2, i.backUV) * (1.0 - front.a);
                composite.rgb += tintOffset;
                composite = Over(composite, BlendFace(_LeftTex, _LeftTex2, i.leftUV), tintOffset);
                composite = Over(composite, BlendFace(_RightTex, _RightTex2, i.rightUV), tintOffset);
                composite = Over(composite, BlendFace(_UpTex, _UpTex2, i.upUV), tintOffset);
                fixed4 down = BlendFace(_DownTex, _DownTex2, i.downUV);
                composite.rgb = composite.rgb * composite.a + down.rgb * (1.0 - composite.a) + tintOffset;
                return fixed4(composite.rgb, 1);
            }
            ENDCG
        }
    }
}
