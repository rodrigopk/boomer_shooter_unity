class_name BotRoute
extends Resource

## The path the bot playtester follows through a level (ADR-0030). No navmesh: the
## points are placed so straight lines between them are clear of walls.

## World-space points, visited in order. Y is ignored.
@export var points: PackedVector3Array = PackedVector3Array()
## Indices into `points` where the bot presses interact (e.g. the objective switch)
## and waits until the objective activates.
@export var interact_at: PackedInt32Array = PackedInt32Array()
## True for scenes without an exit (combat arenas): the run is won once every
## enemy is dead, and the bot hunts enemies after the route is finished.
@export var win_by_clearing_enemies: bool = false
