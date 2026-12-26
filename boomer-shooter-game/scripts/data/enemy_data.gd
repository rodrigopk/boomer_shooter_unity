class_name EnemyData
extends Resource

@export var display_name: String = ""

## Faction allegiance (ADR-0024). Drives who this enemy fights, assists, ignores,
## or socializes with. Defaults to GOBLINOID so an un-tagged enemy is at least
## hostile to the player rather than allied with it.
@export var faction: Factions.Faction = Factions.Faction.GOBLINOID

@export var max_health: int = 0
@export_range(0.0, 1.0, 0.01) var small_potion_chance: float = 0.0
@export var move_speed: float = 0.0
@export var damage: int = 0
@export var detection_range: float = 0.0
@export var sprite_texture: Texture2D
## Optional equal-duration "walk" frames. Playback speed is authored for move_speed.
@export var walk_frames: SpriteFrames
## Optional melee "windup" and "attack" animations. The lunge starts on attack frame one.
@export var melee_attack_frames: SpriteFrames
## Ranged attacks with a "windup" clip release on "attack" frame zero.
## Without a windup, frame zero aims and frame one releases.
@export var ranged_attack_frames: SpriteFrames
@export var attack_projectile: PackedScene

## The single spell this enemy casts (ADR-0023). When set it supersedes the
## attack_projectile path: fire_at delivers it via the shared Projectile / ConeArea
## factories at the spell's baseline damage. Enemies never rotate spells.
@export var spell: SpellData


## True when this enemy attacks at range — it has a spell or the physical projectile.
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
## How much a caster leads a moving target, 0..1: 0 fires at where the target is,
## 1 fires at where it will be when the projectile arrives (perfect lead).
@export var aim_lead: float = 0.0

# Tactical AI tuning (ADR-0021). All default to 0 so an un-tuned enemy degrades
# gracefully — no orbiting, no fleeing — rather than misbehaving.

# Melee: once the player is within strafe_distance, the chaser orbits instead of
# beelining, at strafe_speed, flipping orbit direction every orbit_flip_interval
# seconds to dodge projectiles.
@export var strafe_distance: float = 0.0
@export var strafe_speed: float = 0.0
@export var orbit_flip_interval: float = 0.0

# Melee attack cycle (plans/enemy-combat-ai-and-telemetry.md). After orbiting for a
# random orbit_time_min..max seconds the chaser commits to an attack: it holds still for
# attack_windup (the readable "tell"), lunges at lunge_speed for up to lunge_max_time,
# strikes once if the target is within melee_range, then recovers for
# attack_recover_time. lunge_speed 0 disables the attack (orbit forever, old behaviour).
@export var orbit_time_min: float = 0.0
@export var orbit_time_max: float = 0.0
@export var attack_windup: float = 0.0
@export var lunge_speed: float = 0.0
@export var lunge_max_time: float = 0.0
@export var melee_range: float = 0.0
@export var attack_recover_time: float = 0.0
# Seconds between melee hits (lunge strikes and body contact). 0 falls back to 1.0.
@export var melee_cooldown: float = 0.0
# At most this many enemies may be in their attack (wind-up/lunge) on the same target
# at once; the rest keep circling until a slot frees up. Stops a group from all
# lunging in the same instant. 0 = unlimited.
@export var max_simultaneous_attackers: int = 0

# Ranged: when shot, the caster flees at flee_speed until it has broken
# line-of-sight for flee_dwell_time seconds, then resumes attacking.
# flee_speed falls back to move_speed when left at 0.
@export var flee_speed: float = 0.0
@export var flee_dwell_time: float = 0.0

# Flee gating (plans/enemy-combat-ai-and-telemetry.md). A caster only flees when its
# HP fraction is at or below flee_health_fraction, or it took flee_hit_count hits within
# flee_hit_window seconds — and at most once per flee_cooldown seconds. Each flee lasts
# at most flee_max_time. With all of these at 0 it flees on every hit (old behaviour).
# While in its distance band it side-steps at strafe_speed, flipping every
# orbit_flip_interval (the melee strafe fields, reused).
@export var flee_health_fraction: float = 0.0
@export var flee_hit_count: int = 0
@export var flee_hit_window: float = 0.0
@export var flee_cooldown: float = 0.0
@export var flee_max_time: float = 0.0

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


## randf() includes both endpoints, so a guaranteed drop must also accept 1.0.
func drops_small_potion(roll: float) -> bool:
	return small_potion_chance >= 1.0 or roll < small_potion_chance
