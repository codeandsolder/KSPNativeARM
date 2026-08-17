Shader "Metal/Solid Color (Alpha)"
{
    Properties
    {
        _Color ("Color", Color) = (0.5,0.5,0.5,0.5)
        [PerRendererData] _UnderwaterFogFactor ("Underwater Fog Factor", Range(0,1)) = 0
    }
    SubShader
    {
        GrabPass { }
        Pass
        {
            Cull Back
            ZWrite On
            ZTest LEqual
            Blend SrcAlpha OneMinusSrcAlpha
            CGPROGRAM
            #pragma target 3.0
            #pragma vertex vert
            #pragma fragment frag
            #include "UnityCG.cginc"

            fixed4 _Color;
            float4 _LocalCameraPos;
            float4 _LocalCameraDir;
            fixed4 _UnderwaterFogColor;
            float _UnderwaterMinAlphaFogDistance;
            float _UnderwaterMaxAlbedoFog;
            float _UnderwaterMaxAlphaFog;
            float _UnderwaterAlbedoDistanceScalar;
            float _UnderwaterAlphaDistanceScalar;
            sampler2D _GrabTexture;

            struct appdata { float4 vertex : POSITION; };
            struct v2f { float4 pos : SV_POSITION; float4 grabPos : TEXCOORD0; float3 worldPos : TEXCOORD1; };

            v2f vert(appdata v)
            {
                v2f o;
                o.pos = UnityObjectToClipPos(v.vertex);
                o.grabPos = ComputeGrabScreenPos(o.pos);
                o.worldPos = mul(unity_ObjectToWorld, v.vertex).xyz;
                return o;
            }

            fixed4 frag(v2f i) : SV_Target
            {
                fixed3 baseColor = lerp(tex2Dproj(_GrabTexture, UNITY_PROJ_COORD(i.grabPos)).rgb, _Color.rgb, _Color.a);
                float distanceFromCamera = distance(i.worldPos, _LocalCameraPos.xyz);
                float albedoFog = saturate(distanceFromCamera * _UnderwaterAlbedoDistanceScalar) * _UnderwaterMaxAlbedoFog * _LocalCameraDir.w;
                float alphaFog = saturate((distanceFromCamera - _UnderwaterMinAlphaFogDistance) * _UnderwaterAlphaDistanceScalar) * _UnderwaterMaxAlphaFog * _LocalCameraDir.w;
                return fixed4(lerp(baseColor, _UnderwaterFogColor.rgb, albedoFog), 1 - alphaFog);
            }
            ENDCG
        }
    }
}
