using UnityEngine;

public class TouchAimController : MonoBehaviour
{
    [Header("UI References")]
    [SerializeField] private RectTransform reticle;
    [SerializeField] private RectTransform weaponRoot;

    [Header("Aim Settings")]
    [SerializeField] private float sensitivity = 0.75f;
    [SerializeField] private float smoothSpeed = 14f;
    [SerializeField] private float maxHorizontal = 260f;
    [SerializeField] private float maxVertical = 420f;
    [SerializeField] private float weaponFollow = 0.16f;
    [SerializeField] private float idleSway = 2.5f;
    [SerializeField] private float recoilRecovery = 9f;

    private Vector2 aimOffset;
    private Vector2 targetAimOffset;
    private Vector2 reticleHome;
    private Vector2 weaponHome;
    private Vector2 dragOrigin;
    private Vector2 recoilOffset;
    private bool dragging;
    private int activeFingerId = -1;
    private float swayTime;
    private float reticleKick;

    private void Start()
    {
        if (reticle != null)
            reticleHome = reticle.anchoredPosition;
        if (weaponRoot != null)
            weaponHome = weaponRoot.anchoredPosition;
    }

    private void Update()
    {
        ReadAimInput();

        float blend = 1f - Mathf.Exp(-smoothSpeed * Time.unscaledDeltaTime);
        aimOffset = Vector2.Lerp(aimOffset, targetAimOffset, blend);
        recoilOffset = Vector2.Lerp(recoilOffset, Vector2.zero,
            1f - Mathf.Exp(-recoilRecovery * Time.unscaledDeltaTime));
        reticleKick = Mathf.Lerp(reticleKick, 0f,
            1f - Mathf.Exp(-recoilRecovery * Time.unscaledDeltaTime));

        if (reticle != null)
        {
            reticle.anchoredPosition = reticleHome + aimOffset;
            reticle.localScale = Vector3.one * (1f + reticleKick);
        }

        if (weaponRoot != null)
        {
            swayTime += Time.unscaledDeltaTime;
            Vector2 sway = new Vector2(
                Mathf.Sin(swayTime * 1.35f),
                Mathf.Sin(swayTime * 2.1f) * 0.6f
            ) * idleSway;

            weaponRoot.anchoredPosition = weaponHome +
                new Vector2(aimOffset.x * weaponFollow, -aimOffset.y * weaponFollow) +
                sway + recoilOffset;
        }
    }

    private void ReadAimInput()
    {
        if (Input.touchCount > 0)
        {
            if (!dragging)
            {
                for (int i = 0; i < Input.touchCount; i++)
                {
                    Touch candidate = Input.GetTouch(i);
                    if (candidate.phase == TouchPhase.Began &&
                        candidate.position.x < Screen.width * 0.78f)
                    {
                        dragging = true;
                        activeFingerId = candidate.fingerId;
                        dragOrigin = candidate.position;
                        break;
                    }
                }
            }

            if (dragging)
            {
                for (int i = 0; i < Input.touchCount; i++)
                {
                    Touch touch = Input.GetTouch(i);
                    if (touch.fingerId != activeFingerId)
                        continue;

                    if (touch.phase == TouchPhase.Moved)
                    {
                        Vector2 delta = touch.position - dragOrigin;
                        dragOrigin = touch.position;
                        AddAimDelta(delta);
                    }
                    else if (touch.phase == TouchPhase.Ended ||
                             touch.phase == TouchPhase.Canceled)
                    {
                        dragging = false;
                        activeFingerId = -1;
                    }
                    break;
                }
            }
        }
#if UNITY_EDITOR || UNITY_STANDALONE
        else
        {
            if (Input.GetMouseButtonDown(0) &&
                Input.mousePosition.x < Screen.width * 0.78f)
            {
                dragging = true;
                dragOrigin = Input.mousePosition;
            }
            else if (dragging && Input.GetMouseButton(0))
            {
                Vector2 current = Input.mousePosition;
                Vector2 delta = current - dragOrigin;
                dragOrigin = current;
                AddAimDelta(delta);
            }

            if (Input.GetMouseButtonUp(0))
                dragging = false;
        }
#endif
    }

    private void AddAimDelta(Vector2 delta)
    {
        targetAimOffset += delta * sensitivity;
        targetAimOffset.x = Mathf.Clamp(targetAimOffset.x, -maxHorizontal, maxHorizontal);
        targetAimOffset.y = Mathf.Clamp(targetAimOffset.y, -maxVertical, maxVertical);
    }

    public void ApplyRecoil(float strength)
    {
        recoilOffset += new Vector2(Random.Range(-strength * 0.2f, strength * 0.2f), strength);
        reticleKick = Mathf.Min(reticleKick + 0.16f, 0.5f);
    }

    public void RecenterAim()
    {
        targetAimOffset = Vector2.zero;
    }
}
