extends Control
## Grid of every level in resources/level_list.tres, with best times, built at
## runtime. There is deliberately no button in the scene file: adding level nine
## must not mean editing this scene.

@export_file("*.tscn") var main_menu_scene := "res://src/ui/main_menu/main_menu.tscn"
@export var button_size := Vector2(84, 30)
@export var locked_text := "LOCKED"

@onready var _grid: GridContainer = $Grid
@onready var _back_button: Button = $Back


func _ready() -> void:
	_back_button.pressed.connect(_on_back_pressed)
	_build_grid()


func _build_grid() -> void:
	var first_button: Button = null
	for index in GameState.level_count():
		var data := GameState.get_level(index)
		if data == null:
			continue
		var button := Button.new()
		button.custom_minimum_size = button_size
		button.autowrap_mode = TextServer.AUTOWRAP_OFF
		if GameState.is_unlocked(index):
			button.text = "%d. %s\n%s" % [
				index + 1,
				data.display_name,
				GameState.format_time(GameState.best_time(data.id)),
			]
			# bind() passes the level to the handler, so one handler serves every
			# button and no lambda captures a loop variable by accident.
			button.pressed.connect(_on_level_pressed.bind(index))
			if first_button == null:
				first_button = button
		else:
			button.text = "%d. %s" % [index + 1, locked_text]
			button.disabled = true
		_grid.add_child(button)
	if first_button != null:
		first_button.grab_focus()
	else:
		_back_button.grab_focus()


func _on_level_pressed(index: int) -> void:
	var data := GameState.get_level(index)
	if data == null:
		return
	GameState.current_index = index
	SceneLoader.change_scene(data.scene_path)


func _on_back_pressed() -> void:
	SceneLoader.change_scene(main_menu_scene)
