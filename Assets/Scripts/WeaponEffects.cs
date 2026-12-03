using System.Collections;
using UnityEngine;
using UnityEngine.UI;

public class WeaponEffects : MonoBehaviour
{
    [SerializeField] private Image muzzleFlash;
    [SerializeField] private Text ammoText;
    [SerializeField] private TouchAimController aimController;
    [SerializeField] private NetworkBattleController battleController;

    [Header("Energy")]
    [SerializeField] private int magazineCapacity = 30;
    [SerializeField] private int reserveCells = 120;
    [SerializeField] private float reloadDuration = 1.15f;
    [SerializeField] private float fireInterval = 0.14f;
    [SerializeField] private float recoilStrength = 12f;

    private int magazine;
    private float nextFireTime;
    private bool isReloading;
    private Coroutine flashRoutine;
    private Coroutine reloadRoutine;

    private void Start()
    {
        magazine = magazineCapacity;
        if (muzzleFlash != null)
            muzzleFlash.enabled = false;

        UpdateAmmo();
    }

    public void Fire()
    {
        if (isReloading || Time.unscaledTime < nextFireTime)
            return;

        if (magazine <= 0)
        {
            if (ammoText != null)
                ammoText.text = reserveCells > 0 ? "PRESS RELOAD" : "ENERGY EMPTY";
            return;
        }

        nextFireTime = Time.unscaledTime + fireInterval;
        magazine--;
        UpdateAmmo();
        if (battleController != null) battleController.RegisterLocalShot();

        if (aimController != null)
            aimController.ApplyRecoil(recoilStrength);

        if (flashRoutine != null)
            StopCoroutine(flashRoutine);

        flashRoutine = StartCoroutine(ShowMuzzleFlash());
    }

    public void Reload()
    {
        if (isReloading || magazine >= magazineCapacity || reserveCells <= 0)
            return;

        if (reloadRoutine != null)
            StopCoroutine(reloadRoutine);

        reloadRoutine = StartCoroutine(ReloadRoutine());
    }

    private IEnumerator ReloadRoutine()
    {
        isReloading = true;
        if (ammoText != null)
            ammoText.text = "RELOADING...";
        
        yield return new WaitForSecondsRealtime(reloadDuration);

        int needed = magazineCapacity - magazine;
        int transferred = Mathf.Min(needed, reserveCells);
        magazine += transferred;
        reserveCells -= transferred;

        isReloading = false;
        reloadRoutine = null;
        UpdateAmmo();
    }

    private IEnumerator ShowMuzzleFlash()
    {
        if (muzzleFlash != null)
        {
            muzzleFlash.enabled = true;
            yield return new WaitForSecondsRealtime(0.055f);
            muzzleFlash.enabled = false;
        }

        flashRoutine = null;
    }

    private void UpdateAmmo()
    {
        if (ammoText != null)
            ammoText.text = "ENERGY  " + magazine.ToString("00") +
                " / " + reserveCells.ToString("000");
    }

    private void OnDisable()
    {
        if (flashRoutine != null)
            StopCoroutine(flashRoutine);
        if (reloadRoutine != null)
            StopCoroutine(reloadRoutine);
    }
}
