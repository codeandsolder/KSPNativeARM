#ifndef ALUMINIUM_AERODYNAMICS_DRAG_COMMON_INCLUDED
#define ALUMINIUM_AERODYNAMICS_DRAG_COMMON_INCLUDED

#include "UnityCG.cginc"

sampler2D _BumpMap;
float4 _BumpMap_ST;

struct KSPDragAppData
{
    float4 vertex : POSITION;
    float3 normal : NORMAL;
    float2 uv : TEXCOORD0;
};

struct KSPDragV2F
{
    float4 pos : SV_POSITION;
    float2 uv : TEXCOORD0;
    float3 worldNormal : TEXCOORD1;
    float eyeDepth : TEXCOORD2;
};

KSPDragV2F KSPDragVert(KSPDragAppData v)
{
    KSPDragV2F o;
    o.pos = UnityObjectToClipPos(v.vertex);
    o.uv = TRANSFORM_TEX(v.uv, _BumpMap);
    o.worldNormal = UnityObjectToWorldNormal(v.normal);
    o.eyeDepth = -UnityObjectToViewPos(v.vertex).z;
    return o;
}

float4 KSPDragFrag(KSPDragV2F i, bool alphaInRed) : SV_Target
{
    float4 bumpSample = tex2D(_BumpMap, i.uv);
    if (alphaInRed)
        bumpSample.x *= bumpSample.a;

    float2 encodedNormal = alphaInRed ? bumpSample.xy : bumpSample.ag;
    float2 xy = encodedNormal * 2.0 - 1.0;
    float3 bumpNormal = float3(xy, sqrt(saturate(1.0 - dot(xy, xy))));

    // This is the exact projection used by the GLCore program: transform the
    // encoded normal against the object normal, then express it in view Z.
    float3 normal = normalize(i.worldNormal);
    float3 mirroredNormal = normal * float3(-1.0, -1.0, 1.0);
    float3 projected = dot(bumpNormal, mirroredNormal) * bumpNormal / bumpNormal.z - mirroredNormal;
    float dragNormal = mul(UNITY_MATRIX_V, float4(projected, 0.0)).z;
    float dragDepth = max(i.eyeDepth - _ProjectionParams.y, 0.0) / (_ProjectionParams.z - _ProjectionParams.y);
    return float4(dragNormal, dragDepth, 0.0, 1.0);
}

#endif
