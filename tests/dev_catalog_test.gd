extends TestCase

## The extension contract, exact edits, and separate named-loadout persistence.

const TEMP := "user://dev_catalog_test.json"


func _initialize() -> void:
	check(DevCatalog.problems().is_empty(), "all current upgrades have dev controls")
	var definitions := Upgrades.all().duplicate(true)
	definitions["forgotten"] = {"name": "Future power", "stat": "imprint_width", "kind": "max"}
	check(not DevCatalog.problems(definitions).is_empty(), "a new upgrade without dev metadata fails coverage")
	definitions["forgotten"]["dev"] = {"type": "int", "min": 1, "step": 1, "section": "imprint"}
	check(DevCatalog.problems(definitions).is_empty() and DevCatalog.controls(definitions)["imprint_width"]["type"] == "int", "registered upgrades generate controls without a new widget")
	var stats: Array = Abilities.stats().duplicate()
	stats.append("future_stat")
	var sectionless: Dictionary = Upgrades.all().duplicate(true)
	sectionless["imprint_width"]["dev"].erase("section")
	check(not DevCatalog.problems(sectionless).is_empty(), "an upgrade with no dev section fails coverage")
	var misfiled: Dictionary = Upgrades.all().duplicate(true)
	misfiled["imprint_width"]["dev"]["section"] = "nowhere"
	check(not DevCatalog.problems(misfiled).is_empty(), "an upgrade in an unknown section fails coverage")
	check(DevCatalog.section_ids().size() == DevCatalog.SECTIONS.size() and DevCatalog.section_ids().has("lash"), "sections have unique ids")
	var seen := {}
	for id in DevCatalog.section_ids():
		seen[id] = true
	check(seen.size() == DevCatalog.SECTIONS.size(), "no two sections share an id")
	for key in DevCatalog.RESOURCES:
		check(DevCatalog.section_ids().has(DevCatalog.RESOURCES[key]["section"]), "resource %s is in a real section" % key)
	check(not DevCatalog.problems({}, stats).is_empty(), "an unregistered ability stat fails coverage")
	var state: Node = root.get_node("GameState")
	check(DevCatalog.RESOURCES["tokens"]["max"] == state.TOKEN_CAP, "dev token bounds match the gameplay cap")
	var ability := Abilities.new()
	var controls := DevCatalog.controls()
	check(ability.to_dict().keys() == Abilities.stats(), "to_dict writes exactly the declared stats")
	for stat in Abilities.stats():
		check(controls.has(stat), "stat %s has a dev control" % stat)
	for property in ability.get_property_list():
		if property["usage"] & PROPERTY_USAGE_SCRIPT_VARIABLE:
			var key: String = property["name"]
			check(Abilities.stats().has(key) and ability.to_dict().has(key), "ability property %s is registered and serialized" % key)
			var changed := Abilities.new()
			var value: Variant = changed.get(key)
			if value is bool:
				value = not value
			elif value is int or value is float:
				value += 1
			elif value is Array:
				value.append("serialization_fixture")
			changed.set(key, value)
			check(Abilities.from_dict(changed.to_dict()).get(key) == value, "ability %s round-trips a nondefault value" % key)
	var sample := DevCatalog.defaults()
	sample["abilities"]["imprint_width"] = 5
	check(DevCatalog.validate(sample).is_empty() and Abilities.from_dict(sample["abilities"]).imprint_width == 5, "registered values serialize and deserialize")
	for invalid in [-1, 0, 1.5, INF, NAN, "5", true]:
		sample["abilities"]["imprint_width"] = invalid
		check(not DevCatalog.validate(sample).is_empty(), "reject invalid width %s" % str(invalid))
	sample = DevCatalog.defaults()
	sample["tokens"] = 4
	check(not DevCatalog.validate(sample).is_empty(), "tokens cannot exceed the real cap")
	sample = DevCatalog.defaults()
	sample["abilities"]["imprint_effects"] = ["bounce"]
	check(not DevCatalog.validate(sample).is_empty(), "stored effect names cannot pretend bounce is implemented")
	var restored := DevCatalog.reconcile({"abilities": {"old_power": 1, "imprint_effects": ["bounce"], "imprint_width": 5}})
	check(restored["error"].is_empty() and restored["warnings"].size() == 2 and restored["loadout"]["abilities"]["imprint_duration"] == Abilities.new().imprint_duration and restored["loadout"]["abilities"]["imprint_cooldown"] == 0.0, "old loadouts get defaults and visible removed-feature warnings")
	sample = DevCatalog.defaults()
	for good in [0, 0.2, 5, 5.0]:
		sample["abilities"]["imprint_cooldown"] = good
		check(DevCatalog.validate(sample).is_empty() and Abilities.from_dict(sample["abilities"]).imprint_cooldown == float(good), "accept cooldown %s" % str(good))
	for invalid in [-0.1, -1, INF, NAN, "0.2", true]:
		sample["abilities"]["imprint_cooldown"] = invalid
		check(not DevCatalog.validate(sample).is_empty(), "reject invalid cooldown %s" % str(invalid))
	var old_loadout := DevCatalog.reconcile({"abilities": {"imprint_width": 3, "imprint_duration": 2.5}})
	check(old_loadout["error"].is_empty() and old_loadout["loadout"]["abilities"]["imprint_cooldown"] == 0.0 and old_loadout["loadout"]["abilities"]["imprint_duration"] == 2.5, "an old loadout without a cooldown gets it off and keeps its own duration")
	sample = DevCatalog.defaults()
	sample["max_health"] = -1
	check(sample.has("max_health") and not DevCatalog.validate(sample).is_empty(), "the frame length is a resource and cannot go below zero")
	sample["max_health"] = 0
	check(DevCatalog.RESOURCES["max_health"]["min"] == Progression.BASE_HEALTH and not DevCatalog.validate(sample).is_empty(), "max hearts has a minimum of the base")
	var pre_bar := DevCatalog.reconcile({"abilities": {}, "tokens": 1, "health": 3})
	check(pre_bar["error"].is_empty() and pre_bar["loadout"]["health"] == 6 and pre_bar["loadout"]["max_health"] == 3, "a loadout from before the frame length still loads, in hit points")
	var halves := DevCatalog.reconcile({"abilities": {}, "tokens": 0, "health": 3.0, "max_health": 2.0, "health_unit": 2.0})
	check(halves["error"].is_empty() and int(halves["loadout"]["health"]) == 3 and halves["loadout"]["max_health"] == 2, "a loadout in hit points keeps a half heart")
	check(DevCatalog.with_loadout({}, halves["loadout"])["health_unit"] == 2 and Progression.from_dict(DevCatalog.with_loadout({}, halves["loadout"])).health == 3, "and applies to a fresh state unconverted")
	var broken := DevCatalog.reconcile({"abilities": {}, "tokens": 0, "health": 1.5})
	check(not broken["error"].is_empty() and broken["loadout"]["health"] == 1.5, "an old loadout with a fractional health is refused, not doubled into a whole number")
	check(DevCatalog.reconcile({"abilities": {}, "tokens": 0, "health": 0, "max_health": 0})["loadout"]["max_health"] == Progression.BASE_HEALTH, "an old loadout with max hearts 0 becomes the base")
	check(DevCatalog.with_loadout({}, pre_bar["loadout"])["max_health"] == 3, "and its bar is as long as its pips")
	check(DevCatalog.capture({"abilities": {}, "tokens": 0, "health": 2, "max_health": 5})["max_health"] == 5, "a capture keeps the bar's empty pips")
	var progression := {"flags": ["pickup:keep"], "machines": {"m": 2}}
	var merged := DevCatalog.with_loadout(progression, restored["loadout"])
	merged["machines"]["m"] = 3
	check(progression["machines"]["m"] == 2 and merged["flags"] == ["pickup:keep"], "snapshot overlays deep-copy progression")
	# The tongue's shape stats: bounded, and loadouts carry them.
	sample = DevCatalog.defaults()
	for bad in [["tongue_creep", -0.01], ["tongue_creep", 0.6], ["tongue_creep_reach", 21.0], ["tongue_ramp", -1], ["tongue_strike", 0.5], ["tongue_strike", 11], ["tongue_settle", 1.1], ["tongue_settle", -0.1], ["tongue_stick", 0.6], ["tongue_stick", NAN], ["tongue_pad", 1], ["tongue_pad", "true"]]:
		sample = DevCatalog.defaults()
		sample["abilities"][bad[0]] = bad[1]
		check(not DevCatalog.validate(sample).is_empty(), "reject %s = %s" % [bad[0], str(bad[1])])
	sample = DevCatalog.defaults()
	sample["abilities"].merge({"tongue_creep": 0.0, "tongue_stick": 0.2, "tongue_pad": false, "tongue_settle": 0.5}, true)
	var round_trip := DevCatalog.reconcile(sample)
	check(round_trip["error"].is_empty() and round_trip["warnings"].is_empty() and round_trip["loadout"]["abilities"] == sample["abilities"], "a loadout with a tuned tongue comes back as it was")
	var old_tongue := DevCatalog.reconcile({"abilities": {"tongue_unlocked": true, "tongue_speed": 300.0}})
	check(old_tongue["error"].is_empty() and is_equal_approx(old_tongue["loadout"]["abilities"]["tongue_strike"], 3.0) and old_tongue["loadout"]["abilities"]["tongue_pad"] == true and old_tongue["loadout"]["abilities"]["tongue_speed"] == 300.0, "a loadout from before the shape stats gets the starting values and keeps its own speed")
	# Tongue Climb: bounded, in its own section, carried by loadouts, and absent from an old one.
	for bad in [["climb_hold", 0.0], ["climb_hold", 6.0], ["climb_wiggle", -0.1], ["climb_wiggle", 3.0], ["climb_zip_speed", 5], ["climb_zip_speed", 2500], ["climb_hold", NAN], ["tongue_climb", 1], ["climb_ceiling", "true"], ["climb_breakable", 0], ["climb_land_to_restick", "on"]]:
		sample = DevCatalog.defaults()
		sample["abilities"][bad[0]] = bad[1]
		check(not DevCatalog.validate(sample).is_empty(), "reject %s = %s" % [bad[0], str(bad[1])])
	for key in ["tongue_climb", "climb_hold", "climb_wiggle", "climb_zip_speed", "climb_breakable", "climb_ceiling", "climb_land_to_restick"]:
		check(DevCatalog.controls().get(key, {}).get("section") == "climb", "%s is a control in the Tongue Climb section" % key)
	sample = DevCatalog.defaults()
	sample["abilities"].merge({"tongue_climb": true, "climb_hold": 1.5, "climb_wiggle": 0.4, "climb_zip_speed": 800.0, "climb_breakable": false, "climb_ceiling": false, "climb_land_to_restick": true}, true)
	round_trip = DevCatalog.reconcile(sample)
	check(round_trip["error"].is_empty() and round_trip["warnings"].is_empty() and round_trip["loadout"]["abilities"] == sample["abilities"], "a loadout with Tongue Climb comes back as it was")
	var before_climb := DevCatalog.reconcile({"abilities": {"tongue_unlocked": true}})
	check(before_climb["error"].is_empty() and before_climb["loadout"]["abilities"]["tongue_climb"] == false and is_equal_approx(before_climb["loadout"]["abilities"]["climb_hold"], 0.5), "a loadout from before Tongue Climb has it off, with the starting values")
	_store()
	for path in [TEMP, TEMP + ".tmp"]:
		DirAccess.remove_absolute(path)
	finish("DEV CATALOG")


func _store() -> void:
	DirAccess.remove_absolute(TEMP)
	var store := DevLoadouts.new()
	store.path = TEMP
	store.read()
	var powers := DevCatalog.defaults()
	powers["health"] = 3
	check(store.put("Basic", powers).is_empty(), "save a named loadout")
	powers["health"] = 9
	check(store.entries["Basic"]["health"] == 3, "saved values share no mutable state")
	check(not store.put("Basic", powers).is_empty(), "creating a duplicate name fails")
	check(store.put("Basic", powers, true).is_empty(), "explicit update replaces a loadout")
	var again := DevLoadouts.new()
	again.path = TEMP
	again.read()
	check(again.error.is_empty() and again.entries["Basic"]["health"] == 9, "loadouts survive reload")
	check(again.rename("Basic", "Wide").is_empty() and again.entries.has("Wide") and not again.entries.has("Basic"), "rename persists")
	check(again.remove("Wide").is_empty() and again.entries.is_empty(), "delete persists")
	for data in ["{bad", '{"version":99,"loadouts":{}}']:
		var file := FileAccess.open(TEMP, FileAccess.WRITE)
		file.store_string(data)
		file.close()
		again.read()
		check(not again.error.is_empty() and not again.put("New", powers).is_empty() and FileAccess.get_file_as_string(TEMP) == data, "damaged or newer store is not overwritten")
	var unwritable := DevLoadouts.new()
	unwritable.path = "user://missing_dev_test_directory/loadouts.json"
	check(not unwritable.put("Fail", powers).is_empty() and unwritable.entries.is_empty(), "write failure keeps in-memory entries unchanged")
