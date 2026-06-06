extends Node

## Global signal hub. Route cross-system events here; keep local events on
## individual nodes (e.g. Health emits to its owner directly).

## Emitted when an enemy's health reaches zero and it is about to free itself.
signal enemy_died(enemy: Node)

## Emitted when the player's health changes. Subscribed to by future HUD (Week 3).
signal player_health_changed(current: int, max_health: int)
