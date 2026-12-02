using System;
using System.Collections.Generic;
using UnityEngine;

namespace Devlander.UrpToon
{
    /// <summary>
    /// Bakes the smooth normals the toon outline grows along. An inverted-hull outline pushes each vertex out along
    /// its normal; on a flat-shaded or hard-edged mesh the copies of a vertex point different ways and the hull tears
    /// open at every edge. This averages the face normals around each position and stores the result in UV channel
    /// <see cref="UvChannel"/>, written in the vertex's own tangent frame (tangent, bitangent, normal) so it turns with
    /// skinning and blend shapes the way the shader rebuilds it.
    /// <para>
    /// Call it on imported meshes from an <c>AssetPostprocessor.OnPostprocessModel</c>, or at runtime on meshes you
    /// build in code (the mesh must be readable). Shading keeps the mesh's own normals; only the outline uses these.
    /// </para>
    /// </summary>
    public static class ToonOutlineNormals
    {
        /// <summary>UV channel holding the baked direction (TEXCOORD7 in the shader).</summary>
        public const int UvChannel = 7;

        /// <summary>Positions closer than this are treated as one point when averaging.</summary>
        public const float DefaultWeldDistance = 0.0001f;

        /// <summary>Bakes every distinct mesh under <paramref name="root"/>, skinned or not. Returns how many it baked.</summary>
        public static int BakeAll(GameObject root, float weldDistance = DefaultWeldDistance)
        {
            if (root == null) throw new ArgumentNullException(nameof(root));
            var seen = new HashSet<Mesh>();
            int baked = 0;
            foreach (MeshFilter filter in root.GetComponentsInChildren<MeshFilter>(true))
                if (filter.sharedMesh != null && seen.Add(filter.sharedMesh) && Bake(filter.sharedMesh, weldDistance)) baked++;
            foreach (SkinnedMeshRenderer skinned in root.GetComponentsInChildren<SkinnedMeshRenderer>(true))
                if (skinned.sharedMesh != null && seen.Add(skinned.sharedMesh) && Bake(skinned.sharedMesh, weldDistance)) baked++;
            return baked;
        }

        /// <summary>
        /// Bakes <paramref name="mesh"/>. Computes tangents first if it has none. Returns false (and leaves the mesh
        /// alone) when it has no normals, or needs tangents but has no UVs to build them from.
        /// </summary>
        public static bool Bake(Mesh mesh, float weldDistance = DefaultWeldDistance)
        {
            if (mesh == null) throw new ArgumentNullException(nameof(mesh));
            Vector3[] vertices = mesh.vertices;
            Vector3[] normals = mesh.normals;
            if (vertices.Length == 0 || normals.Length != vertices.Length) return false;

            Vector4[] tangents = mesh.tangents;
            if (tangents.Length != vertices.Length)
            {
                if (mesh.uv.Length != vertices.Length) return false;
                mesh.RecalculateTangents();
                tangents = mesh.tangents;
            }

            float inverseWeld = 1f / Mathf.Max(weldDistance, 1e-7f);
            Dictionary<Vector3Int, Vector3> smooth = AngleWeightedNormals(mesh, vertices, inverseWeld);
            var encoded = new List<Vector3>(vertices.Length);
            for (int i = 0; i < vertices.Length; i++)
            {
                Vector3 normal = normals[i];
                Vector3 direction = smooth.TryGetValue(Cell(vertices[i], inverseWeld), out Vector3 sum) && sum.sqrMagnitude > 1e-12f
                    ? sum.normalized
                    : normal.normalized;
                encoded.Add(Encode(direction, normal, tangents[i]));
            }
            mesh.SetUVs(UvChannel, encoded);
            return true;
        }

        /// <summary>
        /// <paramref name="direction"/> as coefficients of (tangent, bitangent, normal), the frame the shader rebuilds
        /// from the skinned vertex. A degenerate frame encodes "use the vertex normal".
        /// </summary>
        public static Vector3 Encode(Vector3 direction, Vector3 normal, Vector4 tangent)
        {
            Vector3 t = tangent;
            Vector3 b = Bitangent(normal, tangent);
            var frame = new Matrix4x4(t, b, normal, new Vector4(0f, 0f, 0f, 1f));
            if (Mathf.Abs(frame.determinant) < 1e-6f) return new Vector3(0f, 0f, 1f);
            return frame.inverse.MultiplyVector(direction);
        }

        /// <summary>What the shader rebuilds from <paramref name="encoded"/> for a vertex with this normal and tangent.</summary>
        public static Vector3 Decode(Vector3 encoded, Vector3 normal, Vector4 tangent) =>
            encoded.x * (Vector3)tangent + encoded.y * Bitangent(normal, tangent) + encoded.z * normal;

        static Vector3 Bitangent(Vector3 normal, Vector4 tangent) =>
            Vector3.Cross(normal, tangent) * (tangent.w < 0f ? -1f : 1f);

        static Vector3Int Cell(Vector3 p, float inverseWeld) =>
            new Vector3Int(Mathf.RoundToInt(p.x * inverseWeld), Mathf.RoundToInt(p.y * inverseWeld), Mathf.RoundToInt(p.z * inverseWeld));

        // Face normals summed around each position, weighted by the corner angle so dense fans don't dominate.
        static Dictionary<Vector3Int, Vector3> AngleWeightedNormals(Mesh mesh, Vector3[] vertices, float inverseWeld)
        {
            var sums = new Dictionary<Vector3Int, Vector3>(vertices.Length);
            var triangles = new List<int>();
            for (int sub = 0; sub < mesh.subMeshCount; sub++)
            {
                if (mesh.GetTopology(sub) != MeshTopology.Triangles) continue;
                mesh.GetTriangles(triangles, sub);
                for (int t = 0; t + 2 < triangles.Count; t += 3)
                {
                    Vector3 a = vertices[triangles[t]], b = vertices[triangles[t + 1]], c = vertices[triangles[t + 2]];
                    Vector3 face = Vector3.Cross(b - a, c - a);
                    if (face.sqrMagnitude < 1e-20f) continue;
                    face.Normalize();
                    Add(sums, Cell(a, inverseWeld), face * Corner(b - a, c - a));
                    Add(sums, Cell(b, inverseWeld), face * Corner(c - b, a - b));
                    Add(sums, Cell(c, inverseWeld), face * Corner(a - c, b - c));
                }
            }
            return sums;
        }

        static float Corner(Vector3 u, Vector3 v) => Vector3.Angle(u, v) * Mathf.Deg2Rad;

        static void Add(Dictionary<Vector3Int, Vector3> sums, Vector3Int key, Vector3 value) =>
            sums[key] = sums.TryGetValue(key, out Vector3 sum) ? sum + value : value;
    }
}
