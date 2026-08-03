class_name EnemyBase
extends Area2D
## Everything the drifter and the chaser have in common: they sit on the hazard
## collision layer, they know where the player is, and they can be killed.
##
## Note the direction of the contact check. The enemy does not detect the player
## and tell it to die. The enemy is simply an area on the hazard layer, and the
## player's hurtbox watches that layer. One rule, one place, and adding a new
## hazard later means putting it on layer 3 and nothing else.
##
## Health is here because the roadmap asks for it and because it is the natural
## hook for a later "the beam can throw cows at enemies" mechanic. Nothing damages
## enemies today, so if you are auditing this: yes, damage() is currently unused.

signal died

## Hits to kill. Nothing in the game deals damage yet; see the note above.
@export var max_health := 1
## Seconds the death fade takes before the node frees itself.
@export var death_time := 0.25
## Enemies start asleep and only think when the player is within this many pixels
## of them, so an off-screen enemy costs almost nothing.
@export var think_radius := 320.0

@onready var _sprite: Sprite2D = $Sprite

var _health := 1
var _target: Node2D = null


func _ready() -> void:
	add_to_group("enemies")
	_health = max_health
	_on_spawn()


## Called by the level once, after the player exists. Enemies never go looking for
## the player themselves.
func set_target(target: Node2D) -> void:
	_target = target


func has_target() -> bool:
	return is_instance_valid(_target)


func target_position() -> Vector2:
	return _target.global_position if has_target() else global_position


func distance_to_target() -> float:
	return global_position.distance_to(target_position()) if has_target() else INF


## True when the player is close enough to be worth simulating.
func is_awake() -> bool:
	return distance_to_target() <= think_radius


func damage(amount := 1) -> void:
	if _health <= 0:
		return
	_health -= amount
	if _health <= 0:
		die()


func die() -> void:
	set_deferred("monitorable", false)
	set_physics_process(false)
	died.emit()
	var tween := create_tween()
	tween.set_parallel(true)
	tween.tween_property(_sprite, "scale", Vector2(1.6, 1.6), death_time)
	tween.tween_property(_sprite, "modulate:a", 0.0, death_time)
	tween.chain().tween_callback(queue_free)


## Override point for subclasses instead of overriding _ready, so nobody has to
## remember to call super().
func _on_spawn() -> void:
	pass
