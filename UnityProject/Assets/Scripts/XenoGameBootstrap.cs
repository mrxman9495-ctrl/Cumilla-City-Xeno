using UnityEngine;
using UnityEngine.UI;

public static class XenoGameBootstrap
{
    [RuntimeInitializeOnLoadMethod(RuntimeInitializeLoadType.AfterSceneLoad)]
    private static void BuildPrototype()
    {
        if (Object.FindFirstObjectByType<XenoPlayerController>() != null) return;

        var lightObject = new GameObject("XENO_Sun");
        var sun = lightObject.AddComponent<Light>();
        sun.type = LightType.Directional;
        sun.intensity = 1.25f;
        lightObject.transform.rotation = Quaternion.Euler(48f, -32f, 0f);
        RenderSettings.ambientMode = UnityEngine.Rendering.AmbientMode.Flat;
        RenderSettings.ambientLight = new Color(0.52f, 0.56f, 0.62f);

        var ground = CreateCube("Ground", new Vector3(0, -0.3f, 0), new Vector3(180, 0.5f, 180), new Color(0.24f, 0.28f, 0.25f));
        CreateCube("Main Road", new Vector3(0, 0.01f, 0), new Vector3(12, 0.08f, 180), new Color(0.09f, 0.10f, 0.12f));
        CreateCube("Cross Road", new Vector3(0, 0.02f, 0), new Vector3(180, 0.08f, 10), new Color(0.09f, 0.10f, 0.12f));
        CreateBuildings();
        CreatePlayer();
        CreateCamera();
        CreateHUD();
    }

    private static GameObject CreateCube(string name, Vector3 pos, Vector3 scale, Color color)
    {
        var go = GameObject.CreatePrimitive(PrimitiveType.Cube);
        go.name = name;
        go.transform.position = pos;
        go.transform.localScale = scale;
        var shader = Shader.Find("Universal Render Pipeline/Lit") ?? Shader.Find("Standard");
        var mat = new Material(shader);
        mat.color = color;
        go.GetComponent<Renderer>().material = mat;
        return go;
    }

    private static void CreateBuildings()
    {
        var colors = new[] { new Color(0.72f,0.68f,0.58f), new Color(0.58f,0.70f,0.72f), new Color(0.78f,0.76f,0.69f), new Color(0.66f,0.62f,0.57f) };
        for (int x = -3; x <= 3; x++)
        for (int z = -5; z <= 5; z++)
        {
            if (Mathf.Abs(x) <= 1 || Mathf.Abs(z) <= 1) continue;
            float h = 5f + ((x * 13 + z * 7) % 4 + 4) % 4 * 2f;
            var b = CreateCube("Blockout_Building", new Vector3(x * 19f, h * 0.5f, z * 15f), new Vector3(12f, h, 9f), colors[Mathf.Abs(x + z) % colors.Length]);
        }
    }

    private static void CreatePlayer()
    {
        var player = GameObject.CreatePrimitive(PrimitiveType.Capsule);
        player.name = "XENO_Player_Blockout";
        player.transform.position = new Vector3(3, 1.1f, -8);
        player.GetComponent<Renderer>().material.color = new Color(0.08f, 0.30f, 0.85f);
        Object.Destroy(player.GetComponent<CapsuleCollider>());
        player.AddComponent<CharacterController>();
        player.AddComponent<XenoPlayerController>();
    }

    private static void CreateCamera()
    {
        var camObject = new GameObject("XENO_ThirdPersonCamera");
        var cam = camObject.AddComponent<Camera>();
        cam.fieldOfView = 65f;
        cam.tag = "MainCamera";
        camObject.AddComponent<AudioListener>();
        var follow = camObject.AddComponent<XenoCameraFollow>();
        follow.target = Object.FindFirstObjectByType<XenoPlayerController>().transform;
    }

    private static void CreateHUD()
    {
        var canvasObject = new GameObject("XENO_HUD");
        var canvas = canvasObject.AddComponent<Canvas>();
        canvas.renderMode = RenderMode.ScreenSpaceOverlay;
        canvasObject.AddComponent<CanvasScaler>().uiScaleMode = CanvasScaler.ScaleMode.ScaleWithScreenSize;
        canvasObject.AddComponent<GraphicRaycaster>();
        var labelObject = new GameObject("PrototypeLabel");
        labelObject.transform.SetParent(canvasObject.transform, false);
        var label = labelObject.AddComponent<Text>();
        label.font = Resources.GetBuiltinResource<Font>("Arial.ttf");
        label.text = "CUMILLA CITY  |  XENO UNITY REBUILD  |  BLOCKOUT";
        label.fontSize = 24;
        label.color = Color.white;
        label.alignment = TextAnchor.UpperLeft;
        var rect = label.rectTransform;
        rect.anchorMin = new Vector2(0, 1);
        rect.anchorMax = new Vector2(1, 1);
        rect.pivot = new Vector2(0, 1);
        rect.anchoredPosition = new Vector2(24, -18);
        rect.sizeDelta = new Vector2(-48, 48);
    }
}
