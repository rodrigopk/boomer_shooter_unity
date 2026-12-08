# Architecture

Technical design for the project. Principles are summarized in `CLAUDE.md`; this file is
the detailed reference.

## Folder structure

Create directories as the project grows; this is the target layout.

```
project.godot
/scenes
  /player
    player.tscn          # CharacterBody3D + Camera3D
    player.gd
  /enemies
    enemy.tscn           # CharacterBody3D + billboard Sprite3D
    enemy.gd
  /spells
    projectile.tscn      # Area3D that flies + deals damage
    projectile.gd
  /levels
    torch_keep.tscn      # the playable level the title screen starts (self-contained:
                         #   Player + HUD + overlay + environment + level geometry)
    /debug               # test levels and F6 runners (combat arena, platforming,
                         #   level_01 — the original MVP mini-level)
  /ui
    hud.tscn / hud.gd
/scripts
  /autoload
    game_state.gd        # singleton: player HP/mana, win/lose state
    event_bus.gd         # singleton: global signals
  /components
    health.gd            # reusable, attaches to player + enemies
/resources
  /spells   *.tres       # SpellData resources
  /enemies  *.tres       # EnemyData resources
/docs                    # documentation
/assets/textures         # placeholder PNGs
/test                    # GUT test scripts (see docs/DEV_SETUP.md)
```

## Autoload singletons

> **Autoload (singleton):** a script/scene Godot loads once at startup and makes globally
> accessible by name from any other script. Ideal for cross-cutting state and global
> events. Registered in *Project → Project Settings → Globals → Autoload* (an editor
> step — the agent will provide numbered instructions when it's time).

- **`game_state.gd`** — authoritative run state: player health and mana, and the
  win/lose state. Other systems read/update it and react to its signals rather than
  poking each other.
- **`event_bus.gd`** — a global signal hub. Systems that don't know about each other
  communicate by emitting/connecting signals here, keeping player, enemies, and UI
  decoupled.
- **`combat_telemetry.gd`** — debug-only recorder of enemy/player movement, AI states,
  attacks and damage, dormant unless launched with `--telemetry` or `--bot`. Paired with
  the bot playtester in `scripts/debug/` (ADR-0030).

## Data-driven content (`Resource` / `.tres`)

> **Resource / `.tres`:** a Godot data object saved to a text file. A typed script with
> `class_name` + `extends Resource` defines the fields; each `.tres` is one configured
> instance. Adding content = new `.tres` (+ minor wiring), not new hardcoded logic.

### `SpellData` (sketch)

```gdscript
class_name SpellData
extends Resource

@export var display_name: String = ""
@export var mana_cost: int = 0
@export var damage: int = 0
@export var enemy_death_frames: SpriteFrames # optional non-looping "death" and "shatter" animations
@export var projectile_scene: PackedScene   # what to spawn when cast
@export var projectile_impact_frames: SpriteFrames # optional non-looping "impact" animation
@export var cone_impact_frames: SpriteFrames # optional "impact" animation at a damaged sprite
@export var projectile_speed: float = 0.0   # units/sec
@export var cooldown: float = 0.0            # seconds between casts
@export var icon: Texture2D                  # for the HUD (optional in MVP)
```

MVP resources: `resources/spells/firebolt.tres`, `resources/spells/lightning.tres`.

### `EnemyData` (sketch)

```gdscript
class_name EnemyData
extends Resource

@export var display_name: String = ""
@export var max_health: int = 0
@export var move_speed: float = 0.0          # units/sec
@export var damage: int = 0                   # per hit/projectile
@export var detection_range: float = 0.0      # how close before it notices the player
@export var sprite_texture: Texture2D         # billboard art
@export var attack_projectile: PackedScene    # null for the melee Chaser
```

MVP resources: `resources/enemies/melee_chaser.tres`,
`resources/enemies/ranged_caster.tres`.

## Signal / event-bus pattern

Cross-system events go through `event_bus.gd`; tightly local events use a node's own
signals (e.g. a `health.gd` instance emits to its owner).

Example global signals (names indicative; finalize when implementing):

| Signal                              | Emitted by        | Listened to by         |
|-------------------------------------|-------------------|------------------------|
| `enemy_died(enemy)`                 | enemy / health    | game_state, HUD, FX    |
| `player_health_changed(current, max)` | health / game_state | HUD                |
| `player_mana_changed(current, max)` | game_state        | HUD                    |
| `objective_activated()`             | objective_switch  | level (opens exit)     |
| `level_exit_reached()`              | level_exit        | game_state (win)       |
| `player_died()`                     | game_state        | HUD / main (lose)      |

The player and enemies emit/consume these without holding direct references to each
other or to the UI.

## Reusable components

> **Component (composition):** a small script attached as a child node that adds one
> capability to whatever owns it. Instead of `player.gd` and `enemy.gd` each
> re-implementing health, both get a `Health` child node.

- **`health.gd`** — holds `max_health`/`current_health`, exposes
  `take_damage(amount, source, enemy_death_frames)` and `heal(amount: int)`, and emits signals on change and on
  death. Attached to the player and to every enemy. Its public methods are unit-tested
  (it's a pure single-responsibility script — ideal TDD target).

## Retro rendering setup (project settings)

Applied **project-wide** in `project.godot` / *Project Settings*, not via per-object
shaders:

| Setting                                                        | Value      | Why |
|----------------------------------------------------------------|------------|-----|
| `display/window/size/viewport_width`                           | `640`      | Low internal render width. |
| `display/window/size/viewport_height`                          | `360`      | Low internal render height (16:9). |
| `display/window/stretch/mode`                                  | `viewport` | Render at the low res, then scale the whole image up to the window — the source of the chunky-pixel look. |
| `display/window/stretch/aspect`                                | `keep`     | Preserve 16:9, letterbox rather than distort. |
| `rendering/textures/canvas_textures/default_texture_filter`    | `Nearest`  | Hard pixel edges for 2D/UI textures. |

For **3D** textures (enemy sprites, world textures), set the texture filter to
**Nearest** as well — either per-imported-texture or via the import defaults. Enemies use
**billboard `Sprite3D`** nodes (billboard mode enabled) rather than 3D meshes.

> Most of these are toggles in the editor's Project Settings window. The agent can write
> them directly into `project.godot` as text, but will hand off any that are easier to
> verify visually as numbered editor steps.

## Locked-in MVP parameters

- **Base resolution:** 640×360.
- **Spells:** `Firebolt` (cheap/fast), `Lightning` (expensive/high-damage).
- **Enemies:** `Melee Chaser`, `Ranged Caster`.
- **Objective:** `objective_switch` opens `level_exit`.
- **Test framework:** GUT (see `docs/DEV_SETUP.md`).
