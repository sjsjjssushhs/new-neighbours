# New Neighbours — Premium Smartphone System

A complete, self-contained smartphone system for the New Neighbours Roblox roleplay
game. Everything is created in code: no model files, no StarterGui edits, no external
services. Drop-in scripts only.

## Features

- **Physical phone tool** — black smartphone with screen, camera module, lens, flash,
  speaker and buttons. Automatically created in `StarterPack` at server startup.
- **Raise / lower** — equipping raises a first-person phone view model with a smooth
  animation; unequipping lowers it. The equipped tool also shows in the character's
  hand for other players. R6 and R15 supported.
- **Premium interface** — phone-framed UI with custom gradient wallpapers, rounded app
  icons, clock, date, simulated battery indicator, notification banners and a
  notification center, back button and home indicator, and slide transitions.
  Scaled automatically to fit PC and mobile viewports.
- **Messages** — real server-validated messaging between players in the same server,
  with in-memory history (last 50 messages per conversation).
- **Contacts** — every player currently in the server, with Roblox headshot thumbnails,
  message and call buttons, and live updates on join/leave.
- **Calls** — simulated calling: outgoing ringing, incoming accept/decline, active call
  screen with timer, and a local recents list.
- **Camera** — live in-game viewfinder (mirrors your camera), shutter with flash
  effect, and an album that re-renders up to 12 photo snapshots.
- **Settings** — wallpaper picker and notification sound preference.
- **Security** — every request is validated server-side (types, lengths, same-server
  targets, rate limits, call state rules). No economy or private-data remotes exist.

## Repository structure

```
smartphone-system/
├── README.md
├── docs/
│   └── INSTALLATION.md          <- follow this guide in Roblox Studio
├── server/
│   ├── SmartphoneServer.server.lua       -> ServerScriptService (Script)
│   └── SmartphoneToolSetup.server.lua    -> ServerScriptService (Script)
└── client/
    ├── SmartphoneClient.client.lua       -> StarterPlayerScripts (LocalScript)
    └── modules/
        ├── Config.module.lua             -> SmartphoneModules (ModuleScript "Config")
        ├── UIKit.module.lua              -> SmartphoneModules (ModuleScript "UIKit")
        ├── PhoneUI.module.lua            -> SmartphoneModules (ModuleScript "PhoneUI")
        ├── ViewModel.module.lua          -> SmartphoneModules (ModuleScript "ViewModel")
        └── apps/
            ├── MessagesApp.module.lua    -> SmartphoneModules/apps
            ├── ContactsApp.module.lua    -> SmartphoneModules/apps
            ├── CallsApp.module.lua       -> SmartphoneModules/apps
            ├── CameraApp.module.lua      -> SmartphoneModules/apps
            └── SettingsApp.module.lua    -> SmartphoneModules/apps
```

## RemoteEvent / RemoteFunction names

Created at runtime by `SmartphoneServer` under
`ReplicatedStorage/Smartphone/Remotes` — you do not need to create them in Studio.

| Name | Class | Direction | Purpose |
| --- | --- | --- | --- |
| `GetPlayers` | RemoteFunction | client → server | List players in the same server |
| `GetMessages` | RemoteFunction | client → server | Conversation history (participants only) |
| `SendMessage` | RemoteEvent | client → server | Send a validated message |
| `NewMessage` | RemoteEvent | server → client | Incoming message / sender echo |
| `PlayerListChanged` | RemoteEvent | server → client | Player list refresh |
| `StartCall` | RemoteEvent | client → server | Request a call |
| `RespondCall` | RemoteEvent | client → server | Accept / decline (callee only) |
| `EndCall` | RemoteEvent | client → server | End a call (participant only) |
| `CallState` | RemoteEvent | server → client | ringing / incoming / active / ended |

## Assets and optional configuration

See [INSTALLATION.md](docs/INSTALLATION.md#optional-assets-and-configuration) for the
features that accept optional custom assets: notification sound and hold animations.
Everything else works out of the box with zero assets.
