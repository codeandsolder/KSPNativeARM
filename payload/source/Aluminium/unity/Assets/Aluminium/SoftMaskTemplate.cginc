#include "UnityCG.cginc"
#include "UnityUI.cginc"
#include "SoftMask.cginc"

struct appdata_t
{
    float4 vertex : POSITION;
    float4 color : COLOR;
    float2 texcoord : TEXCOORD0;
    UNITY_VERTEX_INPUT_INSTANCE_ID
};

struct v2f
{
    float4 vertex : SV_POSITION;
    fixed4 color : COLOR;
    float2 texcoord : TEXCOORD0;
    float4 worldPosition : TEXCOORD1;
    UNITY_VERTEX_OUTPUT_STEREO
    SOFTMASK_COORDS(2)
};

fixed4 _Color;
fixed4 _TextureSampleAdd;
float4 _ClipRect;
sampler2D _MainTex;
#ifdef SOFTMASK_ETC1
sampler2D _AlphaTex;
#endif
float4 _MainTex_ST;

v2f vert(appdata_t input)
{
    v2f output;
    UNITY_SETUP_INSTANCE_ID(input);
    UNITY_INITIALIZE_VERTEX_OUTPUT_STEREO(output);
    output.worldPosition = input.vertex;
    output.vertex = UnityObjectToClipPos(input.vertex);
    output.texcoord = TRANSFORM_TEX(input.texcoord, _MainTex);
    output.color = input.color * _Color;
    SOFTMASK_CALCULATE_COORDS(output, input.vertex)
    return output;
}

fixed4 frag(v2f input) : SV_Target
{
#ifdef SOFTMASK_ETC1
    half4 color = UnityGetUIDiffuseColor(
        input.texcoord, _MainTex, _AlphaTex, _TextureSampleAdd) * input.color;
#else
    half4 color = (tex2D(_MainTex, input.texcoord) + _TextureSampleAdd) * input.color;
#endif

    color.a *= SOFTMASK_GET_MASK(input);

#if defined(UNITY_UI_CLIP_RECT)
    color.a *= UnityGet2DClipping(input.worldPosition.xy, _ClipRect);
#endif

#if defined(UNITY_UI_ALPHACLIP)
    clip(color.a - 0.001);
#endif

    return color;
}
