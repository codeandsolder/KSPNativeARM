Shader "Metal/KSP/Scenery/Unlit/Transparent"
{
    Properties
    {
        _MainTex ("MainTex (RGB Alpha(A))", 2D) = "white" {}
        _Color ("Color", Color) = (1,1,1,1)
        _Opacity ("_Opacity", Range(0,1)) = 1
        _Fresnel ("Fresnel", Range(0,10)) = 0
        [MaterialToggle] _FresnelInvert ("Invert Fresnel", Float) = 0
        _RimFalloff ("_RimFalloff", Range(0.01,5)) = 0.1
        _RimColor ("_RimColor", Color) = (0,0,0,0)
        _TemperatureColor ("_TemperatureColor", Color) = (0,0,0,0)
        _BurnColor ("Burn Color", Color) = (1,1,1,1)
        _UnderwaterFogFactor ("Underwater Fog Factor", Range(0,1)) = 0
    }
    SubShader
    {
        Tags { "Queue"="Transparent" "RenderType"="Transparent" "IgnoreProjector"="True" }
        Blend SrcAlpha OneMinusSrcAlpha
        ZWrite Off
        Pass
        {
            CGPROGRAM
            #pragma target 3.0
            #pragma vertex vert
            #pragma fragment frag
            #pragma multi_compile_fog
            #include "SceneryCore.cginc"
            sampler2D _MainTex;
            float4 _MainTex_ST;
            fixed4 _Color, _RimColor, _TemperatureColor, _BurnColor;
            float _Opacity, _Fresnel, _FresnelInvert, _RimFalloff, _UnderwaterFogFactor;
            struct appdata { float4 vertex:POSITION; float3 normal:NORMAL; float2 uv:TEXCOORD0; };
            struct v2f { float4 pos:SV_POSITION; float2 uv:TEXCOORD0; float3 worldPos:TEXCOORD1; float3 normal:TEXCOORD2; UNITY_FOG_COORDS(3) };
            v2f vert(appdata v)
            {
                v2f o; o.pos=UnityObjectToClipPos(v.vertex); o.uv=TRANSFORM_TEX(v.uv,_MainTex);
                o.worldPos=mul(unity_ObjectToWorld,v.vertex).xyz; o.normal=UnityObjectToWorldNormal(v.normal);
                UNITY_TRANSFER_FOG(o,o.pos); return o;
            }
            fixed4 frag(v2f i):SV_Target
            {
                float facing=saturate(dot(normalize(_WorldSpaceCameraPos.xyz-i.worldPos),normalize(i.normal)));
                float fresnel=pow(facing,_Fresnel);
                fresnel=(fresnel+_FresnelInvert)*(2-_FresnelInvert-fresnel);
                fixed4 sample=tex2D(_MainTex,i.uv)*_BurnColor;
                fixed3 source=sample.rgb*_Color.rgb+KSPSceneryRim(facing,_RimFalloff,_RimColor)+_TemperatureColor.rgb*_TemperatureColor.a;
                fixed3 color; float alpha;
                KSPSceneryUnderwater(i.worldPos,_UnderwaterFogFactor,sample.a*_Color.a*_Opacity*fresnel,source,color,alpha);
                fixed4 output=fixed4(color,alpha); UNITY_APPLY_FOG(i.fogCoord,output); return output;
            }
            ENDCG
        }
    }
    Fallback "Unlit/Transparent"
}
