extends Node
## Persistent player progress: unlocks, stars, coins, settings.
## Stored in user://slime_save.json — works on Android.

const SAVE_PATH := "user://slime_save.json"
const SAVE_VERSION := 2

var unlocked_level := 1
var stars: Dictionary = {}          # level number -> stars (1..3)
var coins := 0
var levels_per_chapter := 10
var sound_on := true
var music_on := true
var haptics_on := true
var colorblind := false
var total_moves := 0
var games_played := 0

func _ready() -> void:
	load_game()

func load_game() -> void:
	if not FileAccess.file_exists(SAVE_PATH):
		return
	var txt := FileAccess.get_file_as_string(SAVE_PATH)
	var data: Variant = JSON.parse_string(txt)
	if not (data is Dictionary):
		return
	var d: Dictionary = data
	unlocked_level = int(d.get("unlocked_level", 1))
	coins = int(d.get("coins", 0))
	total_moves = int(d.get("total_moves", 0))
	games_played = int(d.get("games_played", 0))
	sound_on = bool(d.get("sound_on", true))
	music_on = bool(d.get("music_on", true))
	haptics_on = bool(d.get("haptics_on", true))
	colorblind = bool(d.get("colorblind", false))
	stars.clear()
	var raw: Dictionary = d.get("stars", {})
	for k in raw.keys():
		stars[int(k)] = int(raw[k])

func save_game() -> void:
	var raw := {}
	for k in stars.keys():
		raw[str(k)] = stars[k]
	var data := {
		"version": SAVE_VERSION,
		"unlocked_level": unlocked_level,
		"coins": coins,
		"total_moves": total_moves,
		"games_played": games_played,
		"sound_on": sound_on,
		"music_on": music_on,
		"haptics_on": haptics_on,
		"colorblind": colorblind,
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

func stars_in_chapter(chapter: int) -> int:
	var t := 0
	var first := (chapter - 1) * levels_per_chapter + 1
	var last := chapter * levels_per_chapter
	for n in range(first, last + 1):
		t += int(stars.get(n, 0))
	return t

func chapter_of(level: int) -> int:
	return int(ceil(float(level) / float(max(1, levels_per_chapter))))

func chapter_unlocked(chapter: int) -> bool:
	var first := (chapter - 1) * levels_per_chapter + 1
	return first <= unlocked_level

func level_unlocked(level: int) -> bool:
	return level <= unlocked_level

## Returns coins earned for this finish (stars * 12 + perfect bonus).
func complete_level(level: int, earned_stars: int, moves_used: int, par: int) -> int:
	var prev := int(stars.get(level, 0))
	if earned_stars > prev:
		stars[level] = earned_stars
	var reward := earned_stars * 12
	if moves_used <= par:
		reward += 15
	if unlocked_level < level + 1:
		unlocked_level = level + 1
	coins += reward
	total_moves += moves_used
	games_played += 1
	save_game()
	return reward

func add_coins(n: int) -> void:
	coins += n
	save_game()

func spend_coins(n: int) -> bool:
	if coins < n:
		return false
	coins -= n
	save_game()
	return true

func reset_all() -> void:
	unlocked_level = 1
	stars.clear()
	coins = 0
	total_moves = 0
	games_played = 0
	save_game()
