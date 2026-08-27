class_name Torch
extends Node3D

## A wall-mounted sconce torch: static wand-shaft body, animated flame sprite, and a
## flickering point light (docs/plans/wall-torches.md). Decoration and light source in one.

## The light this torch casts. Optional so a bare test instance stays crash-safe.
@export var light: OmniLight3D
## The animated flame billboard. Optional for the same reason.
@export var flame_sprite: AnimatedSprite3D

## Steady-state energy the light flickers around, and how far it swings from that.
@export var base_energy: float = 0.7
@export var flicker_amplitude: float = 0.15

## Two layered frequencies (Hz) give the flicker an organic feel instead of one clean
## pulse: a fast "breeze" wobble and a slower "fuel/air" wobble underneath it.
const FAST_HZ: float = 3.2
const SLOW_HZ: float = 0.8

var _time: float = 0.0
var _flicker_phase: float = 0.0


func _ready() -> void:
	# Randomised so multiple torches in view don't flicker in lockstep.
	_flicker_phase = randf() * TAU
	# AnimatedSprite3D's `autoplay` is a real property, but Godot hides it behind the
	# Inspector's "advanced" toggle — easy to miss per-scene, so start playback here
	# instead of depending on it. Plays whichever animation is already selected.
	if flame_sprite != null:
		flame_sprite.play()
	Log.info("Torch", "Initialized at %s" % global_position)


func _process(delta: float) -> void:
	if light == null:
		return
	_time += delta
	light.light_energy = flicker_energy(_time, _flicker_phase, base_energy, flicker_amplitude)


## Pure flicker energy calculation, unit-testable without a node — same pattern as
## DroppedWand.hover_offset(). The 0.7/0.3 weighting sums to 1.0, so the result always
## stays within [base - amplitude, base + amplitude].
static func flicker_energy(time: float, phase: float, base: float, amplitude: float) -> float:
	var fast: float = sin(time * FAST_HZ * TAU + phase) * amplitude * 0.7
	var slow: float = sin(time * SLOW_HZ * TAU + phase) * amplitude * 0.3
	return base + fast + slow
