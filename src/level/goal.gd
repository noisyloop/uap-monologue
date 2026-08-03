extends Area2D
## End of level. It detects the player and says so. It does not stop the timer,
## save the time, load the next level or play a sound: the level owns all of that.
## This node's entire job is "the player got here".

signal reached

## Pixels the beacon light floats.
@export var bob_height := 1.5
@export var bob_speed := 1.1
## Seconds for one full colour pulse.
@export var pulse_time := 1.4

@onready var _sprite: Sprite2D = $Sprite

var _time := 0.0
var _reached := false


func _ready() -> void:
	add_to_group("goal")
	body_entered.connect(_on_body_entered)


func _process(delta: float) -> void:
	_time += delta
	_sprite.position.y = sin(_time * bob_speed * TAU) * bob_height
	var pulse := 0.75 + 0.25 * sin(_time / pulse_time * TAU)
	_sprite.modulate = Color(pulse, 1.0, pulse)


func _on_body_entered(body: Node2D) -> void:
	if _reached or not body.is_in_group("player"):
		return
	_reached = true
	set_deferred("monitoring", false)
	reached.emit()
