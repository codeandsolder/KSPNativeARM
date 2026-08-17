Shader "Metal/KSP/Scenery/Reflective Water"
{
    Properties
    {
        _Color ("Main Color", Color) = (1,1,1,1)
        _SpecColor ("Specular Color", Color) = (0.5,0.5,0.5,1)
        _Shininess ("Shininess", Range(0.01,1)) = 0.078125
        _ChromaticDispersion ("_ChromaticDispersion", Range(0,4)) = 0.1
        _Refraction ("Refraction", Range(0,100)) = 1
        _ReflToRefrExponent ("_ReflToRefrExponent", Range(0,4)) = 1
        _ReflectColor ("Reflection Color", Color) = (1,1,1,0.5)
        _BumpReflectionStr ("_BumpReflectionStr", Range(0,1)) = 0.5
        _MainTex ("Base (RGB) RefStrGloss (A)", 2D) = "white" {}
        _ReflectionTex ("_ReflectionTex", Cube) = "white" {}
        _BumpMap ("Normalmap", 2D) = "bump" {}
        _Up ("_Up", Vector) = (0,1,0,1)
    }
    SubShader
    {
        LOD 400
        Tags { "Queue"="Transparent" "RenderType"="Transparent" }
        GrabPass {}
        Pass
        {
            Tags { "LightMode"="ForwardBase" }
            ZWrite Off
            CGPROGRAM
            #pragma target 3.0
            #pragma vertex vert
            #pragma fragment frag
            #pragma multi_compile_fwdbase
            #include "UnityCG.cginc"
            #include "Lighting.cginc"
            sampler2D _MainTex, _BumpMap, _GrabTexture, _CameraDepthTexture;
            samplerCUBE _ReflectionTex;
            float4 _BumpMap_ST, _GrabTexture_TexelSize;
            fixed4 _Color, _ReflectColor;
            float _Shininess, _Refraction, _ReflToRefrExponent, _BumpReflectionStr, _ChromaticDispersion;
            struct appdata { float4 vertex:POSITION; float3 normal:NORMAL; float4 tangent:TANGENT; float2 uv:TEXCOORD0; };
            struct v2f { float4 pos:SV_POSITION; float2 uv:TEXCOORD0; float3 worldPos:TEXCOORD1; float3 normal:TEXCOORD2; float3 tangent:TEXCOORD3; float3 bitangent:TEXCOORD4; float4 grabPos:TEXCOORD5; float eyeDepth:TEXCOORD6; };
            v2f vert(appdata v)
            {
                v2f o; o.pos=UnityObjectToClipPos(v.vertex); o.uv=TRANSFORM_TEX(v.uv,_BumpMap); o.worldPos=mul(unity_ObjectToWorld,v.vertex).xyz;
                o.normal=UnityObjectToWorldNormal(v.normal); o.tangent=normalize(UnityObjectToWorldDir(v.tangent.xyz));
                o.bitangent=cross(o.normal,o.tangent)*v.tangent.w*unity_WorldTransformParams.w; o.grabPos=ComputeGrabScreenPos(o.pos);
                COMPUTE_EYEDEPTH(o.eyeDepth); return o;
            }
            fixed4 frag(v2f i):SV_Target
            {
                float3 n0=UnpackNormal(tex2D(_BumpMap,i.uv));
                float3 n1=UnpackNormal(tex2D(_BumpMap,i.uv-_Time.y*5*_GrabTexture_TexelSize.xy));
                float3 tangentNormal=normalize((n0+n1)*0.5);
                float3 worldNormal=normalize(i.tangent*tangentNormal.x+i.bitangent*tangentNormal.y+i.normal*tangentNormal.z);
                float3 viewDir=normalize(_WorldSpaceCameraPos.xyz-i.worldPos);
                fixed3 reflection=texCUBE(_ReflectionTex,reflect(-viewDir,normalize(lerp(normalize(i.normal),worldNormal,_BumpReflectionStr)))).rgb*_ReflectColor.rgb;
                float sceneDepth=LinearEyeDepth(SAMPLE_DEPTH_TEXTURE_PROJ(_CameraDepthTexture,UNITY_PROJ_COORD(i.grabPos)));
                float depthFade=saturate(abs(sceneDepth-i.eyeDepth)*0.125);
                float4 grabUV=i.grabPos; grabUV.xy+=tangentNormal.xy*_Refraction*depthFade*_GrabTexture_TexelSize.xy*grabUV.w;
                fixed3 refraction=tex2Dproj(_GrabTexture,UNITY_PROJ_COORD(grabUV)).rgb;
                float reflectAmount=clamp(pow(abs(dot(worldNormal,reflect(-viewDir,worldNormal))),_ReflToRefrExponent),0.1,0.9);
                fixed3 baseColor=lerp(reflection,refraction,reflectAmount)*_Color.rgb;
                float3 lightDir=_WorldSpaceLightPos0.xyz; float diffuse=max(dot(worldNormal,lightDir),0);
                float specular=pow(max(dot(worldNormal,normalize(viewDir+lightDir)),0),_Shininess*128);
                fixed3 lit=_LightColor0.rgb*(baseColor*diffuse+_SpecColor.rgb*specular);
                return fixed4(baseColor*0.5+lit,_Color.a);
            }
            ENDCG
        }
    }
    Fallback "Standard"
}
