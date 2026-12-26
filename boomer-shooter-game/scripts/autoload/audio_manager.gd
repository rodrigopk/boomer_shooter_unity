extends Node

## Plays sound effects in response to gameplay events (ADR-0016).

const FIREBOLT_PATH: String = "res://resources/spells/firebolt.tres"
const CAST_SOUNDS: Dictionary[String, AudioStream] = {
	FIREBOLT_PATH: preload("res://assets/audio/spells/fire_projectile.mp3"),
	"res://resources/spells/lightning.tres": preload("res://assets/audio/spells/spark.mp3"),
	"res://resources/spells/ice_cone.tres": preload("res://assets/audio/spells/ice_cone.mp3"),
}
const FIREBOLT_IMPACT: AudioStream = preload("res://assets/audio/spells/flames.mp3")
const FIRE_DEATH: AudioStream = preload("res://assets/audio/enemies/dying_in_flames_3.wav")
const ICE_BREAKING: AudioStream = preload("res://assets/audio/enemies/ice_breaking.mp3")
const MELEE_SWING: AudioStream = preload("res://assets/audio/enemies/swing.mp3")
const MELEE_IMPACT: AudioStream = preload("res://assets/audio/enemies/crush.mp3")
const PLAYER_DEATH: AudioStream = preload("res://assets/audio/player/dying_scream.mp3")
const PLAYER_HURT: AudioStream = preload("res://assets/audio/player/eh.mp3")
const DOOR_OPENING: AudioStream = preload("res://assets/audio/props/door_opening.mp3")
const CHAIN_PULL: AudioStream = preload("res://assets/audio/props/pull_chain.mp3")
const POTION_BUBBLES: AudioStream = preload("res://assets/audio/props/bubbles.mp3")

# Last player health value we observed, so we can play a "hit" cue only when
# health actually drops. -1 means "not yet seen" (seeded on the first change).
var _last_health: int = -1

var _cast_players: Dictionary[String, AudioStreamPlayer] = {}
var _firebolt_impact_player: AudioStreamPlayer
var _fire_death_player: AudioStreamPlayer
var _ice_breaking_player: AudioStreamPlayer
var _melee_impact_player: AudioStreamPlayer
var _death_player: AudioStreamPlayer
var _hurt_player: AudioStreamPlayer
var _door_opening_player: AudioStreamPlayer
var _chain_player: AudioStreamPlayer
var _potion_player: AudioStreamPlayer


func _ready() -> void:
	for spell_path: String in CAST_SOUNDS:
		_cast_players[spell_path] = _add_sound_player(CAST_SOUNDS[spell_path])
	_firebolt_impact_player = _add_sound_player(FIREBOLT_IMPACT)
	_fire_death_player = _add_sound_player(FIRE_DEATH)
	_ice_breaking_player = _add_sound_player(ICE_BREAKING)
	var melee_player := _add_sound_player(MELEE_SWING)
	_melee_impact_player = _add_sound_player(MELEE_IMPACT)
	_death_player = _add_sound_player(PLAYER_DEATH)
	# Gameplay pauses immediately on death. Keep the scream audible until scene change.
	_death_player.process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().scene_changed.connect(_death_player.stop)
	_hurt_player = _add_sound_player(PLAYER_HURT)
	# Keep the short hurt cue audible over simultaneous spell impacts.
	_hurt_player.volume_db = 5.0
	_door_opening_player = _add_sound_player(DOOR_OPENING)
	_chain_player = _add_sound_player(CHAIN_PULL)
	_potion_player = _add_sound_player(POTION_BUBBLES)

	EventBus.spell_cast.connect(_play_spell)
	EventBus.spell_projectile_hit.connect(_on_spell_projectile_hit)
	EventBus.enemy_attacked.connect(_on_enemy_attacked)
	EventBus.enemy_melee_swung.connect(melee_player.play.bind(0.0))
	EventBus.enemy_melee_hit.connect(_on_enemy_melee_hit)
	EventBus.enemy_died.connect(_on_enemy_died)
	EventBus.frozen_enemy_shattered.connect(_ice_breaking_player.play.bind(0.0))
	EventBus.player_died.connect(_on_player_died)
	EventBus.objective_activated.connect(_on_objective_activated)
	EventBus.door_opened.connect(_on_door_opened)
	EventBus.chain_pulled.connect(_chain_player.play.bind(0.0))
	EventBus.potion_consumed.connect(_potion_player.play.bind(0.0))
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


func _on_enemy_melee_hit(target: Node3D) -> void:
	if target is Enemy:
		_melee_impact_player.play()


func _on_spell_projectile_hit(spell: SpellData, target: Node3D) -> void:
	if spell.resource_path != FIREBOLT_PATH:
		return
	_firebolt_impact_player.play()
	if target is Enemy:
		var health: Health = Health.of(target)
		if health != null and health.is_dead():
			# The enemy's death handler queued the autoplay billboard earlier in this hit.
			# Start audio in the same deferred batch as the billboard's insertion.
			_fire_death_player.play.call_deferred()


func _play_spell(spell: Resource) -> void:
	if spell == null:
		return
	var player: AudioStreamPlayer = _cast_players.get(spell.resource_path)
	if player != null:
		player.play()


func _on_enemy_died(_enemy: Node) -> void:
	_play("enemy_died")


func _on_player_died() -> void:
	_last_health = -1
	_hurt_player.stop()
	_death_player.play()
	_play("player_died")


func _on_objective_activated() -> void:
	_play("objective_activated")


func _on_door_opened(_door: Node) -> void:
	_door_opening_player.play()


func _on_level_exit_reached() -> void:
	_last_health = -1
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


func _play(cue: String) -> void:
	Log.info("AudioManager", "cue: %s" % cue)
	if cue == "player_hit":
		_hurt_player.play()
