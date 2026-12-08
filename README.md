# Habit Tracker

A portrait, touch-first habit tracker built in Godot 4.7: check in with one
tap, watch streaks grow, and see weekly progress at a glance. All state lives
on-device in `user://habits.json`.

![Screenshot](docs/screenshot.png)

## Features

- **One-tap check-ins** — tap a habit's circle to complete today (tap again to
  undo), with a ripple animation on every check-in.
- **Streaks that tell the truth** — current streak (today, or yesterday while
  today is still pending) and best streak, computed from real calendar days.
- **Weekly targets** — each habit has a per-week goal (1–7); the header ring
  shows your aggregate progress, cards show per-habit progress and the last
  seven days as dots.
- **Detail panel** — tap a card to see streak/best/total/week stats, adjust
  the weekly target, or delete the habit.
- **Starter templates** — "+ Add habit" cycles through eight sensible defaults
  (Read, Exercise, Meditate, Code practice, No sugar, …) skipping any already
  on your list.
- **Scrolls** when the list outgrows the screen (mouse wheel on desktop,
  drag-ready layout at phone size).

On first launch the app seeds three demo habits with two weeks of history so
the streaks and ring are alive immediately. Progress saves automatically on
every change.

## Controls

| Action | Touch/mouse | Keyboard (desktop) |
| --- | --- | --- |
| Check in today | tap the circle | `1`–`9` |
| Select habit | tap the card | — |
| Add habit | "+ Add habit" button | `A` |
| Deselect | tap empty space | `Esc` |
| Scroll list | wheel / drag | wheel |

## Layout

```
project.godot          540×960 portrait viewport, canvas_items stretch
scenes/main.tscn       single Game node
scripts/core.gd        HabitCore: habits, check-ins, streak/week math,
                       date helpers, demo seeding, (de)serialisation
scripts/game.gd        portrait UI: progress ring, cards with week dots,
                       detail panel, hit-testing, persistence
tests/smoke.tscn       39 checks (pinned-calendar date math + game actions)
tests/screenshot.tscn  captures docs/screenshot.png
```

## Running

Open the project in Godot 4.7+ (a portrait window is intended — it also
exports cleanly to Android) and run `scenes/main.tscn`, or:

```sh
godot --path . res://scenes/main.tscn
```

## Tests

```sh
godot --headless --path . res://tests/smoke.tscn
```

39 checks with a pinned "today": toggle on/off, streaks across gaps, the
streak-still-alive-on-yesterday rule, week-score capping at 100%, month/year
date boundaries, serialisation round-trips, demo-data streaks, and the game
actions end to end (check-in, template adding, target clamping at 1 and 7,
deleting the selection).

```
SMOKE TEST PASSED  (39 checks)
```

## Design notes

**Dates as strings, math as day indices.** Completions store `YYYY-MM-DD`
strings; streaks convert to integer day indices and walk backwards. That makes
the calendar logic timezone-proof and testable with a fixed "today" — no
clock mocking needed.

**The streak rule is deliberate.** A streak only breaks when a full day is
missed: if yesterday is done and today isn't checked in yet, the streak is
still alive. Punishing "not yet today" would make the number lie every
morning.

**One file of state.** Everything — habits, targets, history — is a single
JSON document written on every mutation. For a personal tracker that's the
right complexity budget: no database, no sync conflicts, trivially backed up.

## Screenshot

![Habit tracker home screen](docs/screenshot.png)
