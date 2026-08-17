Shader "Metal/Terrain/PQS/Sphere Projection SURFACE QUAD (Fallback)"
{
    // Recovered from stock GLCore Sphere Projection SURFACE QUAD (Fallback).
    Properties
    {
        _saturation ("Saturation", Float) = 1
        _contrast ("Contrast", Float) = 1
        _tintColor ("Colour Unsaturation (A = Factor)", Color) = (1,1,1,0)
        _texTiling ("Near Tiling", Float) = 1000
        _texPower ("Near Blend", Float) = 0.5
        _multiPower ("Far Blend", Float) = 0.5
        _groundTexStart ("NearFar Start", Float) = 2000
        _groundTexEnd ("NearFar End", Float) = 10000
        _multiFactor ("Multifactor", Float) = 0.5
        _mainTex ("Main Texture", 2D) = "white" {}
        _PlanetOpacity ("PlanetOpacity", Float) = 1
    }
    SubShader { Tags { "RenderType"="Opaque" } Blend OneMinusSrcAlpha SrcAlpha Pass {
        CGPROGRAM
        #pragma target 3.0
        #pragma vertex vert
        #pragma fragment frag
        #include "UnityCG.cginc"
        #include "Lighting.cginc"
        sampler2D _mainTex; float4 _tintColor; float _saturation, _contrast, _texTiling, _texPower, _multiFactor, _groundTexStart, _groundTexEnd, _PlanetOpacity;
        struct appdata { float4 vertex:POSITION; float3 normal:NORMAL; float4 uv:TEXCOORD0; float4 uv1:TEXCOORD1; fixed4 color:COLOR; };
        struct v2f { float4 pos:SV_POSITION; float3 normal:TEXCOORD0; float3 world:TEXCOORD1; float3 sphere:TEXCOORD2; float3 weights:TEXCOORD3; float farFade:TEXCOORD4; fixed3 tint:TEXCOORD5; fixed3 sh:TEXCOORD6; };
        fixed3 tri(sampler2D tex, float3 p, float3 w) { return tex2D(tex,p.xy).rgb*w.z + tex2D(tex,p.zy).rgb*w.x + tex2D(tex,p.zx).rgb*w.y; }
        v2f vert(appdata v) { v2f o; o.pos=UnityObjectToClipPos(v.vertex); o.normal=UnityObjectToWorldNormal(v.normal); o.world=mul(unity_ObjectToWorld,v.vertex).xyz; o.sphere=normalize(float3(v.uv.xy,v.uv1.x)); o.weights=abs(o.sphere); float d=-mul(UNITY_MATRIX_V,float4(o.world,1)).z; o.farFade=smoothstep(_groundTexStart,_groundTexEnd,d); float lum=dot(v.color.rgb,fixed3(.299,.587,.114)); fixed3 saturated=lerp(lum.xxx,v.color.rgb,_saturation); o.tint=(saturated-_tintColor.rgb*_tintColor.a)*_contrast+_tintColor.rgb*_tintColor.a; o.sh=ShadeSH9(float4(normalize(o.normal),1)); return o; }
        fixed4 frag(v2f i):SV_Target { fixed3 detail=lerp(tri(_mainTex,i.sphere*_texTiling,i.weights),tri(_mainTex,i.sphere*_multiFactor,i.weights),i.farFade); fixed3 baseColor=lerp(i.tint,i.tint*detail,_texPower); fixed3 light=max(0,i.sh); light=max(0,1.055*pow(light,1.0/2.4)-.055); light+=_LightColor0.rgb*saturate(dot(normalize(i.normal),_WorldSpaceLightPos0.xyz)); return fixed4(baseColor*light,_PlanetOpacity); }
        ENDCG
    }}
}
