extends EnemyBase
## Accelerates toward the player once you get close, and keeps coming until you are
## well clear. It is slower than a boosted saucer on purpose: the answer to a
## chaser is always to go faster, never to stop and fight.
##
## give_up_radius is larger than detect_radius so the chaser does not stutter on
## and off while you hover right at the edge of its range.

## How close you have to get before it wakes up.
@export var detect_radius := 96.0
## How far you have to get before it loses interest again.
@export var give_up_radius := 220.0
## Pixels per second squared while hunting.
@export var acceleration := 300.0
## Top speed. Keep this under the player's max_speed or the level becomes unfair.
@export var max_speed := 165.0
## How fast it slows down after losing you.
@export var friction := 180.0
## How quickly the sprite swings around to face its heading.
@export var turn_response := 7.0
## Small upward drift so an idle chaser hangs in the air rather than reading as
## something that fell asleep.
@export var idle_bob := 2.0
@export var idle_bob_speed := 0.9

var _velocity := Vector2.ZERO
var _hunting := false
var _rest_position := Vector2.ZERO
var _bob_time := 0.0


func _on_spawn() -> void:
	_rest_position = position
	_bob_time = randf() * TAU


func _physics_process(delta: float) -> void:
	_bob_time += delta * idle_bob_speed * TAU
	if not is_awake():
		return
	_update_hunting()
	if _hunting:
		var to_target := (target_position() - global_position).normalized()
		_velocity += to_target * acceleration * delta
		_velocity = _velocity.limit_length(max_speed)
	else:
		_velocity = _velocity.move_toward(Vector2.ZERO, friction * delta)
	position += _velocity * delta
	if _velocity.is_zero_approx():
		position.y = _rest_position.y + sin(_bob_time) * idle_bob
	_face_heading(delta)


func _update_hunting() -> void:
	var distance := distance_to_target()
	if _hunting:
		_hunting = distance <= give_up_radius
	else:
		_hunting = distance <= detect_radius
		if _hunting:
			_rest_position = position


func _face_heading(delta: float) -> void:
	if _velocity.length() < 1.0:
		return
	# The placeholder sprite points right, so the heading angle is the rotation.
	var target := _velocity.angle()
	_sprite.rotation = lerp_angle(_sprite.rotation, target, clampf(turn_response * delta, 0.0, 1.0))
