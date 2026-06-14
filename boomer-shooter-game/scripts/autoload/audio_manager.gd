extends Node

## Global audio manager (ADR-0016). Subscribes to existing EventBus signals and
## plays a short SFX cue per game event. Cues are placeholder/silent stubs for the
## MVP — the hook points are real; assigning AudioStreams later upgrades this to
## audible feedback with no structural change. Reacting to the bus (rather than
## being called by each emitter) keeps audio decoupled per ADR-0002.

# Last player health value we observed, so we can play a "hit" cue only when
# health actually drops. -1 means "not yet seen" (seeded on the first change).
var _last_health: int = -1

var _player: AudioStreamPlayer


func _ready() -> void:
	_player = AudioStreamPlayer.new()
	add_child(_player)

	EventBus.enemy_died.connect(_on_enemy_died)
	EventBus.player_died.connect(_on_player_died)
	EventBus.objective_activated.connect(_on_objective_activated)
	EventBus.level_exit_reached.connect(_on_level_exit_reached)
	EventBus.player_health_changed.connect(_on_player_health_changed)

	Log.write("[AudioManager] Initialised")


func _on_enemy_died(_enemy: Node) -> void:
	_play("enemy_died")


func _on_player_died() -> void:
	_play("player_died")


func _on_objective_activated() -> void:
	_play("objective_activated")


func _on_level_exit_reached() -> void:
	_play("level_exit_reached")


func _on_player_health_changed(current: int, max_health: int) -> void:
	# Only a damage cue: play when health drops versus the last seen value. The
	# first change seeds from max_health (player starts at full), so the first
	# hit still sounds; regen increases and no-op emissions stay silent.
	if _last_health < 0:
		_last_health = max_health
	if current < _last_health:
		_play("player_hit")
	_last_health = current


## Plays the cue's stub stream if one is assigned. For the MVP no streams are
## assigned (ADR-0016), so this logs the cue and is otherwise a silent no-op.
## To add real audio later, map `cue` → an AudioStream and play it on `_player`.
func _play(cue: String) -> void:
	Log.write("[AudioManager] cue: %s" % cue)
