Shader "Metal/GroundFromSpace"
{
    // Reconstructed one-for-one from stock GLCore GroundFromSpace (resources.assets:291).
    Properties
    {
        _CameraPosition ("Camera Position", Vector) = (0,0,0,0)
        _LightDir ("Light Direction", Vector) = (0,0,0,0)
        _InvWaveLength ("Inverse WaveLength", Color) = (0,0,0,0)
        _CameraHeight ("Camera Height", Float) = 0
        _CameraHeight2 ("Camera Height2", Float) = 0
        _OuterRadius ("Outer Radius", Float) = 0
        _OuterRadius2 ("Outer Radius 2", Float) = 0
        _InnerRadius ("Inner Radius", Float) = 0
        _InnerRadius2 ("Inner Radius 2", Float) = 0
        _KrESun ("KrESun", Float) = 0
        _KmESun ("KmESun", Float) = 0
        _Kr4PI ("Kr4PI", Float) = 0
        _Km4PI ("Km4PI", Float) = 0
        _Scale ("Scale", Float) = 0
        _ScaleDepth ("Scale Depth", Float) = 0
        _ScaleOverScaleDepth ("Scale Over Scale Depth", Float) = 0
        _Samples ("Samples", Float) = 0
        _G ("G", Float) = 0
        _G2 ("G2", Float) = 0
    }
    SubShader
    {
        Pass
        {
            CGPROGRAM
            #pragma target 3.0
            #pragma vertex vert
            #pragma fragment frag
            #include "UnityCG.cginc"
            float4 _CameraPosition, _LightDir, _InvWaveLength;
            float _CameraHeight, _CameraHeight2, _OuterRadius, _OuterRadius2, _InnerRadius, _InnerRadius2;
            float _KrESun, _KmESun, _Kr4PI, _Km4PI, _Scale, _ScaleDepth, _ScaleOverScaleDepth, _Samples, _G, _G2;
            struct appdata { float4 vertex:POSITION; };
            struct v2f { float4 pos:SV_POSITION; float3 front:COLOR0; float3 attenuation:COLOR1; };
            float Scale(float cosine)
            {
                float x=1-cosine;
                return exp(-0.00287+x*(0.459+x*(3.83+x*(-6.8+x*5.25))));
            }
            v2f vert(appdata v)
            {
                v2f o;
                float3 ray=v.vertex.xyz-_CameraPosition.xyz;
                float farDistance=length(ray);
                ray/=farDistance;
                float cameraDot=dot(_CameraPosition.xyz,ray);
                float b=2*cameraDot;
                float nearDistance=(-b-sqrt(max(0,b*b-4*(_CameraHeight2-_OuterRadius2))))*0.5;
                farDistance-=nearDistance;
                float3 start=_CameraPosition.xyz+ray*nearDistance;
                float vertexHeight=length(v.vertex.xyz);
                float cameraScale=_ScaleDepth*Scale(dot(-ray,v.vertex.xyz)/vertexHeight);
                float lightScale=_ScaleDepth*Scale(dot(_LightDir.xyz,v.vertex.xyz)/vertexHeight);
                float cameraOffset=exp((_InnerRadius-_OuterRadius)/_ScaleDepth)*cameraScale;
                float startOffset=cameraScale+lightScale;
                float sampleLength=farDistance/_Samples;
                float scaledLength=sampleLength*_Scale;
                float3 sampleRay=ray*sampleLength;
                float3 samplePoint=start+sampleRay*0.5;
                float3 coefficients=_InvWaveLength.rgb*_Kr4PI+_Km4PI;
                float3 front=0,attenuation=0;
                [unroll] for(int sample=0;sample<2;sample++)
                {
                    float depth=exp((_InnerRadius-length(samplePoint))*_ScaleOverScaleDepth);
                    float scatter=depth*startOffset-cameraOffset;
                    attenuation=exp(-coefficients*scatter);
                    front+=attenuation*(depth*scaledLength);
                    samplePoint+=sampleRay;
                }
                o.pos=UnityObjectToClipPos(v.vertex);
                o.front=front*(_InvWaveLength.rgb*_KrESun+_KmESun);
                o.attenuation=attenuation;
                return o;
            }
            float4 frag(v2f i):SV_Target
            {
                float3 color=i.front+i.attenuation*0.075;
                return float4(color,color.b);
            }
            ENDCG
        }
    }
    Fallback Off
}
