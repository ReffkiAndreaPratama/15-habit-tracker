class_name HabitGame
extends Node2D

## Habit tracker (portrait, touch-first). Draws the whole UI as Canvas items
## with explicit hit-rects: header with weekly progress ring, scrollable habit
## cards (tap the circle to complete today, tap the card for details), a
## detail panel with target editing and delete, and an "add" button that
## cycles through starter templates. State persists to user://habits.json.

const VIEW_W := 540
const VIEW_H := 960

const COLOR_BG := Color("#0d1117")
const COLOR_CARD := Color("#151b24")
const COLOR_CARD_HI := Color("#1d2634")
const COLOR_LINE := Color("#2b3648")
const COLOR_TEXT := Color("#e8eef7")
const COLOR_DIM := Color("#8fa3c0")

const PALETTE: Array[Color] = [
	Color("#5ad1ff"), Color("#3ddc84"), Color("#b197fc"), Color("#ffa94d"),
	Color("#ff8fab"), Color("#63e6be"), Color("#ffd43b"), Color("#74c0fc"),
]

const CARD_TOP := 196
const CARD_H := 104
const CARD_GAP := 12
const DETAIL_H := 168

const SAVE_PATH := "user://habits.json"

var core := HabitCore.new()
var today_str := ""
var selected_id := -1
var draw_count := 0
var process_count := 0
var toggles_made := 0
var status_text := ""

var _scroll := 0.0
var _template_cursor := 0
var _flash := {}

var _add_button_rect := Rect2(16, VIEW_H - 76, VIEW_W - 32, 60)
var _detail_buttons := {}


func _ready() -> void:
	today_str = HabitCore.today_string()
	_load()
	_process(0.0)


func _process(delta: float) -> void:
	process_count += 1
	var fresh := HabitCore.today_string()
	if fresh != today_str:
		today_str = fresh
	for key in _flash.keys():
		_flash[key] = maxf(0.0, float(_flash[key]) - delta * 3.0)
	queue_redraw()


# ------------------------------------------------------------------ actions

func habit_color(habit: Dictionary) -> Color:
	return PALETTE[posmod(int(habit.get("color", 0)), PALETTE.size())]


func toggle_today(id: int) -> bool:
	var done := core.toggle(id, today_str)
	if core.find_habit(id).has("id"):
		toggles_made += 1
		_flash[id] = 1.0
		_save()
	return done


func add_next_template() -> Dictionary:
	var existing := {}
	for habit in core.habits:
		existing[str(habit["name"])] = true
	for attempt in HabitCore.TEMPLATES.size():
		var idx := posmod(_template_cursor, HabitCore.TEMPLATES.size())
		_template_cursor += 1
		var name := str(HabitCore.TEMPLATES[idx]["name"])
		if existing.has(name):
			continue
		var habit := core.add_template(idx, today_str)
		selected_id = int(habit["id"])
		status_text = "Added “%s”" % name
		_save()
		queue_redraw()
		return habit
	status_text = "All templates added — nice going."
	queue_redraw()
	return {}


func select_habit(id: int) -> void:
	selected_id = id if core.find_habit(id).has("id") else -1
	queue_redraw()


func delete_selected() -> bool:
	if selected_id < 0:
		return false
	var gone := core.remove_habit(selected_id)
	if gone:
		status_text = "Habit deleted"
		selected_id = -1
		_save()
		queue_redraw()
	return gone


func adjust_target(delta: int) -> void:
	if selected_id >= 0:
		var habit := core.find_habit(selected_id)
		core.set_target(selected_id, int(habit["target"]) + delta)
		_save()
		queue_redraw()


# ------------------------------------------------------------------ input

func _input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_UP:
			_scroll = maxf(0.0, _scroll - 60.0)
			queue_redraw()
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_scroll = minf(_max_scroll(), _scroll + 60.0)
			queue_redraw()
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			_handle_tap(mb.position)
	elif event is InputEventKey:
		var key := event as InputEventKey
		if key.pressed and not key.echo:
			if key.keycode >= KEY_1 and key.keycode <= KEY_9:
				var idx := int(key.keycode) - int(KEY_1)
				if idx < core.habits.size():
					toggle_today(int(core.habits[idx]["id"]))
			elif key.keycode == KEY_A:
				add_next_template()
			elif key.keycode == KEY_ESCAPE:
				selected_id = -1
				queue_redraw()


func _max_scroll() -> float:
	var content := float(core.habits.size()) * float(CARD_H + CARD_GAP)
	var visible := float(VIEW_H - CARD_TOP - DETAIL_H - 90)
	return maxf(0.0, content - visible)


func _card_rect(index: int) -> Rect2:
	var y := float(CARD_TOP) + float(index) * float(CARD_H + CARD_GAP) - _scroll
	return Rect2(16, y, VIEW_W - 32, CARD_H)


func _circle_center(rect: Rect2) -> Vector2:
	return rect.position + Vector2(48, CARD_H * 0.5)


func _handle_tap(pos: Vector2) -> void:
	if _add_button_rect.has_point(pos):
		add_next_template()
		return
	if selected_id >= 0:
		for action in _detail_buttons.keys():
			var rect: Rect2 = _detail_buttons[action]
			if rect.has_point(pos):
				_detail_action(str(action))
				return
	for i in core.habits.size():
		var rect := _card_rect(i)
		if not rect.has_point(pos):
			continue
		var habit: Dictionary = core.habits[i]
		var id := int(habit["id"])
		if pos.distance_to(_circle_center(rect)) <= 34.0:
			toggle_today(id)
		else:
			select_habit(id)
		return
	selected_id = -1
	queue_redraw()


func _detail_action(action: String) -> void:
	match action:
		"minus":
			adjust_target(-1)
		"plus":
			adjust_target(1)
		"delete":
			delete_selected()


# ------------------------------------------------------------------ drawing

func _draw() -> void:
	draw_count += 1
	draw_rect(Rect2(0, 0, VIEW_W, VIEW_H), COLOR_BG)
	_draw_header()
	_draw_cards()
	if selected_id >= 0 and not core.find_habit(selected_id).is_empty():
		_draw_detail(core.find_habit(selected_id))
	_draw_add_button()
	if status_text != "":
		_label(Vector2(16, VIEW_H - 96), 15, COLOR_DIM, status_text)


func _label(pos: Vector2, size: int, col: Color, text: String, width: float = -1.0) -> void:
	draw_string(ThemeDB.fallback_font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, width, size, col)


func _draw_header() -> void:
	_label(Vector2(20, 52), 34, COLOR_TEXT, "Habits")
	_label(Vector2(20, 84), 16, COLOR_DIM, today_str)

	# Weekly progress ring
	var center := Vector2(76, 148)
	var radius := 40.0
	var score := core.overall_week_score(today_str)
	draw_circle(center, radius + 6, COLOR_CARD)
	draw_arc(center, radius, 0.0, TAU, 48, COLOR_LINE, 8.0, true)
	draw_arc(center, radius, -PI / 2.0, -PI / 2.0 + TAU * score, 48, Color("#3ddc84"), 8.0, true)
	var pct := "%d%%" % int(round(score * 100.0))
	draw_string(ThemeDB.fallback_font, center + Vector2(-24, 7), pct,
		HORIZONTAL_ALIGNMENT_LEFT, -1, 22, COLOR_TEXT)

	var info_x := 150.0
	_label(Vector2(info_x, 122), 17, COLOR_TEXT, "This week: %d%% of targets" % int(round(score * 100.0)))
	_label(Vector2(info_x, 150), 16, COLOR_DIM, "Perfect days (30d): %d" % core.perfect_days(today_str))
	var total_dones := 0
	for habit in core.habits:
		total_dones += core.total_completions(int(habit["id"]))
	_label(Vector2(info_x, 178), 16, COLOR_DIM, "%d check-ins all time" % total_dones)
	draw_line(Vector2(16, CARD_TOP - 14), Vector2(VIEW_W - 16, CARD_TOP - 14), COLOR_LINE, 1.0)


func _draw_cards() -> void:
	# Clip cards to the region between header and detail/add areas.
	draw_rect(Rect2(0, CARD_TOP - 8, VIEW_W, VIEW_H - CARD_TOP - DETAIL_H - 84), Color(0, 0, 0, 0))
	for i in core.habits.size():
		var rect := _card_rect(i)
		if rect.position.y + CARD_H < CARD_TOP - 8 or rect.position.y > VIEW_H - DETAIL_H:
			continue
		_draw_card(core.habits[i], rect)


func _draw_card(habit: Dictionary, rect: Rect2) -> void:
	var id := int(habit["id"])
	var col := habit_color(habit)
	var selected := id == selected_id
	draw_rect(rect, COLOR_CARD_HI if selected else COLOR_CARD)
	draw_rect(rect, col if selected else COLOR_LINE, false, 2.0)

	var center := _circle_center(rect)
	var done_today := core.is_done(id, today_str)
	var flash := float(_flash.get(id, 0.0))
	if flash > 0.0:
		draw_arc(center, 30.0 + (1.0 - flash) * 16.0, 0.0, TAU, 36, Color(col, flash * 0.8), 2.5, true)
	draw_circle(center, 27.0, col.darkened(0.45) if done_today else Color("#10151d"))
	draw_circle(center, 24.0, col if done_today else Color("#10151d"))
	draw_arc(center, 24.0, 0.0, TAU, 36, col, 2.5, true)
	if done_today:
		draw_line(center + Vector2(-11, 0), center + Vector2(-3, 8), Color("#10151d"), 4.0)
		draw_line(center + Vector2(-3, 8), center + Vector2(12, -10), Color("#10151d"), 4.0)

	_label(rect.position + Vector2(96, 42), 21, COLOR_TEXT, str(habit["name"]), VIEW_W - 130.0)
	var streak := core.current_streak(id, today_str)
	var best := core.longest_streak(id)
	_label(rect.position + Vector2(96, 68), 15, COLOR_DIM,
		"%d-day streak · best %d · target %d/wk" % [streak, best, int(habit["target"])])

	# Last-7-days dots, right aligned.
	for offset in range(6, -1, -1):
		var date_str := HabitCore.date_from_offset(today_str, -offset)
		var done := core.is_done(id, date_str)
		var dot_pos := rect.position + Vector2(rect.size.x - 28.0 - float(6 - offset) * 26.0, 34)
		if offset == 0:
			draw_arc(dot_pos, 10.0, 0.0, TAU, 24, COLOR_DIM, 1.5, true)
		draw_circle(dot_pos, 7.0, col if done else Color("#232e3f"))


func _draw_detail(habit: Dictionary) -> void:
	var id := int(habit["id"])
	var col := habit_color(habit)
	var panel := Rect2(16, VIEW_H - DETAIL_H - 92, VIEW_W - 32, DETAIL_H)
	draw_rect(panel, COLOR_CARD)
	draw_rect(panel, col, false, 2.0)
	var streak := core.current_streak(id, today_str)
	var best := core.longest_streak(id)
	var week := core.week_score(id, today_str)
	_label(panel.position + Vector2(16, 34), 20, COLOR_TEXT, str(habit["name"]), VIEW_W - 64.0)
	_label(panel.position + Vector2(16, 60), 15, COLOR_DIM,
		"Streak %d days · best %d · %d total check-ins" % [streak, best, core.total_completions(id)])
	_label(panel.position + Vector2(16, 84), 15, COLOR_DIM,
		"Week: %d%% of target (%d/wk) · since %s" % [int(round(week * 100.0)), int(habit["target"]), str(habit["created"])])

	var by := panel.position.y + 102.0
	_detail_buttons = {
		"minus": Rect2(panel.position.x + 16, by, 120, 44),
		"plus": Rect2(panel.position.x + 148, by, 120, 44),
		"delete": Rect2(panel.position.x + panel.size.x - 136, by, 120, 44),
	}
	_detail_button(_detail_buttons["minus"], "− target", COLOR_DIM)
	_detail_button(_detail_buttons["plus"], "+ target", COLOR_DIM)
	_detail_button(_detail_buttons["delete"], "Delete", Color("#ff8fab"))


func _detail_button(rect: Rect2, text: String, col: Color) -> void:
	draw_rect(rect, Color("#1e2836"))
	draw_rect(rect, COLOR_LINE, false, 1.5)
	draw_string(ThemeDB.fallback_font, rect.position + Vector2(14, 29), text,
		HORIZONTAL_ALIGNMENT_LEFT, -1, 17, col)


func _draw_add_button() -> void:
	draw_rect(_add_button_rect, Color("#12303f"))
	draw_rect(_add_button_rect, Color("#5ad1ff"), false, 2.0)
	draw_string(ThemeDB.fallback_font, _add_button_rect.position + Vector2(20, 38),
		"+ Add habit", HORIZONTAL_ALIGNMENT_LEFT, -1, 22, COLOR_TEXT)
	draw_string(ThemeDB.fallback_font, _add_button_rect.position + Vector2(170, 38),
		"tap a circle to check in today", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, COLOR_DIM)


# ------------------------------------------------------------------ persistence

func _save() -> void:
	var file := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if file != null:
		file.store_string(JSON.stringify(core.to_dict()))
		file.close()


func _load() -> void:
	if FileAccess.file_exists(SAVE_PATH):
		var file := FileAccess.open(SAVE_PATH, FileAccess.READ)
		if file != null:
			var parsed: Variant = JSON.parse_string(file.get_as_text())
			file.close()
			if parsed is Dictionary:
				core.from_dict(parsed)
				# Keep the template cursor ahead of restored habits.
				_template_cursor = mini(core.habits.size(), HabitCore.TEMPLATES.size())
				return
	core.seed_demo(today_str)
	_save()
