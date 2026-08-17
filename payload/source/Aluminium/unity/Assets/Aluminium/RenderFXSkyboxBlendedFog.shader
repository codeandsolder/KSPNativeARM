Shader "Metal/RenderFX/Skybox Blended Fog" {
    Properties {
        _Tint ("Tint Color", Color) = (0.5,0.5,0.5,0.5)
        _FogTint ("Fog Tint", Color) = (0.5,0.5,0.5,0.5)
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
        _FogSide ("Side FogMask", 2D) = "white" {}
        _FogBottom ("Bottom FogMask", 2D) = "white" {}
    }

    SubShader {
        Tags { "Queue" = "Background" }
        Cull Off
        ZWrite Off

        CGINCLUDE
        #include "UnityCG.cginc"

        fixed4 _Tint;
        fixed4 _FogTint;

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
            o.uv = v.uv;
            return o;
        }

        fixed4 sky_frag (v2f i, sampler2D primary, sampler2D secondary, sampler2D fogMask) {
            fixed4 sky = lerp(tex2D(primary, i.uv), tex2D(secondary, i.uv), _Tint.a);
            return lerp(sky, _FogTint, tex2D(fogMask, i.uv).a);
        }
        ENDCG

        Pass {
            CGPROGRAM
            #pragma vertex vert
            #pragma fragment frag
            sampler2D _FrontTex, _FrontTex2, _FogSide;
            fixed4 frag (v2f i) : SV_Target { return sky_frag(i, _FrontTex, _FrontTex2, _FogSide); }
            ENDCG
        }
        Pass {
            CGPROGRAM
            #pragma vertex vert
            #pragma fragment frag
            sampler2D _BackTex, _BackTex2, _FogSide;
            fixed4 frag (v2f i) : SV_Target { return sky_frag(i, _BackTex, _BackTex2, _FogSide); }
            ENDCG
        }
        Pass {
            CGPROGRAM
            #pragma vertex vert
            #pragma fragment frag
            sampler2D _LeftTex, _LeftTex2, _FogSide;
            fixed4 frag (v2f i) : SV_Target { return sky_frag(i, _LeftTex, _LeftTex2, _FogSide); }
            ENDCG
        }
        Pass {
            CGPROGRAM
            #pragma vertex vert
            #pragma fragment frag
            sampler2D _RightTex, _RightTex2, _FogSide;
            fixed4 frag (v2f i) : SV_Target { return sky_frag(i, _RightTex, _RightTex2, _FogSide); }
            ENDCG
        }
        Pass {
            CGPROGRAM
            #pragma vertex vert
            #pragma fragment frag
            sampler2D _UpTex, _UpTex2, _FogBottom;
            fixed4 frag (v2f i) : SV_Target { return sky_frag(i, _UpTex, _UpTex2, _FogBottom); }
            ENDCG
        }
        Pass {
            CGPROGRAM
            #pragma vertex vert
            #pragma fragment frag
            sampler2D _DownTex, _DownTex2, _FogBottom;
            fixed4 frag (v2f i) : SV_Target { return sky_frag(i, _DownTex, _DownTex2, _FogBottom); }
            ENDCG
        }
    }
}
