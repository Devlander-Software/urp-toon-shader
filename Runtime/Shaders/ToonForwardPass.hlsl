// Devlander URP Toon: the lit pass. The main light is cut into two tones (light and shade) with a narrow
// anti-aliased edge, cast shadows arrive with the same hard edge, and the shade side takes the material's
// shade colour instead of going grey. Ambient is a flat fill, so the shade tone stays one flat colour.
// Optional comic controls, all off by default: extra light steps between shade and light, practical lights in
// hard rings, readable-dark floors for dim scenes, and screen-space halftone dots in the shade.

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

// One to three hard steps from shade (0) to full light (1). One step is the classic two-tone.
half ToonSteps(half halfLambert)
{
    half lit = ToonStep(halfLambert, _ShadeThreshold, _ShadeSoftness);
    UNITY_BRANCH if (_ShadeSteps > 1.5h)
    {
        lit += ToonStep(halfLambert, _ShadeThreshold + _ShadeStepSpacing, _ShadeSoftness);
        if (_ShadeSteps > 2.5h)
            lit += ToonStep(halfLambert, _ShadeThreshold + 2.0h * _ShadeStepSpacing, _ShadeSoftness);
        lit /= _ShadeSteps;
    }
    return lit;
}

// How lit a point is by one light: 0 in shade, 1 in light. Cast shadows use the same hard edge as the terminator.
half ToonLightAmount(half3 normalWS, Light light)
{
    half halfLambert = dot(normalWS, light.direction) * 0.5h + 0.5h;
    half lit = ToonSteps(halfLambert);
    half shadow = lerp(1.0h, ToonStep(light.shadowAttenuation, 0.5h, 0.15h), _ReceiveShadowStrength);
    return lit * shadow;
}

// Light from one additional light. With rings on, its falloff arrives in hard bands instead of a gradient.
half3 ToonAdditionalLight(half3 normalWS, Light light)
{
    half amount = ToonLightAmount(normalWS, light) * light.distanceAttenuation;
    UNITY_BRANCH if (_AdditionalLightSteps > 0.5h)
    {
        half x = saturate(amount) * _AdditionalLightSteps;
        half edge = smoothstep(1.0h - 2.0h * _ShadeSoftness, 1.0h, frac(x));
        amount = (floor(x) + edge) / _AdditionalLightSteps;
    }
    return light.color * amount;
}

// Screen-space dots on a 45-degree grid, larger where the shade is deeper. 1 on a dot, 0 between dots.
half ToonHalftone(float4 positionCS, half shade)
{
    float2 p = positionCS.xy / max(_ScreenParams.y, 1.0) * _HalftoneDensity;
    p = float2(p.x + p.y, p.y - p.x) * 0.70710678;
    half dist = length(frac(p) - 0.5);
    half radius = sqrt(saturate(shade)) * 0.55h;
    half aa = max(fwidth(dist), 1e-3h);
    return 1.0h - smoothstep(radius - aa, radius + aa, dist);
}

// Bloom turns a single NaN or half-float overflow into a black frame. The colour leaves finite and under 64.
// A bit test is used because fast-math compilers (Metal) may drop isnan().
half3 ToonSafeOutput(float3 color)
{
    uint3 bits = asuint(color) & 0x7fffffffu;
    bool3 bad = bits >= 0x7f800000u;
    color = float3(bad.x ? 0.0 : color.x, bad.y ? 0.0 : color.y, bad.z ? 0.0 : color.z);
    return (half3)clamp(color, 0.0, 64.0);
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
    half3 light = lerp(_ShadeColor.rgb, half3(1.0h, 1.0h, 1.0h), lit) * mainLight.color;

    // Flat ambient fill: the ambient probe's constant band, the same on every side.
    light += SampleSH(half3(0.0h, 0.0h, 0.0h)) * _AmbientStrength;

#if defined(_ADDITIONAL_LIGHTS)
    InputData inputData = (InputData)0;
    inputData.positionWS = positionWS;
    inputData.normalizedScreenSpaceUV = GetNormalizedScreenSpaceUV(input.positionCS);
    uint pixelLightCount = GetAdditionalLightsCount();

    #if USE_CLUSTER_LIGHT_LOOP
    [loop] for (uint directionalIndex = 0; directionalIndex < min(URP_FP_DIRECTIONAL_LIGHTS_COUNT, MAX_VISIBLE_LIGHTS); directionalIndex++)
    {
        Light directional = GetAdditionalLight(directionalIndex, positionWS, half4(1, 1, 1, 1));
        light += ToonAdditionalLight(normalWS, directional);
    }
    #endif

    LIGHT_LOOP_BEGIN(pixelLightCount)
        Light additional = GetAdditionalLight(lightIndex, positionWS, half4(1, 1, 1, 1));
        light += ToonAdditionalLight(normalWS, additional);
    LIGHT_LOOP_END
#endif

    // Readable dark: in a dim scene the shade and light tones never drop below their floors. 0 turns a floor off.
    light = max(light, lerp(_ShadeColor.rgb * _ShadeFloor, half3(_LitFloor, _LitFloor, _LitFloor), lit));
    half3 color = albedo.rgb * light;

#if defined(_TOON_HALFTONE)
    half shade = 1.0h - lit;
    color = lerp(color, color * _HalftoneColor.rgb, ToonHalftone(input.positionCS, shade) * _HalftoneStrength * step(0.001h, shade));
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
    return half4(ToonSafeOutput(color), 1.0h);
}

#endif
