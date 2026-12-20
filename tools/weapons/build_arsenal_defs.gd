extends SceneTree
## Writes the arsenal's moves, fighting styles and weapon defs from the owner's clips (avatar
## library): sword and shield, great sword and lightning magic (M3 arsenal step).
##   godot --headless --path . -s tools/weapons/build_arsenal_defs.gd
## Each move row: [id, clip, contact s in the clip (measured: the striking limb furthest out),
## speed, reach, radius, height, damage ×, impulse ×, hit stop, shake, finisher, ranged, area].
## The hit window opens 0.08 s before contact and closes 0.14 s after (at speed); the next move
## can start at 70 % of the clip.

const MOVES := "res://combat/moves/arsenal/"
const WEAPONS := "res://combat/weapons/"
const LIB := "res://actors/character/anims/avatar_anims.res"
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
	["sns_casting", "Sword And Shield Casting", 1.67, 1.5, 0.0, 0.5, 1.2, 2.6, 2.5, 0.12, 0.7, true, 22.0, 2.5],
	["sns_attack", "Sword And Shield Attack", 0.60, 1.2, 1.6, 0.7, 1.2, 2.0, 2.5, 0.1, 0.45, false, 0.0, 0.0],
]
const GREAT := [
	["gs_slash", "Great Sword Slash", 1.77, 1.7, 1.9, 0.8, 1.15, 2.6, 3.0, 0.1, 0.5, false, 0.0, 0.0],
	["gs_slash_2", "Great Sword Slash 1", 1.77, 1.9, 1.9, 0.8, 1.15, 2.6, 3.0, 0.1, 0.5, false, 0.0, 0.0],
	["gs_high_spin", "Great Sword High Spin Attack", 0.55, 1.2, 1.2, 1.5, 1.15, 3.2, 4.0, 0.14, 0.75, true, 0.0, 0.0],
	["gs_slide_attack", "Great Sword Slide Attack", 0.93, 1.25, 1.9, 0.8, 1.0, 3.0, 4.0, 0.12, 0.6, true, 0.0, 0.0],
]
const MAGIC := [
	["spell_cast", "Spell Cast", 0.57, 1.3, 0.0, 0.45, 1.3, 1.4, 1.5, 0.05, 0.3, false, 24.0, 0.0],
	["magic_attack_1h_02", "Standing 1H Magic Attack 02", 0.67, 1.4, 0.0, 0.45, 1.3, 1.5, 1.5, 0.05, 0.3, false, 24.0, 0.0],
	["magic_attack_1h_03", "Standing 1H Magic Attack 03", 0.90, 1.4, 0.0, 0.45, 1.3, 1.6, 1.5, 0.05, 0.3, false, 24.0, 0.0],
	["magic_attack_2h_05", "Standing 2H Magic Attack 05", 0.87, 1.3, 0.0, 0.5, 1.3, 2.6, 3.0, 0.1, 0.6, true, 26.0, 1.5],
	["magic_attack_2h_01", "Standing 2H Magic Attack 01", 1.33, 1.4, 0.0, 0.5, 1.3, 2.8, 3.0, 0.1, 0.6, true, 26.0, 1.5],
	["magic_attack_2h_02", "Standing 2H Magic Attack 02", 1.53, 1.5, 0.0, 0.5, 1.3, 2.8, 3.0, 0.1, 0.6, true, 26.0, 1.5],
	["magic_attack_2h_04", "Standing 2H Magic Attack 04", 1.33, 1.4, 0.0, 0.5, 1.3, 2.8, 3.0, 0.1, 0.6, true, 26.0, 1.5],
	["cast_spell_1h", "Standing 1H Cast Spell 01", 1.87, 1.6, 0.0, 0.5, 1.3, 2.0, 2.0, 0.07, 0.4, false, 24.0, 0.0],
	["cast_spell_2h", "Standing 2H Cast Spell 01", 1.97, 1.6, 0.0, 0.5, 1.3, 2.2, 2.0, 0.08, 0.45, false, 24.0, 0.0],
	["magic_area_2h", "Standing 2H Magic Area Attack 01", 1.73, 1.4, 0.0, 0.5, 1.0, 3.4, 5.0, 0.15, 0.9, true, 20.0, 4.5],
	["magic_attack_2h_03", "Standing 2H Magic Attack 03", 3.10, 1.8, 0.0, 0.5, 1.3, 3.6, 5.0, 0.15, 0.9, true, 26.0, 3.5],
	["sns_casting_2", "Sword And Shield Casting 2", 0.27, 1.0, 0.0, 0.45, 1.3, 1.6, 1.5, 0.06, 0.35, false, 24.0, 0.0],
]

var lib: AnimationLibrary
var made := {}

func _move(row: Array, kind: MeleeMove.Kind) -> MeleeMove:
	if made.has(row[0]):
		return made[row[0]]
	assert(lib.has_animation(row[1]), "missing clip %s" % row[1])
	var a := lib.get_animation(row[1])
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
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(MOVES))
	var sns := _style(MOVES + "sword_shield_style.tres", SWORD,
			["sns_slash_5", "sns_attack_4", "sns_slash_3", "sns_slash_3"], ["sns_attack_1", "sns_slash_2", "dual_weapon_combo"],
			["sns_kick", "sns_attack_3"], ["stabbing", "torch_melee_attack", "sns_slash", "sns_casting"],
			["sns_attack"], 14.0, 3.5)
	var gs := _style(MOVES + "great_sword_style.tres", GREAT,
			["gs_slash", "gs_slash_2", "gs_slash_2"], ["gs_high_spin"], ["gs_slide_attack"], ["gs_high_spin"],
			["gs_slide_attack"], 18.0, 3.8)
	var mg := _style(MOVES + "lightning_style.tres", MAGIC,
			["spell_cast", "magic_attack_1h_02", "magic_attack_1h_03", "magic_attack_1h_03"],
			["magic_attack_2h_05", "magic_attack_2h_01", "magic_attack_2h_02", "magic_attack_2h_04"],
			["cast_spell_1h", "cast_spell_2h"], ["magic_area_2h", "magic_attack_2h_03"],
			["sns_casting_2"], 12.0, 24.0)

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

	w = _weapon("lightning", "lightning", "Lightning", mg)
	w.real_size = false
	w.max_range = 26.0
	w.magic = true
	w.block_factor = 0.3
	w.draw_clip = &"Sword And Shield Power Up"
	w.draw_speed = 1.6
	w.swing_sound = _sfx("magic_charge")
	w.hit_sound = _sfx("thunder_strike")
	w.draw_sound = _sfx("magic_charge")
	ResourceSaver.save(w, WEAPONS + "lightning.tres")
	print("arsenal: %d moves" % made.size())
	quit()
