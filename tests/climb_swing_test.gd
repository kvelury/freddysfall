extends TestCase

## The ceiling swing of Tongue Climb (`SwingSim`): a tap of climb up while moving
## swings Freddy along the ceiling instead of pulling him up, and a hold pulls him
## up as it always did. The pure part is run against rectangles;
## the rest in the climb fixture room, whose slab runs from x = 40 to 110 with its
## underside at y = 120.

const FIXTURE := "res://tests/fixtures/worlds/climb/"
const DT := 1.0 / 60.0
## A ceiling (underside y = 120), a floor 65 px under the anchor, and the anchor
## the tongue stuck to, with the body's centre 60 px under it.
const CEILING := Rect2(0.0, 100.0, 400.0, 20.0)
const FLOOR := Rect2(0.0, 185.0, 400.0, 20.0)
const ANCHOR := Vector2(150.0, 120.0)


func _initialize() -> void:
	watchdog()
	_run()


func _run() -> void:
	var ok := _pure_cases()
	ok = await _scene_cases() and ok
	finish("CLIMB SWING", ok)


# ---- pure ------------------------------------------------------------------

func _cfg() -> MovementConfig:
	return load("res://src/player/movement.tres") as MovementConfig


## A swing started from under the anchor at `speed` px/s sideways.
func _begin(speed: float, air_jumps := 1, rope := 60.0) -> Array:
	var s := MovementSim.State.new()
	s.position = ANCHOR + Vector2(0.0, rope)
	s.velocity = Vector2(speed, 0.0)
	s.air_jumps = air_jumps
	var sw := SwingSim.Swing.new()
	sw.anchor = ANCHOR
	SwingSim.start(s, sw, 0.0, _cfg().gravity)
	return [s, sw]


## Runs a swing until it ends or `max_ticks` pass. Returns what it came to, the
## state, the ticks it took and the highest point (least y) it reached.
func _run_swing(speed: float, rects: Array, max_ticks := 240, jump_at := -1, rope := 60.0, input_x := 0.0) -> Dictionary:
	var made := _begin(speed, 1, rope)
	var s: MovementSim.State = made[0]
	var sw: SwingSim.Swing = made[1]
	var result := SwingSim.Result.GOING
	var ticks_taken := 0
	var top := s.position.y
	for i in max_ticks:
		ticks_taken += 1
		result = SwingSim.step(_cfg(), s, sw, rects, input_x, i == jump_at, DT)
		top = minf(top, s.position.y)
		if result != SwingSim.Result.GOING:
			break
	return {"result": result, "s": s, "sw": sw, "ticks": ticks_taken, "top": top}


func _pure_cases() -> bool:
	var rects: Array = [CEILING, FLOOR]
	var ok := check(SwingSim.moving(90.0, 0.0, 30.0) and SwingSim.moving(0.0, 1.0, 30.0) and not SwingSim.moving(10.0, 0.0, 30.0), "a swing needs speed or an arrow")

	# Starting: the body hangs under the anchor with the speed turned along the arc.
	var made := _begin(90.0)
	var started: MovementSim.State = made[0]
	var started_sw: SwingSim.Swing = made[1]
	ok = check(started.climb == MovementSim.CLIMB_HOLD and is_equal_approx(started_sw.length, 60.0), "it starts as a hang from the ceiling with a 60 px rope") and ok
	ok = check(is_equal_approx(started.velocity.x, 260.0) and absf(started.velocity.y) < 0.01, "at least 260 px/s along the arc (%s)" % started.velocity) and ok
	made = _begin(-120.0)
	var back: MovementSim.State = made[0]
	ok = check(is_equal_approx(back.velocity.x, -260.0), "and goes the way he was going (%s)" % back.velocity) and ok

	# It is let go of at the release angle, flying forward and up.
	var launched := _run_swing(90.0, rects)
	var bs: MovementSim.State = launched["s"]
	ok = check(launched["result"] == SwingSim.Result.LAUNCHED, "launched at the release angle (%d, %d ticks)" % [launched["result"], launched["ticks"]]) and ok
	ok = check(bs.position.x > ANCHOR.x + 30.0 and bs.velocity.x > 50.0 and bs.velocity.y < -50.0, "forward and up: x %.1f, v %s" % [bs.position.x, bs.velocity]) and ok
	ok = check(bs.climb == MovementSim.CLIMB_NONE and not bs.spare_jump and bs.air_left == 1 and bs.released, "the launch counts as his jump: no spare jump, the air jump kept") and ok

	# The floor: a swing reaches the release angle, so a tap always launches, at least
	# `launch` fast, on any rope and from any speed.
	var open: Array = [CEILING]
	var fastest := 0.0
	for rope in [30.0, 60.0, 100.0, 140.0]:
		for speed in [0.0, 30.0, 90.0]:
			var h := _run_swing(speed, open, 400, -1, rope)
			var hs: MovementSim.State = h["s"]
			var hsw: SwingSim.Swing = h["sw"]
			ok = check(h["result"] == SwingSim.Result.LAUNCHED and hs.velocity.length() >= hsw.launch - 0.5 and hs.velocity.x > 0.0 and hs.velocity.y < 0.0, "a %d px/s tap on a %d px rope launches forward and up at %.0f" % [int(speed), int(rope), hs.velocity.length()]) and ok
			fastest = maxf(fastest, hs.velocity.length())
	var quick := _run_swing(600.0, open, 400, -1, 60.0)
	var slow := _run_swing(30.0, open, 400, -1, 60.0)
	var quick_s: MovementSim.State = quick["s"]
	var slow_s: MovementSim.State = slow["s"]
	ok = check(quick_s.velocity.length() > slow_s.velocity.length() + 50.0, "a faster run-in launches faster (%.0f against %.0f)" % [quick_s.velocity.length(), slow_s.velocity.length()]) and ok
	var pumped := _run_swing(30.0, open, 400, -1, 60.0, 1.0)
	var braked := _run_swing(30.0, open, 400, -1, 60.0, -1.0)
	var pumped_s: MovementSim.State = pumped["s"]
	var braked_s: MovementSim.State = braked["s"]
	ok = check(pumped_s.velocity.length() > slow_s.velocity.length() and braked["result"] == SwingSim.Result.LAUNCHED and braked_s.velocity.length() >= 169.0, "arrows with the swing add speed, against it never drop it below the floor (%.0f, %.0f, %.0f)" % [pumped_s.velocity.length(), slow_s.velocity.length(), braked_s.velocity.length()]) and ok
	var floor_jump := _run_swing(90.0, open, 240, 8)
	var hj: MovementSim.State = floor_jump["s"]
	ok = check(floor_jump["result"] == SwingSim.Result.JUMPED and is_equal_approx(hj.velocity.y, -_cfg().jump_speed) and hj.air_left == 1, "a jump is the same swing-jump") and ok
	var floor_wall := _run_swing(90.0, open + [Rect2(190.0, 100.0, 20.0, 200.0)])
	var hw: MovementSim.State = floor_wall["s"]
	ok = check(floor_wall["result"] == SwingSim.Result.BLOCKED and hw.position.x <= 185.01, "a wall still stops it without going through") and ok

	# A short rope reaches the release angle before the tap time is up. With the key
	# still down (`undecided`) he waits there on the tongue; let go, he launches as he
	# would have, held on, he is reeled in to the hang, and a jump is still a swing-jump.
	var plain := _run_swing(90.0, open, 400, -1, 12.0)
	var plain_s: MovementSim.State = plain["s"]
	var wait := _begin(90.0, 1, 12.0)
	var ws: MovementSim.State = wait[0]
	var wsw: SwingSim.Swing = wait[1]
	wsw.undecided = true
	var wr := SwingSim.Result.GOING
	for i in 60:
		wr = SwingSim.step(_cfg(), ws, wsw, open, 0.0, false, DT)
		if wsw.waiting:
			break
	var parked := ws.position
	for i in 20:
		wr = SwingSim.step(_cfg(), ws, wsw, open, 0.0, false, DT)
	ok = check(wsw.waiting and wr == SwingSim.Result.GOING and ws.position == parked and ws.climb == MovementSim.CLIMB_HOLD, "a short rope waits at the release angle while undecided (%s)" % ws.position) and ok
	wsw.undecided = false
	wr = SwingSim.step(_cfg(), ws, wsw, open, 0.0, false, DT)
	ok = check(wr == SwingSim.Result.LAUNCHED and ws.velocity.is_equal_approx(plain_s.velocity) and not ws.spare_jump, "let go in time, he launches with the speed he would have had (%s against %s)" % [ws.velocity, plain_s.velocity]) and ok
	var waiter := _begin(90.0, 1, 12.0)
	var wait_s: MovementSim.State = waiter[0]
	var wait_sw: SwingSim.Swing = waiter[1]
	wait_sw.undecided = true
	for i in 60:
		SwingSim.step(_cfg(), wait_s, wait_sw, open, 0.0, false, DT)
		if wait_sw.waiting:
			break
	SwingSim.reel_in(wait_sw)
	var wait_arrived := false
	for i in 60:
		if SwingSim.step(_cfg(), wait_s, wait_sw, open, 0.0, false, DT) == SwingSim.Result.ARRIVED:
			wait_arrived = true
			break
	ok = check(wait_arrived and wait_s.position.is_equal_approx(ANCHOR + Vector2(0.0, SwingSim.HANG_DEPTH)), "held on, he is reeled in to the hang from the wait (%s)" % wait_s.position) and ok
	var jumper := _begin(90.0, 1, 12.0)
	var jump_s: MovementSim.State = jumper[0]
	var jump_sw: SwingSim.Swing = jumper[1]
	jump_sw.undecided = true
	for i in 60:
		SwingSim.step(_cfg(), jump_s, jump_sw, open, 0.0, false, DT)
		if jump_sw.waiting:
			break
	ok = check(SwingSim.step(_cfg(), jump_s, jump_sw, open, 0.0, true, DT) == SwingSim.Result.JUMPED and jump_s.velocity.x > 100.0, "a jump during the wait is a swing-jump") and ok

	# A swing from the ground never goes into the floor.
	var made_floor := _begin(90.0)
	var floor_s: MovementSim.State = made_floor[0]
	var floor_sw: SwingSim.Swing = made_floor[1]
	floor_s.position = ANCHOR + Vector2(0.0, 65.0 - 5.0)
	SwingSim.start(floor_s, floor_sw, 0.0, _cfg().gravity)
	var lowest := 0.0
	for i in 120:
		var r := SwingSim.step(_cfg(), floor_s, floor_sw, rects, 0.0, false, DT)
		lowest = maxf(lowest, floor_s.position.y)
		if r != SwingSim.Result.GOING:
			break
	ok = check(lowest <= FLOOR.position.y - 5.0 + 0.01, "a swing that starts on the floor stays above it (lowest centre %.2f)" % lowest) and ok

	# A wall in the way lets go without going through it, at any speed.
	var wall := Rect2(190.0, 100.0, 20.0, 200.0)
	for speed in [90.0, 400.0, 3000.0]:
		var blocked := _run_swing(speed, rects + [wall])
		var blocked_s: MovementSim.State = blocked["s"]
		ok = check(blocked_s.position.x <= wall.position.x - 5.0 + 0.01 and blocked_s.climb == MovementSim.CLIMB_NONE, "a wall stops a %d px/s swing and lets go (x %.2f, %d)" % [int(speed), blocked_s.position.x, blocked["result"]]) and ok
	var into := _run_swing(300.0, rects + [wall])
	var into_s: MovementSim.State = into["s"]
	ok = check(into["result"] == SwingSim.Result.BLOCKED and into_s.velocity.x <= 0.01, "and loses the speed it ran into (%d, vx %.1f)" % [into["result"], into_s.velocity.x]) and ok

	# The way: a held arrow decides it (it is the way he faces); with none, his speed does.
	var drifting := _begin(10.0)
	var drift_s: MovementSim.State = drifting[0]
	var drift_sw: SwingSim.Swing = drifting[1]
	SwingSim.start(drift_s, drift_sw, -1.0, _cfg().gravity)
	ok = check(drift_sw.dir == -1.0 and drift_s.velocity.x < -250.0, "a held arrow decides the way, over a small drift the other way (dir %.0f, vx %.0f)" % [drift_sw.dir, drift_s.velocity.x]) and ok
	var running := _begin(90.0)
	var run_s: MovementSim.State = running[0]
	var run_sw: SwingSim.Swing = running[1]
	SwingSim.start(run_s, run_sw, -1.0, _cfg().gravity)
	ok = check(run_sw.dir == -1.0 and run_s.velocity.x < 0.0, "and over a run the other way, too (dir %.0f)" % run_sw.dir) and ok
	var still := _begin(-120.0)
	ok = check((still[1] as SwingSim.Swing).dir == -1.0, "with no arrow held the way he was moving decides it") and ok

	# A jump pressed just before the tongue stuck is kept in the buffer and still jumps.
	var buffered := _begin(90.0)
	var buf_s: MovementSim.State = buffered[0]
	buf_s.buffer = _cfg().jump_buffer
	ok = check(SwingSim.step(_cfg(), buf_s, buffered[1], rects, 0.0, false, DT) == SwingSim.Result.JUMPED, "a jump buffered before the stick is the swing-jump") and ok
	var stale := _begin(90.0)
	var stale_s: MovementSim.State = stale[0]
	stale_s.buffer = 0.0
	ok = check(SwingSim.step(_cfg(), stale_s, stale[1], rects, 0.0, false, DT) == SwingSim.Result.GOING, "and with no press buffered it keeps swinging") and ok

	# Jump: a full ground jump on the swing's speed, the air jump kept.
	var jumped := _run_swing(90.0, rects, 240, 8)
	var js: MovementSim.State = jumped["s"]
	ok = check(jumped["result"] == SwingSim.Result.JUMPED and jumped["ticks"] == 9, "a jump press lets go at once (%d)" % jumped["result"]) and ok
	ok = check(is_equal_approx(js.velocity.y, -_cfg().jump_speed) and js.velocity.x > 100.0, "a full jump that keeps the sideways speed (%s)" % js.velocity) and ok
	ok = check(js.jumped and js.left_by_jump and js.air_left == 1 and not js.spare_jump, "it spent the spare jump and kept the air jump") and ok

	# The area passed through is kept for spikes.
	var swept_state: MovementSim.State = _begin(90.0)[0]
	var swept_sw: SwingSim.Swing = _begin(90.0)[1]
	var before := swept_state.position
	SwingSim.step(_cfg(), swept_state, swept_sw, rects, 0.0, false, DT)
	ok = check(swept_state.climb_swept.has_area() and swept_state.climb_swept.has_point(before) and swept_state.climb_swept.has_point(swept_state.position), "the box he passed through is kept for spikes") and ok

	# Reel-in: straight to the place under the anchor, and arrives.
	var reeled := _begin(90.0)
	var rl_s: MovementSim.State = reeled[0]
	var rl_sw: SwingSim.Swing = reeled[1]
	for i in 10:
		SwingSim.step(_cfg(), rl_s, rl_sw, rects, 0.0, false, DT)
	SwingSim.reel_in(rl_sw)
	var arrived := false
	for i in 60:
		if SwingSim.step(_cfg(), rl_s, rl_sw, rects, 0.0, false, DT) == SwingSim.Result.ARRIVED:
			arrived = true
			break
	ok = check(arrived and rl_s.position.is_equal_approx(ANCHOR + Vector2(0.0, SwingSim.HANG_DEPTH)), "a reel-in arrives under the anchor (%s)" % rl_s.position) and ok

	# The slanted tongue is whole pixels from end to end, each next to the last.
	var line := PlayerBody.line_pixels(Vector2(100.0, 150.0), Vector2(130.0, 121.0))
	var joined := line.size() == 31 and line[0].position == Vector2(100.0, 150.0) and line[-1].position == Vector2(130.0, 121.0)
	for i in range(1, line.size()):
		var step := (line[i].position - line[i - 1].position).abs()
		joined = joined and step.x <= 1.0 and step.y <= 1.0 and step != Vector2.ZERO and line[i].size == Vector2.ONE and line[i].position == line[i].position.floor()
	ok = check(joined, "the tongue on a swing is a line of whole pixels, ends included (%d)" % line.size()) and ok
	ok = check(PlayerBody.line_pixels(Vector2(5.0, 5.0), Vector2(5.0, 5.0)).size() == 1, "and one pixel when the ends meet") and ok
	return ok


# ---- scene -----------------------------------------------------------------

func _scene_cases() -> bool:
	var state: Node = root.get_node("GameState")
	root.get_node("WorldData").load_from(FIXTURE + "world.json", FIXTURE + "rooms/")
	state.reset()
	var world: Node = await boot_world("1")
	var player: Player = world.get_node("Player")
	var tongue: Node = world.get_node("TongueLash")
	tongue.scripted = true
	var ab: Abilities = state.abilities
	ab.tongue_unlocked = true
	ab.tongue_climb = true
	ab.air_jumps = 1
	player.air_jumps = 1
	var ok := _defaults(ab)

	# Running, a tapped climb up swings and lets go forward and up.
	var saw := await _tap(world, player, tongue, true)
	ok = check(saw["swung"] and not saw["hung"], "a tap while running swings him and does not hang him") and ok
	ok = check(saw["left"] and not player.climbing() and player.velocity.x > 0.0, "and lets go of the swing forward (vx %.0f)" % player.velocity.x) and ok
	ok = check(not tongue.active or tongue.cooldown_left >= 0.0, "the tongue is in") and ok
	ok = check(not player._state.spare_jump and player._state.air_left == 1, "with no spare jump (the swing off was his jump) and the air jump") and ok

	# Standing still, a tap is today's tap: pulled up and dropped.
	saw = await _tap(world, player, tongue, false)
	ok = check(saw["hung"] and not saw["swung"], "standing still, a tap is not a swing") and ok

	# The swing off: today's tap, running or not.
	ab.climb_swing = false
	saw = await _tap(world, player, tongue, true)
	ok = check(saw["hung"] and not saw["swung"], "with the swing off a tap while running pulls him up") and ok
	ab.climb_swing = true

	# Held: the pull. With the tap time short, it is the ordinary hang at once.
	ab.climb_tap_time = 0.02
	saw = await _hold(world, player, tongue)
	ok = check(saw["hung"] and not saw["swung"], "a held key past the tap time is the ordinary hang") and ok
	ab.climb_tap_time = 0.15
	# Held for the default tap time: it begins as a swing and is reeled in to the hang.
	saw = await _hold(world, player, tongue)
	ok = check(saw["hung"] and player.hanging() and player.climbing_ceiling(), "a held key reels the swing in to the hang") and ok
	ok = check(not player.swinging() and absf(player.global_position.y - (120.0 + 5.0 + MovementSim.CLIMB_GAP)) < 0.01, "he hangs a gap under the ceiling (y %.2f)" % player.global_position.y) and ok
	tongue.scripted_held = false
	await until(func() -> bool: return not tongue.active, 30)

	# Close under the ceiling the rope is short and the release angle comes before the
	# tap time is up: a hold still hangs him, and a key let go in time still launches.
	_put(world, Vector2i(4, 12))
	player.scripted_x = 1.0
	await ticks(2)
	tongue.scripted_held = true
	tongue.scripted_climb_up = true
	var flung := false
	for i in 60:
		await physics_frame
		flung = flung or player.left_swing()
		if player.hanging():
			break
	ok = check(player.hanging() and not flung, "a hold right under the ceiling hangs him, he is not flung (hanging %s, flung %s)" % [player.hanging(), flung]) and ok
	tongue.scripted_held = false
	tongue.clear()
	_put(world, Vector2i(4, 12))
	player.scripted_x = 1.0
	await ticks(2)
	tongue.scripted_held = true
	tongue.scripted_climb_up = true
	await until(func() -> bool: return player.swinging(), 40)
	await ticks(3)
	tongue.scripted_held = false
	var flew := await until(func() -> bool: return player.left_swing(), 40) >= 0
	ok = check(flew and not player.hanging() and player.velocity.x > 0.0, "and a key let go inside the tap time there still launches him (vx %.0f)" % player.velocity.x) and ok
	player.scripted_x = 0.0
	tongue.clear()

	# A press again on the swing reels it in.
	ok = await _repress_case(world, player, tongue) and ok
	ok = await _quick_repress_case(world, player, tongue) and ok

	# A jump on the swing.
	_put(world, Vector2i(4, 16))
	player.scripted_x = 1.0
	await ticks(3)
	tongue.scripted_held = false
	tongue.scripted_climb_up = true
	await until(func() -> bool: return player.swinging(), 40)
	var swing_vx := player.velocity.x
	player.scripted_jump_pressed = true
	await physics_frame
	ok = check(not player.climbing() and player.jumped_off_climb() and player.velocity.y < -200.0 and player.velocity.x > 0.0, "jump on a swing is a swing-jump (v %s, was %.0f)" % [player.velocity, swing_vx]) and ok
	await ticks(2)
	ok = check(not tongue.active or tongue.phase != 3, "and the tongue is pulled in") and ok

	# Taking the power away, and a ceiling switch, let go.
	for what in ["climb", "ceiling", "lash"]:
		_put(world, Vector2i(4, 16))
		player.scripted_x = 1.0
		await ticks(3)
		tongue.scripted_held = false
		tongue.scripted_climb_up = true
		await until(func() -> bool: return player.swinging(), 40)
		match what:
			"climb":
				ab.tongue_climb = false
			"ceiling":
				ab.climb_ceiling = false
			"lash":
				ab.tongue_unlocked = false
		state.abilities_changed.emit()
		await physics_frame
		ok = check(not player.climbing() and not player.swinging(), "taking away %s drops him off the swing" % what) and ok
		ab.tongue_climb = true
		ab.climb_ceiling = true
		ab.tongue_unlocked = true
		tongue.clear()

	# Death, a warp and a retry clear a swing: `place` is what they all do.
	_put(world, Vector2i(4, 16))
	player.scripted_x = 1.0
	await ticks(3)
	tongue.scripted_held = false
	tongue.scripted_climb_up = true
	await until(func() -> bool: return player.swinging(), 40)
	player.place(world.current.position + Grid.cell_center(Vector2i(4, 16)), world.current.world_rects())
	ok = check(not player.swinging() and not player.climbing(), "placing him (death, warp, retry) ends the swing") and ok
	tongue.clear()
	player.scripted_x = 0.0
	return ok


func _defaults(ab: Abilities) -> bool:
	var fresh := Abilities.new()
	var ok := check(fresh.climb_swing and fresh.climb_tap_time == 0.15 and fresh.climb_swing_min_speed == 30.0, "the swing starts on, with a 0.15 s tap and 30 px/s")
	var round_trip := Abilities.from_dict(ab.to_dict())
	ok = check(round_trip.climb_swing == ab.climb_swing and round_trip.climb_swing_release == ab.climb_swing_release, "its stats round-trip through a save") and ok
	var clamped := Abilities.from_dict({"climb_swing": 0, "climb_swing_release": 200.0, "climb_tap_time": 0.0})
	return check(not clamped.climb_swing and clamped.climb_swing_release == 85.0 and clamped.climb_tap_time == 0.02, "and are held in their range") and ok


## Puts the player under the slab (the cell's centre), facing right, tongue cleared.
func _put(world: Node, cell: Vector2i) -> void:
	var player: Player = world.get_node("Player")
	var tongue: Node = world.get_node("TongueLash")
	tongue.clear()
	player.scripted_x = 0.0
	player.place(world.current.position + Grid.cell_center(cell), world.current.world_rects())
	player.facing = 1
	player.air_jumps = 1


## A tapped climb up under the slab: the key is let go as the tongue goes out. Says
## whether he swung, hung, and let go of a swing.
func _tap(world: Node, player: Player, tongue: Node, running: bool) -> Dictionary:
	_put(world, Vector2i(4, 16))
	await ticks(3)
	if running:
		player.scripted_x = 1.0
		await ticks(3)
	tongue.scripted_held = false
	tongue.scripted_climb_up = true
	var saw := {"swung": false, "hung": false, "left": false}
	for i in 150:
		await physics_frame
		saw["swung"] = saw["swung"] or player.swinging()
		saw["hung"] = saw["hung"] or player.hanging()
		saw["left"] = saw["left"] or player.left_swing()
		if saw["swung"] or saw["hung"]:
			if not player.climbing() and not tongue.active:
				break
	player.scripted_x = 0.0
	tongue.clear()
	return saw


## A climb up held while running, then held on.
func _hold(world: Node, player: Player, tongue: Node, row := 16) -> Dictionary:
	_put(world, Vector2i(4, row))
	await ticks(3)
	player.scripted_x = 1.0
	await ticks(3)
	tongue.scripted_held = true
	tongue.scripted_climb_up = true
	var saw := {"swung": false, "hung": false, "left": false}
	for i in 90:
		await physics_frame
		saw["swung"] = saw["swung"] or player.swinging()
		saw["hung"] = saw["hung"] or player.hanging()
		saw["left"] = saw["left"] or player.left_swing()
		if player.hanging():
			break
	player.scripted_x = 0.0
	return saw


## A quick second tap on a swing (down for one tick, then up): he is reeled in, and
## with Hang while held the hang lasts only while the key is down, so he is bumped off
## by the release jump, as any tap to a hang is.
func _quick_repress_case(world: Node, player: Player, tongue: Node) -> bool:
	_put(world, Vector2i(4, 16))
	await ticks(3)
	player.scripted_x = 1.0
	await ticks(3)
	tongue.scripted_held = false
	tongue.scripted_climb_up = true
	var swung := await until(func() -> bool: return player.swinging(), 40) >= 0
	tongue.scripted_held = true
	tongue.scripted_climb_up = true
	await physics_frame
	var reeling := player.reeling()
	tongue.scripted_held = false
	var bumped := false
	for i in 90:
		await physics_frame
		if player.jumped_off_climb():
			bumped = true
			break
	player.scripted_x = 0.0
	var ok := check(swung and reeling and bumped, "a quick second tap reels him in and the release jump bumps him off (%s, %s, %s)" % [swung, reeling, bumped])
	tongue.scripted_held = false
	await until(func() -> bool: return not tongue.active, 60)
	tongue.clear()
	return ok


## Tapped (the key let go), then pressed again on the swing: he is reeled in.
func _repress_case(world: Node, player: Player, tongue: Node) -> bool:
	_put(world, Vector2i(4, 16))
	await ticks(3)
	player.scripted_x = 1.0
	await ticks(3)
	tongue.scripted_held = false
	tongue.scripted_climb_up = true
	var swung := await until(func() -> bool: return player.swinging(), 40) >= 0
	tongue.scripted_held = true
	tongue.scripted_climb_up = true
	await physics_frame
	var reeling := player.reeling()
	var hung := await until(func() -> bool: return player.hanging(), 60) >= 0
	player.scripted_x = 0.0
	var ok := check(swung and reeling and hung, "pressing the key again on a swing reels him in to the hang (%s, %s, %s)" % [swung, reeling, hung])
	ok = check(tongue.buffer_left <= 0.0, "and the press is not kept for another lash") and ok
	tongue.scripted_held = false
	await until(func() -> bool: return not tongue.active, 60)
	tongue.clear()
	return ok
