class_name RecordPlaying
extends Activity
## He puts a record on. It plays until he goes out, or lifts the needle.

const NAMES := {"": "off", "slow": "the slow one", "club": "the one to dance to"}

var _k := -1.0

func start() -> void:
	anim.play("idle_neutral_01", -1.0, 0.3)
	pose.palm = &"down"
	pose.grip = 0.6
	press()

func hint() -> String:
	return "E   another one      %s      W A S D   enough" % NAMES[life.home.record()]

func press() -> void:
	if _k < 0.0:
		_k = 0.0

func frame(delta: float) -> void:
	t += delta
	if _k < 0.0:
		pose.rest()
		return
	var was := _k
	_k += delta / 1.4
	pose.one("Right", Flat.ORIGIN + Vector3(-4.12, 0.95, 0.42), sin(clampf(_k, 0.0, 1.0) * PI) * 1.4)
	pose.lean = 0.25 * sin(clampf(_k, 0.0, 1.0) * PI)
	if was < 0.5 and _k >= 0.5:
		var all: Array[String] = life.home.records()
		all.append("")
		var next: String = all[posmod(all.find(life.home.record()) + 1, all.size())]
		life.home.play(next)
		sound(&"needle", by(0, 1.0, 0.5), -6.0, 0.0)
		if next != "":
			life._soothe(1.0)
			life.tell(&"record")
			life.home.pleased(&"music")
	if _k >= 1.0:
		_k = -1.0
