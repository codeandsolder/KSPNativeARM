Shader "Metal/Terrain/Scaled Planet Core"
{
    // Superset used by the four stock-facing wrappers below.  The cached GLCore
    // program uses the same main/bump/resource contract for this shader family.
    Properties { _Color("Main Color",Color)=(1,1,1,1) _SpecColor("Specular Color",Color)=(.5,.5,.5,1) _Shininess("Shininess",Range(.03,1))=.078125 _MainTex("Base",2D)="white"{} _BumpMap("Normalmap",2D)="bump"{} _Opacity("Opacity",Range(0,1))=1 _RimColor("Rim Color",Color)=(0,0,0,0) _RimPower("Rim Power",Float)=0 _rimPower("Aerial Rim Power",Float)=0 _rimBlend("Aerial Rim Blend",Float)=0 _rimColorRamp("RimColorRamp",2D)="black"{} _localLightDirection("LightDirection",Vector)=(1,0,0,0) _ResourceMap("Resource Map",2D)="black"{} }
    SubShader { Tags { "RenderType"="Opaque" } Pass { Name "FORWARD" Tags { "LightMode"="ForwardBase" }
    CGPROGRAM
    #pragma target 3.0
    #pragma vertex vert
    #pragma fragment frag
    #pragma multi_compile_fwdbase
    #include "UnityCG.cginc"
    #include "Lighting.cginc"
    sampler2D _MainTex,_BumpMap,_rimColorRamp,_ResourceMap;
    float4 _MainTex_ST,_BumpMap_ST,_ResourceMap_ST,_Color,_RimColor,_localLightDirection;
    float _Shininess,_Opacity,_RimPower,_rimPower,_rimBlend;
    struct appdata { float4 vertex:POSITION; float3 normal:NORMAL; float4 tangent:TANGENT; float2 uv:TEXCOORD0; };
    struct v2f { float4 pos:SV_POSITION; float2 mainUV:TEXCOORD0; float2 bumpUV:TEXCOORD1; float2 resourceUV:TEXCOORD2; float3 n:TEXCOORD3; float3 t:TEXCOORD4; float3 b:TEXCOORD5; float3 world:TEXCOORD6; float ramp:TEXCOORD7; };
    v2f vert(appdata v) {
        v2f o; o.pos=UnityObjectToClipPos(v.vertex); o.mainUV=TRANSFORM_TEX(v.uv,_MainTex); o.bumpUV=TRANSFORM_TEX(v.uv,_BumpMap); o.resourceUV=TRANSFORM_TEX(v.uv,_ResourceMap);
        o.n=normalize(UnityObjectToWorldNormal(v.normal)); o.t=normalize(UnityObjectToWorldDir(v.tangent.xyz)); o.b=normalize(cross(o.n,o.t))*v.tangent.w*unity_WorldTransformParams.w;
        o.world=mul(unity_ObjectToWorld,v.vertex).xyz;
        // Stock evaluates this in object space and feeds it directly into the ramp's X coordinate.
        o.ramp=dot(_localLightDirection.xyz,v.normal); return o;
    }
    fixed4 frag(v2f i):SV_Target {
        fixed4 albedo=tex2D(_MainTex,i.mainUV)*_Color;
        fixed3 tangentNormal=UnpackNormal(tex2D(_BumpMap,i.bumpUV));
        float3 n=normalize(i.t*tangentNormal.x+i.b*tangentNormal.y+i.n*tangentNormal.z);
        float3 viewDir=normalize(UnityWorldSpaceViewDir(i.world)), lightDir=normalize(UnityWorldSpaceLightDir(i.world)), halfDir=normalize(viewDir+lightDir);

        // GLCore: Resource.rgb*Resource.a is added to the aerial rim and Resource.a masks that rim.
        fixed4 resource=tex2D(_ResourceMap,i.resourceUV);
        float rimPower=max(_RimPower,_rimPower);
        float rim=pow(saturate(1-dot(viewDir,normalize(i.n))),max(.0001,rimPower));
        fixed3 aerial=tex2D(_rimColorRamp,float2(i.ramp,1)).rgb*_rimBlend*rim*_Opacity;
        // RimLight is the older member of the family: it supplies a colour rather than a ramp.
        aerial+=_RimColor.rgb*rim*_Opacity;
        aerial=aerial*(1-resource.a)+resource.rgb*resource.a;

        float ndl=saturate(dot(n,lightDir)), ndh=saturate(dot(n,halfDir));
        float specular=pow(ndh,_Shininess*128)*albedo.a;
        // Scaled-space renderers disable light probes; adding SH here lights the night side behind PQS quads.
        fixed3 lit=(albedo.rgb*ndl+_SpecColor.rgb*specular)*_LightColor0.rgb;
        // The recovered GLCore route always writes an opaque target alpha; _Opacity modulates rim only.
        return fixed4(lit+aerial,1);
    }
    ENDCG } }
}
