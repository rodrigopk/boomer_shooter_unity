# Spellbook and spell levels

Implemented · 2026-12-25 · [ADR-0034](../adr/0034-spellbook-with-per-spell-levels.md)

Replace random wands with three permanent spells that improve as you use them.

## What the player gets

- `1` Firebolt, `2` Ice Cone, `3` Lightning. All are available from the start, with
  Firebolt active.
- Unlimited casts, limited only by each spell's fire rate.
- A separate level, 1 to 5, for each spell. Higher levels are more accurate.
- Bottom right of the HUD: spell name, level, and a bar filling towards the next level.
- No bag, charges, quality tiers or dropped wands. `R` does nothing.

## Levels

| Level | Total XP | Drift | Sideways miss at 10 m |
|---|---|---|---|
| 1 | 0 | 8° | up to 1.4 m |
| 2 | 100 | 5.5° | up to 1.0 m |
| 3 | 250 | 3.5° | up to 0.6 m |
| 4 | 450 | 1.5° | up to 0.3 m |
| 5 | 700 | 0° | none |

Level 1 matches today's Defective wand and level 5 today's Regular and Superior wands.

XP is the hit's damage, doubled on the killing hit. A Melee Chaser (55 HP) killed with
Firebolt gives 22 + 22 + 44 = 88 XP. Clearing all 14 Undercroft enemies with one spell gives
about 860 (Lightning) to 1,150 XP (Ice Cone). A specialist therefore reaches level 5 before
the end, while an even split reaches about level 3 in each spell.

**Ice Cone** shows its level as sideways sway. The spray swings to a new angle between
damage ticks, by up to 2.5 times the table's drift: 20° at level 1, steady at level 5.

## Choices to check

1. Damage does not change with level. Superior's 1.5× and Defective's 0.6× both go.
2. Progress resets every run.
3. Extra damage beyond an enemy's remaining HP still counts as XP. Otherwise a kill on an
   enemy with 1 HP left would earn almost nothing.
4. All spells share one recovery timer, so tapping Ice Cone or switching spells cannot
   exceed the fire rate.
5. The on-screen wand stays and keeps its colour change and switch animation.
6. The dropped-wand art files stay in the repo, unused. Its scene and script go.

## Implementation

Each step starts with failing tests and ends with the full suite green.

1. **Progress rules.** Add `scripts/data/spell_progress.gd`: XP, level, drift, and the
   fraction to the next level. Test every threshold, large XP jumps and the level cap.
2. **Damage credit.** Add `spell_damage_dealt` to `EventBus`. Emit it from `projectile.gd`
   and `cone_area.gd`, passing the spell into `ConeArea.spawn` from the player and enemy
   callers. Test normal, lethal and already-dead targets.
3. **Spellbook.** Add `scenes/player/spell_book.gd` with selection and XP awards. Add
   `spell_progress_changed` and `spell_leveled_up`. Test that enemy casts earn nothing and
   that XP goes to the spell that hit, even after switching mid-flight.
4. **Casting.** Change `spell_caster.gd` to use the active `SpellProgress`: no charges, the
   shared timer, Ice Cone sway. Add `drift_multiplier` to `SpellData` (2.5 for Ice Cone).
   Test tapping, switching and the switch stopping an active cone.
5. **Scenes and input.** Replace `draw_wand` with `select_spell_1` to `select_spell_3` in
   `project.godot`. In `player.tscn`, swap the bag for the spellbook. Rename the three wand
   HUD nodes in `HUD.tscn`, `undercroft.tscn` and `torch_keep.tscn`, which override them.
   Check that the Undercroft builder still regenerates a matching scene.
6. **Display.** Update `hud.gd` and `weapon_view.gd`, and remove the spent-wand fizzle.
7. **Bots and telemetry.** Move `bot_pilot.gd` to the spellbook with a `--spell=` option, and
   record level-ups in telemetry.
8. **Removal.** Delete the wand, quality, bag and dropped-wand code, scene, signals, log
   hooks and tests. Search for leftovers.
9. **Docs.** Update `README.md`, `GAME_DESIGN.md` and `ARCHITECTURE.md`. Mark ADR-0023
   superseded and this plan implemented.

Approving this plan also delegates the scene edits in step 5 to the agent.

## Checks

- Full GUT suite passes (381 tests pass today).
- In game: switch among all three spells, level one up, see the spread tighten and the HUD
  update, then die and confirm that a restart returns every spell to level 1.
- Bot runs of the Undercroft with each spell, before and after, comparing win rate and the
  time each level is reached. Tune the table if level 1 is unplayable or level 5 comes too soon.

## Results

Bot runs of the Undercroft, 20 per row. The target win rate for the average bot is 0.60 to
0.85. "Before" drew random wands; "after" keeps one spell for the whole run, which is harder
than switching.

| Win rate | Before | Firebolt | Ice Cone | Lightning |
|---|---|---|---|---|
| Novice | 0.00 | 0.00 | 0.00 | 0.00 |
| Average | 0.50 | 0.70 | 0.10 | 1.00 |
| Skilled | 0.85 | 1.00 | 0.65 | 1.00 |

The average bot reached level 5 after 71 to 94 seconds of runs lasting about two minutes, so
the level table is unchanged. The gap between spells comes from their damage and range, which
this plan does not alter.

## Not included

Level-up sounds or effects, a three-spell HUD strip, saved progress, new spells, hold-to-fire
for bolts, and changes to enemies.
