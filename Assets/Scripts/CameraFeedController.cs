using System.Collections;
using UnityEngine;
using UnityEngine.UI;
#if UNITY_ANDROID && !UNITY_EDITOR
using UnityEngine.Android;
#endif

public class CameraFeedController : MonoBehaviour
{
    [SerializeField] private RawImage cameraView;
    [SerializeField] private Text statusText;

    private WebCamTexture cameraTexture;
    private RectTransform viewRect;
    private int lastScreenWidth;
    private int lastScreenHeight;
    private int lastRotation = -1;

    private IEnumerator Start()
    {
        if (cameraView == null)
        {
            SetStatus("Camera view is not configured.");
            yield break;
        }

        viewRect = cameraView.rectTransform;
        cameraView.color = Color.white;
        cameraView.raycastTarget = false;

#if UNITY_ANDROID && !UNITY_EDITOR
        if (!Permission.HasUserAuthorizedPermission(Permission.Camera))
        {
            Permission.RequestUserPermission(Permission.Camera);
            float wait = 0f;
            while (!Permission.HasUserAuthorizedPermission(Permission.Camera) && wait < 12f)
            {
                wait += Time.unscaledDeltaTime;
                yield return null;
            }
        }

        if (!Permission.HasUserAuthorizedPermission(Permission.Camera))
        {
            SetStatus("Camera permission denied. Enable it in Android settings.");
            yield break;
        }
#endif

        WebCamDevice[] devices = WebCamTexture.devices;
        if (devices == null || devices.Length == 0)
        {
            SetStatus("No camera was detected.");
            yield break;
        }

        string selectedCamera = devices[0].name;
        for (int i = 0; i < devices.Length; i++)
        {
            if (!devices[i].isFrontFacing)
            {
                selectedCamera = devices[i].name;
                break;
            }
        }

        cameraTexture = new WebCamTexture(selectedCamera, 1280, 720, 30);
        cameraView.texture = cameraTexture;
        cameraTexture.Play();

        float startupWait = 0f;
        while (cameraTexture.width <= 16 && startupWait < 8f)
        {
            startupWait += Time.unscaledDeltaTime;
            yield return null;
        }

        if (cameraTexture.width <= 16)
        {
            SetStatus("Camera did not start. Check device permission.");
            yield break;
        }

        UpdateCameraLayout();
        SetStatus("");
    }

    private void Update()
    {
        if (cameraTexture == null || !cameraTexture.isPlaying ||
            cameraTexture.width <= 16 || viewRect == null)
            return;

        if (lastScreenWidth != Screen.width ||
            lastScreenHeight != Screen.height ||
            lastRotation != cameraTexture.videoRotationAngle)
        {
            UpdateCameraLayout();
        }
    }

    private void UpdateCameraLayout()
    {
        int rotation = cameraTexture.videoRotationAngle;
        viewRect.localEulerAngles = new Vector3(0f, 0f, -rotation);

        float cameraWidth = cameraTexture.width;
        float cameraHeight = cameraTexture.height;
        if (rotation == 90 || rotation == 270)
        {
            float swap = cameraWidth;
            cameraWidth = cameraHeight;
            cameraHeight = swap;
        }

        float cameraAspect = cameraWidth / cameraHeight;
        float screenAspect = (float)Screen.width / Mathf.Max(1, Screen.height);
        Rect uv = new Rect(0f, 0f, 1f, 1f);

        // Fill the screen without stretching the camera image.
        if (cameraAspect > screenAspect)
        {
            uv.width = screenAspect / cameraAspect;
            uv.x = (1f - uv.width) * 0.5f;
        }
        else
        {
            uv.height = cameraAspect / screenAspect;
            uv.y = (1f - uv.height) * 0.5f;
        }

        if (cameraTexture.videoVerticallyMirrored)
        {
            uv.y += uv.height;
            uv.height = -uv.height;
        }

        cameraView.uvRect = uv;
        lastScreenWidth = Screen.width;
        lastScreenHeight = Screen.height;
        lastRotation = rotation;
    }

    private void SetStatus(string message)
    {
        if (statusText != null)
            statusText.text = message;
    }

    private void OnDestroy()
    {
        if (cameraTexture != null)
        {
            if (cameraTexture.isPlaying)
                cameraTexture.Stop();

            Destroy(cameraTexture);
        }
    }
}