# Installation Guide — New Neighbours Smartphone

Follow these steps in Roblox Studio. The system adds new objects only; it does not
delete or modify any existing game scripts or StarterGui interfaces. The entire phone
UI is created at runtime under `PlayerGui/SmartphoneUI`.

## 1. Server scripts (ServerScriptService)

1. In **ServerScriptService**, create a **Script** named `SmartphoneServer` and paste
   the contents of `server/SmartphoneServer.server.lua` into it. Leave its type as
   **Server** (the default for scripts in ServerScriptService).
2. Create a second **Script** named `SmartphoneToolSetup` and paste the contents of
   `server/SmartphoneToolSetup.server.lua` into it.

At startup the first script creates all remotes under
`ReplicatedStorage/Smartphone/Remotes` (you do not create them manually), and the
second creates the **Smartphone** tool in **StarterPack**.

### Tool: automatic or manual

- **Automatic (recommended):** `SmartphoneToolSetup` builds the tool for you. It does
  nothing if a tool named `Smartphone` already exists in StarterPack, so it is safe to
  keep after a manual setup.
- **Manual alternative:** create a **Tool** named `Smartphone` in StarterPack with
  `RequiresHandle` enabled and these parts, all welded to the Handle with
  WeldConstraints (`CanCollide`, `CanQuery`, `CanTouch` off; detail parts `Massless`):

  | Part | Size | Color | Offset from Handle CFrame |
  | --- | --- | --- | --- |
  | `Handle` | (1, 2.2, 0.12) | RGB 24,24,28, Plastic | — |
  | `Screen` | (0.9, 2.04, 0.02) | RGB 8,8,12, Glass | (0, 0, 0.07) |
  | `Speaker` | (0.3, 0.03, 0.02) | Black, Glass | (0, 1.02, 0.07) |
  | `CameraModule` | (0.34, 0.34, 0.03) | RGB 40,40,46, Plastic | (-0.28, 0.88, -0.075) |
  | `Lens` | (0.14, 0.14, 0.02) | Black, Glass | (-0.28, 0.88, -0.095) |
  | `Flash` | (0.1, 0.06, 0.02) | RGB 240,230,200, Glass | (-0.28, 0.62, -0.075) |
  | `PowerButton` | (0.03, 0.28, 0.06) | RGB 60,60,66, Plastic | (0.515, 0.45, 0) |
  | `VolumeButton` | (0.03, 0.3, 0.06) | RGB 60,60,66, Plastic | (-0.515, 0.1, 0) |

  The front of the phone is the **+Z** face of the Handle — the first-person view
  model relies on this orientation.

## 2. Client scripts (StarterPlayer → StarterPlayerScripts)

Create the following folder structure in **StarterPlayerScripts**:

```
StarterPlayerScripts/
├── SmartphoneClient  (LocalScript)
└── SmartphoneModules  (Folder)
    ├── Config    (ModuleScript)
    ├── UIKit     (ModuleScript)
    ├── PhoneUI   (ModuleScript)
    ├── ViewModel (ModuleScript)
    └── apps  (Folder)
        ├── MessagesApp  (ModuleScript)
        ├── ContactsApp  (ModuleScript)
        ├── CallsApp     (ModuleScript)
        ├── CameraApp    (ModuleScript)
        └── SettingsApp  (ModuleScript)
```

- Paste `client/SmartphoneClient.client.lua` into the **SmartphoneClient LocalScript**.
- Paste each `client/modules/*.module.lua` file into the ModuleScript with the matching
  name (`Config`, `UIKit`, `PhoneUI`, `ViewModel`).
- Paste each `client/modules/apps/*.module.lua` file into the ModuleScript inside
  `apps` with the matching name (`MessagesApp`, `ContactsApp`, `CallsApp`,
  `CameraApp`, `SettingsApp`).

**Names are case-sensitive** — the client requires modules by these exact names.

## 3. Playtest

1. Press Play. The Smartphone tool appears in your Backpack (StarterPack copies it).
2. Equip it: the first-person phone rises into view and the phone interface slides in.
3. The **⌄ button** (top right of the status bar) puts the phone away; **Q** or
   switching tools also unequips it. The home indicator returns to the home screen;
   the **‹ button** goes back one page.
4. Open **Messages** or **Contacts** with a second player in the same server to chat
   and call. Incoming messages show a banner and appear in the **Notifications** app.
5. **Camera** mirrors your view; the shutter stores snapshots in the **Album** tab.
6. **Settings** changes the wallpaper and notification sound preference.

Works on PC and mobile (large touch targets, on-screen keyboard for messages).

## Optional assets and configuration

Edit `SmartphoneModules/Config` to customise:

- **Notification sound:** set `Config.NotificationSoundId` to an audio asset, e.g.
  `"rbxassetid://123456789"`. Leave `""` for no sound (default). The Settings app has
  an on/off toggle.
- **Character hold animation:** set `Config.HoldAnimationIdR15` and/or
  `Config.HoldAnimationIdR6` to a custom Animation asset ID (number) so the character
  physically raises and holds the phone with their arms. Default `0` uses the built-in
  first-person raise animation and needs no assets.
- **Wallpapers:** gradient wallpapers are defined in `Config.Wallpapers` — add your own
  colors or replace them with image IDs if you prefer.

## Notes and limitations

- **Battery** is simulated for gameplay (drains while in use, charges when away).
- **Clock/date** use the player's local device time.
- **Message history** is stored in server memory (last 50 messages per conversation)
  and resets when the server restarts. Messages only work between players in the same
  server; there is no external messaging service.
- **Camera photos** are stored as camera snapshots in client memory (max 12) and reset
  when you leave. The album uses ViewportFrames, which work on PC and mobile.
- **Contacts avatars** use Roblox's official headshot thumbnail API, with an initial
  letter as fallback.
- **R6 and R15** are both supported.

## Security model

- Every remote request is validated on the server: argument types, message length
  (1–280 chars), same-server targets, and rate limits (0.4 s cooldown, max 8 messages
  per 10 s per player; 3 s call cooldown).
- Only the callee can accept/decline a call; only participants can end one; calls end
  automatically when a player leaves or after 30 s of ringing.
- Message history can only be read by its two participants. The player list only ever
  contains players in the current server.
- There are no economy, money, or private-data remotes in this system.

## Troubleshooting

- **"ReplicatedStorage.Smartphone was not created" warning:** the SmartphoneServer
  script is missing or not in ServerScriptService.
- **Modules not found errors:** check the folder/name structure in section 2.
- **Tool missing from Backpack:** check that SmartphoneToolSetup ran, or build the tool
  manually using the table above.
