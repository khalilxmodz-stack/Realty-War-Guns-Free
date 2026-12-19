# Realty War Guns Free

**Version:** 0.11.0  
**Engine:** Godot 4.7.2  
**Platform:** Android (ARM32 and ARM64)  
**Project:** Mobile 3D first-person shooter prototype

Realty War Guns Free is a lightweight 3D FPS arena prototype. The active match view uses a real Godot `Camera3D`; the old rear-camera overlay is not used by the gameplay scene.

## Features

- First-person 3D camera with touch-drag aiming and a centered reticle.
- Procedural 3D humanoid avatars for the host and client, plus a practice target in offline mode.
- Separate physics hitboxes for the head and torso.
- Server-side `RayCast3D.force_raycast_update()` hit detection. Accepted shots consume ammunition, but only a ray that first intersects the opponent's hitbox can cause damage.
- Arena walls and floor participate in physics queries, so a wall can block a shot.
- Body hits deal 12 HP; head hits deal 30 HP.
- Offline target practice uses the same 3D raycast and hitbox path.
- MP5 first-person view-model loaded from `models/mp5/scene.gltf`, with a low-poly MP5 fallback if import fails.
- MP5 firing effect: `sound/mp5-sound.mp3`.
- Reload effect: `sound/reload-gun-sound_CpHCnmK.mp3`.
- 30-round magazine, 120 reserve rounds, reload animation, health bar, medkit and grenade controls.
- Customisable action-button positions, scale, colour and opacity.
- MP5 view-model position, rotation and scale settings.
- Wi-Fi LAN multiplayer using Godot ENet over UDP port `47777`, with one host and one client.

## Controls

- **Aim:** drag on the open screen area. This rotates the real 3D camera; it does not only move the HUD crosshair.
- **Move:** use the left virtual joystick. Movement is relative to the camera's horizontal facing direction.
- **FIRE:** hold to fire automatically at approximately 9 shots per second.
- **RELOAD:** refill the magazine from reserve ammunition.
- **HEAL +35:** restore up to 35 HP when the medkit cooldown has expired.
- **GRENADE:** throw a grenade.
- **ZOOM x2:** narrow the 3D camera field of view.
- **MENU → LAN MULTIPLAYER:** host or join a match on the same Wi-Fi network.
- **MENU → CUSTOM CONTROLS:** reposition and customise the action buttons.
- **MENU → WEAPON SETTINGS:** adjust the MP5 view-model.

Touching the movement pad is excluded from camera-look input. On desktop, hold the right mouse button and drag to rotate the camera.

## Hit detection

Firing no longer applies automatic damage merely because a fire event was accepted.

1. The local `Camera3D` supplies the forward aiming direction.
2. The client includes this direction with the fire request.
3. The host uses the shooter's server-known avatar position as the ray origin.
4. The host updates a dedicated RayCast3D against arena geometry and player hitboxes.
5. Damage is applied only when the first hit is the opponent's head or torso hitbox.

An accepted miss still consumes one round. A wall or other arena collider in front of the player hitbox blocks the hit. The head hitbox deals 30 HP and the torso hitbox deals 12 HP. The offline practice target uses this same raycast path.

## LAN multiplayer

1. Connect both phones to the same Wi-Fi network.
2. On the first phone, select **MENU → LAN MULTIPLAYER → HOST**.
3. On the second phone, enter the first phone's local IPv4 address and select **JOIN**.
4. Move and aim normally. The host validates firing cooldown, ammunition, reloads, healing and grenade cooldowns, and is authoritative for player health and confirmed hitbox damage.
5. Select **LEAVE** to disconnect.

The prototype supports one host and one client on UDP port `47777`. It does not provide public matchmaking, accounts, dedicated servers or NAT traversal.

## Current scope and limitations

- Character visuals are procedural 3D humanoid shapes with physics bodies and separate head/torso hitboxes. Imported rigged character models and skeletal animation are not included yet.
- Player movement remains planar: the existing 2D movement state is mapped to the 3D arena's X/Z plane. Jumping, crouching and vertical movement are not implemented.
- Grenade flight and blast proximity still use the existing planar arena simulation; grenade collision has not yet been converted to 3D physics.
- The MP5 is currently a first-person view-model. Weapon switching and third-person weapon attachments are not implemented.
- Physical Android testing is still required for touch sensitivity, rendering performance, frame rate and thermal behaviour.

## Android build

Use Godot **4.7.2** and the matching Android export templates. Every push to `main` starts the **Godot Android Build** workflow. It imports the project, performs a headless startup smoke test and a body/head/miss hitbox test, exports a signed debug APK and uploads the `Realty-War-Guns-Free-Android` artifact.

The Android preset targets both `armeabi-v7a` and `arm64-v8a`. It requests Internet and network-state permissions for LAN play. Camera permission is disabled because the active gameplay scene uses a Godot 3D camera, not the phone's rear camera.

## Assets and credits

- **MP5 model:** Long Nguyễn, “Mp5”, Sketchfab. The model metadata declares CC BY 4.0: https://sketchfab.com/3d-models/mp5-fa9b8914fda34acb9a54fa64e99d5608
- The previous XM8 files remain under `models/` as unused reference assets; the active weapon is the MP5 in `models/mp5/`.
- Firing, reload and grenade effects are stored in `sound/`.

