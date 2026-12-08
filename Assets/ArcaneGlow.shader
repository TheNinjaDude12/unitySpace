// ArcaneGlow - URP unlit additive glow shader.
// Fresnel rim glow + pulsing + animated 3D noise. Needs no UVs, so it works on any mesh.
// Use on: the orb shell, crystals, portal ring, rune meshes, floating books, cauldron fumes.
//
// USE
// 1. Put this file in your Assets folder.
// 2. Right-click in Project > Create > Material. Set Shader to "Tower/ArcaneGlow".
// 3. For an orb: duplicate the sphere, scale it up ~5%, remove its collider, and give it this material.
// 4. Colors are HDR, so pick colors with intensity above 1 and your Bloom will pick them up.
//
// URP ONLY. If objects turn pink you are on the Built-in pipeline.
Shader "Tower/ArcaneGlow"
{
    Properties
    {
        [HDR] _Color ("Body Color", Color) = (0.6, 0.1, 1.0, 1)
        [HDR] _RimColor ("Rim Color", Color) = (1.0, 0.5, 1.0, 1)
        _RimPower ("Rim Power", Range(0.5, 8)) = 3
        _Intensity ("Intensity", Range(0, 10)) = 2
        _Alpha ("Base Alpha", Range(0, 1)) = 0.5
        _PulseSpeed ("Pulse Speed", Range(0, 10)) = 2
        _PulseAmount ("Pulse Amount", Range(0, 1)) = 0.3
        _NoiseScale ("Noise Scale", Range(0.5, 20)) = 6
        _NoiseStrength ("Noise Strength", Range(0, 1)) = 0.6
        _ScrollDirection ("Noise Scroll Direction", Vector) = (0, 0.4, 0, 0)
    }

    SubShader
    {
        Tags
        {
            "RenderType" = "Transparent"
            "Queue" = "Transparent"
            "RenderPipeline" = "UniversalPipeline"
        }

        Pass
        {
            Name "ArcaneGlow"
            Tags { "LightMode" = "UniversalForward" }

            Blend SrcAlpha One
            ZWrite Off
            Cull Back

            HLSLPROGRAM
            #pragma vertex vert
            #pragma fragment frag

            #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Core.hlsl"

            CBUFFER_START(UnityPerMaterial)
                float4 _Color;
                float4 _RimColor;
                float _RimPower;
                float _Intensity;
                float _Alpha;
                float _PulseSpeed;
                float _PulseAmount;
                float _NoiseScale;
                float _NoiseStrength;
                float4 _ScrollDirection;
            CBUFFER_END

            struct Attributes
            {
                float4 positionOS : POSITION;
                float3 normalOS   : NORMAL;
            };

            struct Varyings
            {
                float4 positionCS : SV_POSITION;
                float3 positionWS : TEXCOORD0;
                float3 normalWS   : TEXCOORD1;
                float3 positionOS : TEXCOORD2;
            };

            float TowerHash31(float3 p)
            {
                p = frac(p * 0.1031);
                p += dot(p, p.zyx + 31.32);
                return frac((p.x + p.y) * p.z);
            }

            float TowerNoise3(float3 x)
            {
                float3 i = floor(x);
                float3 f = frac(x);
                f = f * f * (3.0 - 2.0 * f);

                float n000 = TowerHash31(i + float3(0, 0, 0));
                float n100 = TowerHash31(i + float3(1, 0, 0));
                float n010 = TowerHash31(i + float3(0, 1, 0));
                float n110 = TowerHash31(i + float3(1, 1, 0));
                float n001 = TowerHash31(i + float3(0, 0, 1));
                float n101 = TowerHash31(i + float3(1, 0, 1));
                float n011 = TowerHash31(i + float3(0, 1, 1));
                float n111 = TowerHash31(i + float3(1, 1, 1));

                float nx00 = lerp(n000, n100, f.x);
                float nx10 = lerp(n010, n110, f.x);
                float nx01 = lerp(n001, n101, f.x);
                float nx11 = lerp(n011, n111, f.x);

                float nxy0 = lerp(nx00, nx10, f.y);
                float nxy1 = lerp(nx01, nx11, f.y);

                return lerp(nxy0, nxy1, f.z);
            }

            Varyings vert(Attributes IN)
            {
                Varyings OUT;
                OUT.positionCS = TransformObjectToHClip(IN.positionOS.xyz);
                OUT.positionWS = TransformObjectToWorld(IN.positionOS.xyz);
                OUT.normalWS   = TransformObjectToWorldNormal(IN.normalOS);
                OUT.positionOS = IN.positionOS.xyz;
                return OUT;
            }

            float4 frag(Varyings IN) : SV_Target
            {
                float3 normal  = normalize(IN.normalWS);
                float3 viewDir = normalize(_WorldSpaceCameraPos - IN.positionWS);

                // Fresnel rim: bright at the silhouette, faint in the middle
                float fresnel = pow(1.0 - saturate(dot(normal, viewDir)), _RimPower);

                // Animated noise so the surface looks like swirling energy
                float3 p = IN.positionOS * _NoiseScale + _ScrollDirection.xyz * _Time.y;
                float noise = TowerNoise3(p);
                float body = lerp(1.0, noise, _NoiseStrength);

                // Slow pulse
                float pulse = 1.0 + sin(_Time.y * _PulseSpeed) * _PulseAmount;

                float3 color = (_Color.rgb * body + _RimColor.rgb * fresnel) * _Intensity * pulse;
                float alpha = saturate(_Alpha * body + fresnel);

                return float4(color, alpha);
            }
            ENDHLSL
        }
    }
}
