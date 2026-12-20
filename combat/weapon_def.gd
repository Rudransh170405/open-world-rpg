class_name WeaponDef
extends Resource
## One weapon's tuning, as data (Architecture §3.7, `fps-shooter` skill). Shared by every holder;
## per-holder state (ammo, cooldowns) lives in WeaponHolder.

enum Kind { MELEE, HITSCAN }

@export var id := &"pistol"
@export var display_name := "Pistol"
@export var kind: Kind = Kind.HITSCAN
@export var automatic := false          ## hold to keep firing
@export var fire_interval := 0.25       ## s between shots (or punches)

@export_group("Damage")
@export var damage := 25.0              ## torso damage at close range
@export var falloff_start := 20.0       ## m: full damage up to here
@export var falloff_end := 60.0         ## m: min damage from here
@export var min_damage_fraction := 0.5
@export var max_range := 150.0
@export var impulse := 4.0              ## N·s pushed into what is hit

@export_group("Accuracy")
@export var hip_spread_deg := 2.5       ## cone half-angle when not aiming
@export var aim_spread_deg := 0.6
@export var bloom_per_shot_deg := 0.4   ## spread added per shot, decays
@export var bloom_max_deg := 3.0
@export var bloom_decay_deg := 6.0      ## per second
@export var recoil_pitch_deg := 1.2     ## camera kick per shot
@export var recoil_yaw_deg := 0.3       ## random ± sideways kick

@export_group("Ammo")
@export var magazine := 12
@export var reserve_start := 48
@export var reload_time := 1.4

@export_group("Presentation")
@export var model: PackedScene
@export var model_length := 0.22        ## m, the model is scaled to this length
## Where the hand holds the model, as a fraction of its length from the back (0 = model origin).
@export var grip_from_back := 0.0
@export var two_handed := false
@export var loudness := 80.0            ## m: how far NPCs hear a shot
## Blades: the model is real size (no length scaling) and sits in the hand bone at this
## rotation (degrees, bone space) and offset (m). Used when hand_rotation_deg is set.
@export var real_size := false
@export var hand_rotation_deg := Vector3.ZERO
@export var hand_offset := Vector3(0, 0.08, 0.03)
@export var offhand_model: PackedScene   ## a shield on the left forearm
@export var offhand_bone := "LeftForeArm"
@export var offhand_rotation_deg := Vector3(0, 180, 0)
@export var offhand_offset := Vector3(0, 0.15, -0.07)

@export_group("Arsenal")
## The fighting style with this weapon in hand (punch = attack, kick = heavy); null = the pawn's.
@export var moves: MeleeSet
@export var block_factor := 0.2         ## damage let through by the guard from the front
@export var guard_arms := &"Standing Block Idle"     ## upper-body block pose
@export var block_reactions: Array[StringName] = []  ## played when a hit is blocked
@export var deaths: Array[StringName] = []           ## death clips with this weapon (empty: default)
@export var draw_clip := &""            ## played when it is equipped
@export var draw_speed := 1.4
@export var magic := false              ## its moves cast lightning (MeleeMove.ranged / area)
@export var glow := Color(0.45, 0.7, 1.0)   ## hand glow while carried (magic)
@export var projectile_model: PackedScene   ## what its projectile moves launch (arrow, bomb)
@export var launch_bone := "RightHand"     ## the hand projectiles leave from
@export_group("Aim and fire")
## Hold aim (R / LT): the over-shoulder camera and crosshair; attack then fires this at the
## crosshair (owner: every ranged and supernatural attack is aimed). Null: the weapon can't aim.
@export var aim_move: MeleeMove
@export var aim_pose := &""            ## upper-body clip played while aiming (gathering, drawing)
@export var aim_pose_time := 0.0       ## s into aim_pose where it holds
@export var aim_pose_rate := 1.5       ## how fast the pose plays up to its hold
@export var gather_time := 0.0         ## s of aiming to a full charge (0: no charge, e.g. the bow)
@export_group("Sound")
@export var swing_sound: AudioStream    ## each move
@export var hit_sound: AudioStream      ## a hit lands
@export var block_sound: AudioStream    ## a hit is blocked with it
@export var draw_sound: AudioStream

func is_melee() -> bool:
	return kind == Kind.MELEE

func uses_ammo() -> bool:
	return kind != Kind.MELEE

## Damage at a distance before body-part multiplier and armour: full up to falloff_start, then a
## linear drop to min_damage_fraction at falloff_end, and nothing past max_range.
func damage_at(distance: float) -> float:
	if distance > max_range:
		return 0.0
	if distance <= falloff_start or falloff_end <= falloff_start:
		return damage
	var t := clampf((distance - falloff_start) / (falloff_end - falloff_start), 0.0, 1.0)
	return damage * lerpf(1.0, min_damage_fraction, t)
