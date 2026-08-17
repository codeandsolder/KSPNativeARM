Shader "Metal/KSP/Scenery/Decal/Multiply"
{
    Properties { _MainTex ("Texture", 2D) = "white" {} }
    SubShader { Tags { "Queue"="Transparent" "RenderType"="Transparent" "IgnoreProjector"="True" }
        Pass { ZWrite Off Offset -6, -2 Blend Zero SrcColor
            CGPROGRAM
            #pragma vertex vert
            #pragma fragment frag
            #pragma multi_compile_fog
            #include "UnityCG.cginc"
            sampler2D _MainTex; float4 _MainTex_ST;
            struct appdata { float4 vertex:POSITION; float2 uv:TEXCOORD0; };
            struct v2f { float4 pos:SV_POSITION; float2 uv:TEXCOORD0; UNITY_FOG_COORDS(1) };
            v2f vert(appdata v) { v2f o; o.pos=UnityObjectToClipPos(v.vertex); o.uv=TRANSFORM_TEX(v.uv,_MainTex); UNITY_TRANSFER_FOG(o,o.pos); return o; }
            fixed4 frag(v2f i):SV_Target { fixed4 t=tex2D(_MainTex,i.uv); fixed4 output=lerp(fixed4(1,1,1,1),t,t.a); clip(output.a); UNITY_APPLY_FOG(i.fogCoord,output); return output; }
            ENDCG
        }
    }
}
