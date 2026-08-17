Shader "Metal/Emissive Multi Ramp Sunspots"
{
    // Exact serialized property contract from the stock shader.  _Offset0..3
    // are runtime uniforms in GLCore, not material properties.
    Properties {
        [HideInInspector] _MainTex("Compatibility Main Texture",2D)="white"{}
        _RampMap("Ramp Map (RGBA)",2D)="white"{}
        _NoiseMap("Noise Map (RGBA)",2D)="white"{}
        _EmitColor0("Emission Color 0",Color)=(1,1,1,1)
        _EmitColor1("Emission Color 1",Color)=(1,1,1,1)
        _SunspotTex("Sunspot Map (R)",2D)="white"{}
        _SunspotPower("Sunspot Power",Float)=1
        _SunspotColor("Sunspot Color",Color)=(0,0,0,0)
        _RimColor("Rimlight Color",Color)=(1,1,1,1)
        _RimPower("Rimlight Power",Float)=.2
        _RimBlend("Rimlight Blend",Float)=.2
    }
    SubShader { Tags { "RenderType"="Opaque" } Pass { Name "FORWARD" Tags { "LightMode"="ForwardBase" } CGPROGRAM
    #pragma target 3.0
    #pragma vertex vert
    #pragma fragment frag
    #pragma multi_compile_fwdbase
    #include "UnityCG.cginc"
    #include "Lighting.cginc"
    sampler2D _RampMap,_NoiseMap,_SunspotTex;
    float4 _NoiseMap_ST,_SunspotTex_ST,_EmitColor0,_EmitColor1,_SunspotColor,_RimColor;
    float _SunspotPower,_RimPower,_RimBlend,_Offset0,_Offset1,_Offset2,_Offset3;
    struct appdata { float4 vertex:POSITION; float3 normal:NORMAL; float2 uv:TEXCOORD0; };
    struct v2f { float4 pos:SV_POSITION; float2 noiseUV:TEXCOORD0; float2 sunspotUV:TEXCOORD1; float3 n:TEXCOORD2; float3 world:TEXCOORD3; };
    v2f vert(appdata v) { v2f o; o.pos=UnityObjectToClipPos(v.vertex); o.noiseUV=TRANSFORM_TEX(v.uv,_NoiseMap); o.sunspotUV=TRANSFORM_TEX(v.uv,_SunspotTex); o.n=normalize(UnityObjectToWorldNormal(v.normal)); o.world=mul(unity_ObjectToWorld,v.vertex).xyz; return o; }
    fixed4 frag(v2f i):SV_Target {
        // GLCore samples the four source-noise channels in zxwy order, then uses
        // a different RampMap component for each before averaging them.
        float4 noise=tex2D(_NoiseMap,i.noiseUV).zxwy+float4(_Offset2,_Offset0,_Offset3,_Offset1);
        float ramp=(tex2D(_RampMap,float2(noise.y,.5)).r+tex2D(_RampMap,float2(noise.w,.5)).g+tex2D(_RampMap,float2(noise.x,.5)).b+tex2D(_RampMap,float2(noise.z,.5)).a)*.25;
        fixed3 surface=lerp(_EmitColor0.rgb,_EmitColor1.rgb,ramp);
        surface=lerp(surface,_SunspotColor.rgb,tex2D(_SunspotTex,i.sunspotUV).r*_SunspotPower);
        float3 viewDir=normalize(_WorldSpaceCameraPos-i.world);
        float rim=pow(saturate(dot(viewDir,normalize(i.n))),max(.0001,_RimPower))*_RimBlend;
        fixed3 rimmed=lerp(surface,_RimColor.rgb,rim);
        // Stock's forward pass adds the Lambert-lit pre-rim surface to rimmed,
        // then writes opaque alpha.  Keeping this separate avoids the old generic
        // `lerp` output that could never match Kerbol's saved material.
        fixed3 direct=surface*_LightColor0.rgb*max(0,dot(normalize(i.n),_WorldSpaceLightPos0.xyz));
        return fixed4(direct+rimmed,1);
    }
    ENDCG } }
}
