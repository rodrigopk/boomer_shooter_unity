extends Node

## Plays sound effects in response to gameplay events (ADR-0016).

const CAST_SOUNDS: Dictionary[String, AudioStream] = {
	"res://resources/spells/firebolt.tres": preload("res://assets/audio/spells/fire_projectile.mp3"),
	"res://resources/spells/lightning.tres": preload("res://assets/audio/spells/spark.mp3"),
	"res://resources/spells/ice_cone.tres": preload("res://assets/audio/spells/ice_cone.mp3"),
}
const MELEE_SWING: AudioStream = preload("res://assets/audio/enemies/swing.mp3")

# Last player health value we observed, so we can play a "hit" cue only when
# health actually drops. -1 means "not yet seen" (seeded on the first change).
var _last_health: int = -1

var _cast_players: Dictionary[String, AudioStreamPlayer] = {}


func _ready() -> void:
	for spell_path: String in CAST_SOUNDS:
		_cast_players[spell_path] = _add_sound_player(CAST_SOUNDS[spell_path])
	var melee_player := _add_sound_player(MELEE_SWING)

	EventBus.spell_cast.connect(_play_spell)
	EventBus.enemy_attacked.connect(_on_enemy_attacked)
	EventBus.enemy_melee_swung.connect(melee_player.play.bind(0.0))
	EventBus.enemy_died.connect(_on_enemy_died)
	EventBus.player_died.connect(_on_player_died)
	EventBus.objective_activated.connect(_on_objective_activated)
	EventBus.level_exit_reached.connect(_on_level_exit_reached)
	EventBus.player_health_changed.connect(_on_player_health_changed)

	Log.info("AudioManager", "Initialised")


func _add_sound_player(stream: AudioStream) -> AudioStreamPlayer:
	var player := AudioStreamPlayer.new()
	player.stream = stream
	player.max_polyphony = 8
	add_child(player)
	return player


func _on_enemy_attacked(enemy: Node, kind: String) -> void:
	var caster := enemy as Enemy
	if kind == "ranged" and caster != null and caster.data != null:
		_play_spell(caster.data.spell)


func _play_spell(spell: Resource) -> void:
	if spell == null:
		return
	var player: AudioStreamPlayer = _cast_players.get(spell.resource_path)
	if player != null:
		player.play()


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


## Logs gameplay cues that are awaiting sound assets.
func _play(cue: String) -> void:
	Log.info("AudioManager", "cue: %s" % cue)
