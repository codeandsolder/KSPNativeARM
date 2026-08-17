Shader "Metal/Advanced SS/Volumetric/Sphere Volume"
{
    Properties
    {
        _Color ("Main Color", Color) = (1,1,1,1)
        _Tex ("Base (RGB)", 3D) = "white" {}
        _RadiusSqr ("Radius", Float) = 1
        _TextureData ("Texture Speed (X,Y,Z), Texture Scale (W)", Vector) = (10,-0.1,0,1)
        _Visibility ("Visibility", Float) = 1
        _BIsForwardLighting ("Is Forward Lighting", Float) = 0
        _Brightness ("Brightness (Change RGB)", Float) = 1
        _Contrast ("Contrast (Change Alpha)", Float) = 1.9
        _RadiusPower ("Radius Power (Change Alpha)", Float) = 1
    }

    SubShader
    {
        LOD 200
        Tags { "IgnoreProjector"="True" "Queue"="Overlay-1" "RenderType"="Transparent" }

        Pass
        {
            ZTest Always
            ZWrite Off
            Cull Front
            Blend SrcAlpha OneMinusSrcAlpha

            CGPROGRAM
            #pragma target 3.0
            #pragma vertex vert
            #pragma fragment frag
            #include "UnityCG.cginc"

            sampler3D _Tex;
            UNITY_DECLARE_DEPTH_TEXTURE(_CameraDepthTexture);
            fixed4 _Color;
            float4 _TextureData;
            float _RadiusSqr;
            float _Visibility;
            float _Brightness;
            float _Contrast;
            float _RadiusPower;

            // Serialized for compatibility, but unused by the stock GLCore program.
            float _BIsForwardLighting;

            struct appdata
            {
                float4 vertex : POSITION;
            };

            struct v2f
            {
                float4 pos : SV_POSITION;
                float4 screenPos : TEXCOORD0;
                float3 localPosition : TEXCOORD1;
                float3 viewPosition : TEXCOORD2;
                float3 cameraLocal : TEXCOORD3;
            };

            v2f vert(appdata v)
            {
                v2f o;
                o.pos = UnityObjectToClipPos(v.vertex);
                o.screenPos = ComputeScreenPos(o.pos);
                o.localPosition = v.vertex.xyz;
                o.viewPosition = UnityObjectToViewPos(v.vertex);
                o.cameraLocal = mul(unity_WorldToObject, float4(_WorldSpaceCameraPos, 1)).xyz;
                return o;
            }

            fixed4 frag(v2f i) : SV_Target
            {
                float3 rayDirection = normalize(i.localPosition - i.cameraLocal);
                float closestDistance = dot(i.cameraLocal, -rayDirection);
                float perpendicularDistanceSqr = dot(i.cameraLocal, i.cameraLocal)
                    - closestDistance * closestDistance;

                float nearRoot = 0;
                float farRoot = 0;
                float radialDistanceSqr = 0;
                if (_RadiusSqr >= perpendicularDistanceSqr)
                {
                    float halfChord = sqrt(_RadiusSqr - perpendicularDistanceSqr);
                    nearRoot = max(closestDistance - halfChord, 0);
                    farRoot = max(closestDistance + halfChord, 0);
                    radialDistanceSqr = perpendicularDistanceSqr;
                }

                float2 screenUV = i.screenPos.xy / i.screenPos.w;
                float rawDepth = SAMPLE_DEPTH_TEXTURE(_CameraDepthTexture, screenUV);
                float eyeDepth = LinearEyeDepth(rawDepth);
                float3 viewRay = normalize(i.viewPosition);
                float sceneDistance = length(viewRay * (eyeDepth / viewRay.z));

                float segmentLength = min(sceneDistance, max(nearRoot, farRoot))
                    - min(sceneDistance, min(nearRoot, farRoot));
                float entryDistance = min(sceneDistance, min(nearRoot, farRoot));
                float stepLength = segmentLength * 0.05;
                float3 stepVector = rayDirection * stepLength;
                float3 currentPosition = (i.cameraLocal + rayDirection * entryDistance)
                    * _TextureData.w;
                float3 timeOffset = _Time.y * _TextureData.xyz;

                float densitySum = 0;
                [unroll]
                for (int sampleIndex = 0; sampleIndex < 20; ++sampleIndex)
                {
                    float3 samplePosition = currentPosition * _TextureData.w + timeOffset;
                    densitySum += pow(tex3D(_Tex, samplePosition).r, _Contrast);
                    currentPosition += stepVector * _TextureData.w;
                }

                float density = _Visibility * 0.05 * saturate(segmentLength) * densitySum;
                float radial = min(pow(1 - radialDistanceSqr / _RadiusSqr, _RadiusPower), 1);
                return fixed4(_Color.rgb * _Brightness, radial * density * _Color.a);
            }
            ENDCG
        }
    }
}
