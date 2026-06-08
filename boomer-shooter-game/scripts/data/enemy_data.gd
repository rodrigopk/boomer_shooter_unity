class_name EnemyData
extends Resource

@export var display_name: String = ""
@export var max_health: int = 0
@export var move_speed: float = 0.0
@export var damage: int = 0
@export var detection_range: float = 0.0
@export var sprite_texture: Texture2D
@export var attack_projectile: PackedScene

# Ranged-only fields (unused when attack_projectile is null).
@export var attack_range: float = 0.0
@export var preferred_distance: float = 0.0
@export var attack_cooldown: float = 0.0
@export var projectile_speed: float = 0.0
