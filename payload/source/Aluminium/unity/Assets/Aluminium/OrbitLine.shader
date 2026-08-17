Shader "Metal/KSP/Orbit Line"
{
    Properties
    {
        _TintColor ("Tint Color", Color) = (0.5,0.5,0.5,0.5)
        _MainTex ("Particle Texture", 2D) = "white" {}
        _InvFade ("Soft Particles Factor", Range(0.01,3)) = 1
        _FadeStrength ("Fade Strength", Range(0,1)) = 1
        _FadeSign ("Fade Direction", Range(-1,1)) = 1
    }
    SubShader
    {
        Tags { "Queue"="Transparent" "RenderType"="Transparent" "IgnoreProjector"="True" }
        Blend SrcAlpha OneMinusSrcAlpha
        ZWrite Off
        Cull Off
        Pass
        {
            CGPROGRAM
            #pragma target 3.0
            #pragma vertex vert
            #pragma fragment frag
            #pragma multi_compile_particles
            #include "UnityCG.cginc"
            sampler2D _MainTex;
            float4 _MainTex_ST;
            fixed4 _TintColor;
            float _InvFade, _FadeStrength, _FadeSign;
            #ifdef SOFTPARTICLES_ON
            sampler2D _CameraDepthTexture;
            #endif
            struct appdata { float4 vertex:POSITION; fixed4 color:COLOR; float2 uv:TEXCOORD0; };
            struct v2f
            {
                float4 pos:SV_POSITION;
                fixed4 color:COLOR;
                float2 uv:TEXCOORD0;
                #ifdef SOFTPARTICLES_ON
                float4 projPos:TEXCOORD1;
                #endif
            };
            v2f vert(appdata v)
            {
                v2f o; o.pos=UnityObjectToClipPos(v.vertex); o.color=v.color; o.uv=TRANSFORM_TEX(v.uv,_MainTex);
                #ifdef SOFTPARTICLES_ON
                o.projPos=ComputeScreenPos(o.pos); COMPUTE_EYEDEPTH(o.projPos.z);
                #endif
                return o;
            }
            fixed4 frag(v2f i):SV_Target
            {
                fixed4 color=2*i.color*_TintColor;
                #ifdef SOFTPARTICLES_ON
                float sceneZ=LinearEyeDepth(SAMPLE_DEPTH_TEXTURE_PROJ(_CameraDepthTexture,UNITY_PROJ_COORD(i.projPos)));
                color.a*=saturate(_InvFade*(sceneZ-i.projPos.z));
                #endif
                fixed4 sample=tex2D(_MainTex,i.uv*_FadeSign);
                return fixed4(color.rgb*sample.rgb,saturate(lerp(1,color.a*sample.a,_FadeStrength)));
            }
            ENDCG
        }
    }
}
