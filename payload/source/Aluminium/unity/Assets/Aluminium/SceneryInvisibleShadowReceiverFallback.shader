Shader "Metal/KSP/Scenery/Invisible Shadow Receiver"
{
    Properties { _ShadowIntensity ("Shadow Intensity", Range(0,1)) = 0.6 }
    SubShader { Tags { "Queue"="AlphaTest" "RenderType"="Transparent" "IgnoreProjector"="True" } Pass { Tags { "LightMode"="ForwardBase" } ZWrite Off Blend SrcAlpha OneMinusSrcAlpha
        CGPROGRAM
        #pragma target 3.0
        #pragma vertex vert
        #pragma fragment frag
        #pragma multi_compile_fwdbase
        #include "UnityCG.cginc"
        #include "AutoLight.cginc"
        float _ShadowIntensity;
        struct appdata { float4 vertex:POSITION; };
        struct v2f { float4 pos:SV_POSITION; SHADOW_COORDS(0) };
        v2f vert(appdata v) { v2f o; o.pos=UnityObjectToClipPos(v.vertex); TRANSFER_SHADOW(o); return o; }
        // This stock receiver consumes only the screen-space shadow texture.  Keep
        // the legacy attenuation macro paired with SHADOW_COORDS/TRANSFER_SHADOW;
        // the modern macro also evaluates probe-volume fade at a world position,
        // which this pass does not carry, and drops its shadow at the fake origin.
        fixed4 frag(v2f i):SV_Target { fixed atten=SHADOW_ATTENUATION(i); return fixed4(0,0,0,(1-atten)*_ShadowIntensity); }
        ENDCG
    }}
}
