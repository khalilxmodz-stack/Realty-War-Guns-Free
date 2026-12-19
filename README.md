# Realty War Guns Free

Godot 4.7.2 Android camera-overlay FPS prototype. Android APK export runs through GitHub Actions.

## Current prototype (0.9.0)

- Godot 4.7.2, GDScript, GL Compatibility renderer.
- Immersive Android display and expandable canvas layout to fill wide and tall screen aspect ratios.
- Rear-camera feed through Godot CameraServer / CameraTexture.
- Explicit Android camera format selection before activation.
- RGB, packed YCbCr, split Y/CbCr, and external camera texture paths.
- Camera overlay uses a 960x540 target stream where supported; diagnostic camera status is kept out of the gameplay view.
- First-person weapon is built from real 3D MeshInstance3D geometry and rendered in a transparent SubViewport; it is not a 2D sprite.
- Reduced weapon viewport resolution, disabled weapon-part shadow casting, and visible-only SubViewport updates to reduce rendering work on mobile.
- Top-right MENU with a LAN MULTIPLAYER entry. Host, Join, and Leave controls are inside that panel.
- Touch aim reticle, fire cooldown, 30-cell magazine, 120 reserve cells, and reload.
- Wi-Fi LAN duel over UDP port 47777: one host and one joining client; host-authoritative prototype health.
- Camera frames stay on the local device; only small gameplay packets are sent over LAN.
- COPY LOG button removed from the game interface. Diagnostic logs are still written privately to `user://camera_diagnostic.log` for troubleshooting.

## Open and run

1. Install Godot 4.7.2 with Android export templates.
2. Import `project.godot`.
3. Run `scenes/Main.tscn`.

## Android APK

Push to `main` or manually run **Godot Android Build** in GitHub Actions. Download the APK from that workflow's Artifacts section. The workflow validates project import, exports a signed APK, and verifies its signature.

## LAN multiplayer

1. Tap **MENU** in the top-right corner.
2. Select **LAN MULTIPLAYER**.
3. Connect both phones to the same Wi-Fi network.
4. On the first phone, tap **HOST**.
5. On the second phone, enter the first phone's local IPv4 address and tap **JOIN**.
6. Tap **LEAVE** to disconnect.

UDP port: `47777`. This prototype supports one host and one client. It uses direct-hit events rather than AR collision and does not yet have packet acknowledgement/retry or duplicate suppression.

## Camera troubleshooting

- Grant camera permission when Android asks and keep it enabled in Android App info.
- The app reads `CameraFeed.get_formats()` and calls `CameraFeed.set_format()` before activating the camera.
- It prefers an efficient YUV 4:2:0 format near 960x540 when the device provides one.
- Camera startup messages and failure messages are no longer drawn over gameplay. Diagnostic details remain in `user://camera_diagnostic.log`.
- Camera frames are never sent through the LAN connection.

## Performance notes

The game caps rendering at 60 FPS for more predictable mobile power and thermal behaviour. The camera feed target is lower than 720p when an appropriate device format exists. The weapon is rendered at a reduced SubViewport resolution, with mesh shadows disabled; the viewport updates only when visible.

A successful cloud build does not replace physical-device testing. Actual camera FPS, screen fill, touch response, and thermal performance must still be checked on the target Android phone.
