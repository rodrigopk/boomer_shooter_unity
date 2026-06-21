class_name IdleState
extends State

## Non-combat default (ADR-0024): the enemy stands still and watches for hostiles.
## The moment perception finds one, it acquires the target and enters its combat
## entry state (chase or reposition). After idle_time it sets out to patrol (when
## the spawn probe found a route); with idle_time at 0 it simply keeps watch
## forever. Phase 3 will add Socialize to the non-combat cycle.

# Untyped on purpose: typing this as Enemy would create a class_name cycle
# (Enemy references the state classes and vice-versa). Duck-typed at runtime.
var enemy
var _idle_accum: float = 0.0


func enter() -> void:
	enemy.stop_horizontal()
	# A fresh idle has no current quarry.
	enemy.lose_target()
	_idle_accum = 0.0


func physics_update(delta: float) -> void:
	var hostile: Node3D = enemy.sense_hostile(delta)
	if hostile != null:
		enemy.acquire_target(hostile)
		machine.transition_to(enemy.combat_entry_state())
		return

	# Keep clear of neutral-faction neighbours rather than standing in them.
	if enemy.apply_neutral_avoidance():
		return
	enemy.stop_horizontal()

	if enemy.data == null:
		return

	# After idling a beat, pick something to do: socialize with a friendly partner
	# if one's around, otherwise set out to patrol. idle_time 0 = stay put forever.
	if enemy.data.idle_time > 0.0:
		_idle_accum += delta
		if _idle_accum >= enemy.data.idle_time:
			if enemy.data.socialize_time > 0.0 and enemy.find_social_partner() != null:
				machine.transition_to("socialize")
			elif enemy.has_patrol_route():
				machine.transition_to("patrol")
			else:
				_idle_accum = 0.0
