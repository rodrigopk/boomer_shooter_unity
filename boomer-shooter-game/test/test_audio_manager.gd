extends GutTest

## AudioManager subscribes to existing EventBus signals and plays a cue per
## event (ADR-0016). We spy on `_play` with a partial double so we can assert
## the signal→cue mapping without a real audio device.

const AudioManagerScript = preload("res://scripts/autoload/audio_manager.gd")
const FIREBOLT = preload("res://resources/spells/firebolt.tres")
const LIGHTNING = preload("res://resources/spells/lightning.tres")
const ICE_CONE = preload("res://resources/spells/ice_cone.tres")


func test_player_cast_starts_audio_for_each_spell() -> void:
	for spell: SpellData in [FIREBOLT, LIGHTNING, ICE_CONE]:
		var manager := AudioManagerScript.new()
		add_child(manager)
		EventBus.spell_cast.emit(spell)
		assert_true(manager._cast_players[spell.resource_path].playing, spell.display_name)
		manager.free()


func test_enemy_cast_starts_audio_only_for_ranged_attack() -> void:
	var manager := AudioManagerScript.new()
	add_child_autofree(manager)
	var enemy: Enemy = autofree(Enemy.new())
	enemy.data = EnemyData.new()
	enemy.data.spell = ICE_CONE
	EventBus.enemy_attacked.emit(enemy, "melee")
	assert_false(manager._cast_players[ICE_CONE.resource_path].playing)
	EventBus.enemy_attacked.emit(enemy, "ranged")
	assert_true(manager._cast_players[ICE_CONE.resource_path].playing)


# Stub the cue logger before entering the tree and subscribing to gameplay events.
func _make_manager() -> Object:
	var am: Object = partial_double(AudioManagerScript).new()
	stub(am, "_play").to_do_nothing()
	add_child_autofree(am)
	return am


# ── Cue on each subscribed event ────────────────────────────────────────────────

func test_plays_cue_on_enemy_died() -> void:
	var am: Object = _make_manager()
	var enemy: Node = autofree(Node.new())
	EventBus.enemy_died.emit(enemy)
	assert_called(am, "_play", ["enemy_died"])


func test_plays_cue_on_player_died() -> void:
	var am: Object = _make_manager()
	EventBus.player_died.emit()
	assert_called(am, "_play", ["player_died"])


func test_plays_cue_on_objective_activated() -> void:
	var am: Object = _make_manager()
	EventBus.objective_activated.emit()
	assert_called(am, "_play", ["objective_activated"])


func test_plays_cue_on_level_exit_reached() -> void:
	var am: Object = _make_manager()
	EventBus.level_exit_reached.emit()
	assert_called(am, "_play", ["level_exit_reached"])


# ── Health: hit cue only on a decrease ──────────────────────────────────────────

func test_plays_hit_cue_when_health_decreases() -> void:
	var am: Object = _make_manager()
	am._last_health = 100
	EventBus.player_health_changed.emit(60, 100)
	assert_called(am, "_play", ["player_hit"])


func test_no_cue_when_health_increases() -> void:
	var am: Object = _make_manager()
	am._last_health = 60
	EventBus.player_health_changed.emit(90, 100)
	assert_eq(get_call_count(am, "_play"), 0, "regen / health increase should not play a cue")


func test_no_cue_when_health_unchanged() -> void:
	var am: Object = _make_manager()
	am._last_health = 80
	EventBus.player_health_changed.emit(80, 100)
	assert_eq(get_call_count(am, "_play"), 0, "an unchanged health value should not play a cue")


func test_hurt_sound_overlaps_other_cues_and_plays_after_restart() -> void:
	var manager := AudioManagerScript.new()
	add_child_autofree(manager)
	EventBus.spell_cast.emit(FIREBOLT)
	EventBus.player_health_changed.emit(0, 100)
	assert_true(manager._hurt_player.playing, "lethal damage plays the hurt sound")
	assert_true(manager._cast_players[FIREBOLT.resource_path].playing, "the cast keeps playing")
	EventBus.player_died.emit()
	assert_false(manager._hurt_player.playing)
	assert_true(manager._death_player.playing)
	assert_eq(manager._death_player.process_mode, Node.PROCESS_MODE_ALWAYS)
	EventBus.player_health_changed.emit(70, 100)
	assert_true(manager._hurt_player.playing, "the next run starts from full health")


func test_door_opening_plays_the_door_sound() -> void:
	var manager := AudioManagerScript.new()
	add_child_autofree(manager)
	assert_false(manager._door_opening_player.playing)
	EventBus.door_opened.emit(null)
	assert_true(manager._door_opening_player.playing, "an opening door creaks")


func test_chain_pull_plays_only_the_chain_sound() -> void:
	var manager := AudioManagerScript.new()
	add_child_autofree(manager)
	EventBus.chain_pulled.emit()
	assert_true(manager._chain_player.playing)
	assert_false(manager._potion_player.playing)


func test_potion_consumption_plays_only_bubbles() -> void:
	var manager := AudioManagerScript.new()
	add_child_autofree(manager)
	EventBus.potion_consumed.emit()
	assert_true(manager._potion_player.playing)
	assert_false(manager._chain_player.playing)
