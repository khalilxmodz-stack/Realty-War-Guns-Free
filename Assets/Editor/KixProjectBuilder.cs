using System.IO;
using UnityEditor;
using UnityEditor.Build.Reporting;
using UnityEditor.SceneManagement;
using UnityEngine;
using UnityEngine.EventSystems;
using UnityEngine.SceneManagement;
using UnityEngine.UI;

public static class KixProjectBuilder
{
    private const string ScenePath = "Assets/Scenes/Main.unity";

    [MenuItem("KIX/Create First FPS Camera Scene")]
    public static void CreateMainScene()
    {
        Directory.CreateDirectory("Assets/Scenes");

        Scene scene = EditorSceneManager.NewScene(
            NewSceneSetup.EmptyScene,
            NewSceneMode.Single
        );

        GameObject cameraObject = new GameObject("Main Camera");
        Camera sceneCamera = cameraObject.AddComponent<Camera>();
        sceneCamera.clearFlags = CameraClearFlags.SolidColor;
        sceneCamera.backgroundColor = Color.black;
        cameraObject.tag = "MainCamera";
        cameraObject.AddComponent<AudioListener>();

        GameObject canvasObject = new GameObject("FPS HUD");
        Canvas canvas = canvasObject.AddComponent<Canvas>();
        canvas.renderMode = RenderMode.ScreenSpaceOverlay;
        canvas.sortingOrder = 0;

        CanvasScaler scaler = canvasObject.AddComponent<CanvasScaler>();
        scaler.uiScaleMode = CanvasScaler.ScaleMode.ScaleWithScreenSize;
        scaler.referenceResolution = new Vector2(1080, 1920);
        scaler.matchWidthOrHeight = 0.5f;
        canvasObject.AddComponent<GraphicRaycaster>();

        Sprite whiteSprite = CreateWhiteSprite();

        RawImage cameraView = CreateRawImage(
            "Rear Camera Feed", canvasObject.transform,
            new Color(0.08f, 0.09f, 0.12f, 1f)
        );
        Stretch(cameraView.rectTransform);

        Text cameraStatus = CreateText(
            "Camera Status", canvasObject.transform, whiteSprite,
            "STARTING REAR CAMERA...", 28, TextAnchor.MiddleCenter,
            new Vector2(0.5f, 0.52f), new Vector2(0.9f, 0.12f),
            new Vector2(0.5f, 0.5f)
        );

        GameObject feedObject = new GameObject("Camera Feed Controller");
        CameraFeedController feed = feedObject.AddComponent<CameraFeedController>();
        SerializedObject feedData = new SerializedObject(feed);
        feedData.FindProperty("cameraView").objectReferenceValue = cameraView;
        feedData.FindProperty("statusText").objectReferenceValue = cameraStatus;
        feedData.ApplyModifiedPropertiesWithoutUndo();

        Image topPanel = CreateImage(
            "Top HUD Panel", canvasObject.transform, whiteSprite,
            new Color(0.02f, 0.04f, 0.07f, 0.78f)
        );
        Anchor(topPanel.rectTransform, new Vector2(0f, 1f), new Vector2(1f, 1f),
            new Vector2(0.5f, 1f), new Vector2(0f, -100f), new Vector2(0f, 200f));

        CreateText("Game Title", topPanel.transform, whiteSprite,
            "REALTY WAR  //  TRAINING", 28, TextAnchor.MiddleLeft,
            new Vector2(0f, 0.5f), new Vector2(0.65f, 1f),
            new Vector2(0f, 0.5f), new Vector2(28f, 0f), Vector2.zero,
            new Color(0.35f, 0.95f, 1f, 1f));

        CreateText("Player Status", topPanel.transform, whiteSprite,
            "PLAYER 01     |     HP 100", 22, TextAnchor.MiddleRight,
            new Vector2(1f, 0.5f), new Vector2(0.35f, 1f),
            new Vector2(1f, 0.5f), new Vector2(-24f, 0f), Vector2.zero);

        // Simple fictional energy rifle built from UI shapes.
        Image weaponBody = CreateImage("Energy Rifle Body", canvasObject.transform,
            whiteSprite, new Color(0.10f, 0.16f, 0.21f, 0.96f));
        Anchor(weaponBody.rectTransform, new Vector2(1f, 0f), new Vector2(1f, 0f),
            new Vector2(1f, 0f), new Vector2(-205f, 250f), new Vector2(330f, 115f));

        Image weaponBarrel = CreateImage("Energy Rifle Barrel", canvasObject.transform,
            whiteSprite, new Color(0.20f, 0.30f, 0.36f, 1f));
        Anchor(weaponBarrel.rectTransform, new Vector2(1f, 0f), new Vector2(1f, 0f),
            new Vector2(1f, 0f), new Vector2(-210f, 330f), new Vector2(300f, 38f));

        Image weaponGrip = CreateImage("Energy Rifle Grip", canvasObject.transform,
            whiteSprite, new Color(0.06f, 0.09f, 0.12f, 1f));
        Anchor(weaponGrip.rectTransform, new Vector2(1f, 0f), new Vector2(1f, 0f),
            new Vector2(1f, 0f), new Vector2(-95f, 190f), new Vector2(75f, 130f));

        Image energyCore = CreateImage("Weapon Energy Core", canvasObject.transform,
            whiteSprite, new Color(0.10f, 0.90f, 1f, 1f));
        Anchor(energyCore.rectTransform, new Vector2(1f, 0f), new Vector2(1f, 0f),
            new Vector2(1f, 0f), new Vector2(-215f, 250f), new Vector2(105f, 18f));

        Image muzzleFlash = CreateImage("Muzzle Flash", canvasObject.transform,
            whiteSprite, new Color(0.25f, 0.95f, 1f, 0.9f));
        Anchor(muzzleFlash.rectTransform, new Vector2(1f, 0f), new Vector2(1f, 0f),
            new Vector2(1f, 0f), new Vector2(-365f, 345f), new Vector2(75f, 75f));
        muzzleFlash.enabled = false;

        Image bottomPanel = CreateImage(
            "Bottom HUD Panel", canvasObject.transform, whiteSprite,
            new Color(0.02f, 0.04f, 0.07f, 0.78f)
        );
        Anchor(bottomPanel.rectTransform, new Vector2(0f, 0f), new Vector2(1f, 0f),
            new Vector2(0.5f, 0f), new Vector2(0f, 85f), new Vector2(0f, 170f));

        Text ammoText = CreateText("Ammo Counter", bottomPanel.transform, whiteSprite,
            "ENERGY  30", 25, TextAnchor.MiddleLeft,
            new Vector2(0f, 0.5f), new Vector2(0.45f, 0.8f),
            new Vector2(0f, 0.5f), new Vector2(28f, 0f), Vector2.zero,
            new Color(0.35f, 0.95f, 1f, 1f));

        Button fireButton = CreateFireButton(canvasObject.transform, whiteSprite);
        GameObject effectsObject = new GameObject("Weapon Effects");
        WeaponEffects effects = effectsObject.AddComponent<WeaponEffects>();
        SerializedObject effectsData = new SerializedObject(effects);
        effectsData.FindProperty("muzzleFlash").objectReferenceValue = muzzleFlash;
        effectsData.FindProperty("ammoText").objectReferenceValue = ammoText;
        effectsData.ApplyModifiedPropertiesWithoutUndo();
        fireButton.onClick.AddListener(effects.Fire);

        CreateCrosshair(canvasObject.transform, whiteSprite);

        GameObject eventSystem = new GameObject("EventSystem");
        eventSystem.AddComponent<EventSystem>();
        eventSystem.AddComponent<StandaloneInputModule>();

        EditorSceneManager.SaveScene(scene, ScenePath);
        EditorBuildSettings.scenes = new[]
        {
            new EditorBuildSettingsScene(ScenePath, true)
        };

        AssetDatabase.SaveAssets();
        Debug.Log("KIX first camera FPS scene created: " + ScenePath);
    }

    public static void BuildAndroid()
    {
        CreateMainScene();

        PlayerSettings.productName = "Realty War Guns Free";
        PlayerSettings.companyName = "Khalil Xmodz";
        PlayerSettings.applicationIdentifier = "com.khalilxmodz.realtywargunsfree";
        PlayerSettings.defaultInterfaceOrientation = UIOrientation.Portrait;
        PlayerSettings.Android.minSdkVersion = AndroidSdkVersions.AndroidApiLevel23;
        PlayerSettings.Android.targetArchitectures = AndroidArchitecture.ARM64;

        string outputDirectory = Path.GetFullPath("build/Android");
        Directory.CreateDirectory(outputDirectory);

        BuildPlayerOptions options = new BuildPlayerOptions
        {
            scenes = new[] { ScenePath },
            locationPathName = Path.Combine(outputDirectory, "RealtyWarGunsFree.apk"),
            target = BuildTarget.Android,
            options = BuildOptions.None
        };

        BuildReport report = BuildPipeline.BuildPlayer(options);
        if (report.summary.result != BuildResult.Succeeded)
            throw new System.Exception("Android build failed: " + report.summary.result);

        Debug.Log("Android APK created: " + options.locationPathName);
    }

    private static Sprite CreateWhiteSprite()
    {
        const string folder = "Assets/Generated";
        const string path = folder + "/WhiteSprite.png";
        Directory.CreateDirectory(folder);

        if (!File.Exists(path))
        {
            Texture2D texture = new Texture2D(1, 1, TextureFormat.RGBA32, false);
            texture.SetPixel(0, 0, Color.white);
            texture.Apply();
            File.WriteAllBytes(path, texture.EncodeToPNG());
            Object.DestroyImmediate(texture);
            AssetDatabase.ImportAsset(path);
        }

        TextureImporter importer = AssetImporter.GetAtPath(path) as TextureImporter;
        if (importer != null && importer.textureType != TextureImporterType.Sprite)
        {
            importer.textureType = TextureImporterType.Sprite;
            importer.alphaIsTransparency = true;
            importer.SaveAndReimport();
        }

        return AssetDatabase.LoadAssetAtPath<Sprite>(path);
    }

    private static Image CreateImage(string name, Transform parent, Sprite sprite, Color color)
    {
        GameObject go = new GameObject(name, typeof(RectTransform), typeof(CanvasRenderer), typeof(Image));
        go.transform.SetParent(parent, false);
        Image image = go.GetComponent<Image>();
        image.sprite = sprite;
        image.color = color;
        return image;
    }

    private static RawImage CreateRawImage(string name, Transform parent, Color color)
    {
        GameObject go = new GameObject(name, typeof(RectTransform), typeof(CanvasRenderer), typeof(RawImage));
        go.transform.SetParent(parent, false);
        RawImage image = go.GetComponent<RawImage>();
        image.color = color;
        return image;
    }

    private static Text CreateText(string name, Transform parent, Sprite sprite, string value,
        int fontSize, TextAnchor alignment, Vector2 anchorMin, Vector2 anchorMax,
        Vector2 pivot, Vector2 anchoredPosition = default(Vector2),
        Vector2 sizeDelta = default(Vector2), Color? color = null)
    {
        GameObject go = new GameObject(name, typeof(RectTransform), typeof(CanvasRenderer), typeof(Text));
        go.transform.SetParent(parent, false);
        Text text = go.GetComponent<Text>();
        text.text = value;
        text.font = Resources.GetBuiltinResource<Font>("Arial.ttf");
        text.fontSize = fontSize;
        text.alignment = alignment;
        text.color = color ?? Color.white;
        text.horizontalOverflow = HorizontalWrapMode.Wrap;
        text.verticalOverflow = VerticalWrapMode.Overflow;
        RectTransform rect = text.rectTransform;
        rect.anchorMin = anchorMin;
        rect.anchorMax = anchorMax;
        rect.pivot = pivot;
        rect.anchoredPosition = anchoredPosition;
        rect.sizeDelta = sizeDelta;
        return text;
    }

    private static Button CreateFireButton(Transform parent, Sprite sprite)
    {
        Image image = CreateImage("FIRE Button", parent, sprite,
            new Color(0.05f, 0.55f, 0.68f, 0.92f));
        Anchor(image.rectTransform, new Vector2(1f, 0f), new Vector2(1f, 0f),
            new Vector2(1f, 0f), new Vector2(-105f, 95f), new Vector2(150f, 105f));
        Button button = image.gameObject.AddComponent<Button>();
        button.targetGraphic = image;

        Text label = CreateText("FIRE Label", image.transform, sprite,
            "FIRE", 26, TextAnchor.MiddleCenter,
            Vector2.zero, Vector2.one, new Vector2(0.5f, 0.5f));
        label.rectTransform.offsetMin = Vector2.zero;
        label.rectTransform.offsetMax = Vector2.zero;
        return button;
    }

    private static void CreateCrosshair(Transform parent, Sprite sprite)
    {
        Color color = new Color(0.35f, 0.95f, 1f, 0.95f);
        Image horizontal = CreateImage("Crosshair Horizontal", parent, sprite, color);
        Anchor(horizontal.rectTransform, new Vector2(0.5f, 0.5f), new Vector2(0.5f, 0.5f),
            new Vector2(0.5f, 0.5f), Vector2.zero, new Vector2(34f, 3f));
        Image vertical = CreateImage("Crosshair Vertical", parent, sprite, color);
        Anchor(vertical.rectTransform, new Vector2(0.5f, 0.5f), new Vector2(0.5f, 0.5f),
            new Vector2(0.5f, 0.5f), Vector2.zero, new Vector2(3f, 34f));
    }

    private static void Stretch(RectTransform rect)
    {
        rect.anchorMin = Vector2.zero;
        rect.anchorMax = Vector2.one;
        rect.offsetMin = Vector2.zero;
        rect.offsetMax = Vector2.zero;
    }

    private static void Anchor(RectTransform rect, Vector2 min, Vector2 max,
        Vector2 pivot, Vector2 position, Vector2 size)
    {
        rect.anchorMin = min;
        rect.anchorMax = max;
        rect.pivot = pivot;
        rect.anchoredPosition = position;
        rect.sizeDelta = size;
    }
}
