// Source-derived from Conformal Decals' SelectionGlow.shader (Apache-2.0).
Shader "Metal/ConformalDecals/SelectionGlow"
{
    Properties
    {
        _RimEdgeGlow("Rim Edge Glow", Range(0,1)) = 0.45
        _RimEdgePow("Rim Edge Falloff", Range(0,5)) = 5
        _RimEdgeOpacity("Rim Edge Opacity", Range(0,1)) = 0.2
        _RimFalloff("Rim Falloff", Range(0.01,5)) = 0.1
        _RimColor("Rim Color", Color) = (0,0,0,0)
        _RimOpacity("Rim Opacity", Range(0,1)) = 0.5
    }
    SubShader
    {
        Tags { "Queue"="Transparent" "IgnoreProjector"="true" }
        Cull Back ZWrite Off
        Pass
        {
            Blend One One
            CGPROGRAM
            #pragma target 3.0
            #pragma vertex vert
            #pragma fragment frag
            #include "UnityCG.cginc"
            half _RimEdgeGlow,_RimEdgePow,_RimEdgeOpacity,_RimOpacity; float _RimFalloff; float4 _RimColor;
            struct v2f { float4 pos:SV_POSITION; float2 uv:TEXCOORD0; float3 worldPosition:TEXCOORD1; half3 worldNormal:TEXCOORD2; };
            v2f vert(float4 vertex:POSITION,float3 normal:NORMAL,float2 uv:TEXCOORD0) { v2f o; o.pos=UnityObjectToClipPos(vertex); o.uv=uv; o.worldPosition=mul(unity_ObjectToWorld,vertex).xyz; o.worldNormal=UnityObjectToWorldNormal(normal); return o; }
            fixed4 frag(v2f i):SV_Target
            {
                half rim=1-saturate(dot(normalize(UnityWorldSpaceViewDir(i.worldPosition)),i.worldNormal)); fixed3 c=_RimColor.rgb*_RimColor.a*pow(rim,_RimFalloff)*_RimOpacity;
                half edge=max(max(pow(1-saturate(i.uv.x/_RimEdgeGlow),_RimEdgePow),pow(1-saturate(i.uv.y/_RimEdgeGlow),_RimEdgePow)),max(pow(1-saturate((1-i.uv.x)/_RimEdgeGlow),_RimEdgePow),pow(1-saturate((1-i.uv.y)/_RimEdgeGlow),_RimEdgePow)));
                return fixed4(max(c,_RimColor.rgb*_RimColor.a*edge*_RimEdgeOpacity),0);
            }
            ENDCG
        }
    }
}
