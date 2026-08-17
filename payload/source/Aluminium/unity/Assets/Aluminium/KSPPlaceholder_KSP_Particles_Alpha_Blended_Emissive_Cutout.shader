// Aluminium placeholder — TODO: implement properly
// File: KSPPlaceholder_KSP_Particles_Alpha_Blended_Emissive_Cutout.shader
// Original stock shader: KSP/Particles/Alpha Blended Emissive Cutout
// This is a no-op placeholder to prevent pink error shaders.
Shader "Metal/KSP/Particles/Alpha Blended Emissive Cutout"
{
    Properties
    {
    }

    SubShader
    {
        Tags { "RenderType"="Transparent" "Queue"="Transparent" }

        Pass
        {
            ZWrite Off
            ZTest LEqual
            Cull Back
            Blend SrcAlpha OneMinusSrcAlpha

            Fog { Mode Off }

            CGPROGRAM
            #pragma target 3.0
            #pragma vertex vert
            #pragma fragment frag

            #include "UnityCG.cginc"

            struct v2f
            {
                float4 pos : SV_POSITION;
            };

            v2f vert(appdata_base v)
            {
                v2f o;
                o.pos = UnityObjectToClipPos(v.vertex);
                return o;
            }

            half4 frag(v2f i) : SV_Target
            {
                return half4(0.5, 0.5, 0.5, 0.3);
            }
            ENDCG
        }
    }

    Fallback Off
}
