extends GutTest

## Tests for the pure helpers of the CombatTelemetry autoload (ADR-0030): enabling by
## command-line args, sample records, file naming and line encoding. The sampling loop
## and signal wiring are integration glue, verified by bot and manual playtests.

const TelemetryScript = preload("res://scripts/autoload/combat_telemetry.gd")


func test_disabled_without_flags() -> void:
	assert_false(TelemetryScript.is_enabled_by_args(PackedStringArray([])))
	assert_false(TelemetryScript.is_enabled_by_args(PackedStringArray(["--foo"])))


func test_enabled_by_telemetry_flag() -> void:
	assert_true(TelemetryScript.is_enabled_by_args(PackedStringArray(["--telemetry"])))


func test_enabled_by_bot_flag() -> void:
	assert_true(TelemetryScript.is_enabled_by_args(PackedStringArray(["--scene=x", "--bot"])))


func test_make_sample_rounds_and_flattens() -> void:
	var rec: Dictionary = TelemetryScript.make_sample(
		1.23456, "MeleeA", "melee", "strafe",
		Vector3(1.0444, 1.0, -2.0555), Vector3(0.5, -3.0, 0.25), 40, 5.6789, true)
	assert_eq(rec["ev"], "s")
	assert_eq(rec["t"], 1.23)
	assert_eq(rec["id"], "MeleeA")
	assert_eq(rec["k"], "melee")
	assert_eq(rec["st"], "strafe")
	assert_eq(rec["x"], 1.04)
	assert_eq(rec["z"], -2.06)
	assert_eq(rec["vx"], 0.5)
	assert_eq(rec["vz"], 0.25)
	assert_eq(rec["hp"], 40)
	assert_eq(rec["td"], 5.68)
	assert_eq(rec["los"], 1)


func test_make_sample_marks_missing_target() -> void:
	var rec: Dictionary = TelemetryScript.make_sample(
		0.0, "P", "player", "", Vector3.ZERO, Vector3.ZERO, 100, -1.0, false)
	assert_eq(rec["td"], -1.0, "no target is encoded as -1")
	assert_eq(rec["los"], 0)


func test_run_file_name_sanitizes_label() -> void:
	var name: String = TelemetryScript.run_file_name("main avg/seed 3", "2026-12-03T21:10:05")
	assert_eq(name, "2026-12-03_21-10-05_main_avg_seed_3.jsonl")


func test_encode_is_single_line_json() -> void:
	var line: String = TelemetryScript.encode({"ev": "end", "outcome": "won"})
	assert_false(line.contains("\n"))
	var parsed: Variant = JSON.parse_string(line)
	assert_eq(parsed["outcome"], "won")


func test_unique_id_dedupes_names() -> void:
	var taken: Dictionary = {}
	assert_eq(TelemetryScript.unique_id("Enemy", taken), "Enemy")
	assert_eq(TelemetryScript.unique_id("Enemy", taken), "Enemy_2")
	assert_eq(TelemetryScript.unique_id("Enemy", taken), "Enemy_3")
	assert_eq(TelemetryScript.unique_id("Player", taken), "Player")


func test_out_dir_override() -> void:
	assert_eq(TelemetryScript.out_dir_from_args(PackedStringArray(["--bot", "--telemetry-dir=/tmp/x"])), "/tmp/x")


func test_out_dir_default_is_logs_telemetry() -> void:
	assert_true(TelemetryScript.out_dir_from_args(PackedStringArray([])).ends_with("logs/telemetry"))
