extends CanvasLayer
## Read-only display. It has no idea what a cow is, how long a boost lasts or what
## killed you; the level tells it what to show and it shows it.
##
## Keeping it dumb like this is what stops the HUD from quietly becoming a second
## copy of the game rules.

## Width of the boost bar's fill area in pixels, matching the ColorRect in the scene.
@export var boost_bar_width := 44.0
## How long the red death flash takes to fade out.
@export var flash_time := 0.35

@onready var _time_label: Label = $TimeLabel
@onready var _cow_label: Label = $Cows/Count
@onready var _boost_root: Control = $Boost
@onready var _boost_fill: ColorRect = $Boost/Fill
@onready var _flash_rect: ColorRect = $Flash


func _ready() -> void:
	_flash_rect.color.a = 0.0
	_boost_root.visible = false


func set_time(seconds: float) -> void:
	_time_label.text = GameState.format_time(seconds)


func set_cows(collected: int, total: int) -> void:
	_cow_label.text = "%d/%d" % [collected, total]


## time_left and duration both zero means "no boost", which hides the bar.
func set_boost(time_left: float, duration: float) -> void:
	if duration <= 0.0 or time_left <= 0.0:
		_boost_root.visible = false
		return
	_boost_root.visible = true
	_boost_fill.size.x = boost_bar_width * clampf(time_left / duration, 0.0, 1.0)


func flash(colour: Color) -> void:
	_flash_rect.color = colour
	var tween := create_tween()
	tween.tween_property(_flash_rect, "color:a", 0.0, flash_time)
