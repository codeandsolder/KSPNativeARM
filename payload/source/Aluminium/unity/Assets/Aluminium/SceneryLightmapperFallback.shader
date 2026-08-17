// Upgrade NOTE: replaced tex2D unity_Lightmap with UNITY_SAMPLE_TEX2D

Shader "Metal/KSP/Scenery/Emissive/Lightmapper"
{
    Properties
    {
        _EmissiveColor ("_EmissiveColor", Color) = (0,0,0,1)
        _MainTex ("Base (RGB)", 2D) = "white" {}
        _Illum ("Illumin (RGB)", 2D) = "white" {}
        _Emission ("Emission (Lightmapper)", Range(0,8)) = 1
        _Color ("_Color", Color) = (1,1,1,1)
    }

    SubShader
    {
        Tags { "RenderType"="Opaque" }
        Pass
        {
            Tags { "LightMode"="ForwardBase" }

            CGPROGRAM
            #pragma target 3.0
            #pragma vertex vert
            #pragma fragment frag
            #pragma multi_compile_fwdbase
            #pragma multi_compile_fog
            #include "UnityCG.cginc"
            #include "Lighting.cginc"

            sampler2D _MainTex;
            sampler2D _Illum;
            float4 _MainTex_ST, _Illum_ST;
            fixed4 _Color, _EmissiveColor;

            struct appdata
            {
                float4 vertex : POSITION;
                float3 normal : NORMAL;
                float2 uv : TEXCOORD0;
                float2 uv1 : TEXCOORD1;
            };

            struct v2f
            {
                float4 pos : SV_POSITION;
                float2 uv : TEXCOORD0;
                float2 illumUV : TEXCOORD1;
                float2 lightmapUV : TEXCOORD2;
                float3 worldNormal : TEXCOORD3;
                UNITY_FOG_COORDS(4)
            };

            v2f vert(appdata v)
            {
                v2f o;
                o.pos = UnityObjectToClipPos(v.vertex);
                o.uv = TRANSFORM_TEX(v.uv, _MainTex);
                o.illumUV = TRANSFORM_TEX(v.uv, _Illum);
                o.lightmapUV = v.uv1 * unity_LightmapST.xy + unity_LightmapST.zw;
                o.worldNormal = UnityObjectToWorldNormal(v.normal);
                UNITY_TRANSFER_FOG(o, o.pos);
                return o;
            }

            fixed4 frag(v2f i) : SV_Target
            {
                fixed3 baseColor = tex2D(_MainTex, i.uv).rgb * _Color.rgb;
                fixed3 lighting = ShadeSH9(float4(normalize(i.worldNormal), 1));
                #ifdef LIGHTMAP_ON
                lighting = DecodeLightmap(UNITY_SAMPLE_TEX2D(unity_Lightmap, i.lightmapUV));
                #endif
                lighting += _LightColor0.rgb * saturate(dot(normalize(i.worldNormal), _WorldSpaceLightPos0.xyz));
                fixed3 emissive = tex2D(_Illum, i.illumUV).rgb * _EmissiveColor.rgb;
                fixed4 color = fixed4(baseColor * lighting + emissive, 1);
                UNITY_APPLY_FOG(i.fogCoord, color);
                return color;
            }
            ENDCG
        }

        // Stock's generated surface shader has a ForwardAdd pass.  The VAB is
        // lit mainly by local lights, so omitting it makes the whole interior
        // black even though the material and textures are otherwise correct.
        Pass
        {
            Tags { "LightMode"="ForwardAdd" }
            Blend One One
            ZWrite Off

            CGPROGRAM
            #pragma target 3.0
            #pragma vertex vertAdd
            #pragma fragment fragAdd
            #pragma multi_compile_fwdadd_fullshadows
            #include "UnityCG.cginc"
            #include "Lighting.cginc"
            #include "AutoLight.cginc"

            sampler2D _MainTex;
            float4 _MainTex_ST;
            fixed4 _Color;

            struct appdataAdd
            {
                float4 vertex : POSITION;
                float3 normal : NORMAL;
                float2 uv : TEXCOORD0;
            };

            struct v2fAdd
            {
                float4 pos : SV_POSITION;
                float2 uv : TEXCOORD0;
                float3 worldNormal : TEXCOORD1;
                float3 worldPos : TEXCOORD2;
                LIGHTING_COORDS(3, 4)
            };

            v2fAdd vertAdd(appdataAdd v)
            {
                v2fAdd o;
                o.pos = UnityObjectToClipPos(v.vertex);
                o.uv = TRANSFORM_TEX(v.uv, _MainTex);
                o.worldNormal = UnityObjectToWorldNormal(v.normal);
                o.worldPos = mul(unity_ObjectToWorld, v.vertex).xyz;
                TRANSFER_VERTEX_TO_FRAGMENT(o);
                return o;
            }

            fixed4 fragAdd(v2fAdd i) : SV_Target
            {
                UNITY_LIGHT_ATTENUATION(attenuation, i, i.worldPos);
                fixed3 lightDirection = normalize(UnityWorldSpaceLightDir(i.worldPos));
                fixed diffuse = saturate(dot(normalize(i.worldNormal), lightDirection));
                fixed3 baseColor = tex2D(_MainTex, i.uv).rgb * _Color.rgb;
                return fixed4(baseColor * _LightColor0.rgb * diffuse * attenuation, 0);
            }
            ENDCG
        }
    }
}
