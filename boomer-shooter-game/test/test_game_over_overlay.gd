extends GutTest

## GameOverOverlay reacts to terminal EventBus signals, presents once
## (idempotent), and on confirm returns to the title (ADR-0015). Pause,
## mouse-capture, and the actual scene change are integration concerns verified
## in the manual playtest; here we test the state logic and input gating.

const OverlayScript = preload("res://scenes/ui/game_over_overlay.gd")


# Build a spy-able overlay. Not added to the tree, so get_tree() is null inside
# the overlay (its side effects are guarded) and we never pause the test tree.
func _make_overlay() -> Object:
	var o: Object = partial_double(OverlayScript).new()
	autofree(o)
	o._ready()
	return o


func _accept_event() -> InputEventAction:
	var ev := InputEventAction.new()
	ev.action = "ui_accept"
	ev.pressed = true
	return ev


# ── Presentation ────────────────────────────────────────────────────────────────

func test_hidden_on_ready() -> void:
	var o: Object = _make_overlay()
	assert_false(o.is_showing, "overlay should not be showing on ready")


func test_shows_game_over_on_player_died() -> void:
	var o: Object = _make_overlay()
	EventBus.player_died.emit()
	assert_true(o.is_showing, "is_showing should be true after player_died")
	assert_eq(o.outcome_text, "GAME OVER", "lose outcome text")


func test_shows_win_on_level_exit_reached() -> void:
	var o: Object = _make_overlay()
	EventBus.level_exit_reached.emit()
	assert_true(o.is_showing, "is_showing should be true after level_exit_reached")
	assert_eq(o.outcome_text, "YOU WIN!", "win outcome text")


func test_show_is_idempotent() -> void:
	var o: Object = _make_overlay()
	o._show("GAME OVER")
	o._show("YOU WIN!")
	assert_eq(o.outcome_text, "GAME OVER", "first terminal event should win; re-show is ignored")


# ── Confirm input gating ──────────────────────────────────────────────────────────

func test_confirm_ignored_while_hidden() -> void:
	var o: Object = _make_overlay()
	o._unhandled_input(_accept_event())
	assert_not_called(o, "_return_to_title")


func test_confirm_returns_to_title_while_showing() -> void:
	var o: Object = _make_overlay()
	o._show("GAME OVER")
	o._unhandled_input(_accept_event())
	assert_called(o, "_return_to_title")
