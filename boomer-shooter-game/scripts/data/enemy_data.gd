class_name EnemyData
extends Resource

@export var display_name: String = ""

## Faction allegiance (ADR-0024). Drives who this enemy fights, assists, ignores,
## or socializes with. Defaults to GOBLINOID so an un-tagged enemy is at least
## hostile to the player rather than allied with it.
@export var faction: Factions.Faction = Factions.Faction.GOBLINOID

@export var max_health: int = 0
@export var move_speed: float = 0.0
@export var damage: int = 0
@export var detection_range: float = 0.0
@export var sprite_texture: Texture2D
@export var attack_projectile: PackedScene

## The single spell this enemy casts (ADR-0023). When set it supersedes the legacy
## attack_projectile path: fire_at delivers it via the shared Projectile / ConeArea
## factories at the spell's baseline damage. Enemies never rotate spells.
@export var spell: SpellData


## True when this enemy attacks at range — it has a spell or the legacy projectile.
## Melee enemies have neither and chase/strafe instead.
func is_ranged() -> bool:
	return spell != null or attack_projectile != null


# Ranged-only fields (unused when attack_projectile is null).
@export var attack_range: float = 0.0
@export var preferred_distance: float = 0.0
@export var attack_cooldown: float = 0.0
@export var projectile_speed: float = 0.0
## Tint for this enemy's billboard projectile (parallels SpellData.color). Applied
## via Projectile.set_tint at spawn; ignored by projectiles without a sprite.
@export var projectile_color: Color = Color.WHITE

# Tactical AI tuning (ADR-0021). All default to 0 so an un-tuned enemy degrades
# gracefully — no orbiting, no fleeing — rather than misbehaving.

# Melee: once the player is within strafe_distance, the chaser orbits instead of
# beelining, at strafe_speed, flipping orbit direction every orbit_flip_interval
# seconds to dodge projectiles.
@export var strafe_distance: float = 0.0
@export var strafe_speed: float = 0.0
@export var orbit_flip_interval: float = 0.0

# Ranged: when shot, the caster flees at flee_speed until it has broken
# line-of-sight for flee_dwell_time seconds, then resumes attacking.
# flee_speed falls back to move_speed when left at 0.
@export var flee_speed: float = 0.0
@export var flee_dwell_time: float = 0.0

# Non-combat life (ADR-0024). All default to 0 so an un-tuned enemy simply idles
# and keeps watch — no patrolling — rather than misbehaving.
#
# patrol_axis_max_length doubles as the probe distance: at spawn the enemy casts
# rays this far to find the longest clear axis through its spawn point, then paces
# between those extremities. 0 disables patrolling entirely.
@export var patrol_axis_max_length: float = 0.0
# Seconds to pause at each extremity before pacing back.
@export var patrol_pause_time: float = 0.0
# Seconds to stand idle before setting out to patrol (when a route exists).
@export var idle_time: float = 0.0
# Seconds two friendly-faction members linger together when socializing. 0
# disables socializing for this enemy.
@export var socialize_time: float = 0.0
