extends GutTest

## Guards that the committed retro environment resource (ADR-0017) loads as a
## valid Environment with the retro-look invariants: fog on, no pixel-breaking
## post-FX.

const ENV_PATH := "res://resources/environment/retro_environment.tres"


func test_environment_resource_loads() -> void:
	var env: Environment = load(ENV_PATH)
	assert_not_null(env, "retro_environment.tres should load")
	assert_true(env is Environment, "resource should be an Environment")


func test_fog_is_enabled() -> void:
	var env: Environment = load(ENV_PATH)
	assert_true(env.fog_enabled, "fog should be enabled for atmosphere")


func test_no_pixel_breaking_post_effects() -> void:
	var env: Environment = load(ENV_PATH)
	assert_false(env.glow_enabled, "glow would blur the retro pixels (ADR-0003)")
	assert_false(env.adjustment_enabled, "color adjustment is disabled for the MVP")
