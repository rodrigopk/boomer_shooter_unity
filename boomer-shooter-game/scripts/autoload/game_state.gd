extends Node

## Authoritative source of truth for player state.
## Mirrors the player's Health component and re-broadcasts via EventBus.

var current_health: int = 0
var max_health: int = 0

## Call this from the player's _ready() after the Health component is set up.
## Subscribes to health signals and populates initial values.
func connect_to_player_health(health: Health) -> void:
	max_health = health.max_health
	current_health = health.current_health
	health.health_changed.connect(_on_player_health_changed)
	Log.write("[GameState] Connected to player Health")


func _on_player_health_changed(current: int, max_hp: int) -> void:
	current_health = current
	max_health = max_hp
	if Engine.has_singleton("EventBus"):
		EventBus.player_health_changed.emit(current, max_hp)
