using System.Collections;
using UnityEngine;
using UnityEngine.UI;

public class WeaponEffects : MonoBehaviour
{
    [SerializeField] private Image muzzleFlash;
    [SerializeField] private Text ammoText;

    private int energyCells = 30;
    private Coroutine flashRoutine;

    private void Start()
    {
        if (muzzleFlash != null)
            muzzleFlash.enabled = false;

        UpdateAmmo();
    }

    public void Fire()
    {
        if (energyCells <= 0)
        {
            if (ammoText != null)
                ammoText.text = "ENERGY EMPTY";
            return;
        }

        energyCells--;
        UpdateAmmo();

        if (flashRoutine != null)
            StopCoroutine(flashRoutine);

        flashRoutine = StartCoroutine(ShowMuzzleFlash());
    }

    private IEnumerator ShowMuzzleFlash()
    {
        if (muzzleFlash != null)
        {
            muzzleFlash.enabled = true;
            yield return new WaitForSecondsRealtime(0.07f);
            muzzleFlash.enabled = false;
        }

        flashRoutine = null;
    }

    private void UpdateAmmo()
    {
        if (ammoText != null)
            ammoText.text = "ENERGY  " + energyCells.ToString("00");
    }
}
