Shader "Metal/AtmosphereFromSpace"
{
    // Reconstructed one-for-one from stock GLCore AtmosphereFromSpace (resources.assets:280).
    Properties
    {
        _v4CameraPos ("Camera Position", Vector) = (0,0,0,0)
        _v4LightDir ("Light Direction", Vector) = (0,0,0,0)
        _cInvWaveLength ("Inverse WaveLength", Color) = (0,0,0,0)
        _fCameraHeight ("Camera Height", Float) = 0
        _fCameraHeight2 ("Camera Height2", Float) = 0
        _fOuterRadius ("Outer Radius", Float) = 0
        _fOuterRadius2 ("Outer Radius 2", Float) = 0
        _fInnerRadius ("Inner Radius", Float) = 0
        _fInnerRadius2 ("Inner Radius 2", Float) = 0
        _fKrESun ("KrESun", Float) = 0
        _fKmESun ("KmESun", Float) = 0
        _fKr4PI ("Kr4PI", Float) = 0
        _fKm4PI ("Km4PI", Float) = 0
        _fScale ("Scale", Float) = 0
        _fScaleDepth ("Scale Depth", Float) = 0
        _fScaleOverScaleDepth ("Scale Over Scale Depth", Float) = 0
        _Samples ("Samples", Float) = 0
        _G ("G", Float) = 0
        _G2 ("G2", Float) = 0
    }
    SubShader
    {
        Tags { "Queue"="Transparent" }
        Pass
        {
            Tags { "Queue"="Transparent" }
            Cull Front
            Blend One One
            CGPROGRAM
            #pragma target 3.0
            #pragma vertex vert
            #pragma fragment frag
            #include "UnityCG.cginc"
            float4 _v4CameraPos, _v4LightDir, _cInvWaveLength;
            float _fCameraHeight, _fCameraHeight2, _fOuterRadius, _fOuterRadius2, _fInnerRadius, _fInnerRadius2;
            float _fKrESun, _fKmESun, _fKr4PI, _fKm4PI, _fScale, _fScaleDepth, _fScaleOverScaleDepth, _Samples, _G, _G2;
            struct appdata { float4 vertex:POSITION; };
            struct v2f { float4 pos:SV_POSITION; float3 rayleigh:COLOR0; float3 mie:COLOR1; float3 view:TEXCOORD0; };
            float Scale(float cosine)
            {
                float x=1-cosine;
                return exp(-0.00287+x*(0.459+x*(3.83+x*(-6.8+x*5.25))));
            }
            v2f vert(appdata v)
            {
                v2f o;
                float3 ray=v.vertex.xyz-_v4CameraPos.xyz;
                float farDistance=length(ray);
                ray/=farDistance;
                float cameraDot=dot(_v4CameraPos.xyz,ray);
                float b=2*cameraDot;
                float nearDistance=(-b-sqrt(max(0,b*b-4*(_fCameraHeight2-_fOuterRadius2))))*0.5;
                farDistance-=nearDistance;
                float3 start=_v4CameraPos.xyz+ray*nearDistance;
                float sampleLength=farDistance/_Samples;
                float scaledLength=sampleLength*_fScale;
                float3 samplePoint=start+ray*(sampleLength*0.5);
                float sampleHeight=length(samplePoint);
                float depth=exp((_fInnerRadius-sampleHeight)*_fScaleOverScaleDepth);
                float lightAngle=dot(_v4LightDir.xyz,samplePoint)/sampleHeight;
                float cameraAngle=dot(-ray,samplePoint)/sampleHeight;
                float scatter=depth*_fScaleDepth*(Scale(lightAngle)-Scale(cameraAngle));
                float startScale=_fScaleDepth*Scale(dot(ray,start)/_fOuterRadius);
                scatter+=exp(-1/_fScaleDepth)*startScale;
                float3 attenuation=exp(-(_cInvWaveLength.rgb*_fKr4PI+_fKm4PI)*scatter);
                float3 front=scaledLength*depth*attenuation;
                o.pos=UnityObjectToClipPos(v.vertex);
                o.rayleigh=front*(_cInvWaveLength.rgb*_fKrESun);
                o.mie=front*_fKmESun;
                o.view=_v4CameraPos.xyz-v.vertex.xyz;
                return o;
            }
            float4 frag(v2f i):SV_Target
            {
                float cosine=dot(_v4LightDir.xyz,i.view)/length(i.view);
                float cosine2=cosine*cosine;
                float rayleighPhase=0.75*(1+cosine2);
                float miePhase=1.5*((1-_G2)/(2+_G2))*(1+cosine2)/pow(1+_G2-2*_G*cosine,1.5);
                float3 color=i.rayleigh*rayleighPhase+i.mie*miePhase;
                return float4(color,color.b);
            }
            ENDCG
        }
    }
    Fallback Off
}
