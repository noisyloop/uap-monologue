extends EnemyBase
## Slow floating hazard on a fixed path. The first real obstacle in the game, so it
## is deliberately readable: constant speed, no acceleration, no reaction to you.
## You learn its rhythm and fly through the gap.
##
## The path is expressed as an offset from wherever the drifter is placed in the
## level, so moving one in the editor moves its whole patrol with it.

## Offset from the placed position to the far end of the patrol. (64, 0) patrols
## 64px to the right; (0, -48) patrols 48px upward.
@export var travel := Vector2(64, 0)
## Pixels per second along the path.
@export var speed := 42.0
## Seconds spent stopped at each end. Small pauses make the pattern easier to read.
@export var pause_at_ends := 0.35
## Extra vertical wobble, independent of the path. Purely cosmetic.
@export var bob_height := 1.5
@export var bob_speed := 1.2

var _origin := Vector2.ZERO
var _progress := 0.0
var _direction := 1.0
var _pause_left := 0.0
var _bob_time := 0.0


func _on_spawn() -> void:
	_origin = position
	_bob_time = randf() * TAU


func _physics_process(delta: float) -> void:
	_bob_time += delta * bob_speed * TAU
	if not is_awake():
		return
	var length := travel.length()
	if length > 0.0:
		if _pause_left > 0.0:
			_pause_left -= delta
		else:
			_progress += _direction * (speed / length) * delta
			if _progress >= 1.0 or _progress <= 0.0:
				_progress = clampf(_progress, 0.0, 1.0)
				_direction = -_direction
				_pause_left = pause_at_ends
	position = _origin + travel * _progress + Vector2(0.0, sin(_bob_time) * bob_height)
	_sprite.scale.x = 1.0 + sin(_bob_time * 2.0) * 0.05
	_sprite.scale.y = 1.0 - sin(_bob_time * 2.0) * 0.05
