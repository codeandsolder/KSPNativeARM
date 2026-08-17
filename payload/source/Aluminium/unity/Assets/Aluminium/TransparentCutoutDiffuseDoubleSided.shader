Shader "Metal/Transparent/Cutout/Diffuse Double sided" {
    Properties {
        _Color ("Main Color", Color) = (1,1,1,1)
        _MainTex ("Base (RGB) Trans (A)", 2D) = "white" {}
        _Cutoff ("Alpha cutoff", Range(0, 1)) = 0.5
        _UnderwaterFogFactor ("Underwater Fog Factor", Range(0, 1)) = 0.0
    }

    SubShader {
        UsePass "Metal/Transparent/Cutout/DiffuseBack/FORWARD"
        UsePass "Metal/Legacy Shaders/Transparent/Cutout/Diffuse/FORWARD"
    }

    Fallback "Metal/Legacy Shaders/Transparent/Cutout/VertexLit"
}
