extends Area2D
## Temporary top-speed increase. Touch it, do not abduct it.
##
## It does not apply the boost itself. It announces that it was collected and how
## long the boost should last, and the level passes that to the player. Keeping the
## decision in the level means a later mode ("boosts are disabled in time attack")
## is a change in one place.

signal collected(duration: float)

## Seconds of boosted speed granted. The multiplier itself lives on the player,
## because that is a movement number.
@export var duration := 3.0
## Pixels the pickup floats up and down.
@export var bob_height := 2.0
## Bobs per second.
@export var bob_speed := 1.6
## Seconds before the pickup comes back. Zero means it is gone for good.
@export var respawn_time := 0.0

@onready var _sprite: Sprite2D = $Sprite

var _time := 0.0
var _rest_y := 0.0
var _taken := false


func _ready() -> void:
	add_to_group("pickups")
	_rest_y = position.y
	# A random start so a row of boosts does not bob in lockstep.
	_time = randf() * TAU
	body_entered.connect(_on_body_entered)


func _process(delta: float) -> void:
	if _taken:
		return
	_time += delta * bob_speed * TAU
	position.y = _rest_y + sin(_time) * bob_height
	_sprite.rotation = sin(_time * 0.5) * 0.1


func _on_body_entered(body: Node2D) -> void:
	if _taken or not body.is_in_group("player"):
		return
	_taken = true
	collected.emit(duration)
	_hide_pickup()
	if respawn_time > 0.0:
		await get_tree().create_timer(respawn_time).timeout
		_show_pickup()
	else:
		queue_free()


func _hide_pickup() -> void:
	set_deferred("monitoring", false)
	var tween := create_tween()
	tween.set_parallel(true)
	tween.tween_property(_sprite, "scale", Vector2(1.8, 1.8), 0.15)
	tween.tween_property(_sprite, "modulate:a", 0.0, 0.15)


func _show_pickup() -> void:
	_taken = false
	_sprite.scale = Vector2.ONE
	_sprite.modulate.a = 1.0
	set_deferred("monitoring", true)
