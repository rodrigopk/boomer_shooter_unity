# Plan — Wand Viewmodel + Numeric HUD

> Status: Accepted (scripts + tests implemented; editor wiring handed off via
> `docs/tutorials/wand-viewmodel-and-numeric-hud.html`). Decision of record:
> [ADR-0022](../adr/0022-weapon-viewmodel-procedural-2d-overlay.md).

## Context

The game showed no weapon on screen and displayed health/mana as `ProgressBar`s in
the top-left. We move to a more Hexen-faithful presentation:

1. **A first-person wand viewmodel** — a magic wand pinned bottom-center that the
   player visibly shoots from: recoil + muzzle-flash on cast, a gentle walk-bob, and
   a glow tinted to the active spell.
2. **Numeric HUD** — health `76/100` in **red** bottom-left, mana `99/100` in
   **blue** bottom-right (Hexen "Option A" layout), with an optional small
   spell-colored glyph beside mana. Bars removed.

Decisions (brainstormed with the human): wand is a **procedural 2D screen-space**
`Control` drawn with `_draw()` (crosshair pattern), animated by transforms;
behaviors are walk-bob + cast feedback + per-spell recolor (no idle sway); numbers
are current/max, color-coded red/blue. The procedural wand is a **drop-in for a
future PNG**.

## What changed (text — agent)

- `scripts/autoload/event_bus.gd` — new `signal spell_cast(spell: Resource)`.
- `scenes/player/spell_caster.gd` — emit `EventBus.spell_cast` after a successful
  cast in `_do_cast()`.
- `scenes/ui/weapon_view.gd` — **new** `Control`: editor-wired `player_body`,
  recolor on `active_spell_changed`, recoil + flash on `spell_cast`, walk-bob via
  transform, `_draw()` shaft + tip + flash, pure `static bob_offset()` helper.
  `queue_redraw()` only on recolor and during the flash.
- `scenes/ui/hud.gd` — bars dropped; `static format_readout()` + `_update_readout()`
  render `"%d/%d"`; optional `ManaGlyph` recolored in `_on_spell_changed`.
- Tests: `test/test_weapon_view.gd` (recolor + bob math) and additions to
  `test/test_hud.gd` (readout formatting). Full GUT suite green (119 tests).

## Editor hand-off (human)

`docs/tutorials/wand-viewmodel-and-numeric-hud.html` — delete the bars, reposition +
restyle the labels (optional `ManaGlyph`), add the `WeaponView` `Control` to
`HUD.tscn` and attach `weapon_view.gd`, then wire `WeaponView.player_body` → `Player`
in `main.tscn` via Editable Children.

## Verification

1. GUT suite green.
2. Run the game: wand visible bottom-center, bobs while moving, recoils + flashes on
   cast; tip glow + crosshair ring recolor together on spell switch (1/2). HUD shows
   red HP / blue MP numbers in the bottom corners, no bars.

## Out of scope

Idle sway, authored PNG art, pixel/bitmap font, animated sprites, multiple weapons.
