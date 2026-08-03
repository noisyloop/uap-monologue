@tool
extends Area2D
## A rectangle that kills you. Used for the pit under every level and for spike
## strips inside them.
##
## It has no detection code at all. It sits on the hazard collision layer and the
## player's hurtbox is what notices. That is the same path an enemy uses, so there
## is exactly one way to die in this game and exactly one place to change it.
##
## The @tool annotation is only so dragging `size` in the inspector resizes the
## rectangle live while you build a level. It does nothing at runtime.

## Size of the lethal rectangle in pixels, centred on this node.
@export var size := Vector2(64, 32):
	set(value):
		size = value
		_apply_size()


func _ready() -> void:
	_apply_size()


func _apply_size() -> void:
	if not is_node_ready():
		return
	var collision := $Shape as CollisionShape2D
	var rect := collision.shape as RectangleShape2D
	if rect == null:
		return
	# Sub-resources saved in a scene are shared by every instance of that scene,
	# so this must be duplicated or resizing one kill zone resizes all of them.
	rect = rect.duplicate()
	rect.size = size
	collision.shape = rect
