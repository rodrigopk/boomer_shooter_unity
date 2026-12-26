class_name SpellData
extends Resource

## How a spell delivers its effect. PROJECTILE spawns a travelling bolt; CONE spawns
## a short-range area beam (see ConeArea). The caster branches on this — see ADR-0023.
enum CastType { PROJECTILE, CONE }

@export var display_name: String = ""
@export var damage: int = 0
## How a hit from this spell looks on the player's screen (ADR-0036).
@export var damage_kind: Health.DamageKind = Health.DamageKind.CUT
@export var cooldown: float = 0.0
@export var icon: Texture2D
## Optional non-looping "death" animation for enemies killed by this spell.
## A non-looping "shatter" animation enables shattering on actor contact.
@export var enemy_death_frames: SpriteFrames

## Tint for the HUD crosshair ring, projectile/cone sprite, and HUD swatch when this
## spell is active. White = neutral.
@export var color: Color = Color.WHITE

## Scales the aim drift of low spell levels (ADR-0034). Wide cones need more than bolts
## for the same loss of accuracy to be noticeable.
@export var drift_multiplier: float = 1.0

@export var cast_type: CastType = CastType.PROJECTILE

## --- PROJECTILE cast_type ---
@export var projectile_scene: PackedScene
@export var projectile_speed: float = 0.0
## Optional non-looping "impact" animation at the projectile collision point.
@export var projectile_impact_frames: SpriteFrames

## --- CONE cast_type ---
## Forward reach of the cone in metres.
@export var cone_range: float = 0.0
## Full opening angle of the cone in degrees.
@export var cone_angle_deg: float = 0.0
## Optional non-looping "impact" animation at a damaged target's sprite.
@export var cone_impact_frames: SpriteFrames
## Seconds between damage ticks while the beam is held.
@export var cone_tick_interval: float = 0.5
