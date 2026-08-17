// The stock Standard variant is RimAerial plus reflection-probe specular.
// Keep the proven RimAerial forward path until that extra probe path is ported.
Shader "Metal/Terrain/Scaled Planet (RimAerial) Standard"
{
    Properties
    {
        _Color ("Main Color", Color) = (1,1,1,1)
        _SpecColor ("Specular Color", Color) = (.5,.5,.5,1)
        _Shininess ("Shininess", Range(.03,1)) = .078125
        _MainTex ("Base (RGB) Gloss (A)", 2D) = "white" {}
        _BumpMap ("Normalmap", 2D) = "bump" {}
        _Opacity ("Opacity", Range(0,1)) = 1
        _rimPower ("Rim Power", Float) = 3
        _rimBlend ("Rim Blend", Float) = 1
        _rimColorRamp ("RimColorRamp", 2D) = "white" {}
        _localLightDirection ("LightDirection", Vector) = (1,0,0,0)
        _ResourceMap ("Resource Map (RGB)", 2D) = "black" {}
    }
    SubShader { UsePass "Metal/Terrain/Scaled Planet (RimAerial)/FORWARD" }
}
