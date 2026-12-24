// d8-christmas: puts the models of tools/christmas/models together and builds data/d8christmas.unity3d.
//   Unity -batchmode -quit -projectPath <project> -buildTarget Win64 -executeMethod XmasTool.All -xmasSrc <folder with the json and tex> -xmasAudio <folder>
using System;
using System.Collections.Generic;
using System.IO;
using System.Linq;
using UnityEditor;
using UnityEngine;
using UnityEngine.Rendering;

public static partial class XmasTool
{
    const string Root = "Assets/Xmas";
    static string Arg(string name, string other) { var a = Environment.GetCommandLineArgs(); int i = Array.IndexOf(a, name); return i >= 0 && i + 1 < a.Length ? a[i + 1] : other; }
    static string Src => Arg("-xmasSrc", "/tmp/xmas");
    static string Audio => Arg("-xmasAudio", "");
    static string Out => Path.Combine(Src, "bundle");

    [Serializable] public class SubD { public string mat; public int[] tri; }
    [Serializable] public class MeshD { public string name; public float[] pos, nor, uv, weight; public int[] bone; public SubD[] subs; }
    [Serializable] public class BoneD { public string name, parent; public float[] pos; }
    [Serializable] public class KeyD { public string bone; public float[] angle; }
    [Serializable] public class ClipD { public float length; public KeyD[] keys; public float[] lift; }
    [Serializable] public class DecoD { public string name; public MeshD[] lods; public float[] screens, boxes, capsules; }
    [Serializable] public class FileD { public MeshD[] meshes; public BoneD[] bones; public ClipD clip; public float[] team; public float aside; }

    static FileD Load(string name) => JsonUtility.FromJson<FileD>(File.ReadAllText(Path.Combine(Src, name + ".json")));

    public static void All() { Setup(); Import(); Build(); }

    // ------------------------------------------------------------------ project
    public static void Setup()
    {
        PlayerSettings.colorSpace = ColorSpace.Linear;
        PlayerSettings.SetUseDefaultGraphicsAPIs(BuildTarget.StandaloneWindows64, false);
        PlayerSettings.SetGraphicsAPIs(BuildTarget.StandaloneWindows64, new[] { GraphicsDeviceType.Direct3D11, GraphicsDeviceType.Vulkan });
        var gs = new SerializedObject(AssetDatabase.LoadAllAssetsAtPath("ProjectSettings/GraphicsSettings.asset")[0]);
        gs.FindProperty("m_FogStripping").intValue = 1;
        gs.FindProperty("m_FogKeepLinear").boolValue = true; gs.FindProperty("m_FogKeepExp").boolValue = true; gs.FindProperty("m_FogKeepExp2").boolValue = true;
        gs.FindProperty("m_InstancingStripping").intValue = 2;
        gs.ApplyModifiedPropertiesWithoutUndo();
        // The game finds the lights and the smoke of the air drop, and the part of a block that can be hit, by tag, and a tag is
        // a number: these are its 47th, 48th and 5th.
        var tm = new SerializedObject(AssetDatabase.LoadAllAssetsAtPath("ProjectSettings/TagManager.asset")[0]);
        var tags = tm.FindProperty("tags"); tags.arraySize = 48;
        for (int i = 0; i < 48; i++) tags.GetArrayElementAtIndex(i).stringValue = i == 46 ? "SupplyLit" : i == 47 ? "SupplySmoke" : i == 4 ? "T_Block" : "Unused" + i;
        tm.ApplyModifiedPropertiesWithoutUndo();
        AssetDatabase.SaveAssets();
    }

    // ------------------------------------------------------------------ textures and materials
    static readonly Dictionary<string, Material> mats = new Dictionary<string, Material>();

    static Texture2D Tex(string file, bool normal, bool linear, bool alpha = false, bool clamp = false, bool cut = false, int most = 0)
    {
        string src = Path.Combine(Src, "tex", file), dst = Root + "/tex/" + file;
        if (!File.Exists(src)) { Debug.LogError("[xmas] no texture " + src); return null; }
        Directory.CreateDirectory(Root + "/tex");
        File.Copy(src, dst, true);
        AssetDatabase.ImportAsset(dst, ImportAssetOptions.ForceUpdate);
        var ti = (TextureImporter)AssetImporter.GetAtPath(dst);
        ti.textureType = normal ? TextureImporterType.NormalMap : TextureImporterType.Default;
        ti.sRGBTexture = !linear && !normal; ti.anisoLevel = 6; ti.mipmapEnabled = true; ti.maxTextureSize = 4096;
        ti.streamingMipmaps = false;
        ti.alphaSource = alpha ? TextureImporterAlphaSource.FromInput : TextureImporterAlphaSource.None;
        if (clamp) ti.wrapMode = TextureWrapMode.Clamp;
        if (cut) { ti.mipMapsPreserveCoverage = true; ti.alphaTestReferenceValue = .40f; ti.alphaIsTransparency = false; }
        if (most > 0) ti.maxTextureSize = most;
        // Small to download: the picture files are packed once more and unpacked by the game while it loads them.
        ti.textureCompression = TextureImporterCompression.Compressed; ti.crunchedCompression = true; ti.compressionQuality = normal ? 88 : 86;
        ti.SaveAndReimport();
        return AssetDatabase.LoadAssetAtPath<Texture2D>(dst);
    }

    static Material Save(Material m)
    {
        Directory.CreateDirectory(Root + "/mat"); m.enableInstancing = true;
        AssetDatabase.CreateAsset(m, Root + "/mat/" + m.name + ".mat"); mats[m.name] = m;
        return m;
    }

    static Material Mat(string name)
    {
        if (mats.TryGetValue(name, out var m)) return m;
        m = new Material(Shader.Find("Standard")) { name = name };
        if (name.StartsWith("Bulb_"))
        {
            var c = name == "Bulb_Red" ? new Color(1, .06f, .035f) : name == "Bulb_Green" ? new Color(.06f, .85f, .17f) : name == "Bulb_Blue" ? new Color(.10f, .34f, 1) : new Color(1, .60f, .22f);
            m.color = c * 0.6f; m.SetFloat("_Glossiness", .7f); m.EnableKeyword("_EMISSION"); m.globalIlluminationFlags = MaterialGlobalIlluminationFlags.RealtimeEmissive;
            m.SetColor("_EmissionColor", c * (name == "Bulb_Warm" ? 3.2f : 3.8f));
            return Save(m);
        }
        if (name == "Bulbs")                                                    // four colors in one little picture: warm, red, green, blue
        {
            var t = new Texture2D(16, 4, TextureFormat.RGBA32, false) { name = "bulbs" }; var c = new[] { new Color(1, .60f, .22f), new Color(1, .06f, .035f), new Color(.06f, .85f, .17f), new Color(.10f, .34f, 1) };
            for (int y = 0; y < 4; y++) for (int x = 0; x < 16; x++) t.SetPixel(x, y, c[x / 4].gamma);
            t.Apply(); Directory.CreateDirectory(Root + "/tex"); File.WriteAllBytes(Root + "/tex/bulbs.png", t.EncodeToPNG()); AssetDatabase.ImportAsset(Root + "/tex/bulbs.png");
            var ti = (TextureImporter)AssetImporter.GetAtPath(Root + "/tex/bulbs.png"); ti.filterMode = FilterMode.Point; ti.mipmapEnabled = false; ti.textureCompression = TextureImporterCompression.Uncompressed; ti.wrapMode = TextureWrapMode.Clamp; ti.SaveAndReimport();
            var bt = AssetDatabase.LoadAssetAtPath<Texture2D>(Root + "/tex/bulbs.png"); m.mainTexture = bt; m.color = new Color(.6f, .6f, .6f); m.SetFloat("_Glossiness", .7f); m.EnableKeyword("_EMISSION"); m.SetTexture("_EmissionMap", bt); m.SetColor("_EmissionColor", Color.white * 1.55f);   // this shader reads it as a screen color: 1.55 is 2.6 times as bright as white
             m.globalIlluminationFlags = MaterialGlobalIlluminationFlags.RealtimeEmissive;
            return Save(m);
        }
        if (name == "Halo")                                                     // the glow round a lamp, in the four colors
        {
            const int n = 64; var t = new Texture2D(n * 4, n, TextureFormat.RGBA32, true) { name = "halo" }; var c = new[] { new Color(1, .56f, .20f), new Color(1, .10f, .05f), new Color(.10f, .85f, .22f), new Color(.14f, .38f, 1) };
            for (int y = 0; y < n; y++) for (int x = 0; x < n * 4; x++)
            {
                float u = (x % n + .5f) / n * 2 - 1, v = (y + .5f) / n * 2 - 1, r = Mathf.Sqrt(u * u + v * v), g = (.55f * Mathf.Exp(-r * r * 9) + .30f * Mathf.Exp(-r * 4.5f)) * Mathf.Clamp01((1 - r) * 2.2f); var k = c[x / n] * g; k.a = 1; t.SetPixel(x, y, k);
            }
            t.Apply(); Directory.CreateDirectory(Root + "/tex"); File.WriteAllBytes(Root + "/tex/halo.png", t.EncodeToPNG()); AssetDatabase.ImportAsset(Root + "/tex/halo.png");
            var hi = (TextureImporter)AssetImporter.GetAtPath(Root + "/tex/halo.png"); hi.wrapMode = TextureWrapMode.Clamp; hi.alphaSource = TextureImporterAlphaSource.None; hi.textureCompression = TextureImporterCompression.Uncompressed; hi.SaveAndReimport();
            mats.Remove(name); UnityEngine.Object.DestroyImmediate(m); m = new Material(Shader.Find("Legacy Shaders/Particles/Additive")) { name = name, mainTexture = AssetDatabase.LoadAssetAtPath<Texture2D>(Root + "/tex/halo.png") }; m.SetColor("_TintColor", new Color(.5f, .5f, .5f, .5f));
            return Save(m);
        }
        if (name == "Glass")
        {
            m.SetFloat("_Mode", 3); m.SetOverrideTag("RenderType", "Transparent"); m.SetInt("_SrcBlend", (int)BlendMode.One); m.SetInt("_DstBlend", (int)BlendMode.OneMinusSrcAlpha); m.SetInt("_ZWrite", 0); m.EnableKeyword("_ALPHAPREMULTIPLY_ON"); m.renderQueue = 3000;
            m.color = new Color(.80f, .82f, .78f, .10f); m.SetFloat("_Glossiness", .93f); m.SetFloat("_Metallic", 0);
            return Save(m);
        }
        if (name == "Fir")
        {
            m.SetFloat("_Mode", 1); m.SetOverrideTag("RenderType", "TransparentCutout"); m.EnableKeyword("_ALPHATEST_ON"); m.renderQueue = 2450; m.SetFloat("_Cutoff", .40f); m.SetFloat("_Glossiness", .22f); m.SetFloat("_Metallic", 0);
            m.mainTexture = Tex("Fir_a.png", false, false, true, true, true); m.SetTexture("_BumpMap", Tex("Fir_n.png", true, true, false, true, false, 1024)); m.EnableKeyword("_NORMALMAP");
            // the needles catch the light of the lamps between them
            m.EnableKeyword("_EMISSION"); m.globalIlluminationFlags = MaterialGlobalIlluminationFlags.RealtimeEmissive; m.SetTexture("_EmissionMap", m.mainTexture); m.SetColor("_EmissionColor", new Color(.95f, .85f, .55f) * .50f);
            return Save(m);
        }
        // the picture as sharp as somebody sees it, relief and gloss one step below
        int size = name == "Sleigh" || name == "PresentCrate" || name == "Santa" || name == "XmasKit" ? 2048 : name == "Traces" || name.StartsWith("Present_") || name == "SantaHat" || name == "BigCane" ? 512 : 1024;
        m.mainTexture = Tex(name + "_a.png", false, false, false, false, false, size);
        m.SetTexture("_BumpMap", Tex(name + "_n.png", true, true, false, false, false, name == "Reindeer" ? 1024 : size / 2)); m.EnableKeyword("_NORMALMAP");
        if (name == "Reindeer" || name == "Santa" || name == "Sleigh" || name == "XmasKit")   // they catch a little of their own lamps, so the night does not swallow them
        {
            m.EnableKeyword("_EMISSION"); m.globalIlluminationFlags = MaterialGlobalIlluminationFlags.RealtimeEmissive; m.SetTexture("_EmissionMap", m.mainTexture);
            m.SetColor("_EmissionColor", new Color(1, .78f, .52f) * (name == "Reindeer" ? .55f : name == "XmasKit" ? .45f : .30f));
        }
        m.SetTexture("_MetallicGlossMap", Tex(name + "_ms.png", false, true, true, false, false, size / 2)); m.EnableKeyword("_METALLICGLOSSMAP"); m.SetFloat("_GlossMapScale", 1);
        return Save(m);
    }

    static Material Spark()
    {
        if (mats.TryGetValue("Spark", out var m)) return m;
        const int n = 64; var t = new Texture2D(n, n, TextureFormat.RGBA32, true) { name = "spark" };
        for (int y = 0; y < n; y++) for (int x = 0; x < n; x++)
        {
            float u = (x + .5f) / n * 2 - 1, v = (y + .5f) / n * 2 - 1, r = Mathf.Sqrt(u * u + v * v);
            float glow = Mathf.Exp(-r * r * 14) + 0.55f * Mathf.Exp(-Mathf.Abs(u) * 26) * Mathf.Exp(-Mathf.Abs(v) * 3.6f) + 0.55f * Mathf.Exp(-Mathf.Abs(v) * 26) * Mathf.Exp(-Mathf.Abs(u) * 3.6f);
            glow = Mathf.Clamp01(glow) * Mathf.Clamp01((1 - r) * 4);
            t.SetPixel(x, y, new Color(glow, glow, glow, glow));
        }
        t.Apply(); Directory.CreateDirectory(Root + "/tex"); File.WriteAllBytes(Root + "/tex/spark.png", t.EncodeToPNG()); AssetDatabase.ImportAsset(Root + "/tex/spark.png");
        m = new Material(Shader.Find("Legacy Shaders/Particles/Additive")) { name = "Spark", mainTexture = AssetDatabase.LoadAssetAtPath<Texture2D>(Root + "/tex/spark.png") };
        m.SetColor("_TintColor", new Color(.5f, .5f, .5f, .5f));
        return Save(m);
    }

    // ------------------------------------------------------------------ meshes
    static Mesh MakeMesh(MeshD d, out Material[] ms)
    {
        int n = d.pos.Length / 3; var v = new Vector3[n]; var no = new Vector3[n]; var uv = new Vector2[n];
        for (int i = 0; i < n; i++) { v[i] = new Vector3(d.pos[i * 3], d.pos[i * 3 + 1], d.pos[i * 3 + 2]); no[i] = new Vector3(d.nor[i * 3], d.nor[i * 3 + 1], d.nor[i * 3 + 2]); uv[i] = new Vector2(d.uv[i * 2], d.uv[i * 2 + 1]); }
        var m = new Mesh { name = d.name, indexFormat = n > 65000 ? IndexFormat.UInt32 : IndexFormat.UInt16, vertices = v, normals = no, uv = uv };
        m.subMeshCount = d.subs.Length;
        for (int i = 0; i < d.subs.Length; i++) m.SetTriangles(d.subs[i].tri, i);
        if (d.weight != null && d.weight.Length == n)
            m.boneWeights = Enumerable.Range(0, n).Select(i => new BoneWeight { boneIndex0 = d.bone[i * 2], weight0 = 1 - d.weight[i], boneIndex1 = d.bone[i * 2 + 1], weight1 = d.weight[i] }).ToArray();
        m.RecalculateTangents(); m.RecalculateBounds();
        ms = d.subs.Select(s => Mat(s.mat)).ToArray();
        return m;
    }

    static Mesh Keep(Mesh m)
    {
        Directory.CreateDirectory(Root + "/mesh"); MeshUtility.Optimize(m); MeshUtility.SetMeshCompression(m, ModelImporterMeshCompression.Medium); AssetDatabase.CreateAsset(m, Root + "/mesh/" + m.name + ".asset");
        return m;
    }

    static GameObject Part(string name, Transform parent, MeshD d, bool shadows = true)
    {
        var m = Keep(MakeMesh(d, out var ms)); var g = new GameObject(name); g.transform.SetParent(parent, false);
        g.AddComponent<MeshFilter>().sharedMesh = m; var r = g.AddComponent<MeshRenderer>(); r.sharedMaterials = ms;
        r.shadowCastingMode = shadows ? ShadowCastingMode.On : ShadowCastingMode.Off; r.lightProbeUsage = LightProbeUsage.Off; r.reflectionProbeUsage = ReflectionProbeUsage.BlendProbes;
        return g;
    }

    // Glitter: soft stars. rate a second, life in seconds.
    static ParticleSystem Glitter(string name, Transform parent, Vector3 pos, Vector3 size, float rate, float life, float dot, Color a, Color b, float up, bool world, int most)
    {
        var g = new GameObject(name); g.transform.SetParent(parent, false); g.transform.localPosition = pos;
        var p = g.AddComponent<ParticleSystem>(); p.Stop(true, ParticleSystemStopBehavior.StopEmittingAndClear);
        var m = p.main; m.loop = true; m.duration = 5; m.startLifetime = new ParticleSystem.MinMaxCurve(life * .6f, life); m.startSpeed = 0; m.startSize = new ParticleSystem.MinMaxCurve(dot * .5f, dot);
        m.startColor = new ParticleSystem.MinMaxGradient(a, b); m.maxParticles = most; m.simulationSpace = world ? ParticleSystemSimulationSpace.World : ParticleSystemSimulationSpace.Local; m.playOnAwake = true;
        m.scalingMode = ParticleSystemScalingMode.Hierarchy; m.startRotation = new ParticleSystem.MinMaxCurve(-.5f, .5f);
        var e = p.emission; e.rateOverTime = rate;
        var s = p.shape; s.shapeType = ParticleSystemShapeType.Box; s.scale = size;
        var v = p.velocityOverLifetime; v.enabled = true; v.space = ParticleSystemSimulationSpace.World; v.x = new ParticleSystem.MinMaxCurve(-.12f, .12f); v.z = new ParticleSystem.MinMaxCurve(-.12f, .12f); v.y = new ParticleSystem.MinMaxCurve(up * .4f, up);
        var c = p.colorOverLifetime; c.enabled = true; var gr = new Gradient();
        gr.SetKeys(new[] { new GradientColorKey(Color.white, 0), new GradientColorKey(Color.white, 1) }, new[] { new GradientAlphaKey(0, 0), new GradientAlphaKey(1, .15f), new GradientAlphaKey(.35f, .5f), new GradientAlphaKey(1, .65f), new GradientAlphaKey(0, 1) }); c.color = gr;
        var r = g.GetComponent<ParticleSystemRenderer>(); r.sharedMaterial = Spark(); r.shadowCastingMode = ShadowCastingMode.Off; r.receiveShadows = false; r.maxParticleSize = .2f;
        return p;
    }

    static void Lamp(string name, Transform parent, Vector3 pos, Color c, float range, float power)
    {
        var g = new GameObject(name); g.transform.SetParent(parent, false); g.transform.localPosition = pos;
        var l = g.AddComponent<Light>(); l.type = LightType.Point; l.color = c; l.range = range; l.intensity = power; l.shadows = LightShadows.None;
    }

    static void Prefab(GameObject g)
    {
        Directory.CreateDirectory(Root + "/prefab"); PrefabUtility.SaveAsPrefabAsset(g, Root + "/prefab/" + g.name + ".prefab", out bool ok);
        if (!ok) throw new Exception("prefab " + g.name);
        UnityEngine.Object.DestroyImmediate(g);
    }

    // The decorations to put down: steps of detail, simple shapes to aim at and to bump into.
    static void Deco()
    {
        foreach (var f in Directory.GetFiles(Src, "deco_*.json").OrderBy(x => x))
        {
            var d = JsonUtility.FromJson<DecoD>(File.ReadAllText(f)); var g = new GameObject(d.name) { tag = "T_Block", layer = 16 }; var lods = new LOD[d.lods.Length];
            for (int i = 0; i < lods.Length; i++) { var p = Part("LOD" + i, g.transform, d.lods[i]); lods[i] = new LOD(d.screens[i], new Renderer[] { p.GetComponent<Renderer>() }); }
            var lg = g.AddComponent<LODGroup>(); lg.SetLODs(lods); lg.RecalculateBounds();
            // The game takes the first shape as the size of the block, so the one round the whole thing comes first.
            for (int i = 0; i + 4 < d.capsules.Length; i += 5) { var c = g.AddComponent<CapsuleCollider>(); c.center = new Vector3(d.capsules[i], d.capsules[i + 1], d.capsules[i + 2]); c.radius = d.capsules[i + 3]; c.height = d.capsules[i + 4]; }
            for (int i = 0; i + 5 < d.boxes.Length; i += 6) { var c = g.AddComponent<BoxCollider>(); c.center = new Vector3(d.boxes[i], d.boxes[i + 1], d.boxes[i + 2]); c.size = new Vector3(d.boxes[i + 3], d.boxes[i + 4], d.boxes[i + 5]); }
            if (d.name == "Deco_TreeLarge")                                     // the same with two lights in it, for the trees in town
            {
                var lit = UnityEngine.Object.Instantiate(g); lit.name = "Deco_TreeLargeLit";
                Lamp("Low", lit.transform, new Vector3(0, 1.3f, 0), new Color(1, .62f, .30f), 4.5f, 1.5f); Lamp("High", lit.transform, new Vector3(0, 3.0f, 0), new Color(1, .62f, .30f), 3.6f, 1.3f); Prefab(lit);
            }
            Prefab(g);
        }
    }

    static readonly Color Gold = new Color(1, .74f, .32f), Snow = new Color(.80f, .90f, 1);

    public static void Import()
    {
        if (AssetDatabase.IsValidFolder(Root)) AssetDatabase.DeleteAsset(Root);
        Directory.CreateDirectory(Root); AssetDatabase.Refresh(); mats.Clear();

        foreach (var d in Load("presents").meshes)
        {
            var g = new GameObject(d.name); var p = Part("Model", g.transform, d);
            var s = Glitter("Glitter", g.transform, new Vector3(0, .32f, 0), new Vector3(.55f, .4f, .55f), 5, 1.6f, .075f, Gold, Snow, .28f, false, 12);
            var lod = g.AddComponent<LODGroup>(); lod.SetLODs(new[] { new LOD(.006f, new Renderer[] { p.GetComponent<Renderer>(), s.GetComponent<Renderer>() }) }); lod.RecalculateBounds();
            Prefab(g);
        }
        Crate();
        Team();
        Deco();
        if (Audio != "" && File.Exists(Path.Combine(Audio, "sleigh_loop.ogg")))
        {
            Directory.CreateDirectory(Root + "/audio"); File.Copy(Path.Combine(Audio, "sleigh_loop.ogg"), Root + "/audio/SleighBells.ogg", true); AssetDatabase.ImportAsset(Root + "/audio/SleighBells.ogg");
            var clip = (AudioImporter)AssetImporter.GetAtPath(Root + "/audio/SleighBells.ogg"); clip.forceToMono = true; var st = clip.defaultSampleSettings; st.loadType = AudioClipLoadType.DecompressOnLoad; st.compressionFormat = AudioCompressionFormat.Vorbis; st.quality = .7f; clip.defaultSampleSettings = st; clip.SaveAndReimport();
        }
        AssetDatabase.SaveAssets(); AssetDatabase.Refresh();
        Debug.Log("[xmas] imported");
    }

    // The game looks for a child with the name of its own crate; its parachute hangs in a prefab of the game itself.
    static void Crate()
    {
        var g = new GameObject("PresentCrate"); Part("SupplyCrateEntityPrefab", g.transform, Load("crate").meshes[0]);
        Lamp("Light", g.transform, new Vector3(0, 1.9f, 0), new Color(1, .70f, .36f), 7, 2.2f); g.transform.Find("Light").tag = "SupplyLit";
        var a = Glitter("Glitter", g.transform, new Vector3(0, 1.0f, 0), new Vector3(1.9f, 1.5f, 1.9f), 14, 2.2f, .13f, Gold, Snow, .45f, false, 40); a.tag = "SupplySmoke";
        // a thin column of golden light dust that can be seen from far away
        var b = Glitter("Column", g.transform, new Vector3(0, 1.4f, 0), new Vector3(.7f, .3f, .7f), 16, 8, .85f, Gold, new Color(1, .45f, .30f), 4.2f, true, 140); b.tag = "SupplySmoke";
        Prefab(g);
    }

    // Santa, his sleigh and eight reindeer in one prefab: the middle of it is where the object stands.
    static void Team()
    {
        FileD sl = Load("sleigh"), tr = Load("traces"), de = Load("deer");
        Mesh deerMesh = Keep(MakeMesh(de.meshes[0], out var deerMats));
        var sleigh = sl.meshes[0]; var bulbs = sl.meshes[1];
        var root = new GameObject("SleighTeam"); var t = new GameObject("Team").transform; t.SetParent(root.transform, false); t.localPosition = new Vector3(0, -1.0f, -4.6f);
        Part("Sleigh", t, sleigh); Part("SleighBulbs", t, bulbs, false); Part("Santa", t, Load("santa").meshes[0]); Part("Traces", t, tr.meshes[0]); Part("TracesBulbs", t, tr.meshes[1], false);
        var clip = new AnimationClip { name = "Fly", legacy = true, wrapMode = WrapMode.Loop, frameRate = 30 };
        for (int i = 0; i < 8; i++)
        {
            int pair = i / 2; float side = i % 2 == 0 ? -1 : 1, phase = (i * .37f) % 1f; string name = "Deer" + (i + 1);
            var g = new GameObject(name).transform; g.SetParent(t, false); g.localPosition = new Vector3(side * tr.aside, tr.team[pair * 2 + 1], tr.team[pair * 2]);
            var bones = new Transform[de.bones.Length]; var paths = new string[bones.Length]; var binds = new Matrix4x4[bones.Length];
            for (int b = 0; b < bones.Length; b++)
            {
                var bd = de.bones[b]; int par = Array.FindIndex(de.bones, x => x.name == bd.parent); var at = new Vector3(bd.pos[0], bd.pos[1], bd.pos[2]);
                bones[b] = new GameObject(bd.name).transform; bones[b].SetParent(par < 0 ? g : bones[par], false);
                bones[b].localPosition = par < 0 ? at : at - new Vector3(de.bones[par].pos[0], de.bones[par].pos[1], de.bones[par].pos[2]);
                binds[b] = Matrix4x4.Translate(-at); paths[b] = (par < 0 ? "Team/" + name : paths[par]) + "/" + bd.name;
            }
            if (i == 0) deerMesh.bindposes = binds;
            var r = new GameObject("Mesh").AddComponent<SkinnedMeshRenderer>(); r.transform.SetParent(g, false); r.sharedMesh = deerMesh; r.sharedMaterials = deerMats; r.bones = bones; r.rootBone = bones[0]; r.quality = SkinQuality.Bone2; r.updateWhenOffscreen = false;
            r.localBounds = new Bounds(new Vector3(0, .25f, .2f), new Vector3(1.4f, 3.2f, 3.4f)); r.skinnedMotionVectors = false; r.lightProbeUsage = LightProbeUsage.Off;
            foreach (var k in de.clip.keys)
            {
                int b = Array.FindIndex(de.bones, x => x.name == k.bone); int n = k.angle.Length - 1; var q = new AnimationCurve[4].Select(_ => new AnimationCurve()).ToArray();
                for (int f = 0; f <= n; f++)
                {
                    float w = (f / (float)n + phase) % 1f * n; int w0 = Mathf.FloorToInt(w) % n; float a = Mathf.Lerp(k.angle[w0], k.angle[(w0 + 1) % n], w - Mathf.Floor(w));
                    var rot = Quaternion.Euler(a, 0, 0); float time = de.clip.length * f / n; q[0].AddKey(time, rot.x); q[1].AddKey(time, rot.y); q[2].AddKey(time, rot.z); q[3].AddKey(time, rot.w);
                }
                for (int c = 0; c < 4; c++) clip.SetCurve(paths[b], typeof(Transform), "localRotation." + "xyzw"[c], q[c]);
            }
            var lift = new AnimationCurve(); int ln = de.clip.lift.Length - 1;
            for (int f = 0; f <= ln; f++) lift.AddKey(de.clip.length * f / ln, de.bones[0].pos[1] + de.clip.lift[(f + Mathf.RoundToInt(phase * ln)) % ln]);
            clip.SetCurve(paths[0], typeof(Transform), "localPosition.y", lift);
            clip.SetCurve(paths[0], typeof(Transform), "localPosition.x", AnimationCurve.Constant(0, de.clip.length, de.bones[0].pos[0])); clip.SetCurve(paths[0], typeof(Transform), "localPosition.z", AnimationCurve.Constant(0, de.clip.length, de.bones[0].pos[2]));
        }
        clip.EnsureQuaternionContinuity(); Directory.CreateDirectory(Root + "/anim"); AssetDatabase.CreateAsset(clip, Root + "/anim/Fly.anim");
        var an = root.AddComponent<Animation>(); an.AddClip(clip, "Fly"); an.clip = clip; an.playAutomatically = true; an.cullingType = AnimationCullingType.AlwaysAnimate;
        Lamp("Lantern", t, new Vector3(0, 1.75f, 1.55f), new Color(1, .66f, .32f), 9, 2.4f); Lamp("Glow", t, new Vector3(0, 2.4f, 7.5f), new Color(1, .72f, .40f), 11, 1.5f);
        Glitter("Trail", t, new Vector3(0, .7f, -1.6f), new Vector3(1.7f, 1.1f, .6f), 70, 2.4f, .22f, Gold, Snow, -.55f, true, 190);
        AssetDatabase.SaveAssets();
        // the same three times as big, for the air drop: the game's plane flies 180 metres up
        var big = new GameObject("SleighTeamDrop"); var copy = UnityEngine.Object.Instantiate(root, big.transform); copy.name = "Big"; copy.transform.localScale = Vector3.one * 3.2f;
        foreach (var l in copy.GetComponentsInChildren<Light>()) { l.range *= 3.2f; l.intensity *= 1.4f; }
        // only the sleigh, to stand somewhere or to go in front of the game's own deer
        var alone = new GameObject("Sleigh"); Copy(t.Find("Sleigh"), alone.transform); Copy(t.Find("SleighBulbs"), alone.transform); Copy(t.Find("Santa"), alone.transform); Lamp("Lantern", alone.transform, new Vector3(0, 1.75f, 1.55f), new Color(1, .66f, .32f), 7, 1.8f);
        Prefab(root); Prefab(big); Prefab(alone);
        var hat = new GameObject("SantaHat"); Part("Hat", hat.transform, Load("hat").meshes[0]); Prefab(hat);
    }

    static void Copy(Transform from, Transform to) { var c = UnityEngine.Object.Instantiate(from.gameObject, to); c.name = from.name; }

    // ------------------------------------------------------------------ bundle
    public static void Build()
    {
        Directory.CreateDirectory(Out);
        var assets = Directory.GetFiles(Root + "/prefab", "*.prefab").Concat(Directory.Exists(Root + "/audio") ? Directory.GetFiles(Root + "/audio", "*.ogg") : new string[0]).ToArray();
        var b = new AssetBundleBuild { assetBundleName = "d8christmas.unity3d", assetNames = assets, addressableNames = assets.Select(Path.GetFileNameWithoutExtension).ToArray() };
        var m = BuildPipeline.BuildAssetBundles(Out, new[] { b }, BuildAssetBundleOptions.ChunkBasedCompression | BuildAssetBundleOptions.StrictMode, BuildTarget.StandaloneWindows64);
        if (m == null) throw new Exception("[xmas] the bundle was not built");
        Debug.Log("[xmas] built " + string.Join(", ", b.addressableNames) + ", " + new FileInfo(Path.Combine(Out, "d8christmas.unity3d")).Length / 1024 + " KB");
        Shots();
    }

    // ------------------------------------------------------------------ pictures out of the bundle itself
    public static void Shots()
    {
        UnityEditor.SceneManagement.EditorSceneManager.NewScene(UnityEditor.SceneManagement.NewSceneSetup.EmptyScene, UnityEditor.SceneManagement.NewSceneMode.Single);
        AssetBundle.UnloadAllAssetBundles(true); var ab = AssetBundle.LoadFromFile(Path.Combine(Out, "d8christmas.unity3d")); string dir = Path.Combine(Src, "pictures", "unity"); Directory.CreateDirectory(dir);
        RenderSettings.ambientMode = AmbientMode.Trilight;
        var sun = new GameObject("Sun").AddComponent<Light>(); sun.type = LightType.Directional; sun.shadows = LightShadows.Soft; sun.transform.rotation = Quaternion.Euler(38, -140, 0);
        var ground = GameObject.CreatePrimitive(PrimitiveType.Plane); ground.transform.localScale = Vector3.one * 20; var gm = new Material(Shader.Find("Standard")) { color = new Color(.62f, .64f, .68f) }; gm.SetFloat("_Glossiness", .15f); ground.GetComponent<Renderer>().sharedMaterial = gm;
        var cam = new GameObject("Cam").AddComponent<Camera>(); cam.clearFlags = CameraClearFlags.SolidColor; cam.fieldOfView = 34; cam.allowHDR = true; cam.renderingPath = RenderingPath.DeferredShading;
        var rt = new RenderTexture(1500, 860, 24, RenderTextureFormat.ARGB32, RenderTextureReadWrite.sRGB); cam.targetTexture = rt;
        void Shot(string prefab, string tag, float az, float el, float dist, Vector3 look, bool night, float groundY, float time, int step = -1)
        {
            var g = UnityEngine.Object.Instantiate(ab.LoadAsset<GameObject>(prefab)); if (step >= 0) g.GetComponent<LODGroup>().ForceLOD(step); ground.SetActive(groundY > -50); ground.transform.position = new Vector3(0, groundY, 0);
            RenderSettings.ambientSkyColor = night ? new Color(.05f, .07f, .13f) : new Color(.55f, .62f, .72f); RenderSettings.ambientEquatorColor = night ? new Color(.035f, .045f, .07f) : new Color(.42f, .42f, .40f); RenderSettings.ambientGroundColor = night ? new Color(.02f, .02f, .03f) : new Color(.22f, .20f, .18f);
            sun.intensity = night ? .12f : 1.25f; sun.color = night ? new Color(.6f, .7f, 1) : new Color(1, .95f, .86f); cam.backgroundColor = night ? new Color(.015f, .02f, .045f) : new Color(.50f, .58f, .68f);
            foreach (var a in g.GetComponentsInChildren<Animation>()) { a[a.clip.name].enabled = true; a[a.clip.name].weight = 1; a[a.clip.name].time = time; a.Sample(); }
            foreach (var p in g.GetComponentsInChildren<ParticleSystem>()) p.Simulate(3, false, true);
            float A = az * Mathf.Deg2Rad, E = el * Mathf.Deg2Rad; cam.transform.position = look + new Vector3(Mathf.Sin(A) * Mathf.Cos(E), Mathf.Sin(E), Mathf.Cos(A) * Mathf.Cos(E)) * dist; cam.transform.LookAt(look);
            cam.Render(); RenderTexture.active = rt; var t = new Texture2D(rt.width, rt.height, TextureFormat.RGB24, false); t.ReadPixels(new Rect(0, 0, rt.width, rt.height), 0, 0); t.Apply(); File.WriteAllBytes(Path.Combine(dir, prefab + "_" + tag + ".png"), t.EncodeToPNG()); RenderTexture.active = null;
            UnityEngine.Object.DestroyImmediate(g); UnityEngine.Object.DestroyImmediate(t);
        }
        Shot("SleighTeam", "day", 62, 8, 19, new Vector3(0, .3f, 0), false, -99, .2f);
        Shot("SleighTeam", "night", 62, -14, 17, new Vector3(0, .2f, 0), true, -99, .45f);
        Shot("SantaHat", "day", 28, 8, .75f, Vector3.zero, false, -99, .2f);
        Shot("Sleigh", "santa", 28, 8, 2.6f, new Vector3(0, 1.5f, 0), false, 0, 0);
        Shot("Sleigh", "close", 48, 14, 6.5f, new Vector3(0, 1.05f, 0), false, 0, 0);
        Shot("PresentCrate", "day", 35, 18, 4.4f, new Vector3(0, .65f, 0), false, 0, 0);
        Shot("PresentCrate", "night", 35, 10, 5.5f, new Vector3(0, .9f, 0), true, 0, 0);
        Shot("Present_A", "day", 30, 24, 1.7f, new Vector3(0, .2f, 0), false, 0, 0);
        Shot("Deco_TreeLargeLit", "night", 22, 9, 10.2f, new Vector3(0, 2.35f, 0), true, 0, 0);
        Shot("SleighTeam", "below", 40, -40, 24, new Vector3(0, .2f, 0), true, -99, .45f);
        // The decorations, near by day and by night, and at the distance where the lighter steps come in.
        foreach (var d in new[] { ("Deco_TreeSmall", 1f, 4.4f, 0f), ("Deco_TreeLarge", 2.35f, 10.2f, 0f), ("Deco_Snowman", .92f, 4.0f, 0f), ("Deco_CandyCane", .8f, 3.5f, 0f), ("Deco_Wreath", 0f, 1.6f, -99f), ("Deco_Stocking", -.12f, 1.35f, -99f), ("Deco_Presents", .22f, 2.1f, 0f), ("Deco_Lantern", .26f, 1.25f, 0f) })
        {
            if (ab.LoadAsset<GameObject>(d.Item1) == null) continue;
            var look = new Vector3(0, d.Item2, 0);
            Shot(d.Item1, "day", 22, 9, d.Item3, look, false, d.Item4, 0); Shot(d.Item1, "night", 22, 9, d.Item3, look, true, d.Item4, 0);
            var lg = ab.LoadAsset<GameObject>(d.Item1).GetComponent<LODGroup>(); var ls = lg.GetLODs();
            for (int i = 0; i + 1 < ls.Length; i++) { float far = lg.size / (2 * Mathf.Tan(17 * Mathf.Deg2Rad) * ls[i].screenRelativeTransitionHeight) * QualitySettings.lodBias * 1.04f; cam.fieldOfView = 34 * d.Item3 / far; Shot(d.Item1, "far" + (i + 1), 22, 9, far, look, false, d.Item4, 0, i + 1); cam.fieldOfView = 34; Debug.Log("[xmas] " + d.Item1 + " step " + (i + 1) + " from " + far.ToString("0") + " m at 34 degrees"); }
        }
        ab.Unload(true); Debug.Log("[xmas] pictures in " + dir);
    }
}
