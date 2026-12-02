// Devlander URP Toon: the ink outline. An inverted hull: the mesh is drawn again with front faces culled,
// pushed out along its normals by a fixed number of screen pixels, so only a rim shows around the silhouette.
//
// Flat-shaded or hard-edged meshes split their vertices, and pushing each copy along its own face normal tears
// the hull open at every hard edge. ToonOutlineNormals (Editor) bakes one smoothed normal per position into
// TEXCOORD7, stored in each vertex's own tangent frame so it bends with skinning and blend shapes. A mesh without
// the bake reads zero there and falls back to its vertex normal.

#ifndef DEVLANDER_TOON_OUTLINE_PASS_INCLUDED
#define DEVLANDER_TOON_OUTLINE_PASS_INCLUDED

#if defined(LOD_FADE_CROSSFADE)
    #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/LODCrossFade.hlsl"
#endif

// Outline widths are measured on a screen this many pixels tall, so a line keeps its proportion at any resolution.
#define TOON_OUTLINE_REFERENCE_HEIGHT 1080.0

struct OutlineAttributes
{
    float4 positionOS : POSITION;
    float3 normalOS : NORMAL;
    float4 tangentOS : TANGENT;
    float2 uv : TEXCOORD0;
    float3 outlineNormalTS : TEXCOORD7;
    UNITY_VERTEX_INPUT_INSTANCE_ID
};

struct OutlineVaryings
{
    float4 positionCS : SV_POSITION;
    float2 uv : TEXCOORD0;
    half fogFactor : TEXCOORD1;
    UNITY_VERTEX_INPUT_INSTANCE_ID
    UNITY_VERTEX_OUTPUT_STEREO
};

// The direction the hull grows in object space: the baked smooth normal, or the vertex normal without a bake.
float3 ToonOutlineNormalOS(OutlineAttributes input)
{
    float3 encoded = input.outlineNormalTS;
    if (dot(encoded, encoded) < 0.25)
        return input.normalOS;

    float3 normal = input.normalOS;
    float3 tangent = input.tangentOS.xyz;
    float3 bitangent = cross(normal, tangent) * (input.tangentOS.w < 0.0 ? -1.0 : 1.0);
    return encoded.x * tangent + encoded.y * bitangent + encoded.z * normal;
}

OutlineVaryings ToonOutlineVertex(OutlineAttributes input)
{
    OutlineVaryings output = (OutlineVaryings)0;
    UNITY_SETUP_INSTANCE_ID(input);
    UNITY_TRANSFER_INSTANCE_ID(input, output);
    UNITY_INITIALIZE_VERTEX_OUTPUT_STEREO(output);

    float3 positionWS = TransformObjectToWorld(input.positionOS.xyz);
    float3 normalWS = TransformObjectToWorldNormal(ToonOutlineNormalOS(input));
    float3 positionVS = TransformWorldToView(positionWS);
    float3 normalVS = TransformWorldToViewDir(normalWS, true);

    // World units covered by one pixel of the reference screen at this vertex's depth.
    float unitsPerPixel = unity_OrthoParams.w > 0.5
        ? 2.0 * unity_OrthoParams.y / TOON_OUTLINE_REFERENCE_HEIGHT
        : 2.0 * max(-positionVS.z, 0.0) / (abs(UNITY_MATRIX_P._m11) * TOON_OUTLINE_REFERENCE_HEIGHT);

    // Grow across the screen only. Normals facing the camera barely move, so the hull stays behind the surface;
    // normals on the silhouette move the full width.
    positionVS.xy += normalVS.xy * (_OutlineWidth * unitsPerPixel);
    // A little away from the camera, so the hull never pokes through the surface it outlines.
    positionVS.z -= _OutlineDepthOffset;

    output.positionCS = TransformWViewToHClip(positionVS);
    output.uv = TRANSFORM_TEX(input.uv, _BaseMap);
    output.fogFactor = ComputeFogFactor(output.positionCS.z);
    return output;
}

half4 ToonOutlineFragment(OutlineVaryings input) : SV_Target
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

    // Ink takes a little of the colour it outlines, so skin gets a warm line and cloth a line in its own hue.
    half3 color = _OutlineColor.rgb * lerp(half3(1.0h, 1.0h, 1.0h), albedo.rgb, _OutlineBaseColorMix);
    color = MixFog(color, input.fogFactor);
    return half4(color, 1.0h);
}

#endif
