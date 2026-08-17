Shader "Metal/Reflective/Ocean Bumped Diffuse" {
    Properties {
        _Color ("Main Color", Color) = (1,1,1,1)
        _ReflectColor ("Reflection Color", Color) = (1,1,1,0.5)
        _MainTex ("Base (RGB) RefStrength (A)", 2D) = "white" {}
        _Cube ("Reflection Cubemap", Cube) = "_Skybox" {}
        _BumpMap ("Bumpmap A (RGB)", 2D) = "bump" {}
        _BumpMap2 ("Bumpmap B (RGB)", 2D) = "bump2" {}
        _BlendA ("BlendA", Range(-1, 1)) = 0.0
        _BlendB ("BlendB", Range(-1, 1)) = 0.0
    }

    SubShader {
        Pass {
            Name "BASE"
            Tags { "LightMode" = "Always" }

            CGPROGRAM
            #pragma vertex vert
            #pragma fragment frag
            #include "UnityCG.cginc"

            sampler2D _MainTex;
            sampler2D _BumpMap;
            sampler2D _BumpMap2;
            samplerCUBE _Cube;
            float4 _MainTex_ST;
            float4 _BumpMap_ST;
            fixed4 _ReflectColor;
            half _BlendA;
            half _BlendB;

            struct appdata {
                float4 vertex : POSITION;
                float3 normal : NORMAL;
                float4 tangent : TANGENT;
                float2 uv : TEXCOORD0;
            };

            struct v2f {
                float4 vertex : SV_POSITION;
                float2 mainUV : TEXCOORD0;
                float2 bumpUV : TEXCOORD1;
                float3 viewAway : TEXCOORD2;
                float3 tangent : TEXCOORD3;
                float3 binormal : TEXCOORD4;
                float3 normal : TEXCOORD5;
            };

            v2f vert (appdata v) {
                v2f o;
                float3 worldPosition = mul(unity_ObjectToWorld, v.vertex).xyz;
                o.vertex = UnityObjectToClipPos(v.vertex);
                o.mainUV = TRANSFORM_TEX(v.uv, _MainTex);
                o.bumpUV = TRANSFORM_TEX(v.uv, _BumpMap);
                o.viewAway = worldPosition - _WorldSpaceCameraPos;
                o.normal = UnityObjectToWorldNormal(v.normal);
                o.tangent = UnityObjectToWorldDir(v.tangent.xyz);
                o.binormal = cross(o.normal, o.tangent) * v.tangent.w;
                return o;
            }

            fixed4 frag (v2f i) : SV_Target {
                half3 bumpA = tex2D(_BumpMap, i.bumpUV).xyz;
                half3 bumpB = tex2D(_BumpMap2, i.bumpUV).xyz;
                half3 normalTS = normalize(half3(
                    2.0 * ((bumpA.xy - 0.5) * _BlendA + (bumpB.xy - 0.5) * _BlendB),
                    bumpA.z + bumpB.z));
                half3 normalWS = normalize(
                    i.tangent * normalTS.x +
                    i.binormal * normalTS.y +
                    i.normal * normalTS.z);
                half3 viewAway = normalize(i.viewAway);
                half3 reflected = reflect(viewAway, normalWS);
                fixed4 baseColor = tex2D(_MainTex, i.mainUV) * UNITY_LIGHTMODEL_AMBIENT * fixed4(4, 4, 4, 2);
                fixed4 reflection = texCUBE(_Cube, reflected) * _ReflectColor;
                half fresnel = pow(1.0 - saturate(dot(-viewAway, normalWS)), 6.0) * 0.8 + 0.05;
                return lerp(baseColor, reflection, fresnel);
            }
            ENDCG
        }
    }

    Fallback "Metal/Legacy Shaders/Reflective/VertexLit"
}
