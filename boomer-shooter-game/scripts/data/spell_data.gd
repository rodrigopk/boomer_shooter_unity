class_name SpellData
extends Resource

@export var display_name: String = ""
@export var mana_cost: int = 0
@export var damage: int = 0
@export var projectile_scene: PackedScene
@export var projectile_speed: float = 0.0
@export var cooldown: float = 0.0
@export var icon: Texture2D

## Tint for the HUD crosshair ring when this spell is active. White = neutral.
@export var color: Color = Color.WHITE
