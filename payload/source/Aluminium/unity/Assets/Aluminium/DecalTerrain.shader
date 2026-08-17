Shader "Metal/Decal Terrain"
{
    // Recovered from stock resources.assets:335.  The two colour alpha
    // channels are blend weights, not output transparency.
    Properties
    {
        _Color ("Terrain color", Color) = (1,1,1,1)
        _MainTex ("Base (RGB)", 2D) = "white" {}
        _MainTexColor ("Main color", Color) = (1,1,1,1)
        _DecalTex ("Decal (RGBA)", 2D) = "black" {}
        _DecalTexColor ("Decal color", Color) = (1,1,1,1)
    }

    SubShader
    {
        LOD 250
        Tags { "RenderType"="Opaque" }

        CGPROGRAM
        #pragma target 3.0
        #pragma surface surf Lambert

        sampler2D _MainTex;
        sampler2D _DecalTex;
        fixed4 _Color;
        fixed4 _MainTexColor;
        fixed4 _DecalTexColor;

        struct Input
        {
            float2 uv_MainTex;
            float2 uv_DecalTex;
        };

        void surf(Input IN, inout SurfaceOutput o)
        {
            fixed4 mainSample = tex2D(_MainTex, IN.uv_MainTex);
            fixed3 mainColor = mainSample.rgb * _MainTexColor.rgb;

            // Exact GLCore algebra:
            // Color.a selects the flat terrain colour; the remaining weight
            // carries the MainTexColor.a-scaled base texture.
            fixed3 color = lerp(mainColor * _MainTexColor.a, _Color.rgb, _Color.a);

            fixed4 decalSample = tex2D(_DecalTex, IN.uv_DecalTex);
            fixed3 decalColor = decalSample.rgb * _DecalTexColor.rgb;
            color = lerp(color, decalColor, decalSample.a * _DecalTexColor.a);

            o.Albedo = color;
            o.Alpha = 1;
        }
        ENDCG
    }
    Fallback "Standard"
}
