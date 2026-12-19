# Realty War Guns Free

Godot 4.7.2 mobile FPS / camera-overlay prototype. Android export is configured through GitHub Actions and does not require a Unity license.

## Current Godot prototype (0.8.0)

- Godot 4.7.2, GDScript, GL Compatibility renderer.
- Portrait Android interface with rear-camera feed lookup through Godot CameraServer / CameraTexture.
- Android camera formats are explicitly selected before opening the feed (required by the Android Camera2 backend).
- Camera format changes are monitored; RGB, packed YCbCr, split Y/CbCr, and external feed types are routed to the correct texture path.
- YCbCr frames are converted to RGB with a shader; the app waits for the first camera frame before reporting the camera as live.
- Fictional energy rifle HUD, touch aim reticle, fire cooldown, 30-cell magazine, 120 reserve cells, and reload.
- Wi-Fi LAN duel over UDP port 47777: one host and one joining client.
- Host-authoritative prototype health (100 HP) and 10 damage per shot.
- Camera frames stay on the local device; only small gameplay packets are sent over LAN.

## Open and run

1. Install Godot 4.7.2 with Android export templates.
2. Import this repository's `project.godot`.
3. Run the main scene at `scenes/Main.tscn`.

## Android APK

The repository contains `export_presets.cfg` and the workflow `.github/workflows/android-build.yml`. Push to `main` or manually run **Godot Android Build** in GitHub Actions. Download the APK from the workflow's Artifacts section.

No `UNITY_LICENSE` secret is used.

## LAN test

1. Connect both Android phones to the same Wi-Fi network.
2. On the first phone, tap **HOST**.
3. Find the first phone's local IPv4 address in Android Wi-Fi details.
4. On the second phone, enter that IPv4 address and tap **JOIN**.
5. Tap **FIRE** to send a prototype hit; tap **LEAVE** to disconnect.

UDP port: `47777`. This prototype supports one host and one client. It uses direct-hit events rather than AR collision. UDP events do not yet have ACK/retry or duplicate suppression, so packets can be lost on weak Wi-Fi.

## Camera troubleshooting

- Grant camera permission when Android asks. The exported Android preset includes the CAMERA permission.
- Keep the camera permission enabled in Android App info. If permission is denied, Android will not provide a usable camera feed.
- The app reads the available entries from `CameraFeed.get_formats()` and calls `CameraFeed.set_format()` before activating the feed. The Android backend starts with no selected format, so calling `set_active(true)` first can fail without opening the camera.
- The app prefers a YUV 4:2:0 stream near 1280x720 to reduce camera conversion overhead. It then listens for `format_changed` and `frame_changed`; Android may deliver split Y and CbCr textures, which must be combined in a shader.
- If the camera still fails on a particular device, tap **COPY LOG** and share `camera_diagnostic.log`. The log includes camera names, formats, permission state, activation status, and first-frame status.
- Camera frames stay local and are never sent through the LAN connection.

## Testing status

GitHub Actions validates Godot project import and Android APK export. A successful cloud build does not replace physical-device testing: the camera permission prompt, rear-camera availability, image orientation, and first frame must still be verified on an Android phone.
