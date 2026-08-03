extends Camera2D
## Follows the player, stays inside the level, and shakes when told to.
##
## It is a separate script from level.gd because "where is the camera" and "what
## are the rules of this level" are two different jobs, and because camera feel is
## something you will want to tune on its own without scrolling past level logic.
##
## The camera is not a child of the player. If it were, the player's sprite tilt
## and any future knockback would drag the view around with it.

## Higher is snappier. This is the camera equivalent of the player's air_friction.
@export var follow_smoothing := 6.0
## Pixels the view leads ahead of the player at full speed. Looking ahead is what
## makes a fast level readable.
@export var look_ahead := 46.0
## How quickly the look-ahead swings when you turn around.
@export var look_ahead_response := 3.5
## Largest shake displacement in pixels. Keep this small, then halve it.
@export var shake_strength := 3.0
## How fast a shake dies off, in units per second.
@export var shake_decay := 5.0

var _target: Node2D = null
var _look := 0.0
var _shake := 0.0


func _ready() -> void:
	# We move the camera ourselves and let Godot smooth the result.
	position_smoothing_enabled = true
	position_smoothing_speed = follow_smoothing
	make_current()


## Called by the level after the player is spawned.
func set_target(target: Node2D) -> void:
	_target = target
	if is_instance_valid(_target):
		# Start on top of the player so the level does not open on a pan.
		global_position = _target.global_position
		reset_smoothing()


## Confine the view to the level. rect is in world pixels.
func set_bounds(rect: Rect2) -> void:
	limit_left = int(rect.position.x)
	limit_top = int(rect.position.y)
	limit_right = int(rect.end.x)
	limit_bottom = int(rect.end.y)


## amount is 0..1 of shake_strength. The level decides how big each event is.
func shake(amount := 1.0) -> void:
	_shake = maxf(_shake, clampf(amount, 0.0, 1.0))


func _process(delta: float) -> void:
	if is_instance_valid(_target):
		var lead := 0.0
		if _target.has_method("speed_ratio"):
			lead = signf(_target.velocity.x) * _target.speed_ratio() * look_ahead
		_look = lerpf(_look, lead, clampf(look_ahead_response * delta, 0.0, 1.0))
		global_position = _target.global_position + Vector2(_look, 0.0)
	if _shake > 0.0:
		_shake = maxf(0.0, _shake - shake_decay * delta)
		# Squared falloff: the shake ends decisively instead of trailing off.
		var magnitude := shake_strength * _shake * _shake
		offset = Vector2(randf_range(-magnitude, magnitude), randf_range(-magnitude, magnitude))
	elif offset != Vector2.ZERO:
		offset = Vector2.ZERO
