# Lessons Learned: Fallout 4 Player-Follow-NPC Mod

## Summary

Implementing what sounds trivial — **press L, player follows the NPC under your crosshair** — took 5 rounds of iteration, 11 bugs, and stepping through every minefield in FO4 Papyrus + F4SE + ESP binary structure. Here's every wrong turn and what came out of it.

---

## 1. Papyrus Script Pitfalls

### 1.1 Native Function Signatures Must Match the Engine Exactly

**Problem**: Wrote custom stub files to bypass Caprica's missing base classes. Declared `SetCurrentStageID` as `Bool Function SetCurrentStageID(...)`.

**Consequence**: `If !Self.SetCurrentStageID(10)` expected a Bool from the VM stack — but the engine's native implementation is void. The stack had no return value; whatever garbage was read got used. Papyrus log showed `Mismatched types` and the call stack was corrupted.

**Lesson**: Always verify the real return type of every native function against the CK Wiki before writing stubs. A void function in Papyrus uses just `Function` with no return type prefix.

### 1.2 RegisterForRemoteEvent Returns a Bool

**Problem**: `RegisterForRemoteEvent` is `bool Function ... native`, but the call discards its return value.

**Consequence**: The engine tried to pack the bool result into nothing, logging `Mismatched types assigning to ::nonevar`. Not fatal, but pollutes logs and adds noise to debugging.

**Lesson**: Every native function — even if you don't care about the return value — must have its result captured if its signature returns non-void.

### 1.3 F4SE RegisterForKey Has an Internal Limit

**Problem**: Tried to cancel following on "any key" by iterating `RegisterForKey(0)` through `RegisterForKey(255)`.

**Consequence**: 256 registrations exhausted F4SE's internal cap. The subsequent `RegisterForKey(76)` (L key) silently failed. Logs showed "ready" but L never fired — this was the most insidious bug.

**Lesson**:
- F4SE key registration has a hard limit. Never bulk-register.
- Use `RegisterForControl` for movement, jump, sprint, etc. — infinite capacity, broader coverage.
- Reserve `RegisterForKey` for the 3-5 keys that controls don't cover (ESC, Space, Shift).

### 1.4 PathToReference Is a Latent Function

**Problem**: Used a While loop with the blocking `PathToReference` to drive player movement.

**Consequence**: Player walked to the NPC's *old* position before returning, by which time the NPC had long moved away. Walk → stop → recalculate → walk → stop — jerky and broken.

**Lesson**: The CK Wiki explicitly documents: *"This function is latent. It suspends script execution until the path is complete or failed."*

The correct approach is a **high-frequency Timer that interrupts the previous PathToReference**:

```
OnTimer (0.15s):
  marker.MoveTo(NPC current position)  ← update destination
  player.PathToReference(...)          ← new call auto-interrupts old → real-time course correction
```

### 1.5 TryToEvaluatePackage Does Nothing for the Player

**Problem**: The entire v1 design hinged on one assumption: bind a Travel Package to a quest alias → `SetPlayerAIDriven(true)` → `TryToEvaluatePackage()` → player walks to the marker.

**Consequence**: Script sent notifications, SpeedMult was set, timer ticked — but the player stood still. Gap grew from 134 to 862 units, proving the AI was never processing the Travel Package.

**Root Cause**: FO4's Package system is NPC-only. The player, even with `SetPlayerAIDriven`, does not run NPC-style package stacks. The correct player movement API is `PathToReference`.

**Lesson**: Verify API scope before designing. Don't assume NPC-available mechanisms work for the player.

---

## 2. ESP Binary-Level Pitfalls

### 2.1 Template Package Flags Are Landmines

**Problem**: Cloned the `BoS_TravelToLinkedRefWeaponDrawn` (0x249038) template verbatim, including its PKDT flags.

**Consequence**: Template flags include `0x00800000` (Weapon Drawn) — requiring a drawn weapon for the package to activate. Package silently failed.

**Fix**: Manually set PKDT flags to:

```
Always Run (0x2000)
| Must Complete (0x04)
| Must Reach Location (0x02)
| Allow Swimming (0x40000)
| Allow Falls (0x80000)
| No Combat Alert (0x08000000)
```

**Lesson**: When cloning ESP records from templates, **always** inspect and manually override flags. Templates are purpose-built for specific NPC combat scenarios; their flag combinations are not generic.

### 2.2 CTDA Condition Position Matters

**Problem**: CTDA (condition) data appended after all subrecords (POBA/POEA/POCA).

**Consequence**: The engine expects CTDA to appear before the procedure tree in PACK record parsing. Wrong position made the condition invisible or delayed.

**Lesson**: ESP subrecord ordering is not arbitrary. CTDA must be inserted before POBA/POEA/POCA.

### 2.3 DNAM Structure Must Be Exact

**Problem**: Initially wrote DNAM as 12 bytes; FO4 spec is 8 bytes.

**Consequence**: Engine parse failure → `Quest.Start()` returned false → quest never initialized.

**Fix**: `flags(1) + priority(1) + pad(2) + delay(4) = 8 bytes`

**Lesson**: ESP binary structure lengths vary by game version. Always verify against FO4 CK Wiki / xEdit documentation.

### 2.4 Quest Needs Stage 0 (Startup Stage) to Initialize

**Problem**: Only had Stage 10 (follow-active), missing Stage 0.

**Consequence**: The engine requires a startup stage to trigger `OnInit()`. Without it, the quest was "Start Game Enabled" but `OnInit` never fired.

**Fix**: Add `Stage 0` with `QSDT=1` (Start Up Stage flag).

---

## 3. Debugging Methodology

### 3.1 Papyrus Log Is Your Only Eye

FO4 has no IDE debugger. No breakpoints. No variable watch. The single source of truth is `Papyrus.0.log`.

Critical INI configuration:

```ini
[Papyrus]
bEnableLogging=1
bEnableTrace=1      # Without this line, Debug.Trace outputs nothing
bLoadDebugInformation=1
```

### 3.2 Log-Driven Debug Flow

1. Place `Debug.Trace` at **every function entry / exit / branch point**
2. Especially at `OnKeyDown`, `OnTimer`, and state transitions
3. Trace present in logs → code executed → drill deeper
4. Trace absent → code didn't execute → backtrack to registration or conditions
5. Trace present but behavior wrong → logic/API issue at this layer

### 3.3 Case Studies

"ready" appears → Bootstrap + key registration complete.  
Press L → zero logs → `OnKeyDown` never fired → key registration failed → root cause: `RegisterForKey` exhausted by 256 bulk calls.

"starting follow" appears but player doesn't move → `StartFollowing` completed → AI layer unresponsive → root cause: Package system doesn't apply to player → switch to `PathToReference`.

gap keeps increasing → player isn't moving → AI drive unchanged → root cause: PKDT flags (Weapon Drawn).

### 3.4 Layered Diagnosis Table

| Symptom | Layer to Check |
|---------|---------------|
| Zero logs at all | ESP not loaded / quest not started / Papyrus logging off |
| "ready" but no key response | F4SE RegisterForKey limit / registration logic |
| Key fires but no follow logs | LL_FourPlay not installed / GetCrosshairNPC filter |
| Follow logs present but player doesn't move | Package layer (PKDT flags) / Wrong API choice |
| Player walks in bursts | PathToReference is latent — can't use in While loop |

---

## 4. Core Lessons

1. **Verify API scope** — NPC-only Package system doesn't work for the player. Don't assume universality.
2. **Native signatures must be exact** — void vs Bool mismatch corrupts the VM call stack.
3. **ESP binary structure cannot be lazily copied** — template flags, subrecord order, struct lengths all need per-field verification.
4. **F4SE is not infinite** — RegisterForKey has a cap; RegisterForControl is the better alternative.
5. **Understand latent function behavior** — `PathToReference` blocks execution; Timer-based interruption is required for real-time course correction.
6. **Log-driven development** — in the Papyrus environment, `Debug.Trace` is your only debugger. Instrument every layer.

## 5. Runtime-Specific Pitfalls (v1.1 Fixes)

### 5.1 Timer-Driven PathToReference Denial-of-Service (Bug 12)

**Problem**: `FollowTick()` called `PathToReference` unconditionally every 0.15s. When the player was close to a moving NPC (within 3 meters), the timer's high-frequency path re-navigation continuously interrupted the engine's pathfinding state.

**Consequence**: The engine has an internal 3-retry budget for path requests. At 6.7 redirects per second, this budget was exhausted almost instantly. The player vibrated/jittered in place, unable to follow a nearby NPC. It looked like the character was having a seizure.

**Fix**: Added a `ShouldRedirectFollow()` guard that tracks the follow marker's position (`_LastMarkerX/Y/Z`). New paths are only requested when the marker has actually moved ≥16 game units — the same threshold used to determine whether the NPC is moving. The first tick always redirects; subsequent ticks compare positions.

**Lesson**: Pathfinding APIs have internal state. High-frequency `PathToReference` calls don't just waste CPU — they deplete the engine's retry budget and cause visible physics bugs. Rate-limiting based on actual movement is essential, not optional.

### 5.2 Save/Load Value Corruption (Bug 13)

**Problem**: `_SavedPlayerSpeedMult` was captured at follow-start and restored at follow-stop. If the value was already modified by another mod (e.g., 200 instead of 100), the corrupted value persisted across follow sessions.

**Consequence**: After stopping follow, the player sprinted at double speed (SpeedMult=200). The "fix" was restarting the game — the saved value was baked into the variable.

**Fix**: Eliminated the saved value entirely. `RestorePlayerSpeed()` now hardcodes `DefaultSpeedMult` (100) — a constant, not a variable. This removes the entire class of "corrupted save state" bugs.

**Lesson**: In a modded environment, you cannot trust any saved actor value to be pristine. Hardcode restoration targets when possible. Variables that memoize external state are an anti-pattern unless there's a guaranteed reset mechanism.
