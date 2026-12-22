class_name Daylight
extends Node
## The light over the city: day, dusk, night, or the sick violet of an open crack. It glides from
## one to the other. (The full day and night cycle is M6; this is what the story and the nights
## at home need.)

const MOODS := {
	"day": {sun = Color(1.0, 0.98, 0.94), energy = 1.0, tilt = -50.0, sky = 1.0, ambient = 1.0, fog = Color(0.62, 0.68, 0.75), density = 0.0015},
	"dusk": {sun = Color(1.0, 0.62, 0.36), energy = 0.85, tilt = -14.0, sky = 0.55, ambient = 0.7, fog = Color(0.62, 0.42, 0.36), density = 0.003},
	"night": {sun = Color(0.45, 0.55, 0.85), energy = 0.55, tilt = -38.0, sky = 0.2, ambient = 1.3, fog = Color(0.09, 0.11, 0.19), density = 0.004},
	"crack": {sun = Color(0.85, 0.5, 0.75), energy = 0.6, tilt = -34.0, sky = 0.22, ambient = 1.1, fog = Color(0.2, 0.09, 0.22), density = 0.007},
}

var sun: DirectionalLight3D
var env: Environment
var mood := "day"
var _tween: Tween

func setup(world: Node) -> void:
	sun = world.get_node_or_null("Environment/Sun") as DirectionalLight3D
	var we := world.get_node_or_null("Environment/WorldEnvironment") as WorldEnvironment
	if we != null and we.environment != null:
		we.environment = we.environment.duplicate()   # the scene's own stays as it is
		env = we.environment

func set_mood(m: String, secs := 4.0) -> void:
	if not MOODS.has(m) or m == mood:
		return
	mood = m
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
	_tween.tween_property(env, "fog_light_color", d.fog, t)
	_tween.tween_property(env, "fog_density", d.density, t)
