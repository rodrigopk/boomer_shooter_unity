extends GutTest

## Tests for SpellProgress (ADR-0034): experience, levels, and the drift they give.


func _progress(xp: int = 0, drift_multiplier: float = 1.0) -> SpellProgress:
	var spell := SpellData.new()
	spell.drift_multiplier = drift_multiplier
	return SpellProgress.make(spell, xp)


func test_level_changes_exactly_at_each_threshold() -> void:
	for case: Array in [[0, 1], [99, 1], [100, 2], [249, 2], [250, 3], [449, 3],
			[450, 4], [699, 4], [700, 5], [99999, 5]]:
		assert_eq(_progress(case[0]).level(), case[1], "level at %d XP" % case[0])


func test_add_xp_reports_only_level_ups() -> void:
	var progress := _progress()
	assert_false(progress.add_xp(99), "still level 1")
	assert_true(progress.add_xp(1), "reaches level 2")
	assert_false(progress.add_xp(10), "still level 2")
	assert_eq(progress.xp, 110)


func test_one_large_gain_can_skip_levels() -> void:
	var progress := _progress()
	assert_true(progress.add_xp(500))
	assert_eq(progress.level(), 4)


func test_add_xp_ignores_non_positive_amounts() -> void:
	var progress := _progress(120)
	assert_false(progress.add_xp(-50))
	assert_false(progress.add_xp(0))
	assert_eq(progress.xp, 120)


func test_drift_shrinks_each_level_to_none() -> void:
	var expected: Array[float] = [8.0, 5.5, 3.5, 1.5, 0.0]
	var xp: Array[int] = [0, 100, 250, 450, 700]
	for i: int in range(expected.size()):
		assert_almost_eq(rad_to_deg(_progress(xp[i]).drift()), expected[i], 0.001)


func test_drift_scales_with_the_spell_multiplier() -> void:
	assert_almost_eq(rad_to_deg(_progress(0, 2.5).drift()), 20.0, 0.001)


func test_level_fraction_fills_between_levels_and_stays_full_at_the_cap() -> void:
	assert_almost_eq(_progress(0).level_fraction(), 0.0, 0.001)
	assert_almost_eq(_progress(50).level_fraction(), 0.5, 0.001)
	assert_almost_eq(_progress(100).level_fraction(), 0.0, 0.001)
	assert_almost_eq(_progress(175).level_fraction(), 0.5, 0.001)
	assert_almost_eq(_progress(700).level_fraction(), 1.0, 0.001)
