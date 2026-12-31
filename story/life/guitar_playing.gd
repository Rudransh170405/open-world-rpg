class_name GuitarPlaying
extends Activity
## He sits down with the guitar: E is the next chord, and they always fit.

const CHORDS := [&"chord_a", &"chord_f", &"chord_c", &"chord_g"]

var box_: Node3D
var _strum := -1.0
var _wait := 0.0

func start() -> void:
	_stand(false)
	box_ = put(FlatThings.guitar())
	pose.palm = &"in"
	pose.grip = 0.55

func _stand(there: bool) -> void:
	var g := life.home.things
	if g != null and g.has("guitar"):
		(g._all["guitar"] as Node3D).visible = there

func hint() -> String:
	return "E   the next chord      W A S D   enough"

func press() -> void:
	if _strum >= 0.0 and _strum < 0.6:
		return
	_strum = 0.0
	sound(CHORDS[life.count % 4], box_.global_position, -3.0, 0.0)
	life.count += 1
	life._sweat(0.8)
	if life.count % 4 == 0:
		life._soothe(0.5)
	if life.count == 8:
		life.tell(&"guitar")
		life.home.pleased(&"song")

func frame(delta: float) -> void:
	t += delta
	_wait += delta
	if _strum >= 0.0:
		_strum += delta / 0.45
		if _strum >= 1.0:
			_strum = -1.0
	var ahead := -him.global_basis.z
	var left := -him.global_basis.x
	var x := (left + Vector3.UP * 0.32 + ahead * 0.12).normalized()
	var z := (ahead + Vector3.UP * 0.12).normalized()
	z = (z - x * z.dot(x)).normalized()
	var k := smoothstep(0.0, 0.8, t)
	box_.global_transform = Transform3D(Basis(x, z.cross(x), z), by(0.1, 0.83, 0.27))
	var fret: float = [0.56, 0.44, 0.5, 0.36][maxi(0, life.count - 1) % 4]
	var down := sin(clampf(_strum, 0.0, 1.0) * PI) if _strum >= 0.0 else 0.0
	pose.both(box_.global_transform * Vector3(fret, -0.02, 0.07), box_.global_transform * Vector3(0.03, 0.07 - 0.15 * down, 0.12), k)
	pose.lean = 0.1 + 0.02 * sin(t * 2.0)

func finish() -> void:
	_stand(true)
