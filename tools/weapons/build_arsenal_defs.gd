extends SceneTree
## Writes the arsenal's moves, fighting styles and weapon defs from the owner's clips (avatar
## library): sword and shield, great sword, katana, knife, the thunder (war) hammer, bow and
## bombs (M3 arsenal steps).
##   godot --headless --path . -s tools/weapons/build_arsenal_defs.gd
## Each move row: [id, clip, contact s in the clip (measured: the striking limb furthest out, or
## the release), speed, reach, radius, height, damage ×, impulse ×, hit stop, shake, finisher,
## ranged, area, (optional) projectile, projectile speed, element]. A melee move with element
## lightning also calls a strike from the sky at the hit point, hitting everyone within `area` m. Clips come from the avatar
## library, else the owner's take segments (mocap library).
## The hit window opens 0.08 s before contact and closes 0.14 s after (at speed); the next move
## can start at 70 % of the clip.

const MOVES := "res://combat/moves/arsenal/"
const WEAPONS := "res://combat/weapons/"
const LIB := "res://actors/character/anims/avatar_anims.res"
const MOCAP := "res://actors/character/anims/mocap_anims.res"
const SFX := "res://assets/audio/sfx/"

const SWORD := [
	["sns_slash_5", "Sword And Shield Slash 5", 0.60, 1.35, 1.35, 0.6, 1.25, 1.2, 1.0, 0.06, 0.25, false, 0.0, 0.0],
	["sns_attack_4", "Sword And Shield Attack 4", 0.50, 1.25, 1.35, 0.6, 1.25, 1.2, 1.0, 0.06, 0.25, false, 0.0, 0.0],
	["sns_slash_3", "Sword And Shield Slash 3", 0.80, 1.4, 1.4, 0.6, 1.2, 1.4, 1.2, 0.07, 0.3, false, 0.0, 0.0],
	["sns_attack_1", "Sword And Shield Attack 1", 1.10, 1.3, 1.6, 0.7, 1.2, 2.2, 2.0, 0.11, 0.55, true, 0.0, 0.0],
	["sns_slash_2", "Sword And Shield Slash 2", 1.23, 1.35, 1.6, 0.7, 1.2, 2.2, 2.0, 0.11, 0.55, true, 0.0, 0.0],
	["dual_weapon_combo", "Dual Weapon Combo", 0.73, 1.2, 1.6, 0.7, 1.2, 2.4, 2.0, 0.11, 0.55, true, 0.0, 0.0],
	["sns_kick", "Sword And Shield Kick", 0.45, 1.2, 1.2, 0.55, 1.0, 1.0, 2.5, 0.07, 0.3, false, 0.0, 0.0],
	["sns_attack_3", "Sword And Shield Attack 3", 0.80, 1.3, 1.5, 0.6, 1.15, 1.6, 1.2, 0.08, 0.35, false, 0.0, 0.0],
	["stabbing", "Stabbing", 0.50, 1.2, 1.5, 0.5, 1.2, 2.4, 1.6, 0.12, 0.5, true, 0.0, 0.0],
	["torch_melee_attack", "Standing Torch Melee Attack 04", 1.10, 1.4, 1.6, 0.7, 1.2, 2.4, 2.0, 0.11, 0.55, true, 0.0, 0.0],
	["sns_slash", "Sword And Shield Slash", 0.60, 1.3, 1.5, 0.7, 1.2, 2.2, 2.0, 0.1, 0.5, true, 0.0, 0.0],
	["sns_attack", "Sword And Shield Attack", 0.60, 1.2, 1.6, 0.7, 1.2, 2.0, 2.5, 0.1, 0.45, false, 0.0, 0.0],
]
const GREAT := [
	["gs_slash", "Great Sword Slash", 1.77, 1.7, 1.9, 0.8, 1.15, 2.6, 3.0, 0.1, 0.5, false, 0.0, 0.0],
	["gs_slash_2", "Great Sword Slash 1", 1.77, 1.9, 1.9, 0.8, 1.15, 2.6, 3.0, 0.1, 0.5, false, 0.0, 0.0],
	["gs_high_spin", "Great Sword High Spin Attack", 0.55, 1.2, 1.2, 1.5, 1.15, 3.2, 4.0, 0.14, 0.75, true, 0.0, 0.0],
	["gs_slide_attack", "Great Sword Slide Attack", 0.93, 1.25, 1.9, 0.8, 1.0, 3.0, 4.0, 0.12, 0.6, true, 0.0, 0.0],
]
const KATANA := [
	["katana_slash", "Sword And Shield Slash 5", 0.60, 1.6, 1.45, 0.6, 1.25, 1.5, 1.0, 0.06, 0.25, false, 0.0, 0.0],
	["katana_cut", "Sword And Shield Attack 4", 0.50, 1.5, 1.45, 0.6, 1.25, 1.5, 1.0, 0.06, 0.25, false, 0.0, 0.0],
	["katana_rising", "Sword And Shield Slash 3", 0.80, 1.6, 1.5, 0.6, 1.2, 1.7, 1.2, 0.07, 0.3, false, 0.0, 0.0],
	["samurai_slash", "Samurai_Slash", 0.73, 1.1, 1.7, 0.75, 1.2, 3.0, 2.5, 0.13, 0.6, true, 0.0, 0.0],
	["katana_combo", "Dual Weapon Combo", 0.73, 1.4, 1.6, 0.7, 1.2, 2.6, 2.0, 0.11, 0.55, true, 0.0, 0.0],
	["katana_thrust", "Stabbing", 0.50, 1.4, 1.6, 0.5, 1.2, 2.2, 1.6, 0.1, 0.45, false, 0.0, 0.0],
	["katana_spin", "Standing Torch Melee Attack 04", 1.10, 1.5, 1.6, 0.8, 1.2, 2.6, 2.0, 0.11, 0.55, true, 0.0, 0.0],
	["katana_dash", "Sword And Shield Attack", 0.60, 1.3, 1.7, 0.7, 1.2, 2.2, 2.5, 0.1, 0.45, false, 0.0, 0.0],
]
const KNIFE := [
	["knife_stab", "Knife_Stab", 0.53, 1.5, 0.9, 0.45, 1.3, 1.3, 0.8, 0.05, 0.22, false, 0.0, 0.0],
	["knife_stab_2", "Knife_Stab2", 0.33, 1.4, 0.9, 0.45, 1.35, 1.3, 0.8, 0.05, 0.22, false, 0.0, 0.0],
	["knife_stab_3", "Knife_Stab3", 0.43, 1.4, 0.9, 0.45, 1.3, 1.4, 0.8, 0.05, 0.25, false, 0.0, 0.0],
	["knife_twist", "Knife_Twist", 0.63, 1.3, 0.85, 0.45, 1.15, 2.6, 1.2, 0.12, 0.45, true, 0.0, 0.0],
	["knife_slash", "Knife_Slash", 0.53, 1.4, 0.95, 0.5, 1.2, 1.6, 1.0, 0.06, 0.3, false, 0.0, 0.0],
]
const HAMMER := [   # the thunder hammer: lightning lives on this weapon only (owner, 2026-12-20)
	["hammer_smash", "Great Sword Slash", 1.77, 1.45, 1.8, 0.9, 1.0, 3.2, 5.0, 0.14, 0.7, false, 0.0, 0.0],
	["hammer_smash_2", "Great Sword Slash 1", 1.77, 1.6, 1.8, 0.9, 1.0, 3.2, 5.0, 0.14, 0.7, false, 0.0, 0.0],
	["hammer_spin", "Great Sword High Spin Attack", 0.55, 1.0, 1.2, 1.6, 1.1, 3.8, 6.0, 0.16, 0.9, true, 0.0, 3.0, &"", 0.0, &"lightning"],
	["hammer_slam", "Great Sword Slide Attack", 0.93, 1.1, 1.9, 1.0, 0.8, 4.0, 7.0, 0.18, 1.0, false, 0.0, 3.5, &"", 0.0, &"lightning"],
	["hammer_call", "Standing 2H Magic Attack 05", 0.87, 1.3, 0.0, 0.5, 1.3, 2.8, 3.0, 0.1, 0.6, false, 26.0, 1.5],
	["hammer_storm", "Standing 2H Magic Area Attack 01", 1.73, 1.4, 0.0, 0.5, 1.0, 3.6, 5.0, 0.15, 0.9, true, 20.0, 4.5],
]
const BOW := [
	["bow_quick", "Bow_Rapid", 1.63, 1.6, 0.0, 0.3, 1.45, 2.0, 2.0, 0.04, 0.2, false, 40.0, 0.0, &"arrow", 55.0],
	["bow_shot", "Bow_Shot", 2.63, 2.0, 0.0, 0.3, 1.45, 3.2, 3.0, 0.08, 0.35, true, 50.0, 0.0, &"arrow", 70.0],
	["bow_power", "Bow_Shot2", 2.93, 1.8, 0.0, 0.3, 1.45, 4.0, 5.0, 0.1, 0.5, true, 55.0, 0.0, &"arrow", 80.0],
]
const BOMBS := [
	["fire_bomb", "Grenade_Throw", 1.17, 1.4, 0.0, 0.3, 1.5, 3.0, 6.0, 0.1, 0.8, false, 22.0, 3.5, &"bomb", 14.0, &"fire"],
	["fire_bomb_2", "Grenade_Throw2", 0.97, 1.4, 0.0, 0.3, 1.5, 3.0, 6.0, 0.1, 0.8, false, 22.0, 3.5, &"bomb", 14.0, &"fire"],
	["big_fire_bomb", "Grenade_Throw", 1.17, 1.3, 0.0, 0.3, 1.5, 3.6, 6.0, 0.12, 0.9, true, 22.0, 4.5, &"bomb", 14.0, &"fire"],
]
var lib: AnimationLibrary
var mocap: AnimationLibrary
var made := {}

func _move(row: Array, kind: MeleeMove.Kind) -> MeleeMove:
	if made.has(row[0]):
		return made[row[0]]
	var from: AnimationLibrary = lib if lib.has_animation(row[1]) else mocap
	assert(from.has_animation(row[1]), "missing clip %s" % row[1])
	var a := from.get_animation(row[1])
	var m := MeleeMove.new()
	m.id = StringName(row[0])
	m.display_name = String(row[1])
	m.kind = kind
	m.anim = StringName(row[1])
	m.speed = row[3]
	var t: float = row[2] / m.speed
	m.hit_start = maxf(t - 0.08, 0.02)
	m.hit_end = t + 0.14
	m.recover = maxf(a.length * 0.7 / m.speed, m.hit_end + 0.1)
	m.reach = row[4]
	m.radius = row[5]
	m.contact = maxf(row[4] * 0.75, 0.8) if row[12] <= 0.0 else 0.0
	m.height = row[6]
	m.damage_mult = row[7]
	m.impulse_mult = row[8]
	m.hit_stop = row[9]
	m.shake = row[10]
	m.finisher = row[11]
	m.ranged = row[12]
	m.area = row[13]
	m.lunge = 0.6 if row[12] <= 0.0 else 0.0
	if row.size() > 14:
		m.projectile = row[14]
		m.projectile_speed = row[15]
	if row.size() > 16:
		m.element = row[16]
	m.full_body = true
	ResourceSaver.save(m, MOVES + row[0] + ".tres")
	made[row[0]] = load(MOVES + row[0] + ".tres")
	return made[row[0]]

func _list(rows: Array, ids: Array, kind := MeleeMove.Kind.PUNCH) -> Array[MeleeMove]:
	var out: Array[MeleeMove] = []   # a punch list's last entry is replaced by the finishers
	for id: String in ids:
		for r: Array in rows:
			if r[0] == id:
				out.append(_move(r, kind))
	return out

func _style(path: String, rows: Array, punches: Array, punch_fin: Array, kicks: Array, kick_fin: Array,
		sprint: Array, dmg: float, lock: float) -> MeleeSet:
	var s := MeleeSet.new()
	s.punches = _list(rows, punches)
	s.punch_finishers = _list(rows, punch_fin)
	s.kicks = _list(rows, kicks, MeleeMove.Kind.KICK)
	s.kick_finishers = _list(rows, kick_fin, MeleeMove.Kind.KICK)
	s.sprint_punches = _list(rows, sprint)
	if not s.sprint_punches.is_empty():
		s.sprint_kick = s.sprint_punches[0]
	s.base_damage = dmg
	s.base_impulse = 4.0
	s.lock_range = lock
	s.clinch_range = 0.0   # no clinch with a weapon
	s.combo_window = 0.5
	ResourceSaver.save(s, path)
	return load(path)

func _sfx(n: String) -> AudioStream:
	return load(SFX + n + ".wav")

func _weapon(file: String, id: String, label: String, moves: MeleeSet) -> WeaponDef:
	var w := WeaponDef.new()
	w.id = StringName(id)
	w.display_name = label
	w.kind = WeaponDef.Kind.MELEE
	w.fire_interval = 0.3
	w.damage = moves.base_damage
	w.max_range = 3.0
	w.magazine = 0
	w.reserve_start = 0
	w.recoil_pitch_deg = 0.0
	w.recoil_yaw_deg = 0.0
	w.loudness = 0.0
	w.moves = moves
	w.real_size = true
	w.draw_sound = _sfx("sword_draw")
	w.resource_path = ""
	return w

func _init() -> void:
	lib = load(LIB)
	mocap = load(MOCAP)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(MOVES))
	var sns := _style(MOVES + "sword_shield_style.tres", SWORD,
			["sns_slash_5", "sns_attack_4", "sns_slash_3", "sns_slash_3"], ["sns_attack_1", "sns_slash_2", "dual_weapon_combo"],
			["sns_kick", "sns_attack_3"], ["stabbing", "torch_melee_attack", "sns_slash"],
			["sns_attack"], 14.0, 3.5)
	var gs := _style(MOVES + "great_sword_style.tres", GREAT,
			["gs_slash", "gs_slash_2", "gs_slash_2"], ["gs_high_spin"], ["gs_slide_attack"], ["gs_high_spin"],
			["gs_slide_attack"], 18.0, 3.8)

	var w := _weapon("sword_shield", "sword_shield", "Sword and Shield", sns)
	w.model = load("res://assets/weapons/arsenal/sword.tscn")
	w.offhand_model = load("res://assets/weapons/arsenal/shield.tscn")
	w.block_factor = 0.05
	w.guard_arms = &"Sword And Shield Block Idle"
	w.block_reactions = [&"Sword And Shield Block", &"Sword And Shield Block 2", &"Sword And Shield Impact"]
	w.deaths = [&"Sword And Shield Death", &"Sword And Shield Death 2"]
	w.draw_clip = &"Draw A Great Sword 2"
	w.swing_sound = _sfx("sword_swing")
	w.hit_sound = _sfx("sword_hit")
	w.block_sound = _sfx("shield_block")
	ResourceSaver.save(w, WEAPONS + "sword_shield.tres")

	w = _weapon("great_sword", "great_sword", "Great Sword", gs)
	w.model = load("res://assets/weapons/arsenal/great_sword.tscn")
	w.two_handed = true
	w.block_factor = 0.15
	w.guard_arms = &"Great Sword Blocking"
	w.block_reactions = [&"Great Sword Blocking"]
	w.deaths = [&"Two Handed Sword Death"]
	w.draw_clip = &"Draw A Great Sword 1"
	w.swing_sound = _sfx("heavy_swing")
	w.hit_sound = _sfx("sword_hit")
	w.block_sound = _sfx("sword_hit")
	ResourceSaver.save(w, WEAPONS + "great_sword.tres")

	var kt := _style(MOVES + "katana_style.tres", KATANA,
			["katana_slash", "katana_cut", "katana_rising", "katana_rising"], ["samurai_slash", "katana_combo"],
			["katana_thrust"], ["katana_spin", "samurai_slash"], ["katana_dash"], 15.0, 3.5)
	var kn := _style(MOVES + "knife_style.tres", KNIFE,
			["knife_stab", "knife_stab_2", "knife_stab_3", "knife_stab_3"], ["knife_twist"],
			["knife_slash"], ["knife_twist"], ["knife_stab"], 13.0, 2.5)
	var hm := _style(MOVES + "hammer_style.tres", HAMMER,
			["hammer_smash", "hammer_smash_2", "hammer_smash_2"], ["hammer_spin"], ["hammer_slam", "hammer_call"],
			["hammer_storm"], ["hammer_slam"], 20.0, 3.8)
	var bw := _style(MOVES + "bow_style.tres", BOW, ["bow_quick", "bow_quick", "bow_quick"], ["bow_shot"],
			["bow_power"], ["bow_power"], ["bow_quick"], 12.0, 45.0)
	var bb := _style(MOVES + "bomb_style.tres", BOMBS, ["fire_bomb", "fire_bomb_2"], [], ["big_fire_bomb"], ["big_fire_bomb"],
			["fire_bomb"], 12.0, 22.0)

	w = _weapon("katana", "katana", "Katana", kt)
	w.model = load("res://assets/weapons/arsenal/katana.tscn")
	w.block_factor = 0.15
	w.guard_arms = &"Great Sword Blocking"
	w.block_reactions = [&"Great Sword Blocking"]
	w.deaths = [&"Two Handed Sword Death"]
	w.draw_clip = &"Samurai_Draw"
	w.draw_speed = 2.2
	w.swing_sound = _sfx("blade_swing")
	w.hit_sound = _sfx("sword_hit")
	w.block_sound = _sfx("sword_hit")
	ResourceSaver.save(w, WEAPONS + "katana.tres")

	w = _weapon("knife", "knife", "Knife", kn)
	w.model = load("res://assets/weapons/arsenal/knife.tscn")
	w.block_factor = 0.25
	w.swing_sound = _sfx("blade_swing")
	w.hit_sound = _sfx("sword_hit")
	ResourceSaver.save(w, WEAPONS + "knife.tres")

	w = _weapon("hammer", "hammer", "War Hammer", hm)
	w.model = load("res://assets/weapons/arsenal/hammer.tscn")
	w.two_handed = true
	w.block_factor = 0.15
	w.guard_arms = &"Great Sword Blocking"
	w.block_reactions = [&"Great Sword Blocking"]
	w.deaths = [&"Two Handed Sword Death"]
	w.draw_clip = &"Draw A Great Sword 1"
	w.swing_sound = _sfx("heavy_swing")
	w.hit_sound = _sfx("hammer_hit")
	w.block_sound = _sfx("hammer_hit")
	w.magic = true   # glows; its spin and slam call lightning down, its heavy casts throw it
	w.max_range = 26.0
	ResourceSaver.save(w, WEAPONS + "hammer.tres")

	w = _weapon("bow", "bow", "Bow", bw)
	w.real_size = false
	w.offhand_model = load("res://assets/weapons/arsenal/bow.tscn")
	w.offhand_bone = "LeftHand"
	w.offhand_rotation_deg = Vector3.ZERO   # limbs across the fist (the hand bone's X), string toward the wrist
	w.offhand_offset = Vector3(0, 0.08, 0.03)
	w.projectile_model = load("res://assets/weapons/arsenal/arrow.tscn")
	w.launch_bone = "LeftHand"
	w.max_range = 55.0
	w.block_factor = 0.3
	w.draw_sound = null
	w.hit_sound = _sfx("arrow_hit")
	ResourceSaver.save(w, WEAPONS + "bow.tres")

	w = _weapon("bombs", "bombs", "Bombs", bb)
	w.real_size = false
	w.offhand_model = load("res://assets/weapons/arsenal/bomb.tscn")
	w.offhand_bone = "LeftHand"
	w.offhand_rotation_deg = Vector3.ZERO
	w.offhand_offset = Vector3(0, 0.09, 0.04)
	w.projectile_model = load("res://assets/weapons/arsenal/bomb.tscn")
	w.launch_bone = "LeftHand"
	w.max_range = 22.0
	w.block_factor = 0.3
	w.draw_sound = null
	w.hit_sound = _sfx("explosion")
	ResourceSaver.save(w, WEAPONS + "bombs.tres")
	print("arsenal: %d moves" % made.size())
	quit()
