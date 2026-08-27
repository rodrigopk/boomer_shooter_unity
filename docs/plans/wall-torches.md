# Plan: Wall Torches — First Animated Sprite

- **Status:** Implemented
- **Date:** 2026-08-23
- **Deliverable:** `scenes/props/torch.gd` + `test/test_torch.gd` (new folder), a new
  `assets/textures/props/torch.aseprite` → `torch_body.png` + Wizard-imported
  `torch_flame` `SpriteFrames`, `scenes/props/torch.tscn`, replacement of the 3
  `OmniLight3D` nodes in `scenes/levels/level_01.tscn` with 6 torch instances, a
  `docs/DEV_SETUP.md` addition for the Aseprite Wizard addon, and
  `docs/tutorials/wall-torches.html`.
- **Implements:** the `AnimatedSprite3D`/`SpriteFrames` half of
  [ADR-0027](../adr/0027-aseprite-as-art-source-and-importer.md) for the first time (the
  Aseprite Wizard addon is decided but not yet installed), and applies
  [ADR-0028](../adr/0028-pixel-art-content-standards.md)'s import rules to a prop category
  its resolution table doesn't name — same situation
  [`dropped-wand-pickup-art.md`](dropped-wand-pickup-art.md) resolved for its own asset,
  reused here rather than re-derived from scratch. No new ADR — see
  [Why no ADR](#why-no-adr).

## Context

Level 1 lights its three chambers with three freestanding, ceiling-height `OmniLight3D`
nodes (`StartLight`, `CorridorLight`, `SwitchLight` — white, energy 1.0, range 10–18) that
float in the middle of each room with no visual presence of their own. Rodrigo wants wall
torches that are simultaneously the light source *and* decoration, matching the fire
spell's color and the wand's wood tones so the prop reads as part of the same visual
language as everything else. The flame is also deliberately the project's first
frame-by-frame animated sprite — every animation so far (wand hover, weapon recoil,
fizzle) is script-driven sine/tween math over a static texture, never a sprite sheet.

Four decisions were resolved with Rodrigo before this plan:

1. **AI art trial.** Use the flame animation as the real test asset for Retro Diffusion's
   local extension and/or PixelLab's free trial, per `pixel-art-tooling.md`'s existing
   "don't buy until you've trialed on a real asset" guidance. No purchase decision here.
   **Outcome:** the trial concluded the AI tools didn't produce usable output for this
   asset — the flame (8 frames) was hand-drawn instead, same as every other asset in the
   project. No purchase was made either way, so the trial's actual purpose (deciding
   whether to spend money) is settled: not yet, on this evidence.
2. **Mood.** "Moodier pools of light" — more, dimmer, shorter-range torches flanking
   doorways rather than one bright light per room, with darker corners between them.
3. **Light behavior.** A subtle procedural flicker on each torch's light energy, in
   addition to the flame sprite animating.
4. **Torch shape.** "Wand-in-sconce" — reuse the wand's shaft silhouette and wood colors
   mounted in a small wall bracket, not a generic torch/brand shape.

## Decisions

### 1. New `scenes/props/` folder, mirroring the `dropped_wand.gd` prop pattern

`scenes/` currently has `ui/spells/items/levels/enemies/player`; nothing fits a
non-pickup, statically-placed world decoration. `scenes/props/torch.gd` /
`scenes/props/torch.tscn` establishes that category, structured like
`scenes/items/dropped_wand.gd`:

- `class_name Torch extends Node3D`, `@export var light: OmniLight3D` and
  `@export var flame_sprite: AnimatedSprite3D` — optional and null-safe, same reasoning as
  `dropped_wand.gd`'s `ember_sprite`/`visual` (bare test instances must not crash).
- `@export var base_energy: float`, `@export var flicker_amplitude: float`, per-instance
  tunable in the Inspector — same idea as `hover_amplitude`/`hover_speed`.
- A pure static function for the flicker math, unit-tested without a node, mirroring
  `DroppedWand.hover_offset()`:
  ```gdscript
  static func flicker_energy(time: float, phase: float, base: float, amplitude: float) -> float:
      var fast: float = sin(time * FAST_HZ * TAU + phase) * amplitude * 0.7
      var slow: float = sin(time * SLOW_HZ * TAU + phase) * amplitude * 0.3
      return base + fast + slow
  ```
  Two layered sine waves (fast ≈3.2 Hz "breeze", slow ≈0.8 Hz "fuel/air", weights summing
  to 1.0 so the result stays bounded to `[base-amplitude, base+amplitude]`) read as organic
  rather than a single mechanical pulse, while staying deterministic and testable.
- `_ready()` randomizes the flicker phase (`randf() * TAU`) so multiple torches in view
  don't pulse in lockstep, same reasoning as the wand's hover phase.
- `_process()` writes `light.light_energy = flicker_energy(...)`, guarded by
  `if light != null`. (`OmniLight3D` has no `omni_energy` property — energy lives on the
  base `Light3D` class as `light_energy`; `omni_range`/`omni_attenuation` are the only
  omni-specific fields.)
- `Log.info("Torch", ...)` for diagnostics, never `print()`.

`test/test_torch.gd` mirrors `test_dropped_wand.gd`: pure-function correctness tests for
`flicker_energy` (known time/phase values, bounded range, varies over time) plus
crash-safety tests for `_process()`/`_ready()` with `light`/`flame_sprite` left null.

### 2. Scene: two billboards + a light, Y-billboard instead of full spherical

```
Torch (Node3D, script = torch.gd)
├─ WoodShaft (Sprite3D)            billboard=Y-Billboard, texture_filter=0, texture=torch_body.png
├─ FlameSprite (AnimatedSprite3D)  billboard=Y-Billboard, texture_filter=0,
│                                  sprite_frames=torch_flame SpriteFrames, animation="burn"
└─ Light (OmniLight3D)             light_color=firebolt orange, shadow_enabled=false
```

**Correction from the build**: `AnimatedSprite3D.autoplay` is a real property (confirmed
via `ClassDB.class_get_property_list`), but the editor hides it behind the Inspector's
"advanced properties" toggle — easy to miss, and exactly what happened building the
reference torch (flame sat frozen on frame 0 in-game despite `SpriteFrames` being
correct). Fixed by having `torch.gd`'s `_ready()` call `flame_sprite.play()` itself
rather than depending on a per-scene Inspector setting, so only `animation` needs setting
in the scene.

`dropped_wand`/enemies use full spherical billboard (mode `Enabled`), right for something
floating or free-standing the player can look at from above. A wall-mounted,
gravity-anchored flame shouldn't tilt sideways as the camera pitches up/down, so both
sprites here use **Y-Billboard** instead — upright, but still rotating to face the player
horizontally. Confirm visually once the scene exists; full billboard is the fallback if it
looks wrong. No collision shape — static decoration, not a pickup.

### 3. Art: one `.aseprite` source, two layers — with an unverified step flagged before drawing

A single `assets/textures/props/torch.aseprite` (64×64, DawnBringer-32), following the
`dropped_wand.aseprite` precedent of one source file with named layers rather than
drifting separate files:

| Layer | Export | Drawn how | Role |
|---|---|---|---|
| `body` | `torch_body.png` | hand-drawn, full colour, reuses the wand's wood ramp (`#222034`/`#45283c`/`#663931`/`#8f563b`/`#d9a066`) + a stone/iron bracket from the existing wall/door palette | never animated |
| `flame` | Wizard-imported `SpriteFrames`, tag `burn` | Hand-drawn (AI trial attempted first, didn't produce usable output — see Decision 1), DawnBringer-32 + the firebolt color family (`#FF8019` core, nearest in-palette match `#df7126`) | animated, 8 frames |

`body` exports the same way `dropped_wand_body.png`/`dropped_wand_ember.png` do —
`File → Export As`, pick the layer by name, no addon involved. `flame`'s `burn` tag is
what the Aseprite Wizard addon (ADR-0027, v9.8.0-4, **not yet installed** — `addons/`
currently only has `gut`) imports into a `SpriteFrames` resource.

**Resolved** (was an open risk before implementation started): verified with a throwaway
2-layer spike file, both by direct inspection of the addon's source
(`addons/AsepriteWizard/aseprite/aseprite.gd`'s `_get_exception_layers`) and by running
the actual import — the Aseprite Wizard's Spritesheet Wizard Dock has a field labeled
**"Exclude layers with name matching pattern:"**, a regex matched via substring search
against layer names, passed to the Aseprite CLI as `--ignore-layer`. Setting it to a
layer's name (e.g. `body`) correctly excludes that layer from the animation import while
keeping the other layer's tagged frames — confirmed end to end (the spike's resulting
`SpriteFrames` showed the tagged 2-frame animation with the excluded layer's content
absent). The single `torch.aseprite` (`body` + `flame` layers) approach is sound as
planned; no fallback to two separate files is needed. (The addon's real menu path is also
worth noting since the original draft got it wrong: **Project → Tools → Aseprite Wizard →
Spritesheet Wizard Dock…**, not a file-context right-click — there isn't one.)

**Resolution: 64×64**, same "small world prop" precedent as `dropped_wand` (not the
"64×64 = 2m wall tile" texel-density category) — the tutorial will re-derive it the way
`dropped-wand-pickup-art.md` did, from viewing distance in the corridors rather than
reusing the wall/floor row by coincidence.

### 4. Level integration: torches sit at doorways and at what the old lights actually illuminated, not just relocated centers

Remove `StartLight`, `CorridorLight`, `SwitchLight`; leave `FillLight` untouched. Add 6
`torch.tscn` instances:

| Torch | Position | Notes |
|---|---|---|
| A | (4.0, 2.3, -1.5) | Start-chamber side of the NE partition (wall at Z=-2), flanking the corridor mouth |
| B | (-4.0, 2.3, -1.5) | Start-chamber side of the NW partition |
| E | (4.0, 2.3, -8.75) | Switch-chamber side of the SE partition (wall at Z=-8), flanking the corridor mouth |
| F | (-4.0, 2.3, -8.75) | Switch-chamber side of the SW partition |
| C | (-9.5, 2.3, -14.0) | West wall, lighting the `ObjectiveSwitch` (at -6, 0.5, -14) |
| D | (-3.0, 2.3, -19.5) | North wall, lighting the `Door` (0,1.5,-17) / `LevelExit` (0,1.5,-19) approach |

Y=2.3 is a believable sconce height (walls span Y 0–5) — starting coordinates for the
human to eyeball/adjust in the 3D editor, not final numbers.

Two things worth flagging about this table, since they weren't just style choices:

- The two chambers sit on *opposite* sides of their boundary walls along Z (start chamber
  is the `Z > -2` side of its partition; switch chamber is the `Z < -8` side of its
  partition), so E/F's offset direction is mirrored relative to A/B's, not identical to it.
- No dedicated corridor-midpoint torches: A/B and E/F, each ranged to 8 units, already
  blanket the entire 8-unit corridor from both ends (A/B reaches to Z=-9.5, E/F reaches to
  Z=-0.75) — brighter near each threshold, dimmer in the middle, which *is* the moodier
  look. Those two slots are spent instead on the objective switch and the door/exit
  approach, both of which `SwitchLight` was actually illuminating today. Dropping the
  three old lights without replacing that coverage would leave the win-condition switch
  and the exit sitting in near-total darkness — a functional regression dressed up as
  atmosphere, not just a style trade-off.

Per-torch defaults (tunable per-instance): doorway torches (A/B/E/F) `base_energy ≈ 0.7`,
`omni_range = 8.0` (needs to bridge the corridor per the coverage math above); objective/
door torches (C/D) `base_energy ≈ 0.65`, `omni_range ≈ 6.5` (only need to cover their local
area). All: `flicker_amplitude ≈ 0.1–0.15`, `light_color = Color(1, 0.5, 0.1)` (firebolt
orange — flagged below), `shadow_enabled = false` (matches every existing light — no
shadows anywhere today). Each chamber's outer dead-end wall and open floor away from any
torch stays less lit than today — the "moodier" part — without leaving anything the player
needs to interact with in the dark.

### 5. Docs

- `docs/DEV_SETUP.md` — new section: Aseprite Wizard addon install (AssetLib → "Aseprite
  Wizard" v9.8.0-4 → enable plugin) and the CLI path config
  (`/Applications/Aseprite.app/Contents/MacOS/aseprite`), per ADR-0027's requirement that
  this be documented — a gap today since nothing has needed the addon installed until now.
- `docs/tutorials/wall-torches.html` — one self-contained tutorial (`dropped-wand-
  pickup-art.html`'s combined format): drawing the body layer, the AI-trial + cleanup
  process for the flame, exporting/tagging, installing and running the Wizard import,
  building `torch.tscn`, placing the 6 instances in `level_01.tscn`, and an in-game
  verification checklist.
- `docs/INDEX.md` — Plans table row, added once this plan is approved via lavish.

## Flagged, not blocking

- **Torch light color vs. combat readability.** `Color(1, 0.5, 0.1)` is the exact firebolt
  projectile color — the color-match Rodrigo asked for, but worth eyeballing in-editor
  whether it washes the level in orange or makes an incoming firebolt harder to
  distinguish from ambient torch light. A less-saturated variant may read better as
  *light* while the flame texture itself still carries the full firebolt palette up close.
- **Wall clearance.** Several torch offsets (~0.25–0.5 world units off a wall face)
  weren't checked against the sprite's actual rendered width (`Sprite3D.pixel_size` left
  at default) — confirm the billboard doesn't visually clip into the wall.
- **Loop flag.** Confirm the Wizard-imported `burn` animation is marked to loop — a flame
  that plays once and freezes would be an obvious bug.

## Order of work

1. This plan → presented via lavish → approved → `docs/INDEX.md` row added.
2. `docs/tutorials/wall-torches.html` → presented via lavish → work begins.
3. `torch.gd` / `test_torch.gd`, run against GUT (independently verifiable, no art or
   scene dependency).
4. `docs/DEV_SETUP.md` Aseprite Wizard section.
5. Human: install the Aseprite Wizard addon per DEV_SETUP.md.
6. Human: the 5-minute Wizard layer-scoping spike (see Decision 3) before real art time.
7. Human: draw `torch.aseprite` body layer (agent-directed pixel grid, from the tutorial);
   AI-trial + clean up the flame layer; export/tag/import.
8. Human: build `torch.tscn`, wire `@export` refs.
9. Human: replace the 3 lights with 6 torch instances in `level_01.tscn` per the table
   above (starting coordinates, tuned visually).
10. Full GUT suite run (`--path boomer-shooter-game` required) to confirm no regression;
    in-game walkthrough of the full level-1 loop per the Verification section below.

Roughly 12 files total (6 agent-authored text, ~6 human-authored art/scene/import), right
at the project's file-count guideline. This is one working feature — a torch that's only
half-wired doesn't do anything — so it's treated as one atomic unit of work with a natural
two-phase *sequence* (agent script/tests/docs, then human art/scene) rather than a forced
stacked-PR split, consistent with how `dropped-wand-pickup-art.md` bundled agent + human
work together.

## Deliberately out of scope

- Any change to `FillLight`, the environment resource, or the fog/ambient settings.
- Any new `*Data` resource type for torches — plain `@export` overrides per instance, same
  as `dropped_wand.gd`'s `hover_amplitude`/`hover_speed`, since there's no need to swap
  torch configuration at runtime or share it across scenes beyond the Inspector.
- Torches in any level other than level 1.
- Buying an AI art extension — this plan only uses the free trials already recommended in
  `pixel-art-tooling.md`.

## Verification

- `godot --headless --path boomer-shooter-game -s addons/gut/gut_cmdln.gd -gdir=res://test -gexit`
  — new `test_torch.gd` cases pass, no regression against the existing baseline.
- Run the game (`F5`), walk the full level 1 loop: all 6 torches visible with a looping
  flame animation, light pools read clearly against the 0.5-energy ambient with visibly
  darker corners between them, flicker is subtle, and the objective/door/exit flow still
  works exactly as before.
- Spot-check texture import settings on the new PNGs (`compress/mode=0`,
  `mipmaps/generate=true`, `texture_filter=0`, `detect_3d/compress_to=0`) — ADR-0028's
  "nothing enforces this" gotcha.

## Why no ADR

- ADR-0027 already decided the Aseprite → Aseprite Wizard → `SpriteFrames`/
  `AnimatedSprite3D` pipeline; this plan is the first *use* of that decision, not a new one.
- ADR-0028 already decided the palette/import-settings rules; applying its 64×64
  "undefined category" precedent to a torch is the same derivation `dropped-wand-
  pickup-art.md` already made for a pickup, not a new method.
- The third-party-addon trigger in `CLAUDE.md` is about *deciding to adopt* an addon,
  which ADR-0027 already did — installing it now is executing that decision, not making a
  new one.
- The one new organizational choice (a `scenes/props/` folder) is file layout, not an
  architectural pattern — it doesn't change how systems communicate or introduce a new
  reusable abstraction beyond what `dropped_wand.gd` already established.
