extends Node2D
## The referee. Every level scene in levels/ inherits from level.tscn and therefore
## runs this script.
##
## It spawns the player, wires every other node's signals together, runs the clock,
## and decides what a death and a win mean. Everything it talks to is a child, so
## every connection here is "signal comes up, method call goes down". Nothing in
## this file reaches outside the level except the three autoloads.
##
## A level scene itself contains no script and no logic. It is tiles and placed
## nodes, plus one LevelData resource in the inspector. That is what makes adding
## level nine a content job rather than a programming job.

## Assigned per level in the inspector. Without it the level still plays, it just
## has no music, no name and no saved time; that is exactly what you want when you
## are testing a half-built level with F6.
@export var level_data: LevelData
@export var player_scene: PackedScene

@export_group("Death")
## Freeze before respawning. Anything over about a quarter of a second and you
## stop wanting to retry.
@export var death_freeze := 0.25
@export var death_shake := 1.0
@export var death_flash_color := Color(0.85, 0.34, 0.39, 0.55)

@export_group("Feedback")
@export var boost_shake := 0.35
## Random pitch spread on the abduct sound, as a fraction. Cows come in rows and
## an identical sound eight times in two seconds is unbearable.
@export var abduct_pitch_variation := 0.14

@export_group("Audio files")
@export_file("*.wav", "*.ogg") var sfx_abduct := "res://assets/audio/sfx/abduct.wav"
@export_file("*.wav", "*.ogg") var sfx_boost := "res://assets/audio/sfx/boost.wav"
@export_file("*.wav", "*.ogg") var sfx_hit := "res://assets/audio/sfx/hit.wav"
@export_file("*.wav", "*.ogg") var sfx_goal := "res://assets/audio/sfx/goal.wav"

@onready var _terrain: TileMapLayer = $Terrain
@onready var _entities: Node2D = $Entities
@onready var _spawn_marker: Marker2D = $PlayerSpawn
@onready var _camera: Camera2D = $CameraRig
@onready var _hud: CanvasLayer = $HUD
@onready var _pause_menu: CanvasLayer = $PauseMenu
@onready var _level_complete: CanvasLayer = $LevelComplete

var _player: CharacterBody2D
var _elapsed := 0.0
var _running := false
var _finished := false
var _cows_total := 0
var _cows_collected := 0
var _spawn_point := Vector2.ZERO


func _ready() -> void:
	_spawn_point = _spawn_marker.global_position
	_spawn_player()
	_connect_entities()
	_camera.set_target(_player)
	_camera.set_bounds(_level_bounds())
	_cows_total = get_tree().get_nodes_in_group("cows").size()
	_hud.set_cows(0, _cows_total)
	_hud.set_boost(0.0, 0.0)
	_hud.set_time(0.0)
	_start_music()
	_running = true


func _process(delta: float) -> void:
	if not _running:
		return
	_elapsed += delta
	_hud.set_time(_elapsed)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("restart"):
		SceneLoader.reload_current_scene()
	elif event.is_action_pressed("pause") and not _finished:
		_pause_menu.open()


func _spawn_player() -> void:
	_player = player_scene.instantiate()
	_entities.add_child(_player)
	_player.respawn_at(_spawn_point)
	_player.died.connect(_on_player_died)
	_player.cow_abducted.connect(_on_cow_abducted)
	_player.boost_changed.connect(_hud.set_boost)


func _connect_entities() -> void:
	for goal in get_tree().get_nodes_in_group("goal"):
		goal.reached.connect(_on_goal_reached)
	for checkpoint in get_tree().get_nodes_in_group("checkpoints"):
		checkpoint.activated.connect(_on_checkpoint_activated)
	for pickup in get_tree().get_nodes_in_group("pickups"):
		pickup.collected.connect(_on_boost_collected)
	# Enemies are handed the player rather than going and finding it themselves.
	for enemy in get_tree().get_nodes_in_group("enemies"):
		enemy.set_target(_player)


func _start_music() -> void:
	if level_data != null and not level_data.music_path.is_empty():
		AudioManager.play_music_path(level_data.music_path)
	else:
		AudioManager.stop_music()


## Camera limits come from the tiles that actually exist, so a level that grows
## sideways does not need its camera reconfigured.
func _level_bounds() -> Rect2:
	var used := _terrain.get_used_rect()
	var tile_size := _terrain.tile_set.tile_size
	return Rect2(Vector2(used.position * tile_size), Vector2(used.size * tile_size))


func _on_cow_abducted(_cow: Node2D) -> void:
	_cows_collected += 1
	_hud.set_cows(_cows_collected, _cows_total)
	AudioManager.play_sfx_path(sfx_abduct, abduct_pitch_variation)


func _on_boost_collected(duration: float) -> void:
	_player.apply_boost(duration)
	_camera.shake(boost_shake)
	AudioManager.play_sfx_path(sfx_boost)


func _on_checkpoint_activated(respawn_position: Vector2) -> void:
	_spawn_point = respawn_position


func _on_player_died() -> void:
	if _finished:
		return
	_running = false
	AudioManager.play_sfx_path(sfx_hit)
	_camera.shake(death_shake)
	_hud.flash(death_flash_color)
	await get_tree().create_timer(death_freeze).timeout
	# The player can be gone if the scene was restarted during the freeze.
	if not is_instance_valid(_player):
		return
	_player.respawn_at(_spawn_point)
	_running = true


func _on_goal_reached() -> void:
	if _finished:
		return
	_finished = true
	_running = false
	_player.set_active(false)
	AudioManager.play_sfx_path(sfx_goal)
	AudioManager.stop_music(0.8)
	var improved := false
	var index := _campaign_index()
	if index >= 0:
		GameState.current_index = index
		improved = GameState.record_result(index, _elapsed)
	_level_complete.show_result(level_data, _elapsed, _cows_collected, _cows_total, improved)


## -1 when this level is not part of the campaign, which is what you get running a
## scratch level scene straight out of the editor.
func _campaign_index() -> int:
	if level_data == null:
		return -1
	return GameState.levels.index_of_id(level_data.id)
