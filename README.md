# CrossFollow - Fallout 4 NPC Follow Mod

Press **L** to order the player character to follow the NPC under your crosshair.
Player navigates to the NPC in real-time; stops when within 0.6m and the NPC has stopped moving.  
If you encounter any bugs, please report them, or use Cursor to modify the code; the documentation explains this clearly, and the AI can understand it.

## Requirements

| Component | Version / Source |
|-----------|-----------------|
| Fallout 4 | 1.10.163 |
| F4SE | 0.6.23+ |
| LL FourPlay | Community F4SE plugin (for crosshair detection) |
| Mod Organizer 2 | recommended |

## Quick Install

1. Copy the mod folder `CrossFollow-Dev/` into your MO2 `mods/` directory
2. Enable `CrossFollow-Dev` in MO2 (place it late in your load order)
3. Launch via **F4SE**
4. In-game: look at an NPC and press **L**

## How It Works

### Controls

| Input | Action |
|-------|--------|
| **L** | Target crosshair NPC → player starts following |
| **L** again | Stop following + toggle off |
| Any movement / jump / sneak | Stop following |
| ESC / Space / Left Shift | Stop following |

### Behaviour

- Player runs toward the NPC using `PathToReference` navmesh navigation
- Direction is re-evaluated **every 0.15s** — if the NPC moves, the player smoothly turns to follow
- When the NPC stops and the player is within **0.6m**, the player also stops
- If the NPC resumes walking and the gap exceeds **3m**, the player automatically resumes chasing
- Stops immediately if the NPC dies, unloads, or exceeds **4096 units** distance

### Architecture

```
OnInit / OnPlayerLoadGame
  → Bootstrap()
    → RegisterForKey(76)         ; L key
    → RegisterForControl(...)    ; movement/jump as cancel
    → Register 3 cancel keys     ; ESC/Space/Shift
    → "跟随模组：已就绪"

OnKeyDown(76) [L]
  → GetCrosshairNPC()           ; LL_FourPlay.LastCrossHairRef()
  → StartFollowing(target)
    → SetPlayerAIDriven(true)
    → PlaceAtMe XMarkerHeading
    → StartTimer(0.15s)          ; FollowTick loop

FollowTick() [every 0.15s]
  → marker.MoveTo(NPC)
  → gap = player.GetDistance(NPC)
  → if gap > 3m         → chase
  → if gap ≤ 0.6m + NPC idle → stop
  → if chasing: player.PathToReference(marker, 1.0)
```

## Build

```powershell
# Build ESP + compile script
cd mod-dev
.\apply-travel-esp.bat

# Or individually:
python create-follow-travel-esp.py
powershell -NoProfile -File compile.ps1 -Compiler caprica
```

## Debug Logging

Enable Papyrus logging in `Fallout4Custom.ini`:

```ini
[Papyrus]
bEnableLogging=1
bEnableTrace=1
bLoadDebugInformation=1
```

Log file: `My Games\Fallout4\Logs\Script\Papyrus.0.log`

Look for `MyMod Follow` — traces cover bootstrap, key presses, tick loop, speed changes, and stop events.

## Project Structure

```
mod-dev/
├── create-follow-travel-esp.py   # Python: build ESP with QUST + PACK records
├── compile.ps1                   # Papyrus compiler (Caprica)
├── apply-travel-esp.bat          # One-shot: ESP + compile
├── config.ps1                    # Path config
└── STATUS.md                     # Full dev journal & bug history

Mod Organizer 2/mods/CrossFollow-Dev/
├── CrossFollow-Dev.esp                 # Quest + Package records
└── Scripts/
    ├── Source/
    │   ├── User/MyMod/FollowQuest.psc  # Main script
    │   ├── Quest.psc                   # Stub
    │   └── Actor.psc                   # Stub
    └── User/MyMod/FollowQuest.pex      # Compiled
```

## License

MIT
