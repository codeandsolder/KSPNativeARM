Shader "Metal/KSP/Scenery/Emissive/Lightmapper_Specular"
{
    Properties
    {
        _EmissiveColor ("_EmissiveColor", Color) = (0,0,0,1)
        _SpecColor ("Specular Color", Color) = (0.5,0.5,0.5,1)
        _Shininess ("Shininess", Range(0.03,1)) = 0.4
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

            sampler2D _MainTex, _Illum;
            float4 _MainTex_ST, _Illum_ST;
            fixed4 _Color, _EmissiveColor;
            float _Shininess;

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
                float3 worldPos : TEXCOORD3;
                float3 worldNormal : TEXCOORD4;
                UNITY_FOG_COORDS(5)
            };
            v2f vert(appdata v)
            {
                v2f o;
                o.pos = UnityObjectToClipPos(v.vertex);
                o.uv = TRANSFORM_TEX(v.uv, _MainTex);
                o.illumUV = TRANSFORM_TEX(v.uv, _Illum);
                o.lightmapUV = v.uv1 * unity_LightmapST.xy + unity_LightmapST.zw;
                o.worldPos = mul(unity_ObjectToWorld, v.vertex).xyz;
                o.worldNormal = UnityObjectToWorldNormal(v.normal);
                UNITY_TRANSFER_FOG(o, o.pos);
                return o;
            }
            fixed4 frag(v2f i) : SV_Target
            {
                float3 normal = normalize(i.worldNormal);
                float3 viewDir = normalize(_WorldSpaceCameraPos.xyz - i.worldPos);
                float3 lightDir = _WorldSpaceLightPos0.xyz;
                float3 halfDir = normalize(viewDir + lightDir);
                float diffuse = max(dot(normal, lightDir), 0);
                float specular = pow(max(dot(normal, halfDir), 0), _Shininess * 128) * 0.5;
                fixed3 baseColor = tex2D(_MainTex, i.uv).rgb * _Color.rgb;
                fixed3 lighting = ShadeSH9(float4(normal, 1));
                #ifdef LIGHTMAP_ON
                lighting = DecodeLightmap(UNITY_SAMPLE_TEX2D(unity_Lightmap, i.lightmapUV));
                #endif
                fixed3 color = baseColor * (lighting + _LightColor0.rgb * diffuse);
                color += _LightColor0.rgb * _SpecColor.rgb * specular;
                color += tex2D(_Illum, i.illumUV).rgb * _EmissiveColor.rgb;
                fixed4 output = fixed4(color, 1);
                UNITY_APPLY_FOG(i.fogCoord, output);
                return output;
            }
            ENDCG
        }
    }
}
