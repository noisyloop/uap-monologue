extends CanvasLayer
## Shown when the goal is reached. Displays the run, then gets out of the way.
##
## It does not save anything. By the time show_result() is called the level has
## already told GameState what happened, and `improved` is GameState's answer.

@export_file("*.tscn") var level_select_scene := "res://src/ui/level_select/level_select.tscn"
## Colour for a time that beat the level's par.
@export var par_beaten_color := Color(0.02, 0.84, 0.63)
@export var par_missed_color := Color(0.85, 0.34, 0.39)

@onready var _title: Label = $Panel/Title
@onready var _time_value: Label = $Panel/Rows/TimeValue
@onready var _best_value: Label = $Panel/Rows/BestValue
@onready var _cows_value: Label = $Panel/Rows/CowsValue
@onready var _par_value: Label = $Panel/Rows/ParValue
@onready var _new_best: Label = $Panel/NewBest
@onready var _next_button: Button = $Panel/Buttons/Next
@onready var _retry_button: Button = $Panel/Buttons/Retry
@onready var _levels_button: Button = $Panel/Buttons/Levels


func _ready() -> void:
	visible = false
	_next_button.pressed.connect(_on_next_pressed)
	_retry_button.pressed.connect(_on_retry_pressed)
	_levels_button.pressed.connect(_on_levels_pressed)


func show_result(data: LevelData, seconds: float, cows: int, cow_total: int, improved: bool) -> void:
	_title.text = data.display_name if data != null else "LEVEL COMPLETE"
	_time_value.text = GameState.format_time(seconds)
	_cows_value.text = "%d / %d" % [cows, cow_total]
	_new_best.visible = improved

	if data != null:
		_best_value.text = GameState.format_time(GameState.best_time(data.id))
		_par_value.text = GameState.format_time(data.par_time)
		_time_value.modulate = par_beaten_color if seconds <= data.par_time else par_missed_color
	else:
		# Running a level scene straight from the editor: no campaign entry exists.
		_best_value.text = "--:--.--"
		_par_value.text = "--:--.--"
		_time_value.modulate = Color.WHITE

	_next_button.visible = GameState.has_next_level()
	visible = true
	if _next_button.visible:
		_next_button.grab_focus()
	else:
		_retry_button.grab_focus()


func _on_next_pressed() -> void:
	var next := GameState.get_level(GameState.current_index + 1)
	if next == null:
		SceneLoader.change_scene(level_select_scene)
		return
	GameState.current_index += 1
	SceneLoader.change_scene(next.scene_path)


func _on_retry_pressed() -> void:
	SceneLoader.reload_current_scene()


func _on_levels_pressed() -> void:
	SceneLoader.change_scene(level_select_scene)
