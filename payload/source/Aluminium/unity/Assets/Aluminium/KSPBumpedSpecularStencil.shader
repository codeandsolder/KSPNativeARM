Shader "Metal/KSP/Bumped Specular (Stencil)"
{
    Properties
    {
        _MainTex ("_MainTex (RGB spec(A))", 2D) = "gray" {}
        _BumpMap ("_BumpMap", 2D) = "bump" {}
        _CutoffMap ("Cutoff", 2D) = "white" {}
        _Color ("_Color", Color) = (1,1,1,1)
        _SpecColor ("_SpecColor", Color) = (0.5,0.5,0.5,1)
        _Shininess ("_Shininess", Range(0.03,1)) = 0.4
        _RimFalloff ("_RimFalloff", Range(0.01,5)) = 0.1
        _RimColor ("_RimColor", Color) = (0,0,0,0)
        _TemperatureColor ("_TemperatureColor", Color) = (0,0,0,0)
        _BurnColor ("Burn Color", Color) = (1,1,1,1)
        _UnderwaterFogFactor ("Underwater Fog Factor", Range(0,1)) = 0
    }
    SubShader
    {
        Tags { "Queue"="AlphaTest" "IgnoreProjector"="True" "RenderType"="TransparentCutout" }
        LOD 300
        Cull Off

        Pass
        {
            Name "FORWARD"
            Tags { "LightMode"="ForwardBase" }

            CGPROGRAM
            #pragma target 3.0
            #pragma vertex vert
            #pragma fragment frag

            #include "UnityCG.cginc"
            #include "Lighting.cginc"

            sampler2D _MainTex, _BumpMap, _CutoffMap;
            float4 _MainTex_ST, _BumpMap_ST, _CutoffMap_ST;
            fixed4 _Color, _RimColor, _TemperatureColor, _BurnColor;
            half _Shininess, _RimFalloff;

            struct appdata
            {
                float4 vertex : POSITION;
                float3 normal : NORMAL;
                float4 tangent : TANGENT;
                float2 uv : TEXCOORD0;
            };

            struct v2f
            {
                float4 pos : SV_POSITION;
                float2 mainUV : TEXCOORD0;
                float2 cutoffUV : TEXCOORD1;
                float3 worldNormal : TEXCOORD2;
                float3 worldPosition : TEXCOORD3;
            };

            v2f vert(appdata vertex)
            {
                v2f output;
                output.pos = UnityObjectToClipPos(vertex.vertex);
                output.mainUV = TRANSFORM_TEX(vertex.uv, _MainTex);
                output.cutoffUV = TRANSFORM_TEX(vertex.uv, _CutoffMap);
                output.worldPosition = mul(unity_ObjectToWorld, vertex.vertex).xyz;
                output.worldNormal = UnityObjectToWorldNormal(vertex.normal);
                return output;
            }

            fixed4 frag(v2f input, fixed facing : VFACE) : SV_Target
            {
                fixed4 albedo = tex2D(_MainTex, input.mainUV) * _Color * _BurnColor;
                clip(tex2D(_CutoffMap, input.cutoffUV).r - 0.5);

                // The ram-air canopy is a thin, double-sided shell. Its stock
                // tangent-space normal/specular response aliases violently on
                // Metal, so light the printed fabric with its geometric normal
                // and flip that normal for the back face.
                float faceSign = facing >= 0.0 ? 1.0 : -1.0;
                float3 worldNormal = normalize(input.worldNormal) * faceSign;
                float3 viewDirection = normalize(_WorldSpaceCameraPos.xyz - input.worldPosition);
                float3 lightDirection = normalize(UnityWorldSpaceLightDir(input.worldPosition));

                half diffuse = saturate(dot(worldNormal, lightDirection));
                half3 ambient = max(ShadeSH9(float4(worldNormal, 1.0)), 0.18);
                half rim = 1.0 - saturate(dot(viewDirection, worldNormal));
                half3 emission = _RimColor.rgb * pow(rim, _RimFalloff) * _RimColor.a
                    + _TemperatureColor.rgb * _TemperatureColor.a;

                half3 lighting = min(ambient + _LightColor0.rgb * diffuse * 0.8, 1.2);
                half3 colour = albedo.rgb * lighting + emission;
                return fixed4(colour, 1.0);
            }
            ENDCG
        }
    }
    Fallback "Metal/KSP/Bumped Specular"
}
