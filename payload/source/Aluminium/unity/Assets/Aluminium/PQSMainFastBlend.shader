Shader "Metal/Terrain/PQS/PQS Main Shader - Fast Blend"
{
    // Recovered from stock GLCore Fast Blend (sharedassets9:2384).
    Properties
    {
        _saturation ("Saturation", Float) = 1
        _contrast ("Contrast", Float) = 1
        _tintColor ("Colour Unsaturation (A = Factor)", Color) = (1,1,1,0)
        _powerNear ("Near Blend", Float) = .5
        _powerFar ("Far Blend", Float) = .5
        _groundTexStart ("NearFar Start", Float) = 2000
        _groundTexEnd ("NearFar End", Float) = 10000
        _steepPower ("Steep Blend", Float) = 1
        _steepTexStart ("Steep Fade Start", Float) = 20000
        _steepTexEnd ("Steep Fade End", Float) = 30000
        _steepTex ("Steep Texture", 2D) = "white" {}
        _steepBumpMap ("Steep Bump Map", 2D) = "bump" {}
        _steepNearTiling ("Steep Near Tiling", Float) = 1
        _steepTiling ("Steep Far Tiling", Float) = 1
        _lowTex ("Low Texture", 2D) = "white" {}
        _lowBumpMap ("Low Bump Map", 2D) = "bump" {}
        _lowNearTiling ("Low Near Tiling", Float) = 1000
        _lowMultiFactor ("Low Far Tiling", Float) = 10
        _lowBumpNearTiling ("Low Bump Near Tiling", Float) = 1
        _lowBumpFarTiling ("Low Bump Far Tiling", Float) = 1
        _midTex ("Mid Texture", 2D) = "white" {}
        _midBumpMap ("Mid Bump Map", 2D) = "bump" {}
        _midNearTiling ("Mid Near Tiling", Float) = 1000
        _midMultiFactor ("Mid Far Tiling", Float) = 10
        _midBumpNearTiling ("Mid Bump Near Tiling", Float) = 1
        _midBumpFarTiling ("Mid Bump Far Tiling", Float) = 1
        _highTex ("High Texture", 2D) = "white" {}
        _highBumpMap ("High Bump Map", 2D) = "bump" {}
        _highNearTiling ("High Near Tiling", Float) = 1000
        _highMultiFactor ("High Far Tiling", Float) = 10
        _highBumpNearTiling ("High Bump Near Tiling", Float) = 1
        _highBumpFarTiling ("High Bump Far Tiling", Float) = 1
        _lowStart ("Low Transition Start", Float) = 0
        _lowEnd ("Low Transition End", Float) = .3
        _highStart ("High Transition Start", Float) = .8
        _highEnd ("High Transition End", Float) = 1
        _globalDensity ("AP Global Density", Float) = 1
        _fogColorRamp ("FogColorRamp", 2D) = "white" {}
        _PlanetOpacity ("PlanetOpacity", Float) = 1
        _oceanFogDistance ("Ocean Fog Dist", Float) = 1000
    }
    SubShader
    {
        Pass
        {
            Name "FORWARD"
            Tags { "LightMode"="ForwardBase" "ShadowSupport"="true" }
            Blend OneMinusSrcAlpha SrcAlpha
            CGPROGRAM
            #pragma target 3.0
            #pragma vertex vert
            #pragma fragment frag
            #include "UnityCG.cginc"
            #include "Lighting.cginc"

            sampler2D _lowTex,_midTex,_highTex,_steepTex,_lowBumpMap,_midBumpMap,_highBumpMap,_steepBumpMap,_fogColorRamp;
            float _saturation,_contrast,_powerNear,_powerFar,_groundTexStart,_groundTexEnd,_steepPower,_steepTexStart,_steepTexEnd,_steepNearTiling,_steepTiling,_lowNearTiling,_lowMultiFactor,_lowBumpNearTiling,_lowBumpFarTiling,_midNearTiling,_midMultiFactor,_midBumpNearTiling,_midBumpFarTiling,_highNearTiling,_highMultiFactor,_highBumpNearTiling,_highBumpFarTiling,_lowStart,_lowEnd,_highStart,_highEnd,_globalDensity,_PlanetOpacity,_oceanFogDistance,_heightDensityAtViewer,_cameraAltitude;
            float4 _tintColor,_floatingOriginOffset,_sunLightDirection;

            struct appdata { float4 vertex:POSITION; float4 tangent:TANGENT; float3 normal:NORMAL; float4 uv:TEXCOORD0; float4 uv1:TEXCOORD1; float4 uv3:TEXCOORD3; float4 color:COLOR; };
            struct v2f { float4 pos:SV_POSITION; float3 tangent:TEXCOORD0; float3 bitangent:TEXCOORD1; float3 normal:TEXCOORD2; float3 projectionNormal:TEXCOORD3; float distance:TEXCOORD4; float slope:TEXCOORD5; float height:TEXCOORD6; float4 tint:TEXCOORD7; float3 sh:TEXCOORD8; float sunDot:TEXCOORD9; float3 world:TEXCOORD10; };
            struct triNormal { float3 x; float3 y; float3 z; };

            float3 fastWeights(float3 normal)
            {
                float3 weights=abs(normal);
                weights*=weights;
                float3 fourth=weights*weights;
                fourth*=fourth;
                weights=max(weights*fourth,1e-5);
                float inverseLength=rsqrt(dot(weights,weights));
                float3 normalizedWeights=weights*inverseLength;
                float divisor=normalizedWeights.x+normalizedWeights.y+normalizedWeights.z;
                return normalizedWeights/divisor;
            }

            float3 tri(sampler2D tex,float3 p,float3 weights)
            {
                return tex2D(tex,p.xy).rgb*weights.z+tex2D(tex,p.zy).rgb*weights.x+tex2D(tex,p.zx).rgb*weights.y;
            }

            float3 unpackStockNormal(float4 sample)
            {
                float2 xy=sample.ag*2-1;
                return float3(xy,sqrt(saturate(1-dot(xy,xy))));
            }

            triNormal bumpAxes(sampler2D tex,float3 p,float3 weights)
            {
                triNormal result;
                result.x=unpackStockNormal(tex2D(tex,p.zy))*weights.x;
                result.y=unpackStockNormal(tex2D(tex,p.xz))*weights.y;
                result.z=unpackStockNormal(tex2D(tex,p.xy))*weights.z;
                return result;
            }

            triNormal layerNormals(triNormal low,triNormal mid,triNormal high,float lowBlend,float highBlend)
            {
                triNormal result;
                result.x=low.x*(1-lowBlend)+mid.x*(lowBlend-highBlend)+high.x*highBlend;
                result.y=low.y*(1-lowBlend)+mid.y*(lowBlend-highBlend)+high.y*highBlend;
                result.z=low.z*(1-lowBlend)+mid.z*(lowBlend-highBlend)+high.z*highBlend;
                return result;
            }

            triNormal blendNormals(triNormal a,triNormal b,float blend)
            {
                triNormal result;
                result.x=lerp(a.x,b.x,blend);
                result.y=lerp(a.y,b.y,blend);
                result.z=lerp(a.z,b.z,blend);
                return result;
            }

            float3 reorient(float3 sampled,float3 axis,float denominator)
            {
                float3 mapped=sampled*float3(-1,-1,1);
                return dot(axis,mapped)*axis/denominator-mapped;
            }

            float3 orientNormals(triNormal sampled,float3 projectionNormal,float3 weights)
            {
                float3 axisDenominator=abs(projectionNormal)+1;
                float3 xAxis=float3(projectionNormal.z,projectionNormal.y,axisDenominator.x);
                float3 yAxis=float3(projectionNormal.x,projectionNormal.z,axisDenominator.y);
                float3 zAxis=float3(projectionNormal.x,projectionNormal.y,axisDenominator.z);
                float3 x=reorient(sampled.x,xAxis,axisDenominator.x);
                float3 y=reorient(sampled.y,yAxis,axisDenominator.y);
                float3 z=reorient(sampled.z,zAxis,axisDenominator.z);
                float3 signs=lerp(-1.0,1.0,step(0.0,projectionNormal));
                x=float3(x.z*signs.x,x.y,x.x);
                y=float3(y.x,y.z*signs.y,y.y);
                z=float3(z.x,z.y,z.z*signs.z);
                return normalize(x*weights.x+y*weights.y+z*weights.z);
            }

            v2f vert(appdata v)
            {
                v2f o;
                o.pos=UnityObjectToClipPos(v.vertex);
                float3 world=mul(unity_ObjectToWorld,v.vertex).xyz;
                o.world=world;
                o.normal=UnityObjectToWorldNormal(v.normal);
                o.tangent=normalize(UnityObjectToWorldDir(v.tangent.xyz));
                o.bitangent=normalize(cross(o.normal,o.tangent))*v.tangent.w*unity_WorldTransformParams.w;
                o.projectionNormal=mul((float3x3)unity_ObjectToWorld,v.normal);
                o.distance=-mul(UNITY_MATRIX_V,float4(world,1)).z;
                o.slope=saturate(v.uv1.y*_steepPower);
                o.height=v.color.a;
                float luminance=dot(v.color.rgb,float3(.299,.587,.114));
                float3 saturatedColor=lerp(luminance.xxx,v.color.rgb,_saturation);
                o.tint.xyz=(saturatedColor-_tintColor.rgb*_tintColor.a)*_contrast+_tintColor.rgb*_tintColor.a;
                o.tint.w=v.uv3.x;
                o.sh=ShadeSH9(float4(normalize(o.normal),1));
                o.sunDot=dot(_sunLightDirection.xyz,normalize(float3(v.uv.xy,v.uv1.x)));
                return o;
            }

            float4 frag(v2f i):SV_Target
            {
                float3 p=(i.world+_floatingOriginOffset.xyz)*1e-5;
                float3 weights=fastWeights(i.projectionNormal);
                float low=smoothstep(_lowStart,_lowEnd,i.height);
                float high=smoothstep(_highStart,_highEnd,i.height);
                float farBlend=smoothstep(_groundTexStart,_groundTexEnd,i.distance);

                float3 nearColor=tri(_lowTex,p*_lowNearTiling,weights)*(1-low)+tri(_midTex,p*_midNearTiling,weights)*(low-high)+tri(_highTex,p*_highNearTiling,weights)*high;
                float3 farColor=tri(_lowTex,p*_lowMultiFactor,weights)*(1-low)+tri(_midTex,p*_midMultiFactor,weights)*(low-high)+tri(_highTex,p*_highMultiFactor,weights)*high;
                triNormal nearNormal=layerNormals(bumpAxes(_lowBumpMap,p*_lowBumpNearTiling,weights),bumpAxes(_midBumpMap,p*_midBumpNearTiling,weights),bumpAxes(_highBumpMap,p*_highBumpNearTiling,weights),low,high);
                triNormal farNormal=layerNormals(bumpAxes(_lowBumpMap,p*_lowBumpFarTiling,weights),bumpAxes(_midBumpMap,p*_midBumpFarTiling,weights),bumpAxes(_highBumpMap,p*_highBumpFarTiling,weights),low,high);
                float nearFactor=(1-farBlend)*_powerNear, farFactor=farBlend*_powerFar, detailPower=nearFactor+farFactor;
                float3 detail=nearColor*nearFactor+farColor*farFactor;
                float3 albedo=lerp(i.tint.rgb,i.tint.rgb*detail,detailPower);
                triNormal normal;
                normal.x=nearNormal.x*nearFactor+farNormal.x*farFactor;
                normal.y=nearNormal.y*nearFactor+farNormal.y*farFactor;
                normal.z=nearNormal.z*nearFactor+farNormal.z*farFactor;

                float steep=i.slope*(1-smoothstep(_steepTexStart,_steepTexEnd,i.distance));
                float steepNearFactor=(1-farBlend)*steep, steepFarFactor=farBlend*steep;
                float3 steepNear=tri(_steepTex,p*_steepNearTiling,weights);
                float3 steepFar=tri(_steepTex,p*_steepTiling,weights);
                albedo=lerp(albedo,steepNear,steepNearFactor);
                albedo=lerp(albedo,steepFar,steepFarFactor);
                normal=blendNormals(normal,bumpAxes(_steepBumpMap,p*_steepNearTiling,weights),steepNearFactor);
                normal=blendNormals(normal,bumpAxes(_steepBumpMap,p*_steepTiling,weights),steepFarFactor);

                float3 tangentNormal=orientNormals(normal,i.projectionNormal,weights);
                float3 worldNormal=normalize(i.tangent*tangentNormal.x+i.bitangent*tangentNormal.y+i.normal*tangentNormal.z);
                float fog=1-exp(i.distance*_globalDensity*_heightDensityAtViewer);
                albedo=lerp(albedo,tex2D(_fogColorRamp,float2(i.sunDot,.5)).rgb,saturate(fog));
                float belowOcean=step(_cameraAltitude,0.0), oceanDistance=i.distance/_oceanFogDistance;
                albedo=lerp(albedo,tex2D(_fogColorRamp,float2(-i.tint.w,.25)).rgb,belowOcean*saturate(oceanDistance));
                float oceanAlpha=_PlanetOpacity+(1-_PlanetOpacity)*(1-min(1.01-saturate(oceanDistance*.5),1));
                float alpha=lerp(_PlanetOpacity,oceanAlpha,belowOcean);
                float3 ambient=max(0,i.sh);
                ambient=max(0,1.055*pow(ambient,1/2.4)-.055);
                return float4(albedo*(ambient+_LightColor0.rgb*saturate(dot(worldNormal,_WorldSpaceLightPos0.xyz))),alpha);
            }
            ENDCG
        }
    }
}
