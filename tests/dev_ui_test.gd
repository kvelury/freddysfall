extends TestCase

## Real panel events, pause ownership, draft application, and optional native
## screenshots. Headless runs never read or write the user's loadout store.


func _initialize() -> void:
	watchdog()
	_run()


func _run() -> void:
	var world: Node = load("res://src/world/world.tscn").instantiate()
	world.start_override = "7"
	root.add_child(world)
	await process_frame
	var panel: Node = world.get_node("DevPanel")
	var state: Node = root.get_node("GameState")
	var session: Node = root.get_node("DevSession")
	world.player.scripted = true
	_press(panel, KEY_F2)
	check(panel.opened and paused and world.modal_owner == "dev", "F2 opens a paused panel")
	var imprint_switch: CheckButton = panel._fields["imprint_unlocked"]
	check(not imprint_switch.button_pressed and imprint_switch.text == "Off", "locked Imprint displays Off when the panel opens")
	imprint_switch.button_pressed = true
	check(imprint_switch.text == "On", "enabling Imprint updates the label to On")
	imprint_switch.button_pressed = false
	check(imprint_switch.text == "Off", "disabling Imprint updates the label to Off")
	check(panel._rooms.item_count == root.get_node("WorldData").rooms.size(), "room picker initially lists every implemented room")
	var selected: PackedInt32Array = panel._rooms.get_selected_items()
	check(selected.size() == 1 and panel._rooms.get_item_text(selected[0]) == "7", "current room is selected without filtering out other rooms")
	var save_index := -1
	for index in panel._rooms.item_count:
		if panel._rooms.get_item_text(index) == "s1":
			save_index = index
	if save_index >= 0:
		panel._rooms.item_selected.emit(save_index)
	check(panel._room.text == "s1" and panel._rooms.item_count == root.get_node("WorldData").rooms.size(), "selecting a listed room chooses it without hiding the list")
	panel._filter_rooms("s")
	var save_rooms: Array = root.get_node("WorldData").rooms.keys().filter(func(id: String) -> bool: return id.contains("s"))
	check(panel._rooms.item_count == save_rooms.size(), "typing still filters save rooms")
	panel._filter_rooms("")
	panel._tabs.current_tab = 1
	for index in 100:
		panel._rooms.add_item("test_room_%d" % index)
	for frame in 4:
		await process_frame
	var last_room: Rect2 = panel._rooms.get_item_rect(panel._rooms.item_count - 1)
	check(last_room.end.y <= panel._rooms.size.y and not panel._rooms.get_v_scroll_bar().visible, "long room list grows to fit every row without an inner scrollbar")
	var page: ScrollContainer = panel._tabs.get_child(1)
	check(page.get_v_scroll_bar().visible, "Rooms uses its single outer scrollbar for the long page")
	panel._tabs.current_tab = 2
	for index in 100:
		panel._names.add_item("test_loadout_%d" % index)
	for frame in 4:
		await process_frame
	var last_loadout: Rect2 = panel._names.get_item_rect(panel._names.item_count - 1)
	check(last_loadout.end.y <= panel._names.size.y and not panel._names.get_v_scroll_bar().visible, "long loadout list also has no inner scrollbar")
	panel._refresh_names()
	panel._filter_rooms("")
	panel._tabs.current_tab = 0
	var tick: int = world.current.tick
	await create_timer(0.05).timeout
	check(world.current.tick == tick, "moving platform clock stops while editing")
	check(not world.acquire_modal("map"), "map cannot take the dev panel's pause")
	world.release_modal("map")
	check(paused, "map close cannot unpause dev panel")
	panel._fields["imprint_unlocked"].button_pressed = true
	panel._fields["imprint_width"].text = "5"
	panel._fields["tokens"].text = "3"
	check(panel._apply() and state.tokens == 3 and state.abilities.imprint_width == 5 and state.abilities.imprint_unlocked, "panel applies a complete valid draft")
	state.tokens = 1
	panel.close_panel()
	panel.open_panel()
	panel._fields["imprint_duration"].text = "7.5"
	check(panel._apply() and state.tokens == 1 and session.loadout["tokens"] == 3, "editing an unrelated field does not overwrite retry resources")
	world.imprint.scripted = true
	world.imprint.scripted_cell = Vector2i(3, 8)
	world.imprint.refresh_preview()
	panel._fields["imprint_width"].text = str(DevCatalog.MAX_INTEGER)
	check(panel._apply() and world.imprint.preview_state() == "unavailable", "extreme width invalidates the old preview before drawing")
	world.imprint.refresh_preview()
	check(world.imprint.preview_reason() == "outside", "extreme width is refused without overflow or per-cell work")
	panel._fields["imprint_width"].text = "5"
	panel._apply()
	check(panel._fields.has("imprint_cooldown"), "the panel has a cooldown field")
	panel._fields["imprint_cooldown"].text = "0.2"
	check(panel._apply() and is_equal_approx(state.abilities.imprint_cooldown, 0.2), "panel applies a cooldown")
	var cooldown_control: Dictionary = DevCatalog.controls()["imprint_cooldown"]
	panel._fields["imprint_cooldown"].text = "0"
	for i in 3:
		panel._nudge("imprint_cooldown", 1, cooldown_control)
	check(panel._fields["imprint_cooldown"].text == "0.3", "three presses of + give 0.3, not float noise (%s)" % panel._fields["imprint_cooldown"].text)
	for i in 5:
		panel._nudge("imprint_cooldown", -1, cooldown_control)
	check(float(panel._fields["imprint_cooldown"].text) == 0.0, "and − stops at 0 (%s)" % panel._fields["imprint_cooldown"].text)
	panel._apply()
	check(is_zero_approx(state.abilities.imprint_cooldown), "and the cooldown can be turned off again")
	check(panel._classic != null and not panel._classic.button_pressed and not session.classic_imprint, "the Classic Imprint switch is on the Player tab, off")
	panel._classic.button_pressed = true
	check(session.classic_imprint, "turning it on reaches the session")
	check(session.status_line().contains("classic imprint"), "and the pause menu's status line says so (%s)" % session.status_line())
	check(not panel._draft().has("classic_imprint") and not panel._draft().get("abilities", {}).has("classic_imprint"), "it is not part of the draft")
	panel._fields["imprint_cooldown"].text = "0"
	check(panel._apply() and session.classic_imprint, "Apply does not change it")
	panel._fields["health"].text = "bad"
	panel._fields["tokens"].text = "2"
	check(not panel._apply() and state.tokens == 1, "invalid panel draft is atomic")
	_press(panel, KEY_ESCAPE)
	check(not panel.opened and not paused and state.tokens == 1, "Escape discards unapplied fields")
	check(session.classic_imprint, "and does not change the Classic switch")
	panel.open_panel()
	check(panel._classic.button_pressed, "the switch shows its state when the panel opens again")
	panel._classic.button_pressed = false
	check(not session.classic_imprint, "and turns off again")
	check(not session.status_line().contains("classic"), "with the status line clear of it")
	check(panel._half_hearts != null and panel._half_hearts.button_pressed and session.half_hearts_active(), "the half hearts switch is on the Player tab, on")
	panel._half_hearts.button_pressed = false
	check(not session.half_hearts_active(), "turning it off reaches the session")
	panel.close_panel()
	panel.open_panel()
	check(not panel._half_hearts.button_pressed, "and the switch shows it when the panel opens again")
	panel._half_hearts.button_pressed = true
	check(session.half_hearts_active(), "and turns on again")
	check(panel._token_marks != null and not panel._token_marks.button_pressed and not session.token_marks, "the token marks switch is on the Player tab, off")
	panel._token_marks.button_pressed = true
	check(session.token_marks and session.status_line().contains("token marks"), "turning it on reaches the session, and the status line")
	check(not panel._draft().has("token_marks") and not panel._draft().get("abilities", {}).has("token_marks"), "it is not part of the draft")
	panel._fields["imprint_cooldown"].text = "0"
	check(panel._apply() and session.token_marks, "Apply does not change it")
	_press(panel, KEY_ESCAPE)
	session.token_marks = false
	panel.open_panel()
	check(not panel._token_marks.button_pressed, "the switch shows the session's state when the panel opens again, not its own")
	panel._token_marks.button_pressed = true
	panel._token_marks.button_pressed = false
	check(not session.token_marks, "and turns off again")
	# Every control sits in the collapsible section it declares, and folding hides without disabling.
	var controls := DevCatalog.controls()
	controls.merge(DevCatalog.RESOURCES)
	for key in controls:
		if not panel._fields.has(key):
			continue
		var field = panel._fields[key]
		# An effects field with nothing implemented has no widget to find.
		var placed: Control = field if field is Control else (field.values()[0] if not field.is_empty() else null)
		if placed == null:
			continue
		check(_fold_of(placed) == panel._sections[controls[key]["section"]].get_parent(), "%s is in its %s section" % [key, controls[key]["section"]])
	check(_fold_of(panel._wall) == panel._sections["lash"].get_parent(), "wall strength is in the Tongue Lash section")
	check(_fold_of(panel._half_hearts) == panel._sections["resources"].get_parent(), "half hearts is in the tokens and hearts section")
	check(_fold_of(panel._classic) == panel._sections["imprint"].get_parent(), "Classic Imprint is in the Imprint section")
	check(_fold_of(panel._slow) == panel._sections["debug"].get_parent() and _fold_of(panel._token_marks) == panel._sections["debug"].get_parent(), "the view switches are in the Debug view section")
	var lash_fold: FoldableContainer = panel._sections["lash"].get_parent()
	check(lash_fold.folded and not panel._sections["resources"].get_parent().folded, "sections start folded, except tokens and hearts")
	lash_fold.folded = false
	check(not lash_fold.folded, "a section unfolds")
	panel._fields["tongue_cooldown"].text = "0.5"
	lash_fold.folded = true
	check(panel._fields["tongue_cooldown"].text == "0.5" and panel._draft()["error"].is_empty(), "a folded section keeps and still supplies its values")
	panel._fields["tongue_cooldown"].text = str(DevCatalog.defaults()["abilities"]["tongue_cooldown"])
	# The pixel font has ASCII only; anything else draws as a box with its code point in it (U+2212, the
	# Unicode minus, showed as "2212" on the - buttons).
	var odd: Array[String] = []
	var pending: Array[Node] = [panel]
	while not pending.is_empty():
		var node: Node = pending.pop_back()
		pending.append_array(node.get_children())
		if node is Button or node is Label or node is FoldableContainer:
			for ch in String(node.text if not node is FoldableContainer else node.title):
				if ch.unicode_at(0) > 126:
					odd.append("%s in '%s'" % [ch, node.text])
	check(odd.is_empty(), "every button and label in the dev panel is in the pixel font's ASCII (%s)" % [odd])
	check(panel._wall != null and panel._wall.text == "2", "the wall strength field is on the Player tab, at 2")
	panel._wall.text_submitted.emit("4")
	check(session.wall_strength() == 4 and panel._wall.text == "4", "typing a number sets the strength")
	panel._wall.text_submitted.emit("0")
	check(session.wall_strength() == 4 and panel._wall.text == "4", "an invalid number is refused and the field shows the real value")
	panel._wall.text_submitted.emit("x")
	check(session.wall_strength() == 4, "and so is text")
	session.wall_strength_override = 0
	panel._wall.text = "3"
	panel.close_panel()
	world._set_mode(2)
	_press(panel, KEY_F2)
	check(not panel.opened and panel._pending == 0, "panel defers opening during an animation")
	_press(panel, KEY_F2)
	check(panel._pending == -1, "second F2 cancels pending opening")
	_press(panel, KEY_F2)
	world._set_mode(0)
	await process_frame
	await process_frame
	check(panel.opened, "pending panel opens after the animation")
	panel.close_panel()

	# F7 slows the game, in a dev test with the panel shut.
	var toast: Toast = world.toast
	check(session.mode == session.Mode.DEV_TEST and not session.slow_motion, "a dev test starts at normal speed")
	_press(panel, KEY_F7)
	check(session.slow_motion and is_equal_approx(Engine.time_scale, 0.25) and toast._label.visible and toast._label.text == "Slow motion: 1/4 speed", "F7 slows the game to a quarter speed and says so")
	_press(panel, KEY_F7)
	check(not session.slow_motion and Engine.time_scale == 1.0 and toast._label.text == "Slow motion: off", "and again puts it back")
	panel.open_panel()
	_press(panel, KEY_F7)
	check(not session.slow_motion, "with the panel open, F7 does nothing")
	check(panel._slow != null and not panel._slow.button_pressed, "the panel offers slow motion, off")
	panel._slow.button_pressed = true
	check(session.slow_motion and Engine.time_scale < 1.0, "and its switch slows the game")
	panel._slow.button_pressed = false
	check(not session.slow_motion and Engine.time_scale == 1.0, "and puts it back")
	panel.close_panel()
	world.modal_owner = "pause"
	_press(panel, KEY_F7)
	check(not session.slow_motion, "while something else holds the input, it does nothing")
	world.modal_owner = ""
	world._set_mode(2)
	_press(panel, KEY_F7)
	check(not session.slow_motion, "and during an animation")
	world._set_mode(0)
	for mode in [session.Mode.NORMAL, session.Mode.ROOM_TEST]:
		session.mode = mode
		_press(panel, KEY_F7)
		check(not session.slow_motion and Engine.time_scale == 1.0, "outside a dev test (mode %d), it does nothing" % mode)
	session.mode = session.Mode.DEV_TEST
	# F8 cycles the camera view: the room's own, one screen, two, round again.
	check(session.view_override == 0, "a dev test starts on each room's own camera view")
	_press(panel, KEY_F8)
	check(session.view_override == 1 and toast._label.text == "Camera view: 1 screen", "F8 shows one screen and says so (%s)" % toast._label.text)
	_press(panel, KEY_F8)
	check(session.view_override == 2 and world.camera.zoom == Vector2.ONE and toast._label.text == "Camera view: 2 screens", "then two screens, zoomed out")
	_press(panel, KEY_F8)
	check(session.view_override == 0 and toast._label.text == "Camera view: room's own", "then the room's own again")
	panel.open_panel()
	_press(panel, KEY_F8)
	check(session.view_override == 0, "with the panel open, F8 does nothing")
	panel._set_view(2)
	check(session.view_override == 2 and panel._view_label.text.contains("2 screens"), "the panel's buttons set the view and show it")
	panel._set_view(0)
	panel.close_panel()
	world.modal_owner = "pause"
	_press(panel, KEY_F8)
	check(session.view_override == 0, "while something else holds the input, F8 does nothing")
	world.modal_owner = ""
	var map: Node = world.get_node("MapOverlay")
	map._set_open(true)
	panel.open_panel()
	check(not panel.opened and panel._pending >= 0, "dev panel waits for held map to close")
	map._set_open(false)
	for i in 15:
		await process_frame
	check(panel.opened and paused and world.modal_owner == "dev", "pause transfers to the panel after map closes")
	panel.close_panel()
	Input.action_press("jump")
	check(world.gameplay_input_blocked(), "held gameplay input is suppressed after closing")
	# A direction held through the panel does not turn the player either.
	world.player.scripted = false
	world.player.facing = 1
	Input.action_press("move_left")
	for i in 3:
		await physics_frame
	check(world.player.facing == 1, "a held direction does not turn the player while input is suppressed")
	Input.action_release("move_left")
	Input.action_release("jump")
	check(not world.gameplay_input_blocked(), "gameplay resumes once held keys are released")
	Input.action_press("move_left")
	for i in 2:
		await physics_frame
	Input.action_release("move_left")
	check(world.player.facing == -1, "and a fresh press turns them")
	world.player.facing = 1
	world.player.scripted = true
	_press(panel, KEY_F4)
	check(panel.opened and panel._tabs.current_tab == 1, "F4 focuses room selection")
	panel._room.text = "999"
	panel._start(false)
	check(world.current.info.id == "7" and panel._status.text.contains("No such room"), "invalid room selection leaves test unchanged")
	panel._room.text = "s1"
	panel._start(false)
	await process_frame
	await process_frame
	world = _current_world()
	panel = world.get_node("DevPanel")
	world.player.scripted = true
	check(world.current.info.id == "s1" and not paused and state.tokens == 3, "room picker starts a save-room test and replenishes the loadout")
	panel.open_panel()
	await process_frame
	await process_frame
	check(panel._window.size.x <= 312 and panel._window.size.y <= 160, "panel fits the native viewport")
	if DisplayServer.get_name() != "headless":
		for tab in 3:
			panel._tabs.current_tab = tab
			await process_frame
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png("res://build/dev-panel-%d.png" % tab)
	panel.close_panel()
	world.free()
	finish("DEV UI")


func _current_world() -> Node:
	for child in root.get_children():
		if child.has_method("warp_to"):
			return child
	return null


func _press(panel: Node, key: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = key
	event.pressed = true
	panel._input(event)


## The folding section a control is drawn in.
func _fold_of(node: Node) -> Node:
	while node != null and not node is FoldableContainer:
		node = node.get_parent()
	return node
