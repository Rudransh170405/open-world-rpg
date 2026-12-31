class_name Snapshot
extends Activity
## He takes out his telephone and photographs an animal. The picture that is kept is the one the
## telephone saw. The nearer, the better: wild ones let him come near when he ducks (Z).

const CLICK := 1.3

var _done := false

func start() -> void:
	anim.hold(&"phone")
	anim.play("idle_neutral_01", -1.0, 0.25)
	pose.palm = &"front"
	pose.grip = 0.5

func frame(delta: float) -> void:
	t += delta
	var a: Animal = now.animal_ if is_instance_valid(now.animal_) else null
	if a != null and t < CLICK:
		var to := a.global_position - him.global_position
		him.rotation.y = lerp_angle(him.rotation.y, atan2(-to.x, -to.z), 1.0 - exp(-9.0 * delta))
	var up := smoothstep(0.0, 0.5, t) - smoothstep(CLICK + 0.5, CLICK + 1.0, t)
	pose.both(by(-0.05, 1.45, 0.42), by(0.05, 1.45, 0.42), up)
	if t >= CLICK and not _done:
		_done = true
		sound(&"shutter", by(0, 1.5, 0.4), -4.0, 0.0)
		if a == null or a.state == Animal.State.DEAD:
			note("Gone. It's a nice picture of a tree")
		else:
			outdoors().album.take(a, by(0, 1.5, 0.45))
	if t > CLICK + 1.0:
		life.leave()
