Shader "Metal/Terrain/PQS/Ocean Surface Quad"
{
    // Recovered from stock GLCore Ocean Surface Quad (sharedassets9:2381).
    Properties
    {
        _Color ("Main Color", Color) = (1,1,1,1)
        _ColorFromSpace ("Color From Space", Color) = (1,1,1,1)
        _SpecColor ("Specular Color", Color) = (1,1,1,1)
        _Shininess ("Shininess", Range(.01,1)) = .078125
        _Gloss ("Gloss", Range(.01,1)) = .078125
        _tiling ("Tex Tiling", Float) = 1
        _WaterTex ("Tex0", 2D) = "white" {}
        _WaterTex1 ("Tex1", 2D) = "white" {}
        _bTiling ("Normal Tiling", Float) = 1
        _BumpMap ("Normalmap0", 2D) = "bump" {}
        _displacement ("Water Movement", Float) = 1
        _texDisplacement ("Texture Displacement", Float) = 1
        _dispFreq ("Water Freq", Float) = 1
        _Mix ("Mix", Float) = 1
        _oceanOpacity ("Opacity", Float) = 1
        _falloffPower ("Falloff Power", Float) = 1
        _falloffExp ("Falloff Exp", Float) = 2
        _fogColor ("AP Fog Color", Color) = (0,0,1,1)
        _heightFallOff ("AP Height Fall Off", Float) = 1
        _globalDensity ("AP Global Density", Float) = 1
        _atmosphereDepth ("AP Atmosphere Depth", Float) = 1
        _fogColorRamp ("FogColorRamp", 2D) = "white" {}
        _fadeStart ("FadeStart", Float) = 1
        _fadeEnd ("FadeEnd", Float) = 1
        _PlanetOpacity ("PlanetOpacity", Float) = 1
        _NormalXYFudge ("NormalXYFudge", Float) = .1
        _NormalZFudge ("NormalZFudge", Float) = 1.1
    }
    SubShader { LOD 400 Tags { "Queue"="AlphaTest" "RenderType"="Opaque" } Pass {
        Name "FORWARD"
        Tags { "LightMode"="ForwardBase" "ShadowSupport"="true" }
        Blend SrcAlpha OneMinusSrcAlpha
        CGPROGRAM
        #pragma target 3.0
        #pragma vertex vert
        #pragma fragment frag
        #include "UnityCG.cginc"
        #include "Lighting.cginc"
        sampler2D _WaterTex,_WaterTex1,_fogColorRamp; float4 _Color,_ColorFromSpace,_fogColor,_sunLightDirection; float _Shininess,_Gloss,_tiling,_displacement,_texDisplacement,_dispFreq,_oceanOpacity,_falloffPower,_falloffExp,_fadeStart,_fadeEnd,_PlanetOpacity,_globalDensity,_heightDensityAtViewer;
        struct appdata { float4 vertex:POSITION; float4 tangent:TANGENT; float3 normal:NORMAL; float4 uv:TEXCOORD0; float4 uv1:TEXCOORD1; };
        struct v2f { float4 pos:SV_POSITION; float3 tangent:TEXCOORD0; float3 bitangent:TEXCOORD1; float3 normal:TEXCOORD2; float3 weights:TEXCOORD3; float3 sphere:TEXCOORD4; float distance:TEXCOORD5; float sunDot:TEXCOORD6; float3 world:TEXCOORD7; };
        fixed3 tri(sampler2D tex,float3 p,float3 w) { return tex2D(tex,p.xy).rgb*w.z+tex2D(tex,p.zy).rgb*w.x+tex2D(tex,p.zx).rgb*w.y; }
        fixed3 triOceanColor(sampler2D tex,float3 p,float3 w) { return tex2D(tex,-p.xy).rgb*w.z+tex2D(tex,p.zy).rgb*w.x+tex2D(tex,p.zx).rgb*w.y; }
        v2f vert(appdata v) { v2f o; o.pos=UnityObjectToClipPos(v.vertex); o.world=mul(unity_ObjectToWorld,v.vertex).xyz; o.normal=normalize(UnityObjectToWorldNormal(v.normal)); o.tangent=normalize(UnityObjectToWorldDir(v.tangent.xyz)); o.bitangent=normalize(cross(o.normal,o.tangent))*v.tangent.w*unity_WorldTransformParams.w; o.sphere=normalize(float3(v.uv.xy,v.uv1.x)); o.weights=abs(o.sphere); o.distance=-mul(UNITY_MATRIX_V,float4(o.world,1)).z; o.sunDot=dot(_sunLightDirection.xyz,o.sphere); return o; }
        fixed4 frag(v2f i):SV_Target {
            float3 view=normalize(_WorldSpaceCameraPos-i.world); float fade=1-smoothstep(_fadeStart,_fadeEnd,i.distance); float falloff=pow((1-saturate(dot(i.normal,view)))*_falloffPower,_falloffExp);
            float heightFog=1-exp(i.distance*_globalDensity*_heightDensityAtViewer); float localFog=1-exp(i.sphere.x*_globalDensity*_heightDensityAtViewer); float3 waveCoord=i.sphere*_tiling+_SinTime.x*_displacement;
            float3 wave=tri(_WaterTex,waveCoord,i.weights); wave+=_SinTime.x*_displacement*(wave.yzx-wave); wave*=1+saturate(heightFog*3)*39;
            float3 coord=waveCoord+wave*_texDisplacement+_Time.xxx*_dispFreq+float3(cos(_Time.y*_dispFreq+.2)*.3,sin(-_Time.y*_dispFreq)*.2,cos(-_Time.y*_dispFreq)*.4);
            float3 baseColor=triOceanColor(_WaterTex1,coord,i.weights); baseColor=lerp(_ColorFromSpace.rgb,baseColor*_Color.rgb,fade); baseColor=lerp(baseColor,_fogColor.rgb,localFog);
            float alpha=(lerp(_oceanOpacity,1,falloff)-1)*fade+1; alpha*=(1-_PlanetOpacity);
            float3 fogged=lerp(baseColor,tex2D(_fogColorRamp,float2(i.sunDot,.5)).rgb,heightFog); float3 halfDir=normalize(view+_WorldSpaceLightPos0.xyz); float spec=pow(saturate(dot(i.normal,halfDir)),_Shininess*128)*_Gloss*(1-_PlanetOpacity); float3 lit=fogged*_LightColor0.rgb*saturate(dot(i.normal,_WorldSpaceLightPos0.xyz))+_SpecColor.rgb*_LightColor0.rgb*spec;
            return fixed4(lit,alpha);
        }
        ENDCG
    }}
}
