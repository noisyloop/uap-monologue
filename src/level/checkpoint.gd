extends Area2D
## Moves the respawn point. In a game where death costs under a second, checkpoints
## are not mercy, they are pacing: they let a level be long without a mistake at the
## end costing you the whole run.

signal activated(respawn_position: Vector2)

## Where the player reappears, relative to this node. Slightly above the flag so
## you do not respawn inside the floor.
@export var respawn_offset := Vector2(0, -10)
## Colour once armed.
@export var active_tint := Color(0.02, 0.84, 0.63)

@onready var _sprite: Sprite2D = $Sprite

var _armed := false


func _ready() -> void:
	add_to_group("checkpoints")
	body_entered.connect(_on_body_entered)


func _on_body_entered(body: Node2D) -> void:
	if _armed or not body.is_in_group("player"):
		return
	_armed = true
	_sprite.modulate = active_tint
	var tween := create_tween()
	tween.tween_property(_sprite, "scale", Vector2(1.25, 0.8), 0.08)
	tween.tween_property(_sprite, "scale", Vector2.ONE, 0.12)
	activated.emit(global_position + respawn_offset)
