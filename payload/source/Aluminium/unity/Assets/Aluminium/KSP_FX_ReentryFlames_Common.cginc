#include "UnityCG.cginc"

sampler2D _FXMainTex;
sampler2D _FXDepthMap;

float _FxLength;
float _EdgeFade;
float4 _LightDirection0;
float4 _MyLightColor0;
float _Obliqueness;
float _FXTextureSpeed;
float _FXTextureScale;
float _FXFalloff;
float _FXFalloff2;
float _FXFalloff3;
float4 _FXColor;
float4x4 _FXWorld2Velocity;
float4x4 _FXDepthCamMatrix;
float4x4 _FXDepthProjMatrix;
float4 _FXCameraPos;
float _FXProjectionFar;
float _FXProjectionBias;
float _FXWobble;

struct appdata_reentry
{
    float4 vertex : POSITION;
    float3 normal : NORMAL;
    float4 texcoord : TEXCOORD0;
};

struct v2f_reentry
{
    float4 pos : SV_POSITION;
    float4 color : COLOR0;
    float4 texcoord : TEXCOORD0;
};

v2f_reentry KSPReentryVertex(appdata_reentry v, float layer)
{
    v2f_reentry o;

    // The stock shader treats TEXCOORD0 as a position, transforms it into the
    // velocity frame, then scrolls it through the effect texture.
    float4 texturePosition = mul(unity_ObjectToWorld, v.texcoord * _FXTextureScale);
    float4 velocityCoord = mul(_FXWorld2Velocity, texturePosition) - _Time * _FXTextureSpeed;
    float textureBlue = tex2Dlod(_FXMainTex, float4(velocityCoord.xy, 0.0, velocityCoord.w)).b;

    float4 worldPosition = mul(unity_ObjectToWorld, v.vertex);
    float4 depthClip = mul(_FXDepthProjMatrix, mul(_FXDepthCamMatrix, worldPosition));
    float2 depthUV = depthClip.xy / depthClip.w * 0.5 + 0.5;
    float sceneDepth = tex2Dlod(_FXDepthMap, float4(depthUV, 0.0, 0.0)).r;
    float cameraDistance = distance(worldPosition, _FXCameraPos);
    float occlusion = 1.0 - saturate(
        (cameraDistance / _FXProjectionFar - _FXProjectionBias - sceneDepth) * 50.0);

    float3 flowObject = normalize(mul((float3x3)unity_WorldToObject, _LightDirection0.xyz));
    float directionalFalloff = pow(layer, _FXFalloff2);
    float3 displacementDirection =
        flowObject * (_Obliqueness * directionalFalloff) +
        v.normal * (1.0 - _Obliqueness);
    float displacement = (1.0 - textureBlue * _FXWobble * occlusion) * _FxLength;
    float objectScale = length(mul((float3x3)unity_ObjectToWorld, float3(1.0, 0.0, 0.0)));
    float3 displacedVertex = v.vertex.xyz +
        displacementDirection * (displacement * layer / max(objectScale, 1.0e-6));
    o.pos = UnityObjectToClipPos(float4(displacedVertex, 1.0));

    float backFacing = 1.0 - pow(saturate(dot(-flowObject, v.normal)), _FXFalloff3);
    float frontFacing = (1.0 - saturate(dot(flowObject, v.normal))) *
        (2.0 - layer * layer - _EdgeFade);
    float facingAlpha = backFacing * frontFacing * occlusion;

    // This intentionally mirrors the original compiled program, including its
    // unnormalised object-to-world normal used for the light multiplier.
    float3 worldNormal = mul((float3x3)unity_ObjectToWorld, v.normal);
    float light = min(max(dot(worldNormal, flowObject), _MyLightColor0.a), 1.0);
    float4 layerColor = float4(light * _MyLightColor0.rgb, facingAlpha) * _FXColor;
    o.color = pow(facingAlpha, _FXFalloff) * layerColor;
    o.texcoord = velocityCoord;
    return o;
}

half4 KSPReentryFragment(v2f_reentry i) : SV_Target
{
    half3 sampleColor = tex2D(_FXMainTex, i.texcoord.xy).rgb;
    half grayscale = (sampleColor.r + sampleColor.g + sampleColor.b) / 3.0h;
    return half4(grayscale * i.color.rgb, i.color.a);
}
