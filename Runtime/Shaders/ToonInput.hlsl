// Devlander URP Toon: material inputs shared by every pass, so the shader stays SRP Batcher compatible.
// Property names match URP Lit where they mean the same thing (_BaseMap, _BaseColor, _Cutoff, _EmissionColor),
// so material swaps and MaterialPropertyBlock tints written for Lit keep working.

#ifndef DEVLANDER_TOON_INPUT_INCLUDED
#define DEVLANDER_TOON_INPUT_INCLUDED

#include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Core.hlsl"
#include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/SurfaceInput.hlsl"
#include "Packages/com.unity.render-pipelines.core/ShaderLibrary/DebugMipmapStreamingMacros.hlsl"

CBUFFER_START(UnityPerMaterial)
    float4 _BaseMap_ST;
    float4 _BaseMap_TexelSize;
    half4 _BaseColor;
    half4 _ShadeColor;
    half _ShadeThreshold;
    half _ShadeSoftness;
    half _ReceiveShadowStrength;
    half _AmbientStrength;
    half _ShadeSteps;
    half _ShadeStepSpacing;
    half _AdditionalLightSteps;
    half _ShadeFloor;
    half _LitFloor;
    half _HalftoneStrength;
    half _HalftoneDensity;
    half4 _HalftoneColor;
    half4 _RimColor;
    half _RimThreshold;
    half _RimSoftness;
    half _RimShadeStrength;
    half4 _SpecularColor;
    half _SpecularThreshold;
    half _SpecularSoftness;
    half4 _EmissionColor;
    half4 _OutlineColor;
    half _OutlineWidth;
    half _OutlineBaseColorMix;
    half _OutlineDepthOffset;
    half _Cutoff;
    UNITY_TEXTURE_STREAMING_DEBUG_VARS;
CBUFFER_END

half4 ToonAlbedo(float2 uv)
{
    return SampleAlbedoAlpha(uv, TEXTURE2D_ARGS(_BaseMap, sampler_BaseMap)) * _BaseColor;
}

#endif
