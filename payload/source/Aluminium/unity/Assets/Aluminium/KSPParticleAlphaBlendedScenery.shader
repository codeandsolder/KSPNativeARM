Shader "Metal/KSP/Particles/Alpha Blended Scenery"
{
    // The stock scenery variant is routed to KSP/Particles/Alpha Blended.
    // It has the same material ABI and render state, but retains a distinct
    // Metal name so it can be selected without collapsing its identity.
    Properties
    {
        _TintColor ("Tint Color", Color) = (0.5,0.5,0.5,0.5)
        _MainTex ("Particle Texture", 2D) = "white" {}
        _InvFade ("Soft Particles Factor", Range(0.01,3.0)) = 1.0
        [PerRendererData] _UnderwaterFogFactor ("Underwater Fog Factor", Range(0,1)) = 0
    }
    SubShader
    {
        Tags { "Queue"="Transparent" "IgnoreProjector"="True" "RenderType"="Transparent" }
        Blend SrcAlpha OneMinusSrcAlpha
        ColorMask RGB
        Cull Off Lighting Off ZWrite Off
        Pass
        {
            CGPROGRAM
            #pragma target 3.0
            #pragma vertex vert
            #pragma fragment frag
            #pragma multi_compile_particles
            #include "UnityCG.cginc"
            #include "KSPParticleCommon.cginc"

            sampler2D _MainTex;
            sampler2D _CameraDepthTexture;
            fixed4 _TintColor;
            float4 _MainTex_ST;
            float _InvFade;

            struct appdata_t { float4 vertex:POSITION; fixed4 color:COLOR; float2 texcoord:TEXCOORD0; };
            struct v2f
            {
                float4 vertex:SV_POSITION;
                fixed4 color:COLOR;
                float2 texcoord:TEXCOORD0;
                #ifdef SOFTPARTICLES_ON
                float4 projPos:TEXCOORD1;
                #endif
                float3 worldPos:TEXCOORD2;
            };

            v2f vert(appdata_t v)
            {
                v2f o;
                o.vertex=UnityObjectToClipPos(v.vertex);
                #ifdef SOFTPARTICLES_ON
                o.projPos=ComputeScreenPos(o.vertex);
                COMPUTE_EYEDEPTH(o.projPos.z);
                #endif
                o.color=v.color;
                o.texcoord=TRANSFORM_TEX(v.texcoord,_MainTex);
                o.worldPos=mul(unity_ObjectToWorld,v.vertex).xyz;
                return o;
            }

            fixed4 frag(v2f i):SV_Target
            {
                #ifdef SOFTPARTICLES_ON
                float sceneZ=LinearEyeDepth(UNITY_SAMPLE_DEPTH(tex2Dproj(_CameraDepthTexture,UNITY_PROJ_COORD(i.projPos))));
                i.color.a*=saturate(_InvFade*(sceneZ-i.projPos.z));
                #endif
                float4 rgba=2.0*i.color*_TintColor*tex2D(_MainTex,i.texcoord);
                float4 fog=KSPParticleUnderwaterFog(i.worldPos,rgba.rgb);
                float alpha=rgba.a*fog.a;
                clip(alpha-0.01); // Stock AlphaTest Greater .01, after underwater alpha.
                return float4(fog.rgb,alpha);
            }
            ENDCG
        }
    }
}
