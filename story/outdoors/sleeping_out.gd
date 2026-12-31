class_name SleepingOut
extends Activity
## On his back on the blanket, with the sky above. By night the hours go by until the morning; by
## day the clouds do. The picture never goes dark: the stars turn, and it gets light.

const NIGHT := 60.0               ## how much faster the time runs
const DAY := 16.0

var _model: Node3D
var _was := Transform3D.IDENTITY
var _down := 0.0
var _up := false
var _sleeps := false
var _from := 0.0

func start() -> void:
	_model = him.get_node(^"Model") as Node3D
	_was = _model.transform
	anim.play("idle_neutral_01", -1.0, 0.6)
	var h := life.story.daylight.hour
	_from = h
	_sleeps = h >= 19.5 or h < 5.5

func hint() -> String:
	return "" if _up else "W A S D   get up"

func leave() -> bool:
	_up = true
	return _down <= 0.0

func frame(delta: float) -> void:
	t += delta
	_down = move_toward(_down, 0.0 if _up else 1.0, delta / 1.4)
	var k := smoothstep(0.0, 1.0, _down)
	var lies := Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, 0.14, -0.9)) * _was
	_model.transform = Transform3D(Basis(_was.basis.get_rotation_quaternion().slerp(lies.basis.get_rotation_quaternion(), k)).scaled(_was.basis.get_scale()), _was.origin.lerp(lies.origin, k))
	if _up:
		if _down <= 0.0:
			life.quit()
		return
	if _down < 1.0:
		return
	var rig := life.story.rig
	if rig != null and t < 6.0:   # the camera looks up to where he looks
		rig.pitch = lerpf(rig.pitch, 0.3, 1.0 - exp(-0.9 * delta))
	var d := life.story.daylight
	d.hurry(delta * (NIGHT if _sleeps else DAY))
	if t > 4.0:
		life.tell(&"stars" if _sleeps else &"bench")
	if fposmod(t, 6.0) < delta:
		life._soothe(1.5)
		life._heal(20.0)
	if _sleeps and (d.hour >= 6.6 and d.hour < 12.0 or d.held and t > 16.0):
		him.health.reset()
		note("Day %d. Birds" % life.story.profile.day)
		life.story.save()
		_up = true

func finish() -> void:
	if is_instance_valid(_model):
		_model.transform = _was
