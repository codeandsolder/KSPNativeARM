Shader "Metal/AtmosphereFromGround"
{
    // Reconstructed one-for-one from stock GLCore AtmosphereFromGround (resources.assets:286).
    Properties
    {
        _OffsetTransform ("Offset Transform", Vector) = (0,0,0,1)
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
        _fExposure ("Exposure", Float) = 0
        _fCamHeightUnderwater ("Camera Depth", Float) = 0
        _underwaterOpacityAltBase ("Underwater Opacity Base", Float) = 0
        _underwaterOpacityAltMult ("Underwater Opacity Alt Mult", Float) = 0
        _underwaterColorStart ("Underwater Color Start", Color) = (0,0,0,0)
        _underwaterColorEnd ("Underwater Color End", Color) = (0,0,0,0)
        _lightDot ("Light dot with upaxis", Float) = 0
    }
    SubShader
    {
        Tags { "Queue"="Transparent" }
        Pass
        {
            Tags { "Queue"="Transparent" }
            Cull Front
            Blend One OneMinusSrcAlpha
            CGPROGRAM
            #pragma target 3.0
            #pragma vertex vert
            #pragma fragment frag
            #include "UnityCG.cginc"

            float3 _OffsetTransform;
            float4 _v4CameraPos, _v4LightDir, _cInvWaveLength;
            float _fCameraHeight, _fCameraHeight2, _fOuterRadius, _fOuterRadius2, _fInnerRadius, _fInnerRadius2;
            float _fKrESun, _fKmESun, _fKr4PI, _fKm4PI, _fScale, _fScaleDepth, _fScaleOverScaleDepth, _Samples, _G, _G2, _fExposure;
            float _fCamHeightUnderwater, _underwaterOpacityAltBase, _underwaterOpacityAltMult, _lightDot;
            float4 _underwaterColorStart, _underwaterColorEnd;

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
                float3 camera=_v4CameraPos.xyz-_OffsetTransform;
                float3 transformedVertex=mul(v.vertex,unity_ObjectToWorld).xyz;
                float3 ray=transformedVertex-camera;
                float farDistance=length(ray);
                ray/=farDistance;

                float cameraAngle=dot(ray,camera)/length(camera);
                float cameraDepth=exp(abs(_fInnerRadius-_fCameraHeight)*_fScaleOverScaleDepth);
                float cameraOffset=cameraDepth*(-_fScaleDepth)*Scale(cameraAngle);
                float sampleLength=farDistance/_Samples;
                float scaledLength=sampleLength*_fScale;
                float3 sampleRay=ray*sampleLength;
                float3 samplePoint=camera+sampleRay*0.5;
                float3 coefficients=_cInvWaveLength.rgb*_fKr4PI+_fKm4PI;
                float3 front=0;

                [unroll] for(int sample=0;sample<3;sample++)
                {
                    float height=length(samplePoint);
                    float depth=exp(abs(_fInnerRadius-height)*_fScaleOverScaleDepth);
                    float lightAngle=dot(_v4LightDir.xyz,samplePoint)/height;
                    float cameraSampleAngle=dot(ray,samplePoint)/height;
                    float scatter=cameraOffset+depth*_fScaleDepth*(Scale(cameraSampleAngle)-Scale(lightAngle));
                    float3 attenuation=exp(-coefficients*scatter);
                    front+=attenuation*(depth*scaledLength);
                    samplePoint+=sampleRay;
                }

                o.pos=UnityObjectToClipPos(v.vertex);
                o.rayleigh=front*(_cInvWaveLength.rgb*_fKrESun);
                o.mie=front*_fKmESun;
                o.view=camera-v.vertex.xyz;
                return o;
            }

            float4 frag(v2f i):SV_Target
            {
                float3 vertexPosition=_v4CameraPos.xyz-i.view;
                float vertexHeight=length(mul(vertexPosition,(float3x3)unity_ObjectToWorld));
                float cameraHeight=length(mul(_v4CameraPos.xyz,(float3x3)unity_ObjectToWorld));
                float altitudeDelta=abs(cameraHeight-vertexHeight);
                float underwater=saturate((_underwaterOpacityAltBase*(1+altitudeDelta*0.03)+_underwaterOpacityAltMult*_fCamHeightUnderwater)*sign(_fCamHeightUnderwater));

                float cosine=dot(_v4LightDir.xyz,i.view)/length(i.view);
                float cosine2=cosine*cosine;
                float rayleighPhase=0.75*(1+cosine2);
                float miePhase=1.5*((1-_G2)/(2+_G2))*(1+cosine2)/pow(1+_G2-2*_G*cosine,1.5);
                float3 scattering=saturate(i.rayleigh*rayleighPhase+i.mie*miePhase);
                float4 color=1-exp2(-float4(scattering,scattering.b)*_fExposure);

                float4 underwaterColor=lerp(_underwaterColorStart,_underwaterColorEnd,_fCamHeightUnderwater);
                underwaterColor=_lightDot*(underwaterColor-float4(0,0,0,1))+float4(0,0,0,1);
                return lerp(color,underwaterColor,underwater);
            }
            ENDCG
        }
    }
    Fallback Off
}
