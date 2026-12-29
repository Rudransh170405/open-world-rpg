class_name Daylight
extends Node
## The light over the city: day, dusk, night, or the sick violet of an open crack. It glides from
## one to the other. (The full day and night cycle is M6; this is what the story and the nights
## at home need.) When it is dark the city lights itself: windows, street lamps (the global shader
## value "lamps", 0..1) and a few real lights at the lamps nearest to him. Dark must stay readable:
## faces and the way ahead are seen in every mood.

const MOODS := {
	"day": {sun = Color(1.0, 0.98, 0.94), energy = 1.25, tilt = -50.0, sky = 1.0, ambient = 1.0, tint = Color(0.6, 0.66, 0.75), own = 0.0, fog = Color(0.62, 0.68, 0.75), density = 0.00045, top = Color(0.14, 0.30, 0.58), low = Color(0.64, 0.76, 0.87), lit = Color(1.0, 0.98, 0.95), shade = Color(0.56, 0.62, 0.70), cover = 0.47, stars = 0.0, lamps = 0.0},
	"dusk": {sun = Color(1.0, 0.74, 0.54), energy = 1.15, tilt = -20.0, sky = 1.0, ambient = 1.0, tint = Color(0.68, 0.56, 0.6), own = 0.6, fog = Color(0.66, 0.48, 0.42), density = 0.0009, top = Color(0.20, 0.24, 0.46), low = Color(0.98, 0.62, 0.40), lit = Color(1.0, 0.70, 0.48), shade = Color(0.45, 0.34, 0.44), cover = 0.52, stars = 0.05, lamps = 0.35},
	"night": {sun = Color(0.68, 0.76, 1.0), energy = 0.6, tilt = -42.0, sky = 1.0, ambient = 1.0, tint = Color(0.45, 0.49, 0.62), own = 0.8, fog = Color(0.12, 0.15, 0.26), density = 0.0011, top = Color(0.03, 0.05, 0.13), low = Color(0.12, 0.17, 0.32), lit = Color(0.25, 0.30, 0.44), shade = Color(0.07, 0.09, 0.17), cover = 0.42, stars = 1.0, lamps = 1.0},
	"crack": {sun = Color(0.95, 0.62, 0.9), energy = 0.85, tilt = -38.0, sky = 1.0, ambient = 1.0, tint = Color(0.6, 0.42, 0.68), own = 0.8, fog = Color(0.3, 0.15, 0.34), density = 0.004, top = Color(0.13, 0.05, 0.20), low = Color(0.50, 0.26, 0.52), lit = Color(0.66, 0.38, 0.62), shade = Color(0.17, 0.08, 0.22), cover = 0.60, stars = 0.4, lamps = 0.15},
	"other": {sun = Color(0.95, 0.62, 0.9), energy = 0.85, tilt = -38.0, sky = 1.0, ambient = 1.0, tint = Color(0.6, 0.42, 0.68), own = 0.8, fog = Color(0.3, 0.15, 0.34), density = 0.004, top = Color(0.13, 0.05, 0.20), low = Color(0.50, 0.26, 0.52), lit = Color(0.66, 0.38, 0.62), shade = Color(0.17, 0.08, 0.22), cover = 0.60, stars = 0.4, lamps = 0.15},   # the other side of a crack: the same light, and nobody about (Story)
}
const SKY := {top = "top", low = "horizon", lit = "cloud_lit", shade = "cloud_dark", cover = "cover", stars = "stars"}
const NEAR_LAMPS := 3
const LAMP_REACH := 34.0        ## m

static var lamps_now := 0.0      ## the global shader value, for scripts
static var dark := 0.3          ## how much a face in a talk needs a light of its own (TalkShot)

var sun: DirectionalLight3D
var env: Environment
var sky: ShaderMaterial
var _drift := 0.0
var mood := "day"
var player: Node3D
var lamps := 0.0: set = _set_lamps
var _tween: Tween
var _lights: Array[OmniLight3D] = []
var _look := 0.0

func setup(world: Node) -> void:
	sun = world.get_node_or_null("Environment/Sun") as DirectionalLight3D
	var we := world.get_node_or_null("Environment/WorldEnvironment") as WorldEnvironment
	if we != null and we.environment != null:
		we.environment = we.environment.duplicate()   # the scene's own stays as it is
		env = we.environment
		if env.sky != null and env.sky.sky_material is ShaderMaterial:
			env.sky = env.sky.duplicate()
			sky = env.sky.sky_material.duplicate()
			env.sky.sky_material = sky
			for k: String in SKY:
				sky.set_shader_parameter(SKY[k], MOODS.day[k])
	_set_lamps(0.0)
	dark = 0.3

func _exit_tree() -> void:
	_set_lamps(0.0)
	dark = 0.3

func _set_lamps(v: float) -> void:
	lamps = v
	lamps_now = v
	RenderingServer.global_shader_parameter_set(&"lamps", v)

func set_mood(m: String, secs := 4.0) -> void:
	if not MOODS.has(m) or m == mood:
		return
	mood = m
	dark = {"day": 0.3, "dusk": 0.35, "night": 1.0, "crack": 1.0, "other": 1.0}[m]
	if sun == null or env == null:
		return
	var d: Dictionary = MOODS[m]
	if _tween != null:
		_tween.kill()
	_tween = create_tween().set_parallel()
	var t := maxf(secs, 0.01)
	_tween.tween_property(sun, "light_color", d.sun, t)
	_tween.tween_property(sun, "light_energy", d.energy, t)
	_tween.tween_property(sun, "rotation:x", deg_to_rad(d.tilt), t)
	_tween.tween_property(env, "background_energy_multiplier", d.sky, t)
	_tween.tween_property(env, "ambient_light_energy", d.ambient, t)
	_tween.tween_property(env, "ambient_light_color", d.tint, t)
	_tween.tween_property(env, "ambient_light_sky_contribution", 1.0 - float(d.own), t)
	_tween.tween_property(env, "fog_light_color", d.fog, t)
	_tween.tween_property(env, "fog_density", d.density, t)
	_tween.tween_property(self, "lamps", d.lamps, t)
	if sky != null:
		for k: String in SKY:
			_tween.tween_property(sky, "shader_parameter/" + SKY[k], d[k], t)

## The lamps nearest to him really light what stands under them.
func _process(delta: float) -> void:
	_drift = fposmod(_drift + delta * 0.0006, 100.0)
	RenderingServer.global_shader_parameter_set(&"sky_drift", _drift)
	_look -= delta
	if _look > 0.0 or player == null or sun == null:
		return
	_look = 0.25
	var on := lamps > 0.3
	if on and _lights.is_empty():
		for i in NEAR_LAMPS:
			var l := OmniLight3D.new()
			l.light_color = Color(1.0, 0.82, 0.56)
			l.omni_range = 13.0
			l.light_specular = 0.2
			l.visible = false
			sun.get_parent().add_child(l)
			_lights.append(l)
	if _lights.is_empty():
		return
	var heads: Array = []
	if on:
		for c in get_tree().get_nodes_in_group(&"cells"):
			for h: Vector3 in (c as Cell).lamp_heads():
				if h.distance_to(player.global_position) < LAMP_REACH:
					heads.append(h)
		heads.sort_custom(func(a: Vector3, b: Vector3) -> bool: return a.distance_squared_to(player.global_position) < b.distance_squared_to(player.global_position))
	for i in _lights.size():
		_lights[i].visible = i < heads.size()
		if i < heads.size():
			_lights[i].global_position = heads[i] + Vector3.DOWN * 0.4
			_lights[i].light_energy = 2.4 * lamps * (1.0 - smoothstep(LAMP_REACH * 0.7, LAMP_REACH, (heads[i] as Vector3).distance_to(player.global_position)))
