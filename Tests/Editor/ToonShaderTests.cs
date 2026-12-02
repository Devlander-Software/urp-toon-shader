using System.Collections.Generic;
using System.Linq;
using NUnit.Framework;
using UnityEditor;
using UnityEditor.Rendering;
using UnityEngine;

namespace Devlander.UrpToon.Tests
{
    public class ToonShaderTests
    {
        [Test]
        public void Shader_CompilesWithoutErrors()
        {
            Shader shader = ToonMaterial.FindShader();
            ShaderMessage[] errors = ShaderUtil.GetShaderMessages(shader)
                .Where(message => message.severity == ShaderCompilerMessageSeverity.Error)
                .ToArray();
            Assert.IsEmpty(errors, string.Join("\n", errors.Select(e => $"{e.file}:{e.line} {e.message}")));
            Assert.IsFalse(ShaderUtil.ShaderHasError(shader));
        }

        // Reads the shader's own SubShader. Shader.passCount and FindPassTagValue describe the active one, which is the
        // error fallback until URP has rendered once in the session (a batch EditMode run renders nothing).
        [Test]
        public void Shader_HasTheLitOutlineShadowAndDepthPasses()
        {
            ShaderData data = ShaderUtil.GetShaderData(ToonMaterial.FindShader());
            Assert.AreEqual(1, data.SerializedSubshaderCount);
            ShaderData.Subshader subshader = data.GetSerializedSubshader(0);
            var passes = new List<string>();
            for (int i = 0; i < subshader.PassCount; i++) passes.Add(subshader.GetPass(i).Name);

            CollectionAssert.AreEqual(new[] { "ToonForward", "ToonOutline", "ShadowCaster", "DepthOnly", "DepthNormalsOnly" }, passes);
        }

        [Test]
        public void SetOutlineWidth_Zero_TurnsTheOutlinePassOff()
        {
            var material = new Material(ToonMaterial.FindShader());
            try
            {
                ToonMaterial.SetOutlineWidth(material, 0f);
                Assert.IsFalse(material.GetShaderPassEnabled(ToonMaterial.OutlinePass));
                Assert.AreEqual(0f, material.GetFloat(ToonMaterial.OutlineWidth));

                ToonMaterial.SetOutlineWidth(material, 2.5f);
                Assert.IsTrue(material.GetShaderPassEnabled(ToonMaterial.OutlinePass));
                Assert.AreEqual(2.5f, material.GetFloat(ToonMaterial.OutlineWidth));
                Assert.IsTrue(material.GetShaderPassEnabled("UniversalForwardOnly"), "only the outline pass toggles");
            }
            finally
            {
                Object.DestroyImmediate(material);
            }
        }

        [Test]
        public void Apply_WritesEveryStyleField()
        {
            var material = new Material(ToonMaterial.FindShader());
            try
            {
                ToonStyle style = ToonStyle.Default;
                style.shadeColor = new Color(0.9f, 0.6f, 0.55f);
                style.shadeThreshold = 0.42f;
                style.rimColor = new Color(0.8f, 0.9f, 1f, 0.5f);
                style.outlineWidth = 3f;
                ToonMaterial.Apply(material, style);

                AssertColor(style.shadeColor, material.GetColor(ToonMaterial.ShadeColor));
                Assert.AreEqual(0.42f, material.GetFloat(ToonMaterial.ShadeThreshold), 1e-6f);
                AssertColor(style.rimColor, material.GetColor(ToonMaterial.RimColor));
                Assert.AreEqual(3f, material.GetFloat(ToonMaterial.OutlineWidth));
                Assert.IsTrue(ToonMaterial.IsToon(material));
            }
            finally
            {
                Object.DestroyImmediate(material);
            }
        }

        static void AssertColor(Color expected, Color actual)
        {
            Assert.AreEqual(expected.r, actual.r, 1e-4f, $"red of {actual}");
            Assert.AreEqual(expected.g, actual.g, 1e-4f, $"green of {actual}");
            Assert.AreEqual(expected.b, actual.b, 1e-4f, $"blue of {actual}");
            Assert.AreEqual(expected.a, actual.a, 1e-4f, $"alpha of {actual}");
        }

        // A flat-shaded cube splits each corner into three vertices with three different normals. Pushed along those,
        // the hull tears open at all twelve edges; the bake must give all three copies the corner's one diagonal.
        [Test]
        public void Bake_FlatShadedCube_GivesEveryCopyOfACornerTheSameDiagonal()
        {
            GameObject cube = GameObject.CreatePrimitive(PrimitiveType.Cube);
            Mesh mesh = Object.Instantiate(cube.GetComponent<MeshFilter>().sharedMesh);
            Object.DestroyImmediate(cube);
            try
            {
                Assert.IsTrue(ToonOutlineNormals.Bake(mesh));
                var encoded = new List<Vector3>();
                mesh.GetUVs(ToonOutlineNormals.UvChannel, encoded);
                Vector3[] vertices = mesh.vertices, normals = mesh.normals;
                Vector4[] tangents = mesh.tangents;
                Assert.AreEqual(vertices.Length, encoded.Count);

                for (int i = 0; i < vertices.Length; i++)
                {
                    Vector3 decoded = ToonOutlineNormals.Decode(encoded[i], normals[i], tangents[i]);
                    Vector3 diagonal = vertices[i].normalized;
                    Assert.Less(Vector3.Angle(decoded, diagonal), 0.5f, $"vertex {i} at {vertices[i]} grows along {decoded}");
                    Assert.GreaterOrEqual(encoded[i].sqrMagnitude, 0.25f, "an encoded direction must read as baked in the shader");
                }
            }
            finally
            {
                Object.DestroyImmediate(mesh);
            }
        }

        // The direction is stored in the vertex's own frame, so rotating the frame (what skinning does) rotates it too.
        [Test]
        public void Encode_FollowsTheFrameWhenItRotates()
        {
            Vector3 normal = Vector3.up;
            var tangent = new Vector4(1f, 0f, 0f, -1f);
            Vector3 direction = new Vector3(0.3f, 0.9f, -0.2f).normalized;
            Vector3 encoded = ToonOutlineNormals.Encode(direction, normal, tangent);

            Quaternion bend = Quaternion.Euler(35f, -70f, 20f);
            Vector3 bentTangent = bend * (Vector3)tangent;
            Vector3 decoded = ToonOutlineNormals.Decode(encoded, bend * normal, new Vector4(bentTangent.x, bentTangent.y, bentTangent.z, tangent.w));

            Assert.Less(Vector3.Angle(decoded, bend * direction), 0.01f);
        }

        [Test]
        public void Bake_MeshWithoutNormals_IsLeftAlone()
        {
            var mesh = new Mesh { vertices = new[] { Vector3.zero, Vector3.right, Vector3.up }, triangles = new[] { 0, 1, 2 } };
            try
            {
                Assert.IsFalse(ToonOutlineNormals.Bake(mesh));
                var encoded = new List<Vector3>();
                mesh.GetUVs(ToonOutlineNormals.UvChannel, encoded);
                Assert.IsEmpty(encoded);
            }
            finally
            {
                Object.DestroyImmediate(mesh);
            }
        }
    }
}
