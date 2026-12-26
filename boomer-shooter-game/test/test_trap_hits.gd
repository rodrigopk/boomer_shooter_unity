extends GutTest

## Runs the real trap scenes against real bodies in the physics world, so a trap that stops
## moving or a misplaced hazard area fails here (ADR-0035).

const CYCLE: float = 1.0


func _start(path: String, height: float) -> Trap:
	var trap := (load(path) as PackedScene).instantiate() as Trap
	trap.data = trap.data.duplicate() as TrapData
	trap.data.damage = 1
	trap.data.cycle_duration = CYCLE
	trap.position.y = height
	add_child_autofree(trap)
	return trap


## A player-sized body. Returns its health; every hit costs 1 HP.
func _stand_at(x: float) -> Health:
	var body := CharacterBody3D.new()
	body.collision_layer = 2
	var collision := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.4
	capsule.height = 1.8
	collision.shape = capsule
	collision.position.y = 0.9
	body.add_child(collision)
	var health := Health.new()
	health.name = "Health"
	body.add_child(health)
	body.position.x = x
	add_child_autofree(body)
	return health


func _hits(health: Health) -> int:
	return health.max_health - health.current_health


func test_blade_hits_once_per_visit() -> void:
	var trap := _start("res://scenes/traps/swinging_blade.tscn", 4.0)
	var centre := _stand_at(0.0)
	var rest_side := _stand_at(2.2)
	var far_side := _stand_at(-2.2)
	await wait_physics_frames(5)
	trap.trigger()
	await wait_physics_frames(6)
	assert_eq(_hits(rest_side), 0, "standing by the resting blade isn't an instant hit")
	# Just past two full cycles, so the blade has turned at both sides twice.
	await wait_physics_frames(118)
	assert_eq(_hits(centre), 4, "the blade crosses the centre twice per cycle")
	assert_eq(_hits(far_side), 2, "one hit per visit, even as the blade turns round")
	assert_eq(_hits(rest_side), 2, "one hit per visit, even as the blade turns round")


func test_spikes_hit_once_per_thrust() -> void:
	var trap := _start("res://scenes/traps/spike_trap.tscn", 0.0)
	trap.data.cycle_duration = 1.2
	var health := _stand_at(0.0)
	await wait_physics_frames(5)
	trap.trigger()
	await wait_physics_frames(24)
	assert_almost_eq((trap as SpikeTrap).spikes.position.y, 0.0, 0.001, "spikes are up")
	assert_eq(_hits(health), 1)
	await wait_physics_frames(72)
	assert_eq(_hits(health), 2)
