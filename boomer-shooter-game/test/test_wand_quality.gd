extends GutTest

const WandQualityScript = preload("res://scripts/data/wand_quality.gd")

const Q = WandQualityScript.Quality


func test_quality_for_roll_bands() -> void:
	# Cumulative bands: REGULAR [0, 0.85), DEFECTIVE [0.85, 0.95), SUPERIOR [0.95, 1).
	assert_eq(WandQualityScript.quality_for_roll(0.0), Q.REGULAR, "0.0 → Regular")
	assert_eq(WandQualityScript.quality_for_roll(0.84), Q.REGULAR, "0.84 → Regular")
	assert_eq(WandQualityScript.quality_for_roll(0.85), Q.DEFECTIVE, "0.85 → Defective")
	assert_eq(WandQualityScript.quality_for_roll(0.94), Q.DEFECTIVE, "0.94 → Defective")
	assert_eq(WandQualityScript.quality_for_roll(0.95), Q.SUPERIOR, "0.95 → Superior")
	assert_eq(WandQualityScript.quality_for_roll(0.999), Q.SUPERIOR, "0.999 → Superior")


func test_damage_multipliers() -> void:
	assert_eq(WandQualityScript.damage_mult(Q.REGULAR), 1.0, "Regular = baseline")
	assert_eq(WandQualityScript.damage_mult(Q.SUPERIOR), 1.5, "Superior > baseline")
	assert_eq(WandQualityScript.damage_mult(Q.DEFECTIVE), 0.6, "Defective < baseline")


func test_charge_ranges_within_bounds() -> void:
	for i in 50:
		var regular: int = WandQualityScript.roll_charges(Q.REGULAR)
		assert_between(regular, 20, 50, "Regular charges in [20, 50]")
		var defective: int = WandQualityScript.roll_charges(Q.DEFECTIVE)
		assert_between(defective, 20, 50, "Defective charges in [20, 50]")


func test_superior_always_rolls_max_charges() -> void:
	for i in 20:
		assert_eq(WandQualityScript.roll_charges(Q.SUPERIOR), 50,
			"Superior always rolls the maximum (50) charges")


func test_accuracy_drift() -> void:
	assert_eq(WandQualityScript.accuracy_drift(Q.REGULAR), 0.0, "Regular is precise")
	assert_eq(WandQualityScript.accuracy_drift(Q.SUPERIOR), 0.0, "Superior is precise")
	assert_gt(WandQualityScript.accuracy_drift(Q.DEFECTIVE), 0.0, "Defective drifts")


func test_labels() -> void:
	assert_eq(WandQualityScript.label(Q.REGULAR), "", "Regular has no suffix")
	assert_eq(WandQualityScript.label(Q.SUPERIOR), "Superior", "Superior suffix")
	assert_eq(WandQualityScript.label(Q.DEFECTIVE), "Defective", "Defective suffix")
