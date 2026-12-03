// Devlander URP Toon: cel shading with ink outlines for the Universal Render Pipeline.
//
// - Two-tone lighting: the main light is cut into light and shade with a narrow anti-aliased edge; the shade side
//   multiplies the base colour by a per-material shade colour (warm for skin, cool for cloth) instead of going grey.
// - Cast shadows land with the same hard edge. Ambient is one flat fill, not a gradient.
// - A hard rim band, an optional hard specular shape (hair, eyes), and emission.
// - Ink outlines from an inverted hull with a constant on-screen width, using baked smooth normals when the mesh
//   has them (see ToonOutlineNormals) so hard-edged and flat-shaded meshes keep an unbroken line.
// - Forward, Forward+ and Deferred (drawn forward-only), SRP Batcher, GPU instancing, LOD cross-fade, fog.
//
// Property names follow URP Lit where they mean the same thing (_BaseMap, _BaseColor, _Cutoff, _EmissionColor, _Cull),
// so materials converted from Lit and MaterialPropertyBlock tints written for Lit keep working.

Shader "Devlander/Toon"
{
    Properties
    {
        [MainTexture] _BaseMap ("Base Map", 2D) = "white" {}
        [MainColor] _BaseColor ("Base Color", Color) = (1, 1, 1, 1)

        [Header(Cel Shading)]
        _ShadeColor ("Shade Color (multiplies the base color in shade)", Color) = (0.72, 0.66, 0.84, 1)
        _ShadeThreshold ("Shade Threshold (0.5 = where light grazes)", Range(0, 1)) = 0.5
        _ShadeSoftness ("Shade Edge Softness", Range(0.001, 0.5)) = 0.02
        _ReceiveShadowStrength ("Cast Shadow Strength", Range(0, 1)) = 1
        _AmbientStrength ("Ambient Fill", Range(0, 1)) = 0.2

        [Header(Light Steps)]
        [IntRange] _ShadeSteps ("Light Steps (1 is two-tone)", Range(1, 3)) = 1
        _ShadeStepSpacing ("Step Spacing (half-Lambert)", Range(0.02, 0.5)) = 0.25
        [IntRange] _AdditionalLightSteps ("Additional Light Rings (0 is smooth falloff)", Range(0, 6)) = 0

        [Header(Readable Dark)]
        _ShadeFloor ("Shade Floor (minimum light in shade, 0 is off)", Range(0, 1)) = 0
        _LitFloor ("Lit Floor (minimum light in light, 0 is off)", Range(0, 1.5)) = 0

        [Header(Halftone)]
        [Toggle(_TOON_HALFTONE)] _Halftone ("Halftone Dots In Shade", Float) = 0
        _HalftoneStrength ("Halftone Strength", Range(0, 1)) = 0.35
        _HalftoneDensity ("Halftone Dots Per Screen Height", Range(40, 400)) = 170
        _HalftoneColor ("Halftone Ink", Color) = (0.22, 0.19, 0.18, 1)

        [Header(Rim Light)]
        _RimColor ("Rim Color (alpha is strength)", Color) = (1, 1, 1, 0)
        _RimThreshold ("Rim Threshold", Range(0, 1)) = 0.72
        _RimSoftness ("Rim Edge Softness", Range(0.001, 0.5)) = 0.04
        _RimShadeStrength ("Rim Strength In Shade", Range(0, 1)) = 0.35

        [Header(Toon Specular)]
        [HDR] _SpecularColor ("Specular Color (black is off)", Color) = (0, 0, 0, 1)
        _SpecularThreshold ("Specular Threshold", Range(0.5, 1)) = 0.96
        _SpecularSoftness ("Specular Edge Softness", Range(0.001, 0.2)) = 0.01

        [Header(Outline)]
        _OutlineColor ("Outline Color", Color) = (0.1, 0.08, 0.12, 1)
        _OutlineWidth ("Outline Width (pixels on a 1080p screen)", Range(0, 8)) = 2
        _OutlineBaseColorMix ("Outline Tint From Base Color", Range(0, 1)) = 0.35
        _OutlineDepthOffset ("Outline Depth Offset (metres)", Range(0, 0.05)) = 0.002

        [Header(Emission)]
        [HDR] _EmissionColor ("Emission", Color) = (0, 0, 0, 1)

        [Header(Surface)]
        [Toggle(_ALPHATEST_ON)] _AlphaClip ("Alpha Clip", Float) = 0
        _Cutoff ("Alpha Cutoff", Range(0, 1)) = 0.5
        [Enum(UnityEngine.Rendering.CullMode)] _Cull ("Cull", Float) = 2
    }

    SubShader
    {
        Tags
        {
            "RenderType" = "Opaque"
            "RenderPipeline" = "UniversalPipeline"
            "Queue" = "Geometry"
            "IgnoreProjector" = "True"
        }
        LOD 300

        Pass
        {
            Name "ToonForward"
            Tags { "LightMode" = "UniversalForwardOnly" }
            Cull [_Cull]
            ZWrite On
            ZTest LEqual

            HLSLPROGRAM
            #pragma target 3.0
            #pragma vertex ToonForwardVertex
            #pragma fragment ToonForwardFragment

            #pragma shader_feature_local _ALPHATEST_ON
            #pragma shader_feature_local_fragment _TOON_HALFTONE

            #pragma multi_compile _ _MAIN_LIGHT_SHADOWS _MAIN_LIGHT_SHADOWS_CASCADE _MAIN_LIGHT_SHADOWS_SCREEN
            #pragma multi_compile _ _ADDITIONAL_LIGHTS
            #pragma multi_compile _ _CLUSTER_LIGHT_LOOP
            #pragma multi_compile_fragment _ _SHADOWS_SOFT
            #pragma multi_compile_fragment _ _SHADOWS_SOFT_LOW _SHADOWS_SOFT_MEDIUM _SHADOWS_SOFT_HIGH
            #pragma multi_compile _ LOD_FADE_CROSSFADE
            #include_with_pragmas "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Fog.hlsl"
            #pragma multi_compile_instancing

            #include "Packages/com.devlander.urp-toon/Runtime/Shaders/ToonInput.hlsl"
            #include "Packages/com.devlander.urp-toon/Runtime/Shaders/ToonForwardPass.hlsl"
            ENDHLSL
        }

        // Drawn with the opaque objects (URP draws SRPDefaultUnlit passes alongside the forward pass).
        Pass
        {
            Name "ToonOutline"
            Tags { "LightMode" = "SRPDefaultUnlit" }
            Cull Front
            ZWrite On
            ZTest LEqual

            HLSLPROGRAM
            #pragma target 3.0
            #pragma vertex ToonOutlineVertex
            #pragma fragment ToonOutlineFragment

            #pragma shader_feature_local _ALPHATEST_ON
            #pragma multi_compile _ LOD_FADE_CROSSFADE
            #include_with_pragmas "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Fog.hlsl"
            #pragma multi_compile_instancing

            #include "Packages/com.devlander.urp-toon/Runtime/Shaders/ToonInput.hlsl"
            #include "Packages/com.devlander.urp-toon/Runtime/Shaders/ToonOutlinePass.hlsl"
            ENDHLSL
        }

        Pass
        {
            Name "ShadowCaster"
            Tags { "LightMode" = "ShadowCaster" }
            ZWrite On
            ZTest LEqual
            ColorMask 0
            Cull [_Cull]

            HLSLPROGRAM
            #pragma target 2.0
            #pragma vertex ShadowPassVertex
            #pragma fragment ShadowPassFragment

            #pragma shader_feature_local _ALPHATEST_ON
            #pragma multi_compile _ LOD_FADE_CROSSFADE
            #pragma multi_compile_vertex _ _CASTING_PUNCTUAL_LIGHT_SHADOW
            #pragma multi_compile_instancing

            #include "Packages/com.devlander.urp-toon/Runtime/Shaders/ToonInput.hlsl"
            #include "Packages/com.unity.render-pipelines.universal/Shaders/ShadowCasterPass.hlsl"
            ENDHLSL
        }

        Pass
        {
            Name "DepthOnly"
            Tags { "LightMode" = "DepthOnly" }
            ZWrite On
            ColorMask R
            Cull [_Cull]

            HLSLPROGRAM
            #pragma target 2.0
            #pragma vertex DepthOnlyVertex
            #pragma fragment DepthOnlyFragment

            #pragma shader_feature_local _ALPHATEST_ON
            #pragma multi_compile _ LOD_FADE_CROSSFADE
            #pragma multi_compile_instancing

            #include "Packages/com.devlander.urp-toon/Runtime/Shaders/ToonInput.hlsl"
            #include "Packages/com.unity.render-pipelines.universal/Shaders/DepthOnlyPass.hlsl"
            ENDHLSL
        }

        Pass
        {
            Name "DepthNormalsOnly"
            Tags { "LightMode" = "DepthNormalsOnly" }
            ZWrite On
            Cull [_Cull]

            HLSLPROGRAM
            #pragma target 2.0
            #pragma vertex DepthNormalsVertex
            #pragma fragment DepthNormalsFragment

            #pragma shader_feature_local _ALPHATEST_ON
            #pragma multi_compile_fragment _ _GBUFFER_NORMALS_OCT
            #include_with_pragmas "Packages/com.unity.render-pipelines.universal/ShaderLibrary/RenderingLayers.hlsl"
            #pragma multi_compile _ LOD_FADE_CROSSFADE
            #pragma multi_compile_instancing

            #include "Packages/com.devlander.urp-toon/Runtime/Shaders/ToonInput.hlsl"
            #include "Packages/com.unity.render-pipelines.universal/Shaders/DepthNormalsPass.hlsl"
            ENDHLSL
        }
    }

    FallBack "Hidden/Universal Render Pipeline/FallbackError"
}
