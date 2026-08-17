Shader "Metal/KSP/Scenery/Diffuse Multiply (Fixed UV)"
{
    Properties
    {
        _Color ("Color", Color) = (1,1,1,1)
        _MainTex ("Base (RGB)", 2D) = "white" {}
        _Tiling ("Tiling", Float) = 1
        _UnderwaterFogFactor ("Underwater Fog Factor", Range(0, 1)) = 0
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
            #include "UnityCG.cginc"
            #include "Lighting.cginc"

            sampler2D _MainTex;
            fixed4 _Color;
            float _Tiling;
            struct appdata { float4 vertex : POSITION; float3 normal : NORMAL; };
            struct v2f { float4 pos : SV_POSITION; float2 uv : TEXCOORD0; float3 normal : TEXCOORD1; };
            v2f vert(appdata v)
            {
                v2f o;
                o.pos = UnityObjectToClipPos(v.vertex);
                o.uv = v.vertex.xz * _Tiling;
                o.normal = UnityObjectToWorldNormal(v.normal);
                return o;
            }
            fixed4 frag(v2f i) : SV_Target
            {
                fixed3 albedo = lerp(_Color.rgb, tex2D(_MainTex, i.uv).rgb, _Color.a);
                fixed3 lighting = _LightColor0.rgb * saturate(dot(normalize(i.normal), _WorldSpaceLightPos0.xyz));
                return fixed4(albedo * lighting, 1);
            }
            ENDCG
        }
    }
}
