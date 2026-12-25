extends Node
## Persistent player progress: unlocked levels, stars, settings.
## Saved to user://slime_save.json (works on Android).

const SAVE_PATH := "user://slime_save.json"

var unlocked_level := 1
var stars: Dictionary = {}          # level_number(int) -> stars(int)
var sound_on := true
var total_moves := 0

func _ready() -> void:
	load_game()

func level_count() -> int:
	var txt := FileAccess.get_file_as_string("res://assets/levels.json")
	var data: Variant = JSON.parse_string(txt)
	if data is Dictionary:
		return (data.get("levels", []) as Array).size()
	return 40

func load_game() -> void:
	if not FileAccess.file_exists(SAVE_PATH):
		return
	var txt := FileAccess.get_file_as_string(SAVE_PATH)
	var data: Variant = JSON.parse_string(txt)
	if not (data is Dictionary):
		return
	unlocked_level = int(data.get("unlocked_level", 1))
	sound_on = bool(data.get("sound_on", true))
	total_moves = int(data.get("total_moves", 0))
	stars.clear()
	var raw: Dictionary = data.get("stars", {})
	for k in raw.keys():
		stars[int(k)] = int(raw[k])

func save_game() -> void:
	var raw := {}
	for k in stars.keys():
		raw[str(k)] = stars[k]
	var data := {
		"unlocked_level": unlocked_level,
		"sound_on": sound_on,
		"total_moves": total_moves,
		"stars": raw,
	}
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(data, "\t"))
		f.close()

func star_total() -> int:
	var t := 0
	for k in stars.keys():
		t += int(stars[k])
	return t

func complete_level(level_number: int, earned_stars: int, moves_used: int) -> void:
	var prev := int(stars.get(level_number, 0))
	if earned_stars > prev:
		stars[level_number] = earned_stars
	unlocked_level = max(unlocked_level, level_number + 1)
	total_moves += moves_used
	save_game()

func reset_all() -> void:
	unlocked_level = 1
	stars.clear()
	total_moves = 0
	save_game()
