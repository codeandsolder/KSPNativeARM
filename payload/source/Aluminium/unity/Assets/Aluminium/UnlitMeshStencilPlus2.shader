Shader "Metal/UI/KSP/UnlitMeshStencil (+2)"
{
    // Stock globalgamemanagers.assets:6 is exactly a Transparent+2 wrapper
    // around UI/KSP/UnlitMeshStencil/FORWARD.
    Properties
    {
        _MainTexture ("MainTexture", 2D) = "white" {}
        _DotPower ("DotPower", Range(0, 10)) = 0
        _DotMult ("DotMult", Range(0, 10)) = 1.282052
        _DotClamp ("DotClamp", Range(0, 1)) = 0.5213675
        _TintColor ("TintColor", Color) = (1, 1, 1, 1)
        _FadeColor ("FadeColor", Color) = (0.5, 0.5, 0.5, 1)
        _Opacity ("Alpha", Range(0, 1)) = 1
        _StencilRef ("Stencil Ref", Float) = 4
        _StencilRMask ("Stencil ReadMask", Float) = 255
        [HideInInspector] _Cutoff ("Alpha cutoff", Range(0, 1)) = 0.5
    }
    SubShader
    {
        Tags { "Queue"="Transparent+2" "IgnoreProjector"="True" "RenderType"="Transparent" }
        UsePass "Metal/UI/KSP/UnlitMeshStencil/FORWARD"
    }
    Fallback "Diffuse"
}
