extends Node2D
## How the saucer looks, kept apart from how it moves.
##
## player.gd was doing two jobs: turning input into velocity, and turning velocity
## into a picture. This is the second job. It owns the sprite and the engine trail
## and it is told, once per physics tick, how fast the saucer is going. It has no
## opinion about input, collision or death rules.
##
## Splitting it also puts the tilt and trail dials on their own node, so you can
## tune the look in the inspector without scrolling past the flight model.

## How far the saucer banks at full horizontal speed. Tilt is what makes a flat
## sprite read as a craft rather than a sliding decal.
@export var tilt_max_degrees := 18.0
## How quickly the bank catches up. Lerped, never snapped; snapping looks robotic.
@export var tilt_response := 9.0
## Fraction of top speed before the engine trail switches on.
@export var trail_threshold := 0.35
## Tint applied while dead.
@export var dead_tint := Color(1.0, 0.4, 0.45)

@onready var _sprite: Sprite2D = $Sprite
@onready var _trail: CPUParticles2D = $Trail


## speed_ratio is signed: -1 is full speed left, +1 is full speed right.
func update_motion(speed_ratio: float, alive: bool, delta: float) -> void:
	var target := deg_to_rad(tilt_max_degrees) * speed_ratio
	_sprite.rotation = lerp_angle(_sprite.rotation, target, clampf(tilt_response * delta, 0.0, 1.0))

	var speed := absf(speed_ratio)
	_trail.emitting = alive and speed > trail_threshold
	# The trail thickens with speed through alpha rather than particle count,
	# because changing the count at runtime restarts the whole emitter.
	_trail.modulate.a = clampf((speed - trail_threshold) / maxf(1.0 - trail_threshold, 0.01), 0.0, 1.0)
	if not is_zero_approx(speed_ratio):
		_trail.direction = Vector2(-signf(speed_ratio), 0.0)


func reset() -> void:
	_sprite.rotation = 0.0
	_sprite.modulate = Color.WHITE
	_trail.emitting = false


func set_dead() -> void:
	_sprite.modulate = dead_tint
	_trail.emitting = false
