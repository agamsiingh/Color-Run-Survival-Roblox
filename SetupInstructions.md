# Color Run Survival — Roblox Studio Setup Guide

## Quick Overview

This game consists of **5 scripts** that go into specific locations in Roblox Studio's Explorer panel. No manual UI, Part, or Folder creation is needed — everything is generated programmatically.

---

## Step 1: Create a New Place

1. Open **Roblox Studio**
2. Click **New** → select **Baseplate** template
3. **Delete** the default Baseplate part from Workspace (the game creates its own arena)

---

## Step 2: Add Scripts to Roblox Studio

### 📁 ReplicatedStorage (2 ModuleScripts)

1. In Explorer, click **ReplicatedStorage**
2. Right-click → **Insert Object** → **ModuleScript**
3. Rename it to **`GameConfig`**
4. Paste the contents of `src/ReplicatedStorage/GameConfig.luau`
5. Repeat: create another **ModuleScript** named **`ArenaBuilder`**
6. Paste the contents of `src/ReplicatedStorage/ArenaBuilder.luau`

### 📁 ServerScriptService (2 Scripts)

1. In Explorer, click **ServerScriptService**
2. Right-click → **Insert Object** → **Script** (regular server Script)
3. Rename it to **`DataManager`**
4. Paste the contents of `src/ServerScriptService/DataManager.server.luau`
5. Repeat: create another **Script** named **`GameManager`**
6. Paste the contents of `src/ServerScriptService/GameManager.server.luau`

> ⚠️ **Important:** These must be **Script** (server), NOT **LocalScript**!

### 📁 StarterPlayerScripts (1 LocalScript)

1. In Explorer, expand **StarterPlayer** → click **StarterPlayerScripts**
2. Right-click → **Insert Object** → **LocalScript**
3. Rename it to **`GameClient`**
4. Paste the contents of `src/StarterPlayerScripts/GameClient.client.luau`

> ⚠️ **Important:** This must be a **LocalScript**, NOT a regular Script!

---

## Step 3: Game Settings

### Enable Studio API Access (for DataStore testing)

1. Go to **Home** tab → **Game Settings** (or **File → Game Settings**)
2. Under **Security**, enable **"Enable Studio Access to API Services"**
3. This allows DataStoreService to work in test mode

### Lighting (Optional Polish)

For a nicer look, add these to the **Lighting** service:

1. Right-click **Lighting** → Insert Object → **Atmosphere**
   - Density: `0.3`
   - Color: `(180, 195, 230)`
   
2. Right-click **Lighting** → Insert Object → **Bloom**
   - Intensity: `0.3`
   - Size: `24`
   - Threshold: `0.9`

3. Right-click **Lighting** → Insert Object → **ColorCorrectionEffect**
   - Saturation: `0.15`
   - Contrast: `0.05`

4. Set **Lighting** properties:
   - Ambient: `(50, 50, 60)`
   - ClockTime: `14` (afternoon sun)
   - EnvironmentDiffuseScale: `0.5`

---

## Step 4: Test the Game

### Local Test (1 player — limited, won't start game)

- Click **Play** — you'll see the lobby and "Waiting for players" status
- The game needs 2+ players to start rounds

### Multi-Player Test (Recommended)

1. Go to the **Test** tab in the top ribbon
2. Change **Players** dropdown to **2** (or more)
3. Click **Start** (not Play)
4. Two Roblox Studio windows will open, each as a different player
5. The game will start automatically when 2 players are detected!

---

## Step 5: Publish & Play Online

1. **File** → **Publish to Roblox**
2. Create or select a game
3. After publishing, click **File** → **Game Settings** and configure:
   - Max Players: 20 (or your preference)
   - Genre: Action
4. Visit the game page on roblox.com to play with friends!

---

## Final Explorer Hierarchy

After setup, your Explorer should look like this:

```
game
├── Workspace
│   └── (empty — Arena is auto-generated)
├── ServerScriptService
│   ├── DataManager (Script)
│   └── GameManager (Script)
├── ReplicatedStorage
│   ├── GameConfig (ModuleScript)
│   └── ArenaBuilder (ModuleScript)
│   └── RemoteEvents (Folder, auto-created at runtime)
│   └── RemoteFunctions (Folder, auto-created at runtime)
├── StarterPlayer
│   └── StarterPlayerScripts
│       └── GameClient (LocalScript)
├── Lighting
│   ├── Atmosphere (optional)
│   ├── Bloom (optional)
│   └── ColorCorrectionEffect (optional)
└── SoundService
    └── (Sounds auto-created at runtime by GameManager)
```

---

## Troubleshooting

| Problem | Solution |
|---------|----------|
| "Waiting for players" never ends | Use multi-player test (Test tab → 2 players → Start) |
| DataStore errors in output | Enable Studio API Access in Game Settings → Security |
| Tiles don't appear | Check that `ArenaBuilder` ModuleScript is directly in ReplicatedStorage |
| No UI on screen | Check that `GameClient` is a **LocalScript** in **StarterPlayerScripts** |
| Scripts not running | Ensure Script types are correct (Script for server, LocalScript for client, ModuleScript for modules) |
| Sounds not playing | Normal in Studio testing — Roblox audio library IDs may need a published game to load |

---

## Script Summary

| Script | Type | Location | Purpose |
|--------|------|----------|---------|
| `GameConfig` | ModuleScript | ReplicatedStorage | Shared constants (colors, timing, arena size) |
| `ArenaBuilder` | ModuleScript | ReplicatedStorage | Generates/destroys the tile arena |
| `DataManager` | Script | ServerScriptService | Saves player Coins & Wins via DataStoreService |
| `GameManager` | Script | ServerScriptService | Main game loop, rounds, elimination, anti-exploit |
| `GameClient` | LocalScript | StarterPlayerScripts | All client UI, animations, effects |

---

## Customization Tips

- **Change colors:** Edit `GameConfig.COLORS` table
- **Adjust timing:** Modify `ROUND_TIME`, `INTERMISSION_TIME` in GameConfig
- **Bigger arena:** Change `ARENA_COLUMNS` and `ARENA_ROWS` in GameConfig
- **More rewards:** Adjust `COINS_PER_WIN` and `COINS_PER_ROUND` in GameConfig
- **Custom sounds:** Replace the `rbxassetid://` IDs in GameManager with your own audio assets
