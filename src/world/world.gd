extends Node2D

const TRANSITION_TIME := 0.5
## How long the shatter plays before the player is put back on safe ground.
const DEATH_TIME := 0.6
## How long a token takes to fly into a 3TM, the pause after each, and how
## long the spark takes to come back to the player.
const FEED_TIME := 0.45
const FEED_PAUSE := 0.2
const SPARK_TIME := 0.3
## How many stretches of floor are remembered, and how far apart two spots have
## to be, in pixels, to count as different stretches.
const SAFE_HISTORY := SafeFloor.HISTORY
const SAFE_SPACING := SafeFloor.SPACING

enum Mode { PLAY, DOOR_SLIDE, DYING, GAME_OVER, SAVE_MACHINE, FEEDING }

@onready var rooms_root: Node2D = $Rooms
@onready var player: Player = $Player
@onready var camera: Camera2D = $Camera2D
@onready var toast: Toast = $Toast
@onready var hud: Hud = $Hud
@onready var imprint: ImprintTool = $Imprint
@onready var tongue: TongueLash = $TongueLash
@onready var title_card: TitleCard = $TitleCard
@onready var pause_menu: PauseMenu = $PauseMenu
@onready var power_popup: PowerPopup = $PowerPopup
@onready var game_over: GameOver = $GameOver

## Set before the world enters the tree to start in this room. The command
## line (`-- --room=3`) and, on the web, `?room=3` fill it in when it is empty.
## Starting in a chosen room is for testing: it uses no save and writes none.
## `--new-game` (`?new-game=1`) starts over: it deletes the save and empties
## the game's state, so even a reload before the first autosave cannot bring
## the old game back. A reload without it keeps the save. `new_game` does the
## same for a test.
var start_override := ""
## Internal scene rebuilds consume no launch arguments.
var dev_rebuild := false
var dev_resume_normal := false
## One modal owner prevents map/panel pause races.
var modal_owner := ""
var _modal_was_paused := false
var _input_release := false
var new_game := false
## Built by the main menu: reads no launch arguments (the menu has already
## handled them) and does not reconfigure DevSession.
var from_menu := false
## Popups waiting for the world to be free: each is {"kind": "power" or "hint",
## "id": ...}. A power is an upgrade just granted that has controls to show; a
## hint is the `hint=` of a collectible just taken (see Hints).
var _popups: Array[Dictionary] = []
## Rooms whose title card this world has shown.
var _titled := {}
var current: Room
var _pending: Room
var mode := Mode.PLAY
var _follow := true
var safe := SafeFloor.new()
## The floor the player has stood on, newest last. Each entry has the "room",
## the "position" they last stood at on that stretch of floor, and the
## "anchor" where the stretch began, so walking along one floor is one entry.
## Velocity the player had at a door, given back when the slide ends.
var _carried := Vector2.ZERO
## How much of the world the camera shows now, in world px: the room's view
## (`RoomView`), one screen unless world.json gives it more. It glides between
## two rooms' views during a door slide.
var _view_size := Grid.SCREEN_SIZE


func _ready() -> void:
	WorldData.ensure_loaded()
	# The mouse is only for menus, but the cursor is never hidden: a pointer that
	# vanishes over the game in a browser tab is confusing.
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	camera.position_smoothing_enabled = false
	# The picture is Display.RENDER_SCALE screen pixels to a world pixel in a
	# one-screen view; a room with a bigger view zooms out (`_apply_view`).
	camera.zoom = RoomView.zoom_for(_view_size)
	get_window().oversampling_override = float(Display.RENDER_SCALE)
	# Follow the player's displayed pose per frame, then snap to a pixel.
	# Automatic camera interpolation would interpolate that pose a second time.
	camera.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	camera.make_current()
	game_over.continued.connect(func() -> void: _respawn(true))
	GameState.abilities_changed.connect(func() -> void: player.air_jumps = GameState.abilities.air_jumps)
	GameState.upgrade_granted.connect(func(id: String) -> void:
		if Upgrades.get_def(id).has_controls:
			_popups.append({"kind": "power", "id": id}))
	var requested := start_override
	if requested.is_empty() and not from_menu:
		requested = LaunchArgs.value("room")
	var id := WorldData.start_room
	var at := Vector2.INF
	if not dev_rebuild and not from_menu:
		DevSession.configure(LaunchArgs.dev_level() > 0, not requested.is_empty())
	if dev_rebuild and not dev_resume_normal:
		id = DevSession.target
	elif not dev_rebuild and DevSession.isolated():
		# Programmatic start_override is also a test-fixture API: callers may
		# seed progression before attaching the scene. Actual launch args and
		# all direct dev launches always start fresh.
		if start_override.is_empty() or DevSession.mode == DevSession.Mode.DEV_TEST:
			GameState.reset()
		if start_override.is_empty():
			# The launch's own `dev=11…` powers and `hp=` hearts; capture below keeps them for a retry.
			DevSession.seed_launch(LaunchArgs.dev_level(), LaunchArgs.hearts())
		id = requested if not requested.is_empty() else WorldData.start_room
		if not WorldData.rooms.has(id):
			push_error("There is no room \"%s\" to start in." % id)
			id = WorldData.start_room
	else:
		if not dev_rebuild and (new_game or (not from_menu and not LaunchArgs.value("new-game").is_empty())):
			Save.erase()
			GameState.reset()
		else:
			var saved := Save.load_game()
			if not saved.is_empty():
				id = String(saved["room"])
				at = Vector2(WorldData.get_room(id).grid_pos) * Grid.SCREEN_SIZE + (saved["position"] as Vector2)
	_place_in(id, at)
	if DevSession.mode == DevSession.Mode.DEV_TEST and DevSession.baseline.is_empty():
		DevSession.capture(id)
	# A save puts the player back inside the machine, and it opens to let them out.
	if at.is_finite():
		var machine := current.save_machine_holding(player.body_rect())
		if machine != null:
			_emerge(machine)


## Puts the player in a room straight away, with no slide. For testing a room
## without playing to it. Returns false if there is no such room or the world
## is mid-transition.
func warp_to(id: String) -> bool:
	if is_busy() or not WorldData.rooms.has(id):
		return false
	_place_in(id)
	return true


## Builds room `id` and puts the player in it, at `world_position` or else at
## the room's start. This is a cut, not a slide, and it is where the player
## comes back to when they die.
func _place_in(id: String, world_position := Vector2.INF, respawn := false) -> void:
	imprint.clear(false)
	tongue.clear()
	if current != null:
		current.set_exits_active(false)
		current.queue_free()
	current = _make_room(id)
	var at := world_position
	if not at.is_finite():
		at = current.position + current.info.start_position()
	player.air_jumps = GameState.abilities.air_jumps
	player.place(at, current.world_rects())
	player.room = current
	player.facing = 1
	if not respawn:
		safe.clear()
		_record_safe(id, at)
	_apply_view(_view_size_for(current))
	camera.position = _camera_focus(current, player.global_position)
	current.set_exits_active(true)
	if current.info.is_save_room():
		GameState.set_save_room(id)
		# Dying in a save room puts the player back in it, but is not entering it.
		if not respawn:
			GameState.refill_health()
	GameState.visit(id)
	if not respawn:
		_maybe_title(id)


func _physics_process(_delta: float) -> void:
	if current == null:
		return
	if not is_busy() and not _popups.is_empty() and modal_owner.is_empty():
		var next: Dictionary = _popups.pop_front()
		if next["kind"] == "hint":
			power_popup.open_hint(String(next["id"]))
		else:
			power_popup.open(String(next["id"]))
	if not is_busy():
		var body := player.body_rect()
		if current.touches_hazard(player.hazard_rect()) or current.is_outside(player.global_position) or player.crushed():
			_die()
		else:
			for thing in current.touched_things(body):
				_collect(thing)
				if is_busy():
					break
			if not is_busy():
				var door := current.touched_door(body)
				if door != null and not door.dest_id.is_empty():
					_on_exit(door)
				elif player.is_on_floor() and current.is_safe_spot(body):
					_record_safe(current.info.id, player.global_position)


## Follow the same point in time that the renderer uses for the player.
func _process(_delta: float) -> void:
	_update_camera(Engine.get_physics_interpolation_fraction())


## Apply the presentation-time pose while keeping physics and pixels intact.
## Door transitions own the camera while following is suspended.
func _update_camera(fraction: float) -> void:
	if current == null or not _follow:
		return
	camera.position = _camera_focus(current, player.render_position(fraction), player.look_offset(fraction) * RoomView.look_scale(_view_size))
	camera.force_update_scroll()


## How much of the world the camera shows in `room`, in world px.
func _view_size_for(room: Room) -> Vector2:
	return RoomView.size(DevSession.view_for(room.info.id))


## Shows `size` world px, zoomed to fit the viewport.
func _apply_view(size: Vector2) -> void:
	_view_size = size
	camera.zoom = RoomView.zoom_for(size)


## Applies the view the dev tools just changed, now. Not mid-slide.
func refresh_view() -> void:
	if current == null or is_busy():
		return
	_apply_view(_view_size_for(current))
	_update_camera(Engine.get_physics_interpolation_fraction())


func _make_room(id: String) -> Room:
	var info := WorldData.get_room(id)
	var room := Room.new()
	room.position = Vector2(info.grid_pos) * Grid.SCREEN_SIZE
	room.build(info, GameState.flags, GameState.machines, DevSession.bypass and DevSession.mode == DevSession.Mode.DEV_TEST)
	room.exits_opened.connect(_on_exits_opened)
	room.wall_broken.connect(imprint.sync_solids)
	rooms_root.add_child(room)
	return room


## Whether a door slide or a death is under way and the player is not in control.
func is_busy() -> bool:
	return mode != Mode.PLAY


## Moves to `next`. A change that the sequences never make is reported and ignored.
func _set_mode(next: Mode) -> void:
	var legal := mode == Mode.PLAY or next == Mode.PLAY or (mode == Mode.DYING and next == Mode.GAME_OVER)
	if not legal:
		push_error("World mode %d cannot change to %d" % [mode, next])
		return
	mode = next


func _collect(thing: Node2D) -> void:
	if thing is SaveMachine:
		_save_at(thing)
		return
	if thing is TokenMachine:
		_feed(thing)
		return
	if thing is Token:
		if not GameState.take_token(thing.def):
			return
		hud.fly_in(&"token", thing.global_position)
		thing.collect()
	elif thing is HealthPip:
		GameState.take_health(thing.def)
		hud.fly_in(&"pip", thing.global_position)
		thing.collect()
	else:
		_announce(GameState.collect(thing.def))
		thing.collect()
	_queue_hint(thing)
	current.recheck_exits(GameState.flags)
	_autosave()


## A collectible with a `hint=` shows that hint's popup once it has been taken.
func _queue_hint(thing: Node2D) -> void:
	var def: EntityDef = thing.def
	var id := String(def.props.get("hint", ""))
	if not id.is_empty():
		_popups.append({"kind": "hint", "id": id})


## A power with controls gets the popup instead of the toast line.
func _announce(line: String) -> void:
	if _popups.is_empty() and not line.is_empty():
		toast.show_text(line)


## The player enters a save machine's zone. They hop into the middle, it closes
## and the game is saved, it spins, and it opens and pops them out on the far
## side. The machine works once a visit, so it is left shut after that.
func _save_at(machine: SaveMachine) -> void:
	if machine.used:
		return
	machine.used = true
	_hold_player()
	# They come out opposite to where they went in.
	var side := 1 if player.global_position.x <= machine.global_position.x else -1
	await _arc(player.global_position, machine.centre(), SaveMachine.HOP_TIME)
	player.visible = false
	await machine.close()
	_commit_save(machine)
	await machine.spin()
	await _pop(machine, side)


## A player put back inside a save machine, by dying on the last hit point or by a
## reload: it is shut round them, spins as it does for a save, and opens to pop
## them out on the right. If it was never used it saves first, as it does when
## walked into.
func _emerge(machine: SaveMachine) -> void:
	machine.used = true
	_hold_player()
	player.visible = false
	machine.shut()
	if not GameState.has_flag(SaveMachine.flag_for(machine.def)):
		_commit_save(machine)
	await machine.spin()
	await _pop(machine, 1)


## Opens the machine, pops the player out onto the floor at `side` (-1 left, 1
## right) of it, gives them control, and shuts it behind them.
func _pop(machine: SaveMachine, side: int) -> void:
	player.visible = true
	await machine.open()
	var landing := machine.global_position + Vector2(float(side) * float(Grid.CELL) * 2.0, 0.0)
	await _arc(machine.centre(), landing, SaveMachine.POP_TIME)
	player.place(landing, player.solids)
	player.input_enabled = true
	_set_mode(Mode.PLAY)
	machine.close()


## The save itself: the machine's flag and the player's save room are set, the
## room's doors are checked (a save room can hold its doors shut until this),
## the game is written, and a line says so.
func _commit_save(machine: SaveMachine) -> void:
	GameState.set_flag(SaveMachine.flag_for(machine.def))
	GameState.set_save_room(current.info.id)
	current.recheck_exits(GameState.flags)
	_autosave()
	if not DevSession.isolated():
		toast.show_centred("Game Saved")


## Takes control from the player, and stops them where they are.
func _hold_player() -> void:
	_set_mode(Mode.SAVE_MACHINE)
	player.input_enabled = false
	player.velocity = Vector2.ZERO


## Moves the player from `from` to `to` over `time` on an arc, with no control.
func _arc(from: Vector2, to: Vector2, time: float) -> void:
	var tween := create_tween()
	tween.set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	tween.tween_method(func(t: float) -> void:
		player.global_position = from.lerp(to, t) + Vector2(0.0, -SaveMachine.ARC_HEIGHT * 4.0 * t * (1.0 - t))
	, 0.0, 1.0, time)
	await tween.finished


## The player touches a 3TM. With tokens they are fed in one at a time, each
## flying from the player into the next slot; the third makes the machine give
## its upgrade. The player is frozen until it is done.
func _feed(machine: TokenMachine) -> void:
	if machine.spent:
		return
	if GameState.tokens == 0:
		return
	_set_mode(Mode.FEEDING)
	player.input_enabled = false
	player.velocity = Vector2.ZERO
	while GameState.tokens > 0 and not machine.spent:
		var slot := machine.filled
		GameState.spend_token()
		var flier := FlyingToken.launch(self, player.global_position, machine.slot_position(slot), FEED_TIME)
		await flier.arrived
		machine.fill()
		GameState.set_machine_fill(machine.def.id, machine.filled)
		await get_tree().create_timer(FEED_PAUSE, true, true).timeout
	if machine.spent:
		await machine.dispense()
		var spark := FlyingToken.launch(self, machine.mouth_position(), player.global_position, SPARK_TIME, true)
		await spark.arrived
		var burst := Shatter.new()
		burst.position = player.global_position
		add_child(burst)
		_announce(GameState.machine_prize(machine.def))
		if machine.def.props.has("prize"):
			hud.fly_in(&"pip", player.global_position)
		await get_tree().create_timer(FEED_PAUSE, true, true).timeout
	player.input_enabled = true
	_set_mode(Mode.PLAY)
	_autosave()


## The doors of the room just opened: the blocks no longer collide.
func _on_exits_opened() -> void:
	imprint.sync_solids()


## Saves the game as it stands, at the last safe floor. For things that change
## the saved state with no door or pickup to trigger it, like the map's zoom.
func save_now() -> void:
	if current != null:
		_autosave()


## Writes the save. Everything the player has done is kept, but the place they
## resume at is always the resume point, not where they happen to be.
func _autosave() -> void:
	var point := _resume_point()
	Save.write(point["room"], point["position"])


## Where the player comes back after the last hit point, and where a reloaded game
## starts: the machine of the save room they last entered, or else the start
## room's start. Returns {"room": id, "position": room pixels}.
func _resume_point() -> Dictionary:
	if WorldData.rooms.has(GameState.save_room):
		var saved := WorldData.get_room(GameState.save_room)
		if saved.save_cell().x >= 0:
			return {"room": saved.id, "position": Grid.cell_center(saved.save_cell())}
	var start := WorldData.get_room(WorldData.start_room)
	return {"room": start.id, "position": start.start_position()}


## Remembers that the player stood at `at` in room `room_id`.
func _record_safe(room_id: String, at: Vector2) -> void:
	safe.record(room_id, at)


func _die() -> void:
	# Health is spent: half a heart, or a whole one with the dev switch off. With
	# some left the player comes back on the last safe floor. When the last goes
	# it blinks out and they go back to their save room.
	var auto_retry := DevSession.mode == DevSession.Mode.DEV_TEST and DevSession.retry_on_death
	var half := DevSession.half_hearts_active()
	var to_save := GameState.after_hit(GameState.health, half) == 0
	if not auto_retry:
		GameState.spend_health(half)
		# Dying again without having stood anywhere since the last respawn
		# means that spot was no good. Go back to the floor before it.
		if not to_save and not safe.stood_since_respawn and safe.spots.size() > 1:
			safe.drop_last()
	_set_mode(Mode.DYING)
	imprint.clear(true)
	tongue.clear()
	player.input_enabled = false
	player.velocity = Vector2.ZERO
	player.visible = false
	var burst := Shatter.new()
	burst.position = player.global_position
	add_child(burst)
	var timer := create_tween()
	timer.set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	timer.tween_interval(DEATH_TIME)
	if auto_retry:
		timer.finished.connect(func() -> void: DevSession.retry(self, true))
	elif to_save:
		# The last of the health is gone: the screen goes black and waits, and the key sends them to the save room.
		timer.finished.connect(func() -> void:
			_set_mode(Mode.GAME_OVER)
			game_over.open()
		)
	else:
		timer.finished.connect(_respawn.bind(false))


func _respawn(to_save: bool) -> void:
	if to_save:
		# A fresh placement: the old safe floors are in rooms they may never reach again.
		var point := _resume_point()
		_place_in(point["room"], Vector2(WorldData.get_room(point["room"]).grid_pos) * Grid.SCREEN_SIZE + (point["position"] as Vector2))
	else:
		var spot := safe.last()
		_place_in(spot["room"], spot["position"], true)
		safe.stood_since_respawn = false
	player.visible = true
	player.input_enabled = true
	_follow = true
	_set_mode(Mode.PLAY)
	if to_save:
		game_over.reveal()
		var machine := current.save_machine_holding(player.body_rect())
		if machine != null:
			_emerge(machine)


## Crossing a door keeps the player's place along the wall and their
## velocity. The player is frozen while the camera slides, and gets the
## velocity back when it ends.
func _on_exit(door: Door) -> void:
	if is_busy() or door.dest_id.is_empty():
		return
	_set_mode(Mode.DOOR_SLIDE)
	_follow = false
	_carried = player.velocity
	player.input_enabled = false
	player.velocity = Vector2.ZERO
	current.set_exits_active(false)
	imprint.clear(false)
	tongue.clear()
	_pending = _make_room(door.dest_id)
	_pending.set_exits_active(false)
	current.process_mode = Node.PROCESS_MODE_DISABLED
	var crossed := Door.crossing(door, _pending.info, player.global_position, _carried)
	_carried = crossed.velocity
	player.place(crossed.position, _pending.world_rects())
	player.room = _pending
	GameState.use_door(current.info.id, door)
	GameState.visit(door.dest_id)
	_maybe_title(door.dest_id)
	var tween := create_tween()
	tween.set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	tween.set_trans(Tween.TRANS_SINE)
	tween.set_ease(Tween.EASE_IN_OUT)
	# Stepped onto whole world pixels, as the 320 x 180 picture drew a fractional camera.
	# The view's size glides from one room's to the other's along with the
	# position, so its edges move steadily and it never swings wider than either.
	var from := camera.position
	var from_size := _view_size
	var to_size := _view_size_for(_pending)
	var to := RoomView.camera_focus(_pending.position, _pending.info.pixel_size, to_size, player.global_position)
	tween.tween_method(func(t: float) -> void:
		camera.zoom = RoomView.zoom_for(from_size.lerp(to_size, t))
		camera.position = from.lerp(to, t).round(), 0.0, 1.0, TRANSITION_TIME)
	tween.finished.connect(_finish_transition)


func _finish_transition() -> void:
	if current != null and is_instance_valid(current):
		current.queue_free()
	current = _pending
	_pending = null
	if current != null:
		_apply_view(_view_size_for(current))
		current.set_exits_active(true)
	player.velocity = _carried
	player.input_enabled = true
	_set_mode(Mode.PLAY)
	_follow = true
	if current != null:
		if current.info.is_save_room():
			GameState.set_save_room(current.info.id)
			GameState.refill_health()
		_autosave()


## A room's title card, once per game: the flag is saved with the rest. A test
## session shows it once per world and leaves the flags alone, so dev and room
## launches start from clean progression.
func _maybe_title(id: String) -> void:
	var title: Dictionary = WorldData.titles.get(id, {})
	var key := "title:" + id
	if title.is_empty() or _titled.has(id) or GameState.has_flag(key):
		return
	_titled[id] = true
	if not DevSession.isolated():
		GameState.set_flag(key)
	title_card.show_title(String(title["text"]), float(title["hold"]))


## Back to the main menu. Everything collected was saved when it was taken;
## this writes the resume point once more (skipped in a test session).
func leave_to_menu() -> void:
	save_now()
	DevSession.reset_to_normal()
	GameState.reset()
	Scenes.swap.call_deferred(self, load("res://src/ui/main_menu.tscn").instantiate())


func _camera_focus(room: Room, focus: Vector2, look_y := 0.0) -> Vector2:
	return RoomView.camera_focus(room.position, room.info.pixel_size, _view_size, focus, look_y)


## Only the owner that paused may release the tree. Map fade-outs cannot
## unpause an open dev panel, and an external pause is preserved.
func acquire_modal(owner: String) -> bool:
	if not modal_owner.is_empty() and modal_owner != owner:
		return false
	if modal_owner == owner:
		return true
	_modal_was_paused = get_tree().paused
	modal_owner = owner
	# The paused tongue would never see the modal, so it is told: a lash kept from
	# before it would be made when it closes, and a climb let go meanwhile would jump.
	if tongue != null:
		tongue.interrupt()
	get_tree().paused = true
	return true


func release_modal(owner: String) -> void:
	if modal_owner != owner:
		return
	modal_owner = ""
	get_tree().paused = _modal_was_paused
	_input_release = true


## Input polling bypasses GUI event handling, so wait for held play keys and
## buttons to be released before any gameplay input resumes.
func gameplay_input_blocked() -> bool:
	if not modal_owner.is_empty():
		return true
	if _input_release:
		for action in ["move_left", "move_right", "look_down", "jump", "look_up", "lash", "climb", "climb_up", "imprint", "map"]:
			if Input.is_action_pressed(action):
				return true
		_input_release = false
	return false
