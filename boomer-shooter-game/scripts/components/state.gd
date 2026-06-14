class_name State
extends Node

## Base class for a single behaviour in a StateMachine (ADR-0021). Subclasses
## override the virtuals below. The base is host-agnostic: it knows only its
## owning machine, never what kind of actor it drives.

## Back-reference to the owning machine, set by StateMachine.add_state().
var machine: StateMachine


## Called once when this state becomes current. Set up per-state intent here
## (e.g. pick an orbit direction, latch a flee target).
func enter() -> void:
	pass


## Called once when leaving this state. Tear down anything enter() started.
func exit() -> void:
	pass


## Called every physics frame while this state is current. Drive movement here.
func physics_update(_delta: float) -> void:
	pass
