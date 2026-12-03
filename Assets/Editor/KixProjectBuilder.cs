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

        Text networkStatus = CreateText("LAN Status", canvasObject.transform, whiteSprite,
            "LAN: OFFLINE", 18, TextAnchor.MiddleCenter,
            new Vector2(0.5f, 1f), new Vector2(0.5f, 1f),
            new Vector2(0.5f, 1f), new Vector2(0f, -225f), new Vector2(420f, 34f),
            new Color(0.45f, 0.9f, 1f, 1f));
        InputField hostAddress = CreateNetworkAddressInput(
            canvasObject.transform, whiteSprite, new Vector2(0f, -275f));
        Button hostButton = CreateActionButton("HOST LAN Button", canvasObject.transform,
            whiteSprite, "HOST", new Vector2(-115f, -330f), new Vector2(135f, 62f));
        Button joinButton = CreateActionButton("JOIN LAN Button", canvasObject.transform,
            whiteSprite, "JOIN", new Vector2(35f, -330f), new Vector2(135f, 62f));
        Button leaveButton = CreateActionButton("LEAVE LAN Button", canvasObject.transform,
            whiteSprite, "LEAVE", new Vector2(185f, -330f), new Vector2(135f, 62f));

        Text localHealth = CreateText("Local Health", canvasObject.transform, whiteSprite,
            "YOU  HP 100", 20, TextAnchor.MiddleLeft,
            new Vector2(0f, 1f), new Vector2(0f, 1f), new Vector2(0f, 1f),
            new Vector2(28f, -390f), new Vector2(220f, 34f),
            new Color(0.35f, 1f, 0.55f, 1f));
        Text opponentHealth = CreateText("Opponent Health", canvasObject.transform, whiteSprite,
            "OPPONENT --", 20, TextAnchor.MiddleRight,
            new Vector2(1f, 1f), new Vector2(1f, 1f), new Vector2(1f, 1f),
            new Vector2(-28f, -390f), new Vector2(240f, 34f),
            new Color(1f, 0.55f, 0.4f, 1f));

        GameObject networkObject = new GameObject("LAN Battle Controller");
        NetworkBattleController networkController = networkObject.AddComponent<NetworkBattleController>();
        SerializedObject networkData = new SerializedObject(networkController);
        networkData.FindProperty("hostAddressInput").objectReferenceValue = hostAddress;
        networkData.FindProperty("networkStatusText").objectReferenceValue = networkStatus;
        networkData.FindProperty("healthText").objectReferenceValue = localHealth;
        networkData.FindProperty("opponentHealthText").objectReferenceValue = opponentHealth;
        networkData.ApplyModifiedPropertiesWithoutUndo();
        hostButton.onClick.AddListener(networkController.StartHost);
        joinButton.onClick.AddListener(networkController.JoinHost);
        leaveButton.onClick.AddListener(networkController.Disconnect);

        // Detailed fictional energy rifle assembled from lightweight UI geometry.
        GameObject weaponRootObject = new GameObject(
            "Energy Rifle Root", typeof(RectTransform));
        weaponRootObject.transform.SetParent(canvasObject.transform, false);
        RectTransform weaponRoot = weaponRootObject.GetComponent<RectTransform>();
        Anchor(weaponRoot, new Vector2(1f, 0f), new Vector2(1f, 0f),
            new Vector2(1f, 0f), new Vector2(-12f, 150f), new Vector2(430f, 390f));

        Image weaponStock = CreateImage("Rifle Rear Stock", weaponRoot, whiteSprite,
            new Color(0.055f, 0.085f, 0.11f, 1f));
        Anchor(weaponStock.rectTransform, new Vector2(1f, 0f), new Vector2(1f, 0f),
            new Vector2(1f, 0f), new Vector2(-35f, 95f), new Vector2(115f, 105f));

        Image weaponBody = CreateImage("Rifle Armored Receiver", weaponRoot, whiteSprite,
            new Color(0.10f, 0.16f, 0.21f, 0.98f));
        Anchor(weaponBody.rectTransform, new Vector2(1f, 0f), new Vector2(1f, 0f),
            new Vector2(1f, 0f), new Vector2(-205f, 105f), new Vector2(355f, 150f));

        Image weaponBarrel = CreateImage("Rifle Plasma Barrel", weaponRoot, whiteSprite,
            new Color(0.19f, 0.29f, 0.35f, 1f));
        Anchor(weaponBarrel.rectTransform, new Vector2(1f, 0f), new Vector2(1f, 0f),
            new Vector2(1f, 0f), new Vector2(-250f, 235f), new Vector2(340f, 42f));

        Image barrelTip = CreateImage("Barrel Muzzle Ring", weaponRoot, whiteSprite,
            new Color(0.35f, 0.55f, 0.62f, 1f));
        Anchor(barrelTip.rectTransform, new Vector2(1f, 0f), new Vector2(1f, 0f),
            new Vector2(1f, 0f), new Vector2(-405f, 235f), new Vector2(30f, 58f));

        Image weaponGrip = CreateImage("Rifle Tactical Grip", weaponRoot, whiteSprite,
            new Color(0.045f, 0.065f, 0.085f, 1f));
        Anchor(weaponGrip.rectTransform, new Vector2(1f, 0f), new Vector2(1f, 0f),
            new Vector2(1f, 0f), new Vector2(-100f, 12f), new Vector2(78f, 145f));

        Image scopeBase = CreateImage("Rifle Scope Base", weaponRoot, whiteSprite,
            new Color(0.07f, 0.11f, 0.14f, 1f));
        Anchor(scopeBase.rectTransform, new Vector2(1f, 0f), new Vector2(1f, 0f),
            new Vector2(1f, 0f), new Vector2(-230f, 300f), new Vector2(125f, 42f));

        Image scopeLens = CreateImage("Rifle Scope Lens", weaponRoot, whiteSprite,
            new Color(0.12f, 0.78f, 0.92f, 0.95f));
        Anchor(scopeLens.rectTransform, new Vector2(1f, 0f), new Vector2(1f, 0f),
            new Vector2(1f, 0f), new Vector2(-245f, 300f), new Vector2(52f, 24f));

        Image topRail = CreateImage("Rifle Top Rail", weaponRoot, whiteSprite,
            new Color(0.32f, 0.42f, 0.47f, 1f));
        Anchor(topRail.rectTransform, new Vector2(1f, 0f), new Vector2(1f, 0f),
            new Vector2(1f, 0f), new Vector2(-220f, 270f), new Vector2(245f, 8f));

        Image energyCore = CreateImage("Weapon Energy Core", weaponRoot, whiteSprite,
            new Color(0.10f, 0.90f, 1f, 1f));
        Anchor(energyCore.rectTransform, new Vector2(1f, 0f), new Vector2(1f, 0f),
            new Vector2(1f, 0f), new Vector2(-220f, 120f), new Vector2(145f, 24f));

        Image energyCoreDark = CreateImage("Energy Core Housing", weaponRoot, whiteSprite,
            new Color(0.025f, 0.07f, 0.09f, 1f));
        energyCoreDark.transform.SetAsFirstSibling();
        Anchor(energyCoreDark.rectTransform, new Vector2(1f, 0f), new Vector2(1f, 0f),
            new Vector2(1f, 0f), new Vector2(-220f, 120f), new Vector2(165f, 42f));
        energyCore.transform.SetAsLastSibling();

        Image sideAccent = CreateImage("Rifle Cyan Side Accent", weaponRoot, whiteSprite,
            new Color(0.10f, 0.75f, 0.88f, 1f));
        Anchor(sideAccent.rectTransform, new Vector2(1f, 0f), new Vector2(1f, 0f),
            new Vector2(1f, 0f), new Vector2(-385f, 145f), new Vector2(8f, 80f));

        Image muzzleFlash = CreateImage("Muzzle Flash", weaponRoot, whiteSprite,
            new Color(0.25f, 0.95f, 1f, 0.9f));
        Anchor(muzzleFlash.rectTransform, new Vector2(1f, 0f), new Vector2(1f, 0f),
            new Vector2(1f, 0f), new Vector2(-420f, 235f), new Vector2(75f, 75f));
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
        effectsData.FindProperty("battleController").objectReferenceValue = networkController;
        effectsData.ApplyModifiedPropertiesWithoutUndo();
        fireButton.onClick.AddListener(effects.Fire);

        Button reloadButton = CreateActionButton(
            "RELOAD Button", canvasObject.transform, whiteSprite,
            "RELOAD", new Vector2(-285f, 95f), new Vector2(135f, 90f)
        );
        reloadButton.onClick.AddListener(effects.Reload);

        RectTransform reticle = CreateCrosshair(canvasObject.transform, whiteSprite);

        GameObject aimObject = new GameObject("Touch Aim Controller");
        TouchAimController aimController = aimObject.AddComponent<TouchAimController>();
        SerializedObject aimData = new SerializedObject(aimController);
        aimData.FindProperty("reticle").objectReferenceValue = reticle;
        aimData.FindProperty("weaponRoot").objectReferenceValue = weaponRoot;
        aimData.ApplyModifiedPropertiesWithoutUndo();

        SerializedObject effectsReferences = new SerializedObject(effects);
        effectsReferences.FindProperty("aimController").objectReferenceValue = aimController;
        effectsReferences.ApplyModifiedPropertiesWithoutUndo();

        CreateText("Aim Hint", canvasObject.transform, whiteSprite,
            "DRAG TO AIM", 18, TextAnchor.MiddleLeft,
            new Vector2(0f, 0f), new Vector2(0.5f, 0f),
            new Vector2(0f, 0f), new Vector2(28f, 190f), new Vector2(220f, 34f),
            new Color(0.45f, 0.88f, 0.95f, 0.85f));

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

    private static InputField CreateNetworkAddressInput(Transform parent, Sprite sprite,
        Vector2 position)
    {
        Image background = CreateImage("Host IPv4 Input Background", parent, sprite,
            new Color(0.025f, 0.07f, 0.10f, 0.95f));
        Anchor(background.rectTransform, new Vector2(0.5f, 1f), new Vector2(0.5f, 1f),
            new Vector2(0.5f, 1f), position, new Vector2(330f, 48f));

        GameObject textObject = new GameObject("Input Text",
            typeof(RectTransform), typeof(CanvasRenderer), typeof(Text));
        textObject.transform.SetParent(background.transform, false);
        Text valueText = textObject.GetComponent<Text>();
        valueText.font = Resources.GetBuiltinResource<Font>("Arial.ttf");
        valueText.fontSize = 20;
        valueText.color = Color.white;
        valueText.alignment = TextAnchor.MiddleLeft;
        valueText.supportRichText = false;
        Stretch(valueText.rectTransform);
        valueText.rectTransform.offsetMin = new Vector2(12f, 3f);
        valueText.rectTransform.offsetMax = new Vector2(-12f, -3f);

        GameObject placeholderObject = new GameObject("Placeholder",
            typeof(RectTransform), typeof(CanvasRenderer), typeof(Text));
        placeholderObject.transform.SetParent(background.transform, false);
        Text placeholder = placeholderObject.GetComponent<Text>();
        placeholder.font = Resources.GetBuiltinResource<Font>("Arial.ttf");
        placeholder.fontSize = 18;
        placeholder.fontStyle = FontStyle.Italic;
        placeholder.color = new Color(0.6f, 0.7f, 0.75f, 0.8f);
        placeholder.text = "Host IPv4 e.g. 192.168.1.10";
        placeholder.alignment = TextAnchor.MiddleLeft;
        Stretch(placeholder.rectTransform);
        placeholder.rectTransform.offsetMin = new Vector2(12f, 3f);
        placeholder.rectTransform.offsetMax = new Vector2(-12f, -3f);

        InputField input = background.gameObject.AddComponent<InputField>();
        input.targetGraphic = background;
        input.textComponent = valueText;
        input.placeholder = placeholder;
        input.characterLimit = 15;
        input.contentType = InputField.ContentType.DecimalNumber;
        input.lineType = InputField.LineType.SingleLine;
        return input;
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

    private static Button CreateActionButton(string name, Transform parent, Sprite sprite,
        string labelText, Vector2 position, Vector2 size)
    {
        Image image = CreateImage(name, parent, sprite,
            new Color(0.045f, 0.28f, 0.36f, 0.94f));
        Anchor(image.rectTransform, new Vector2(1f, 0f), new Vector2(1f, 0f),
            new Vector2(1f, 0f), position, size);

        Button button = image.gameObject.AddComponent<Button>();
        button.targetGraphic = image;

        Text label = CreateText(name + " Label", image.transform, sprite,
            labelText, 19, TextAnchor.MiddleCenter,
            Vector2.zero, Vector2.one, new Vector2(0.5f, 0.5f));
        label.rectTransform.offsetMin = Vector2.zero;
        label.rectTransform.offsetMax = Vector2.zero;
        return button;
    }

    private static RectTransform CreateCrosshair(Transform parent, Sprite sprite)
    {
        GameObject rootObject = new GameObject("Aim Reticle", typeof(RectTransform));
        rootObject.transform.SetParent(parent, false);
        RectTransform root = rootObject.GetComponent<RectTransform>();
        Anchor(root, new Vector2(0.5f, 0.5f), new Vector2(0.5f, 0.5f),
            new Vector2(0.5f, 0.5f), Vector2.zero, new Vector2(50f, 50f));

        Color color = new Color(0.35f, 0.95f, 1f, 0.95f);
        Image horizontal = CreateImage("Crosshair Horizontal", root, sprite, color);
        Anchor(horizontal.rectTransform, new Vector2(0.5f, 0.5f), new Vector2(0.5f, 0.5f),
            new Vector2(0.5f, 0.5f), Vector2.zero, new Vector2(34f, 3f));
        Image vertical = CreateImage("Crosshair Vertical", root, sprite, color);
        Anchor(vertical.rectTransform, new Vector2(0.5f, 0.5f), new Vector2(0.5f, 0.5f),
            new Vector2(0.5f, 0.5f), Vector2.zero, new Vector2(3f, 34f));
        return root;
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
