class_name Weather
extends Node
## The weather over the city and the land: it turns by itself (clear, clouds, grey, drizzle, rain,
## storm, morning mist), slowly, and the streets get wet and dry again. The story can order some
## (`forced`) or keep it fair (`quiet`), and so can the player (Settings "weather").
## Daylight asks for its colours (`colour`), the shaders read the global values "wet" and "rain",
## scripts wet_now and rain_now.

## cover: clouds; grey: how much of the sun is gone; rain, wind 0..1; fog: added density.
## for_: how long it stays (s); next: what may follow, and how likely.
const KINDS := {
	&"clear": {cover = 0.44, grey = 0.0, rain = 0.0, fog = 0.0, wind = 0.15, for_ = [300.0, 540.0], next = {&"cloudy": 4.0, &"mist": 1.0}},
	&"cloudy": {cover = 0.60, grey = 0.25, rain = 0.0, fog = 0.0002, wind = 0.35, for_ = [140.0, 280.0], next = {&"clear": 3.0, &"grey": 2.0}},
	&"grey": {cover = 0.92, grey = 0.72, rain = 0.0, fog = 0.0008, wind = 0.45, for_ = [60.0, 120.0], next = {&"cloudy": 2.0, &"drizzle": 1.0, &"rain": 1.5}},
	&"drizzle": {cover = 0.97, grey = 0.82, rain = 0.35, fog = 0.0014, wind = 0.35, for_ = [70.0, 150.0], next = {&"grey": 3.0, &"rain": 1.0}},
	&"rain": {cover = 1.0, grey = 0.9, rain = 0.75, fog = 0.0022, wind = 0.6, for_ = [130.0, 280.0], next = {&"storm": 1.0, &"drizzle": 1.5, &"grey": 2.5}},
	&"storm": {cover = 1.0, grey = 1.0, rain = 1.0, fog = 0.003, wind = 1.0, for_ = [90.0, 170.0], next = {&"rain": 1.0}},
	&"mist": {cover = 0.62, grey = 0.5, rain = 0.0, fog = 0.0085, wind = 0.0, for_ = [120.0, 220.0], next = {&"clear": 2.0, &"cloudy": 1.0}},
}
const SHOWN := {&"clear": "clear", &"cloudy": "cloudy", &"grey": "overcast", &"drizzle": "drizzle", &"rain": "rain", &"storm": "storm", &"mist": "mist"}
## Settings "weather".
const CHOICE := ["changes by itself", "always fair", "rain", "storm"]
const ORDERS := [&"", &"clear", &"rain", &"storm"]
const TURN := 28.0              ## s from one weather to the next
const SOAK := 50.0              ## s of full rain until the streets are wet
const DRY := 210.0              ## s until they are dry again
const GREY := Color(0.52, 0.56, 0.61)

static var wet_now := 0.0
static var rain_now := 0.0

var kind := &"clear"
var now := {cover = 0.44, grey = 0.0, rain = 0.0, fog = 0.0, wind = 0.15}
var wet := 0.0
var forced := &""               ## the story's order
var hang := false                ## the drops hang in the air (the other side)
var quiet := false              ## the story is on: fair, whatever was coming
var hour := 12.0                ## Daylight's, for the mist
var focus: Node3D
var light: Daylight
var ground: Node3D              ## the terrain: its surfaces get darker and smoother
var _dry: Array[Color] = []
var _soaked := 0.0
var rng := RandomNumberGenerator.new()
var _left := 300.0
var _shower: Rain
var _bolt := 9.0
var _thunder := -1.0
var _far := 0.0

func _ready() -> void:
	rng.randomize()
	_left = rng.randf_range(260.0, 420.0)   # it begins fair
	for a in OS.get_cmdline_user_args():    # --weather=storm: from the start, for a look or a test
		if a.begins_with("--weather=") and KINDS.has(StringName(a.substr(10))):
			kind = StringName(a.substr(10))
			_left = 600.0
			for k: String in now:
				now[k] = KINDS[kind][k]
			wet = 1.0 if now.rain > 0.0 else 0.0

func _exit_tree() -> void:
	_publish(0.0, 0.0)
	_soak(0.0)

## [how much darker, how much smoother] wet ground is, in the order of LandKit.SURFACES.
const WET_GROUND := [[0.45, 0.35], [0.2, 0.08], [0.12, 0.1], [0.3, 0.3], [0.28, 0.18], [0.45, 0.3], [0.2, 0.05], [0.2, 0.05]]

func _soak(v: float) -> void:
	_soaked = v
	if not is_instance_valid(ground) or ground.get(&"assets") == null:
		return
	var assets: Resource = ground.get(&"assets")
	for i in WET_GROUND.size():
		var a: Resource = assets.call(&"get_texture_asset", i)
		if a == null:
			return
		if _dry.size() <= i:
			_dry.append(a.get(&"albedo_color"))
		var k: float = 1.0 - WET_GROUND[i][0] * v
		a.set(&"albedo_color", Color(_dry[i].r * k, _dry[i].g * k, _dry[i].b * k, _dry[i].a))
		a.set(&"roughness", -float(WET_GROUND[i][1]) * v)

static func _publish(wet_: float, rain_: float) -> void:
	wet_now = wet_
	rain_now = rain_
	RenderingServer.global_shader_parameter_set(&"wet", wet_)
	RenderingServer.global_shader_parameter_set(&"rain", rain_)

## What is wanted at the moment.
func wanted() -> StringName:
	if forced != &"":
		return forced
	if quiet:
		return &"clear"
	var own: StringName = ORDERS[clampi(int(Settings.get_value("weather")), 0, ORDERS.size() - 1)]
	return own if own != &"" else kind

## What it is out there now (the wanted weather may still be on its way).
func shown() -> StringName:
	if now.rain > 0.88:
		return &"storm"
	if now.rain > 0.5:
		return &"rain"
	if now.rain > 0.05:
		return &"drizzle"
	return &"mist" if now.fog > 0.004 else (&"grey" if now.grey > 0.5 else (&"cloudy" if now.grey > 0.12 else &"clear"))

func turning() -> bool:
	return absf(now.cover - KINDS[wanted()].cover) + absf(now.grey - KINDS[wanted()].grey) > 0.01

## The next weather by chance. Mist only comes in the small hours and early in the morning.
func pick() -> StringName:
	var next: Dictionary = KINDS[kind].next
	var names := next.keys()
	var odds := PackedFloat32Array()
	for k: StringName in names:
		odds.append((4.0 if hour > 3.5 and hour < 7.5 else 0.0) if k == &"mist" else float(next[k]))
	return names[rng.rand_weighted(odds)]

func _process(delta: float) -> void:
	if light != null:
		hour = light.hour
	_left -= delta
	if _left <= 0.0:
		kind = pick()
		_left = rng.randf_range(KINDS[kind].for_[0], KINDS[kind].for_[1])
	var to: Dictionary = KINDS[wanted()]
	var by := delta / (TURN if forced == &"" else 6.0)
	for k: String in ["cover", "grey", "wind"]:
		now[k] = move_toward(now[k], to[k], by)
	now.fog = move_toward(now.fog, to.fog, by * 0.009)
	# it rains only out of clouds: they come before it and go after it
	now.rain = move_toward(now.rain, to.rain if now.cover > 0.8 else 0.0, by * 1.6)
	wet = clampf(wet + (now.rain * delta / (SOAK if forced == &"" else 8.0) if now.rain > 0.02 else -delta / DRY), 0.0, 1.0)
	_publish(wet, now.rain)
	if absf(wet - _soaked) > 0.04 or wet != _soaked and wet in [0.0, 1.0]:
		_soak(wet)
	_pour()
	_lightning(delta)

## Lays the weather over the light of the hour.
func colour(d: Dictionary) -> void:
	var g: float = now.grey
	var lum: float = lerpf(0.2, 1.0, 1.0 - float(d.lamps))   # a grey night is a dark one
	var grey := Color(GREY.r * lum, GREY.g * lum, GREY.b * lum)
	d.cover = d.cover + now.cover - 0.44
	d.energy = d.energy * (1.0 - 0.95 * g)
	d.top = (d.top as Color).lerp(grey * 0.8, g * 0.85)
	d.low = (d.low as Color).lerp(grey * 0.95, g * 0.85)
	d.lit = (d.lit as Color).lerp(grey * 1.05, g * 0.85)
	d.shade = (d.shade as Color).lerp(grey * 0.62, g * 0.85)
	d.fog = (d.fog as Color).lerp(grey, g * 0.8)
	d.stars = d.stars * (1.0 - g)
	d.density = d.density + now.fog
	d.lamps = maxf(d.lamps, smoothstep(0.3, 1.0, now.rain) * 0.5)   # the lamps come on in heavy rain
	d.own = lerpf(d.own, maxf(d.own, 0.45), g)

# --- rain and lightning ---------------------------------------------------------------------------

func _pour() -> void:
	if now.rain > 0.02 and _shower == null and focus != null:
		_shower = Rain.start(focus.get_parent())
	if is_instance_valid(_shower):
		_shower.strength = now.rain
		_shower.wind = now.wind
		if hang and not _shower.still:
			_shower.freeze_drops()
		if now.rain <= 0.0:
			_shower.stop()
			_shower = null
	else:
		_shower = null

## One soft flash at a time, far apart; the thunder comes after it as late as it is far away.
func _lightning(delta: float) -> void:
	if _thunder >= 0.0:
		_thunder -= delta
		if _thunder < 0.0 and focus != null and is_instance_valid(focus):
			Sfx.play(focus, "thunder_strike" if _far < 900.0 else "thunder_far", focus.global_position + Vector3.UP * 8.0, 2.0 - _far / 250.0, 0.12)
	if now.rain < 0.88 or light == null or light.held and light.mood in ["crack", "other"]:
		return
	_bolt -= delta
	if _bolt <= 0.0:
		_bolt = rng.randf_range(11.0, 26.0)
		strike(rng.randf_range(350.0, 1700.0))

func strike(far: float) -> void:
	_far = far
	_thunder = far / 340.0
	light.flash = clampf(1.15 - far / 2200.0, 0.3, 1.0)
	if focus == null or DisplayServer.get_name() == "headless":
		return
	var a := rng.randf() * TAU
	var cam := get_viewport().get_camera_3d()
	if cam != null:   # rather where he looks
		a = atan2(-cam.global_basis.z.x, -cam.global_basis.z.z) + rng.randf_range(-0.9, 0.9)
	Rain.bolt(focus.get_parent(), focus.global_position + Vector3(sin(a), 0, cos(a)) * far, rng)
