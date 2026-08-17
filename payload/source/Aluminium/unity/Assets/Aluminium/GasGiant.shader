Shader "Metal/Terrain/Gas Giant"
{
    // Stock properties/defaults recovered from sharedassets9:293.
    Properties {
        _CloudPatternTexture("Cloud Pattern Texture",2D)="white"{} _CloudColorMap("Cloud Colour Map",2D)="white"{} _CloudColorMap2("Cloud Colour Map 2",2D)="white"{} _NormalMap("Normal Map",2D)="bump"{} _SpecularColor("Specular Color",Color)=(.5,.5,.5,1)
        _MovementTexture("Movement Texture",2D)="black"{} _BandMovementSpeed("Band Movement Speed",Range(-10,10))=.05 _SwirlRotationControlTexture("Swirl Rotation Control Texture",2D)="black"{} _SwirlRotationSpeed("Swirl Rotation Speed",Range(0,10))=1 _SwirlRotationSwirliness("Swirl Rotation Swirliness",Range(-10,10))=1 _SwirlPanSpeed("Swirl Pan Speed",Range(-10,10))=-.05
        _DetailCloudPatternTexture("Detail Cloud Pattern Texture",2D)="white"{} _DetailCloudColorMap("Detail Cloud Colour Map",2D)="white"{} _DetailNormalMap("Detail Normal Map",2D)="bump"{} _DetailTiling("Detail Tiling",Float)=10 _NearDistanceForDetail("Near Distance For Detail",Float)=50 _NearDetail("Near Detail",Float)=.8 _FarDistanceForDetail("Far Distance For Detail",Float)=200 _FarDetail("Far Detail",Float)=0
        _Opacity("Opacity",Range(0,1))=1 _SurfaceColourIntoEmissiveMultiplier("Surface Into Emissive Multiplier",Range(0,1))=.5 _rimPower("Rim Power",Float)=3 _rimBlend("Rim Blend",Float)=1 _rimColorRamp("RimColorRamp",2D)="white"{} _localLightDirection("LightDirection",Vector)=(1,0,0,0)
    }
    SubShader { Tags { "RenderType"="Opaque" } Pass { Name "FORWARD" Tags { "LightMode"="ForwardBase" } CGPROGRAM
    #pragma target 3.0
    #pragma vertex vert
    #pragma fragment frag
    #include "UnityCG.cginc"
    #include "Lighting.cginc"
    sampler2D _MovementTexture,_SwirlRotationControlTexture,_NormalMap,_CloudPatternTexture,_CloudColorMap,_CloudColorMap2,_DetailCloudPatternTexture,_DetailNormalMap,_DetailCloudColorMap,_rimColorRamp;
    float4 _MovementTexture_ST,_SpecularColor,_localLightDirection,_GasGiantTime;
    float _BandMovementSpeed,_SwirlRotationSpeed,_SwirlRotationSwirliness,_SwirlPanSpeed,_Opacity,_DetailTiling,_NearDistanceForDetail,_NearDetail,_FarDistanceForDetail,_FarDetail,_SurfaceColourIntoEmissiveMultiplier,_rimPower,_rimBlend;
    struct appdata { float4 vertex:POSITION; float3 normal:NORMAL; float4 tangent:TANGENT; float2 uv:TEXCOORD0; };
    struct v2f { float4 pos:SV_POSITION; float2 movementUV:TEXCOORD0; float3 n:TEXCOORD1; float3 t:TEXCOORD2; float3 b:TEXCOORD3; float3 world:TEXCOORD4; float ramp:TEXCOORD5; float distance:TEXCOORD6; };
    v2f vert(appdata v) { v2f o; o.pos=UnityObjectToClipPos(v.vertex); o.movementUV=TRANSFORM_TEX(v.uv,_MovementTexture); o.n=normalize(UnityObjectToWorldNormal(v.normal)); o.t=normalize(UnityObjectToWorldDir(v.tangent.xyz)); o.b=normalize(cross(o.n,o.t))*v.tangent.w*unity_WorldTransformParams.w; o.world=mul(unity_ObjectToWorld,v.vertex).xyz; o.ramp=dot(_localLightDirection.xyz,v.normal); o.distance=distance(_WorldSpaceCameraPos,o.world); return o; }
    float2 rotate2(float2 p,float angle) { float s=sin(angle),c=cos(angle); return float2(dot(p,float2(c,-s)),dot(p,float2(s,c))); }
    float2 wrapSeam(float2 p) { if (p.x>.8) p.x-=1; else if (p.x<-.8) p.x+=1; return p; }
    fixed3 unpackRGorAG(fixed4 packed) { float2 xy=packed.ag*2-1; return fixed3(xy,sqrt(saturate(1-dot(xy,xy)))); }
    fixed4 frag(v2f i):SV_Target {
        // GLCore advances its three movement axes from _GasGiantTime.yzx, not Unity's generic _Time.
        fixed4 movement=tex2D(_MovementTexture,i.movementUV); float movementW=movement.a*2-1;
        float pan=_SwirlPanSpeed*_GasGiantTime.y*movementW;
        float rotationBase=_SwirlRotationSpeed*_GasGiantTime.z;
        float signedRotation=frac(abs(rotationBase))*(rotationBase>=0?1:-1);
        float band=_BandMovementSpeed*_GasGiantTime.x;
        fixed3 control=tex2D(_SwirlRotationControlTexture,i.movementUV+float2(pan,0)).rgb;
        float2 centre=float2(frac(control.r-pan),frac(control.g));
        float2 local=wrapSeam(i.movementUV-centre);
        float angle=signedRotation*control.b*_SwirlRotationSwirliness*UNITY_PI*2;
        float2 uvA=rotate2(local,angle)+centre+float2(movement.r*band,0);
        float2 uvB=rotate2(local,(signedRotation+1)*angle)+centre-float2(movement.g*band,0);

        // The stock route interpolates two independently rotated cloud bands twice: first in
        // rotation-time, then by the paired cloud-pattern values.
        fixed4 patternA=tex2D(_CloudPatternTexture,uvA), patternB=tex2D(_CloudPatternTexture,uvB);
        float rotationMix=frac(abs(rotationBase));
        float bandA=lerp(patternA.r,patternB.r,rotationMix), bandB=lerp(patternA.g,patternB.g,rotationMix);
        fixed4 normalA=tex2D(_NormalMap,uvA), normalB=tex2D(_NormalMap,uvB);
        fixed3 baseNormal=lerp(unpackRGorAG(normalA),unpackRGorAG(normalB),rotationMix);
        fixed3 baseColour=lerp(tex2D(_CloudColorMap,bandA.xx).rgb,tex2D(_CloudColorMap2,bandA.xx).rgb,bandB);

        float2 detailA=uvA*_DetailTiling, detailB=uvB*_DetailTiling;
        float detailPattern=lerp(tex2D(_DetailCloudPatternTexture,detailA).r,tex2D(_DetailCloudPatternTexture,detailB).r,rotationMix);
        fixed3 detailNormal=lerp(unpackRGorAG(tex2D(_DetailNormalMap,detailA)),unpackRGorAG(tex2D(_DetailNormalMap,detailB)),rotationMix);
        fixed3 detailColour=tex2D(_DetailCloudColorMap,detailPattern.xx).rgb;
        float detailAmount=lerp(_NearDetail,_FarDetail,saturate((i.distance-_NearDistanceForDetail)/max(.001,_FarDistanceForDetail-_NearDistanceForDetail)));
        fixed3 cloudColour=lerp(baseColour,detailColour,detailAmount);
        fixed3 tangentNormal=normalize(lerp(baseNormal,detailNormal,detailAmount));
        float3 n=normalize(i.t*tangentNormal.x+i.b*tangentNormal.y+i.n*tangentNormal.z);

        float3 viewDir=normalize(_WorldSpaceCameraPos-i.world), lightDir=normalize(_WorldSpaceLightPos0.xyz), halfDir=normalize(viewDir+lightDir);
        float rim=pow(saturate(1-dot(viewDir,n)),max(.0001,_rimPower));
        fixed3 rimColour=tex2D(_rimColorRamp,float2(i.ramp,1)).rgb*_rimBlend*rim*_Opacity;
        fixed3 ambient=max(0,ShadeSH9(float4(n,1)));
        float specMax=max(_SpecularColor.r,max(_SpecularColor.g,_SpecularColor.b));
        float ndl=saturate(dot(n,lightDir)), specular=pow(saturate(dot(n,halfDir)),lerp(8,128,1-specMax))*(1-specMax);
        fixed3 lit=cloudColour*(1-specMax)*(ambient+_LightColor0.rgb*ndl)+_SpecularColor.rgb*_LightColor0.rgb*specular*ndl;
        // Stock writes opaque alpha; opacity controls the aerial-rim term, while surface colour is emissive.
        return fixed4(lit+rimColour+cloudColour*_SurfaceColourIntoEmissiveMultiplier,1);
    }
    ENDCG } }
}
