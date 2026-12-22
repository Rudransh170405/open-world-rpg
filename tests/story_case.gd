class_name StoryCase
extends TestCase
## A flat city with Cole and the whole Story in it, and a robot that plays missions through.

const CHARACTER := preload("res://actors/character/character.tscn")

var scene: Node3D
var player: CharacterPawn
var pop: PopulationManager
var ro: Romance
var st: Story
var excuse := 0     ## frames in which the robot's own teleports may move the camera

func ticks(n: int) -> void:
	for i in n:
		await tree.physics_frame

func setup(rig: CameraRig = null) -> void:
	await ticks(1)
	scene = Node3D.new()
	tree.root.add_child(scene)
	var ground := StaticBody3D.new()
	ground.collision_layer = Layers.WORLD_STATIC
	var fs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(3000, 1, 3000)
	fs.shape = box
	fs.position = Vector3(0, -0.5, 0)
	ground.add_child(fs)
	scene.add_child(ground)
	player = CHARACTER.instantiate()
	player.add_to_group(&"player")
	scene.add_child(player)
	player.faction = &"player"
	player.teleport(Vector3(2, 0, 2), 0.0)
	pop = PopulationManager.new()
	pop.player = player
	pop.actors = scene
	scene.add_child(pop)
	ro = Romance.new()
	ro.player = player
	ro.population = pop
	scene.add_child(ro)
	st = Story.new()
	st.player = player
	st.population = pop
	st.romance = ro
	if rig != null:
		scene.add_child(rig)
		rig.target = player
		ro.rig = rig
		st.rig = rig
	scene.add_child(st)
	await ticks(5)

func done() -> void:
	scene.queue_free()
	await ticks(3)

## Plays the running mission to its end; `pick` chooses the answers (0 first, 1 second, ...).
func play_through(pick := 0) -> bool:
	var r := st.runner
	var n := 0
	while r.active() and n < 6000:
		n += 1
		await tree.physics_frame
		player.health.health = player.health.max_health
		if st.stage.playing:
			st.stage.skip()
			if st.stage.playing and not st.stage._options.is_empty():
				st.stage.choose(mini(pick, st.stage._options.size() - 1))
			continue
		if r.phase != &"scene":
			Voice.hush()
		if r.phase == &"travel" or r.phase == &"play" and r._step.kind in [&"race", &"carry", &"escort", &"tail"]:
			excuse = 12
		if r.phase == &"travel":
			if player.global_position.distance_to(r.here()) > 0.5:   # (and then let him land)
				player.teleport(r.here() + Vector3.UP * 0.05)
			continue
		if r.phase != &"play":
			continue
		for f in r.foes:
			if is_instance_valid(f) and not f.health.dead:
				f.health.apply_damage(DamageEvent.make(5000.0, DamageEvent.Type.EXPLOSION, player))
		match r._step.kind:
			&"find":
				if not r._clues.is_empty():
					r.look_closer(r._clues[0])
				Voice.hush()   # the robot doesn't listen
				st.stage.ui._held.clear()
			&"seal":
				for c in r._cracks:
					if is_instance_valid(c):
						c.close()
			&"play": r.press(0.25)
			&"hold", &"wait": r._t += 5.0
			&"show": r._on_power(Powers.ORDER[r._count % Powers.ORDER.size()])
			&"race", &"carry", &"escort":
				if player.global_position.distance_to(r.here()) > 0.5:   # (and then let him land)
					player.teleport(r.here() + Vector3.UP * 0.05)
				r._t += 1.0
			&"tail":
				if n % 40 == 0:
					r._who.teleport(r.here() + Vector3.UP * 0.05)
	return not r.active()
