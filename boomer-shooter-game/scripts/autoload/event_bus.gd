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

## --- Wand / bag-of-holding (ADR-0023) ---
## The held wand was swapped (drawn, picked up, or discarded). Carries the new wand,
## or null when the player is left empty-handed.
signal held_wand_changed(wand: Wand)
## The held wand's remaining charge count changed (a cast was fired).
signal wand_charges_changed(charges: int)
## Bag draw-cooldown progress, for the HUD progress bar. remaining counts down to 0.
signal bag_cooldown_changed(remaining: float, total: float)
## A spent wand's fire was attempted — nothing happens but a viewmodel wiggle + smoke.
signal spell_fizzled()
## A dropped wand the player is standing on was picked up (interact). The bag listens
## and equips it without touching the draw cooldown.
signal wand_pickup_requested(wand: Wand)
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
