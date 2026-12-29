class_name Graphics
extends RefCounted
## How rich the picture is (Settings "picture"). LIGHT is for the laptop (Mobile renderer, D-13),
## FINE the same with smoother edges and further shadows, ULTRA the Forward+ renderer with
## reflections, soft shade in corners, light thrown back by what is near, and haze: for a PC with a real graphics
## card. Another renderer needs a new start: the game does that by itself (`start_again`), and writes
## override.cfg, which Godot reads first thing, only once Ultra has run well for a while. So a PC
## that can't do it is back to normal the next time.

enum { LIGHT, FINE, ULTRA }
const NAMES := ["Light (laptop)", "Fine", "Ultra (strong PC)"]
const OVERRIDE := "res://override.cfg"
const SURE := 20.0             ## s of running before Ultra is kept for the next start

static func level() -> int:
	return clampi(int(Settings.get_value("picture")), LIGHT, ULTRA)

static func rich() -> bool:
	return RenderingServer.get_current_rendering_method() == "forward_plus"

static func needs_restart() -> bool:
	return DisplayServer.get_name() != "headless" and (level() == ULTRA) != rich()

## Everything that can change while the game runs. Without Forward+ ULTRA looks like FINE.
static func apply(view: Viewport, env: Environment, sun: DirectionalLight3D) -> void:
	var fine := level() >= FINE
	var ultra := rich() and level() == ULTRA
	view.msaa_3d = Viewport.MSAA_4X if ultra else (Viewport.MSAA_2X if fine else Viewport.MSAA_DISABLED)
	view.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED if fine else Viewport.SCREEN_SPACE_AA_FXAA
	view.positional_shadow_atlas_size = 4096 if fine else 2048
	RenderingServer.directional_shadow_atlas_set_size(8192 if ultra else (4096 if fine else 2048), true)
	if sun != null:
		sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS if fine else DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
		sun.directional_shadow_max_distance = 320.0 if ultra else (180.0 if fine else 110.0)
		sun.directional_shadow_blend_splits = fine
	if env == null:
		return
	env.ssao_enabled = ultra
	env.ssao_radius = 1.6
	env.ssao_intensity = 2.2
	env.ssil_enabled = ultra
	env.ssil_intensity = 0.7
	env.ssr_enabled = ultra
	env.ssr_max_steps = 48
	env.volumetric_fog_enabled = ultra
	env.volumetric_fog_density = 0.0016
	env.volumetric_fog_length = 160.0
	env.volumetric_fog_sky_affect = 0.0

## The renderer is chosen before the first frame: when the game ends now, it starts again with the other.
static func start_again() -> void:
	if level() != ULTRA:
		forget()
	OS.set_restart_on_exit(true, args_for(OS.get_cmdline_args(), OS.get_cmdline_user_args(), level() == ULTRA))

static func args_for(engine: PackedStringArray, user: PackedStringArray, ultra: bool) -> PackedStringArray:
	var out := PackedStringArray()
	var skip := false
	for a in engine:
		if skip:
			skip = false
		elif a == "--rendering-method":
			skip = true
		elif a == "--" or a == "++":
			break
		else:
			out.append(a)
	out.append_array(["--rendering-method", "forward_plus" if ultra else "mobile"])
	if not user.is_empty():
		out.append("--")
		out.append_array(user)
	return out

## Ultra has run for a while: from now on it starts that way.
static func keep() -> void:
	if not rich() or level() != ULTRA or FileAccess.file_exists(OVERRIDE):
		return
	var f := FileAccess.open(OVERRIDE, FileAccess.WRITE)
	if f != null:
		f.store_string("; Written by the game (Settings, Picture: Ultra). Delete it to go back.\n[rendering]\n\nrenderer/rendering_method=\"forward_plus\"\n")

static func forget() -> void:
	if FileAccess.file_exists(OVERRIDE):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(OVERRIDE))
