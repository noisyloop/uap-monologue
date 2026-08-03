extends Node
## What the game knows between levels: which level you are on, which ones are
## unlocked, and your best time on each. This is the only script that reads or
## writes the save file.
##
## Levels themselves never call save(). They report a result here and this node
## decides whether it is a new best and whether it unlocks anything.

signal progress_changed
signal new_best_time(level_id: String, seconds: float)

const SAVE_PATH := "user://save.json"
const LEVEL_LIST_PATH := "res://resources/level_list.tres"
const SAVE_VERSION := 1

## Turn on to open every level without playing through. Handy while building
## levels 6-8; must be false when you export.
@export var unlock_everything := false

var levels: LevelList
## Index into levels.levels of whatever is being played right now.
var current_index := 0
## How many levels the player has opened up. Always at least 1.
var unlocked_count := 1

var _best_times := {}  # level id -> seconds as float


func _ready() -> void:
	levels = load(LEVEL_LIST_PATH) as LevelList
	if levels == null:
		push_error("GameState: could not load %s" % LEVEL_LIST_PATH)
		levels = LevelList.new()
	_load_save()
	print("GameState ready")


func level_count() -> int:
	return levels.size()


func get_level(index: int) -> LevelData:
	return levels.get_level(index)


func current_level() -> LevelData:
	return levels.get_level(current_index)


func is_unlocked(index: int) -> bool:
	return unlock_everything or index < unlocked_count


func has_next_level() -> bool:
	return current_index + 1 < level_count()


## Called by the level complete screen. Returns true when the time is a new record,
## so the screen knows whether to show the "NEW BEST" banner.
func record_result(index: int, seconds: float) -> bool:
	var data := get_level(index)
	if data == null:
		return false
	if index + 1 >= unlocked_count:
		unlocked_count = mini(index + 2, level_count())
	var improved := not _best_times.has(data.id) or seconds < float(_best_times[data.id])
	if improved:
		_best_times[data.id] = seconds
		new_best_time.emit(data.id, seconds)
	save()
	progress_changed.emit()
	return improved


## Negative means "never finished this level".
func best_time(level_id: String) -> float:
	return float(_best_times.get(level_id, -1.0))


func reset_progress() -> void:
	_best_times.clear()
	unlocked_count = 1
	current_index = 0
	save()
	progress_changed.emit()


func save() -> void:
	var file := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if file == null:
		push_warning("GameState: could not write %s" % SAVE_PATH)
		return
	file.store_string(JSON.stringify({
		"version": SAVE_VERSION,
		"unlocked_count": unlocked_count,
		"best_times": _best_times,
	}, "\t"))


func _load_save() -> void:
	if not FileAccess.file_exists(SAVE_PATH):
		return
	var file := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if file == null:
		return
	var parsed = JSON.parse_string(file.get_as_text())
	if typeof(parsed) != TYPE_DICTIONARY:
		push_warning("GameState: save file is not valid JSON, starting fresh.")
		return
	# A save written by an older build is ignored rather than half-read.
	if int(parsed.get("version", 0)) != SAVE_VERSION:
		push_warning("GameState: save file version mismatch, starting fresh.")
		return
	unlocked_count = maxi(1, int(parsed.get("unlocked_count", 1)))
	var times = parsed.get("best_times", {})
	if typeof(times) == TYPE_DICTIONARY:
		for key in times:
			_best_times[str(key)] = float(times[key])


## 83.4 seconds becomes "1:23.40". Used by the HUD, the level complete screen and
## the level select, so it lives here rather than being written three times.
static func format_time(seconds: float) -> String:
	if seconds < 0.0:
		return "--:--.--"
	var minutes := int(seconds) / 60
	var rest := seconds - minutes * 60.0
	return "%d:%05.2f" % [minutes, rest]
