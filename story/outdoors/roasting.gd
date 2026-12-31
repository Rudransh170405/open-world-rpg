class_name Roasting
extends Activity
## A sausage on a stick over the fire. It browns while he turns it; E takes it off: pale, just
## right, or black. Then he eats it, whatever it is.

const RAW := Color(0.86, 0.55, 0.48)
const DONE := Color(0.5, 0.24, 0.1)
const COAL := Color(0.05, 0.04, 0.04)
const LONG := 1.8                 ## m from his hand to the sausage
const GOOD := Vector2(9.0, 14.0)  ## s over the fire

var stick: Node3D
var _meat: MeshInstance3D
var _over := 0.0
var _eat := -1.0
var _spit := 0.0

func start() -> void:
	stick = Node3D.new()
	var s := rod(0.012, 0.006, 2.05, Color(0.4, 0.28, 0.17))
	s.rotation.x = -PI * 0.5
	s.position.z = -0.86
	stick.add_child(s)
	var m := CapsuleMesh.new()
	m.radius = 0.026
	m.height = 0.17
	_meat = part(m, RAW)
	_meat.position.z = -LONG
	_meat.rotation.x = PI * 0.5
	stick.add_child(_meat)
	put(stick)
	pose.palm = &"in"
	pose.grip = 1.0

func hint() -> String:
	if _eat >= 0.0:
		return ""
	return "E   take it off      %s" % ("still pale" if _over < GOOD.x else ("golden brown" if _over < GOOD.y else "it smells of burning"))

func press() -> void:
	if _eat < 0.0 and _over > 1.5:
		_eat = 0.0

func frame(delta: float) -> void:
	t += delta
	var fire: Vector3 = now.fire
	var right := him.global_basis.x
	var ahead := -him.global_basis.z
	if _eat < 0.0:
		_over += delta
		life.story.daylight.hurry(delta * 5.0)
		_spit += delta
		if _spit > 2.2 and _over > 5.0:
			_spit = randf_range(0.0, 1.2)
			sound(&"milk", fire, -24.0, 0.3)
	else:
		_eat += delta
	var done := clampf(_over / GOOD.x, 0.0, 1.0)
	var burnt := smoothstep(GOOD.y, GOOD.y + 7.0, _over)
	(_meat.mesh.surface_get_material(0) as StandardMaterial3D).albedo_color = RAW.lerp(DONE, done).lerp(COAL, burnt)
	var hand := him.global_position + ahead * 0.42 + Vector3.UP * 0.86
	var back := (him.global_position - fire).slide(Vector3.UP).normalized()
	var tip := fire + back * 0.3 + Vector3.UP * (0.62 + 0.02 * sin(t * 1.7))
	var near := smoothstep(0.0, 0.6, _eat)
	var bite := absf(sin(maxf(_eat - 0.7, 0.0) * 2.4)) if _eat > 0.7 else 0.0
	var mouth := life._bone_at("Head") + ahead * 0.15 + Vector3.UP * 0.02
	if near > 0.0:
		hand = hand.lerp(him.global_position + ahead * 0.3 + right * 0.62 + Vector3.UP * 0.92, near)
		tip = tip.lerp(mouth.lerp(mouth + ahead * 0.16 - Vector3.UP * 0.12, 1.0 - bite), near)
	var d := (tip - hand).normalized()
	var reach := clampf(hand.distance_to(tip), 0.35, LONG)
	stick.global_transform = Transform3D(Basis.looking_at(d) * Basis(Vector3.BACK, t * 0.7 if _eat < 0.0 else 0.0), tip - d * LONG)
	var grip := tip - d * reach
	if _eat < 0.0:
		pose.both(grip + d * 0.2 - right * 0.02, grip)
	else:
		pose.one("Right", grip + d * 0.1)
		pose.want["Left"] = 0.0
	pose.lean = 0.16 * (1.0 - near)
	if _eat > 0.7:
		_meat.scale.y = maxf(1.0 - (_eat - 0.7) / 3.6, 0.05)
	if _eat > 4.2:
		if _over >= GOOD.x and _over <= GOOD.y:
			life._heal(35.0)
			life._soothe(3.0)
			note("Just right")
			life.tell(&"sausage")
		elif _over < GOOD.x:
			life._heal(10.0)
			note("Cold in the middle")
		else:
			life._heal(5.0)
			note("Charcoal, with a hint of sausage")
		life.leave()
