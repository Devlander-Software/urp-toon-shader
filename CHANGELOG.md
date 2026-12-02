# Changelog

## 0.1.0 (2026-12-02)

First release. The package started embedded in ClassicFight and now lives in its own repository, under the MIT license. Install it by Git URL with the `v0.1.0` tag.

- `Devlander/Toon` shader for URP 17.5: two-tone cel lighting with a per-material shade color, hard cast shadows, flat ambient, rim band, toon specular, emission, and inverted-hull ink outlines with a constant on-screen width.
- `ToonOutlineNormals`: bakes smoothed outline directions into UV channel 7, in each vertex's tangent frame.
- `ToonMaterial` and `ToonStyle`: property IDs and material setup from code.
- EditMode tests for compilation, passes, material setup and the bake.
