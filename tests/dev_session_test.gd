extends TestCase

## Save isolation, exact editing, real door blocks, and reproducible retries.

const TEMP := "user://dev_session_test.json"
var _world: Node


func _initialize() -> void:
	watchdog()
	if OS.get_cmdline_user_args().has("--boot-probe"):
		_boot_probe()
	else:
		_run()


func _run() -> void:
	var state: Node = root.get_node("GameState")
	var session: Node = root.get_node("DevSession")
	var save: Node = root.get_node("Save")
	save.path = TEMP
	save.enabled = true
	state.reset()
	state.health = 7
	state.abilities.imprint_width = 4
	save.write("7", Grid.cell_center(Vector2i(7, 70)))
	var original := FileAccess.get_file_as_string(TEMP)
	var output: Array[String] = []
	var result := OS.execute(OS.get_executable_path(), ["--headless", "--path", ProjectSettings.globalize_path("res://"), "--script", "res://tests/dev_session_test.gd", "--", "--dev", "--room=7", "--new-game", "--boot-probe"], output, true)
	check(result == 0, "actual dev launch starts fresh and new-game cannot erase the save: %s" % "".join(output).strip_edges())
	state.reset()
	_world = load("res://src/world/world.tscn").instantiate()
	_world.start_override = "7"
	root.add_child(_world)
	await process_frame
	_world.player.scripted = true
	check(state.health == Progression.BASE_HEALTH * 2 and state.abilities.imprint_width == 2, "direct room starts with fresh state, not the save")
	check(session.enter(_world).is_empty() and session.isolated(), "enter protected dev mode")
	check(not save.write("7", Vector2.ZERO) and save.load_game().is_empty(), "normal save reads and writes are blocked")
	save.erase()
	check(FileAccess.get_file_as_string(TEMP) == original, "erase cannot delete a normal save during a test")
	var error: String = session.apply(_world, {"abilities": {"imprint_unlocked": true, "imprint_width": 5, "imprint_max_active": 2}, "tokens": 3, "health": 4})
	check(error.is_empty() and state.tokens == 3 and state.health == 4 and state.abilities.imprint_width == 5, "grant powers and resources exactly")
	_world.imprint.platforms.append(ImprintPlatform.new(Rect2(10, 10, 20, 10), 2.5))
	state.tokens = 1
	check(session.apply(_world, {"health": 6}).is_empty() and _world.imprint.platforms.size() == 1, "resource edits leave Imprints alone")
	check(state.max_health == 3, "more pips than the bar holds lengthens the bar")
	check(session.apply(_world, {"max_health": 8}).is_empty() and state.max_health == 8 and state.health == 6 and session.loadout["max_health"] == 8, "the bar can be longer than the pips held")
	check(session.apply(_world, {"abilities": {"imprint_duration": 5.0}}).is_empty() and state.tokens == 1 and session.loadout["tokens"] == 3 and _world.imprint.platforms.is_empty(), "duration edit preserves consumed live tokens and selected retry tokens")
	check(session.apply(_world, {"abilities": {"imprint_width": 2}}).is_empty() and state.abilities.imprint_width == 2, "dev editing can lower a normally monotonic upgrade")
	_world.imprint.platforms.append(ImprintPlatform.new(Rect2(10, 10, 20, 10), 1.5))
	_world.imprint.cooldown_left = 3.0
	check(session.apply(_world, {"abilities": {"imprint_cooldown": 0.2}}).is_empty() and is_equal_approx(state.abilities.imprint_cooldown, 0.2) and is_equal_approx(session.loadout["abilities"]["imprint_cooldown"], 0.2), "a cooldown edit is applied and selected for retries")
	check(_world.imprint.platforms.is_empty() and is_zero_approx(_world.imprint.cooldown_left), "and it clears live platforms and any running cooldown")
	check(not session.apply(_world, {"abilities": {"imprint_cooldown": -1.0}}).is_empty() and is_equal_approx(state.abilities.imprint_cooldown, 0.2), "a negative cooldown is refused without changing anything")
	var before: Dictionary = state.to_dict()
	check(not session.apply(_world, {"tokens": 2, "health": -1}).is_empty() and state.to_dict() == before, "invalid edits make no partial changes")
	check(session.start(_world, "missing").contains("No such room") and not session.replacing, "invalid room leaves test untouched")

	_world.warp_to("2")
	_world.player.place(_world.current.position + Grid.cell_center(Vector2i(3, 4)), _world.current.world_rects())
	var blocked_count: int = _world.current.world_rects().size()
	check(_world.current.locked and session.set_bypass(_world, true).is_empty(), "bypass opens an actually locked room")
	check(not _world.current.locked and _world.current.world_rects().size() < blocked_count and state.flags.is_empty(), "bypass removes physical collisions without marking pickups")
	var door: Door = _world.current.info.exits[0]
	var doorway := Grid.cell_rect(door.rect)
	_world.player.place(_world.current.position + doorway.get_center(), _world.current.world_rects())
	check(not session.set_bypass(_world, false).is_empty() and session.bypass, "cannot close a door on the player")
	_world.player.place(_world.current.position + Grid.cell_center(Vector2i(3, 4)), _world.current.world_rects())
	check(session.set_bypass(_world, false).is_empty() and _world.current.locked and _world.current.world_rects().size() == blocked_count, "turning bypass off restores unmet requirements and collisions")

	# The Classic Imprint switch: a comparison, for a dev test only.
	check(not session.classic_imprint and not session.classic_imprint_active(), "Classic Imprint starts off")
	_world.imprint.platforms.append(ImprintPlatform.new(Rect2(10, 10, 30, 10), 1.5))
	_world.imprint.cooldown_left = 2.0
	check(session.set_classic_imprint(_world, true).is_empty() and session.classic_imprint and session.classic_imprint_active(), "Classic Imprint can be turned on in a dev test")
	check(_world.imprint.platforms.is_empty() and is_zero_approx(_world.imprint.cooldown_left), "and turning it on clears platforms and the cooldown")
	_world.imprint.platforms.append(ImprintPlatform.new(Rect2(10, 10, 30, 10), 1.5, false))
	check(session.set_classic_imprint(_world, false).is_empty() and not session.classic_imprint_active() and _world.imprint.platforms.is_empty(), "turning it off clears them too")
	check(not _dict_has_classic(state.to_dict()) and not _dict_has_classic(session.loadout) and not _dict_has_classic(session.baseline), "it is in no save, loadout or baseline")
	session.mode = session.Mode.NORMAL
	check(not session.set_classic_imprint(_world, true).is_empty() and not session.classic_imprint, "it is refused outside a dev test")
	session.classic_imprint = true
	check(not session.classic_imprint_active(), "and a flag left set does nothing outside a dev test")
	session.classic_imprint = false
	session.mode = session.Mode.DEV_TEST

	# The token marks switch: off unless a dev test turns it on.
	var body: PlayerBody = _world.player._visual
	state.tokens = 3
	check(not session.token_marks and not session.token_marks_active() and body.shown_tokens() == 0, "token marks start off: the body shows none of the 3 tokens carried")
	var redraws := [0]
	session.token_marks_changed.connect(func() -> void: redraws[0] += 1)
	check(session.set_token_marks(_world, true).is_empty() and session.token_marks_active() and redraws[0] == 1, "token marks can be turned on in a dev test, and tell the body")
	check(body.shown_tokens() == 3 and session.status_line().contains("token marks"), "and then the body shows all 3, and the status line says so (%s)" % session.status_line())
	state.tokens = 1
	check(body.shown_tokens() == 1, "it follows the tokens carried")
	state.abilities.imprint_unlocked = true
	check(not body.shown_imprint(), "the Imprint line is never drawn, with Imprint found and the token marks on")
	state.abilities.imprint_unlocked = false
	check(not _dict_has_key(state.to_dict(), "token_marks") and not _dict_has_key(session.loadout, "token_marks") and not _dict_has_key(session.baseline, "token_marks"), "it is in no save, loadout or baseline")
	session.mode = session.Mode.NORMAL
	check(not session.set_token_marks(_world, false).is_empty() and session.token_marks, "it is refused outside a dev test")
	check(not session.token_marks_active() and body.shown_tokens() == 0 and not session.status_line().contains("token marks"), "and a flag left set shows nothing outside a dev test")
	session.mode = session.Mode.DEV_TEST
	check(session.set_token_marks(_world, false).is_empty() and body.shown_tokens() == 0, "turning it off hides them again")
	state.tokens = 0

	# Slow motion (F7): for a dev test only.
	check(not session.slow_motion and Engine.time_scale == 1.0, "the clock starts at normal speed")
	session.mode = session.Mode.NORMAL
	check(not session.set_slow_motion(_world, true).is_empty() and not session.slow_motion and Engine.time_scale == 1.0, "slow motion is refused outside a dev test")
	session.mode = session.Mode.DEV_TEST
	_world._set_mode(2)
	check(not session.set_slow_motion(_world, true).is_empty() and not session.slow_motion, "and it waits for an animation to finish")
	_world._set_mode(0)
	check(session.set_slow_motion(_world, true).is_empty() and session.slow_motion and is_equal_approx(Engine.time_scale, 0.25) and session.status_line().contains("slow motion"), "slow motion runs the game at a quarter speed and the status line says so")
	check(not _dict_has_key(state.to_dict(), "slow_motion") and not _dict_has_key(session.loadout, "slow_motion") and not _dict_has_key(session.baseline, "slow_motion"), "it is in no save, loadout or baseline")
	check(session.set_slow_motion(_world, false).is_empty() and Engine.time_scale == 1.0 and not session.slow_motion, "and turns off again")
	check(not session.loadout["abilities"].has("slow_motion"), "the loadout holds powers only")

	state.flags["pickup:baseline"] = true
	state.machines["baseline_machine"] = 1
	check(session.start(_world, "7").is_empty(), "start a repeatable test")
	await _replacement()
	check(state.tokens == 3 and state.health == 6, "starting a test replenishes the selected resources")
	_world.warp_to("3")
	state.flags["pickup:later"] = true
	state.machines["baseline_machine"] = 3
	state.tokens = 0
	state.health = 0
	var pip := EntityDef.new()
	pip.type = "health"
	pip.id = "later_pip"
	state.take_health(pip)
	check(state.health == 2 and state.flags.has("health:later_pip"), "taking a health pip in a test adds one and sets its flag")
	state.map_zoom = 2
	check(session.set_classic_imprint(_world, true).is_empty(), "turn Classic Imprint on before a retry")
	check(session.set_token_marks(_world, true).is_empty(), "and the token marks")
	check(session.apply(_world, {"abilities": {"tongue_stick": 0.1, "tongue_pad": false, "tongue_climb": true, "climb_hold": 1.5, "climb_ceiling": false}}).is_empty() and session.set_slow_motion(_world, true).is_empty(), "tune the tongue's stick and turn on slow motion before a retry")
	check(session.apply(_world, {"abilities": {"climb_swing": false, "climb_swing_speed": 300.0}}).is_empty() and session.loadout["abilities"]["climb_swing"] == false, "turn the ceiling swing off and tune it before a retry")
	check(session.wall_strength() == 2 and session.set_wall_strength(_world, 5).is_empty() and session.wall_strength() == 5, "wall strength starts at 2 and a dev test can set it")
	check(not state.to_dict().has("wall_strength") and not session.loadout.has("wall_strength"), "it is in no save or loadout")
	check(session.retry(_world).is_empty(), "retry after travelling across rooms")
	await _replacement()
	check(session.wall_strength() == 5, "wall strength survives a retry")
	check(not state.abilities.tongue_pad and is_equal_approx(state.abilities.tongue_stick, 0.1), "the tuned tongue survives a retry")
	check(state.abilities.tongue_climb and is_equal_approx(state.abilities.climb_hold, 1.5) and not state.abilities.climb_ceiling, "Tongue Climb and its tuning survive a retry")
	check(not state.abilities.climb_swing and is_equal_approx(state.abilities.climb_swing_speed, 300.0), "the ceiling swing choice and its tuning survive a retry")
	check(not session.slow_motion and Engine.time_scale == 1.0, "and slow motion is off again on the rebuilt world")
	check(session.classic_imprint and session.classic_imprint_active(), "Classic Imprint survives a retry")
	check(session.token_marks_active() and _world.player._visual.shown_tokens() == state.tokens, "and so do the token marks, on the new body")
	check(_world.current.info.id == "7" and state.flags.has("pickup:baseline") and not state.flags.has("pickup:later") and state.machines["baseline_machine"] == 1 and not state.flags.has("health:later_pip"), "retry restores original room, flags (the pip is back), and machine fills")
	check(state.tokens == 3 and state.health == 6 and state.max_health == 8 and state.abilities.imprint_duration == 5.0, "retry uses latest explicitly applied powers and replenishes resources")
	check(is_equal_approx(state.abilities.imprint_cooldown, 0.2) and is_zero_approx(_world.imprint.cooldown_left), "retry keeps the applied cooldown setting, with no cooldown running")
	check(_world.current.tick == 0 and _world.imprint.platforms.is_empty() and _world.player.velocity == Vector2.ZERO, "rebuild resets platform clock and transient player state")
	check(not state.visited.has("3") and state.map_zoom == 1, "retry restores visited rooms and map zoom")
	session.set_retry_on_death(_world, true)
	_world._die()
	await create_timer(0.8).timeout
	_world = _current_world()
	_world.player.scripted = true
	check(_world.current.info.id == "7" and state.health == 6 and not _world.is_busy(), "automatic death retry refills health and finishes the death effect")
	session.set_retry_on_death(_world, false)
	_world._die()
	await create_timer(0.8).timeout
	check(state.health == 5 and state.max_health == 8 and not _world.is_busy(), "with automatic retry off, death empties a pip and the bar keeps its length")
	# Half hearts off: a death empties a whole heart. The default is half.
	check(session.half_hearts_active() and not session.classic_hearts, "half hearts are on by default")
	check(session.set_half_hearts(_world, false).is_empty() and not session.half_hearts_active() and session.status_line().contains("whole-heart hits"), "a dev test can turn them off, and the status line says so")
	check(not _dict_has_key(state.to_dict(), "classic_hearts") and not _dict_has_key(session.loadout, "classic_hearts") and not _dict_has_key(session.baseline, "classic_hearts"), "it is in no save, loadout or baseline")
	_world._die()
	await create_timer(0.8).timeout
	check(state.health == 4 and state.max_health == 8 and not _world.is_busy(), "and a death empties the half heart in use (%d)" % state.health)
	_world._die()
	await create_timer(0.8).timeout
	check(state.health == 2, "then a whole one (%d)" % state.health)
	session.mode = session.Mode.NORMAL
	check(not session.set_half_hearts(_world, true).is_empty() and session.classic_hearts and session.half_hearts_active(), "outside a dev test it is refused, and a flag left set does nothing")
	session.mode = session.Mode.DEV_TEST
	check(session.retry(_world).is_empty(), "retry with half hearts off")
	await _replacement()
	check(not session.half_hearts_active() and state.health == 6, "the switch survives a retry")
	state.health = 0
	session.set_retry_on_death(_world, true)
	_world._die()
	await create_timer(0.8).timeout
	_world = _current_world()
	_world.player.scripted = true
	check(_world.current.info.id == "7" and state.health == 6, "automatic retry also works with no health")
	check(session.start(_world, "7", true).is_empty(), "start a fresh test")
	await _replacement()
	check(state.flags.is_empty() and state.machines.is_empty() and state.tokens == 3, "fresh test clears progression and retains the selected loadout")
	check(state.health == 6 and state.max_health == 8, "with exactly the selected health, not converted twice (%d/%d)" % [state.health, state.max_health])
	_world.save_now()
	check(FileAccess.get_file_as_string(TEMP) == original, "all playtest operations preserve the save bytes")
	check(session.end(_world).is_empty(), "end isolated playtest")
	await _replacement()
	check(not session.classic_imprint and not session.classic_imprint_active(), "ending the playtest resets Classic Imprint")
	check(not session.classic_hearts and session.half_hearts_active(), "and turns half hearts back on")
	check(session.wall_strength() == 2 and session.wall_strength_override == 0, "and the wall strength")
	check(not session.token_marks and _world.player._visual.shown_tokens() == 0, "and the token marks")
	check(state.abilities.tongue_pad and is_equal_approx(state.abilities.tongue_stick, 0.1) and not session.slow_motion and Engine.time_scale == 1.0, "and the tongue's tuning and the clock")
	check(not state.abilities.tongue_climb and is_equal_approx(state.abilities.climb_hold, 0.5) and state.abilities.climb_ceiling, "ending the playtest leaves Tongue Climb off, as in the saved game")
	check(not session.isolated() and state.health == 7 and state.abilities.imprint_width == 4 and _world.current.info.id == "7", "ending restores normal saved progression")
	check(FileAccess.get_file_as_string(TEMP) == original, "ending does not save test state")
	# The independent headless/test disable flag must survive ending a session.
	save.enabled = false
	session.enter(_world)
	session.end(_world)
	await _replacement()
	check(not save.enabled and not session.isolated(), "ending never turns on an independently disabled save")
	# The final assertions may run inside the rebuilt scene's ready signal.
	_world.queue_free()
	for path in [TEMP, TEMP + ".bad"]:
		DirAccess.remove_absolute(path)
	finish("DEV SESSION")


## Whether a dictionary holds the switch anywhere, however deep.
func _dict_has_classic(value: Variant) -> bool:
	if value is Dictionary:
		for key in value:
			if String(key).contains("classic") or _dict_has_classic(value[key]):
				return true
	return false


## Whether a dictionary holds `name` as a key anywhere, however deep.
func _dict_has_key(value: Variant, name: String) -> bool:
	if value is Dictionary:
		for key in value:
			if String(key) == name or _dict_has_key(value[key], name):
				return true
	return false


func _replacement() -> void:
	# Observe reset state at scene readiness, before any physics ticks. Waiting
	# for rendered frames allows a machine-dependent number of physics steps.
	var next: Node = await root.child_entered_tree
	while not next.has_method("warp_to"):
		next = await root.child_entered_tree
	if not next.is_node_ready():
		await next.ready
	_world = next
	_world.player.scripted = true


func _current_world() -> Node:
	for child in root.get_children():
		if child.has_method("warp_to"):
			return child
	return null


## Run in a separate actual command-line process so launch precedence is tested
## without mocking the argument parser or ever pointing at the real save.
func _boot_probe() -> void:
	var save: Node = root.get_node("Save")
	var state: Node = root.get_node("GameState")
	var session: Node = root.get_node("DevSession")
	save.path = TEMP
	save.enabled = true
	var original := FileAccess.get_file_as_string(TEMP)
	state.health = 99
	state.flags["old"] = true
	var world: Node = load("res://src/world/world.tscn").instantiate()
	root.add_child(world)
	await process_frame
	check(session.isolated() and world.current.info.id == "7" and state.health == Progression.BASE_HEALTH * 2 and state.flags.is_empty(), "direct dev boot resets progression")
	check(FileAccess.get_file_as_string(TEMP) == original, "new-game is ignored in isolated startup")
	world.free()
	quit(0 if passed() else 1)
