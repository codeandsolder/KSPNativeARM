Shader "Metal/Shader Forge/Monolith"
{
    Properties
    {
        _Color ("Color", Color) = (1,1,1,1)
        _BumpMap ("BumpMap", 2D) = "bump" {}
        _MainTex ("MainTex", 2D) = "white" {}
        _Emissive ("Emissive", 2D) = "white" {}
        _EmissiveMask ("EmissiveMask", 2D) = "white" {}
        _AnimSpeed ("AnimSpeed", Float) = 1
        _EmissiveTint ("EmissiveTint", Color) = (1,1,1,1)
        _EmissiveFactor ("EmissiveFactor", Range(0,1)) = 0
        _EmissiveMin ("EmissiveMin", Range(0,1)) = 0
        _EmissiveMax ("EmissiveMax", Range(0,1)) = 0
        _Specular ("Specular", Color) = (1,1,1,1)
        _Gloss ("Gloss", Range(0,1)) = 0
    }

    SubShader
    {
        Tags { "RenderType"="Opaque" }

        CGPROGRAM
        #include "Lighting.cginc"
        #pragma target 3.0
        #pragma surface surf Monolith noforwardadd exclude_path:prepass exclude_path:deferred

        sampler2D _BumpMap;
        sampler2D _MainTex;
        sampler2D _Emissive;
        sampler2D _EmissiveMask;
        fixed4 _Color;
        fixed4 _EmissiveTint;
        fixed4 _Specular;
        half _Gloss;
        half _AnimSpeed;
        half _EmissiveFactor;
        half _EmissiveMin;
        half _EmissiveMax;
        float4 _TimeEditor;

        struct Input
        {
            float2 uv_BumpMap;
            float2 uv_MainTex;
            float2 uv_Emissive;
            float2 uv_EmissiveMask;
        };

        inline fixed4 LightingMonolith(SurfaceOutput s, half3 viewDir, UnityGI gi)
        {
            half3 normal = normalize(s.Normal);
            half3 halfDirection = normalize(viewDir + gi.light.dir);
            half diffuse = max(dot(normal, gi.light.dir), 0);
            half specularPower = exp2(_Gloss * 10 + 1);
            half specular = pow(max(dot(normal, halfDirection), 0), specularPower);

            fixed4 output;
            output.rgb = s.Albedo * gi.light.color * diffuse
                + _Specular.rgb * gi.light.color * specular;
            #ifdef UNITY_LIGHT_FUNCTION_APPLY_INDIRECT
                output.rgb += s.Albedo * gi.indirect.diffuse * 2;
            #endif
            output.a = 1;
            return output;
        }

        inline void LightingMonolith_GI(SurfaceOutput s, UnityGIInput data, inout UnityGI gi)
        {
            LightingLambert_GI(s, data, gi);
        }

        void surf(Input IN, inout SurfaceOutput o)
        {
            o.Normal = UnpackNormalDXT5nm(tex2D(_BumpMap, IN.uv_BumpMap));
            o.Albedo = tex2D(_MainTex, IN.uv_MainTex).rgb * _Color.rgb;

            half pulse = max(sin((_Time.y + _TimeEditor.y) * _AnimSpeed), 0);
            pulse = lerp(_EmissiveMin, _EmissiveMax, pulse) * _EmissiveFactor;
            o.Emission = tex2D(_Emissive, IN.uv_Emissive).rgb
                * _EmissiveTint.rgb
                * tex2D(_EmissiveMask, IN.uv_EmissiveMask).r
                * pulse;
            o.Alpha = 1;
        }
        ENDCG

        Pass
        {
            Name "FORWARD_DELTA"
            Tags { "LightMode"="ForwardAdd" "RenderType"="Opaque" "SHADOWSUPPORT"="true" }
            ZWrite On
            Blend One One

            CGPROGRAM
            #pragma target 3.0
            #pragma vertex vertAdd
            #pragma fragment fragAdd
            #pragma multi_compile_fwdadd_fullshadows
            #pragma multi_compile_fog
            #include "UnityCG.cginc"
            #include "Lighting.cginc"
            #include "AutoLight.cginc"

            sampler2D _BumpMap;
            sampler2D _MainTex;
            float4 _BumpMap_ST;
            float4 _MainTex_ST;
            fixed4 _Color;
            fixed4 _Specular;
            half _Gloss;

            struct appdataAdd
            {
                float4 vertex : POSITION;
                float3 normal : NORMAL;
                float4 tangent : TANGENT;
                float2 uv : TEXCOORD0;
            };

            struct v2fAdd
            {
                float4 pos : SV_POSITION;
                float4 uv : TEXCOORD0;
                float3 worldPosition : TEXCOORD1;
                half3 worldNormal : TEXCOORD2;
                half3 worldTangent : TEXCOORD3;
                half3 worldBitangent : TEXCOORD4;
                LIGHTING_COORDS(5, 6)
                UNITY_FOG_COORDS(7)
            };

            v2fAdd vertAdd(appdataAdd v)
            {
                v2fAdd o;
                o.pos = UnityObjectToClipPos(v.vertex);
                o.uv.xy = TRANSFORM_TEX(v.uv, _MainTex);
                o.uv.zw = TRANSFORM_TEX(v.uv, _BumpMap);
                o.worldPosition = mul(unity_ObjectToWorld, v.vertex).xyz;
                o.worldNormal = normalize(UnityObjectToWorldNormal(v.normal));
                o.worldTangent = normalize(UnityObjectToWorldDir(v.tangent.xyz));
                o.worldBitangent = normalize(cross(o.worldNormal, o.worldTangent)
                    * v.tangent.w * unity_WorldTransformParams.w);
                TRANSFER_VERTEX_TO_FRAGMENT(o);
                UNITY_TRANSFER_FOG(o, o.pos);
                return o;
            }

            fixed4 fragAdd(v2fAdd i) : SV_Target
            {
                UNITY_LIGHT_ATTENUATION(attenuation, i, i.worldPosition);

                half3 normalTS = UnpackNormalDXT5nm(tex2D(_BumpMap, i.uv.zw));
                half3 normal = normalize(
                    i.worldTangent * normalTS.x
                    + i.worldBitangent * normalTS.y
                    + i.worldNormal * normalTS.z);
                half3 lightDirection = normalize(UnityWorldSpaceLightDir(i.worldPosition));
                half3 viewDirection = normalize(UnityWorldSpaceViewDir(i.worldPosition));
                half diffuse = max(dot(normal, lightDirection), 0);
                half specularPower = exp2(_Gloss * 10 + 1);
                half specular = pow(max(dot(normal, normalize(viewDirection + lightDirection)), 0),
                    specularPower);

                fixed3 albedo = tex2D(_MainTex, i.uv.xy).rgb * _Color.rgb;
                fixed4 output = fixed4(
                    (albedo * diffuse + _Specular.rgb * specular)
                    * _LightColor0.rgb * attenuation,
                    0);
                UNITY_APPLY_FOG_COLOR(i.fogCoord, output, fixed4(0,0,0,0));
                return output;
            }
            ENDCG
        }
    }

    Fallback "Diffuse"
}
