extends Control
## Title screen. Three buttons and nothing clever.
##
## PLAY continues at the furthest level you have unlocked rather than always
## starting at level one, because after the first session that is what "play" means.

@export_file("*.tscn") var level_select_scene := "res://src/ui/level_select/level_select.tscn"
## Menu music. Like every other track this is a file the developer supplies; if it
## is not there yet the menu is simply silent.
@export_file("*.wav", "*.ogg") var menu_music := "res://assets/audio/music/menu.wav"

@onready var _play_button: Button = $Buttons/Play
@onready var _select_button: Button = $Buttons/LevelSelect
@onready var _quit_button: Button = $Buttons/Quit


func _ready() -> void:
	_play_button.pressed.connect(_on_play_pressed)
	_select_button.pressed.connect(_on_level_select_pressed)
	_quit_button.pressed.connect(_on_quit_pressed)
	# Web builds cannot quit themselves, so do not offer it.
	_quit_button.visible = OS.get_name() != "Web"
	_play_button.grab_focus()
	AudioManager.play_music_path(menu_music)


func _on_play_pressed() -> void:
	var index := clampi(GameState.unlocked_count - 1, 0, maxi(GameState.level_count() - 1, 0))
	var data := GameState.get_level(index)
	if data == null:
		push_error("MainMenu: the campaign in resources/level_list.tres is empty.")
		return
	GameState.current_index = index
	SceneLoader.change_scene(data.scene_path)


func _on_level_select_pressed() -> void:
	SceneLoader.change_scene(level_select_scene)


func _on_quit_pressed() -> void:
	get_tree().quit()
