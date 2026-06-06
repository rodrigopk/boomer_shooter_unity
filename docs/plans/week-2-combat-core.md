# Week 2 — Combat Core

## Goal
projectile.tscn + health.gd component, one working spell (Firebolt), one enemy
(Melee Chaser) that chases and dies when hit. Done when: casting a projectile at
an enemy damages and kills it, and the enemy can damage me.

## Scope
- IN: health.gd component (TDD), projectile.gd (Area3D), SpellData + EnemyData
  resource schemas, event_bus autoload, game_state autoload, spell_caster.gd
  component, enemy.gd (chase + melee), firebolt.tres, melee_chaser.tres,
  4 HTML editor tutorials
- OUT: second spell, second enemy, mana, HUD (Week 3); win/lose (Week 4)

## Key decisions
- Player health lives in health.gd component; game_state mirrors it and
  re-broadcasts via event_bus.
- Casting logic in spell_caster.gd component (not inlined in player.gd).
- Friendly-fire prevention via collision layers+masks only (no team flag in script).
- ADRs: 0010 collision layers, 0011 player HP authority, 0012 spell_caster pattern.

## Build order
Phase 0: Plan, ADRs, project.godot, .gutconfig.json
Phase 1: health.gd (TDD) — test first, then implementation
Phase 2: SpellData, EnemyData scripts + .tres files
Phase 3: event_bus.gd, game_state.gd
Phase 4: projectile.gd + test
Phase 5: spell_caster.gd
Phase 6: enemy.gd
Phase 7: 4 HTML editor tutorials

## Verification
Unit: GUT green for test_health.gd (full) + data/projectile/game_state logic tests.
Integration (human playtest): Firebolt kills chaser in 2 hits; chaser damages player on cooldown; projectile hits wall and queue_frees; no friendly fire.
