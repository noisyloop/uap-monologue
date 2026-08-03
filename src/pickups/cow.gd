extends Area2D
## The cow. This game's coin, except you have to fly over it and hold abduct
## instead of just touching it. That extra verb is the whole hook, so the cow gets
## a bit more behaviour than a coin would.
##
## It is an Area2D and not a physics body on purpose. It only ever needs to sit on
## its patch of ground, shuffle about, and get dragged upward, and doing that with
## two numbers is easier to reason about than a RigidBody2D that can be knocked
## into a wall and lost.
##
## Public API used by the tractor beam, and by nothing else:
##   pull_toward(point, strength, delta) - drag me toward this point this frame
##   capture()                           - claim me; true only for the first caller

## How hard the cow falls back down when the beam lets go.
@export var fall_gravity := 520.0
## Terminal velocity on the way back down.
@export var max_fall_speed := 260.0
## Sideways drift speed while idling. Small; the cow should read as calm.
@export var wander_speed := 9.0
## How far either side of its start point the cow will wander.
@export var wander_range := 10.0
## Degrees per second of spin while it is in the beam. Sells the panic.
@export var abduct_spin := 540.0
## How long the shrink-into-the-saucer animation lasts once captured.
@export var capture_time := 0.22

@onready var _sprite: Sprite2D = $Sprite

var _velocity := Vector2.ZERO
var _home := Vector2.ZERO
var _wander_direction := 1.0
var _pulled_this_frame := false
var _captured := false


func _ready() -> void:
	add_to_group("abductable")
	add_to_group("cows")
	_home = global_position
	_wander_direction = 1.0 if randf() < 0.5 else -1.0


func _physics_process(delta: float) -> void:
	if _captured:
		return
	if _pulled_this_frame:
		_sprite.rotation += deg_to_rad(abduct_spin) * delta
	else:
		_idle(delta)
	global_position += _velocity * delta
	# Never sink below where it started. The ground under it is a tile, and this
	# is a lot cheaper and more predictable than asking the physics engine.
	if global_position.y >= _home.y:
		global_position.y = _home.y
		_velocity.y = 0.0
		_sprite.rotation = 0.0
	_pulled_this_frame = false


func _idle(delta: float) -> void:
	_velocity.y = minf(_velocity.y + fall_gravity * delta, max_fall_speed)
	var grounded := is_equal_approx(global_position.y, _home.y)
	if grounded:
		if absf(global_position.x - _home.x) > wander_range:
			_wander_direction = signf(_home.x - global_position.x)
		_velocity.x = wander_speed * _wander_direction
		_sprite.flip_h = _wander_direction < 0.0
	else:
		# In the air after being dropped: keep the horizontal momentum, bleed it off.
		_velocity.x = move_toward(_velocity.x, 0.0, fall_gravity * delta)


## Called once per physics tick by the tractor beam while the cow is inside it.
func pull_toward(point: Vector2, strength: float, delta: float) -> void:
	if _captured:
		return
	_pulled_this_frame = true
	_velocity += (point - global_position).normalized() * strength * delta
	_velocity = _velocity.limit_length(maxf(strength, 1.0))


## Returns true for the first caller only, so a cow can never be counted twice
## even if two things claim it on the same frame.
func capture() -> bool:
	if _captured:
		return false
	_captured = true
	monitorable = false
	set_deferred("monitoring", false)
	var tween := create_tween()
	tween.set_parallel(true)
	tween.tween_property(_sprite, "scale", Vector2.ZERO, capture_time)
	tween.tween_property(_sprite, "rotation", _sprite.rotation + TAU, capture_time)
	tween.tween_property(_sprite, "modulate:a", 0.0, capture_time)
	tween.chain().tween_callback(queue_free)
	return true
