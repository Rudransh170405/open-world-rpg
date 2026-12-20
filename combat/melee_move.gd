class_name MeleeMove
extends Resource
## One martial-arts move (Architecture §3.7): which clip plays, when it can hit, how far and how
## hard. Strings of moves live in a MeleeSet; the WeaponHolder runs the hit query from these.

enum Kind { PUNCH, KICK }

@export var id := &"jab"
@export var display_name := "Jab"
@export var kind: Kind = Kind.PUNCH
@export var anim := &"Jab"              ## clip in the "melee" animation library
@export var speed := 1.0                ## playback rate
@export var hit_start := 0.14           ## s after the move starts (already at `speed`)
@export var hit_end := 0.24
@export var recover := 0.42             ## s until the next move can start
@export var reach := 0.9                ## m from the pawn to the centre of the hit sphere
@export var radius := 0.45
@export var contact := 0.85             ## m: the step-in stops here, where the strike visibly lands
@export var height := 1.0               ## m above the pawn origin: centre of the hit sphere
@export var aim_head := false           ## prefer the head hurtbox when the sphere touches it
@export var damage_mult := 1.0          ## × the weapon's damage
@export var impulse_mult := 1.0
@export var hit_stop := 0.06            ## s of freeze on hit
@export var shake := 0.3                ## camera trauma on hit
@export var lunge := 0.5                ## move amount (0..1) while stepping into a locked target
@export var finisher := false           ## ends a string: bigger feel, string restarts after it
@export var full_body := false          ## always plays on the whole body (kicks, knees)
@export var throw := false              ## a clinch throw: the victim is thrown to the ground
@export var ranged := 0.0               ## m: a cast that strikes the locked target this far away (lightning)
@export var area := 0.0                 ## m: radius around the strike point that is hit too (lightning from the sky)
@export var projectile := &""           ## launched at the hit time instead: arrow or bomb (ranged = its range)
@export var projectile_speed := 40.0    ## m/s (a bomb: its flight is aimed to land on the target)
@export var element := &"fire"          ## a bomb's burst: fire or lightning; a melee move with lightning calls a sky strike where it lands
@export var power := &""                ## a supernatural power (Powers does its effect at the hit time)
@export var energy := 0.0               ## energy it costs (powers)
@export var gather_time := 0.0          ## s to charge fully while aiming (powers; else the weapon's)
@export var charge := 0.0               ## s (at speed): lightning comes down into the raised weapon here, before the smash
