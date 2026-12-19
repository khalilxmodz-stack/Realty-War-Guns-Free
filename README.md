# Realty War Guns Free

Godot 4.7.2 Android camera-overlay first-person shooter prototype.

## Current prototype (0.10.8)

- Android rear-camera feed through Godot CameraServer / CameraTexture, targeting 1920x1080 (16:9) and choosing the closest supported format; the actual selected size is written to the camera diagnostic log.
- First-person weapon uses the user's textured XM8 Fortune Star glTF model with the supplied base-color, metallic/roughness, emissive and normal maps; the rifle is now displayed by itself without the extra generated arms underneath.
- glTF texture URIs are corrected to match the repository's `models/texture/` directory.
- 3D view model uses a dedicated transparent SubViewport with mobile-friendly materials and disabled mesh shadows.
- Health bar, enemy HP display, 30-round magazine, 120 reserve rounds, reload, and a +35 health medkit.
- Hold FIRE for automatic fire at about 9 shots/second; overlapping audio voices keep rapid shots from cutting each other off.
- GRENADE throws a timed grenade. The host computes the blast at impact and damages the opponent only when their synchronized arena position is inside the blast radius.
- A virtual MOVE joystick lets either player move and evade grenade explosions; player positions are included in the host's 20 Hz state snapshots.
- FIRE and RELOAD play the supplied MP3 effects; reload also animates the weapon view-model.
- Tap ZOOM x2 to magnify the rear-camera view and show a centered transparent scope frame with a white plus reticle; the live camera stays visible through it. Tap again to return to normal view. The scope overlay has a transparent center so it does not hide the camera image.
- Custom touch controls mode: select and drag FIRE, RELOAD, HEAL, and ZOOM buttons; adjust each button's SCALE, COLOR, and OPACITY. Settings are saved in `user://custom_controls.cfg`.
- MENU → WEAPON SETTINGS lets you adjust rifle position X/Y/Z, rotation X/Y/Z, and scale live, then save or reset the view-model. Settings persist in `user://weapon_view.cfg`.
- LAN uses Godot ENet over UDP with Godot's default channel 0 provides separate transfer streams: reliable gameplay commands/confirmations, `unreliable_ordered` 20 Hz state snapshots, and sequenced `unreliable` movement inputs. Movement request sequence numbers discard stale packets. The project leaves ENet's explicit channel count at its default to avoid a Godot 4.7.2 server-side channel/bandwidth argument issue. Snapshot sequence numbers discard stale packets; reliable action IDs reject duplicates and action acknowledgements confirm acceptance.
- LAN join attempts time out after 12 seconds, disconnects free the old peer cleanly, and the host returns to a waiting state when the client leaves.
- One host and one joining client on port 47777. Host validates fire cooldown, ammo, reload state, medkit cooldown, and health before applying changes.
- A button press currently represents a direct-hit event in this camera-overlay prototype; world-space hitboxes, player avatars, and aim-ray collision are not implemented yet.
- Camera frames remain local and are never sent over the network.

## Controls

- Drag on the left side of the screen to move the aim reticle.
- Hold FIRE to fire repeatedly and play the firing sound for each accepted shot.
- Tap RELOAD to refill the magazine, play the reload sound, and animate the rifle.
- Tap ZOOM x2 to turn on the camera magnifier and centered square reticle.
- Tap HEAL +35 to restore health; a cooldown prevents repeated healing.
- Tap GRENADE to throw; use MOVE to move around the small virtual duel arena and evade the blast.
- Open MENU → CUSTOM CONTROLS to reposition FIRE, RELOAD, HEAL, and ZOOM. Tap DONE to save.
- Open MENU → LAN MULTIPLAYER to host or join another phone on the same Wi-Fi network.

## LAN multiplayer

1. Both phones must be connected to the same Wi-Fi network.
2. On the first phone, select MENU → LAN MULTIPLAYER → HOST.
3. On the second phone, enter the first phone's local IPv4 address and select JOIN.
4. The host is authoritative for both players' health, ammunition, reloads, fire cooldown, medkit cooldown, grenade cooldown, movement positions and grenade impact damage. Commands are validated and acknowledged; compact state updates include both player positions and are sent 20 times per second on a separate ordered-unreliable channel.
5. Use LEAVE to disconnect.

UDP port: `47777`. ENet provides reliable delivery for gameplay RPCs. The current prototype supports one host and one client. This does not yet provide public-internet matchmaking or NAT traversal.

## Camera and performance

- The camera targets a 1920x1080, 16:9 feed. It selects the closest supported format exposed by the phone; if 1080p is unavailable, the actual selected resolution is written to the camera diagnostic log.
- If a device does not expose 1280x720, the nearest supported camera format is selected.
- The imported XM8 model is rendered in a 720x480 transparent SubViewport with shadows disabled. The rear camera requests 1080p when available. Weapon Settings can change its local position, rotation and scale and persist those values between sessions. The zoom button scales the camera feed to 1.7x and displays a centered scope overlay.
- The application caps rendering at 60 FPS. Real camera FPS and thermal performance must be tested on a physical Android phone.

## Android build

Godot 4.7.2 with Android export templates is required. Push to `main` or run the **Godot Android Build** workflow. The Android preset includes CAMERA and INTERNET permissions.

## Asset credits

The supplied XM8 Fortune Star glTF includes its original Sketchfab metadata identifying the model author and CC BY 4.0 license. Model credit: alx_flameniro, “A.V.A's Fortune Star Ss 15 Jackpot XM8 Sci-Fi” (https://sketchfab.com/3d-models/avas-fortune-star-ss-15-jackpot-xm8-sci-fi-a712b63c4a924c2c9806e93a03bdf3b8). The firing and reload MP3 effects are the audio files supplied in this repository under `sound/`.

## Grenade and movement

This camera-overlay prototype uses a small virtual 2D arena for movement and grenade proximity because it does not yet have real-world 3D player hitboxes. Use the on-screen MOVE pad to move in the arena. The host computes the grenade impact point and checks the opponent's authoritative position at the end of the 1.15-second flight; damage has distance falloff inside a 2.4-unit blast radius. Grenade cooldown is 8 seconds. Camera images remain local to each phone and are never transmitted over LAN.
