extends Node
## Headless smoke test. Run it from the project root:
##
##     godot --headless tools/smoke_test.tscn
##
## It exits 0 if everything passed and 1 if anything failed, so it drops straight
## into CI later. It is not a unit test suite: it is the "did I break the game"
## check you run before committing. It loads every level, then drives the two
## interactions that the whole game hangs on, abducting a cow and reaching a goal.
##
## Note: the goal test calls into GameState, which writes user://save.json. If you
## have a run you care about, back that file up first.

var _failures := 0
var _checks := 0


@onready var _tree := get_tree()


func _ready() -> void:
	_run()


func _run() -> void:
	# The root node is still adding its own children during our _ready, and you
	# cannot add_child to a node that is mid-setup. One frame and it is safe.
	await _tree.process_frame
	await _test_every_level_loads()
	await _test_speed_limit()
	await _test_abduction()
	await _test_goal()
	print("---")
	if _failures == 0:
		print("SMOKE TEST PASSED (%d checks)" % _checks)
		_tree.quit(0)
	else:
		print("SMOKE TEST FAILED (%d of %d checks)" % [_failures, _checks])
		_tree.quit(1)


func _test_every_level_loads() -> void:
	print("Loading every level in the campaign...")
	_check(GameState.level_count() > 0, "campaign is not empty")
	for index in GameState.level_count():
		var data := GameState.get_level(index)
		_check(data != null, "level %d has a LevelData" % index)
		if data == null:
			continue
		_check(ResourceLoader.exists(data.scene_path), "%s scene exists" % data.id)
		var level := await _open(data.scene_path)
		if level == null:
			continue
		var player := level.get_node_or_null("Entities/Player")
		_check(player != null, "%s spawned a player" % data.id)
		if player != null:
			_check(player.is_alive(), "%s player survived the first half second" % data.id)
		var cows := _tree.get_nodes_in_group("cows").size()
		_check(cows == data.cow_total,
			"%s has %d cows, LevelData says %d" % [data.id, cows, data.cow_total])
		_check(_tree.get_nodes_in_group("goal").size() == 1, "%s has exactly one goal" % data.id)
		await _close(level)


func _test_speed_limit() -> void:
	# Regression test. An earlier version of _apply_horizontal bled off excess speed
	# more slowly than it added it, so holding right accelerated forever: 845 px/s
	# against a max_speed of 260. Nothing on screen said so, which is exactly why
	# this is checked rather than eyeballed.
	print("Holding thrust and right for two seconds...")
	var level := await _open(GameState.get_level(6).scene_path)
	if level == null:
		return
	var player: Node2D = level.get_node("Entities/Player")
	Input.action_press("move_right")
	Input.action_press("thrust")
	await _wait(120)
	Input.action_release("move_right")
	Input.action_release("thrust")
	var ceiling: float = player.max_speed * player.boost_speed_multiplier
	_check(absf(player.velocity.x) <= ceiling + 1.0,
		"horizontal speed %.0f stayed within its limit of %.0f" % [absf(player.velocity.x), ceiling])
	_check(absf(player.velocity.y) <= player.max_rise_speed + 1.0,
		"vertical speed %.0f stayed within its limit of %.0f" % [absf(player.velocity.y), player.max_rise_speed])
	_check(player.is_alive(), "player survived two seconds of flying right")

	# The other half of the same logic: while boosted you may exceed max_speed, and
	# when the boost runs out you must come back down to it rather than stay there.
	Input.action_press("move_right")
	player.apply_boost(0.5)
	await _wait(60)
	_check(absf(player.velocity.x) > player.max_speed, "boost pushed past the normal limit")
	await _wait(90)
	Input.action_release("move_right")
	_check(absf(player.velocity.x) <= player.max_speed + 1.0,
		"speed returned to %.0f after the boost expired" % player.max_speed)
	await _close(level)


func _test_abduction() -> void:
	print("Abducting a cow...")
	var level := await _open(GameState.get_level(0).scene_path)
	if level == null:
		return
	var player: Node2D = level.get_node("Entities/Player")
	var cows := _tree.get_nodes_in_group("cows")
	_check(not cows.is_empty(), "level 1 has cows to abduct")
	if cows.is_empty():
		await _close(level)
		return
	var cow: Node2D = cows[0]
	var before := cows.size()
	# Hover just above the cow with the beam on. The beam reaches about 40px down.
	player.global_position = cow.global_position + Vector2(0, -22)
	Input.action_press("abduct")
	await _wait(90)
	Input.action_release("abduct")
	_check(_tree.get_nodes_in_group("cows").size() == before - 1,
		"cow count dropped from %d to %d" % [before, _tree.get_nodes_in_group("cows").size()])
	await _close(level)


func _test_goal() -> void:
	print("Reaching the goal...")
	var data := GameState.get_level(0)
	var level := await _open(data.scene_path)
	if level == null:
		return
	var player: Node2D = level.get_node("Entities/Player")
	var goal: Node2D = _tree.get_nodes_in_group("goal")[0]
	player.global_position = goal.global_position + Vector2(0, -12)
	await _wait(30)
	var screen := level.get_node("LevelComplete")
	_check(screen.visible, "the level complete screen appeared")
	_check(GameState.best_time(data.id) >= 0.0, "a best time was recorded for %s" % data.id)
	await _close(level)


# --- helpers ---

func _open(path: String) -> Node:
	if not ResourceLoader.exists(path):
		_check(false, "could not open %s" % path)
		return null
	var level: Node = load(path).instantiate()
	_tree.root.add_child(level)
	await _wait(30)
	return level


func _close(level: Node) -> void:
	level.queue_free()
	await _wait(2)


func _wait(frames: int) -> void:
	for i in frames:
		await _tree.process_frame


func _check(condition: bool, description: String) -> void:
	_checks += 1
	if condition:
		print("  ok    ", description)
	else:
		_failures += 1
		printerr("  FAIL  ", description)
