class_name Dressing
extends Activity
## In front of the wardrobe: W S what to change, A D which one; the camera looks at him from the
## front. `once`: in the shop, he only looks at what he has just bought.

const SWAP := 0.7
const SLOTS: Array[StringName] = [&"top", &"bottom", &"shoes", &"glasses", &"scarf"]

var _slot := 0
var _k := -1.0
var _next := &""
var _face := 0.0

func start() -> void:
	anim.play("idle_neutral_01", -1.0, 0.4)
	pose.palm = &"in"
	_face = him.rotation.y + PI + 0.3
	if now.get("once", false):
		_slot = maxi(0, SLOTS.find(now.slot))

func steps_away() -> bool:
	return false

func hint() -> String:
	if now.get("once", false):
		return ""
	var slot := SLOTS[_slot]
	var all := life.home.closet(slot)
	var id := life.home.worn(slot)
	return "W S   %s      A D   %s   (%d of %d)      E   done" % [Look.SHOWN[slot], Look.ALL[slot][id].name, all.find(id) + 1, all.size()]

func press() -> void:
	if not now.get("once", false):
		life.leave()

func change(by_: int) -> void:
	var slot := SLOTS[_slot]
	var all := life.home.closet(slot)
	if _k >= 0.0:
		return
	if all.size() < 2:
		note("That's the only one he has")
		return
	_next = all[posmod(all.find(life.home.worn(slot)) + by_, all.size())]
	_k = 0.0

func frame(delta: float) -> void:
	t += delta
	var rig := life.story.rig
	if rig != null and t < 1.3:
		rig.yaw = lerp_angle(rig.yaw, _face, 1.0 - exp(-5.0 * delta))
		rig.pitch = lerpf(rig.pitch, -0.12, 1.0 - exp(-5.0 * delta))
	if now.get("once", false):
		_admire()
		return
	if _k < 0.0:
		if Input.is_action_just_pressed("move_forward"):
			_slot = posmod(_slot - 1, SLOTS.size())
		elif Input.is_action_just_pressed("move_back"):
			_slot = posmod(_slot + 1, SLOTS.size())
		elif Input.is_action_just_pressed("move_left"):
			change(-1)
		elif Input.is_action_just_pressed("move_right"):
			change(1)
		pose.rest()
		pose.lean = move_toward(pose.lean, 0.0, delta * 3.0)
		return
	var was := _k
	_k += delta / SWAP
	_hands(SLOTS[_slot], sin(clampf(_k, 0.0, 1.0) * PI))
	if was < 0.5 and _k >= 0.5:
		life.home.wear(SLOTS[_slot], _next)
		sound(&"dodge", by(0, 1.1, 0.2), -18.0, 0.2)
	if _k >= 1.0:
		_k = -1.0

## Where one takes hold of it.
func _hands(slot: StringName, k: float) -> void:
	var y: float = {&"top": 1.02, &"bottom": 0.98, &"shoes": 0.42, &"glasses": 1.72, &"scarf": 1.5, &"hair": 1.8, &"cut": 1.8}[slot]
	var wide := 0.1 if slot in [&"glasses", &"scarf"] else 0.17
	if slot == &"shoes":
		pose.lean = 1.15 * k
	pose.grip = 0.8
	pose.both(by(-wide, y, 0.2), by(wide, y, 0.2), k)

## He pulls it straight and looks down at himself.
func _admire() -> void:
	var k := smoothstep(0.7, 1.1, t) - smoothstep(1.9, 2.4, t)
	_hands(now.slot, k * (0.75 if now.slot != &"shoes" else 0.5))
	if t > 3.4:
		life.leave()

func finish() -> void:
	life.story.save()
