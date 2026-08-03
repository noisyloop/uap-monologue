extends CanvasLayer
## Sits inside every level, hidden, until the level calls open().
##
## It is the node that owns `get_tree().paused`, and it is the only node that sets
## it. If pausing ever misbehaves, this is the one file to read.

@export_file("*.tscn") var main_menu_scene := "res://src/ui/main_menu/main_menu.tscn"
@export_file("*.tscn") var level_select_scene := "res://src/ui/level_select/level_select.tscn"

@onready var _resume_button: Button = $Panel/Buttons/Resume
@onready var _restart_button: Button = $Panel/Buttons/Restart
@onready var _levels_button: Button = $Panel/Buttons/Levels
@onready var _quit_button: Button = $Panel/Buttons/Quit


func _ready() -> void:
	# Without this the menu freezes along with the game it is meant to unfreeze.
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	_resume_button.pressed.connect(close)
	_restart_button.pressed.connect(_on_restart_pressed)
	_levels_button.pressed.connect(_on_levels_pressed)
	_quit_button.pressed.connect(_on_quit_pressed)


func open() -> void:
	visible = true
	get_tree().paused = true
	_resume_button.grab_focus()


func close() -> void:
	get_tree().paused = false
	visible = false


func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("pause"):
		close()
		# Mark it handled so the level does not see the same press and reopen.
		get_viewport().set_input_as_handled()


func _on_restart_pressed() -> void:
	close()
	SceneLoader.reload_current_scene()


func _on_levels_pressed() -> void:
	close()
	SceneLoader.change_scene(level_select_scene)


func _on_quit_pressed() -> void:
	close()
	SceneLoader.change_scene(main_menu_scene)
