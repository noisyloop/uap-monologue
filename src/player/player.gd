extends CharacterBody2D
## The saucer. This is the most important script in the game: if flying this thing
## is not fun, nothing later in the roadmap can save it.
##
## It does two jobs and nothing else: turn input into velocity every physics tick,
## and announce what happened by emitting signals. How the saucer looks lives in
## saucer_visuals.gd. It never looks up the tree, never touches the HUD and never
## loads a level; the level owns all of that.
##
## The movement is thrust, not jumping. Gravity is always pulling you down; holding
## thrust pushes back. Letting go of left/right does not stop you, it just stops
## adding speed, so everything carries momentum.

## Emitted when something killed us. The level decides what a death costs.
signal died
## Relayed up from the tractor beam so the level can count cows without knowing
## the beam exists.
signal cow_abducted(cow: Node2D)
## Emitted when a boost starts and when it runs out, for the HUD meter.
signal boost_changed(time_left: float, duration: float)

@export_group("Flight")
## Constant downward pull. Lower than a normal platformer on purpose: this is a
## hovering craft, not a person falling.
@export var gravity := 900.0
## Upward acceleration while thrust is held. Must beat gravity or you can never climb.
@export var thrust_force := 1500.0
## Terminal velocity going down. Caps how badly a long drop can punish you.
@export var max_fall_speed := 400.0
## Terminal velocity going up. Without this, holding thrust in open air rockets you
## off the top of the level.
@export var max_rise_speed := 340.0
## Horizontal acceleration from left/right.
@export var move_accel := 1800.0
## Horizontal top speed. The single most important number for level pacing.
@export var max_speed := 260.0
## Horizontal deceleration when no direction is held. Low value = floaty and slidey,
## high value = tight and stoppy. This is the main "feel" dial.
@export var air_friction := 900.0

@export_group("Feel")
## Grace window after leaving solid ground where a thrust press still gets the
## takeoff kick. The flying equivalent of coyote time.
@export var ground_grace_time := 0.1
## A thrust press this long before we are able to act is remembered and applied
## the moment we can. Stops fast inputs from being eaten on respawn.
@export var input_buffer_time := 0.1
## Extra upward speed on the first thrust press off the ground: crisp, not mushy.
@export var takeoff_impulse := 120.0

@export_group("Boost")
## Top speed is multiplied by this while a boost is active.
@export var boost_speed_multiplier := 1.65
## Thrust is multiplied by this while a boost is active.
@export var boost_thrust_multiplier := 1.2

@onready var _visuals: Node2D = $Visuals
@onready var _beam: Node2D = $TractorBeam
@onready var _hurtbox: Area2D = $Hurtbox

## False while dying or while the level is showing a transition. Physics still runs
## so the saucer keeps drifting, but input is ignored.
var _accepts_input := true
var _alive := true
var _coyote_left := 0.0
var _buffered_thrust := 0.0
var _boost_left := 0.0
var _boost_duration := 0.0


func _ready() -> void:
	add_to_group("player")
	_beam.captured.connect(_on_beam_captured)
	_hurtbox.area_entered.connect(_on_hurtbox_area_entered)


func _physics_process(delta: float) -> void:
	_tick_timers(delta)
	var direction := 0.0
	var thrusting := false
	if _accepts_input:
		direction = Input.get_axis("move_left", "move_right")
		thrusting = Input.is_action_pressed("thrust") or _buffered_thrust > 0.0
		_beam.set_active(Input.is_action_pressed("abduct"))
	else:
		_beam.set_active(false)

	_apply_vertical(delta, thrusting)
	_apply_horizontal(delta, direction)
	move_and_slide()
	_visuals.update_motion(signed_speed_ratio(), _alive, delta)


func _tick_timers(delta: float) -> void:
	if is_on_floor():
		_coyote_left = ground_grace_time
	else:
		_coyote_left = maxf(0.0, _coyote_left - delta)
	_buffered_thrust = maxf(0.0, _buffered_thrust - delta)
	if _boost_left > 0.0:
		_boost_left = maxf(0.0, _boost_left - delta)
		boost_changed.emit(_boost_left, _boost_duration)


func _apply_vertical(delta: float, thrusting: bool) -> void:
	velocity.y += gravity * delta
	if thrusting:
		# The kick only fires once per takeoff: _coyote_left is spent immediately.
		if _coyote_left > 0.0:
			velocity.y = minf(velocity.y, -takeoff_impulse)
			_coyote_left = 0.0
		var force := thrust_force
		if _boost_left > 0.0:
			force *= boost_thrust_multiplier
		velocity.y -= force * delta
		_buffered_thrust = 0.0
	velocity.y = clampf(velocity.y, -max_rise_speed, max_fall_speed)


func _apply_horizontal(delta: float, direction: float) -> void:
	var top_speed := max_speed
	if _boost_left > 0.0:
		top_speed *= boost_speed_multiplier
	if absf(velocity.x) > top_speed:
		# Over the limit, which only happens when a boost expires and drops the
		# limit below the speed you are already doing. Bleed down to it rather than
		# snapping, because snapping feels like flying into a wall. Holding the
		# direction cannot add speed up here, but braking still works.
		var braking := not is_zero_approx(direction) and signf(direction) != signf(velocity.x)
		var decel := air_friction + (move_accel if braking else 0.0)
		velocity.x = move_toward(velocity.x, signf(velocity.x) * top_speed, decel * delta)
	elif is_zero_approx(direction):
		# Drift. move_toward, not lerp, so the stop is linear and predictable.
		velocity.x = move_toward(velocity.x, 0.0, air_friction * delta)
	else:
		velocity.x = clampf(velocity.x + direction * move_accel * delta, -top_speed, top_speed)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("thrust") and not _accepts_input:
		_buffered_thrust = input_buffer_time


# --- Public API. The level calls these; the player never calls the level. ---

## Drop the saucer at a spawn point with all momentum and timers cleared.
func respawn_at(point: Vector2) -> void:
	global_position = point
	velocity = Vector2.ZERO
	_visuals.reset()
	_boost_left = 0.0
	_coyote_left = ground_grace_time
	_alive = true
	set_active(true)
	boost_changed.emit(0.0, 0.0)


## Used for the death freeze and for the moment after the goal is reached: still
## visible, no longer responding.
func set_active(active: bool) -> void:
	_accepts_input = active
	# Deferred because this is usually called from inside the hurtbox's own
	# area_entered signal, and Godot forbids toggling monitoring during a callback.
	_hurtbox.set_deferred("monitoring", active)
	if not active:
		_beam.set_active(false)


func apply_boost(duration: float) -> void:
	_boost_duration = duration
	_boost_left = duration
	boost_changed.emit(_boost_left, _boost_duration)


func is_alive() -> bool:
	return _alive


## 0 when stopped, 1 at top speed. The camera uses it to set its look-ahead.
func speed_ratio() -> float:
	return absf(signed_speed_ratio())


## Same, but negative when travelling left.
func signed_speed_ratio() -> float:
	return clampf(velocity.x / maxf(max_speed, 1.0), -1.0, 1.0)


func kill() -> void:
	if not _alive:
		return
	_alive = false
	set_active(false)
	_visuals.set_dead()
	died.emit()


func _on_hurtbox_area_entered(_area: Area2D) -> void:
	# The hurtbox masks only the hazard layer, so anything reaching here is lethal.
	kill()


func _on_beam_captured(cow: Node2D) -> void:
	cow_abducted.emit(cow)
