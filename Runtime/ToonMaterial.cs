using System;
using UnityEngine;

namespace Devlander.UrpToon
{
    /// <summary>
    /// How a material on <see cref="ToonMaterial.ShaderName"/> looks: its shade tone, edges, rim, specular and outline.
    /// Serializable, so a project can keep its looks in a ScriptableObject or a table and apply them with
    /// <see cref="ToonMaterial.Apply"/>.
    /// </summary>
    [Serializable]
    public struct ToonStyle
    {
        [Tooltip("Multiplies the base colour on the shade side. Warm for skin, cool for cloth.")]
        public Color shadeColor;
        [Range(0f, 1f), Tooltip("Where light turns to shade, on a half-Lambert scale: 0.5 is where the light grazes the surface.")]
        public float shadeThreshold;
        [Range(0.001f, 0.5f), Tooltip("Width of the light-to-shade edge. Small is crisp.")]
        public float shadeSoftness;
        [Range(0f, 1f), Tooltip("How much cast shadows darken the surface to the shade tone.")]
        public float receiveShadowStrength;
        [Range(0f, 1f), Tooltip("Flat ambient fill added on both sides.")]
        public float ambientStrength;

        [Range(1, 3), Tooltip("Hard light steps between shade and full light. 1 is the classic two-tone.")]
        public int shadeSteps;
        [Range(0.02f, 0.5f), Tooltip("Half-Lambert distance between steps when there is more than one.")]
        public float shadeStepSpacing;
        [Range(0, 6), Tooltip("Additional (point, spot) lights arrive in this many hard rings. 0 keeps the smooth falloff.")]
        public int additionalLightSteps;
        [Range(0f, 1f), Tooltip("Minimum light on the shade side, tinted by the shade colour. For dim scenes; 0 is off.")]
        public float shadeFloor;
        [Range(0f, 1.5f), Tooltip("Minimum light on the lit side. For dim scenes; 0 is off.")]
        public float litFloor;

        [Range(0f, 1f), Tooltip("Screen-space halftone dots in the shade. 0 turns the halftone variant off.")]
        public float halftoneStrength;
        [Range(40f, 400f), Tooltip("Halftone dots per screen height, so the dots keep their size at any resolution.")]
        public float halftoneDensity;
        [Tooltip("Colour the dots multiply the shade by.")]
        public Color halftoneColor;

        [Tooltip("Rim band colour; alpha is its strength (0 is off).")]
        public Color rimColor;
        [Range(0f, 1f)] public float rimThreshold;
        [Range(0.001f, 0.5f)] public float rimSoftness;
        [Range(0f, 1f), Tooltip("Rim strength on the shade side, relative to the lit side.")]
        public float rimShadeStrength;

        [Tooltip("Hard highlight colour. Black is off.")]
        public Color specularColor;
        [Range(0.5f, 1f)] public float specularThreshold;
        [Range(0.001f, 0.2f)] public float specularSoftness;

        public Color outlineColor;
        [Range(0f, 8f), Tooltip("Outline width in pixels on a 1080-line screen. 0 turns the outline pass off.")]
        public float outlineWidth;
        [Range(0f, 1f), Tooltip("How much of the base colour the ink takes.")]
        public float outlineBaseColorMix;

        /// <summary>
        /// The shader's defaults: a cool shade tone, a crisp two-tone edge, no rim or specular, a 2-pixel outline, and
        /// the comic controls (extra steps, light rings, floors, halftone) off.
        /// </summary>
        public static ToonStyle Default => new ToonStyle
        {
            shadeColor = new Color(0.72f, 0.66f, 0.84f),
            shadeThreshold = 0.5f,
            shadeSoftness = 0.02f,
            receiveShadowStrength = 1f,
            ambientStrength = 0.2f,
            shadeSteps = 1,
            shadeStepSpacing = 0.25f,
            additionalLightSteps = 0,
            shadeFloor = 0f,
            litFloor = 0f,
            halftoneStrength = 0f,
            halftoneDensity = 170f,
            halftoneColor = new Color(0.22f, 0.19f, 0.18f),
            rimColor = new Color(1f, 1f, 1f, 0f),
            rimThreshold = 0.72f,
            rimSoftness = 0.04f,
            rimShadeStrength = 0.35f,
            specularColor = Color.black,
            specularThreshold = 0.96f,
            specularSoftness = 0.01f,
            outlineColor = new Color(0.1f, 0.08f, 0.12f),
            outlineWidth = 2f,
            outlineBaseColorMix = 0.35f,
        };
    }

    /// <summary>Shader name, property IDs and setup helpers for materials on the Devlander/Toon shader.</summary>
    public static class ToonMaterial
    {
        public const string ShaderName = "Devlander/Toon";

        /// <summary>LightMode of the outline pass. URP draws it with the opaque objects, after the lit pass.</summary>
        public const string OutlinePass = "SRPDefaultUnlit";

        /// <summary>Keyword of the halftone variant. Materials without halftone don't pay for it.</summary>
        public const string HalftoneKeyword = "_TOON_HALFTONE";

        public static readonly int BaseMap = Shader.PropertyToID("_BaseMap");
        public static readonly int BaseColor = Shader.PropertyToID("_BaseColor");
        public static readonly int ShadeColor = Shader.PropertyToID("_ShadeColor");
        public static readonly int ShadeThreshold = Shader.PropertyToID("_ShadeThreshold");
        public static readonly int ShadeSoftness = Shader.PropertyToID("_ShadeSoftness");
        public static readonly int ReceiveShadowStrength = Shader.PropertyToID("_ReceiveShadowStrength");
        public static readonly int AmbientStrength = Shader.PropertyToID("_AmbientStrength");
        public static readonly int ShadeSteps = Shader.PropertyToID("_ShadeSteps");
        public static readonly int ShadeStepSpacing = Shader.PropertyToID("_ShadeStepSpacing");
        public static readonly int AdditionalLightSteps = Shader.PropertyToID("_AdditionalLightSteps");
        public static readonly int ShadeFloor = Shader.PropertyToID("_ShadeFloor");
        public static readonly int LitFloor = Shader.PropertyToID("_LitFloor");
        public static readonly int Halftone = Shader.PropertyToID("_Halftone");
        public static readonly int HalftoneStrength = Shader.PropertyToID("_HalftoneStrength");
        public static readonly int HalftoneDensity = Shader.PropertyToID("_HalftoneDensity");
        public static readonly int HalftoneColor = Shader.PropertyToID("_HalftoneColor");
        public static readonly int RimColor = Shader.PropertyToID("_RimColor");
        public static readonly int RimThreshold = Shader.PropertyToID("_RimThreshold");
        public static readonly int RimSoftness = Shader.PropertyToID("_RimSoftness");
        public static readonly int RimShadeStrength = Shader.PropertyToID("_RimShadeStrength");
        public static readonly int SpecularColor = Shader.PropertyToID("_SpecularColor");
        public static readonly int SpecularThreshold = Shader.PropertyToID("_SpecularThreshold");
        public static readonly int SpecularSoftness = Shader.PropertyToID("_SpecularSoftness");
        public static readonly int OutlineColor = Shader.PropertyToID("_OutlineColor");
        public static readonly int OutlineWidth = Shader.PropertyToID("_OutlineWidth");
        public static readonly int OutlineBaseColorMix = Shader.PropertyToID("_OutlineBaseColorMix");
        public static readonly int EmissionColor = Shader.PropertyToID("_EmissionColor");

        /// <summary>The toon shader. Throws when it is missing, so a build step can't silently fall back to another look.</summary>
        public static Shader FindShader()
        {
            Shader shader = Shader.Find(ShaderName);
            if (shader == null)
                throw new InvalidOperationException(
                    $"Shader '{ShaderName}' was not found. Is com.devlander.urp-toon installed, and is the material or shader " +
                    "referenced by something in the build (Shader.Find only sees shaders that ship)?");
            return shader;
        }

        public static bool IsToon(Material material) =>
            material != null && material.shader != null && material.shader.name == ShaderName;

        /// <summary>Writes every field of <paramref name="style"/> to <paramref name="material"/>.</summary>
        public static void Apply(Material material, in ToonStyle style)
        {
            if (material == null) throw new ArgumentNullException(nameof(material));
            material.SetColor(ShadeColor, style.shadeColor);
            material.SetFloat(ShadeThreshold, style.shadeThreshold);
            material.SetFloat(ShadeSoftness, style.shadeSoftness);
            material.SetFloat(ReceiveShadowStrength, style.receiveShadowStrength);
            material.SetFloat(AmbientStrength, style.ambientStrength);
            material.SetFloat(ShadeSteps, Mathf.Clamp(style.shadeSteps, 1, 3));
            material.SetFloat(ShadeStepSpacing, style.shadeStepSpacing);
            material.SetFloat(AdditionalLightSteps, Mathf.Clamp(style.additionalLightSteps, 0, 6));
            material.SetFloat(ShadeFloor, style.shadeFloor);
            material.SetFloat(LitFloor, style.litFloor);
            material.SetFloat(HalftoneDensity, style.halftoneDensity);
            material.SetColor(HalftoneColor, style.halftoneColor);
            SetHalftone(material, style.halftoneStrength);
            material.SetColor(RimColor, style.rimColor);
            material.SetFloat(RimThreshold, style.rimThreshold);
            material.SetFloat(RimSoftness, style.rimSoftness);
            material.SetFloat(RimShadeStrength, style.rimShadeStrength);
            material.SetColor(SpecularColor, style.specularColor);
            material.SetFloat(SpecularThreshold, style.specularThreshold);
            material.SetFloat(SpecularSoftness, style.specularSoftness);
            material.SetColor(OutlineColor, style.outlineColor);
            material.SetFloat(OutlineBaseColorMix, style.outlineBaseColorMix);
            SetOutlineWidth(material, style.outlineWidth);
        }

        /// <summary>Sets the halftone strength. 0 also turns the halftone variant off.</summary>
        public static void SetHalftone(Material material, float strength)
        {
            if (material == null) throw new ArgumentNullException(nameof(material));
            float value = Mathf.Clamp01(strength);
            material.SetFloat(HalftoneStrength, value);
            material.SetFloat(Halftone, value > 0f ? 1f : 0f);
            if (value > 0f) material.EnableKeyword(HalftoneKeyword);
            else material.DisableKeyword(HalftoneKeyword);
        }

        /// <summary>
        /// Sets the outline width in pixels on a 1080-line screen. 0 also turns the outline pass off, so small parts
        /// (eyes, teeth) and props that need no ink cost no extra draw.
        /// </summary>
        public static void SetOutlineWidth(Material material, float pixels)
        {
            if (material == null) throw new ArgumentNullException(nameof(material));
            float width = Mathf.Max(0f, pixels);
            material.SetFloat(OutlineWidth, width);
            material.SetShaderPassEnabled(OutlinePass, width > 0f);
        }
    }
}
