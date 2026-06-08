extends Node

## Authoritative source of truth for player state.
## Mirrors the player's Health component and re-broadcasts via EventBus.

enum RunState { PLAYING, WON, LOST }

var current_health: int = 0
var max_health: int = 0

var max_mana: int = 100
var current_mana: int = max_mana
var _mana_regen_rate: float = 8.0
var _mana_regen_accum: float = 0.0

var run_state: RunState = RunState.PLAYING


func _ready() -> void:
	EventBus.level_exit_reached.connect(_on_level_exit_reached)
	EventBus.player_mana_changed.emit(current_mana, max_mana)


func _process(delta: float) -> void:
	if current_mana >= max_mana:
		return
	_mana_regen_accum += _mana_regen_rate * delta
	var regen_int: int = int(_mana_regen_accum)
	if regen_int > 0:
		_mana_regen_accum -= regen_int
		current_mana = min(current_mana + regen_int, max_mana)
		EventBus.player_mana_changed.emit(current_mana, max_mana)


## Call this from the player's _ready() after the Health component is set up.
func connect_to_player_health(health: Health) -> void:
	max_health = health.max_health
	current_health = health.current_health
	health.health_changed.connect(_on_player_health_changed)
	health.died.connect(_on_player_died)
	Log.write("[GameState] Connected to player Health")


func try_spend_mana(cost: int) -> bool:
	if current_mana < cost:
		return false
	current_mana -= cost
	EventBus.player_mana_changed.emit(current_mana, max_mana)
	return true


func _on_player_health_changed(current: int, max_hp: int) -> void:
	current_health = current
	max_health = max_hp
	EventBus.player_health_changed.emit(current, max_hp)


func _on_player_died() -> void:
	if run_state == RunState.PLAYING:
		run_state = RunState.LOST
		Log.write("[GameState] Player died — run state: LOST")
		EventBus.player_died.emit()


func _on_level_exit_reached() -> void:
	if run_state == RunState.PLAYING:
		run_state = RunState.WON
		Log.write("[GameState] Level exit reached — run state: WON")
