# Devlander URP Toon Shader: cel shading and outlines for Unity URP

A cel shader for Unity's Universal Render Pipeline (URP) with ink outlines: hard two-tone lighting with a per-material shade color, hard-edged cast shadows, a rim band, an optional toon specular, and inverted-hull outlines that keep the same on-screen width at any resolution. It includes a smooth-normal bake, so outlines stay unbroken on flat-shaded, hard-edged and skinned meshes.

## What it does

Lit shaders shade with gradients. Anime and comic looks need the opposite: one crisp edge between light and shade, a shade tone chosen per material (warm for skin, cool for cloth) rather than gray, and a dark ink line around the silhouette. This package does that in one URP shader, `Devlander/Toon`, that stays SRP Batcher compatible and cheap enough for handheld and mobile targets.

The usual inverted-hull outline tears open wherever a mesh has hard edges, because each copy of a split vertex is pushed along a different normal. `ToonOutlineNormals` bakes one smoothed direction per position into a spare UV channel. It stores the direction in each vertex's own tangent frame, so it bends with skinning and blend shapes.

## Features

- **Two-tone cel lighting** from the main light, with a narrow anti-aliased edge you can widen or move (`_ShadeThreshold`, `_ShadeSoftness`).
- **Per-material shade color** that multiplies the base color on the shade side.
- **Hard cast shadows**: URP's soft shadow sampling is cut to the same crisp edge, so shadows land as flat shapes without jaggies.
- **Flat ambient fill** from the ambient probe's constant band, so the shade side stays one color.
- **Rim band** and **toon specular** (one hard highlight shape, for hair or eyes), both optional.
- **Ink outlines** with a constant on-screen width (pixels on a 1080-line screen), tinted from the base color. Width 0 turns the outline pass off per material.
- **Smooth outline normals** for flat-shaded, hard-edged and skinned meshes (`ToonOutlineNormals`).
- **Comic controls, all off by default:** one to three hard light steps between shade and light (`_ShadeSteps`), point and spot lights in hard rings instead of a gradient (`_AdditionalLightSteps`), readable-dark floors that keep dim scenes from going black (`_ShadeFloor`, `_LitFloor`), and screen-space halftone dots in the shade that keep their size at any resolution (`_TOON_HALFTONE` variant, so materials without it don't pay for it).
- **Bloom-safe output:** the lit pass never writes a NaN, an infinity or a value above 64, so one bad pixel can't spread into a black frame under bloom.
- Forward, Forward+ and Deferred (drawn forward-only), additional lights, SRP Batcher, GPU instancing, LOD cross-fade, fog, shadow caster, depth and depth-normals passes.
- Property names match URP Lit (`_BaseMap`, `_BaseColor`, `_Cutoff`, `_EmissionColor`, `_Cull`), so converted materials and `MaterialPropertyBlock` tints keep working.

## Installation

Add the package to `Packages/manifest.json` by Git URL, pinned to a release tag:

```json
{
  "dependencies": {
    "com.devlander.urp-toon": "https://github.com/Devlander-Software/urp-toon-shader.git#v0.2.0"
  }
}
```

Or open **Window > Package Manager**, choose **+ > Install package from git URL**, and enter `https://github.com/Devlander-Software/urp-toon-shader.git#v0.2.0`. Releases are listed under the repository's tags and in `CHANGELOG.md`.

The repository is private, so Git has to be able to sign in to GitHub wherever Unity resolves packages. On a workstation with the GitHub CLI, `gh auth setup-git` does that. In CI, give the Unity step a token that can read this repository (GameCI's `gitPrivateToken` input, for example).

To run the package's tests in your project, add it to `testables` in the same manifest:

```json
"testables": ["com.devlander.urp-toon"]
```

It needs URP 17.5 (Unity 6.5). The shader uses URP's cluster light loop (`_CLUSTER_LIGHT_LOOP`), which older URP versions name differently.

## Quick start

1. Create a material on **Devlander/Toon** and set its Base Map and Base Color.
2. Pick a Shade Color: try `(0.86, 0.6, 0.58)` for skin and `(0.7, 0.66, 0.84)` for cloth.
3. Set Outline Width (pixels on a 1080p screen). 1.5 to 2.5 suits characters.
4. For flat-shaded or hard-edged models, bake outline normals on import:

```csharp
using Devlander.UrpToon;
using UnityEditor;
using UnityEngine;

sealed class ToonModelImport : AssetPostprocessor
{
    void OnPostprocessModel(GameObject root)
    {
        if (assetPath.StartsWith("Assets/Characters/")) ToonOutlineNormals.BakeAll(root);
    }
}
```

5. Light the scene with one directional light and a flat ambient color (Lighting > Environment > Source: Color).

To set materials from code, use `ToonMaterial.Apply`:

```csharp
ToonStyle skin = ToonStyle.Default;
skin.shadeColor = new Color(0.86f, 0.6f, 0.58f);
skin.outlineWidth = 1.6f;
ToonMaterial.Apply(material, skin);
```

## Common use cases

- **Fighting and action games** with an orbiting camera. Keep the key light at a fixed angle to the camera, so shade edges don't sweep across characters as the camera turns.
- **Low-poly or faceted models.** Import with smoothed normals, or keep the facets for the shading and still get a clean outline from the bake.
- **Mobile and handheld.** There's one lit pass plus one outline pass per inked material, with no screen-space effects. Turn off the outline (width 0) on small parts and props.
- **Comic-book shooters and dusk scenes.** Ink drawn on the texture instead of an outline pass, three tones, hard lamp pools and halftone in the shade, readable at night:

```csharp
ToonStyle page = ToonStyle.Default;
page.outlineWidth = 0f;          // ink lives on the texture
page.shadeColor = new Color(0.9f, 0.87f, 0.88f);
page.shadeThreshold = 0.6f;
page.shadeSteps = 2;
page.additionalLightSteps = 3;
page.shadeFloor = 0.32f;
page.litFloor = 0.78f;
page.halftoneStrength = 0.35f;
ToonMaterial.Apply(material, page);
```

## API reference

| Member | What it does |
| --- | --- |
| `ToonMaterial.ShaderName` | `"Devlander/Toon"`. |
| `ToonMaterial.FindShader()` | The shader. Throws if it's missing, so build steps can't fall back to another look without you noticing. |
| `ToonMaterial.Apply(material, style)` | Writes a `ToonStyle` to a material and turns the outline pass on or off to match its width. |
| `ToonMaterial.SetOutlineWidth(material, pixels)` | Sets the outline width. 0 also turns off the outline pass (LightMode `SRPDefaultUnlit`). |
| `ToonMaterial.SetHalftone(material, strength)` | Sets the halftone strength. 0 also turns off the halftone variant (`ToonMaterial.HalftoneKeyword`). |
| `ToonMaterial.IsToon(material)` | Whether a material uses the shader. |
| `ToonStyle` | A serializable look: shade color, threshold and softness, cast-shadow strength, ambient fill, rim, specular, outline color, width and base-color tint. `ToonStyle.Default` matches the shader's defaults. |
| `ToonOutlineNormals.BakeAll(root)` | Bakes every distinct mesh under a GameObject (MeshFilter and SkinnedMeshRenderer). Returns how many it baked. |
| `ToonOutlineNormals.Bake(mesh)` | Bakes one mesh into UV channel 7. Computes tangents if the mesh has none. Returns false without normals, or without UVs when tangents are needed. |

Shader properties: `_BaseMap`, `_BaseColor`, `_ShadeColor`, `_ShadeThreshold`, `_ShadeSoftness`, `_ReceiveShadowStrength`, `_AmbientStrength`, `_RimColor` (alpha is strength), `_RimThreshold`, `_RimSoftness`, `_RimShadeStrength`, `_SpecularColor`, `_SpecularThreshold`, `_SpecularSoftness`, `_OutlineColor`, `_OutlineWidth`, `_OutlineBaseColorMix`, `_OutlineDepthOffset`, `_EmissionColor`, `_AlphaClip` and `_Cutoff`, `_Cull`, and the comic controls `_ShadeSteps`, `_ShadeStepSpacing`, `_AdditionalLightSteps`, `_ShadeFloor`, `_LitFloor`, `_Halftone` (toggle), `_HalftoneStrength`, `_HalftoneDensity`, `_HalftoneColor`.

## Compatibility

- Unity 6.5 (6000.5.4f1) with URP 17.5.0: tested.
- Forward, Forward+ and Deferred rendering paths. In Deferred, the shader draws in the forward-only pass, like URP Complex Lit.
- Not supported: screen-space ambient occlusion (the shader ignores it on purpose), lightmaps, light cookies, normal maps.
- The bake uses UV channel 7. Meshes that already use it for something else will lose that data.

## Troubleshooting

- **The outline has gaps at hard edges.** The mesh wasn't baked. Call `ToonOutlineNormals.Bake` on it, and make sure the import keeps tangents (Calculate Mikk).
- **The outline shows through the surface in tight creases.** Raise `_OutlineDepthOffset` a little (in metres), or lower the width.
- **The shade edge is jagged across polygons.** The mesh is flat-shaded. Import its normals with Calculate and a smoothing angle (60 to 80 degrees), or smooth them in your DCC tool.
- **Shadows look stepped or noisy.** Turn on soft shadows in the URP asset. The shader cuts the soft edge into a crisp one.
- **Everything is too dark or flat.** The shader adds the ambient probe's flat color times `_AmbientStrength`. Set the scene's environment lighting to a color, or raise the main light's intensity. For scenes that are meant to be dim, set `_ShadeFloor` and `_LitFloor` so flat color stays readable.
- **The frame goes black when bloom is on.** Something wrote a NaN or a huge value. Since 0.2.0 this shader can't; check the other shaders in view.
- **`Shader.Find("Devlander/Toon")` returns null in a player build.** Nothing in the build references the shader. Reference a material that uses it, or add the shader to Always Included Shaders.

## Contributing

Report bugs and request features in this repository's [issues](https://github.com/Devlander-Software/urp-toon-shader/issues).

1. Run the EditMode tests (`Devlander.UrpToon.Editor.Tests`) with `TestProject~/run-tests.sh`. The script builds a throwaway URP host project outside the package and prints a summary.
2. Attach a before-and-after render for any change to how the shader looks.
3. Keep public API changes backward compatible where you can, update this README and `CHANGELOG.md`, and follow Semantic Versioning. A release is a `vX.Y.Z` tag on `main` that matches `version` in `package.json`.

## License

MIT. See [LICENSE.md](LICENSE.md).
