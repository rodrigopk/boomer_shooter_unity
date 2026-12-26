# Game Design

## Vision

A retro first-person shooter — a "**boomer shooter**" — built around **projectile and
magic combat** rather than guns. Fast, readable, atmospheric dungeon-crawling combat in
a deliberately low-fidelity, software-rendered style.

> **"Boomer shooter"** is the modern term for FPS games in the style of the 1990s
> (Doom, Heretic, Hexen, Quake): fast movement, no reloading/aim-down-sights, enemies
> drawn as flat sprites, and level-key/switch progression.

### References

- **Hexen (1995)** — the primary inspiration for **combat and feel**: magic/projectile
  weapons, mana, melee-and-ranged enemy mix, and switch/puzzle-gated progression through
  a connected world.
- **The Elder Scrolls: Arena (1994)** — inspiration for the **first-person dungeon
  exploration** mood: navigating enclosed stone corridors and rooms in first person.

### Retro aesthetic

The look is achieved through **engine/project settings**, not stylized shaders:

- **Low internal resolution** (640×360) rendered into the window — chunky pixels.
- **Nearest-neighbor texture filtering** — hard pixel edges, no smoothing.
- **Billboard `Sprite3D` enemies** — enemies are flat sprites that always face the
  camera, like Doom/Hexen monsters, instead of 3D models.
- **Limited-palette feel** — restrained colors, optional fog for depth and atmosphere.

> **Billboard sprite:** a flat textured quad that automatically rotates to face the
> camera, so a 2D image reads as an "object" in the 3D world. Classic for retro FPS
> enemies because it's cheap and gives a distinctive look.

## Core gameplay loop

```
move (WASD + mouse look)  →  cast spells  →  fight enemies
        →  reach the objective (switch)  →  open the exit  →  win / lose
```

The MVP is a single explorable mini-level that proves this **entire loop** end to end.

## Combat model

- **Projectile / magic, not hitscan.** Spells spawn a projectile that physically travels
  through the world and deals damage on impact. The player must lead/aim at moving
  targets; projectiles can miss or be dodged.

  > **Hitscan vs projectile:** a *hitscan* weapon (most modern shooters) hits instantly
  > along a ray the moment you fire. A *projectile* weapon spawns a moving object — you
  > can watch a fireball fly and an enemy can step out of the way. We use projectiles.

- Both the **player and enemies** use the same projectile + health systems, so a caster
  enemy's attack works the same way the player's does.

## Spells

| Key | Spell | Role |
|-----|-------|------|
| `1` | **Firebolt** | Slower bolt with the highest damage per hit. |
| `2` | **Ice Cone** | Held short-range spray that hits everything inside it. |
| `3` | **Lightning** | Fast, rapid-fire bolt with low damage per hit. |

The player has all three from the start, with unlimited casts
([ADR-0034](adr/0034-spellbook-with-per-spell-levels.md)). Each spell has its own level, 1 to
5, earned by dealing damage with it. A killing hit earns double. Level 1 is wild and level 5
is perfectly accurate; damage never changes. Progress resets each run. Spells are
`SpellData` resources (see `docs/ARCHITECTURE.md`), so tuning is data, not code.

## MVP enemies (two)

| Enemy           | Behavior                                                          |
|-----------------|------------------------------------------------------------------|
| **Melee Chaser**| Detects the player, runs straight at them, and deals damage in melee range. Tests pursuit AI and the player's health system. |
| **Ranged Caster**| Keeps its distance and throws projectiles at the player. Tests ranged AI and reuses the projectile system from the "enemy side." |

Both are billboard `Sprite3D` actors defined as `EnemyData` resources.

## Traps

Traps punish careless movement and reward knowing the room. They hurt a lot but never kill
from full health in one hit.

| Trap | Damage | Motion |
|------|--------|--------|
| **Swinging blade** | 45 per pass | Sweeps across a corridor, passing the centre every 1.5 s. |
| **Floor spikes** | 35 per thrust | Thrust up every 2 s, with 0.9 s fully down. |

A **pressure plate** fires every trap linked to it when the player or an enemy steps on it.
Traps run for about 30 s and rearm 90 s later. The plate stays sunk until they are ready, so
a raised plate means danger. An idle blade is hidden: only its bracket and the dark slits in
the ceiling and wall give it away. It drops out as the trap fires and retracts on its last swing. Players can step around or jump a plate, and can lure enemies
over one. Trap damage has no attacker, so enemies blame nobody and trap kills give no spell
experience. In the Undercroft, spikes at the foot of the Library steps are a weapon: run up or
down the steps with enemies behind you and the spikes catch them. A blade at the Crypt entry
punishes anyone who runs in without looking. Enemies don't avoid plates, so keep plates off patrol routes
([ADR-0035](adr/0035-pressure-plate-traps-and-trap-data.md)).

**Screen effects** show the player what just hurt them, around the screen edges and clear of
the crosshair and HUD: blood for melee, arrows and traps, electric arcs for Lightning, dust and
cracks for falls. Hits under 20 HP show a lighter effect for 1 s, and heavier ones the full
effect for 2 s. They are feedback only and never cost extra health
([ADR-0036](adr/0036-damage-kinds-and-player-screen-effects.md)).

**Bleeding** follows every trap hit on an enemy for 2 s, and another hit restarts it. A wounded enemy leaves alternating left and right boot prints, one
every 0.7 m it walks, which fade after a few seconds. An enemy killed by a trap bursts into a
short blood splash instead.

## Level objective

A **switch / lever**: the player explores, finds and activates the `objective_switch`,
which swings the door open on its hinge and arms the `level_exit`. Doors stay solid
while closed, swinging or open, so neither actors nor projectiles pass through them. The player can use the switch again
after the chain stops moving to close the door and disarm the exit. Reaching the
open exit triggers the **win** state. Dying
(health reaches zero) triggers the **lose** state. No inventory/key pickup in the MVP —
the switch keeps the progression logic simple.

Larger levels chain several levers. In **The Undercroft** (Level 1), a gate lever in the
Library opens the Cistern Gate, and the Bone Chapel's objective lever opens the Seal Gate
and the crypt shortcut and arms the exit. A **locked door** at the top of the tower stair
only shows "The door is closed." It marks where the player came from, and it never opens.

## MVP scope

> One complete, playable mini-level proving the full loop: **move → cast spells → fight
> enemies → reach an objective (switch) → win/lose.** Two spells, two enemy types, a HUD
> (health + mana), and the retro look working end to end.

Anything beyond this — more spells, more enemies, more levels, sound design, menus — is
out of scope for the MVP. See `docs/MVP_TIMELINE.md` for the week-by-week plan and the
scope-discipline rule.
