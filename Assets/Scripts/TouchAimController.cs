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

    private Vector2 aimOffset;
    private Vector2 targetAimOffset;
    private Vector2 reticleHome;
    private Vector2 weaponHome;
    private Vector2 dragOrigin;
    private bool dragging;
    private int activeFingerId = -1;
    private float swayTime;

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

        if (reticle != null)
            reticle.anchoredPosition = reticleHome + aimOffset;

        if (weaponRoot != null)
        {
            swayTime += Time.unscaledDeltaTime;
            Vector2 sway = new Vector2(
                Mathf.Sin(swayTime * 1.35f),
                Mathf.Sin(swayTime * 2.1f) * 0.6f
            ) * idleSway;

            weaponRoot.anchoredPosition = weaponHome +
                new Vector2(aimOffset.x * weaponFollow, -aimOffset.y * weaponFollow) + sway;
        }
    }

    private void ReadAimInput()
    {
        if (Input.touchCount > 0)
        {
            for (int i = 0; i < Input.touchCount; i++)
            {
                Touch touch = Input.GetTouch(i);

                if (touch.phase == TouchPhase.Began && touch.position.x < Screen.width * 0.78f)
                {
                    dragging = true;
                    activeFingerId = touch.fingerId;
                    dragOrigin = touch.position;
                }
                else if (dragging && touch.fingerId == activeFingerId)
                {
                    if (touch.phase == TouchPhase.Moved)
                    {
                        Vector2 delta = touch.position - dragOrigin;
                        dragOrigin = touch.position;
                        AddAimDelta(delta);
                    }
                    else if (touch.phase == TouchPhase.Ended || touch.phase == TouchPhase.Canceled)
                    {
                        dragging = false;
                        activeFingerId = -1;
                    }
                }
            }
        }
#if UNITY_EDITOR || UNITY_STANDALONE
        else
        {
            if (Input.GetMouseButtonDown(0) && Input.mousePosition.x < Screen.width * 0.78f)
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

    public void RecenterAim()
    {
        targetAimOffset = Vector2.zero;
    }
}