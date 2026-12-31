class_name TinOpening
extends Activity
## One of Marthe's tins: he kneels, opens the lid, takes out the note, and it is read out.

var _tin: Node3D
var _paper: Node3D
var _said := false
var _until := 0.0

func start() -> void:
	_tin = outdoors().tin()
	_tin.set_meta(&"open", true)
	anim.play("crouch_idle" if now.n > 0 else "idle_neutral_01", -1.0, 0.5)
	pose.palm = &"in"
	pose.grip = 0.5

func hint() -> String:
	return "W A S D   go on" if _said and t > _until else ""

func steps_away() -> bool:
	return _said and t > 2.6

func frame(delta: float) -> void:
	t += delta
	var post: bool = now.n == 0
	var at := _tin.global_position + Vector3.UP * (1.35 if post else 0.33)
	if not post:
		var lid := _tin.get_node(^"Lid") as Node3D
		lid.rotation.x = -1.9 * smoothstep(0.9, 1.5, t)
	var out := smoothstep(1.6, 2.2, t)
	if out > 0.0 and _paper == null:
		if post:
			(_tin.get_node(^"Paper") as Node3D).visible = false
		_paper = put(box(Vector3(0.16, 0.22, 0.003), Color(0.95, 0.91, 0.78)), at)
	var read := life._bone_at("Head") - him.global_basis.z * 0.36 - Vector3.UP * 0.2
	var right := him.global_basis.x
	var hand := at if t < 1.6 else at.lerp(read, out)
	var k := smoothstep(0.2, 0.9, t)
	pose.both(hand - right * 0.09, hand + right * 0.09, k)
	pose.lean = 0.35 * k * (1.0 - 0.6 * out) if not post else 0.0
	if _paper != null:
		var face := (life._bone_at("Head") - hand).normalized()
		_paper.global_transform = Transform3D(Basis.looking_at(face), hand)
	if t > 2.3 and not _said:
		_said = true
		var line: String = Outdoors.TINS[now.n][3]
		life.story.narrate(line)
		_until = t + 3.0
		book()["tins"] = now.n + 1
		life._soothe(1.0)
		if now.n == Outdoors.TINS.size() - 1:
			life.story.profile.pay(Outdoors.PRIZE)
			note("The last of Marthe's tins   +$%d" % Outdoors.PRIZE)
		elif now.n > 0:
			note("Tin %d of %d" % [now.n, Outdoors.TINS.size() - 1])
		life.story.save()
	if _said and t > maxf(_until, 9.0):
		life.leave()

func finish() -> void:
	if is_instance_valid(_tin):
		_tin.remove_meta(&"open")
