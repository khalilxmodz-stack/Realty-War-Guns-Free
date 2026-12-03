# Realty War Guns Free

Godot 4.7.2 mobile FPS / camera-overlay prototype. Android export is configured through GitHub Actions and does not require a Unity license.

## Current Godot prototype (0.5.0)

- Godot 4.7.2, GDScript, GL Compatibility renderer.
- Portrait Android interface with rear-camera feed lookup through Godot CameraServer / CameraTexture.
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

## Camera note

Godot 4.7.2 exposes Android camera feeds through CameraServer. The app requests Android camera permission, selects the back-facing feed, and displays it through CameraTexture. Actual camera availability and orientation still require testing on the target phone. The camera feed is never sent over the network.

## Testing status

The Unity project files have been replaced with a Godot project. This migration has not yet been compiled by Godot or tested on physical Android devices. GitHub Actions will reveal whether the selected Godot CI image includes the required Android export templates and SDK for this build.
