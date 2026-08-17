// Source-derived from Conformal Decals' TextBlit.shader (Apache-2.0).
Shader "Metal/ConformalDecals/Text Blit"
{
    Properties
    {
        _MainTex("_MainTex (RGB spec(A))", 2D) = "white" {}
        _WeightNormal("Weight Normal", float) = 0
        _WeightBold("Weight Bold", float) = 0.5
        _ScaleRatioA("Scale RatioA", float) = 1
        _ScaleRatioB("Scale RatioB", float) = 1
        _ScaleRatioC("Scale RatioC", float) = 1
    }
    SubShader
    {
        Tags { "Queue"="Transparent" }
        Cull Off ZWrite Off
        Pass
        {
            BlendOp Max
            CGPROGRAM
            #pragma target 3.0
            #pragma vertex vert
            #pragma fragment frag
            #include "UnityCG.cginc"
            sampler2D _MainTex; float _WeightNormal,_WeightBold,_ScaleRatioA,_ScaleRatioB,_ScaleRatioC;
            struct v2f { float4 pos:SV_POSITION; float4 uv:TEXCOORD0; };
            v2f vert(float4 vertex:POSITION,float2 uv0:TEXCOORD0,float2 uv1:TEXCOORD1) { v2f o; float weight=lerp(_WeightNormal,_WeightBold,step(uv1.y,0))*_ScaleRatioA/8; o.pos=UnityObjectToClipPos(vertex); o.uv=float4(uv0,1-weight,weight); return o; }
            fixed4 frag(v2f i):SV_Target { fixed4 c=0; c.r=saturate(tex2D(_MainTex,i.uv.xy).a+i.uv.w); return c; }
            ENDCG
        }
    }
}
