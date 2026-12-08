class_name HabitCore
extends RefCounted

## Habit-tracking domain core. Pure data + date math, no scenes.
##
## A habit: {id, name, target (completions per week, 1-7), color (index),
##           created (YYYY-MM-DD), completions: Array[String] of YYYY-MM-DD}
##
## Streaks count consecutive calendar days. "Today" is always passed in as a
## YYYY-MM-DD string so tests can pin the calendar exactly.

const TEMPLATES: Array[Dictionary] = [
	{"name": "Read 20 minutes", "target": 7, "color": 0},
	{"name": "Exercise", "target": 4, "color": 1},
	{"name": "Meditate", "target": 7, "color": 2},
	{"name": "Code practice", "target": 5, "color": 3},
	{"name": "No sugar", "target": 7, "color": 4},
	{"name": "Call family", "target": 2, "color": 5},
	{"name": "Write journal", "target": 7, "color": 6},
	{"name": "Learn a language", "target": 3, "color": 7},
]

var habits: Array[Dictionary] = []
var _next_id := 1


static func today_string() -> String:
	var d := Time.get_date_dict_from_system()
	return "%04d-%02d-%02d" % [int(d["year"]), int(d["month"]), int(d["day"])]


## Days since epoch for a YYYY-MM-DD string (UTC parse, integer division).
static func day_index(date_str: String) -> int:
	var unix := Time.get_unix_time_from_datetime_string(date_str + "T00:00:00")
	return int(floor(float(unix) / 86400.0))


static func date_from_offset(today: String, offset_days: int) -> String:
	var unix := Time.get_unix_time_from_datetime_string(today + "T00:00:00") + float(offset_days) * 86400.0
	var d := Time.get_date_dict_from_unix_time(int(unix))
	return "%04d-%02d-%02d" % [int(d["year"]), int(d["month"]), int(d["day"])]


# ------------------------------------------------------------------ CRUD

func add_habit(name: String, target: int, color: int, today: String) -> Dictionary:
	var habit := {
		"id": _next_id,
		"name": name,
		"target": clampi(target, 1, 7),
		"color": color,
		"created": today,
		"completions": [],
	}
	_next_id += 1
	habits.append(habit)
	return habit


func add_template(index: int, today: String) -> Dictionary:
	var t: Dictionary = TEMPLATES[posmod(index, TEMPLATES.size())]
	return add_habit(str(t["name"]), int(t["target"]), int(t["color"]), today)


func find_habit(id: int) -> Dictionary:
	for habit in habits:
		if int(habit["id"]) == id:
			return habit
	return {}


func remove_habit(id: int) -> bool:
	for i in habits.size():
		if int(habits[i]["id"]) == id:
			habits.remove_at(i)
			return true
	return false


func set_target(id: int, target: int) -> void:
	var habit := find_habit(id)
	if not habit.is_empty():
		habit["target"] = clampi(target, 1, 7)


# ------------------------------------------------------------------ completion

func is_done(id: int, date_str: String) -> bool:
	var habit := find_habit(id)
	if habit.is_empty():
		return false
	return habit["completions"].has(date_str)


## Toggles a day. Returns the new done state.
func toggle(id: int, date_str: String) -> bool:
	var habit := find_habit(id)
	if habit.is_empty():
		return false
	var completions: Array = habit["completions"]
	if completions.has(date_str):
		completions.erase(date_str)
		return false
	completions.append(date_str)
	completions.sort()
	return true


func mark(id: int, date_str: String, done: bool) -> void:
	var habit := find_habit(id)
	if habit.is_empty():
		return
	var completions: Array = habit["completions"]
	if done and not completions.has(date_str):
		completions.append(date_str)
		completions.sort()
	elif not done and completions.has(date_str):
		completions.erase(date_str)


# ------------------------------------------------------------------ stats

func _done_days(habit: Dictionary) -> Array[int]:
	var out: Array[int] = []
	for d in habit["completions"]:
		out.append(day_index(str(d)))
	out.sort()
	return out


## Consecutive done days ending today (or yesterday if today is pending).
func current_streak(id: int, today: String) -> int:
	var habit := find_habit(id)
	if habit.is_empty():
		return 0
	var days := _done_days(habit)
	if days.is_empty():
		return 0
	var cursor := day_index(today)
	if not days.has(cursor):
		cursor -= 1  # streak still alive if yesterday was done
	var streak := 0
	while days.has(cursor):
		streak += 1
		cursor -= 1
	return streak


func longest_streak(id: int) -> int:
	var habit := find_habit(id)
	if habit.is_empty():
		return 0
	var days := _done_days(habit)
	if days.is_empty():
		return 0
	var best := 1
	var run := 1
	for i in range(1, days.size()):
		if days[i] == days[i - 1] + 1:
			run += 1
			best = maxi(best, run)
		else:
			run = 1
	return best


## How many of the last 7 days (including today) are marked, capped target %.
func week_score(id: int, today: String) -> float:
	var habit := find_habit(id)
	if habit.is_empty():
		return 0.0
	var target := float(int(habit["target"]))
	if target <= 0.0:
		return 0.0
	var count := 0
	for offset in range(0, 7):
		if is_done(id, date_from_offset(today, -offset)):
			count += 1
	return clampf(float(count) / target, 0.0, 1.0)


func total_completions(id: int) -> int:
	var habit := find_habit(id)
	return 0 if habit.is_empty() else habit["completions"].size()


func overall_week_score(today: String) -> float:
	if habits.is_empty():
		return 0.0
	var sum := 0.0
	for habit in habits:
		sum += week_score(int(habit["id"]), today)
	return sum / float(habits.size())


func perfect_days(today: String) -> int:
	## Days in the last 30 where every habit was completed.
	if habits.is_empty():
		return 0
	var perfect := 0
	for offset in range(0, 30):
		var date_str := date_from_offset(today, -offset)
		var all := true
		for habit in habits:
			if not is_done(int(habit["id"]), date_str):
				all = false
				break
		if all and offset <= 29:
			# Only count days on/after the newest habit was created.
			perfect += 1
	return perfect


# ------------------------------------------------------------------ persistence

func to_dict() -> Dictionary:
	return {"next_id": _next_id, "habits": habits}


func from_dict(data: Dictionary) -> void:
	habits.clear()
	_next_id = int(data.get("next_id", 1))
	for habit in data.get("habits", []):
		habits.append(habit)


## Demo data relative to `today`, used by the screenshot and first-run.
func seed_demo(today: String) -> void:
	var read := add_habit("Read 20 minutes", 7, 0, date_from_offset(today, -21))
	var run := add_habit("Exercise", 4, 1, date_from_offset(today, -21))
	var med := add_habit("Meditate", 7, 2, date_from_offset(today, -9))
	for offset in [0, 1, 2, 3, 5, 6, 7]:
		mark(int(read["id"]), date_from_offset(today, -offset), true)
	for offset in [0, 2, 4, 6]:
		mark(int(run["id"]), date_from_offset(today, -offset), true)
	for offset in [0, 1, 2]:
		mark(int(med["id"]), date_from_offset(today, -offset), true)
