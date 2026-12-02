extends Node

## Session boundary for all cheats. Normal saves are guarded here and in Save,
## and snapshots contain copied values, never nodes from a previous attempt.

enum Mode { NORMAL, ROOM_TEST, DEV_TEST }

## The "show token marks" switch changed, so the body redraws.
signal token_marks_changed

var mode := Mode.NORMAL
var available := false
var bypass := false
## Imprint platforms keep their width and show the dash clock. A comparison
## switch for a dev test: not saved, not in a loadout.
var classic_imprint := false
## A death empties a whole heart, the rule before half hearts. A comparison
## switch for a dev test: not saved, not in a loadout. `health` stays in hit
## points either way.
var classic_hearts := false
## Freddy shows a black mark cut out of him for each token carried. Normal play
## never does; a dev test can turn it on. A session setting like Classic
## Imprint: it survives retries, is not saved and is not in a loadout, and End
## playtest or a fresh boot turns it off.
var token_marks := false
## Each lash press and what came of it (up or sideways, whether look-up was
## held, kept or dropped and why) is said in the toast line, to see what the
## browser and keyboard really sent. A session setting like the token marks.
var lash_log := false
## How many lashes break a breakable wall in a dev test, or 0 for the default
## (BreakableWall.DEFAULT_STRENGTH). World tuning and not an ability, so it is
## a session setting like Classic Imprint: it survives retries, is not saved
## and is not in a loadout, and End playtest or a fresh boot resets it.
var wall_strength_override := 0
const MAX_WALL_STRENGTH := 99
## How many screens the camera shows in a dev test, or 0 for each room's own
## `view` (world.json). A session setting like the wall strength: it survives
## retries, is not saved and is not in a loadout, and End playtest, the main
## menu and a fresh boot reset it. Normal play never reads it.
var view_override := 0
## Whether the game runs at `SLOW_SCALE` of its speed, to watch a motion tick by
## tick. A session setting like Classic Imprint, but shorter lived: it is not
## saved and not in a loadout, and it is switched off (the clock back to normal
## speed) by a retry, a replaced world, End playtest, the main menu and a fresh boot.
var slow_motion := false
const SLOW_SCALE := 0.25
var retry_on_death := false
var target := ""
var baseline := {}
var loadout := {}
var replacing := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


func isolated() -> bool:
	return mode != Mode.NORMAL or replacing


## The line the pause menu shows during a test: nothing is saved, and which
## switches are on.
func status_line() -> String:
	var line := "Dev: not saving"
	if bypass:
		line += " · doors open"
	if retry_on_death:
		line += " · auto retry"
	if classic_imprint:
		line += " · classic imprint"
	if not half_hearts_active():
		line += " · whole-heart hits"
	if token_marks_active():
		line += " · token marks"
	if slow_motion:
		line += " · slow motion"
	if view_override > 0 and mode == Mode.DEV_TEST:
		line += " · view %d screen%s" % [view_override, "" if view_override == 1 else "s"]
	if lash_log_active():
		line += " · lash input"
	return line


## Called only for an initial boot, never by a retry or End playtest rebuild.
func configure(dev: bool, room_test: bool) -> void:
	available = OS.is_debug_build() or dev
	mode = Mode.DEV_TEST if dev else (Mode.ROOM_TEST if room_test else Mode.NORMAL)
	bypass = false
	classic_imprint = false
	classic_hearts = false
	token_marks = false
	lash_log = false
	wall_strength_override = 0
	view_override = 0
	_normal_speed()
	retry_on_death = false
	baseline = {}
	loadout = {}
	target = ""
	replacing = false


## Gives a fresh test what its launch code asked for: `level` is `LaunchArgs.dev_level()`
## (each `1` past the first is the next of `DevCatalog.LAUNCH_POWERS`) and `hearts` is
## `LaunchArgs.hearts()`. It goes through the loadout boundary (validated, then
## `GameState.set_loadout`), so no popup shows and it is never saved: it only runs in an
## isolated start. Call it right after `GameState.reset()`, before `capture`, so a retry
## keeps what was asked for. Does nothing for a plain dev launch. Returns the error, or "".
func seed_launch(level: int, hearts: int) -> String:
	if not isolated() or (level <= 1 and hearts <= 0):
		return ""
	var wanted := DevCatalog.launch_loadout(level, hearts)
	var error := DevCatalog.validate(wanted)
	if not error.is_empty():
		push_error("Launch code: %s" % error)
		return error
	GameState.set_loadout(wanted)
	return ""


## Back to a normal game, for the main menu. Unlike `configure` it keeps
## `available`, so a `?dev=1` player still has F2 after Continue.
func reset_to_normal() -> void:
	mode = Mode.NORMAL
	bypass = false
	classic_imprint = false
	classic_hearts = false
	token_marks = false
	lash_log = false
	wall_strength_override = 0
	view_override = 0
	_normal_speed()
	retry_on_death = false
	baseline = {}
	loadout = {}
	target = ""
	replacing = false


func enter(world: Node) -> String:
	if not available or replacing or world.is_busy():
		return "Wait for the current animation to finish."
	if mode != Mode.DEV_TEST:
		mode = Mode.DEV_TEST
		capture(world.current.info.id)
	return ""


func capture(room_id: String) -> void:
	target = room_id
	baseline = GameState.to_dict().duplicate(true)
	loadout = DevCatalog.capture(baseline)


## Patch contains only fields the user edited. Resource consumption and pickup
## rewards in other fields do not accidentally become the retry loadout.
func apply(world: Node, patch: Dictionary) -> String:
	if mode != Mode.DEV_TEST or replacing or world.is_busy():
		return "Dev tools are not ready."
	var selected := loadout.duplicate(true)
	var live := DevCatalog.capture(GameState.to_dict())
	var changed_imprint := false
	for key in patch:
		if key == "abilities":
			if not patch[key] is Dictionary:
				return "Invalid abilities."
			for stat in patch[key]:
				var control: Dictionary = DevCatalog.controls().get(stat, {})
				if control.get("type") == "unsupported":
					return String(control["reason"])
				if stat != "air_jumps" and live["abilities"].get(stat) != patch[key][stat]:
					changed_imprint = true
				live["abilities"][stat] = patch[key][stat]
				selected["abilities"][stat] = patch[key][stat]
		elif DevCatalog.RESOURCES.has(key):
			live[key] = patch[key]
			selected[key] = patch[key]
		else:
			return "Unknown loadout field: %s" % key
	var error := DevCatalog.validate(live)
	if error.is_empty():
		error = DevCatalog.validate(selected)
	if not error.is_empty():
		return error
	GameState.set_loadout(live)
	loadout = selected
	if changed_imprint:
		world.imprint.clear(false)
		world.imprint.sync_solids()
	return ""


func start(world: Node, room_id: String, fresh := false) -> String:
	if not available or mode != Mode.DEV_TEST or replacing or world.is_busy():
		return "Dev tools are not ready."
	if not WorldData.rooms.has(room_id):
		return "No such room: %s" % room_id
	target = room_id
	baseline = {} if fresh else GameState.to_dict().duplicate(true)
	_replace_later(world, DevCatalog.with_loadout(baseline, loadout))
	return ""


func retry(world: Node, after_death := false) -> String:
	if mode != Mode.DEV_TEST or replacing or (world.is_busy() and not after_death) or not WorldData.rooms.has(target):
		return "No test is ready to retry."
	_replace_later(world, DevCatalog.with_loadout(baseline, loadout))
	return ""


func set_bypass(world: Node, on: bool) -> String:
	if mode != Mode.DEV_TEST or replacing or world.is_busy():
		return "Dev tools are not ready."
	var room: Room = world.current
	if not on and not ExitRules.met(room.info, GameState.flags):
		for door in room.info.exits:
			var rect := Grid.cell_rect(door.rect)
			rect.position += room.position
			if rect.intersects(world.player.body_rect()):
				return "Move clear of the doorway first."
	bypass = on
	room.set_door_override(on, GameState.flags)
	world.imprint.sync_solids()
	return ""


## Whether a platform placed now keeps its width. Only in a dev test, so normal
## play can never see the switch.
func classic_imprint_active() -> bool:
	return mode == Mode.DEV_TEST and classic_imprint


func set_classic_imprint(world: Node, on: bool) -> String:
	if mode != Mode.DEV_TEST or replacing or world.is_busy():
		return "Dev tools are not ready."
	classic_imprint = on
	# Platforms of the other kind must not stand beside the new ones.
	world.imprint.clear(false)
	world.imprint.sync_solids()
	return ""


## Whether a death costs half a heart. Always, but for a dev test that turned
## it off.
func half_hearts_active() -> bool:
	return not (mode == Mode.DEV_TEST and classic_hearts)


func set_half_hearts(world: Node, on: bool) -> String:
	if mode != Mode.DEV_TEST or replacing or world.is_busy():
		return "Dev tools are not ready."
	classic_hearts = not on
	return ""


## Whether Freddy shows a mark for each token. Only in a dev test, so normal
## play can never see the switch.
func token_marks_active() -> bool:
	return mode == Mode.DEV_TEST and token_marks


func set_token_marks(world: Node, on: bool) -> String:
	if mode != Mode.DEV_TEST or replacing or world.is_busy():
		return "Dev tools are not ready."
	token_marks = on
	token_marks_changed.emit()
	return ""


## Whether lash presses are said in the toast line. Only in a dev test.
func lash_log_active() -> bool:
	return mode == Mode.DEV_TEST and lash_log


func set_lash_log(world: Node, on: bool) -> String:
	if mode != Mode.DEV_TEST or replacing or world.is_busy():
		return "Dev tools are not ready."
	lash_log = on
	return ""


## Lashes a breakable wall takes to break: the dev test's setting if there is
## one, else the default.
func wall_strength() -> int:
	if mode == Mode.DEV_TEST and wall_strength_override > 0:
		return wall_strength_override
	return BreakableWall.DEFAULT_STRENGTH


func set_wall_strength(world: Node, lashes: int) -> String:
	if mode != Mode.DEV_TEST or replacing or world.is_busy():
		return "Dev tools are not ready."
	if lashes < 1 or lashes > MAX_WALL_STRENGTH:
		return "Wall strength is a whole number from 1 to %d." % MAX_WALL_STRENGTH
	wall_strength_override = lashes
	return ""


## How many screens the camera shows in room `room_id`: the dev override in a
## dev test, else the room's own `view`. The one place the camera asks.
func view_for(room_id: String) -> int:
	if mode == Mode.DEV_TEST and view_override > 0:
		return view_override
	return WorldData.view_of(room_id)


## Forces the camera to show `view` screens (0 gives each room its own view
## back) and applies it now.
func set_view_override(world: Node, view: int) -> String:
	if mode != Mode.DEV_TEST or replacing or world.is_busy():
		return "Dev tools are not ready."
	if view != 0 and not RoomView.is_allowed(view):
		return "The camera view is 0 (the room's own) or one of %s screens." % [RoomView.allowed()]
	view_override = view
	world.refresh_view()
	return ""


## The view after `view_override` when F8 is pressed: the room's own (0), then
## each allowed view, then round again.
func next_view() -> int:
	var order: Array[int] = [0]
	order.append_array(RoomView.allowed())
	return order[(order.find(view_override) + 1) % order.size()]


## What the camera shows, for the panel and the toast: "room's own" or "2 screens".
func view_text(view: int) -> String:
	if view == 0:
		return "room's own"
	return "%d screen%s" % [view, "" if view == 1 else "s"]


func set_slow_motion(world: Node, on: bool) -> String:
	if mode != Mode.DEV_TEST or replacing or world.is_busy():
		return "Dev tools are not ready."
	slow_motion = on
	Engine.time_scale = SLOW_SCALE if on else 1.0
	return ""


## Switches slow motion off and puts the clock back at normal speed.
func _normal_speed() -> void:
	slow_motion = false
	Engine.time_scale = 1.0


func set_retry_on_death(world: Node, on: bool) -> String:
	if mode != Mode.DEV_TEST or replacing or world.is_busy():
		return "Dev tools are not ready."
	retry_on_death = on
	return ""


func end(world: Node) -> String:
	if mode != Mode.DEV_TEST or replacing or world.is_busy():
		return "Dev tools are not ready."
	replacing = true
	_replace.call_deferred(world, {}, true)
	return ""


func _replace_later(world: Node, state: Dictionary) -> void:
	replacing = true
	_replace.call_deferred(world, state, false)


func _replace(world: Node, state: Dictionary, normal: bool) -> void:
	var parent := world.get_parent()
	var was_main := get_tree().current_scene == world
	# Free the world (including its timers/tweens) before restoring normal access.
	_normal_speed()
	world.free()
	get_tree().paused = false
	if normal:
		mode = Mode.NORMAL
		bypass = false
		classic_imprint = false
		classic_hearts = false
		token_marks = false
		lash_log = false
		wall_strength_override = 0
		view_override = 0
		retry_on_death = false
		baseline = {}
		loadout = {}
		GameState.reset()
	else:
		GameState.load_dict(state)
	replacing = false
	var next: Node = load("res://src/world/world.tscn").instantiate()
	next.dev_rebuild = true
	next.dev_resume_normal = normal
	parent.add_child(next)
	if was_main:
		get_tree().current_scene = next
