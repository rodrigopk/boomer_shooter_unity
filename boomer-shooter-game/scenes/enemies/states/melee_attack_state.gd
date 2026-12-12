class_name MeleeAttackState
extends State

## Melee behaviour: the chaser commits to an attack instead of orbiting forever.
##
##   WINDUP  — hold position and show the charge tell for data.attack_windup seconds.
##   LUNGE   — dash at the target at data.lunge_speed for up to data.lunge_max_time;
##             the strike lands the moment the target is within data.melee_range.
##   RECOVER — slow drift for data.attack_recover_time (the punish window), then back
##             to strafe.
##
## The wind-up is what keeps it fair: the lunge direction is locked the moment it
## starts (aimed at where the target stood at the end of the wind-up), so a player who
## side-steps or backs off during the tell makes it miss.

enum Phase { WINDUP, LUNGE, RECOVER }

# Untyped on purpose: typing this as Enemy would create a class_name cycle
# (Enemy references the state classes and vice-versa). Duck-typed at runtime.
var enemy
var _phase: Phase = Phase.WINDUP
var _phase_time: float = 0.0
var _swing_time: float = 0.0
var _lunge_dir: Vector3 = Vector3.ZERO


func enter() -> void:
	_set_phase(Phase.WINDUP)
	enemy.set_telegraph(not enemy.show_melee_windup(0.0))
	enemy.stop_horizontal()


func exit() -> void:
	enemy.set_telegraph(false)
	enemy.show_melee_swing(-1.0)


func physics_update(delta: float) -> void:
	var target: Node3D = enemy.get_target()
	if target == null or enemy.data == null:
		machine.transition_to("idle")
		return
	_phase_time += delta
	if _phase != Phase.WINDUP:
		_swing_time += delta
		enemy.show_melee_swing(_swing_time)
	var data = enemy.data
	match _phase:
		Phase.WINDUP:
			enemy.stop_horizontal()
			if _phase_time >= data.attack_windup:
				var to_target: Vector3 = target.global_position - enemy.global_position
				to_target.y = 0.0
				_lunge_dir = to_target.normalized()
				_set_phase(Phase.LUNGE)
				enemy.set_telegraph(false)
				_swing_time = 0.0
				enemy.show_melee_swing(_swing_time)
				EventBus.enemy_melee_swung.emit()
			else:
				enemy.show_melee_windup(_phase_time)
		Phase.LUNGE:
			if enemy.melee_strike(target):
				_set_phase(Phase.RECOVER)
				enemy.stop_horizontal()
				return
			if _phase_time >= data.lunge_max_time:
				_set_phase(Phase.RECOVER)  # whiffed — the player dodged
				enemy.stop_horizontal()
				return
			enemy.velocity.x = _lunge_dir.x * data.lunge_speed
			enemy.velocity.z = _lunge_dir.z * data.lunge_speed
		Phase.RECOVER:
			# Coast to a stop rather than freezing mid-lunge.
			enemy.velocity.x = move_toward(enemy.velocity.x, 0.0, data.lunge_speed * delta * 4.0)
			enemy.velocity.z = move_toward(enemy.velocity.z, 0.0, data.lunge_speed * delta * 4.0)
			if _phase_time >= data.attack_recover_time:
				machine.transition_to("strafe")


func _set_phase(phase: Phase) -> void:
	_phase = phase
	_phase_time = 0.0
