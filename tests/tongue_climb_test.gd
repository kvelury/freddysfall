extends TestCase

## Tongue Climb. In a small room of its own (tests/fixtures/worlds/climb): a
## pillar whose left face is at x = 200, a breakable column at x = 260 and a slab
## whose underside is at y = 120. With the power-up off a lash is what it was.
## With it on, a `climb` that sticks pulls Freddy to the wall and he hangs there
## for the hold time, wiggling in the last part; he can jump off (a ground
## jump, with the double jump back), or drop from a ceiling; he can or cannot
## stick again at once as the toggle says; a breakable wall takes its hit and is
## stuck to only when the toggle says so and it still stands; an Imprint
## platform is never stuck to; and room changes, deaths and the busy world let go.

const FIXTURE := "res://tests/fixtures/worlds/climb/"
## Where Freddy hangs: the pillar's face, less half his body and the gap.
const HANG_X := 200.0 - 5.0 - MovementSim.CLIMB_GAP
const WALL := "cb1"
## TongueLash.Phase.CLIMB (the class is not named here: it reads the autoloads).
const CLIMB_PHASE := 3
## TongueLash.Phase.STICK.
const STICK_PHASE := 1


func _initialize() -> void:
	watchdog()
	_run()


func _run() -> void:
	var ok := true
	var state: Node = root.get_node("GameState")
	root.get_node("WorldData").load_from(FIXTURE + "world.json", FIXTURE + "rooms/")
	state.reset()
	var world: Node = await boot_world("1")
	var player: Player = world.get_node("Player")
	var tongue: Node = world.get_node("TongueLash")
	tongue.scripted = true
	var ab: Abilities = state.abilities
	ab.tongue_unlocked = true
	ab.air_jumps = 1
	player.air_jumps = 1
	ok = _defaults(ab) and ok
	# The cases below that time the hang test the dev-tools setting that turns Hang while held off.
	ab.climb_hang_while_held = false
	ab.tongue_length = 60.0 # the fixture's distances were laid out for the old length

	# Power-up off: a lash at the pillar sticks the tip for a moment and comes back; Freddy stays put.
	_put(world, Vector2i(17, 12))
	tongue.lash()
	var saw := await _watch(player, tongue)
	ok = check(not saw["climbed"] and is_equal_approx(player.global_position.x, 175.0), "with the power-up off a lash pulls nothing (x %.1f)" % player.global_position.x) and ok

	# A plain lash, even stuck to the wall, is drawn at its own length: the overhang is for climbs only.
	_put(world, Vector2i(17, 12))
	tongue.lash()
	await until(func() -> bool: return tongue.phase == STICK_PHASE, 60)
	ok = check(tongue.drawn_length() == tongue.extension, "a plain lash's stuck tongue is drawn at its length (%.1f, extension %.1f)" % [tongue.drawn_length(), tongue.extension]) and ok
	await _watch(player, tongue)

	# Pressed to the wall: the lash hits at once and the tongue still shows, past the face.
	ab.tongue_climb = true
	_put(world, Vector2i(19, 12))
	tongue.lash(false, true)
	await until(func() -> bool: return player.hanging(), 60)
	var pressed_body := player.get_node("Visual") as PlayerBody
	ok = check(tongue.drawn_length() >= tongue.CLIMB_OVERHANG and is_equal_approx(pressed_body.tongue_rect(tongue.drawn_length()).end.x, 200.0 + tongue.CLIMB_OVERHANG), "pressed to the wall, the tongue still ends past the face (length %.1f)" % tongue.drawn_length()) and ok
	tongue.clear()
	player.end_climb()

	# On: pulled to the wall, hung there with gravity off.
	_put(world, Vector2i(17, 12))
	ok = check(tongue.lash(false, true), "a lash is made") and ok
	var got := await until(func() -> bool: return player.hanging(), 60)
	ok = check(got >= 0 and tongue.phase == CLIMB_PHASE, "a lash that hits the pillar pulls him to it (%d ticks) and the tongue holds" % got) and ok
	ok = check(absf(player.global_position.x - HANG_X) < 0.01, "he hangs a gap short of the face, at x %.2f (expected %.2f)" % [player.global_position.x, HANG_X]) and ok
	var body := player.get_node("Visual") as PlayerBody
	ok = check(is_equal_approx(tongue.drawn_length(), 200.0 - player.global_position.x - 5.0 + tongue.CLIMB_OVERHANG), "the drawn tongue ends %d px past the wall's face (length %.1f)" % [int(tongue.CLIMB_OVERHANG), tongue.drawn_length()]) and ok
	ok = check(is_equal_approx(body.tongue_rect(tongue.drawn_length()).end.x - body.position.x, 10.0 + roundf(tongue.drawn_length())), "and the drawn line is that long from the body") and ok
	var y0 := player.global_position.y
	var hung := 0
	var wiggles := 0
	var offsets_ok := true
	var steady := true
	for i in 70:
		if not player.hanging():
			break
		hung += 1
		if player.wiggling():
			wiggles += 1
		offsets_ok = offsets_ok and (absf(player.wiggle_offset().x) == 1.0) == player.wiggling()
		steady = steady and player.global_position.y == y0 and player.velocity == Vector2.ZERO
		await physics_frame
	ok = check(steady, "gravity is off while he hangs") and ok
	ok = check(absi(hung - 30) <= 1, "he hangs the hold time, 0.5 s (%d ticks)" % hung) and ok
	ok = check(absi(wiggles - 12) <= 1, "and wiggles for the last 0.2 s (%d ticks)" % wiggles) and ok
	ok = check(offsets_ok, "the wiggle is a 1 px shift only while he wiggles") and ok
	await physics_frame
	await physics_frame
	ok = check(not player.climbing() and player.velocity.y > 0.0, "when the time runs out he lets go and falls") and ok
	ok = check(await until(func() -> bool: return not tongue.active, 60) >= 0, "and the tongue goes back in") and ok

	# Jump off the wall: a ground jump steered by the keys, the air jump back, and he may stick again at once.
	ab.climb_land_to_restick = true
	_put(world, Vector2i(17, 12))
	tongue.lash(false, true)
	await until(func() -> bool: return player.hanging(), 60)
	player.scripted_x = -1.0
	for i in 5:
		await physics_frame
	ok = check(player.facing == 1 and tongue.lash(false, true) == false, "stuck, he keeps facing the wall and a climb does nothing") and ok
	player.scripted_jump_pressed = true
	await physics_frame
	ok = check(not player.climbing() and is_equal_approx(player.velocity.y, -player.config.jump_speed), "jump while stuck is a ground jump (%.0f)" % player.velocity.y) and ok
	ok = check(player.velocity.x < 0.0, "steered by the keys") and ok
	player.scripted_x = 0.0
	for i in 6:
		await physics_frame
	player.scripted_jump_pressed = true
	await physics_frame
	ok = check(is_equal_approx(player.velocity.y, -player.config.air_jump_speed), "and the double jump is back (%.0f)" % player.velocity.y) and ok
	await until(func() -> bool: return not tongue.active and tongue.cooldown_left <= 0.0, 90)
	player.facing = 1
	tongue.lash(false, true)
	ok = check(await until(func() -> bool: return player.hanging(), 60) >= 0, "after jumping off he sticks again with no landing, even with Land before re-stick on") and ok

	# Land before re-stick: a drop from the timer needs a landing first; off, it does not.
	tongue.clear()
	player.end_climb()
	_put(world, Vector2i(17, 9))
	tongue.lash(false, true)
	await until(func() -> bool: return player.hanging(), 60)
	await until(func() -> bool: return not player.climbing(), 60)
	await until(func() -> bool: return not tongue.active and tongue.cooldown_left <= 0.0, 30)
	ok = check(not player.is_on_floor() and player.climb_locked(), "after the time runs out with the toggle on he is locked while in the air") and ok
	tongue.lash(false, true)
	saw = await _watch(player, tongue)
	ok = check(not saw["climbed"], "a lash in the air after the drop does not stick") and ok
	await until(func() -> bool: return player.is_on_floor(), 120)
	await until(func() -> bool: return tongue.cooldown_left <= 0.0, 30)
	ok = check(not player.climb_locked(), "landing lifts it") and ok
	player.facing = 1
	tongue.lash(false, true)
	ok = check(await until(func() -> bool: return player.hanging(), 60) >= 0, "and he sticks again") and ok
	ab.climb_land_to_restick = false
	tongue.clear()
	_put(world, Vector2i(17, 9))
	tongue.lash(false, true)
	await until(func() -> bool: return player.hanging(), 60)
	await until(func() -> bool: return not player.climbing(), 60)
	await until(func() -> bool: return not tongue.active and tongue.cooldown_left <= 0.0, 30)
	tongue.lash(false, true)
	ok = check(await until(func() -> bool: return player.hanging(), 60) >= 0, "with the toggle off he sticks again at once after a drop") and ok

	# Breakable walls: the hit lands either way; he sticks only if the toggle is on and the wall still stands.
	tongue.clear()
	var room: Room = world.current
	ab.climb_breakable = true
	_put(world, Vector2i(23, 16))
	tongue.lash(false, true)
	ok = check(await until(func() -> bool: return player.hanging(), 60) >= 0 and _damage(room) == 1, "he sticks to a breakable wall, which takes a hit (%d)" % _damage(room)) and ok
	player.scripted_jump_pressed = true
	await physics_frame
	await until(func() -> bool: return player.is_on_floor(), 120)
	await until(func() -> bool: return not tongue.active and tongue.cooldown_left <= 0.0, 90)
	player.facing = 1
	tongue.lash(false, true)
	ok = check(await until(func() -> bool: return player.hanging(), 60) >= 0, "the breaking hit sticks too") and ok
	ok = check(not room.info.broken.has(WALL) and _damage(room) == 2, "and the wall still stands, fully cracked, while he hangs (%d)" % _damage(room)) and ok
	player.scripted_jump_pressed = true
	await physics_frame
	await physics_frame
	ok = check(room.info.broken.has(WALL) and _damage(room) == -1, "the wall breaks when he lets go") and ok
	await until(func() -> bool: return player.is_on_floor(), 120)
	await until(func() -> bool: return not tongue.active and tongue.cooldown_left <= 0.0, 90)

	# The breaking hit from a plain lash: no hang, so it breaks at once.
	world._place_in("1")
	room = world.current
	player = world.get_node("Player")
	room.strike_wall(room.wall_at(Rect2(Vector2(262.0, 142.0), Vector2(2, 2))), 2)
	_put(world, Vector2i(23, 16))
	tongue.lash()
	await until(func() -> bool: return not tongue.active, 120)
	ok = check(room.info.broken.has(WALL), "a plain lash that lands the breaking hit breaks the wall at once") and ok
	world._place_in("1")
	room = world.current
	player = world.get_node("Player")
	ab.climb_breakable = false
	_put(world, Vector2i(23, 16))
	tongue.lash(false, true)
	saw = await _watch(player, tongue)
	ok = check(not saw["climbed"] and _damage(room) == 1, "with the toggle off the wall takes the hit and he does not stick") and ok
	ab.climb_breakable = true

	# With the toggle on, a plain lash at it is still only a hit: only a climb sticks.
	var hits := _damage(room)
	tongue.clear()
	_put(world, Vector2i(23, 16))
	tongue.lash()
	saw = await _watch(player, tongue)
	ok = check(not saw["climbed"] and _damage(room) != hits, "a plain lash at a breakable wall hits it and does not climb") and ok
	tongue.clear()

	# Ceilings.
	tongue.clear()
	_put(world, Vector2i(7, 16))
	tongue.lash(true, true)
	ok = check(await until(func() -> bool: return player.hanging(), 60) >= 0 and player.climbing_ceiling(), "an up climb at the slab hangs him from it") and ok
	ok = check(absf(player.global_position.y - (120.0 + 5.0 + MovementSim.CLIMB_GAP)) < 0.01, "a gap under it (y %.2f)" % player.global_position.y) and ok
	ok = check(is_equal_approx(tongue.drawn_length(), player.global_position.y - 120.0 - 5.0 + tongue.CLIMB_OVERHANG), "the drawn tongue reaches %d px into the slab (length %.1f)" % [int(tongue.CLIMB_OVERHANG), tongue.drawn_length()]) and ok
	player.scripted_jump_pressed = true
	await physics_frame
	ok = check(not player.climbing() and player.velocity.y > -1.0, "jump there lets go and drops (%.0f)" % player.velocity.y) and ok
	for i in 4:
		await physics_frame
	player.scripted_jump_pressed = true
	await physics_frame
	ok = check(is_equal_approx(player.velocity.y, -player.config.air_jump_speed), "and the next press is a full jump (the spare jump from the ceiling)") and ok
	tongue.clear()
	ab.climb_ceiling = false
	_put(world, Vector2i(7, 16))
	tongue.lash(true, true)
	saw = await _watch(player, tongue)
	ok = check(not saw["climbed"], "with ceilings off an up climb is an ordinary lash") and ok
	ab.climb_ceiling = true

	# Both jumps are kept when he lets go: off a wall a press as the hang runs out is a full jump.
	tongue.clear()
	_put(world, Vector2i(17, 12))
	tongue.lash(false, true)
	await until(func() -> bool: return player.hanging(), 60)
	await until(func() -> bool: return not player.climbing(), 60)
	await physics_frame
	var first := await _press(player)
	await ticks(4)
	var second := await _press(player)
	await ticks(4)
	var third := await _press(player)
	ok = check(first == "ground" and second == "air" and third == "none", "pressing as the hang runs out is a full jump, then the double jump, then nothing (%s, %s, %s)" % [first, second, third]) and ok
	# ...but only for the ledge's coyote time (0.1 s); after that it is the air jump.
	tongue.clear()
	_put(world, Vector2i(17, 12))
	tongue.lash(false, true)
	await until(func() -> bool: return player.hanging(), 60)
	await until(func() -> bool: return not player.climbing(), 60)
	await ticks(10)
	first = await _press(player)
	await ticks(4)
	second = await _press(player)
	ok = check(first == "air" and second == "none", "a press well after he has dropped is only the air jump (%s, %s)" % [first, second]) and ok
	# From a ceiling he gets a full jump and the double jump, wherever in the fall he presses.
	for how in ["jump", "time"]:
		tongue.clear()
		_put(world, Vector2i(12, 5))
		tongue.lash(true, true)
		await until(func() -> bool: return player.hanging() and player.climbing_ceiling(), 60)
		if how == "jump":
			var dropped := await _press(player)
			ok = check(dropped == "none" and not player.climbing(), "jump under the ceiling drops him and is not itself a jump") and ok
		else:
			await until(func() -> bool: return not player.climbing(), 60)
		await ticks(4)
		first = await _press(player)
		await ticks(4)
		second = await _press(player)
		await ticks(4)
		third = await _press(player)
		ok = check(first == "ground" and second == "air" and third == "none", "dropped from a ceiling by %s: a full jump, the double jump, then nothing (%s, %s, %s)" % [how, first, second, third]) and ok
	tongue.clear()
	_put(world, Vector2i(12, 5))
	tongue.lash(true, true)
	await until(func() -> bool: return player.hanging() and player.climbing_ceiling(), 60)
	await _press(player)
	await until(func() -> bool: return player.is_on_floor(), 120)
	ok = check(not player._state.spare_jump, "landing takes the spare jump away") and ok

	# An Imprint platform is not stuck to.
	tongue.clear()
	_put(world, Vector2i(14, 13))
	world.imprint.platforms.append(ImprintPlatform.new(Rect2(Vector2(170, 130), Vector2(20, 10)), 10.0, false))
	tongue.lash(false, true)
	saw = await _watch(player, tongue)
	ok = check(not saw["climbed"], "an Imprint platform stops the tongue but is not stuck to") and ok
	world.imprint.clear(false)

	# Something other than the tongue's wall in the way: pulled as far as he can go, then he lets go.
	ok = _blocked_short() and ok

	# Taking the power away in the dev tools drops him at once: nothing is given back.
	tongue.clear()
	var hold_was := ab.climb_hold
	ab.climb_hold = 5.0
	_put(world, Vector2i(17, 12))
	tongue.lash(false, true)
	await until(func() -> bool: return player.hanging(), 60)
	var loadout: Dictionary = DevCatalog.capture(state.to_dict())
	loadout["abilities"]["tongue_climb"] = false
	state.set_loadout(loadout)
	ab = state.abilities
	await physics_frame
	ok = check(not player.climbing() and not tongue.active or tongue.phase != CLIMB_PHASE, "turning Tongue Climb off in the dev tools while he hangs drops him and the tongue goes back") and ok
	first = await _press(player)
	second = await _press(player)
	ok = check(first == "air" and second == "none", "with no grace jump, and the double jump he got from sticking kept (%s, %s)" % [first, second]) and ok
	ab.tongue_climb = true
	ab.climb_zip_speed = 100.0
	tongue.clear()
	_put(world, Vector2i(16, 12))
	tongue.lash(false, true)
	await until(func() -> bool: return player.climbing() and not player.hanging(), 60)
	ok = check(player.climbing() and not player.hanging(), "caught while being pulled") and ok
	ab.tongue_climb = false
	state.abilities_changed.emit()
	await physics_frame
	ok = check(not player.climbing(), "turning it off during the pull drops him too") and ok
	ab.tongue_climb = true
	ab.climb_zip_speed = 400.0
	tongue.clear()
	_put(world, Vector2i(17, 12))
	tongue.lash(false, true)
	await until(func() -> bool: return player.hanging(), 60)
	ab.tongue_unlocked = false
	state.abilities_changed.emit()
	await physics_frame
	ok = check(not player.climbing() and not tongue.active, "taking Tongue Lash away clears the tongue and drops him") and ok
	ab.tongue_unlocked = true
	tongue.clear()
	_put(world, Vector2i(12, 5))
	tongue.lash(true, true)
	await until(func() -> bool: return player.hanging() and player.climbing_ceiling(), 60)
	ab.climb_ceiling = false
	state.abilities_changed.emit()
	await physics_frame
	ok = check(not player.climbing(), "turning ceilings off drops him from a ceiling") and ok
	first = await _press(player)
	ok = check(first == "air", "with no spare jump (%s)" % first) and ok
	ab.climb_ceiling = true
	tongue.clear()
	_put(world, Vector2i(23, 16))
	tongue.lash(false, true)
	await until(func() -> bool: return player.hanging(), 60)
	ab.climb_breakable = false
	state.abilities_changed.emit()
	await physics_frame
	ok = check(not player.climbing(), "turning breakable walls off drops him from one") and ok
	ab.climb_breakable = true
	ab.climb_hold = hold_was

	# Letting go from outside.
	_put(world, Vector2i(17, 12))
	tongue.lash(false, true)
	await until(func() -> bool: return player.hanging(), 60)
	tongue.clear()
	ok = check(not player.climbing() and not tongue.active, "clearing the tongue (room change, death, warp, retry) lets him go") and ok

	ok = await _climb_button_cases(world, player, tongue, ab) and ok
	ok = await _hang_while_held_cases(world, player, tongue, ab) and ok
	ok = await _release_jump_cases(world, player, tongue, ab) and ok
	ok = await _climb_up_cases(world, player, tongue, ab) and ok
	ok = _ceiling_edge_and_cut_pull_cases() and ok
	ok = await _blocked_release_cases(world, player, tongue, ab) and ok

	# A fast pull over spikes still kills him: the whole path is tested, not just where he ends.
	tongue.clear()
	ab.climb_zip_speed = 2000.0
	_put(world, Vector2i(16, 3))
	var spike_room: Room = world.current
	tongue.lash(false, true)
	var touched := false
	var end_alone := false
	for i in 30:
		await physics_frame
		if spike_room.touches_hazard(player.hazard_rect()):
			touched = true
			end_alone = spike_room.touches_hazard(player.body_rect())
			break
	ok = check(touched and not end_alone, "a pull that passes over spikes touches them although he ends clear of them") and ok

	finish("TONGUE CLIMB", ok)


func _blocked_short() -> bool:
	var cfg := load("res://src/player/movement.tres") as MovementConfig
	var wall := Rect2(200.0, 0.0, 10.0, 300.0)
	var bump := Rect2(185.0, 148.0, 15.0, 12.0)
	var rects: Array = [wall, bump]
	var s := MovementSim.State.new()
	s.position = Vector2(150.0, 150.0)
	var started := MovementSim.start_climb(s, rects, Vector2(201.0, 148.5), Vector2.RIGHT, 0.5, 400.0, false)
	var ok := check(started and s.climb_abort, "a ledge in the way of the pull is noticed when the climb starts")
	var released := false
	for i in 30:
		MovementSim.step(cfg, s, rects, 0.0, false, false, 1.0 / 60.0)
		if s.released:
			released = true
			break
	ok = check(released and s.climb == MovementSim.CLIMB_NONE and is_equal_approx(s.position.x, 180.0), "he is pulled up to it (x %.1f) and then lets go" % s.position.x) and ok
	ok = _platform_in_the_way() and ok
	var free := MovementSim.State.new()
	free.position = Vector2(150.0, 150.0)
	ok = check(MovementSim.start_climb(free, [wall], Vector2(201.0, 148.5), Vector2.RIGHT, 0.5, 400.0, false) and not free.climb_abort, "with nothing in the way the pull is for the wall") and ok
	ok = check(not MovementSim.start_climb(free, [wall], Vector2(201.0, 148.5), Vector2.RIGHT, 0.5, 400.0, false), "and a body already climbing cannot start another") and ok
	return ok


## The review's case: the tongue (y = 148.5) clears a 10 x 10 platform at
## (170, 150), but the body, 145 to 155, cannot. The climb is started knowing only
## the room's solids (as it was in the review), so the pull itself has to meet the
## platform: it stops there and lets go (never crushed, never inside it), at any
## pull speed.
func _platform_in_the_way() -> bool:
	var cfg := load("res://src/player/movement.tres") as MovementConfig
	var wall := Rect2(200.0, 0.0, 10.0, 300.0)
	var movers := Movers.new([PlatformPath.new("p", Rect2i(17, 15, 1, 1), Vector2i.DOWN, 1, 10.0, 100.0)])
	var ok := true
	for speed in [400.0, 2000.0]:
		var s := MovementSim.State.new()
		s.position = Vector2(160.0, 150.0)
		var started := MovementSim.start_climb(s, [wall], Vector2(201.0, 148.5), Vector2.RIGHT, 0.5, speed, false)
		var released := false
		for tick in 30:
			MovementSim.step(cfg, s, [wall], 0.0, false, false, 1.0 / 60.0, movers, tick)
			if s.released:
				released = true
				break
		var box := Rect2(s.position - MovementSim.HALF, MovementSim.HALF * 2.0)
		ok = check(started and released and not s.crushed and not box.intersects(movers.rects(1)[0]), "a platform the tongue clears but the body cannot stops the pull at %.0f px/s (x %.1f, crushed %s)" % [speed, s.position.x, s.crushed]) and ok
	return ok


## `lash` only attacks and `climb` is the one that sticks: a climb sticks at
## once, one that cannot stick is a plain lash, and without Tongue Climb it does
## nothing.
func _climb_button_cases(world: Node, player: Player, tongue: Node, ab: Abilities) -> bool:
	var state: Node = root.get_node("GameState")
	ab.tongue_climb = true
	ab.climb_breakable = true
	ab.climb_ceiling = true
	ab.climb_land_to_restick = false
	ab.climb_hang_while_held = true
	ab.climb_release_jump = false # a tapped climb drops him here; the jump has its own cases
	tongue.scripted_held = true

	# A plain lash never climbs, however long the key is held.
	var ok := true
	for cell: Vector2i in [Vector2i(17, 12), Vector2i(15, 12)]:
		_put(world, cell)
		tongue.lash()
		var seen := await _watch(player, tongue)
		ok = check(not seen["climbed"], "a held lash at a wall does not climb (from %s)" % cell) and ok
	_put(world, Vector2i(7, 16))
	tongue.lash(true)
	var saw := await _watch(player, tongue)
	ok = check(not saw["climbed"], "a held up-lash at the slab does not hang him") and ok

	# A climb sticks the moment the tip strikes, with no wait.
	_put(world, Vector2i(19, 12))
	tongue.lash(false, true)
	ok = check(tongue.phase == CLIMB_PHASE, "pressed to the wall, a climb holds it at once") and ok
	_put(world, Vector2i(15, 12))
	tongue.lash(false, true)
	var stuck := false
	for i in 60:
		await physics_frame
		stuck = stuck or tongue.phase == STICK_PHASE
		if player.hanging():
			break
	ok = check(player.hanging() and not stuck, "a climb at a far wall pulls him with no stick first") and ok

	# A climb that hits nothing is a plain lash.
	_put(world, Vector2i(17, 12))
	player.facing = -1
	tongue.lash(false, true)
	saw = await _watch(player, tongue)
	ok = check(not saw["climbed"], "a climb that misses is a plain lash") and ok

	# The real presses, through the tests' stand-ins.
	ab.tongue_climb = false
	_put(world, Vector2i(17, 12))
	tongue.scripted_climb = true
	await ticks(3)
	ok = check(not tongue.active and tongue.buffer_left <= 0.0, "without Tongue Climb the climb button does nothing") and ok
	tongue.scripted_lash = true
	tongue.scripted_climb = true
	await physics_frame
	ok = check(tongue.active, "and a lash pressed with it is still made") and ok
	saw = await _watch(player, tongue)
	ok = check(not saw["climbed"], "as a plain lash") and ok
	ab.tongue_climb = true
	_put(world, Vector2i(17, 12))
	await ticks(5)
	tongue.scripted_lash = true
	tongue.scripted_climb = true
	ok = check(await until(func() -> bool: return player.hanging(), 60) >= 0, "both on one tick: the climb is made") and ok
	_put(world, Vector2i(7, 16))
	await ticks(5)
	tongue.scripted_up = true
	tongue.scripted_climb = true
	ok = check(await until(func() -> bool: return player.hanging() and player.climbing_ceiling(), 60) >= 0, "look-up and climb hang him from the slab") and ok
	tongue.scripted_up = false

	# The real keys: C with look-up and a direction held hangs him while it is
	# held and drops him if it was only tapped; X pressed meanwhile changes nothing.
	tongue.scripted = false
	for hold in [false, true]:
		_put(world, Vector2i(7, 16))
		await ticks(5)
		Input.action_press("move_left")
		Input.action_press("look_up")
		Input.action_press("climb")
		# The highest he gets: a tapped climb drops him on the tick he arrives.
		var top := INF
		for i in 40:
			await physics_frame
			if not hold and i == 1:
				Input.action_release("climb")
			top = minf(top, player.global_position.y)
		var arrived := absf(top - (120.0 + 5.0 + MovementSim.CLIMB_GAP)) < 0.5
		ok = check(arrived and player.hanging() == hold, "C %s at the slab %s" % ["held" if hold else "tapped", "keeps him hanging" if hold else "pulls him up and drops him"]) and ok
		if hold:
			Input.action_press("lash")
			await ticks(2)
			Input.action_release("lash")
			await ticks(10)
			ok = check(player.hanging(), "pressing and letting go of X while hanging from C does not drop him") and ok
			Input.action_release("climb")
			await ticks(3)
			ok = check(not player.climbing(), "and letting go of C does") and ok
		Input.action_release("climb")
		Input.action_release("look_up")
		Input.action_release("move_left")
		tongue.clear()
		await ticks(2)
	tongue.scripted = true

	# Taking the power away while the climb's tip is still going out, or while the press is kept.
	ab.climb_zip_speed = 400.0
	_put(world, Vector2i(15, 12))
	tongue.lash(false, true)
	ok = check(tongue.active and tongue.phase == 0, "a climb is on its way out") and ok
	tongue.scripted_climb = true
	await physics_frame
	ok = check(tongue.buffer_left > 0.0, "and a second climb press is kept") and ok
	ab.tongue_climb = false
	state.abilities_changed.emit()
	ok = check(tongue.buffer_left <= 0.0, "turning Tongue Climb off forgets the kept climb") and ok
	saw = await _watch(player, tongue)
	ok = check(not saw["climbed"], "and the one on its way does not climb") and ok
	ab.tongue_climb = true
	tongue.clear()
	return ok


## Hang while held (`climb_hang_while_held`): a hang has no timer and lasts as long
## as the climb key is down; letting go drops him, after the pull if it was coming.
func _hang_while_held_cases(world: Node, player: Player, tongue: Node, ab: Abilities) -> bool:
	var state: Node = root.get_node("GameState")
	var ok := check(Abilities.new().climb_hang_while_held, "hang while held is on by default")
	ok = check(not Abilities.from_dict({"climb_hang_while_held": false}).climb_hang_while_held and Abilities.from_dict({"climb_hang_while_held": true}).climb_hang_while_held, "it round-trips through a save, off as well as on") and ok
	ab.tongue_climb = true
	ab.climb_ceiling = true
	ab.climb_land_to_restick = true
	ab.climb_hang_while_held = true
	ab.climb_release_jump = false # these cases test the drop (the dev-tools setting)
	tongue.scripted_held = true

	# Held: still hanging after four times the hold, never wiggling.
	_put(world, Vector2i(17, 12))
	tongue.lash(false, true)
	await until(func() -> bool: return player.hanging(), 60)
	var wiggled := false
	var still := true
	for i in int(ab.climb_hold * 4.0 * 60.0):
		await physics_frame
		wiggled = wiggled or player.wiggling()
		still = still and player.hanging()
	ok = check(still and not wiggled, "held, he is still hanging after 4x the hold and never wiggles") and ok

	# Let go: he drops, the tongue goes back, and Land before re-stick does not lock him.
	tongue.scripted_held = false
	await physics_frame
	await physics_frame
	ok = check(not player.climbing() and not player.climb_locked(), "letting go drops him and does not lock re-sticking") and ok
	ok = check(await until(func() -> bool: return not tongue.active, 90) >= 0, "and the tongue goes back in") and ok
	await until(func() -> bool: return tongue.cooldown_left <= 0.0, 60)
	tongue.scripted_held = true
	tongue.lash(false, true)
	ok = check(await until(func() -> bool: return player.hanging(), 60) >= 0, "he can stick again in the air at once") and ok
	tongue.clear()

	# Let go while still being pulled: he arrives, then drops.
	var old_zip := ab.climb_zip_speed
	ab.climb_zip_speed = 60.0
	_put(world, Vector2i(17, 12))
	tongue.lash(false, true)
	await until(func() -> bool: return player.climbing() and not player.hanging(), 60)
	var wall_x := 200.0 - 5.0 - MovementSim.CLIMB_GAP # where the hang is, from the earlier cases
	var from_x := player.global_position.x
	tongue.scripted_held = false
	var most_x := from_x
	for i in 90:
		await physics_frame
		most_x = maxf(most_x, player.global_position.x)
		if not player.climbing():
			break
	ok = check(not player.climbing() and absf(most_x - wall_x) < 1.0, "let go during the pull, he still arrives (x %.1f of %.1f) and then drops" % [most_x, wall_x]) and ok
	ab.climb_zip_speed = old_zip
	tongue.clear()

	# A tap of the climb pulls him in and drops him on arrival.
	tongue.scripted_held = false
	_put(world, Vector2i(17, 12))
	tongue.lash(false, true)
	var saw := await _watch(player, tongue)
	ok = check(saw["climbed"] and not player.climbing(), "a tapped climb pulls him to the wall and drops him") and ok

	# Jump off while held: the tongue goes in at once.
	tongue.scripted_held = true
	_put(world, Vector2i(17, 12))
	tongue.lash(false, true)
	await until(func() -> bool: return player.hanging(), 60)
	player.scripted_jump_pressed = true
	await physics_frame
	await physics_frame
	ok = check(not player.climbing() and not tongue.active, "a jump off a held hang pulls the tongue in at once") and ok
	tongue.clear()

	# Ceiling hang by an up-lash, held until let go.
	_put(world, Vector2i(7, 16))
	tongue.lash(true, true)
	await until(func() -> bool: return player.hanging(), 60)
	for i in 120:
		await physics_frame
	ok = check(player.climbing_ceiling(), "an up climb held at a ceiling hangs him until the key is let go") and ok
	tongue.scripted_held = false
	await physics_frame
	await physics_frame
	ok = check(not player.climbing(), "and letting go drops him from it") and ok
	tongue.clear()

	# Turned off in the panel mid-hang: he must not stay stuck.
	tongue.scripted_held = true
	_put(world, Vector2i(17, 12))
	tongue.lash(false, true)
	await until(func() -> bool: return player.hanging(), 60)
	ab.climb_hang_while_held = false
	state.abilities_changed.emit()
	await physics_frame
	await physics_frame
	ok = check(not player.climbing(), "turning the switch off mid-hang drops him") and ok
	tongue.clear()

	# Off again: the timed hang is as it was.
	ab.climb_land_to_restick = false
	_put(world, Vector2i(17, 12))
	tongue.lash(false, true)
	await until(func() -> bool: return player.hanging(), 60)
	ok = check(await until(func() -> bool: return not player.climbing(), 90) >= 0, "with the switch off a held hang still runs out") and ok
	tongue.scripted_held = true
	tongue.clear()
	ab.climb_release_jump = true
	return ok


## Jump on release (`climb_release_jump`): letting go of climb jumps him off the
## hang, full height or cut short, so tapping climb alone goes up a wall.
func _release_jump_cases(world: Node, player: Player, tongue: Node, ab: Abilities) -> bool:
	var fresh := Abilities.new()
	var ok := check(fresh.climb_release_jump and fresh.climb_release_jump_full, "jump on release is on, and full, by default")
	var off := Abilities.from_dict({"climb_release_jump": false, "climb_release_jump_full": false})
	ok = check(not off.climb_release_jump and not off.climb_release_jump_full, "both switches round-trip through a save") and ok

	var still := MovementSim.State.new()
	MovementSim.ask_release_jump(still, true)
	ok = check(not still.release_jump, "asking a body that is not climbing for a release jump does nothing") and ok
	still.position = Vector2(150.0, 150.0)
	MovementSim.start_climb(still, [Rect2(200.0, 0.0, 10.0, 300.0)], Vector2(201.0, 148.5), Vector2.RIGHT, INF, 400.0, false)
	MovementSim.ask_release_jump(still, true)
	MovementSim.release_climb(still)
	ok = check(not still.release_jump and not still.release_jump_full, "letting go any other way forgets the request") and ok

	ab.tongue_climb = true
	ab.climb_ceiling = true
	ab.climb_hang_while_held = true
	ab.climb_release_jump = true

	# Off a wall: a ground jump on its own, and the tongue is in at once.
	var rises: Array[float] = []
	for full in [true, false]:
		ab.climb_release_jump_full = full
		tongue.scripted_held = true
		_put(world, Vector2i(17, 12))
		await ticks(5)
		tongue.lash(false, true)
		await until(func() -> bool: return player.hanging(), 60)
		var from_y := player.global_position.y
		tongue.scripted_held = false
		var left := await until(func() -> bool: return not player.climbing(), 5)
		ok = check(left >= 0 and player.jumped_off_climb() and is_equal_approx(player.velocity.y, -player.config.jump_speed), "letting go on a wall jumps him (full %s, %.0f)" % [full, player.velocity.y]) and ok
		await physics_frame
		ok = check(not tongue.active and tongue.cooldown_left > 0.0, "and the tongue is in, cooling down") and ok
		var top := player.global_position.y
		for i in 60:
			await physics_frame
			top = minf(top, player.global_position.y)
		rises.append(from_y - top)
		tongue.clear()
	ok = check(rises[0] > rises[1] + 5.0, "a full release jump goes higher than a short one (%.1f against %.1f)" % [rises[0], rises[1]]) and ok
	ab.climb_release_jump_full = true

	# A full release jump is as high as a wall jump with the jump key held.
	tongue.scripted_held = true
	_put(world, Vector2i(17, 12))
	await ticks(5)
	tongue.lash(false, true)
	await until(func() -> bool: return player.hanging(), 60)
	var hang_y := player.global_position.y
	player.scripted_jump_held = true
	player.scripted_jump_pressed = true
	var held_top := hang_y
	for i in 60:
		await physics_frame
		held_top = minf(held_top, player.global_position.y)
	player.scripted_jump_held = false
	ok = check(absf((hang_y - held_top) - rises[0]) < 0.5, "full is as high as a held wall jump (%.1f, held %.1f)" % [rises[0], hang_y - held_top]) and ok
	tongue.clear()

	# Let go during the pull: he arrives, then jumps.
	var old_zip := ab.climb_zip_speed
	ab.climb_zip_speed = 60.0
	tongue.scripted_held = true
	_put(world, Vector2i(17, 12))
	await ticks(5)
	tongue.lash(false, true)
	await until(func() -> bool: return player.climbing() and not player.hanging(), 60)
	tongue.scripted_held = false
	var jumped := await until(func() -> bool: return player.jumped_off_climb(), 90)
	ok = check(jumped >= 0 and absf(player.global_position.x - HANG_X) < 1.5 and player.velocity.y < 0.0, "let go during the pull, he arrives (x %.1f) and then jumps" % player.global_position.x) and ok
	ab.climb_zip_speed = old_zip
	tongue.clear()

	# From a ceiling: the spare ground jump is used at once and the air jump kept.
	tongue.scripted_held = true
	_put(world, Vector2i(7, 16))
	await ticks(5)
	tongue.lash(true, true)
	await until(func() -> bool: return player.hanging(), 60)
	tongue.scripted_held = false
	await until(func() -> bool: return not player.climbing(), 5)
	var s: MovementSim.State = player._state
	ok = check(s.jumped and not s.air_jumped and not s.spare_jump and s.air_left == ab.air_jumps, "letting go at a ceiling spends the spare jump and keeps the air jump") and ok
	tongue.clear()

	# Tap, tap, tap: climb alone gains height up the wall.
	_put(world, Vector2i(17, 16))
	await ticks(10)
	var heights: Array[float] = [player.global_position.y]
	for tap in 3:
		tongue.scripted_held = false
		tongue.scripted_climb = true
		var off_wall := await until(func() -> bool: return player.jumped_off_climb(), 60)
		if off_wall < 0:
			break
		# Up to the top of the jump, where the next tap is made.
		await until(func() -> bool: return player.velocity.y >= 0.0, 60)
		heights.append(player.global_position.y)
	var rising := heights.size() == 4
	for i in range(1, heights.size()):
		rising = rising and heights[i] < heights[i - 1] - 5.0
	ok = check(rising, "three taps of climb go up the wall with no jump key (y %s)" % [heights]) and ok
	tongue.scripted_held = true
	tongue.clear()
	return ok


## The climb-up button (`climb_up`, V) and the sideways speed a ceiling keeps
## (`climb_ceiling_carry`). The fixture's slab runs from x = 40 to 110.
func _climb_up_cases(world: Node, player: Player, tongue: Node, ab: Abilities) -> bool:
	var state: Node = root.get_node("GameState")
	var ok := check(Abilities.new().climb_ceiling_carry and not Abilities.from_dict({"climb_ceiling_carry": false}).climb_ceiling_carry, "keeping speed is on by default and round-trips off")

	var cfg := load("res://src/player/movement.tres") as MovementConfig
	var slab := Rect2(100.0, 100.0, 100.0, 10.0)
	var s := MovementSim.State.new()
	s.position = Vector2(150.0, 140.0)
	s.climb_carry_x = 50.0
	MovementSim.start_climb(s, [slab], Vector2(150.0, 109.0), Vector2.UP, INF, 400.0, false)
	ok = check(s.climb_carry_x == 0.0, "a new climb starts with nothing carried") and ok
	for i in 30:
		if s.climb == MovementSim.CLIMB_HOLD:
			break
		MovementSim.step(cfg, s, [slab], 0.0, false, false, 1.0 / 60.0)
	s.climb_carry_x = 50.0
	MovementSim.drop_climb(cfg, s)
	ok = check(s.velocity == Vector2(50.0, 0.0) and s.climb_carry_x == 0.0, "letting go gives the carried speed back, once") and ok

	ab.tongue_climb = true
	ab.climb_ceiling = true
	ab.climb_hang_while_held = true
	ab.climb_release_jump = true
	ab.climb_release_jump_full = true
	tongue.scripted_held = true

	_put(world, Vector2i(7, 16))
	await ticks(5)
	tongue.scripted_climb_up = true
	ok = check(await until(func() -> bool: return player.hanging() and player.climbing_ceiling(), 60) >= 0, "climb up alone hangs him from the slab") and ok
	await ticks(120)
	ok = check(player.hanging(), "and holds him there") and ok
	tongue.scripted_held = false
	var left := await until(func() -> bool: return player.jumped_off_climb(), 5)
	await physics_frame
	ok = check(left >= 0 and not tongue.active, "letting go jumps him and pulls the tongue in") and ok

	# The wall beside him does not turn it sideways, and a lash on the same tick loses.
	tongue.scripted_held = true
	_put(world, Vector2i(7, 16))
	await ticks(5)
	tongue.scripted_climb_up = true
	tongue.scripted_climb = true
	tongue.scripted_lash = true
	ok = check(await until(func() -> bool: return player.hanging() and player.climbing_ceiling(), 60) >= 0, "with climb and lash on the same tick, climb up wins") and ok
	tongue.clear()

	ab.tongue_climb = false
	_put(world, Vector2i(7, 16))
	await ticks(5)
	tongue.scripted_climb_up = true
	await ticks(3)
	ok = check(not tongue.active and tongue.buffer_left <= 0.0, "without Tongue Climb climb up does nothing") and ok
	ab.tongue_climb = true

	# A press kept while the tongue is busy is still made upward.
	_put(world, Vector2i(7, 16))
	await ticks(5)
	tongue.lash()
	await ticks(2)
	while tongue.active:
		await physics_frame
	tongue.cooldown_left = 0.05
	tongue.scripted_climb_up = true
	await physics_frame
	ok = check(tongue.buffer_left > 0.0, "a climb-up press in the cooldown is kept") and ok
	ok = check(await until(func() -> bool: return player.hanging() and player.climbing_ceiling(), 60) >= 0, "and is made upward") and ok
	tongue.clear()
	_put(world, Vector2i(7, 16))
	await ticks(5)
	tongue.cooldown_left = 0.05
	tongue.scripted_climb_up = true
	await physics_frame
	ab.tongue_climb = false
	state.abilities_changed.emit()
	ok = check(tongue.buffer_left <= 0.0, "taking Tongue Climb away forgets it") and ok
	ab.tongue_climb = true

	# The real keys: V holds the hang; X and C pressed meanwhile do not take it over.
	tongue.scripted = false
	_put(world, Vector2i(7, 16))
	await ticks(5)
	Input.action_press("climb_up")
	ok = check(await until(func() -> bool: return player.hanging(), 60) >= 0, "the real V hangs him") and ok
	for other: String in ["lash", "climb"]:
		Input.action_press(other)
		await ticks(2)
		Input.action_release(other)
		await ticks(3)
	await ticks(20)
	ok = check(player.hanging(), "X and C pressed while hanging from V do not drop him") and ok
	Input.action_release("climb_up")
	await ticks(3)
	ok = check(not player.climbing(), "and letting go of V does") and ok
	tongue.clear()
	tongue.scripted = true

	# Sideways speed: kept through a ceiling climb, or not.
	var after: Array[float] = []
	for carry in [true, false]:
		ab.climb_ceiling_carry = carry
		tongue.scripted_held = true
		_put(world, Vector2i(6, 16))
		await ticks(5)
		player.velocity.x = player.config.run_speed
		player.scripted_x = 1.0
		tongue.scripted_climb_up = true
		await until(func() -> bool: return player.hanging(), 60)
		tongue.scripted_held = false
		await until(func() -> bool: return player.jumped_off_climb(), 5)
		after.append(player.velocity.x)
		tongue.clear()
	ok = check(after[0] >= player.config.run_speed - 0.1 and after[1] < 15.0, "he leaves a ceiling at the speed he had (%.1f), or from still with the switch off (%.1f)" % [after[0], after[1]]) and ok

	# The drop (Jump on release off) keeps it too.
	ab.climb_ceiling_carry = true
	ab.climb_release_jump = false
	tongue.scripted_held = true
	_put(world, Vector2i(6, 16))
	await ticks(5)
	player.velocity.x = player.config.run_speed
	player.scripted_x = 1.0
	tongue.scripted_climb_up = true
	await until(func() -> bool: return player.hanging(), 60)
	tongue.scripted_held = false
	await until(func() -> bool: return not player.climbing(), 5)
	ok = check(player.velocity.x >= player.config.run_speed - 0.1, "a drop keeps it too (%.1f)" % player.velocity.x) and ok
	tongue.clear()
	ab.climb_release_jump = true

	# A wall climb carries nothing.
	tongue.scripted_held = true
	_put(world, Vector2i(17, 12))
	await ticks(5)
	player.velocity.x = player.config.run_speed
	tongue.scripted_climb = true
	await until(func() -> bool: return player.hanging(), 60)
	tongue.scripted_held = false
	await until(func() -> bool: return player.jumped_off_climb(), 5)
	ok = check(is_zero_approx(player.velocity.x), "a wall climb keeps no sideways speed (%.1f)" % player.velocity.x) and ok
	tongue.clear()

	# Placing him (death, retry, warp) after a carrying hang leaves him at rest.
	tongue.scripted_held = true
	_put(world, Vector2i(6, 16))
	await ticks(5)
	player.velocity.x = player.config.run_speed
	tongue.scripted_climb_up = true
	await until(func() -> bool: return player.hanging(), 60)
	player.jump_off_climb(true)
	player._state.climb_carry_x = 50.0
	player.place(world.current.position + Grid.cell_center(Vector2i(6, 16)), world.current.world_rects())
	ok = check(player.velocity == Vector2.ZERO, "a respawn leaves no speed behind") and ok
	ok = check(not player._state.release_jump and not player._state.release_jump_full and player._state.climb_carry_x == 0.0, "and no release request or carried speed") and ok

	# Tap, tap, tap with right held: he swings along under the slab. This is the
	# carried speed of a pull and a drop, so the ceiling swing (which a tap while
	# moving now makes, see climb_swing_test) is off for it.
	var swing_before := ab.climb_swing
	ab.climb_swing = false
	_put(world, Vector2i(4, 16))
	await ticks(10)
	player.scripted_x = 1.0
	var along: Array[float] = [player.global_position.x]
	for tap in 2:
		tongue.scripted_held = false
		tongue.scripted_climb_up = true
		if await until(func() -> bool: return player.jumped_off_climb(), 60) < 0:
			break
		await ticks(8)
		along.append(player.global_position.x)
	ok = check(along.size() == 3 and along[1] > along[0] + 3.0 and along[2] > along[1] + 3.0, "tapping climb up with right held moves him along the ceiling (x %s)" % [along]) and ok
	ab.climb_swing = swing_before
	player.scripted_x = 0.0
	tongue.scripted_held = true
	tongue.clear()
	return ok


## A release from a ceiling only bumps it, even at its edge, and a ceiling pull
## that is cut short carries no speed.
func _ceiling_edge_and_cut_pull_cases() -> bool:
	var cfg := load("res://src/player/movement.tres") as MovementConfig
	var slab := Rect2(100.0, 100.0, 100.0, 10.0)
	var ok := true
	# 1.5 px of him is under the slab's left edge, at rest or carrying away from it.
	for carry: float in [0.0, -90.0]:
		for full: bool in [true, false]:
			var s := MovementSim.State.new()
			s.position = Vector2(100.0 - MovementSim.HALF.x + 1.5, 140.0)
			MovementSim.start_climb(s, [slab], Vector2(s.position.x, 109.0), Vector2.UP, INF, 400.0, false)
			for i in 30:
				if s.climb == MovementSim.CLIMB_HOLD:
					break
				MovementSim.step(cfg, s, [slab], 0.0, false, false, 1.0 / 60.0)
			var hung := s.climb == MovementSim.CLIMB_HOLD
			s.climb_carry_x = carry
			MovementSim.ask_release_jump(s, full)
			var top := INF
			for i in 40:
				MovementSim.step(cfg, s, [slab], signf(carry), false, false, 1.0 / 60.0)
				top = minf(top, s.position.y - MovementSim.HALF.y)
			ok = check(hung and top >= slab.end.y - 0.001, "a release at a ceiling's edge (carry %.0f, full %s) never takes him above its underside (top %.1f)" % [carry, full, top]) and ok

	# A ledge in the way of the pull: he is let go there with no sideways speed.
	var ledge := Rect2(100.0, 130.0, 3.0, 4.0)
	var cut := MovementSim.State.new()
	cut.position = Vector2(106.0, 160.0)
	MovementSim.start_climb(cut, [slab, ledge], Vector2(106.0, 109.0), Vector2.UP, INF, 400.0, false)
	cut.climb_carry_x = 90.0
	var aborted := cut.climb_abort
	for i in 30:
		MovementSim.step(cfg, cut, [slab, ledge], 0.0, false, false, 1.0 / 60.0)
		if cut.released:
			break
	ok = check(aborted and cut.released and cut.velocity.x == 0.0, "a ceiling pull cut short carries no speed (%.1f)" % cut.velocity.x) and ok
	var early := MovementSim.State.new()
	early.position = Vector2(150.0, 160.0)
	MovementSim.start_climb(early, [slab], Vector2(150.0, 109.0), Vector2.UP, INF, 60.0, false)
	early.climb_carry_x = 90.0
	MovementSim.drop_climb(cfg, early)
	ok = check(early.velocity.x == 0.0, "nor does a drop before he arrives (%.1f)" % early.velocity.x) and ok
	return ok


## Letting go of climb while the player is not in control drops him; it does not jump.
func _blocked_release_cases(world: Node, player: Player, tongue: Node, ab: Abilities) -> bool:
	ab.tongue_climb = true
	ab.climb_hang_while_held = true
	ab.climb_release_jump = true
	var ok := true

	# Let go while a panel is open.
	tongue.scripted_held = true
	_put(world, Vector2i(17, 12))
	await ticks(5)
	tongue.lash(false, true)
	await until(func() -> bool: return player.hanging(), 60)
	world.acquire_modal("dev")
	await ticks(3)
	tongue.scripted_held = false
	world.release_modal("dev")
	var jumped := false
	for i in 10:
		await physics_frame
		jumped = jumped or player.jumped_off_climb()
	ok = check(not jumped and not player.climbing(), "letting go while a panel is open drops him with no jump") and ok

	# Still holding after the panel shuts, then letting go to give the controls back (the real key).
	tongue.scripted = false
	_put(world, Vector2i(17, 12))
	await ticks(5)
	Input.action_press("climb")
	await until(func() -> bool: return player.hanging(), 60)
	world.acquire_modal("dev")
	await ticks(3)
	world.release_modal("dev")
	await ticks(5)
	var kept := player.hanging()
	Input.action_release("climb")
	jumped = false
	for i in 10:
		await physics_frame
		jumped = jumped or player.jumped_off_climb()
	ok = check(kept and not jumped and not player.climbing(), "the release that gives the controls back drops him with no jump") and ok
	tongue.clear()
	tongue.scripted = true

	# Back in control and still holding: the next release jumps as usual.
	tongue.scripted_held = true
	_put(world, Vector2i(17, 12))
	await ticks(5)
	tongue.lash(false, true)
	await until(func() -> bool: return player.hanging(), 60)
	world.acquire_modal("dev")
	await ticks(3)
	world.release_modal("dev")
	await ticks(5)
	tongue.scripted_held = false
	ok = check(await until(func() -> bool: return player.jumped_off_climb(), 5) >= 0, "held on after a panel, a later release jumps") and ok
	tongue.scripted_held = true
	tongue.clear()
	return ok


func _defaults(ab: Abilities) -> bool:
	var ok := check(not ab.tongue_climb and ab.climb_hold == 0.5 and ab.climb_wiggle == 0.2 and ab.climb_zip_speed == 400.0, "the starting values are 0.5 s, a 0.2 s wiggle and a 400 px/s pull, off")
	ok = check(ab.climb_breakable and ab.climb_ceiling and not ab.climb_land_to_restick, "breakable and ceilings on, land before re-stick off") and ok
	ok = check(ab.climb_hang_while_held, "Hang while held starts on") and ok
	var round_trip := Abilities.from_dict(ab.to_dict())
	return check(round_trip.climb_hold == ab.climb_hold and round_trip.climb_breakable == ab.climb_breakable, "they round-trip through a save") and ok


## Puts the player in a cell of the fixture room, facing right, and clears the tongue.
func _put(world: Node, cell: Vector2i) -> void:
	var player: Player = world.get_node("Player")
	var tongue: Node = world.get_node("TongueLash")
	tongue.clear()
	player.scripted_x = 0.0
	player.place(world.current.position + Grid.cell_center(cell), world.current.world_rects())
	player.facing = 1


## Presses jump for one tick. Says what it did: "ground" (a ground, coyote or
## spare jump), "air" (the air jump) or "none".
func _press(player: Player) -> String:
	player.scripted_jump_pressed = true
	await physics_frame
	if player._state.air_jumped:
		return "air"
	return "ground" if player._state.jumped else "none"


## Plays on until the tongue is back in; says whether Freddy climbed meanwhile.
func _watch(player: Player, tongue: Node) -> Dictionary:
	var climbed := false
	for i in 120:
		await physics_frame
		climbed = climbed or player.climbing()
		if not tongue.active:
			break
	return {"climbed": climbed}


## Hits the wall has taken, or -1 if it is gone.
func _damage(room: Room) -> int:
	var wall := room.wall_at(Rect2(Vector2(262.0, 142.0), Vector2(2, 2)))
	return wall.damage if wall != null else -1
