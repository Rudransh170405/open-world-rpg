class_name Watering
extends Activity
## A can of water for the plant on the window sill, once a day. It thanks him slowly.

var can: Node3D
var drops: Array[MeshInstance3D] = []
var _done := false

func start() -> void:
	anim.play("idle_neutral_01", -1.0, 0.3)
	can = Node3D.new()
	var c := Color(0.25, 0.5, 0.45)
	can.add_child(rod(0.075, 0.07, 0.15, c, 0.3))
	var spout := rod(0.014, 0.01, 0.24, c, 0.3)
	spout.position = Vector3(0, 0.05, -0.14)
	spout.rotation.x = -0.95
	can.add_child(spout)
	var grip := box(Vector3(0.015, 0.015, 0.12), c.darkened(0.3))
	grip.position = Vector3(0, 0.12, 0.0)
	can.add_child(grip)
	put(can)
	for i in 5:
		drops.append(put(rod(0.004, 0.003, 0.05, Color(0.75, 0.88, 0.95))))
	pose.palm = &"in"
	pose.grip = 1.0

func hint() -> String:
	return ""

func frame(delta: float) -> void:
	t += delta
	var pot := Flat.ORIGIN + FlatThings.PLANT + Vector3.UP * 0.24
	var up := smoothstep(0.0, 0.7, t) - smoothstep(3.4, 4.0, t)
	var pours := t > 0.9 and t < 3.2
	var hand := by(0.18, 0.95, 0.2).lerp(pot + him.global_basis * Vector3(0.06, 0.3, 0.42), up)
	pose.one("Right", hand)
	can.global_transform = Transform3D(Basis(Vector3.UP, him.rotation.y) * Basis(Vector3.RIGHT, -0.55 * up if pours else -0.1 * up), hand - Vector3.UP * 0.12)
	var tip := can.global_transform * Vector3(0, 0.12, -0.24)
	for i in drops.size():
		drops[i].visible = pours
		var k := fposmod(t * 3.0 + i / 5.0, 1.0)
		drops[i].global_position = tip.lerp(pot, k) + Vector3.UP * 0.05 * sin(k * PI)
	if pours and fposmod(t, 0.8) < delta:
		sound(&"milk", pot, -16.0, 0.2)
	if t > 2.4 and not _done:
		_done = true
		var had := life.home.plant()
		life.home.watered()
		life._soothe(1.0)
		note("It looks better already" if had < 0.5 else "It's nearly a tree" if had > 0.85 else "A new leaf")
		if had > 0.3:
			life.tell(&"plant")
	if t > 4.1:
		life.leave()
