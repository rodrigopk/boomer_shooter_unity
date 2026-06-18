extends Node

## Global signal hub. Route cross-system events here; keep local events on
## individual nodes (e.g. Health emits to its owner directly).

## Emitted when an enemy's health reaches zero and it is about to free itself.
signal enemy_died(enemy: Node)

signal player_health_changed(current: int, max_health: int)
signal player_mana_changed(current: int, max_mana: int)
signal active_spell_changed(spell: Resource)
## Emitted once each time a spell is actually cast (projectile spawned). Discrete
## event for cast feedback (e.g. the wand viewmodel's recoil + flash) — see ADR-0022.
signal spell_cast(spell: Resource)
signal objective_activated()
signal level_exit_reached()
signal player_died()
