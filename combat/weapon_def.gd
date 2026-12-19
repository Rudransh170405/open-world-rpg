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

@export_group("Melee")
@export var melee_reach := 1.1          ## m in front of the chest
@export var melee_radius := 0.45
@export var melee_hit_start := 0.26     ## s after the swing starts (Punch at 1.35×: fist out 0.26-0.40)
@export var melee_hit_end := 0.40
@export var melee_lock_range := 3.0     ## m: a swing turns to and steps toward the nearest target in front
@export var melee_lock_angle_deg := 70.0
@export var melee_lunge_speed := 0.5    ## move amount (0..1) while stepping into a locked target
@export var combo_window := 0.5         ## s after a swing in which the next press continues the combo
@export var combo_length := 3           ## the last hit of a combo is the finisher (hook)
@export var finisher_damage_mult := 1.8
@export var finisher_impulse_mult := 3.0
@export var finisher_interval := 0.75   ## s, the hook's swing (SwordSlash at 1.35×: 0.77 s)
@export var finisher_hit_start := 0.15
@export var finisher_hit_end := 0.31

@export_group("Presentation")
@export var model: PackedScene
@export var model_length := 0.22        ## m, the model is scaled to this length
## Where the hand holds the model, as a fraction of its length from the back (0 = model origin).
@export var grip_from_back := 0.0
@export var two_handed := false
@export var loudness := 80.0            ## m: how far NPCs hear a shot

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
