extends SceneTree
## Plays parts of the story in the real city and saves pictures, to look at scenes, at the light
## and at the timing-ring work without a GPU. In the cloud container (lavapipe draws the same
## Mobile renderer as the laptop):
##   xvfb-run -a -s "-screen 0 960x540x24" godot --path . --resolution 960x540 \
##       -s tools/dev/story_shots.gd -- OUT_DIR "play 6 catch VASSIL at market" "look park night" ...
## What it can do: tools/dev/shot_work.gd (loaded only once the game's autoloads are there).

func _init() -> void:
	_go.call_deferred()

func _go() -> void:
	var main: Node = (load("res://main.tscn") as PackedScene).instantiate()
	main.set("world_name", "city")
	root.add_child(main)
	var work: Node = (load("res://tools/dev/shot_work.gd") as GDScript).new()
	work.set("main", main)
	root.add_child(work)
