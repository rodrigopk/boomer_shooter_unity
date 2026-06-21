class_name SocializeState
extends State

## Non-combat behaviour (ADR-0024): walk over to a friendly-faction member and
## linger beside them for socialize_time, then drift back to idle. A purely social
## interaction — interrupted instantly if a hostile is sighted, and abandoned if
## the partner wanders off or itself enters combat.
##
## No strict pairing handshake: each enemy independently approaches its nearest
## at-peace friendly and stops at SOCIAL_DISTANCE, so two of them naturally meet
## and stand together. Neutral-avoidance still applies while approaching.

## How close partners stand when socializing.
const TOGETHER_DISTANCE: float = 1.8

# Untyped on purpose: typing this as Enemy would create a class_name cycle
# (Enemy references the state classes and vice-versa). Duck-typed at runtime.
var enemy

var _partner: Node3D = null
var _dwell_accum: float = 0.0
var _together: bool = false


func enter() -> void:
	_partner = enemy.find_social_partner()
	_dwell_accum = 0.0
	_together = false
	# Nobody to socialize with — bail straight back to idle.
	if _partner == null:
		machine.transition_to("idle")


func physics_update(delta: float) -> void:
	if enemy.data == null:
		machine.transition_to("idle")
		return

	# A sighted hostile ends socializing immediately.
	var hostile: Node3D = enemy.sense_hostile(delta)
	if hostile != null:
		enemy.acquire_target(hostile)
		machine.transition_to(enemy.combat_entry_state())
		return

	# Partner gone (freed, left the area, or itself now fighting) — give up.
	if _partner == null or not is_instance_valid(_partner) \
			or not _partner.has_method("is_at_peace") or not _partner.is_at_peace():
		machine.transition_to("idle")
		return

	# Keep clear of neutral-faction neighbours even while mingling.
	if enemy.apply_neutral_avoidance():
		return

	var to_partner: Vector3 = _partner.global_position - enemy.global_position
	to_partner.y = 0.0

	if to_partner.length() <= TOGETHER_DISTANCE:
		# Standing together: linger, then head back to idle.
		enemy.stop_horizontal()
		_together = true
		_dwell_accum += delta
		if _dwell_accum >= enemy.data.socialize_time:
			machine.transition_to("idle")
		return

	# Not there yet (and not yet been together) — approach the partner.
	if not _together:
		var dir: Vector3 = to_partner.normalized()
		enemy.velocity.x = dir.x * enemy.data.move_speed
		enemy.velocity.z = dir.z * enemy.data.move_speed
	else:
		# Drifted apart after socializing — call it done.
		machine.transition_to("idle")
