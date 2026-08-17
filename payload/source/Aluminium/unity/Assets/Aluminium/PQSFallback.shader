Shader "Metal/Terrain/PQS/PQS Main Shader"
{
    // Recovered from stock GLCore PQS Main Shader (sharedassets9:2378).
    Properties
    {
        _saturation ("Saturation", Float) = 1
        _contrast ("Contrast", Float) = 1
        _tintColor ("Colour Unsaturation (A = Factor)", Color) = (1,1,1,0)
        _powerNear ("Near Blend", Float) = .5
        _powerFar ("Far Blend", Float) = .5
        _groundTexStart ("NearFar Start", Float) = 2000
        _groundTexEnd ("NearFar End", Float) = 10000
        _steepPower ("Steep Blend", Float) = 1
        _steepTexStart ("Steep Fade Start", Float) = 20000
        _steepTexEnd ("Steep Fade End", Float) = 30000
        _steepTex ("Steep Texture", 2D) = "white" {}
        _steepBumpMap ("Steep Bump Map", 2D) = "bump" {}
        _steepNearTiling ("Steep Near Tiling", Float) = 1
        _steepTiling ("Steep Far Tiling", Float) = 1
        _lowTex ("Low Texture", 2D) = "white" {}
        _lowBumpMap ("Low Bump Map", 2D) = "bump" {}
        _lowNearTiling ("Low Near Tiling", Float) = 1000
        _lowMultiFactor ("Low Far Tiling", Float) = 10
        _lowBumpNearTiling ("Low Bump Near Tiling", Float) = 1
        _lowBumpFarTiling ("Low Bump Far Tiling", Float) = 1
        _midTex ("Mid Texture", 2D) = "white" {}
        _midBumpMap ("Mid Bump Map", 2D) = "bump" {}
        _midNearTiling ("Mid Near Tiling", Float) = 1000
        _midMultiFactor ("Mid Far Tiling", Float) = 10
        _midBumpNearTiling ("Mid Bump Near Tiling", Float) = 1
        _midBumpFarTiling ("Mid Bump Far Tiling", Float) = 1
        _highTex ("High Texture", 2D) = "white" {}
        _highBumpMap ("High Bump Map", 2D) = "bump" {}
        _highNearTiling ("High Near Tiling", Float) = 1000
        _highMultiFactor ("High Far Tiling", Float) = 10
        _highBumpNearTiling ("High Bump Near Tiling", Float) = 1
        _highBumpFarTiling ("High Bump Far Tiling", Float) = 1
        _lowStart ("Low Transition Start", Float) = 0
        _lowEnd ("Low Transition End", Float) = .3
        _highStart ("High Transition Start", Float) = .8
        _highEnd ("High Transition End", Float) = 1
        _globalDensity ("AP Global Density", Float) = 1
        _fogColorRamp ("FogColorRamp", 2D) = "white" {}
        _PlanetOpacity ("PlanetOpacity", Float) = 1
        _oceanFogDistance ("Ocean Fog Dist", Float) = 1000
    }
    SubShader { Tags { "RenderType"="Opaque" } Pass { Name "FORWARD"
        Tags { "LightMode"="ForwardBase" "ShadowSupport"="true" }
        Blend OneMinusSrcAlpha SrcAlpha
        CGPROGRAM
        #pragma target 3.0
        #pragma vertex vert
        #pragma fragment frag
        #include "UnityCG.cginc"
        #include "Lighting.cginc"
        sampler2D _lowTex,_midTex,_highTex,_steepTex,_lowBumpMap,_midBumpMap,_highBumpMap,_steepBumpMap,_fogColorRamp;
        float _saturation,_contrast,_powerNear,_powerFar,_groundTexStart,_groundTexEnd,_steepPower,_steepTexStart,_steepTexEnd,_steepNearTiling,_steepTiling,_lowNearTiling,_lowMultiFactor,_lowBumpNearTiling,_lowBumpFarTiling,_midNearTiling,_midMultiFactor,_midBumpNearTiling,_midBumpFarTiling,_highNearTiling,_highMultiFactor,_highBumpNearTiling,_highBumpFarTiling,_lowStart,_lowEnd,_highStart,_highEnd,_globalDensity,_PlanetOpacity,_oceanFogDistance,_heightDensityAtViewer,_cameraAltitude;
        float4 _tintColor,_floatingOriginOffset,_sunLightDirection;
        struct appdata { float4 vertex:POSITION; float4 tangent:TANGENT; float3 normal:NORMAL; float4 uv:TEXCOORD0; float4 uv1:TEXCOORD1; float4 uv3:TEXCOORD3; fixed4 color:COLOR; };
        struct v2f { float4 pos:SV_POSITION; float3 tangent:TEXCOORD0; float3 bitangent:TEXCOORD1; float3 normal:TEXCOORD2; float3 weights:TEXCOORD3; float distance:TEXCOORD4; float slope:TEXCOORD5; float height:TEXCOORD6; fixed4 tint:TEXCOORD7; fixed3 sh:TEXCOORD8; float sunDot:TEXCOORD9; float3 world:TEXCOORD10; };
        fixed3 tri(sampler2D tex,float3 p,float3 w) { return tex2D(tex,p.xy).rgb*w.z + tex2D(tex,p.zy).rgb*w.x + tex2D(tex,p.zx).rgb*w.y; }
        fixed3 bump(sampler2D tex,float3 p,float3 w) { fixed4 a=tex2D(tex,p.xy),b=tex2D(tex,p.zy),c=tex2D(tex,p.zx); fixed3 an=fixed3(a.a*2-1,a.g*2-1,sqrt(saturate(1-dot(fixed2(a.a*2-1,a.g*2-1),fixed2(a.a*2-1,a.g*2-1))))); fixed3 bn=fixed3(b.a*2-1,b.g*2-1,sqrt(saturate(1-dot(fixed2(b.a*2-1,b.g*2-1),fixed2(b.a*2-1,b.g*2-1))))); fixed3 cn=fixed3(c.a*2-1,c.g*2-1,sqrt(saturate(1-dot(fixed2(c.a*2-1,c.g*2-1),fixed2(c.a*2-1,c.g*2-1))))); return an*w.z+bn*w.x+cn*w.y; }
        v2f vert(appdata v) { v2f o; o.pos=UnityObjectToClipPos(v.vertex); float3 w=mul(unity_ObjectToWorld,v.vertex).xyz; o.world=w; o.normal=UnityObjectToWorldNormal(v.normal); o.tangent=normalize(UnityObjectToWorldDir(v.tangent.xyz)); o.bitangent=normalize(cross(o.normal,o.tangent))*v.tangent.w*unity_WorldTransformParams.w; o.weights=abs(mul((float3x3)unity_ObjectToWorld,v.normal)); o.distance=-mul(UNITY_MATRIX_V,float4(w,1)).z; o.slope=saturate(v.uv1.y*_steepPower); o.height=v.color.a; float lum=dot(v.color.rgb,fixed3(.299,.587,.114)); fixed3 s=lerp(lum.xxx,v.color.rgb,_saturation); o.tint.xyz=(s-_tintColor.rgb*_tintColor.a)*_contrast+_tintColor.rgb*_tintColor.a; o.tint.w=v.uv3.x; o.sh=ShadeSH9(float4(normalize(o.normal),1)); o.sunDot=dot(_sunLightDirection.xyz,normalize(float3(v.uv.xy,v.uv1.x))); return o; }
        fixed4 frag(v2f i):SV_Target {
            float3 p=(i.world+_floatingOriginOffset.xyz)*1e-5;
            float low=smoothstep(_lowStart,_lowEnd,i.height), high=smoothstep(_highStart,_highEnd,i.height), far=smoothstep(_groundTexStart,_groundTexEnd,i.distance);
            float3 nearColor=tri(_lowTex,p*_lowNearTiling,i.weights)*(1-low)+tri(_midTex,p*_midNearTiling,i.weights)*(low-high)+tri(_highTex,p*_highNearTiling,i.weights)*high;
            float3 farColor=tri(_lowTex,p*_lowMultiFactor,i.weights)*(1-low)+tri(_midTex,p*_midMultiFactor,i.weights)*(low-high)+tri(_highTex,p*_highMultiFactor,i.weights)*high;
            fixed3 nearNormal=bump(_lowBumpMap,p*_lowBumpNearTiling,i.weights)*(1-low)+bump(_midBumpMap,p*_midBumpNearTiling,i.weights)*(low-high)+bump(_highBumpMap,p*_highBumpNearTiling,i.weights)*high;
            fixed3 farNormal=bump(_lowBumpMap,p*_lowBumpFarTiling,i.weights)*(1-low)+bump(_midBumpMap,p*_midBumpFarTiling,i.weights)*(low-high)+bump(_highBumpMap,p*_highBumpFarTiling,i.weights)*high;
            float nearFactor=(1-far)*_powerNear, farFactor=far*_powerFar, detailPower=nearFactor+farFactor;
            float3 detail=nearColor*nearFactor+farColor*farFactor;
            float3 albedo=lerp(i.tint.rgb,i.tint.rgb*detail,detailPower);
            fixed3 tn=nearNormal*nearFactor+farNormal*farFactor;
            float steep=i.slope*(1-smoothstep(_steepTexStart,_steepTexEnd,i.distance));
            float steepNear=(1-far)*steep, steepFar=far*steep;
            albedo=lerp(albedo,tri(_steepTex,p*_steepNearTiling,i.weights),steepNear);
            albedo=lerp(albedo,tri(_steepTex,p*_steepTiling,i.weights),steepFar);
            tn=lerp(tn,bump(_steepBumpMap,p*_steepNearTiling,i.weights),steepNear);
            tn=lerp(tn,bump(_steepBumpMap,p*_steepTiling,i.weights),steepFar);
            float3 n=normalize(i.tangent*tn.x+i.bitangent*tn.y+i.normal*tn.z);
            float fog=1-exp(i.distance*_globalDensity*_heightDensityAtViewer);
            albedo=lerp(albedo,tex2D(_fogColorRamp,float2(i.sunDot,.5)).rgb,saturate(fog));
            float belowOcean=step(_cameraAltitude,0.0), oceanDistance=i.distance/_oceanFogDistance;
            albedo=lerp(albedo,tex2D(_fogColorRamp,float2(-i.tint.w,.25)).rgb,belowOcean*saturate(oceanDistance));
            float oceanAlpha=_PlanetOpacity+(1-_PlanetOpacity)*(1-min(1.01-saturate(oceanDistance*.5),1));
            float alpha=lerp(_PlanetOpacity,oceanAlpha,belowOcean);
            float3 ambient=max(0,i.sh); ambient=max(0,1.055*pow(ambient,1/2.4)-.055); return fixed4(albedo*(ambient+_LightColor0.rgb*saturate(dot(n,_WorldSpaceLightPos0.xyz))),alpha);
        }
        ENDCG
    }}
}
