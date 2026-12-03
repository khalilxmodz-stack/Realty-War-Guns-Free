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

    private IEnumerator Start()
    {
        if (cameraView == null)
        {
            SetStatus("Camera view is not configured.");
            yield break;
        }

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

        cameraView.rectTransform.localEulerAngles =
            new Vector3(0f, 0f, -cameraTexture.videoRotationAngle);

        if (cameraTexture.videoVerticallyMirrored)
        {
            cameraView.uvRect = new Rect(0f, 1f, 1f, -1f);
        }

        SetStatus("");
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
