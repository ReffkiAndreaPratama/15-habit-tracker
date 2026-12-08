extends Node

## Headless smoke test for the Habit Tracker.
##   Godot --headless --path . res://tests/smoke.tscn

const TODAY := "2026-03-15"

var failures: Array[String] = []
var checks := 0
var game: HabitGame = null
var _phase := 0
var _proc_before := 0
var _draw_before := 0


func _ready() -> void:
	var packed := load("res://scenes/main.tscn")
	if packed == null:
		_fail("could not load main.tscn")
		_phase = 99
		_finish()
		return
	add_child(packed.instantiate())


func _process(_delta: float) -> void:
	match _phase:
		0:
			_boot()
		1:
			_phase = 3
			_check(game.process_count > _proc_before, "process loop runs (%d -> %d)" % [_proc_before, game.process_count])
			_check(game.draw_count > _draw_before, "screen repaints every frame (%d -> %d)" % [_draw_before, game.draw_count])
			_finish()
		3, 99:
			return


func _boot() -> void:
	game = get_node_or_null("Main/Game") as HabitGame
	if game == null:
		_phase = 99
		_fail("scene node missing")
		_finish()
		return

	_check(game.core.habits.size() >= 3, "habits exist at boot (%d)" % game.core.habits.size())
	_check(game.today_str.length() == 10, "today string resolved (%s)" % game.today_str)

	_test_toggle_and_streaks()
	_test_week_scores()
	_test_date_math()
	_test_persistence_round_trip()
	_test_seed_demo()
	_test_game_actions(game)

	_proc_before = game.process_count
	_draw_before = game.draw_count
	_phase = 1


func _fresh_core() -> HabitCore:
	return HabitCore.new()


func _test_toggle_and_streaks() -> void:
	var core := _fresh_core()
	var habit := core.add_habit("Test habit", 7, 0, TODAY)
	var id := int(habit["id"])

	_check(not core.is_done(id, TODAY), "not done before any check-in")
	_check(core.toggle(id, TODAY), "toggling today on returns true")
	_check(core.is_done(id, TODAY), "today is done after toggle")
	_check(not core.toggle(id, TODAY), "toggling again turns it off")
	_check(not core.is_done(id, TODAY), "today is off again")

	for offset in [0, 1, 2, 4]:
		core.mark(id, HabitCore.date_from_offset(TODAY, -offset), true)
	_check(core.current_streak(id, TODAY) == 3,
		"streak stops at the gap (got %d)" % core.current_streak(id, TODAY))
	_check(core.longest_streak(id) == 3, "longest streak is 3 (got %d)" % core.longest_streak(id))

	core.mark(id, TODAY, false)
	_check(core.current_streak(id, TODAY) == 2,
		"streak survives on yesterday when today is pending (got %d)" % core.current_streak(id, TODAY))

	core.mark(id, HabitCore.date_from_offset(TODAY, -1), false)
	_check(core.current_streak(id, TODAY) == 0, "streak dies when yesterday is missing")


func _test_week_scores() -> void:
	var core := _fresh_core()
	var habit := core.add_habit("Gym", 4, 1, TODAY)
	var id := int(habit["id"])
	_check(core.week_score(id, TODAY) == 0.0, "week score starts at 0")
	core.mark(id, HabitCore.date_from_offset(TODAY, -10), true)  # outside the week
	_check(core.week_score(id, TODAY) == 0.0, "old check-ins don't count this week")
	for offset in [0, 1]:
		core.mark(id, HabitCore.date_from_offset(TODAY, -offset), true)
	_check(absf(core.week_score(id, TODAY) - 0.5) < 0.001, "2 of 4 target = 50%%")
	for offset in [2, 3, 4]:
		core.mark(id, HabitCore.date_from_offset(TODAY, -offset), true)
	_check(absf(core.week_score(id, TODAY) - 1.0) < 0.001, "week score caps at 100%%")

	var other := core.add_habit("Read", 7, 0, TODAY)
	core.mark(int(other["id"]), TODAY, true)
	var overall := core.overall_week_score(TODAY)
	_check(overall > 0.5 and overall < 0.65, "overall week score averages habits (%.2f)" % overall)


func _test_date_math() -> void:
	_check(HabitCore.date_from_offset("2026-03-01", -1) == "2026-02-28", "month boundary backwards")
	_check(HabitCore.date_from_offset("2026-01-01", -1) == "2025-12-31", "year boundary backwards")
	_check(HabitCore.date_from_offset("2026-03-15", 1) == "2026-03-16", "simple forward step")
	_check(HabitCore.day_index("2026-03-16") - HabitCore.day_index("2026-03-15") == 1, "day indices differ by one")


func _test_persistence_round_trip() -> void:
	var core := _fresh_core()
	var habit := core.add_habit("Persist me", 3, 5, TODAY)
	core.mark(int(habit["id"]), TODAY, true)
	var snapshot := core.to_dict()

	var restored := _fresh_core()
	restored.from_dict(snapshot)
	_check(restored.habits.size() == 1, "round-trip keeps the habit")
	_check(restored.is_done(int(habit["id"]), TODAY), "round-trip keeps completions")
	_check(str(restored.habits[0]["name"]) == "Persist me", "round-trip keeps the name")


func _test_seed_demo() -> void:
	var core := _fresh_core()
	core.seed_demo(TODAY)
	_check(core.habits.size() == 3, "demo seeds three habits")
	var read := core.habits[0]
	_check(core.current_streak(int(read["id"]), TODAY) == 4,
		"demo reading streak is 4 (got %d)" % core.current_streak(int(read["id"]), TODAY))
	_check(core.longest_streak(int(read["id"])) == 4, "demo best streak is 4")
	_check(core.total_completions(int(read["id"])) == 7, "demo reading has 7 check-ins")


func _test_game_actions(g: HabitGame) -> void:
	var first_id := int(g.core.habits[0]["id"])
	var was_done := g.core.is_done(first_id, g.today_str)
	var before := g.toggles_made
	var now_done := g.toggle_today(first_id)
	_check(now_done != was_done, "game toggle flips today's state")
	_check(g.toggles_made == before + 1, "toggle counter advances")
	_check(g.core.is_done(first_id, g.today_str) == now_done, "core state matches toggle result")

	var count_before := g.core.habits.size()
	var added := g.add_next_template()
	if not added.is_empty():
		_check(g.core.habits.size() == count_before + 1, "template habit added")
		_check(g.selected_id == int(added["id"]), "new habit becomes selected")
	else:
		_check(g.status_text != "", "status explains when templates run out (%s)" % g.status_text)

	g.select_habit(first_id)
	g.core.set_target(first_id, 7)
	g.adjust_target(1)
	_check(int(g.core.find_habit(first_id)["target"]) == 7, "target clamps at 7")
	g.adjust_target(-10)
	_check(int(g.core.find_habit(first_id)["target"]) == 1, "target clamps at 1")

	var size_before := g.core.habits.size()
	_check(g.delete_selected(), "deleting the selected habit works")
	_check(g.core.habits.size() == size_before - 1, "habit count dropped")
	_check(g.selected_id == -1, "selection cleared after delete")


# ------------------------------------------------------------------ harness

func _check(cond: bool, label: String) -> void:
	checks += 1
	if not cond:
		failures.append(label)
		print("FAIL  ", label)
	else:
		print("ok    ", label)


func _fail(label: String) -> void:
	failures.append(label)
	print("FAIL  ", label)


func _finish() -> void:
	_phase = 99
	print("")
	if failures.is_empty():
		print("SMOKE TEST PASSED  (%d checks)" % checks)
	else:
		print("SMOKE TEST FAILED  (%d/%d checks failed)" % [failures.size(), checks])
		for f in failures:
			print("  - ", f)
	get_tree().quit(0 if failures.is_empty() else 1)
