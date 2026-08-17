// Aluminium placeholder — TODO: implement properly
// File: KSPPlaceholder_Terrain_TexProjWorldVertColAerialPerspective.shader
// Original stock shader: Terrain/TexProjWorldVertColAerialPerspective
// This is a no-op placeholder to prevent pink error shaders.
Shader "Metal/Terrain/TexProjWorldVertColAerialPerspective"
{
    Properties
    {
    }

    SubShader
    {
        Tags { "RenderType"="Opaque" "Queue"="Geometry" }

        Pass
        {
            ZWrite On
            ZTest LEqual
            Cull Back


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
                return half4(0.5, 0.5, 0.5, 1.0);
            }
            ENDCG
        }
    }

    Fallback Off
}
