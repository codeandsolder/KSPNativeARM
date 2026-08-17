Shader "Metal/Terrain/PQS/Ocean Surface Quad (Fallback)"
{
    Properties
    {
        _Color ("Main Color", Color) = (1,1,1,1)
        _ColorFromSpace ("Color From Space", Color) = (1,1,1,1)
        _SpecColor ("Specular Color", Color) = (1,1,1,1)
        _Shininess ("Shininess", Range(.01,1)) = .078125
        _Gloss ("Gloss", Range(.01,1)) = .078125
        _tiling ("Tex Tiling", Float) = 1
        _WaterTex ("Tex0", 2D) = "white" {}
        _WaterTex1 ("Tex1", 2D) = "white" {}
        _fadeStart ("FadeStart", Float) = 1
        _fadeEnd ("FadeEnd", Float) = 1
        _PlanetOpacity ("PlanetOpacity", Float) = 1
    }
    SubShader
    {
        LOD 400
        GrabPass {}
        Blend SrcAlpha OneMinusSrcAlpha
        CGPROGRAM
        #pragma target 3.0
        #pragma surface surf BlinnPhong fullforwardshadows vertex:vert keepalpha
        #include "UnityCG.cginc"

        sampler2D _WaterTex, _WaterTex1;
        fixed4 _Color, _ColorFromSpace;
        float _Shininess, _Gloss, _tiling, _fadeStart, _fadeEnd, _Mix;

        struct Input { float3 weights; float3 coord; float viewDepth; };

        void vert(inout appdata_full v, out Input o)
        {
            UNITY_INITIALIZE_OUTPUT(Input, o);
            float3 sphere = normalize(float3(v.texcoord.xy, v.texcoord1.x));
            o.weights = abs(sphere);
            o.coord = sphere * _tiling;
            o.viewDepth = -mul(UNITY_MATRIX_MV, v.vertex).z;
        }

        fixed3 tri(sampler2D tex, float3 p, float3 w)
        {
            return tex2D(tex, p.xy).rgb * w.z + tex2D(tex, p.zy).rgb * w.x + tex2D(tex, p.zx).rgb * w.y;
        }

        void surf(Input i, inout SurfaceOutput o)
        {
            fixed3 water = lerp(tri(_WaterTex, i.coord, i.weights), tri(_WaterTex1, i.coord, i.weights), _Mix);
            o.Albedo = lerp(water * _Color.rgb, _ColorFromSpace.rgb, smoothstep(_fadeStart, _fadeEnd, i.viewDepth));
            o.Specular = _Shininess;
            o.Gloss = _Gloss;
            o.Alpha = 1;
        }
        ENDCG
    }
    Fallback "Diffuse"
}
