# Realty War Guns Free

**Version:** 0.12.0  
**Engine:** Godot 4.7.2  
**Platform:** Android (ARM32 and ARM64)  
**Project:** Mobile camera-passthrough AR combat prototype

Realty War Guns Free is designed around fighting in the player's real surroundings rather than loading a traditional arena map. The Android build opens the rear camera and renders the 3D game scene over the live camera image.

## Current AR gameplay

- **Live rear-camera background:** Godot's CameraServer rear feed is selected and rendered by `Environment.BG_CAMERA_FEED`, including automatic handling of common YCbCr camera formats.
- **No fixed maps:** the rendered arena floor, walls and decorative floor markings have been removed. Play against virtual characters while viewing your real room or an outdoor space through the phone camera.
- **Home / Outdoor range profiles:** the menu changes the virtual practice target distance for a closer indoor session or a longer outdoor session. These are gameplay distance presets, not scanned room measurements.
- **Motion aiming:** Android gyroscope rotation updates the 3D aiming camera. Motion aiming is enabled by default on mobile and can be switched off in the menu; touch-drag aiming remains available.
- **3D combat:** procedural humanoid player models, separate head and torso hitboxes, and RayCast3D hit validation are retained.
- **MP5 view model:** the imported MP5 model is used with its firing and reload audio.
- **Practice and Wi-Fi LAN:** offline target practice and one-host/one-client LAN play remain available.

## Controls

- **Aim:** rotate the phone with Motion Aim enabled, or drag on an open area of the screen.
- **Move:** use the left virtual joystick for the existing virtual player-position control.
- **FIRE:** hold to fire automatically.
- **RELOAD:** refill the magazine from reserve ammunition.
- **HEAL +35:** restore health when the medkit cooldown has expired.
- **GRENADE:** throw a grenade.
- **ZOOM x2:** narrow the virtual 3D camera field of view.
- **MENU → MOTION AIM:** enable or disable gyroscope aiming.
- **MENU → RANGE:** switch between HOME and OUTDOOR virtual engagement distances.
- **MENU → LAN MULTIPLAYER:** host or join another phone on the same Wi-Fi network.

## Hit detection

Firing does not apply damage merely because a fire request was accepted.

1. The local 3D aiming camera supplies the forward direction.
2. The client sends that direction with the fire request.
3. The host uses the shooter's server-known avatar position as the ray origin.
4. A dedicated `RayCast3D` checks the opponent's head and torso hitboxes.
5. Damage is applied only when the first physics hit is the opponent's hitbox.

Body hits deal 12 HP and head hits deal 30 HP. An accepted miss consumes ammunition but causes no damage. The automated combat smoke test checks body, head and miss behaviour.

## Multiplayer

1. Connect both devices to the same Wi-Fi network.
2. On the first phone, select **MENU → LAN MULTIPLAYER → HOST**.
3. On the second phone, enter the host's local IPv4 address and select **JOIN**.
4. The host validates firing cooldowns, ammunition, reloads, healing, grenades and hitbox damage.

The prototype supports one host and one client over UDP port `47777`. It does not provide public matchmaking, accounts, dedicated servers or NAT traversal.

## AR tracking status and limitations

This version provides **live camera passthrough with 3D overlays and gyroscope-based aiming**. It is a practical first AR gameplay layer and works without loading a map.

It does **not yet include full ARCore/ARKit world tracking**. In particular, it does not detect floors or walls, create persistent 6DoF world anchors, estimate room depth, or occlude virtual characters behind real furniture. Gyroscope aiming tracks phone rotation, not the phone's physical translation through the room. The HOME and OUTDOOR choices only change virtual target distance; they do not scan or measure the surroundings.

Because there is no real-world depth map yet, virtual opponents can appear over physical objects and the raycast cannot use real walls as occluders. Do not use this prototype while walking, near roads, stairs, traffic or other people. Keep the play area clear and use only the phone's virtual controls; never point a real weapon at anyone.

The existing virtual joystick still changes the game's network player coordinates. It is not a substitute for ARCore positional tracking.

## Android build

Use Godot **4.7.2** and matching Android export templates. The Android export now requests camera permission and enables gyroscope input. The preset continues to target both `armeabi-v7a` and `arm64-v8a` for broader device compatibility.

Every push to `main` starts **Godot Android Build**. CI imports the project, runs a headless startup smoke test, runs combat hitbox tests, validates AR scene configuration, exports a signed debug APK and uploads the `Realty-War-Guns-Free-Android` artifact.

A live rear-camera feed and gyroscope require a real supported Android device; headless CI cannot verify the physical camera or sensor behaviour. Test camera permission and frame orientation on the phone after installing the APK.

## Assets and credits

- **MP5 model:** Long Nguyễn, “Mp5”, Sketchfab. The model metadata declares CC BY 4.0: https://sketchfab.com/3d-models/mp5-fa9b8914fda34acb9a54fa64e99d5608
- The previous XM8 files remain under `models/` as unused reference assets.
- Firing, reload and grenade effects are stored in `sound/`.
