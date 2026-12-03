# Changelog

## 0.2.0 (2026-12-03)

Comic controls for dim, comic-book scenes. Every new control defaults to off, so 0.1.0 materials look the same.

- Light steps: `_ShadeSteps` (1 to 3) and `_ShadeStepSpacing` add hard steps between shade and full light. 1 is the two-tone look.
- Additional light rings: `_AdditionalLightSteps` (0 to 6) cuts point and spot light falloff into hard rings. 0 keeps the smooth falloff.
- Readable-dark floors: `_ShadeFloor` (tinted by the shade color) and `_LitFloor` set the minimum light on each side.
- Halftone: screen-space dots in the shade (`_Halftone` toggle, `_HalftoneStrength`, `_HalftoneDensity`, `_HalftoneColor`) in a `_TOON_HALFTONE` variant. `ToonMaterial.SetHalftone` turns the variant on and off.
- `ToonStyle` and `ToonMaterial.Apply` cover the new controls.
- Fixed: the lit pass could hand a NaN or a half-float overflow to post-processing, which bloom spreads into a black frame. Output is now finite and at most 64.
- Tests for the defaults, the new controls and the halftone variant's compile.

## 0.1.0 (2026-12-02)

First release. The package started embedded in ClassicFight and now lives in its own repository, under the MIT license. Install it by Git URL with the `v0.1.0` tag.

- `Devlander/Toon` shader for URP 17.5: two-tone cel lighting with a per-material shade color, hard cast shadows, flat ambient, rim band, toon specular, emission, and inverted-hull ink outlines with a constant on-screen width.
- `ToonOutlineNormals`: bakes smoothed outline directions into UV channel 7, in each vertex's tangent frame.
- `ToonMaterial` and `ToonStyle`: property IDs and material setup from code.
- EditMode tests for compilation, passes, material setup and the bake.
