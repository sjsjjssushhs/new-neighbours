# Merged Smartphone System (2 scripts)

The same smartphone system as `smartphone-system/`, merged into the minimum number of
scripts Roblox allows:

| File | Studio location | Script name | Type |
| --- | --- | --- | --- |
| `server/SmartphoneServer.lua` | ServerScriptService | `SmartphoneServer` | Script (Server) |
| `client/SmartphoneClient.lua` | StarterPlayer > StarterPlayerScripts | `SmartphoneClient` | LocalScript |

- Paste each file's **entire contents** into the matching script's source.
- **No `SmartphoneModules` folder and no extra module scripts are needed** — everything
  is merged inside the LocalScript.
- The tool setup is included at the bottom of the server script; it creates the
  **Smartphone** tool in `StarterPack` when the server starts (press Play).
- To customise, edit the `Config` block near the top of the LocalScript (wallpapers,
  colors, optional notification sound and hold animation IDs).

A single script cannot work for both server and client: Roblox runs Scripts and
LocalScripts in separate environments, and secure multiplayer (messages, contacts,
calls) requires the server half.

Full feature list, remote names, security model and troubleshooting:
[installation guide](../smartphone-system/docs/INSTALLATION.md).
