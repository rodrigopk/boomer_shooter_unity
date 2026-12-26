# Plan: Screen Effects for All Player Damage

- **Status:** Implemented
- **Date:** 2026-12-25
- **Deliverable:** every hit the player takes shows an effect at the screen edges that matches
  what caused it and how hard it hit.
- **Follows:** [Pressure-Plate Traps](floor-plate-traps.md), which added the first one.
- **ADR:** [ADR-0036](../adr/0036-damage-kinds-and-player-screen-effects.md) (Accepted)

The request is Rodrigo's. The agent proposed the details, and Rodrigo approved the three looks and
the 20 HP line on 2026-12-25.

## Intent

Trap hits put blood at the screen edges. Rodrigo liked it and asked for effects like it on all
other damage the player takes. A glance should tell the player that they were hurt, by what, and
roughly how badly.

**Non-goals:** changing any damage, timing or AI; new effects on enemies (boot prints and the
splash stay trap-only); damage over time; showing the direction of a hit; screen shake.

**This has failed if** the crosshair or HUD gets harder to read, a normal orc fight leaves the
screen covered most of the time, or any hit costs different health than today.

## What hurts the player today

| Source | Damage | Where it lands | Effect today |
|---|---|---|---|
| Orc melee and body contact | 12 | `enemy.gd`, `melee_strike()` | none |
| Goblin arrow | 8 | `projectile.gd` | none |
| Caster's Lightning | 10 | `projectile.gd` | none |
| Fall | depends on height | `player.gd` | none |
| Floor spikes | 35 | `trap.gd` | blood |
| Swinging blade | 45 | `trap.gd` | blood |

No enemy casts Firebolt or Ice Cone, so the player never takes fire or ice damage. Scorch or
frost art would never be seen, so this plan leaves both out. Adding one later takes one image and
one new kind.

## Behaviour

### One look per kind

| Kind | Sources | Look | DawnBringer 32 colours |
|---|---|---|---|
| **Cut** | melee, arrows, traps | blood droplets | the current reds |
| **Shock** | Lightning | jagged arcs creeping in from the edges | blues and white |
| **Impact** | falls | dust and cracks along the bottom and lower sides | greys and browns |

Cut is the default, so a new damage source shows blood until someone gives it another kind.

### Two strengths

| | Light: under 20 HP | Heavy: 20 HP or more |
|---|---|---|
| Used by | melee, arrows, Lightning, short falls | traps, long falls |
| Cut art | new sparse image, about a third of the droplets | today's image |
| Shock and Impact art | one image at 60% opacity | the same image at full opacity |
| Duration | 1 s, fading for the last 0.5 s | 2 s, fading for the last 1 s, as today |

Orcs can hit once a second. With one strength, an orc fight would keep the screen covered
throughout.

### Overlapping hits

- The same kind again restarts its time.
- A light hit never weakens or shortens a heavy one already showing.
- Different kinds show together, one image each.
- On death the effect stays behind the game-over screen, as today. A new run starts clean.

## Approaches

The effect needs to know the kind of damage. `Health.damaged` only carries the amount and the
attacker, and falls and traps both have no attacker.

1. **Add an optional kind to `Health.take_damage()` — recommended.** Health stores it as
   `last_damage_kind` before emitting `damaged`, the way it already stores `death_frames`. One
   listener on the player covers every source. The signal and existing calls stay valid. Cost: a
   core component learns a new concept.
2. **Each source starts the effect itself,** as `Trap.strike()` does now. No change to `Health`,
   but it repeats the same check in four scripts, and a new source would silently show nothing.
3. **Replace the arguments with a `DamageInfo` resource.** Cleanest if damage gains more
   properties, but it changes every call, listener and test for one extra value.

## Design

| File | Change |
|---|---|
| `scripts/components/health.gd` | `enum DamageKind { CUT, SHOCK, IMPACT }`, a fourth optional `kind` argument, and `last_damage_kind`. |
| `scripts/data/spell_data.gd` | `damage_kind` export. Only `lightning.tres` changes from the default. |
| `scenes/spells/projectile.gd`, `cone_area.gd` | Pass the spell's kind. Arrows have no spell, so they stay Cut. |
| `scenes/player/player.gd` | Falls pass Impact. |
| `scenes/effects/screen_damage.gd` *(new)* | On the player. Listens to `Health.damaged`, picks image and strength, fades it on canvas layer 0, below the HUD. |
| `scenes/player/player.tscn` | Adds the `ScreenDamage` node. |
| `scenes/effects/bleeding.gd` | Loses its player overlay and becomes enemy-only. |
| `scenes/traps/trap.gd` | Starts `Bleeding` only for victims other than the player. |

`enemy.gd` needs no change, because melee is a Cut. Choosing a strength is a static function, so
it can be tested without a scene.

**Art:** three new 640×360 images in `assets/textures/blood/` and a new
`assets/textures/screen_damage/`: light blood, shock, impact. Each keeps an `.aseprite` source and
stays out of the same crosshair and HUD areas as today's image.

## Steps

Each phase leaves the game playable with the full suite green, and can ship alone. Tests come
first in each.

### Phase 1: blood for every cut

1. Add the damage kind to `Health`. Test the default, that it is set before `damaged` fires, and
   that old calls behave the same.
2. Build `ScreenDamage` with the two strengths and the overlap rules.
3. Move the player's trap blood into it. The trap tests must still show the same art, 2 s
   duration and damage.
4. Draw the light blood image and check it in-game against an orc and an archer.

Until phases 2 and 3 land, Lightning and falls also show blood.

### Phase 2: shock for Lightning

1. Add `damage_kind` to `SpellData` and pass it through projectiles and cones.
2. Show one pose at game scale for approval, then finish the image.

### Phase 3: impact for falls

1. Pass Impact from the player's landing code.
2. Show one pose at game scale for approval, then finish the image.

## Testing

- **Strength:** 19 is light and 20 is heavy. Healing and blocked hits show nothing.
- **Overlap:** every rule above, including a light hit during a heavy one.
- **Real sources:** a real melee strike, arrow, Lightning bolt, fall and trap each show the right
  kind and cost exactly today's health.
- **Art:** on palette, visible, and clear of the crosshair and HUD.
- **Enemies:** they get no screen effect, and their trap bleeding is unchanged.
- **Playtest:** screenshots of each kind, a full orc fight to judge clutter, and
  title → play → death → title → play.

## ADR scope

Adding a damage kind to `Health` and `SpellData` changes a shared component and a data schema, so
it meets the ADR rule. ADR-0036 records the kind, why it lives on `Health`, and that one listener
owns the player's screen effects. Rodrigo accepted it on 2026-12-25.

## Delegation and docs

Approving this plan delegates the `player.tscn` change and the three Aseprite images to the agent.
On completion, update `README.md`, `docs/GAME_DESIGN.md`, `docs/ARCHITECTURE.md` and
`docs/INDEX.md`.

## Results

- **Phase 1 is done.** Light blood reuses 50 of the heavy image's 150 droplets, so a light hit
  during a heavy one lines up with it and can't thin it.
- **Phases 2 and 3 are done.** Rodrigo approved the shock and impact art on 2026-12-26.
- **Dust is grey only.** Drafts with browns looked like fire or blood in the game.
- **Clutter:** in a live orc fight (8 s, three hits) blood was visible 37% of the time.
- **Checks:** 466 tests pass, and title → play → death → title → play → win → title works.

## Decisions

Made by Rodrigo on 2026-12-25:

1. **Looks:** three kinds, not blood for everything.
2. **Strengths:** 20 HP is the line between light and heavy.
3. **ADR:** ADR-0036 drafted, then accepted.
