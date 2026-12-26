extends Node

## Global signal hub. Route cross-system events here; keep local events on
## individual nodes (e.g. Health emits to its owner directly).

## Emitted when an enemy's health reaches zero and it is about to free itself.
signal enemy_died(enemy: Node)

## Emitted when contact starts a frozen enemy's shatter animation.
signal frozen_enemy_shattered

## Emitted when an actor acquires a combat target (ADR-0024). Friendly-faction
## members nearby and at peace listen and rush to assist against the same target.
signal faction_engaged(actor: Node, target: Node)

## Emitted when an enemy delivers an attack (ADR-0030): kind is "ranged" for a cast
## and "melee" for a landed melee hit. Read by debug telemetry; any system may listen.
signal enemy_attacked(enemy: Node, kind: String)

## Emitted when a melee lunge begins, before checking whether it hits.
signal enemy_melee_swung

## Emitted when an enemy's melee strike reduces a target's health.
signal enemy_melee_hit(target: Node3D)

## Emitted on every enemy AI state transition (ADR-0030), e.g. "chase" -> "strafe".
## from_state is "" for the initial state.
signal enemy_state_changed(enemy: Node, from_state: String, to_state: String)

signal player_health_changed(current: int, max_health: int)
signal active_spell_changed(spell: Resource)
## Emitted once each time a spell is actually cast (projectile spawned / cone beam
## started). Discrete event for cast feedback (e.g. the wand viewmodel's recoil +
## flash) — see ADR-0022.
signal spell_cast(spell: Resource)

## Emitted when a spell projectile reduces a target's health.
signal spell_projectile_hit(spell: SpellData, target: Node3D)

## Emitted when a spell reduces a target's health (ADR-0034). `source` is the caster and
## `amount` the hit's full damage, even beyond the target's remaining health.
signal spell_damage_dealt(spell: SpellData, source: Node, amount: int, lethal: bool)

## Emitted when a spell becomes active or gains experience (ADR-0034). `fraction` is the
## progress from this level to the next, in [0, 1].
signal spell_progress_changed(spell: SpellData, level: int, fraction: float)
## Emitted when a spell reaches a new level.
signal spell_leveled_up(spell: SpellData, level: int)
## An empty prompt clears this source's interaction hint.
signal interaction_prompt_changed(source: Node, prompt: String)
signal objective_activated()
signal objective_deactivated()
signal chain_pulled()
signal potion_consumed()
## Emitted when a Door starts swinging open (not on close, not on repeat opens).
signal door_opened(door: Node)
signal level_exit_reached()
signal player_died()
