# ADR-0022: Weapon viewmodel as a procedural 2D screen-space overlay

- **Status:** Accepted
- **Date:** 2026-06-17

## Context

The player casts spells but nothing represents the weapon on screen. We want a
Hexen-style first-person **wand** pinned to the bottom-center of the view that the
player visibly shoots from — with a glow tinted to the active spell, a gentle
walk-bob, and recoil + a muzzle-flash when casting.

Forces at play:

- **The retro look is global, not per-object** (ADR-0003): low base viewport
  (640×360), nearest-neighbor filtering, billboard sprites. A viewmodel must fit
  that aesthetic without bespoke shaders.
- **We have no art assets.** The MVP is programmer-art only, and the coding agent
  owns text (`.gd`/`.tres`) but cannot author binary sprites or wire scenes in the
  3D editor.
- **There is an established precedent.** The crosshair (`scenes/ui/crosshair.gd`) is
  a `Control` on the HUD `CanvasLayer` drawn procedurally with `_draw()`, recolored
  per active spell via `EventBus.active_spell_changed`. It already proves the
  pattern of a procedural, data-driven, spell-aware HUD element.
- **Cross-system events go through the event bus** (ADR-0002), but that bus is for
  *discrete* events; per-frame continuous state (like player velocity) does not
  belong on it.
- A weapon viewmodel can be rendered two fundamentally different ways — as a flat 2D
  overlay in screen space, or as a real 3D object attached to the camera — and the
  choice is hard to reverse once animation, art, and tuning are built on top of it.

## Decision

We will render the weapon as a **procedural 2D `Control` on the HUD `CanvasLayer`**,
following the crosshair pattern:

- Drawn with `_draw()` (shaft + glowing tip), tinted to the active spell's color and
  recolored on `EventBus.active_spell_changed`.
- Animated by **node transforms** — walk-bob and recoil move the `Control`'s
  `position`; these do **not** call `queue_redraw()`. `_draw()` re-runs only when the
  drawn pixels actually change: on a spell recolor and during the brief cast flash.
- Cast feedback (recoil + flash) is triggered by a new discrete
  `EventBus.spell_cast` signal emitted by the spell-caster — consistent with
  ADR-0002, not a new pattern.
- Walk-bob reads the player's current velocity through an **editor-wired
  `@export` reference** (ADR-0019), sampled each frame — a direct read of continuous
  state, deliberately *not* routed through the event bus.

We will **not** use a 3D camera-attached object, and we will **not** require a PNG
sprite for the MVP.

## Alternatives considered

- **3D `Sprite3D` / mesh parented to `Camera3D`** — renders in the real scene with
  perspective and lighting. Rejected: it can clip into walls and geometry, is
  heavier, needs camera-space tuning, and is less faithful to Hexen's flat 2D HUD
  weapon. The retro look is achieved globally anyway, so 3D buys little here.
- **Static PNG sprite in a `TextureRect`/`Sprite2D`** — nicer fidelity. Rejected for
  the MVP: it depends on art we don't have and sits outside the agent's text-only
  lane. Note the procedural `Control` is a clean **drop-in for a PNG later** — the
  same node/anchor/animation wiring stands, only `_draw()` is swapped for a texture.
- **Driving walk-bob from a per-frame `EventBus` signal** — rejected: spamming the
  bus with continuous velocity every frame contradicts its discrete-event purpose
  (ADR-0002); an editor-wired direct read is simpler and cheaper.

## Consequences

- **Easier:** consistent with the crosshair, so the pattern is already understood
  and tested; stays entirely in the agent's text lane; per-spell recolor comes for
  free from the existing `SpellData.color`; no art dependency blocks the MVP;
  performance is trivial because motion is transform-only and redraws are rare.
- **Harder / accepted downsides:** programmer-art fidelity until a sprite replaces
  it; the viewmodel holds a **direct reference to the player** for velocity, a small
  intentional coupling that bypasses the event bus (justified because per-frame
  velocity is unsuited to a discrete-event bus); cast feedback requires adding the
  `spell_cast` signal to the bus and an emit in the spell-caster.
