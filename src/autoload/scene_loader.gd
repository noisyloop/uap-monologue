extends Node
## Every scene change in the game goes through here so they all look the same:
## fade to black, swap, fade back. It builds its own full-screen black rectangle in
## code on a high CanvasLayer, so nothing else has to know it exists.
##
## It also guarantees the tree is unpaused after a change. Forgetting that is the
## classic "I hit quit from the pause menu and the main menu is frozen" bug.

signal scene_changed(path: String)

## Time for one half of the transition. The full swap costs twice this.
@export var fade_time := 0.25
## Layer index for the fade. Higher than any HUD or menu so it covers everything.
@export var fade_layer := 128

var _fade_rect: ColorRect
var _busy := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS  # must run while the tree is paused
	var layer := CanvasLayer.new()
	layer.layer = fade_layer
	add_child(layer)
	_fade_rect = ColorRect.new()
	_fade_rect.color = Color(0, 0, 0, 0)
	_fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(_fade_rect)
	print("SceneLoader ready")


func change_scene(path: String) -> void:
	if _busy:
		return
	if not ResourceLoader.exists(path):
		push_error("SceneLoader: no scene at %s" % path)
		return
	_busy = true
	await _fade_to(1.0)
	get_tree().paused = false
	var error := get_tree().change_scene_to_file(path)
	if error != OK:
		push_error("SceneLoader: change_scene_to_file(%s) failed with %d" % [path, error])
	# One frame so the new scene's _ready has run before it becomes visible.
	await get_tree().process_frame
	scene_changed.emit(path)
	await _fade_to(0.0)
	_busy = false


## Used by the R key. Deliberately skips the fade: in a speed game the restart has
## to be instant or you stop retrying.
func reload_current_scene() -> void:
	get_tree().paused = false
	_fade_rect.color.a = 0.0
	get_tree().reload_current_scene()


func _fade_to(alpha: float) -> void:
	var tween := create_tween()
	tween.tween_property(_fade_rect, "color:a", alpha, fade_time)
	await tween.finished
