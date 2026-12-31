extends Node
## The work of story_shots.gd. Each argument after OUT_DIR is one of:
##   play N KIND [WHO] at PLACE     a timing-ring step: pictures at three ring sizes and after a hit
##   scene MISSION STEP [LINES [FLAG...]]     a scene of the story from its step on, one picture per line
##   land NAME X Z YAW ...         out in the country (see _land)
##   look PLACE MOOD                the place as he sees it in that light (day dusk night crack other)
##   stairs                         the way from his flat down to the street, step by step
##   do KIND N WORD...              the N-th place whose text holds WORD..., done for a while (KIND names the picture)
##   told MISSION STEP              what is seen while the narrator speaks there: three pictures a line
##   watch ID STEP N EVERY [FLAG...]   a mission from STEP on, a picture every EVERY frames, whatever happens
##   climb X Y Z                    he jumps at the piece of the parkour course before that place (its own frame)
##   spin X Y Z                     what the camera sees there (world), turning once round
##   fly FROM TO                    the camera's way over the roofs from one place to another
##   menu PAGE MISSION              a page of the menu, with the story done up to MISSION
##   mini NAME X Z YAW MX MZ [car] [map] [zoom]   the small map with a mark at MX MZ (map: the big one)
##   fall X Z YAW                  people hurled and killed there, picture by picture
##   hold X Z YAW                  telekinesis: lifted, carried along, thrown
##   hunt X Z YAW [MOOD]           Meridian after him there: the call, the men, the car, the search, the map, the one with powers
##   wear SLOT:ID[,SLOT:ID...] ...  Cole in those clothes, from in front, his face, his feet, and running
##   flat KIND [WALLS]              the flat with everything in it: round the room (KIND "-"), or him doing KIND there
##   boss STYLE PLACE MOOD [MOVE:STAGE ...]   a boss steps up, and those moves of his, two pictures each
##   date WHO                       the bench in the park with her, at night

var main: Node
var out := ""
var _n := 0

func _ready() -> void:
	_go.call_deferred()

func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out.path_join(name + ".png"))

func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame

func _go() -> void:
	var args := OS.get_cmdline_user_args()
	out = args[0]
	DirAccess.make_dir_recursive_absolute(out)
	await _frames(10)
	var st: Story = main.story
	st.on_hold = true
	st.auto = false
	st.daylight.set_mood("day", 0.01)
	for a: String in args.slice(1):
		var w := a.split(" ")
		match w[0]:
			"play": await _play(st, a)
			"watch": await _watch(st, w)
			"scene": await _scene(st, w)
			"land": await _land(st, w)
			"look": await _look(st, w)
			"date": await _date(st, w)
			"menu": await _menu(st, w)
			"told": await _told(st, w)
			"stairs": await _stairs()
			"do": await _do(st, w)
			"climb": await _climb(w)
			"spin": await _spin(st, w)
			"fly": await _fly(st, w)
			"hunt": await _hunt(st, w)
			"out": await _out(st, w)
			"course": await _course(st, w)
			"wear": await _wear(st, w)
			"flat": await _flat(st, w)
			"cars": await _cars(st, w)
			"boss": await _boss(st, w)
			"ring": await _ring(st, StringName(w[1]))
			"fall": await _fall(st, w)
			"mini": await _mini(st, w)
			"hold": await _hold(st, w)
		print("shots: ", a)
	get_tree().quit()

func _boss(st: Story, w: Array) -> void:
	var who: String = {"kess": "KESS", "mirror": "MIRROR", "echo": "MIRROR", "lorne": "LORNE"}.get(w[1], "SHADE")
	_go_to(st, StringName(w[2]))
	st.daylight.set_mood(w[3], 0.01)
	await _frames(40)
	st.on_hold = false
	st.runner.start(StoryBook.parse("=== t1 | A test | %s\n? Nothing\n> boss %s 700 %s at %s | Fight" % [w[2], who, w[1], w[2]])[0])
	await _frames(34)
	await _shot("%s_0" % w[1])
	var b := st.runner._fighter
	var n := 0
	for a: String in w.slice(4):
		var i := int(a.get_slice(":", 1))
		main.player.health.reset()
		if i > b.stage:
			b._safe = 0.0
			b._next_stage(i)
			await _frames(24)
			await _shot("%s_stage%d" % [w[1], i])
			await _frames(28)
		b._busy = 0.0
		b._plan.clear()
		b._free_t = 99.0
		b._attack_cd = 99.0
		n += 1
		if a.begins_with("knees"):
			b.shake(999.0)
			b._safe = 0.0
			b.shake(999.0)
			await _frames(22)
			await _shot("%s_m%d_knees" % [w[1], n])
			continue
		if a.begins_with("up"):   # the sky over them
			if st.controller != null:
				st.controller.lock._take(null)
			for q in 3:
				st.rig.yaw += TAU / 3.0
				st.rig.pitch = 0.32
				await _frames(12)
				await _shot("%s_m%d_up%d" % [w[1], n, q])
			continue
		b._do(StringName(a.get_slice(":", 0)))
		await _frames(13)
		await _shot("%s_m%d_%s1" % [w[1], n, a.get_slice(":", 0)])
		await _frames(11)
		await _shot("%s_m%d_%s2" % [w[1], n, a.get_slice(":", 0)])
		await _frames(16)
	st.runner.abort()

func _go_to(st: Story, at: StringName) -> void:
	st.stage.bring(Places.pos(at))
	main.player.teleport(st.stage.floor_at(Places.pos(at)) + Vector3.UP * 0.05, Places.yaw(at))
	if main.rig != null:
		main.rig.yaw = Places.yaw(at)
		main.rig.cut()

func _menu(st: Story, w: PackedStringArray) -> void:
	for m: Dictionary in StoryBook.main():
		st.profile.done[m.id] = true
		if m.id == w[2]:
			break
	process_mode = Node.PROCESS_MODE_ALWAYS
	main.menu.open_pause()
	main.menu.show_page(w[1])
	await _frames(8)
	await _shot("menu_" + w[1])
	main.menu.close()

func _look(st: Story, w: PackedStringArray) -> void:
	st.daylight.set_mood(w[2], 0.01)
	_go_to(st, StringName(w[1]))
	await _frames(30)
	await _shot("look_%s_%s" % [w[1], w[2]])

func _stairs() -> void:
	var way := Stairwell.way_down().slice(16)   # the last floors
	var p: CharacterPawn = main.player
	_go_to(main.story, &"flat")
	p.teleport(way[0], 0.0)
	main.rig.yaw = 0.0
	main.rig.cut()
	await _frames(20)
	await _shot("stairs_00")
	var a := WalkTo.make(p, PedAnimator.borrow(p), way, 0.0)
	a.speed = 2.0
	p.pinned = true
	var n := 0
	while not a.step(0.05) and n < 1500:
		a._t = 0.0
		n += 1
		main.rig.yaw = lerp_angle(main.rig.yaw, p.rotation.y, 0.06)
		await _frames(1)
		if n % 45 == 0 and n < 700 or n % 200 == 0:
			await _shot("stairs_%04d" % n)
	await _shot("stairs_end")
	a.anim.wake()
	p.pinned = false

func _climb(w: PackedStringArray) -> void:
	var p: CharacterPawn = main.player
	var c: Node3D = main.course
	p.teleport(c.global_transform * Vector3(float(w[1]), float(w[2]) + 0.02, float(w[3])), atan2(-c.global_basis.x.x, -c.global_basis.x.z))
	main.rig.yaw = p.rotation.y + 1.35
	main.rig.pitch = -0.08
	main.rig.cut()
	await _frames(14)
	p.parkour.start(p.parkour.probe(c.global_basis.x))
	var i := 0
	while i < 14 and (p.parkour.active or p.parkour._settle > 0.0):
		await _shot("climb_%s_%s_%02d" % [w[1], w[3], i])
		await _frames(3)
		i += 1

## Out in the country: him at X Z looking YAW (0 = north, 90 = east), after a few seconds there.
##   land NAME X Z YAW [MOOD] [walk | map | car | people | KIND of animal in front of him]
func _land(st: Story, w: PackedStringArray) -> void:
	var at := Vector3(float(w[2]), 0, float(w[3]))
	var yaw := -deg_to_rad(float(w[4]))
	at.y = maxf(main.country.ground(at), Land.WATER - 1.4) + 0.1
	if w.size() > 5 and w[5].begins_with("@"):   # @HOUR,WEATHER (wet = after the rain)
		var sky := w[5].substr(1).split(",")
		var k := StringName("cloudy" if sky[1] == "wet" else sky[1])
		st.weather.set_process(false)
		st.weather.now = {}
		for key: String in ["cover", "grey", "rain", "fog", "wind"]:
			st.weather.now[key] = Weather.KINDS[k][key]
		st.weather.wet = 1.0 if sky[1] in ["wet", "rain", "storm", "drizzle"] else 0.0
		st.weather.forced = k
		st.weather.set_process(true)
		st.daylight.go_to(float(sky[0]), 0.01)
	elif w.size() > 5 and Daylight.MOODS.has(w[5]):
		st.daylight.set_mood(w[5], 0.01)
	st.player.health.invulnerable = true
	st.player.teleport(at, yaw)
	main.rig.yaw = yaw
	main.streamer.prime()
	var what := w[-1]
	if what == "car":
		var car := CarModel.make(&"suv")
		main.world.get_node("Actors").add_child(car)
		car.global_transform = Transform3D(Basis(Vector3.UP, yaw + PI), at + Vector3.UP * 0.9)
		await _frames(4)
		main.controller.try_enter_vehicle()
	RenderingServer.render_loop_enabled = false   # only what is saved gets drawn
	await _frames(30)
	if Animal.KINDS.has(StringName(what)):
		for i in 2:
			main.country.wildlife.add(StringName(what), at + Vector3(sin(-yaw) * 5.0 + i * 1.8, 0, -cos(yaw) * (5.0 + i * 2.5)), 3.0)
	if what == "people":   # three who come towards him, two of them with umbrellas
		for i in 3:
			var q: CharacterPawn = main.population.spawn_person(["female_adult_01", "male_adult_06", "female_adult_05"][i], at + Vector3(i * 1.1 - 1.4, 0, -6.0 - i * 0.7).rotated(Vector3.UP, yaw), yaw + PI)
			var b := q.get_node(^"Brain") as PedController
			b.umbrella = i != 1
			b.waypoints = PackedVector3Array([at + Vector3(i * 1.1 - 1.4, 0, 30).rotated(Vector3.UP, yaw), at + Vector3(0, 0, 33).rotated(Vector3.UP, yaw)])
	if what == "walk" or what == "swim":
		Input.action_press("move_forward")
	await _frames(50)
	if what == "map":
		main.map.toggle()
		await _frames(3)
	RenderingServer.render_loop_enabled = true
	await _frames(2)
	print("cam ", main.rig.camera.global_position, " he ", st.player.global_position, " ground ", main.country.ground(main.rig.camera.global_position))
	await _shot("land_" + w[1])
	Input.action_release("move_forward")
	if what == "map":
		main.map.close()
	if what == "car":
		main.controller.try_exit_vehicle()
	await _frames(3)

func _mini(st: Story, w: PackedStringArray) -> void:
	var at := Vector3(float(w[2]), 0, float(w[3]))
	var yaw := deg_to_rad(float(w[4]))
	at.y = main.country.ground(at) + 0.2
	st.stage.bring(at)
	st.player.teleport(at, yaw)
	main.rig.yaw = yaw
	await _frames(20)
	if "car" in w:
		var car := CarModel.make(&"suv")
		main.world.get_node("Actors").add_child(car)
		car.global_transform = Transform3D(Basis(Vector3.UP, yaw + PI), at + Vector3.UP * 0.9)
		await _frames(4)
		main.controller.try_enter_vehicle()
	main.map.mark(Vector2(float(w[5]), float(w[6])))
	if "map" in w:
		main.map.toggle()
		main.map._mid = Vector2(at.x, at.z).lerp(Vector2(float(w[5]), float(w[6])), 0.5)
		main.map._zoom = float(w[w.size() - 1])
	await _frames(40)
	await _shot("mini_" + w[1])
	if "map" in w:
		main.map.close()
	if "car" in w:
		main.controller.try_exit_vehicle()
	st.hud.waypoint = Vector3.INF

func _fall(st: Story, w: PackedStringArray) -> void:
	var at := Vector3(float(w[1]), 0.1, float(w[2]))
	var yaw := deg_to_rad(float(w[3]))
	var ahead := Vector3.FORWARD.rotated(Vector3.UP, yaw)
	var side := ahead.cross(Vector3.UP)
	st.stage.bring(at)
	st.player.teleport(at, yaw)
	main.rig.yaw = yaw
	main.show_hud_parts(false)
	await _frames(30)
	var cam := Camera3D.new()
	main.add_child(cam)
	cam.fov = 60
	cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	for how: String in ["kill", "hurl", "back"]:
		var q: CharacterPawn = main.population.spawn_person("male_adult_06" if how != "back" else "business_female_01", at + ahead * 6.0, yaw + (PI if how != "back" else 0.0))
		main.population.peds.erase(q)
		await _frames(10)
		cam.make_current()
		if how == "kill":
			q.health.apply_damage(DamageEvent.make(900.0, DamageEvent.Type.MELEE, st.player, q.global_position + Vector3.UP * 1.4, ahead * 9.0))
		else:
			q.fall(ahead * 5.0 + side * 4.0 + Vector3.UP * 3.0, q.global_position + Vector3.UP * 1.3, st.player)
		for i in 12 if how == "kill" else 26:
			await _frames(3)
			var see: Vector3 = q.ragdoll._hips.origin if q.ragdoll != null and q.ragdoll.down() else q.global_position + Vector3.UP * 0.8
			cam.global_position = see - ahead * 2.6 + side * 1.2 + Vector3.UP * 1.0
			cam.look_at(see)
			if how == "kill" or i % 2 == 1:
				await _shot("%s_%02d" % [how, i])
		q.queue_free()
	cam.queue_free()
	main.show_hud_parts(true)

func _hold(st: Story, w: PackedStringArray) -> void:
	var at := Vector3(float(w[1]), 0.1, float(w[2]))
	var yaw := deg_to_rad(float(w[3]))
	var ahead := Vector3.FORWARD.rotated(Vector3.UP, yaw)
	st.stage.bring(at)
	st.player.teleport(at, yaw)
	main.rig.yaw = yaw
	await _frames(40)
	var q: CharacterPawn = main.population.spawn_person("male_adult_06", at + ahead * 6.0, yaw + PI)
	main.population.peds.erase(q)
	await _frames(10)
	st.player.powers.select(&"telekinesis")
	st.player.weapons.select_slot(0) if st.player.weapons.has_method("select_slot") else null
	Input.action_press(&"aim")
	await _frames(20)
	var to_him: Vector3 = q.global_position - main.rig.camera.global_position
	main.rig.yaw = atan2(-to_him.x, -to_him.z)
	await _frames(4)
	Input.action_press(&"fire")
	await _frames(3)
	Input.action_release(&"fire")
	for k in 40:
		await _frames(4)
		if k > 16 and k < 28:
			main.rig.yaw -= 0.05
		if k == 30:
			Input.action_press(&"fire")
		if k == 31:
			Input.action_release(&"fire")
		if k % 3 == 2:
			await _shot("hold_%02d" % k)
	Input.action_release(&"aim")

func _hunt(st: Story, w: PackedStringArray) -> void:
	var h := st.hunt
	var at := Vector3(float(w[1]), 0.1, float(w[2]))
	var yaw := deg_to_rad(float(w[3]))
	var ahead := Vector3.FORWARD.rotated(Vector3.UP, yaw)
	st.on_hold = false
	st.player.health.invulnerable = true
	st.daylight.set_mood(w[4] if w.size() > 4 else "day", 0.01)
	st.stage.bring(at)
	st.player.teleport(at, yaw)
	main.rig.yaw = yaw
	await _frames(40)
	var q: CharacterPawn = main.population.spawn_person("female_adult_09", at + ahead * 6.5 + Vector3(0, 0, 1), yaw + PI)
	await _frames(20)
	h.shown()
	await _frames(35)
	await _shot("1_call")
	q.queue_free()
	h.last = at
	h.raise()
	h._due.clear()
	for i in 2:
		h.collector("b", at + ahead * (9.0 + i) + ahead.cross(Vector3.UP) * (i * 3.0 - 1.5))
	await _frames(50)
	await _shot("2_men")
	await _frames(40)
	await _shot("3_fight")
	for m in h.men:
		m.queue_free()
	h.men.clear()
	h.level = 2
	h._due.clear()
	for i in 40:
		if h.send_car(["b", "b", "a"]):
			break
		await _frames(1)
	for i in 900:
		await _frames(1)
		h.lost = 0.0
		if h.cars.is_empty():
			break
		var c: VehiclePawn = h.cars[0].car
		main.rig.yaw = atan2(at.x - c.global_position.x, at.z - c.global_position.z)
		if c.global_position.distance_to(at) < 24.0 and i % 14 == 0:
			await _shot("4_car_%03d" % i)
	await _frames(25)
	await _shot("5_out")
	for m in h.men:
		m.global_position += ahead * 60.0
	h._seen = 0.0
	h.lost = 14.0
	await _frames(3)
	await _shot("6_search")
	main.map.toggle()
	await _frames(3)
	await _shot("7_map")
	main.map.close()
	for m in h.men:
		m.queue_free()
	h.men.clear()
	h.level = 3
	main.rig.yaw = yaw
	h.collector("x", at + ahead * 8.0)
	await _frames(45)
	await _shot("8_boss")
	h.call_off()
	st.on_hold = true

func _spin(st: Story, w: PackedStringArray) -> void:
	var at := Vector3(float(w[1]), float(w[2]), float(w[3]))
	st.stage.bring(at)
	st.player.teleport(at)
	await _frames(12)
	for i in 8:
		main.rig.yaw = i * TAU / 8.0
		main.rig.pitch = [-0.2, 0.3, -0.9, 0.0][i % 4]
		await _frames(3)
		await _shot("spin_%s_%d" % [w[2], i])

func _do(st: Story, w: PackedStringArray) -> void:
	var word := " ".join(w.slice(3))
	var found: Array = PastimePlaces.all().filter(func(e: Dictionary) -> bool: return String(e.text).contains(word))
	if w[1] == "home":
		_go_to(st, &"flat")
		if word.begins_with("sit"):   # out on the terrace
			st.player.teleport(Stairwell.chairs()[0][0] + Vector3(2.5, 0.05, 0.4))
		await _frames(5)
		found = st.pastimes._at_home(st.player.global_position).filter(func(e: Dictionary) -> bool: return e.text.contains(word))
	if found.size() > 1:   # the nearest to the middle of the city: always the same one
		found.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.pos.length() < b.pos.length())
	if found.is_empty():
		push_error("nothing: " + word)
		return
	var e: Dictionary = found[int(w[2])]
	st.player.teleport(e.pos + Vector3.UP * 0.05, e.yaw)
	if main.streamer != null:
		main.streamer.prime()
	await _frames(25)
	main.rig.yaw = e.yaw
	main.rig.pitch = -0.1
	await _frames(12)
	await _shot("do_%s_before" % w[1])
	if e.do == &"order":
		var t: Dictionary = PastimePlaces.menus()[e.menu].things[1]
		st.pastimes._buy(e, t)
		e = st.pastimes._next
		st.pastimes._next = {}
	st.pastimes.begin(e)
	for i in 400:
		await _frames(1)
		if e.has("seat") and i % 5 == 0 and i < 60:
			await _shot("do_%s_way%02d" % [w[1], i])
		if st.pastimes.phase == &"do":
			break
	for i in 9 if e.do == &"path" else 6:
		main.rig.yaw = st.player.rotation.y + (0.9 if e.do == &"path" else 0.5 + i * 0.5)
		main.rig.pitch = -0.12
		await _frames(6)
		st.pastimes.hit()
		await _frames(7 + i * 2)
		await _shot("do_%s_%d" % [w[1], i])
	st.pastimes.quit()

func _fly(st: Story, w: PackedStringArray) -> void:
	_go_to(st, StringName(w[1]))
	await _frames(20)
	st.stage.fly(Places.pos(StringName(w[2])), Places.yaw(StringName(w[2])))
	for i in 16:
		await _frames(9)
		await _shot("fly_%s_%s_%02d" % [w[1], w[2], i])

func _scene(st: Story, w: PackedStringArray) -> void:
	var m: Dictionary = StoryBook.main().filter(func(x: Dictionary) -> bool: return x.id == w[1])[0]
	var from := int(w[2])
	st.profile.flags.erase("ordinary")
	for f in w.slice(4):
		st.profile.set_flag(f)
	_go_to(st, MissionRunner._place_before(m, from))
	st.runner.start(m, from)
	for i in (int(w[3]) if w.size() > 3 else 8):
		await _until(func() -> bool: return st.stage.playing and st.stage._wait < 0.0 and st.romance.ui.text != "")
		await _frames(14)
		await _shot("%s_%s_%02d" % [w[1], w[2], i])
		if not st.stage.playing:
			break
		st.stage.choose(0)
	st.runner.abort()

func _told(st: Story, w: PackedStringArray) -> void:
	var m: Dictionary = StoryBook.main().filter(func(x: Dictionary) -> bool: return x.id == w[1])[0]
	st.profile.flags.erase("ordinary")
	for f in w.slice(3):
		st.profile.set_flag(f)
	_go_to(st, MissionRunner._place_before(m, int(w[2])))
	st.runner.start(m, int(w[2]))
	var n := 0
	for i in 40:
		await _until(func() -> bool: return not st.runner.active() or st.stage.playing and st.stage._wait < 0.0 and st.romance.ui.text != "")
		if not st.stage.playing:
			break
		if st.romance.ui.speaker == "":
			var line := st.romance.ui.text
			st.stage._spoken = false   # the voice runs in real time, the pictures don't
			for t: int in [22, 60, 60]:
				if st.romance.ui.text == line:
					await _frames(t)
					_n += 1
					await _shot("%s_%s_%d_%03d" % [w[1], w[2], n, _n])
			n += 1
		st.stage.choose(0)
		await _frames(2)
	st.runner.abort()

func _watch(st: Story, w: PackedStringArray) -> void:
	for f in w.slice(5):
		st.profile.set_flag(f)
	var m: Dictionary = StoryBook.main().filter(func(x: Dictionary) -> bool: return x.id == w[1])[0]
	_go_to(st, MissionRunner._place_before(m, int(w[2])))
	st.runner.start(m, int(w[2]))
	for i in int(w[3]):
		await _frames(int(w[4]))
		print("watch %d: %s step %d flying=%s playing=%s glide=%.1f line=%s" % [i, st.runner.phase, st.runner.index, st.stage.flying(), st.stage.playing, main.rig.gliding(), st.romance.ui.text.left(40)])
		await _shot("%s_%s_%03d" % [w[1], w[2], i])
		if st.stage.playing and not st.stage._options.is_empty():
			st.stage.choose(0)
	st.runner.abort()

func _date(st: Story, w: PackedStringArray) -> void:
	var r := st.romance
	st.daylight.set_mood("night", 0.01)
	_go_to(st, &"park")
	var id := StringName(w[1])
	r.rel(id).love = 45.0
	r.rel(id).scene = 2
	var p := r.appear(id, {pos = main.player.global_position + Vector3(1.5, 0, 0), yaw = 0.0, clips = ["idle_neutral_01"], role = &"", hold = &""})
	r.start_talk(id)
	await _frames(25)
	await _shot("date_%s_talk" % w[1])
	r.stop_talk()
	r.start_date(id, &"park")
	main.player.teleport(r.date.seats[2] + Vector3.UP * 0.1, 0.0)
	p.teleport(r.date.seats[2] + Vector3(1, 0.1, 0), 0.0)
	await _until(func() -> bool: return r._seated)
	for i in 3:
		await _frames(25)
		await _shot("date_%s_bench%d" % [w[1], i])

func _play(st: Story, a: String) -> void:
	var m: Dictionary = StoryBook.parse("=== shot | Shot | home\n> %s | Shot" % a)[0]
	var s: Dictionary = m.steps[0]
	var r := st.runner
	var at := Places.pos(s.at)
	_go_to(st, s.at)
	for n: String in s.args:
		if Cast.has(StringName(n)):
			r.actor(StringName(n), at + Vector3.FORWARD.rotated(Vector3.UP, Places.yaw(s.at)) * 1.5)
	r.mission = m
	r.index = -1
	r._advance()
	_n += 1
	var id := "%d_%s" % [_n, "_".join(s.args.slice(1))]
	await _until(func() -> bool: return r._work != null)
	await _frames(4)   # let the fades and first clips pass
	for beat in 2:
		for want: float in [0.8, 0.5, 0.27]:
			await _until(func() -> bool: return r.hud.ring >= 0.0 and r.hud.ring <= want and r.hud.ring > want - 0.2)
			await _shot("%s_%d_%d" % [id, beat, 9 - int(want * 10)])
		r.press(0.25)
		for k in 2:
			var left: float = float(Handwork.RESTS[r._work.kind]) * (0.7 - 0.4 * k)
			await _until(func() -> bool: return r._work == null or r._work._rest <= left)
			await _shot("%s_%d_%d" % [id, beat, 10 + k])
	r.abort()

func _until(ok: Callable) -> void:
	var n := 0
	while not ok.call() and n < 500:
		n += 1
		await get_tree().process_frame

## What there is to do in the country: out KIND PLACE X Z [@HOUR] : he goes there, does it, and is seen from round him.
func _out(st: Story, w: PackedStringArray) -> void:
	var kind := StringName(w[1])
	var at: Vector3 = Outdoors.place(StringName(w[2])).at(Vector3(float(w[3]), 0, float(w[4])))
	if w.size() > 5:
		st.daylight.go_to(float(w[5].trim_prefix("@")), 0.01)
	st.player.teleport(at + Vector3.UP * 0.1)
	st.player.health.invulnerable = true
	st.profile.money = 100
	main.streamer.prime()
	await _frames(40)
	var o: Outdoors = st.pastimes.outdoors
	if kind == &"tin":
		for n in Outdoors.TINS.size():
			if Outdoors.TINS[n][0] == StringName(w[2]):
				st.profile.country["tins"] = n
		await _frames(25)
	var found: Array = (o.offers() + PastimePlaces.all()).filter(func(e: Dictionary) -> bool: return e.do == kind)
	found.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.pos.distance_to(at) < b.pos.distance_to(at))
	if found.is_empty():
		push_error("nothing: " + String(kind))
		return
	var e: Dictionary = found[0]
	st.player.teleport(e.pos + Vector3.UP * 0.05, e.yaw)
	main.rig.yaw = float(e.yaw) + 0.6
	main.rig.pitch = -0.12
	await _frames(8)
	await _shot("out_%s_before" % kind)
	st.pastimes.begin(e)
	for i in 160:
		await _frames(1)
		if st.pastimes.phase == &"do":
			break
	var moves := kind == &"horse" or kind == &"boat"
	for i in 6:
		main.rig.yaw = st.player.rotation.y + (0.5 + i * 0.75 if not moves else [1.4, 1.4, 1.2, 0.0, 0.5, 2.6][i])
		main.rig.pitch = -0.1
		if moves:
			await _frames(9 if i < 2 else 26)
			if i >= 1:
				Input.action_press("move_forward")
				main.rig.yaw = main.rig.yaw if kind == &"boat" else st.player.rotation.y + [0.0, 0.0, 0.3, 0.0, 0.3, 0.0][i]
				if i == 3:
					Input.action_press("sprint")
		else:
			if i != 1:
				st.pastimes.hit()
			await _frames(9 + i * 4)
		if moves and i >= 3:   # from the side
			main.rig.yaw = st.player.rotation.y + 1.35
			await _frames(2)
		await _shot("out_%s_%d" % [kind, i])
	Input.action_release("move_forward")
	Input.action_release("sprint")
	st.pastimes.quit()
	if kind == &"photo":
		o.album.toggle()
		await _frames(4)
		await _shot("out_album")
		o.album.toggle()

## A course: course ID : its first gates, from behind whoever goes round it.
func _course(st: Story, w: PackedStringArray) -> void:
	var id := StringName(w[1])
	var o: Outdoors = st.pastimes.outdoors
	var c: Dictionary = Course.ALL[id]
	var s: Vector2 = c.start
	var first: Vector2 = Course.points(id)[0]
	var yaw := atan2(s.x - first.x, s.y - first.y)
	st.player.teleport(Vector3(s.x, main.country.ground(Vector3(s.x, 0, s.y)) + 0.1, s.y), yaw)
	main.streamer.prime()
	await _frames(30)
	main.rig.yaw = yaw
	main.rig.pitch = -0.12
	await _frames(20)
	await _shot("course_%s_board" % id)
	var p := st.player.global_position
	if c.how == &"horse":
		var h := Animal.make(&"horse", main.country)
		main.country.wildlife.add_child(h)
		h.global_position = p
		h.rotation.y = yaw
		o.take(h)
		st.pastimes.begin({pos = p + h.global_basis.x, yaw = yaw, text = "", do = &"horse", horse = h})
	elif c.how == &"boat":
		var b := Boat.make(&"motor", main.country.terrain)
		b.set_meta(&"berth", 1)
		o.actors.add_child(b)
		b.global_position = Vector3(p.x, Land.WATER, p.z)
		b.rotation.y = yaw
		o.boats.append(b)
		st.pastimes.begin({pos = p, yaw = yaw, text = "", do = &"boat", boat = b})
	else:
		var car := CarModel.make(&"sedan")
		main.world.get_node("Actors").add_child(car)
		car.global_transform = Transform3D(Basis(Vector3.UP, yaw + PI), p + Vector3.UP * 0.5)
		await _frames(10)
		st.controller.try_enter_vehicle()
	await _frames(60)
	main.rig.yaw = yaw
	await _shot("course_%s_0" % id)
	o.course.begin(c.how)
	Input.action_press("move_forward")
	Input.action_press("accelerate")
	Input.action_press("sprint")
	for i in 3:
		await _frames(24)
		await _shot("course_%s_%d" % [id, i + 1])
	for a: String in ["move_forward", "accelerate", "sprint"]:
		Input.action_release(a)
	o.course.stop()
	if st.pastimes.active():
		st.pastimes.quit()

func _wear(st: Story, w: PackedStringArray) -> void:
	var p: CharacterPawn = main.player
	if st.show_hud.is_valid():
		st.show_hud.call(false)
	_go_to(st, &"gym")
	await _frames(20)
	var cam := Camera3D.new()
	main.add_child(cam)
	for i in range(1, w.size()):
		var wear := {}
		for s: String in w[i].split(","):
			if s != "-":
				wear[s.get_slice(":", 0)] = s.get_slice(":", 1)
		Look.put_on(p, wear)
		var f := -p.global_basis.z
		var side := p.global_basis.x
		cam.fov = 40.0
		cam.make_current()
		for v: Array in [["all", f * 3.4 + side * 0.8 + Vector3.UP * 1.3, 1.0], ["face", f * 0.75 + side * 0.35 + Vector3.UP * 1.75, 1.68], ["feet", f * 0.7 + side * 0.6 + Vector3.UP * 0.55, 0.12], ["back", f * -2.2 + side * 0.9 + Vector3.UP * 1.6, 1.1]]:
			cam.global_position = p.global_position + v[1]
			cam.look_at(p.global_position + Vector3.UP * float(v[2]))
			await _frames(3)
			await _shot("wear_%d_%s" % [i, v[0]])

func _flat(st: Story, w: PackedStringArray) -> void:
	for id: String in FlatThings.BIG + FlatThings.SMALL + ["kite", "dance", "paint_blue"]:
		st.own_life.gets(StringName(id))
	st.profile.life["plant"] = {size = 0.6}
	for k: String in Outdoors.ALBUM:
		st.profile.country.get_or_add("album", {})[k] = 3
	if w.size() > 2:
		st.profile.life["walls"] = w[2]
	st.profile.changed.emit()
	_go_to(st, &"flat")
	await _frames(30)
	if w[1] == "-":
		var cam := Camera3D.new()
		main.add_child(cam)
		cam.fov = 75.0
		cam.make_current()
		for v: Array in [["a", Vector3(3.2, 1.9, -2.6), Vector3(-3.6, 0.8, 1.6)], ["b", Vector3(-1.0, 1.7, 2.8), Vector3(0.8, 0.9, -3.2)], ["c", Vector3(-2.0, 1.7, -2.6), Vector3(3.6, 0.9, 1.6)], ["d", Vector3(-1.4, 1.7, 0.4), Vector3(-4.4, 1.3, -1.0)]]:
			cam.global_position = Flat.ORIGIN + v[1]
			cam.look_at(Flat.ORIGIN + v[2])
			await _frames(4)
			await _shot("flat_" + v[0])
		cam.queue_free()
		return
	st.pastimes.quit()
	main.rig.camera.make_current()
	var e: Dictionary = st.own_life.at_home().filter(func(x: Dictionary) -> bool: return x.do == StringName(w[1]))[0]
	st.pastimes.begin(e)
	for i in 200:
		await _frames(1)
		if st.pastimes.phase == &"do":
			break
	for i in 6:
		if st.pastimes.active() and w[1] != "dress":
			st.pastimes.hit()
		if w[1] == "dress":
			st.own_life._part("closet")["top:check"] = true
			st.pastimes.activity.change(1)
		if i > 0:
			main.rig.yaw = st.player.rotation.y + [0.0, 2.6, 1.6, -1.6, 2.2, 3.1][i]
			main.rig.pitch = -0.15
		await _frames([8, 14, 22, 30, 50, 60][i])
		await _shot("flat_%s_%d" % [w[1], i])

## cars [spray]: the ones for sale, and a new colour
func _cars(st: Story, w: PackedStringArray) -> void:
	st.profile.pay(3000)
	var g := st.own_life.garage
	var v: Venues = Garage.stations()[0]
	st.player.teleport(v.at(Garage.LOT + Vector3(9, 0, 6)), v.yaw(270.0))
	await _frames(90)
	for i in 200:
		if not g.lot.is_empty():
			break
		await _frames(2)
	await _frames(40)
	main.rig.yaw = st.player.rotation.y
	main.rig.pitch = -0.2
	await _frames(20)
	await _shot("cars_row")
	st.player.teleport(v.at(Garage.LOT + Vector3(3.4, 0, Garage.GAP * 2)), v.yaw(270.0))
	main.rig.yaw = st.player.rotation.y
	await _frames(20)
	await _shot("cars_near")
	await _frames(100)
	g.look_at(2)
	await _frames(60)
	await _shot("cars_deal")
	g.buy(2, 100)
	st.stage.stop()
	await _frames(10)
	if w.size() < 2:
		return
	g._spray(Garage.COLOURS.yellow)
	st.pastimes.begin(st.pastimes._next)
	for i in 200:
		await _frames(1)
		if st.pastimes.phase == &"do":
			break
	for i in 5:
		st.pastimes.hit()
		await _frames([45, 60, 80, 85, 80][i])
		main.rig.yaw = st.player.rotation.y + [0.9, -0.9, 0.6, 2.2, 0.0][i]
		await _frames(3)
		await _shot("cars_spray_%d" % i)

## ring WHO: she rings, he answers; then she is up in his flat
func _ring(st: Story, id: StringName) -> void:
	st.romance.rel(id).scene = 3
	st.romance.rel(id).love = 55.0
	var ph := st.own_life.phone
	st.player.teleport(Stairwell.doorstep() + Vector3.UP * 0.1)
	await _frames(60)
	ph.ring(id, &"visit")
	await _frames(30)
	await _shot("ring_a")
	ph.answer()
	await _frames(80)
	await _shot("ring_b")
	st.stage.stop()
	ph.comes_over(id)
	for i in 100:
		await _frames(2)
		if st.romance.her_pawn(id) != null and Flat.inside(st.romance.her_pawn(id).global_position):
			break
	st.player.teleport(Flat.mark(&"door")[0], Flat.mark(&"door")[1])
	main.rig.yaw = 1.95
	main.rig.pitch = -0.15
	await _frames(70)
	await _shot("ring_c")
	st.romance.start_talk(id)
	await _frames(50)
	await _shot("ring_e")
	st.romance.stop_talk()
	st.own_life.gets(&"guitar")
	await _frames(100)
	var e: Dictionary = st.own_life.at_home().filter(func(x: Dictionary) -> bool: return x.do == &"guitar")[0]
	st.pastimes.begin(e)
	await _frames(150)
	st.own_life.pleased(&"song")
	main.rig.yaw = st.player.rotation.y + 2.6
	await _frames(40)
	await _shot("ring_d")
