// Devlander URP Toon: the lit pass. The main light is cut into two tones (light and shade) with a narrow
// anti-aliased edge, cast shadows arrive with the same hard edge, and the shade side takes the material's
// shade colour instead of going grey. Ambient is a flat fill, so the shade tone stays one flat colour.

#ifndef DEVLANDER_TOON_FORWARD_PASS_INCLUDED
#define DEVLANDER_TOON_FORWARD_PASS_INCLUDED

#include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Lighting.hlsl"
#if defined(LOD_FADE_CROSSFADE)
    #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/LODCrossFade.hlsl"
#endif

struct Attributes
{
    float4 positionOS : POSITION;
    float3 normalOS : NORMAL;
    float2 uv : TEXCOORD0;
    UNITY_VERTEX_INPUT_INSTANCE_ID
};

struct Varyings
{
    float4 positionCS : SV_POSITION;
    float2 uv : TEXCOORD0;
    float3 positionWS : TEXCOORD1;
    half3 normalWS : TEXCOORD2;
    half fogFactor : TEXCOORD3;
#if defined(REQUIRES_VERTEX_SHADOW_COORD_INTERPOLATOR)
    float4 shadowCoord : TEXCOORD4;
#endif
    UNITY_VERTEX_INPUT_INSTANCE_ID
    UNITY_VERTEX_OUTPUT_STEREO
};

// 0 below the threshold, 1 above it, with a narrow smooth edge so the step doesn't alias.
half ToonStep(half value, half threshold, half softness)
{
    return smoothstep(threshold - softness, threshold + softness, value);
}

// How lit a point is by one light: 0 in shade, 1 in light. Cast shadows use the same hard edge as the terminator.
half ToonLightAmount(half3 normalWS, Light light)
{
    half halfLambert = dot(normalWS, light.direction) * 0.5h + 0.5h;
    half lit = ToonStep(halfLambert, _ShadeThreshold, _ShadeSoftness);
    half shadow = lerp(1.0h, ToonStep(light.shadowAttenuation, 0.5h, 0.15h), _ReceiveShadowStrength);
    return lit * shadow;
}

half3 ToonAdditionalLight(half3 albedo, half3 normalWS, Light light)
{
    return albedo * light.color * (ToonLightAmount(normalWS, light) * light.distanceAttenuation);
}

Varyings ToonForwardVertex(Attributes input)
{
    Varyings output = (Varyings)0;
    UNITY_SETUP_INSTANCE_ID(input);
    UNITY_TRANSFER_INSTANCE_ID(input, output);
    UNITY_INITIALIZE_VERTEX_OUTPUT_STEREO(output);

    VertexPositionInputs positions = GetVertexPositionInputs(input.positionOS.xyz);
    output.positionCS = positions.positionCS;
    output.positionWS = positions.positionWS;
    output.normalWS = TransformObjectToWorldNormal(input.normalOS);
    output.uv = TRANSFORM_TEX(input.uv, _BaseMap);
    output.fogFactor = ComputeFogFactor(positions.positionCS.z);
#if defined(REQUIRES_VERTEX_SHADOW_COORD_INTERPOLATOR)
    output.shadowCoord = GetShadowCoord(positions);
#endif
    return output;
}

half4 ToonForwardFragment(Varyings input) : SV_Target
{
    UNITY_SETUP_INSTANCE_ID(input);
    UNITY_SETUP_STEREO_EYE_INDEX_POST_VERTEX(input);

    half4 albedo = ToonAlbedo(input.uv);
#if defined(_ALPHATEST_ON)
    clip(albedo.a - _Cutoff);
#endif
#if defined(LOD_FADE_CROSSFADE)
    LODFadeCrossFade(input.positionCS);
#endif

    half3 normalWS = NormalizeNormalPerPixel(input.normalWS);
    float3 positionWS = input.positionWS;
    half3 viewDirWS = GetWorldSpaceNormalizeViewDir(positionWS);

#if defined(REQUIRES_VERTEX_SHADOW_COORD_INTERPOLATOR)
    float4 shadowCoord = input.shadowCoord;
#elif defined(MAIN_LIGHT_CALCULATE_SHADOWS)
    float4 shadowCoord = TransformWorldToShadowCoord(positionWS);
#else
    float4 shadowCoord = float4(0, 0, 0, 0);
#endif

    Light mainLight = GetMainLight(shadowCoord, positionWS, half4(1, 1, 1, 1));
    half lit = ToonLightAmount(normalWS, mainLight) * mainLight.distanceAttenuation;

    // Two tones: the base colour in light, the base colour times the shade colour in shade, both lit by the light's colour.
    half3 color = albedo.rgb * lerp(_ShadeColor.rgb, half3(1.0h, 1.0h, 1.0h), lit) * mainLight.color;

    // Flat ambient fill: the ambient probe's constant band, the same on every side.
    color += albedo.rgb * SampleSH(half3(0.0h, 0.0h, 0.0h)) * _AmbientStrength;

#if defined(_ADDITIONAL_LIGHTS)
    InputData inputData = (InputData)0;
    inputData.positionWS = positionWS;
    inputData.normalizedScreenSpaceUV = GetNormalizedScreenSpaceUV(input.positionCS);
    uint pixelLightCount = GetAdditionalLightsCount();

    #if USE_CLUSTER_LIGHT_LOOP
    [loop] for (uint directionalIndex = 0; directionalIndex < min(URP_FP_DIRECTIONAL_LIGHTS_COUNT, MAX_VISIBLE_LIGHTS); directionalIndex++)
    {
        Light directional = GetAdditionalLight(directionalIndex, positionWS, half4(1, 1, 1, 1));
        color += ToonAdditionalLight(albedo.rgb, normalWS, directional);
    }
    #endif

    LIGHT_LOOP_BEGIN(pixelLightCount)
        Light additional = GetAdditionalLight(lightIndex, positionWS, half4(1, 1, 1, 1));
        color += ToonAdditionalLight(albedo.rgb, normalWS, additional);
    LIGHT_LOOP_END
#endif

    // Rim: a hard band along the silhouette, weaker on the shade side.
    half fresnel = 1.0h - saturate(dot(normalWS, viewDirWS));
    half rim = ToonStep(fresnel, _RimThreshold, _RimSoftness) * lerp(_RimShadeStrength, 1.0h, lit);
    color += rim * _RimColor.rgb * _RimColor.a;

    // Toon specular: one hard highlight shape on the lit side. Black specular colour turns it off.
    half3 halfDir = SafeNormalize(float3(mainLight.direction) + float3(viewDirWS));
    half highlight = ToonStep(saturate(dot(normalWS, halfDir)), _SpecularThreshold, _SpecularSoftness) * lit;
    color += highlight * _SpecularColor.rgb * mainLight.color;

    color += _EmissionColor.rgb;
    color = MixFog(color, input.fogFactor);
    return half4(color, 1.0h);
}

#endif
