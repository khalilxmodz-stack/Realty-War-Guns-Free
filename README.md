# Realty War Guns Free

A phone-based augmented-reality FPS prototype using a local rear-camera feed, a fictional sci-fi energy weapon HUD, and a planned Wi-Fi LAN multiplayer mode.

## Current prototype

- Unity 2022.3.62f1
- Android portrait layout
- Rear camera preview through `WebCamTexture`
- On-screen FPS HUD, crosshair, fictional energy rifle and fire button
- Local camera video stays on each device; multiplayer will synchronize gameplay data only

## Create the first scene

1. Open this repository as a Unity project with Unity 2022.3.62f1.
2. Wait for packages to import.
3. In the Unity menu, select **KIX > Create First FPS Camera Scene**.
4. Open `Assets/Scenes/Main.unity` and press Play.

The scene builder is also run automatically by the Android CI build method.

## Android build

The GitHub Actions workflow is in `.github/workflows/android-build.yml`. Add a valid Unity license as the repository Actions secret named `UNITY_LICENSE`, then run the **Unity Android Build** workflow. The build artifact is uploaded to the workflow run.

## Important

This is an early camera/HUD prototype. It does not yet include AR world tracking, player hit detection, or LAN multiplayer. The weapon and firing effect are entirely virtual.

## V0.2 controls and visual updates

- Drag on the left/center area of the screen to move the aim reticle.
- The fictional energy rifle follows the aim slightly and has a subtle idle sway.
- The rifle HUD is assembled from lightweight UI shapes (scope, barrel, receiver, grip, stock and cyan energy core).
- The rear camera feed applies orientation correction and center-crops to fill the display without stretching the image.
- The FIRE button remains on the right side of the HUD.

The aim control currently moves the on-screen reticle only; it does not yet perform world-space AR hit detection or shared multiplayer aiming. The camera and UI still require a Unity Android build and on-device testing.


## V0.3 weapon controls

- The energy rifle has a 30-cell magazine and 120 reserve energy cells.
- Tap **RELOAD** to transfer reserve cells into the magazine.
- Firing is rate-limited and produces a short energy muzzle flash.
- Each shot adds a small visual weapon kick and reticle pulse that smoothly recover.
- Reloading and firing use unscaled time so their timing is not affected by time scale.
- These are local prototype mechanics; no damage or networked hit registration is implemented yet.


## V0.4 LAN health and damage prototype

- Each player starts with 100 HP. A successful energy shot deals 10 prototype damage.
- The host is authoritative for health. The joining player sends shot events; the host sends health snapshots.
- LAN uses compact UDP messages on port 47777. Enter the host phone's local IPv4 address on the joining phone.
- Both phones must use the same Wi-Fi/LAN. Camera video remains local and is never transmitted.
- This prototype supports one host and one joining player. A host rejects additional clients while occupied. Shots currently count as direct hits; AR world-space collision, distance, and line-of-sight checks are not implemented.
- State snapshots are sent at 10 Hz, with a heartbeat and six-second timeout. The UDP receive loop runs on a background thread and passes packets to Unity's main thread.
- Host: tap HOST. Join: enter the host phone's IPv4 address and tap JOIN. Tap LEAVE to disconnect.
- Network smoothness depends on Wi-Fi quality, router client isolation, Android network permissions, and device performance. This has not yet been tested on physical Android devices.
