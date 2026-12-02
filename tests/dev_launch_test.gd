extends TestCase

## Launch codes: `dev=1` is dev mode and each further `1` gives the next power
## (`DevCatalog.LAUNCH_POWERS`), and `hp=N` starts with N full hearts. The parsing
## is pure, the loadout is checked through the shared dev catalog, the seed goes in
## through `DevSession` (isolated starts only, and kept for a retry), and real
## launches of the game say what they began with.


func _initialize() -> void:
	watchdog()
	if OS.get_cmdline_user_args().has("--boot-probe"):
		_boot_probe()
	else:
		_run()


func _run() -> void:
	_parsing()
	_loadouts()
	_seeding()
	_launches()
	finish("DEV LAUNCH")


func _parsing() -> void:
	for pair in [["", 0], ["0", 0], ["abc", 0], ["12", 0], ["1 ", 0], ["-1", 0], ["1", 1], ["11", 2], ["111", 3], ["1111", 4], ["11111", 5]]:
		check(LaunchArgs.dev_level_of(pair[0]) == pair[1], "dev code \"%s\" is level %d" % [pair[0], pair[1]])
	for pair in [["", 0], ["abc", 0], ["2.5", 0], ["0", 0], ["-3", 0], ["1", 1], ["3", 3], ["4", 4], ["20", 20], ["21", 20], ["9999", 20]]:
		check(LaunchArgs.hearts_of(pair[0]) == pair[1], "hp \"%s\" is %d hearts" % [pair[0], pair[1]])


func _loadouts() -> void:
	check(DevCatalog.launch_problems().is_empty(), "every launch power is a real upgrade a room may give (%s)" % [DevCatalog.launch_problems()])
	check(DevCatalog.LAUNCH_POWERS.map(func(entry: Array) -> String: return entry[0]) == ["double_jump", "tongue_lash", "tongue_climb"], "the ladder is double jump, Tongue Lash, Tongue Climb, in that order")
	var expected := [[0, 0, false, false], [1, 0, false, false], [2, 1, false, false], [3, 1, true, false], [4, 1, true, true], [9, 1, true, true]]
	for row in expected:
		var loadout := DevCatalog.launch_loadout(row[0], 0)
		var powers := Abilities.from_dict(loadout["abilities"])
		check(DevCatalog.validate(loadout).is_empty(), "level %d is a valid loadout" % row[0])
		check(powers.air_jumps == row[1] and powers.tongue_unlocked == row[2] and powers.tongue_climb == row[3], "level %d gives %d air jump(s), lash %s, climb %s" % [row[0], row[1], row[2], row[3]])
		check(int(loadout["health"]) == Progression.BASE_HEALTH * Progression.HP_PER_HEART and int(loadout["max_health"]) == Progression.BASE_HEALTH and int(loadout["tokens"]) == 0, "and the hearts and tokens of a new game at level %d" % row[0])
	var everything := Abilities.from_dict(DevCatalog.launch_loadout(4, 0)["abilities"])
	var untouched := Abilities.new()
	check(everything.imprint_unlocked == untouched.imprint_unlocked and everything.imprint_width == untouched.imprint_width and is_equal_approx(everything.tongue_length, 100.0), "no other power is given, and the tongue is 100 px")
	for pair in [[1, 2, 2], [2, 4, 2], [3, 6, 3], [4, 8, 4], [20, 40, 20]]:
		var loadout := DevCatalog.launch_loadout(2, pair[0])
		check(int(loadout["health"]) == pair[1] and int(loadout["max_health"]) == pair[2] and DevCatalog.validate(loadout).is_empty(), "hp=%d is %d hit points in a frame of %d hearts" % [pair[0], pair[1], pair[2]])
	check(int(DevCatalog.launch_loadout(2, 0)["health"]) == 4, "no hp keeps the new game's hearts")


func _seeding() -> void:
	var state: Node = root.get_node("GameState")
	var session: Node = root.get_node("DevSession")
	# A normal game is never seeded: the code only reaches an isolated start.
	session.configure(false, false)
	state.reset()
	check(session.seed_launch(4, 3).is_empty() and state.abilities.air_jumps == 0 and not state.abilities.tongue_unlocked and state.health == 4, "a normal game is not seeded")
	# A plain dev launch gives nothing.
	session.configure(true, false)
	state.reset()
	check(session.seed_launch(1, 0).is_empty() and state.abilities.air_jumps == 0 and not state.abilities.tongue_unlocked and state.max_health == 2, "dev=1 alone gives nothing")
	# A full code, through the loadout boundary, with the signals a pickup would not send.
	var upgrades: Array[String] = []
	state.upgrade_granted.connect(func(id: String) -> void: upgrades.append(id))
	var changed := [0]
	state.abilities_changed.connect(func() -> void: changed[0] += 1)
	state.reset()
	changed[0] = 0
	check(session.seed_launch(4, 3).is_empty(), "dev=1111 with hp=3 seeds a fresh test")
	check(state.abilities.air_jumps == 1 and state.abilities.tongue_unlocked and state.abilities.tongue_climb, "it has double jump, Tongue Lash and Tongue Climb")
	check(state.health == 6 and state.max_health == 3 and state.tokens == 0, "and three full hearts (%d of %d)" % [state.health, state.max_health])
	check(upgrades.is_empty() and changed[0] > 0, "no new-power popup is raised, and the change is announced")
	# Retry keeps it: the baseline is taken after the seed.
	session.capture("7")
	state.health = 1
	state.abilities.tongue_climb = false
	var retried: Dictionary = DevCatalog.with_loadout(session.baseline, session.loadout)
	check(retried["abilities"]["tongue_climb"] and retried["abilities"]["tongue_unlocked"] and retried["abilities"]["air_jumps"] == 1 and retried["health"] == 6 and retried["max_health"] == 3, "a retry starts with what the launch asked for")
	# Hearts alone (a room test with hp, no dev) work too, and a level past the ladder gives it all.
	session.configure(false, true)
	state.reset()
	check(session.seed_launch(0, 5).is_empty() and state.health == 10 and state.max_health == 5 and state.abilities.air_jumps == 0, "hp alone, in a room test, gives hearts and no powers")
	session.configure(true, false)
	state.reset()
	check(session.seed_launch(99, 0).is_empty() and state.abilities.tongue_climb and state.abilities.air_jumps == 1, "a code longer than the ladder gives every power")
	session.configure(false, false)
	state.reset()


## Real launches, each a new Godot that prints how it began.
func _launches() -> void:
	var cases := [
		[["--dev=1111", "--room=7", "--hp=4"], "isolated=true air=1 lash=true climb=true health=8 max=4"],
		[["--dev=111", "--room=7"], "isolated=true air=1 lash=true climb=false health=4 max=2"],
		[["--dev=11", "--room=7"], "isolated=true air=1 lash=false climb=false health=4 max=2"],
		[["--dev", "--room=7"], "isolated=true air=0 lash=false climb=false health=4 max=2"],
		[["--room=7", "--hp=3"], "isolated=true air=0 lash=false climb=false health=6 max=3"],
		[["--dev=2", "--room=7"], "isolated=true air=0 lash=false climb=false health=4 max=2"],
		[["--hp=3"], "isolated=false air=0 lash=false climb=false health=4 max=2"],
	]
	for case in cases:
		var args: Array = ["--headless", "--path", ProjectSettings.globalize_path("res://"), "--script", "res://tests/dev_launch_test.gd", "--"]
		args.append_array(case[0])
		args.append("--boot-probe")
		var output: Array[String] = []
		var result := OS.execute(OS.get_executable_path(), args, output, true)
		var text := "".join(output)
		check(result == 0 and text.contains("PROBE " + case[1]), "launch %s begins with %s" % [" ".join(case[0]), case[1]])


func _boot_probe() -> void:
	var state: Node = root.get_node("GameState")
	var session: Node = root.get_node("DevSession")
	var world: Node = load("res://src/world/world.tscn").instantiate()
	root.add_child(world)
	await process_frame
	var abilities: Abilities = state.abilities
	print("PROBE isolated=%s air=%d lash=%s climb=%s health=%d max=%d" % [str(session.isolated()).to_lower(), abilities.air_jumps, str(abilities.tongue_unlocked).to_lower(), str(abilities.tongue_climb).to_lower(), state.health, state.max_health])
	world.free()
	quit(0)
