extends TestCase

## Abilities, the state that goes in a save, and the save file: written, read
## back, and survived when it is damaged, old, new, or points at a room that
## is gone. Uses its own file, never the player's save.

const TEMP := "user://save_test.json"


func _initialize() -> void:
	var ok := true
	ok = _abilities() and ok
	ok = _file() and ok
	ok = _atomic() and ok
	for path in [TEMP, TEMP + ".bad", TEMP + ".tmp"]:
		DirAccess.remove_absolute(path)
	finish("SAVE", ok)


func _abilities() -> bool:
	var ok := true
	var width := Upgrades.get_def("imprint_width")
	var effect := Upgrades.get_def("imprint_effect")
	var a := Abilities.new()
	var unlock := Upgrades.get_def("imprint")
	ok = check(not a.imprint_unlocked, "Imprint starts locked") and ok
	ok = check(a.apply(unlock, true) and a.imprint_unlocked, "the Imprint upgrade unlocks it") and ok
	ok = check(not a.apply(unlock, true) and a.imprint_unlocked, "and does nothing the second time") and ok
	ok = check(Abilities.from_dict(a.to_dict()).imprint_unlocked, "the unlock survives to_dict and from_dict") and ok
	a = Abilities.new()
	ok = check(a.imprint_width == 2 and is_equal_approx(a.imprint_duration, 1.5) and a.imprint_max_active == 1 and is_zero_approx(a.imprint_cooldown) and a.imprint_effects.is_empty(), "the starting abilities are width 2, 1.5 s, one at a time, no cooldown, no effects") and ok
	ok = check(a.apply(width, 4) and a.imprint_width == 4, "a wider upgrade widens") and ok
	ok = check(not a.apply(width, 3) and a.imprint_width == 4, "a narrower one later takes nothing away") and ok
	ok = check(not a.apply(width, 4), "the same one again changes nothing") and ok
	ok = check(Abilities.from_dict({"imprint_width": 2}).imprint_width == 2, "an old save keeps the width it stored") and ok
	ok = check(a.apply(Upgrades.get_def("imprint_duration"), 6.5) and is_equal_approx(a.imprint_duration, 6.5), "a longer duration lasts longer") and ok
	ok = check(a.apply(effect, "bounce") and a.imprint_effects == ["bounce"], "an effect is gained") and ok
	ok = check(not a.apply(effect, "bounce") and a.imprint_effects == ["bounce"], "and only once") and ok
	var b := a.copy()
	b.imprint_effects.append("glow")
	ok = check(a.imprint_effects == ["bounce"], "a copy shares nothing with the original") and ok
	var c := Abilities.from_dict(a.to_dict())
	ok = check(c.imprint_width == 4 and c.imprint_effects == ["bounce"] and is_equal_approx(c.imprint_duration, 6.5), "to_dict and from_dict round-trip") and ok
	var d := Abilities.from_dict({"imprint_width": 5, "unheard_of": 1})
	ok = check(d.imprint_width == 5 and d.imprint_max_active == 1, "from_dict keeps what it knows and ignores the rest") and ok

	# The cooldown is a "min" upgrade: lower is better, and nothing is taken away.
	var cooldown := Upgrades.get_def("imprint_cooldown")
	var e := Abilities.new()
	e.imprint_cooldown = 0.5
	ok = check(e.apply(cooldown, 0.2) and is_equal_approx(e.imprint_cooldown, 0.2), "a shorter cooldown is taken") and ok
	ok = check(not e.apply(cooldown, 0.4) and is_equal_approx(e.imprint_cooldown, 0.2), "a longer one later takes nothing away") and ok
	ok = check(not e.apply(cooldown, 0.2) and is_equal_approx(e.imprint_cooldown, 0.2), "the same one again changes nothing") and ok
	ok = check(is_equal_approx(Abilities.from_dict(e.to_dict()).imprint_cooldown, 0.2), "the cooldown survives to_dict and from_dict") and ok
	ok = check(is_zero_approx(Abilities.from_dict({"imprint_width": 3}).imprint_cooldown), "a save without a cooldown loads with it off") and ok
	ok = check(is_equal_approx(Abilities.from_dict({"imprint_duration": 2.5}).imprint_duration, 2.5), "and an old save keeps the duration it stored") and ok
	ok = check(Upgrades.check("tongue_cooldown", "0.5").is_empty() and not Upgrades.check("tongue_cooldown", "long").is_empty(), "a cooldown pickup takes a number") and ok
	ok = check(not Upgrades.check("imprint_cooldown", "0.5").is_empty(), "and the Imprint one is dev-only, so no room may give it") and ok
	ok = check(Abilities.new().describe() == "imprint locked" and e.describe() == "imprint locked", "describe is unchanged while Imprint is locked") and ok
	e.imprint_unlocked = true
	var plain := Abilities.new()
	plain.imprint_unlocked = true
	ok = check(e.describe().contains("0.2 s cooldown") and not plain.describe().contains("cooldown"), "describe names a cooldown only when there is one") and ok
	ok = check(a.to_dict().keys() == Abilities.stats(), "to_dict writes each declared stat and nothing else") and ok
	var old_gun := Abilities.from_dict({"gun_unlocked": true, "air_jumps": -4, "tongue_snap": 0.25, "tongue_strike": 0.2, "tongue_creep": -1.0, "imprint_effects": ["bounce"], "not_a_stat": 9})
	ok = check(old_gun.tongue_unlocked and not old_gun.to_dict().has("gun_unlocked") and old_gun.air_jumps == 0 and is_equal_approx(old_gun.tongue_snap, 1.0) and is_equal_approx(old_gun.tongue_strike, 1.0) and is_zero_approx(old_gun.tongue_creep) and old_gun.imprint_effects == ["bounce"] and is_equal_approx(old_gun.tongue_length, Abilities.new().tongue_length), "a save from the gun keeps the power, a value under its floor is lifted, and an unknown stat is ignored") and ok
	return ok


func _file() -> bool:
	var ok := true
	var state: Node = root.get_node("GameState")
	var save: Node = root.get_node("Save")
	save.path = TEMP
	save.enabled = true
	DirAccess.remove_absolute(TEMP)
	DirAccess.remove_absolute(TEMP + ".bad")

	state.reset()
	ok = check(save.load_game().is_empty(), "with no save file there is nothing to load") and ok

	var def := EntityDef.new()
	def.id = "p"
	def.props = {"upgrade": "imprint_width", "value": "4"}
	state.visit("1")
	state.visit("3")
	var line: String = state.collect(def)
	ok = check(line == "Imprint Width +1", "taking a pickup says what it gave (%s)" % line) and ok
	ok = check(state.has_flag("pickup:p") and state.abilities.imprint_width == 4, "and sets its flag and the ability") and ok
	ok = check(save.write("3", Vector2(120.5, 80.0)), "the save is written") and ok

	state.reset()
	ok = check(not state.has_flag("pickup:p") and state.abilities.imprint_width == 2 and state.visited.is_empty(), "resetting forgets everything") and ok
	var where: Dictionary = save.load_game()
	ok = check(where.get("room") == "3" and where.get("position") == Vector2(120.5, 80.0), "loading says which room and where (%s)" % [where]) and ok
	ok = check(state.has_flag("pickup:p") and state.abilities.imprint_width == 4 and state.visited.has("1") and state.visited.has("3"), "and restores the flags, abilities and visited rooms") and ok

	# Tokens and how full each 3TM is come back too.
	var token := EntityDef.new()
	token.type = "token"
	token.id = "t"
	state.reset()
	state.take_token(token)
	state.take_token(token)
	state.machines["m"] = 2
	save.write("3", Vector2(10, 10))
	state.reset()
	ok = check(state.tokens == 0 and state.machines.is_empty(), "resetting empties the pockets and the machines") and ok
	save.load_game()
	ok = check(state.tokens == 2 and state.machines == {"m": 2} and state.has_flag("token:t"), "a save keeps the tokens carried, the machines' fill and the token flag (%d, %s)" % [state.tokens, state.machines]) and ok
	state.reset()
	for i in 5:
		state.take_token(token)
	ok = check(state.tokens == _cap(state), "a pocket holds at most the cap (%d)" % state.tokens) and ok
	_write('{"version": 2, "room": "1", "position": [10, 10], "tokens": 99, "machines": {"m": 7, "n": "x"}}')
	save.load_game()
	ok = check(state.tokens == _cap(state) and state.machines.get("m") == 3, "a damaged save cannot hold more than the cap or fill a machine past three (%d, %s)" % [state.tokens, state.machines]) and ok

	# The tongue began at 70 px: a save holding that loads at the new 100 px start,
	# and a longer one (a length upgrade, the dev tools) is kept.
	state.reset()
	_write('{"version": 3, "room": "3", "position": [10, 10], "abilities": {"tongue_unlocked": true, "tongue_length": 70.0}}')
	save.load_game()
	ok = check(state.abilities.tongue_unlocked and is_equal_approx(state.abilities.tongue_length, 100.0), "a save from the 70 px tongue loads at 100 px (%s)" % state.abilities.tongue_length) and ok
	state.reset()
	_write('{"version": 3, "room": "3", "position": [10, 10], "abilities": {"tongue_unlocked": true, "tongue_length": 140.0}}')
	save.load_game()
	ok = check(is_equal_approx(state.abilities.tongue_length, 140.0), "and a longer saved tongue is kept (%s)" % state.abilities.tongue_length) and ok

	# The map's zoom is saved with the game.
	state.reset()
	state.map_zoom = 2
	save.write("3", Vector2(10, 10))
	state.reset()
	save.load_game()
	ok = check(state.map_zoom == 2, "a save keeps the map's zoom (%d)" % state.map_zoom) and ok

	# The save room and the health come back, and a damaged value cannot hurt.
	state.reset()
	ok = check(state.save_room == "" and state.health == 4 and state.max_health == 2, "a new game has no save room and the base heart") and ok
	state.save_room = "s1"
	state.health = 3
	state.max_health = 3
	save.write("s1", Vector2(165, 85))
	state.reset()
	ok = check(state.save_room == "" and state.health == 4, "resetting forgets them") and ok
	where = save.load_game()
	ok = check(state.save_room == "s1" and state.health == 3 and where.get("room") == "s1", "a save keeps the save room and the health (%s, %d)" % [state.save_room, state.health]) and ok
	_write('{"version": 3, "room": "s1", "position": [10, 10], "save_room": 5, "health": -4}')
	save.load_game()
	ok = check(state.save_room == "" and state.health == 4, "a save room that is not text, or health below zero, is dropped (%s, %d)" % [state.save_room, state.health]) and ok

	# Saves from before the base heart count pips only, so they gain one heart.
	state.load_dict({"health": 2, "max_health": 3})
	ok = check(state.health == 8 and state.max_health == 5, "an old save gains the base heart (%d/%d)" % [state.health, state.max_health]) and ok
	state.load_dict({})
	ok = check(state.health == 4 and state.max_health == 2, "an empty save is a new game (%d/%d)" % [state.health, state.max_health]) and ok
	# A save from before half hearts counts whole hearts.
	state.load_dict({"health_base": 2, "health": 1, "max_health": 3})
	ok = check(state.health == 2 and state.max_health == 3, "a save in whole hearts becomes hit points (%d/%d)" % [state.health, state.max_health]) and ok
	state.health = 3
	state.max_health = 4
	var round_trip: Dictionary = state.to_dict()
	state.load_dict(round_trip)
	ok = check(round_trip["health_base"] == 2 and round_trip["health_unit"] == 2 and state.health == 3 and state.max_health == 4, "a new save round-trips unshifted (%d/%d)" % [state.health, state.max_health]) and ok

	# A game from before room 1 became the save room s1 carries over.
	_write('{"version": 2, "room": "1", "position": [10, 10], "visited": ["1", "2"], "flags": ["token:r2_token"]}')
	where = save.load_game()
	ok = check(where.get("room") == "s1" and state.visited.has("s1") and state.visited.has("2") and not state.visited.has("1"), "a version 2 save has room 1 renamed s1 (%s, %s)" % [where, state.visited.keys()]) and ok
	ok = check(state.has_flag("save:s1_save") and state.has_flag("token:r2_token") and state.save_room == "s1", "its machine counts as used and it keeps what it had") and ok
	_write('{"version": 2, "room": "1", "position": [10, 10], "visited": "x", "flags": 5}')
	where = save.load_game()
	ok = check(where.get("room") == "s1" and state.has_flag("save:s1_save"), "and a version 2 save with damaged lists still loads") and ok

	save.enabled = false
	ok = check(not save.write("3", Vector2.ZERO) and save.load_game().is_empty(), "a disabled save neither writes nor reads") and ok
	save.enabled = true

	_write('{"version": 1, "room": "1", "position": [10, 10], "flags": ["pickup:r2_imprint"]}')
	ok = check(save.load_game().is_empty() and FileAccess.file_exists(TEMP + ".bad") and not FileAccess.file_exists(TEMP), "a save from the world where Imprint was free is set aside, not loaded") and ok
	DirAccess.remove_absolute(TEMP + ".bad")

	_write('{"version": 2, "room": "99", "position": [10, 10], "abilities": {"imprint_width": 5}, "flags": ["pickup:x"], "visited": ["1"]}')
	where = save.load_game()
	ok = check(where.is_empty() and state.abilities.imprint_width == 5 and state.has_flag("pickup:x"), "a save for a room that is gone still gives the abilities, but no place") and ok

	_write('{"version": 3, "room": "s2", "position": [165, 165], "save_room": "s2", "health": 2, "abilities": {"imprint_unlocked": true}, "visited": ["7", "8", "s2"]}')
	where = save.load_game()
	ok = check(where.get("room") == "s2" and state.save_room == "s2" and state.health == 8 and state.abilities.imprint_unlocked and state.visited.has("8"), "a pre-merge save with room 8 visited still resumes at s2 with progression") and ok

	# Room 12's old top-right token became room 15's: the flag moves, the pocket stays full.
	_write('{"version": 3, "room": "s2", "position": [165, 165], "save_room": "s2", "tokens": 3, "health_base": 2, "health": 2, "max_health": 2, "flags": ["token:r12_token_spinner", "token:r12_token_ledge"], "visited": ["s2"]}')
	save.load_game()
	ok = check(state.tokens == 3 and state.has_flag("token:r15_token") and not state.has_flag("token:r12_token_spinner") and state.has_flag("token:r12_token_ledge"), "a save that took room 12's retired token has taken room 15's, and keeps its three tokens") and ok
	var pocket_full := ExitRules.met(root.get_node("WorldData").rooms["15"], state.flags)
	ok = check(pocket_full, "so room 15's exits open with a full pocket") and ok
	_write('{"version": 3, "room": "s2", "position": [165, 165], "save_room": "s2", "tokens": 0, "health_base": 2, "health": 2, "max_health": 2, "flags": [], "visited": ["s2"]}')
	save.load_game()
	ok = check(not ExitRules.met(root.get_node("WorldData").rooms["15"], state.flags), "a fresh save still needs room 15's token") and ok

	_write("this is not json")
	ok = check(save.load_game().is_empty() and FileAccess.file_exists(TEMP + ".bad") and not FileAccess.file_exists(TEMP), "a damaged file is set aside as .bad and the game starts fresh") and ok

	_write('{"version": 99, "room": "1", "position": [10, 10]}')
	ok = check(save.load_game().is_empty() and not FileAccess.file_exists(TEMP), "a save from a newer game is set aside, not overwritten") and ok

	_write('{"version": 2, "room": "1"}')
	ok = check(save.load_game().is_empty(), "a save with no position gives no place") and ok

	save.erase()
	ok = check(not FileAccess.file_exists(TEMP), "erase removes the save") and ok
	save.write("3", Vector2(10, 10))
	save.enabled = false
	save.erase()
	ok = check(FileAccess.file_exists(TEMP), "erase does nothing while saving is off") and ok
	save.enabled = true
	save.erase()
	save.enabled = false
	state.reset()
	return ok


## A save is written beside the old one and renamed into place, so a write
## that stops half way never leaves a broken save.
func _atomic() -> bool:
	var ok := true
	var save: Node = root.get_node("Save")
	var state: Node = root.get_node("GameState")
	save.path = TEMP
	save.enabled = true
	for path in [TEMP, TEMP + ".bad", TEMP + ".tmp"]:
		DirAccess.remove_absolute(path)
	state.reset()
	state.tokens = 2
	ok = check(save.write("3", Vector2(15, 25)), "a save is written") and ok
	ok = check(FileAccess.file_exists(TEMP) and not FileAccess.file_exists(TEMP + ".tmp"), "and nothing is left beside it") and ok
	state.reset()
	var where: Dictionary = save.load_game()
	ok = check(where.get("room") == "3" and state.tokens == 2, "and it reads back") and ok

	# Stopped after writing, before the rename: the whole new save is put in place.
	DirAccess.rename_absolute(TEMP, TEMP + ".tmp")
	ok = check(save.has_game() and not FileAccess.file_exists(TEMP), "a written save that was never renamed counts as a save, and asking moves nothing") and ok
	state.reset()
	ok = check(save.load_game().get("room") == "3" and state.tokens == 2 and FileAccess.file_exists(TEMP) and not FileAccess.file_exists(TEMP + ".tmp"), "and loading puts it in place") and ok

	# A first save cut off half way: there is no save to continue, and it goes.
	DirAccess.remove_absolute(TEMP)
	_write_to(TEMP + ".tmp", "{\"version\": 3, \"ro")
	ok = check(not save.has_game(), "a first save cut off half way is not a save to continue") and ok
	ok = check(save.load_game().is_empty() and not FileAccess.file_exists(TEMP) and not FileAccess.file_exists(TEMP + ".tmp") and not FileAccess.file_exists(TEMP + ".bad"), "and loading drops it") and ok
	state.reset()
	state.tokens = 2
	save.write("3", Vector2(15, 25))

	# A rename that failed: the save in place is kept and the other dropped.
	_write_to(TEMP + ".tmp", "half a sa")
	ok = check(save.load_game().get("room") == "3" and not FileAccess.file_exists(TEMP + ".tmp") and not FileAccess.file_exists(TEMP + ".bad"), "a stray file beside a good save is dropped and the save loads") and ok

	# A write that cannot happen leaves the old save alone.
	var before := FileAccess.get_file_as_string(TEMP)
	save.path = "user://no_such_folder_for_save_test/save.json"
	ok = check(not save.write("4", Vector2.ZERO), "a save that cannot be written says so") and ok
	save.path = TEMP
	ok = check(FileAccess.get_file_as_string(TEMP) == before, "and the old save is untouched") and ok

	_write_to(TEMP + ".tmp", "{}")
	save.erase()
	ok = check(not FileAccess.file_exists(TEMP) and not FileAccess.file_exists(TEMP + ".tmp"), "erase removes the save and anything beside it") and ok
	save.enabled = false
	state.reset()
	return ok


func _write_to(path: String, text: String) -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(text)
	file.close()


func _cap(state: Node) -> int:
	return state.TOKEN_CAP


func _write(text: String) -> void:
	var file := FileAccess.open(TEMP, FileAccess.WRITE)
	file.store_string(text)
	file.close()
