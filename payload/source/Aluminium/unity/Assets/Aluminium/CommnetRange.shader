Shader "Metal/Shader Forge/CommnetRange"
{
    Properties
    {
        _MainTex ("MainTex", 2D) = "white" {}
        _MainTexPower ("MainTexPower", Float) = 1
        _TintColor ("TintColor", Color) = (0.5,0.5,0.5,1)
        _NormalMap ("NormalMap", 2D) = "bump" {}
        _NormalStrength ("NormalStrength", Float) = 1
        _FalloffPower ("FalloffPower", Range(0,10)) = 1
        _MainAnimU ("MainAnimU", Float) = 0
        _MainAnimV ("MainAnimV", Float) = 0
        _NormAnimU ("NormAnimU", Float) = 0
        _NormAnimV ("NormAnimV", Float) = 0
        [HideInInspector] _Cutoff ("Alpha cutoff", Range(0,1)) = 0.5
    }
    SubShader
    {
        Tags { "IgnoreProjector"="True" "Queue"="Transparent" "RenderType"="Transparent" }
        Cull Front
        ZWrite Off
        ZTest LEqual
        Blend SrcAlpha OneMinusSrcAlpha
        Pass
        {
            CGPROGRAM
            #pragma vertex vert
            #pragma fragment frag
            #pragma target 3.0
            #include "UnityCG.cginc"

            sampler2D _MainTex, _NormalMap;
            float4 _MainTex_ST, _NormalMap_ST;
            fixed4 _TintColor;
            half _MainTexPower, _NormalStrength, _FalloffPower;
            half _MainAnimU, _MainAnimV, _NormAnimU, _NormAnimV;

            struct appdata { float4 vertex:POSITION; float3 normal:NORMAL; float2 uv:TEXCOORD0; };
            struct v2f { float4 vertex:SV_POSITION; float2 uv:TEXCOORD0; float3 normal:TEXCOORD1; float3 viewDir:TEXCOORD2; };

            v2f vert(appdata v)
            {
                v2f o;
                float3 worldPos = mul(unity_ObjectToWorld, v.vertex).xyz;
                o.vertex = UnityObjectToClipPos(v.vertex);
                o.uv = TRANSFORM_TEX(v.uv, _MainTex);
                o.normal = UnityObjectToWorldNormal(v.normal);
                o.viewDir = _WorldSpaceCameraPos.xyz - worldPos;
                return o;
            }

            fixed4 frag(v2f i) : SV_Target
            {
                float2 mainUV = i.uv + _Time.y * float2(_MainAnimU, _MainAnimV);
                fixed4 main = tex2D(_MainTex, mainUV);
                float2 normalUV = i.uv + _Time.y * float2(_NormAnimU, _NormAnimV);
                float3 bump = UnpackNormal(tex2D(_NormalMap, normalUV));
                float3 normal = normalize(i.normal + bump * _NormalStrength);
                float rim = pow(saturate(1.0 - abs(dot(normalize(normal), normalize(i.viewDir)))), _FalloffPower);
                fixed alpha = saturate(main.a * _TintColor.a * rim);
                return fixed4(main.rgb * _MainTexPower * _TintColor.rgb, alpha);
            }
            ENDCG
        }
    }
    Fallback "Transparent/Diffuse"
}
