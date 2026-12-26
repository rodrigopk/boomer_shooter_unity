# Plan: Level 1 — "The Undercroft" (dungeon entrance) — 2D map draft

- **Status:** Implemented 2026-12-25 (approved the same day). Build plan:
  [level-1-undercroft-build.md](level-1-undercroft-build.md)
- **Date:** 2026-12-25
- **Deliverable of this plan:** the approved top-down map below. The rendered version is
  the artifact page. Building the level in Godot is a **separate plan**, written only
  after this map is approved.

## Intent

The first real level of the game is the dungeon entrance under a wizard's tower. The
player comes down the tower's spiral stair. The door at the top of that stair is locked
behind them, and walking up to it shows *"The door is closed."* They fight through the
undercroft and leave by a second spiral stair that goes deeper, towards the next level.

The layout takes after Doom maps. It should be bigger and less linear than Torch Keep,
which is three 12 m rooms in a row with four enemies.

## Doom layout principles applied

| Principle (research) | Where it shows up |
|---|---|
| **Show the goal early, take the long way round** (the "horseshoe") | A barred window in the Great Hall's east wall looks into the Warden's Court and the glow of the Descent Stair. The player can see the exit from the hub but only reaches it at the very end. |
| **Visible-but-unreachable goals** | The Seal Gate sits right beside that window. It stays shut until the final lever. |
| **Loop back instead of backtracking** | The Crypt's shortcut door opens straight into the Warden's Court, so the player never walks back through the Cistern. The Seal Gate then joins the court to the hub, which closes the loop. |
| **Switches as keys** (no key pickups in our design) | Lever 1 (Library) opens the Cistern Gate. Lever 2 (Bone Chapel) is the level objective: it opens the Seal Gate and the Crypt shortcut and arms the exit. |
| **Contrast** | Tight shaft → small gatehouse → narrow gallery → a big pillared hall. Then an open, flooded cistern → a cramped, dark crypt → the open final court. |
| **Verticality** | The Library balcony sits at +3 m. The Cistern's water is 2 m below its walkways, the Crypt drops to −1 m, the Warden's dais is at +1 m, and the Descent Stair goes down to −8 m. |
| **A pit always has a way out** | Ramps lead out of the Cistern's water at all four corners. |
| **Optional reward** | The Drowned Shrine is a side room off the Cistern. Its reward is deferred until the magic-system refactor. |

## Areas (1 grid square = 1 m; floor heights relative to the start)

| # | Area | Size | Height | Contents |
|---|---|---|---|---|
| A | **Tower Foot** (start) | shaft r = 4 m | 0 → +6 | Player start. The spiral stair goes up to the **locked door** (prompt only). |
| B | **Gatehouse** | 10 × 8 | 0 | 2 chasers. First fight. |
| C | **Long Gallery** | 20 × 3 + 2 alcoves | 0 | 1 chaser waiting in an alcove. |
| D | **Great Hall** (hub) | 20 × 20, 6 pillars | 0 | 2 chasers + 1 caster. Barred window east, Cistern Gate south (shut), Seal Gate east (shut). |
| E | **Library** | 16 × 12 + balcony | +1.5 / balcony +3 | 1 caster on the balcony, 1 chaser (was 2 + 1). **Lever 1** at the west end of the balcony. |
| F | **Flooded Cistern** | 24 × 20 | walkways 0, water −2 | Ring walkway and cross bridges; each of the four basins has ramps on every side. 2 casters (was 2 + 2 chasers). |
| G | **Drowned Shrine** (optional) | 6 × 8 | 0 | Empty for now. Its reward waits for the magic-system refactor. No enemies. |
| H | **Ossuary Crypt** | 18 × 20 | −1 | Narrow burial-niche corridors. 1 chaser (was 3). |
| I | **Bone Chapel** | 8 × 8 | −1 | 1 caster. **Lever 2 (level objective)**. |
| J | **Warden's Court** | 18 × 20 + dais | 0, dais +1 | Final arena. 1 caster on the dais + 1 chaser (was 2 + 2). |
| K | **Descent Stair** (exit) | shaft r = 4 m | 0 → −8 | Spiral down to the **level exit**. |

There were 21 enemies as a first guess. Bot playtests tuned this down to **14 (8 chasers + 6 casters)**, because the level has no healing and attrition decided most runs. With 14, skilled wins 5/5 and 9/10, average 3/5, and novice 0/5 (2026-12-25). The critical path is
about 230 m, under a minute of walking at 5 m/s, so a first run should take about
8–10 minutes with fighting and exploring.

## Route

1. Start at the foot of the tower stair (A). Going up leads only to the locked door.
2. Go south into the Gatehouse (B), then east along the Long Gallery (C).
3. Enter the Great Hall (D). The barred window shows the court and the exit glow. The
   Cistern Gate and Seal Gate are shut.
4. Go north up the steps into the Library (E). Climb to the balcony and pull **Lever 1**.
   The Cistern Gate opens.
5. Go back through the Hall and south through the Cistern Gate into the Flooded Cistern
   (F). There's an optional detour west to the Drowned Shrine (G), which is empty for now.
6. Go east down into the Ossuary Crypt (H), then the Bone Chapel (I). Pull **Lever 2**:
   the Crypt shortcut and the Seal Gate open, and the exit is armed.
7. Go north through the shortcut, up into the Warden's Court (J), for the final fight.
8. Go east into the Descent Stair (K) and spiral down to the exit. That's the win, until a
   Level 2 exists.

## What this needs when we build it (for the follow-up build plan)

- **Already exists:** gargoyle levers (`GateLever` for Lever 1, `ObjectiveSwitch` for
  Lever 2), hinged `Door`s (the Seal Gate and Crypt shortcut follow the objective; the
  Cistern Gate is tied to Lever 1), `LevelExit`, torches, both enemy types, the generated spiral-stair mesh from Torch Keep, ramps and fall damage.
- **New, small:** a **locked door** that only shows *"The door is closed."* when the
  player is near. It uses the existing `interaction_prompt_changed` pattern. It's a new
  script, but no new architecture.
- **Visual only:** the Cistern "water" is a sunken floor with a dark, flat material.
  There's no swimming or damage, so no new mechanic.
- **Decisions for the build plan:** whether this level replaces Torch Keep as the
  title-screen level (my proposal: yes, with Torch Keep kept in `levels/debug/`), and the
  bot route for it.

## Adjustments made while planning the build

- The cistern water is at **−1.5 m**, not −2. Walk-off drops over about 1.8 m cause fall
  damage (ADR-0025).
- Both stairs reuse Torch Keep's spiral, which is 9.6 m tall. So the Tower stair climbs to
  **+9.6 m** and the Descent stair ends at **−9.6 m**, and each has a 12×10 m landing room
  around its stairwell. The Descent Stair moves 2 m east, to map `(86, 30)`, to fit its
  landing.

- **Traps** were added on 2026-12-25: spikes at the foot of the Library steps and a swinging blade
  in the Crypt entry. See [undercroft-traps.md](undercroft-traps.md).

## Out of scope

Keys, secret doors, monster closets/teleport ambushes, water physics, an actual Level 2.
