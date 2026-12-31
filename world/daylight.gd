class_name Daylight
extends Node
## The light over the city. By itself it follows the clock (`hour`, a day lasts 48 minutes): the sun
## goes from east to west, the moon after it. The story can hold a mood instead (day, dusk, night, or
## the sick violet of an open crack) and lets go of it again (`release`); it always glides. What the
## Weather does lies over both. When it is dark the city lights itself: windows, street lamps (the
## global shader value "lamps", 0..1) and a few real lights at the lamps nearest to him; wet streets
## mirror them (global "glints_a".."glints_c", see wet.gdshaderinc). Dark must stay readable: faces
## and the way ahead are seen in every mood.

signal new_day

const MOODS := {
	"day": {sun = Color(1.0, 0.98, 0.94), energy = 1.25, tilt = -50.0, sky = 1.0, ambient = 1.0, tint = Color(0.6, 0.66, 0.75), own = 0.0, fog = Color(0.62, 0.68, 0.75), density = 0.00045, top = Color(0.14, 0.30, 0.58), low = Color(0.64, 0.76, 0.87), lit = Color(1.0, 0.98, 0.95), shade = Color(0.56, 0.62, 0.70), cover = 0.47, stars = 0.0, lamps = 0.0},
	"dusk": {sun = Color(1.0, 0.74, 0.54), energy = 1.15, tilt = -20.0, sky = 1.0, ambient = 1.0, tint = Color(0.68, 0.56, 0.6), own = 0.6, fog = Color(0.66, 0.48, 0.42), density = 0.0009, top = Color(0.20, 0.24, 0.46), low = Color(0.98, 0.62, 0.40), lit = Color(1.0, 0.70, 0.48), shade = Color(0.45, 0.34, 0.44), cover = 0.52, stars = 0.05, lamps = 0.35},
	"night": {sun = Color(0.68, 0.76, 1.0), energy = 0.6, tilt = -42.0, sky = 1.0, ambient = 1.0, tint = Color(0.45, 0.49, 0.62), own = 0.8, fog = Color(0.12, 0.15, 0.26), density = 0.0011, top = Color(0.03, 0.05, 0.13), low = Color(0.12, 0.17, 0.32), lit = Color(0.25, 0.30, 0.44), shade = Color(0.07, 0.09, 0.17), cover = 0.42, stars = 1.0, lamps = 1.0},
	"crack": {sun = Color(0.95, 0.62, 0.9), energy = 0.85, tilt = -38.0, sky = 1.0, ambient = 1.0, tint = Color(0.6, 0.42, 0.68), own = 0.8, fog = Color(0.3, 0.15, 0.34), density = 0.004, top = Color(0.13, 0.05, 0.20), low = Color(0.50, 0.26, 0.52), lit = Color(0.66, 0.38, 0.62), shade = Color(0.17, 0.08, 0.22), cover = 0.60, stars = 0.4, lamps = 0.15},
	"other": {sun = Color(0.95, 0.62, 0.9), energy = 0.85, tilt = -38.0, sky = 1.0, ambient = 1.0, tint = Color(0.6, 0.42, 0.68), own = 0.8, fog = Color(0.3, 0.15, 0.34), density = 0.004, top = Color(0.13, 0.05, 0.20), low = Color(0.50, 0.26, 0.52), lit = Color(0.66, 0.38, 0.62), shade = Color(0.17, 0.08, 0.22), cover = 0.60, stars = 0.4, lamps = 0.15},   # the other side of a crack: the same light, and nobody about (Story)
}
const SKY := {top = "top", low = "horizon", lit = "cloud_lit", shade = "cloud_dark", cover = "cover", stars = "stars"}
## The clock's own light in the morning, and which light belongs to which hour (between them it glides).
const DAWN := {sun = Color(1.0, 0.80, 0.64), energy = 1.0, sky = 1.0, ambient = 1.0, tint = Color(0.62, 0.58, 0.66), own = 0.5, fog = Color(0.66, 0.58, 0.58), density = 0.0013, top = Color(0.20, 0.30, 0.54), low = Color(0.94, 0.70, 0.56), lit = Color(1.0, 0.80, 0.66), shade = Color(0.46, 0.42, 0.52), cover = 0.48, stars = 0.05, lamps = 0.3}
const HOURS := [[0.0, "night"], [4.8, "night"], [5.9, "dawn"], [7.6, "day"], [17.4, "day"], [19.3, "dusk"], [20.9, "night"], [24.0, "night"]]
const HOUR := 120.0             ## s one hour of the city lasts
const SUNRISE := 5.7
const SUNSET := 20.1
const STEP := 2.0               ## s between two looks at the clock: each makes the sky's light new
const YAW := 30.0               ## where the sun stands while a mood is held
const NEAR_LAMPS := 3
const LAMP_REACH := 34.0        ## m
const GLINT_REACH := 75.0       ## m, lamps and cars this near are mirrored in a wet street

static var lamps_now := 0.0      ## the global shader value, for scripts
static var dark := 0.3          ## how much a face in a talk needs a light of its own (TalkShot)

var sun: DirectionalLight3D
var env: Environment
var sky: ShaderMaterial
var weather: Weather
var hour := 10.0
var running := false            ## the clock goes (Story)
var held := false               ## a mood is held: the clock stands still
var mood := "day"
var player: Node3D
var lamps := 0.0: set = _set_lamps
var flash := 0.0                ## lightning
var _drift := 0.0
var _from := {}
var _now := {}
var _mix := 1.0
var _secs := 1.0
var _step := 0.0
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
	_show(goal())

func _exit_tree() -> void:
	_set_lamps(0.0)
	dark = 0.3
	for g: StringName in [&"glints_a", &"glints_b", &"glints_c"]:
		RenderingServer.global_shader_parameter_set(g, _packed([], 0))

func _set_lamps(v: float) -> void:
	lamps = v
	lamps_now = v
	RenderingServer.global_shader_parameter_set(&"lamps", v)

# --- who decides ----------------------------------------------------------------------------------

## Holds a mood. The clock goes on to an hour that fits it, so nothing jumps when it is let go.
## "morning" isn't a mood but an hour: the clock is put there and goes on.
func set_mood(m: String, secs := 4.0) -> void:
	if m == "morning":
		go_to(7.5, secs)
		return
	if not MOODS.has(m) or held and m == mood:
		return
	held = true
	mood = m
	match m:
		"day":
			if hour < 7.0 or hour > 17.5:
				hour = 10.0
		"dusk":
			if hour < 18.5 or hour > 20.2:
				hour = 19.3
		"night":
			if hour > 4.5 and hour < 21.0:
				hour = 22.0
	_glide(secs)

## The clock has it again.
func release(secs := 6.0) -> void:
	if held:
		held = false
		mood = mood_at(hour)
		_glide(secs)

func go_to(h: float, secs := 4.0) -> void:
	hour = fposmod(h, 24.0)
	held = false
	mood = mood_at(hour)
	_glide(secs)

## Time goes by faster (he sits and looks at the city).
func hurry(secs: float) -> void:
	if held or not running:
		return
	hour += secs / HOUR
	_step = minf(_step, 0.1)

static func mood_at(h: float) -> String:
	return "day" if h >= 6.5 and h < 18.6 else ("dusk" if h >= 5.3 and h < 20.4 else "night")

func clock() -> String:
	var m := int(hour * 60.0)
	return "%d:%02d" % [m / 60, m % 60 / 10 * 10]

# --- the light of an hour -------------------------------------------------------------------------

static func _mood(k: String) -> Dictionary:
	return DAWN if k == "dawn" else MOODS[k]

static func between(a: Dictionary, b: Dictionary, t: float) -> Dictionary:
	var out := {}
	for k: String in a:
		out[k] = lerp(a[k], b[k], t)
	return out

## How the city looks at hour h, without weather.
static func at_hour(h: float) -> Dictionary:
	var i := 0
	while i < HOURS.size() - 2 and h >= HOURS[i + 1][0]:
		i += 1
	var a: Dictionary = _mood(HOURS[i][1]).duplicate()
	var b: Dictionary = _mood(HOURS[i + 1][1]).duplicate()
	a.erase("tilt")
	b.erase("tilt")
	var d := between(a, b, smoothstep(0.0, 1.0, inverse_lerp(HOURS[i][0], HOURS[i + 1][0], h)))
	# east, south, west; the moon goes the same way
	var by_day := h > SUNRISE and h < SUNSET
	var t := inverse_lerp(SUNRISE, SUNSET, h) if by_day else fposmod(h - SUNSET, 24.0) / (24.0 - SUNSET + SUNRISE)
	var up := sin(t * PI)
	d.tilt = -maxf(5.0, up * (58.0 if by_day else 46.0))
	d.yaw = lerpf(82.0, -82.0, t)
	d.sun = MOODS.night.sun if not by_day else d.sun
	d.energy = (d.energy if by_day else MOODS.night.energy) * smoothstep(0.0, 0.16, up)   # nothing at all when they change places
	return d

## What it should look like now.
func goal() -> Dictionary:
	var d: Dictionary
	if held:
		d = MOODS[mood].duplicate()
		d.yaw = YAW
	else:
		d = at_hour(hour)
	d.dark = 1.0 if held and mood in ["crack", "other"] else lerpf(0.3, 1.0, smoothstep(0.1, 0.9, d.lamps))
	if weather != null and not (held and mood in ["crack", "other"]):
		weather.colour(d)
	return d

func _glide(secs: float) -> void:
	_from = _now.duplicate()
	_secs = maxf(secs, 0.01)
	_mix = 0.0 if not _from.is_empty() else 1.0
	_step = 0.0

func _show(d: Dictionary) -> void:
	_now = d
	dark = d.dark
	lamps = d.lamps
	if sun == null or env == null:
		return
	sun.light_color = d.sun
	sun.light_energy = d.energy
	sun.visible = d.energy > 0.004
	sun.rotation = Vector3(deg_to_rad(d.tilt), deg_to_rad(d.yaw), 0.0)
	env.ambient_light_color = d.tint
	env.ambient_light_sky_contribution = 1.0 - float(d.own)
	env.fog_light_color = d.fog
	env.fog_density = d.density
	_flashed()
	if sky != null:
		for k: String in SKY:
			sky.set_shader_parameter(SKY[k], d[k])

func _flashed() -> void:
	env.background_energy_multiplier = _now.sky + flash * 1.6
	env.ambient_light_energy = _now.ambient + flash * 1.2

func _process(delta: float) -> void:
	_drift = fposmod(_drift + delta * 0.0006 * (1.0 + (2.5 * weather.now.wind if weather != null else 0.0)), 100.0)
	RenderingServer.global_shader_parameter_set(&"sky_drift", _drift)
	if running and not held:
		hour += delta / HOUR
		if hour >= 24.0:
			hour -= 24.0
			new_day.emit()
		mood = mood_at(hour)
	_step -= delta
	if _mix < 1.0:
		_mix = minf(1.0, _mix + delta / _secs)
		var to := goal()
		_show(between(_from, to, smoothstep(0.0, 1.0, _mix)) if _mix < 1.0 else to)
	elif _step <= 0.0 and (running or weather != null):
		_step = STEP if weather == null or not weather.turning() else 0.5
		var to := goal()
		if to != _now:
			_show(to)
	if flash > 0.0 and env != null:
		flash = maxf(0.0, flash - delta * 4.0)
		_flashed()
	_lamps_near(delta)
	_mirror()

# --- lamps ----------------------------------------------------------------------------------------

var _heads: Array = []           ## lamp heads near him, the nearest first
var _cars: Array = []

## The lamps nearest to him really light what stands under them.
func _lamps_near(delta: float) -> void:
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
	var here := player.global_position
	_heads.clear()
	_cars.clear()
	var near := func(a: Vector3, b: Vector3) -> bool: return a.distance_squared_to(here) < b.distance_squared_to(here)
	if on:
		var reach := GLINT_REACH if Weather.wet_now > 0.03 else LAMP_REACH
		for c in get_tree().get_nodes_in_group(&"cells"):
			for h: Vector3 in (c as Cell).lamp_heads():
				if h.distance_to(here) < reach:
					_heads.append(h)
		_heads.sort_custom(near)
		if Weather.wet_now > 0.03:
			for v in get_tree().get_nodes_in_group(&"vehicles"):
				var car := v as Node3D
				if car.call(&"lit") and car.global_position.distance_to(here) < GLINT_REACH:
					_cars.append(car)
			_cars.sort_custom(func(a: Node3D, b: Node3D) -> bool: return near.call(a.global_position, b.global_position))
			_cars.resize(mini(_cars.size(), 2))
	for i in _lights.size():
		var there: bool = i < _heads.size() and (_heads[i] as Vector3).distance_to(here) < LAMP_REACH
		_lights[i].visible = there
		if there:
			_lights[i].global_position = _heads[i] + Vector3.DOWN * 0.4
			_lights[i].light_energy = 2.4 * lamps * (1.0 - smoothstep(LAMP_REACH * 0.7, LAMP_REACH, (_heads[i] as Vector3).distance_to(here)))

## What a wet street mirrors: eight lamps, and two cars front and back. w: 0 nothing, 1 a lamp, 2 a
## headlamp, 3 a tail lamp.
func _mirror() -> void:
	if Weather.wet_now < 0.03 and not _mirrored:
		return
	var a: Array = _heads.slice(0, 8).map(func(h: Vector3) -> Vector4: return Vector4(h.x, h.y, h.z, 1.0))
	a.resize(8)
	for c: Variant in _cars:
		if is_instance_valid(c):
			var car := c as Node3D
			var ahead := car.global_basis.z
			var half: float = car.call(&"half_length")
			for k: float in [1.0, -1.0]:
				var p := car.global_position + ahead * half * k + Vector3.UP * 0.1
				a.append(Vector4(p.x, p.y, p.z, 2.0 if k > 0.0 else 3.0))
	_mirrored = Weather.wet_now >= 0.03
	RenderingServer.global_shader_parameter_set(&"glints_a", _packed(a, 0))
	RenderingServer.global_shader_parameter_set(&"glints_b", _packed(a, 4))
	RenderingServer.global_shader_parameter_set(&"glints_c", _packed(a, 8))

var _mirrored := false

static func _packed(a: Array, from: int) -> Projection:
	var m := Projection(Vector4.ZERO, Vector4.ZERO, Vector4.ZERO, Vector4.ZERO)
	for i in 4:
		if from + i < a.size() and a[from + i] is Vector4:
			m[i] = a[from + i]
	return m
