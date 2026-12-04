class_name BotProfile
extends Resource

## Skill settings for the bot playtester (ADR-0030). Each value mimics a human limit,
## so a profile approximates a novice, average or skilled player. Tuned once to match
## those labels; changing them changes what "average" means, so treat them as fixed
## while tuning enemies.

@export var display_name: String = ""

## Seconds an enemy must be noticed before the bot starts aiming at it.
@export var reaction_time: float = 0.3
## Standard deviation (degrees) of aim error, re-drawn every aim_noise_interval.
@export var aim_error_deg: float = 3.5
@export var aim_noise_interval: float = 0.4
## Maximum turn speed (degrees per second), like the speed of a mouse flick.
@export var turn_rate_deg: float = 300.0
## Fire only when the crosshair is within this many degrees of the aim point.
@export var fire_tolerance_deg: float = 4.0
## Maximum clicks per second for projectile spells.
@export var clicks_per_second: float = 6.0
## Half of this angle either side of the view is visible (a human's field of view).
@export var fov_deg: float = 90.0
## Farthest distance (m) at which the bot notices and engages enemies.
@export var view_range: float = 22.0

## Side-step while fighting, flipping direction every strafe_flip_min..max seconds.
@export var strafe_while_shooting: bool = true
@export var strafe_flip_min: float = 0.8
@export var strafe_flip_max: float = 2.0
## Back away from melee enemies closer than this (m). 0 = never back off.
@export var melee_keep_distance: float = 4.0
## Aim ahead of moving targets (projectile lead).
@export var lead_targets: bool = false
## Prefer the melee enemy closing in over the nearest enemy.
@export var prioritize_melee: bool = false
