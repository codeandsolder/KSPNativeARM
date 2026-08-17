Shader "Metal/KSP/Scenery/Alpha/Translucent"
{
    Properties
    {
        _MainTex ("MainTex (RGBA)", 2D) = "white" {}
        _Color ("TintColor", Color) = (1,1,1,1)
        _Opacity ("_Opacity", Range(0,1)) = 1
        _Fresnel ("Fresnel", Range(0,10)) = 0
        [MaterialToggle] _FresnelInvert ("Invert Fresnel", Float) = 0
        _RimFalloff ("Rim Falloff", Range(0.01,5)) = 0.1
        _RimColor ("Rim Color", Color) = (0,0,0,0)
        _UnderwaterFogFactor ("Underwater Fog Factor", Range(0,1)) = 0
    }
    SubShader
    {
        Tags { "Queue"="Transparent" "RenderType"="Transparent" }
        Blend SrcAlpha OneMinusSrcAlpha
        ZWrite Off
        Pass
        {
            Tags { "LightMode"="ForwardBase" }
            CGPROGRAM
            #pragma target 3.0
            #pragma vertex vert
            #pragma fragment frag
            #pragma multi_compile_fwdbase
            #pragma multi_compile_fog
            #include "SceneryCore.cginc"
            sampler2D _MainTex;
            float4 _MainTex_ST;
            fixed4 _Color, _RimColor;
            float _Opacity, _Fresnel, _FresnelInvert, _RimFalloff, _UnderwaterFogFactor;
            struct appdata { float4 vertex:POSITION; float3 normal:NORMAL; float2 uv:TEXCOORD0; float2 uv1:TEXCOORD1; };
            struct v2f { float4 pos:SV_POSITION; float2 uv:TEXCOORD0; float2 lightmapUV:TEXCOORD1; float3 worldPos:TEXCOORD2; float3 normal:TEXCOORD3; UNITY_FOG_COORDS(4) };
            v2f vert(appdata v)
            {
                v2f o; o.pos=UnityObjectToClipPos(v.vertex); o.uv=TRANSFORM_TEX(v.uv,_MainTex);
                o.lightmapUV=v.uv1*unity_LightmapST.xy+unity_LightmapST.zw; o.worldPos=mul(unity_ObjectToWorld,v.vertex).xyz;
                o.normal=UnityObjectToWorldNormal(v.normal); UNITY_TRANSFER_FOG(o,o.pos); return o;
            }
            fixed4 frag(v2f i):SV_Target
            {
                float3 n=normalize(i.normal); float facing=saturate(dot(normalize(_WorldSpaceCameraPos.xyz-i.worldPos),n));
                float fresnel=pow(facing,_Fresnel); fresnel=(fresnel+_FresnelInvert)*(2-_FresnelInvert-fresnel);
                fixed4 sample=tex2D(_MainTex,i.uv); fixed3 source=sample.rgb*_Color.rgb,baseColor; float underwaterAlpha;
                KSPSceneryUnderwater(i.worldPos,_UnderwaterFogFactor,_Opacity,source,baseColor,underwaterAlpha);
                fixed3 lighting=KSPSceneryAmbient(n,i.lightmapUV);
                #ifndef LIGHTMAP_ON
                lighting+=_LightColor0.rgb*max(dot(n,_WorldSpaceLightPos0.xyz),0);
                #endif
                fixed4 output=fixed4(baseColor*lighting+KSPSceneryRim(facing,_RimFalloff,_RimColor)*underwaterAlpha,sample.a*_Color.a*underwaterAlpha*fresnel);
                UNITY_APPLY_FOG(i.fogCoord,output); return output;
            }
            ENDCG
        }
    }
    Fallback "Diffuse"
}
