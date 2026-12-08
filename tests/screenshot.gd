extends Node

## Captures a real screenshot of the habit tracker home screen.
##   Godot --path . res://tests/screenshot.tscn
## Writes res://docs/screenshot.png and quits.

const OUT := "res://docs/screenshot.png"

var game: HabitGame = null
var _frames := 0
var _setup_done := false


func _ready() -> void:
	var packed := load("res://scenes/main.tscn")
	add_child(packed.instantiate())
	DirAccess.make_dir_recursive_absolute("res://docs")


func _process(_delta: float) -> void:
	game = get_node_or_null("Main/Game") as HabitGame
	if game == null:
		push_error("scene node missing")
		get_tree().quit(1)
		return

	if not _setup_done:
		_setup_done = true
		game.core = HabitCore.new()
		game.core.seed_demo(game.today_str)
		game.selected_id = int(game.core.habits[0]["id"])
		game.status_text = "Tap a circle to check in today"
		game.queue_redraw()
		return

	_frames += 1
	if _frames < 18:
		return

	var img := get_viewport().get_texture().get_image()
	var err := img.save_png(OUT)
	if err != OK:
		push_error("could not save screenshot")
		get_tree().quit(1)
		return
	print("screenshot written: ", OUT, "  (", img.get_width(), "x", img.get_height(), ")")
	get_tree().quit(0)
