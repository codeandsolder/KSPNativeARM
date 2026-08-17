Shader "Metal/Aerodynamics/DragRenderNoBump"
{
    Properties
    {
        _BumpMap ("_BumpMap", 2D) = "bump" {}
    }
    SubShader
    {
        Tags { "RenderType"="Opaque" }
        Pass
        {
            Name "ForwardBase"
            Tags { "LIGHTMODE"="FORWARDBASE" "RenderType"="Opaque" "SHADOWSUPPORT"="true" }
            CGPROGRAM
            #pragma vertex KSPDragVert
            #pragma fragment frag
            #include "AerodynamicsDragCommon.cginc"
            float4 frag(KSPDragV2F i) : SV_Target { return KSPDragFrag(i, true); }
            ENDCG
        }
    }
}
