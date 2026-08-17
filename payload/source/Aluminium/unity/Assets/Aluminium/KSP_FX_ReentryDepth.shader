Shader "Metal/KSP/FX/ReentryDepth"
{
    Properties
    {
    }

    SubShader
    {
        // KSP's re-entry system uses this as a replacement/depth shader
        // for the shadowmap-like aerodynamic occlusion pass.
        Tags { "RenderType" = "Opaque" }

        Pass
        {
            ZWrite On
            ZTest LEqual
            Cull Back
            ColorMask 0

            Fog { Mode Off }

            CGPROGRAM
            #pragma target 3.0
            #pragma vertex vert
            #pragma fragment frag

            #include "UnityCG.cginc"

            struct v2f
            {
                float4 pos : SV_POSITION;
                float2 depth : TEXCOORD0;
            };

            v2f vert(appdata_base v)
            {
                v2f o;
                o.pos = UnityObjectToClipPos(v.vertex);

                // On platforms without native depth textures this carries
                // encoded eye-space depth. On Metal/native depth platforms,
                // Unity writes hardware depth implicitly.
                UNITY_TRANSFER_DEPTH(o.depth);
                return o;
            }

            half4 frag(v2f i) : SV_Target
            {
                // Unity handles native-vs-encoded depth per backend.
                // In particular, Metal uses the native depth buffer path.
                UNITY_OUTPUT_DEPTH(i.depth);
            }
            ENDCG
        }
    }

    Fallback Off
}
