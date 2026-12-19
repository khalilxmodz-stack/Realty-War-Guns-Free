# Realty War Guns Free

Godot 4.7.2 Android camera-overlay first-person shooter prototype.

## Current prototype (0.10.0)

- Android rear-camera feed through Godot CameraServer / CameraTexture, selecting a supported format nearest to 1280x720.
- First-person 3D rifle view model aimed away from the camera along the depth axis, with low-poly 3D forearms and gloves.
- 3D view model uses a dedicated transparent SubViewport with mobile-friendly materials and disabled mesh shadows.
- Health bar, enemy HP display, 30-round magazine, 120 reserve rounds, reload, and a +35 health medkit.
- Custom touch controls mode: drag FIRE, RELOAD, and HEAL buttons to new positions; positions are saved in `user://custom_controls.cfg`.
- LAN now uses Godot's ENet high-level multiplayer API over UDP, with reliable RPC messages for shots, reload requests, healing, and authoritative state updates.
- One host and one joining client on port 47777. Host validates fire cooldown, ammo, reload state, medkit cooldown, and health before applying changes.
- A button press currently represents a direct-hit event in this camera-overlay prototype; world-space hitboxes, player avatars, and aim-ray collision are not implemented yet.
- Camera frames remain local and are never sent over the network.

## Controls

- Drag on the left side of the screen to move the aim reticle.
- Tap FIRE to send a shot.
- Tap RELOAD to refill the magazine from reserve.
- Tap HEAL +35 to restore health; a cooldown prevents repeated healing.
- Open MENU → CUSTOM CONTROLS to reposition FIRE, RELOAD, and HEAL. Tap DONE to save.
- Open MENU → LAN MULTIPLAYER to host or join another phone on the same Wi-Fi network.

## LAN multiplayer

1. Both phones must be connected to the same Wi-Fi network.
2. On the first phone, select MENU → LAN MULTIPLAYER → HOST.
3. On the second phone, enter the first phone's local IPv4 address and select JOIN.
4. The host is authoritative for both players' health, ammunition, reloads, fire cooldown, and medkit cooldown.
5. Use LEAVE to disconnect.

UDP port: `47777`. ENet provides reliable delivery for gameplay RPCs. The current prototype supports one host and one client. This does not yet provide public-internet matchmaking or NAT traversal.

## Camera and performance

- The camera selects the supported feed format closest to 1280x720, preferring YUV 4:2:0 where available.
- If a device does not expose 1280x720, the nearest supported camera format is selected.
- The first-person model is low-poly and rendered in a 720x480 transparent SubViewport; unnecessary mesh shadows are disabled.
- The application caps rendering at 60 FPS. Real camera FPS and thermal performance must be tested on a physical Android phone.

## Android build

Godot 4.7.2 with Android export templates is required. Push to `main` or run the **Godot Android Build** workflow. The Android preset includes CAMERA and INTERNET permissions.
