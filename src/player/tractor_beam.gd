extends Area2D
## The cone under the saucer. It is its own scene so player.tscn keeps to one
## script, and so the beam can be tuned (or turned off) without touching flight.
##
## While it is active it pulls anything in the "abductable" group toward the
## saucer, and when something gets close enough it captures it. It talks to cows
## through two public methods only, `pull_toward` and `capture`, and reports what
## happened upward with a signal. It never touches the HUD, the score, or the level.

signal captured(cow: Node2D)

## Pixels per second of pull applied to a cow at the far end of the beam.
@export var pull_strength := 520.0
## Pull is multiplied by this at the mouth of the beam and by 1.0 at the far end,
## so cows accelerate as they come up. Set to 1.0 for a constant tug.
@export var near_pull_multiplier := 1.8
## How close a cow has to get before it counts as abducted.
@export var capture_distance := 9.0
## How fast the beam graphic appears and disappears, in alpha per second.
@export var fade_speed := 10.0
## Length of the beam in pixels. Used to normalise the pull falloff; keep it in
## step with the CollisionPolygon2D and the sprite.
@export var beam_length := 40.0

@onready var _sprite: Sprite2D = $Sprite

var _active := false


func _ready() -> void:
	monitoring = false
	_sprite.modulate.a = 0.0
	_sprite.visible = false


## Called by player.gd every physics tick. Cheap enough to call unconditionally.
func set_active(active: bool) -> void:
	if _active == active:
		return
	_active = active
	monitoring = active


func _physics_process(delta: float) -> void:
	_fade(delta)
	if not _active:
		return
	for area in get_overlapping_areas():
		if not area.is_in_group("abductable"):
			continue
		var offset := global_position - area.global_position
		var distance := offset.length()
		# Full strength at the mouth, tapering to plain strength at the tip.
		var nearness := 1.0 - clampf(distance / maxf(beam_length, 1.0), 0.0, 1.0)
		var strength: float = pull_strength * lerpf(1.0, near_pull_multiplier, nearness)
		area.pull_toward(global_position, strength, delta)
		if distance <= capture_distance and area.capture():
			captured.emit(area)


func _fade(delta: float) -> void:
	var target := 1.0 if _active else 0.0
	_sprite.modulate.a = move_toward(_sprite.modulate.a, target, fade_speed * delta)
	_sprite.visible = _sprite.modulate.a > 0.01
