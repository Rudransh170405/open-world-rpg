extends TestCase
## The picture setting: what a new start is given, and what each level switches on.

func test_restart_arguments() -> bool:
	var a := Graphics.args_for(PackedStringArray(["--path", "x", "--rendering-method", "mobile"]), PackedStringArray(["--peds=10"]), true)
	assert_eq(Array(a), ["--path", "x", "--rendering-method", "forward_plus", "--", "--peds=10"], "Ultra")
	a = Graphics.args_for(PackedStringArray(["--rendering-method", "forward_plus", "--fullscreen"]), PackedStringArray(), false)
	assert_eq(Array(a), ["--fullscreen", "--rendering-method", "mobile"], "and back")
	return true

func test_levels() -> bool:
	var was: Variant = Settings.get_value("picture")
	var view := SubViewport.new()
	var env := Environment.new()
	var sun := DirectionalLight3D.new()
	var far := 0.0
	for l in 3:
		Settings.values.picture = l
		Graphics.apply(view, env, sun)
		assert_true(sun.directional_shadow_max_distance > far or l == 2, "%s: shadows reach further" % Graphics.NAMES[l])
		far = sun.directional_shadow_max_distance
		assert_true(not env.ssao_enabled and not env.ssr_enabled, "nothing that needs Forward+ without it")
	Settings.values.picture = 0.0   # as it comes out of the file
	assert_eq(Graphics.level(), Graphics.LIGHT, "the laptop's")
	Settings.values.picture = was
	Graphics.apply(view, env, sun)
	view.free()
	sun.free()
	return true
