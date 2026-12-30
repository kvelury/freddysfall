class_name DevCatalog
extends RefCounted

## Pure descriptions and validation for editable playtest state. Upgrade controls
## come from the gameplay registry; resources use the same control format.

## The collapsible groups of the dev panel's Player tab, in order. Every control
## names one in its `section`; a control that fits none starts a new section here.
const SECTIONS := [
	{"id": "resources", "title": "Tokens & hearts"},
	{"id": "movement", "title": "Movement"},
	{"id": "lash", "title": "Tongue Lash"},
	{"id": "climb", "title": "Tongue Climb"},
	{"id": "imprint", "title": "Imprint (legacy)"},
	{"id": "debug", "title": "Debug view"},
]

const RESOURCES := {
	"tokens": {"name": "Tokens", "type": "int", "min": 0, "max": 3, "step": 1, "section": "resources"},
	"health": {"name": "Health (half hearts)", "type": "int", "min": 0, "step": 1, "section": "resources"},
	# The frame's length, never below the base heart. A loadout with more hearts
	# than this raises it to match.
	"max_health": {"name": "Max hearts", "type": "int", "min": 2, "step": 1, "section": "resources"},
}
## Ability names a stored loadout may still use, and what they are now.
const LEGACY_KEYS := {"gun_unlocked": "tongue_unlocked", "gun_cooldown": "tongue_cooldown", "gun_shot_speed": "tongue_speed"}
## The powers a launch code gives, in the order the game gives them: `dev=11` the
## first, `dev=111` the first two, and so on (see `LaunchArgs.dev_level_of`). Each is
## an upgrade id and the value it is given (`true` for an unlock). A new power goes
## on the end, and `launch_problems` checks each is a real upgrade a room may give.
const LAUNCH_POWERS := [
	["double_jump", 1],
	["tongue_lash", true],
	["tongue_climb", true],
]
## Integers pass through cell rectangles and UI numbers. Keep them representable
## exactly, rather than accepting an overflowing float as a valid stat.
const MAX_INTEGER := 2147483647


static func section_ids() -> Array[String]:
	var ids: Array[String] = []
	for section in SECTIONS:
		ids.append(String(section["id"]))
	return ids


static func controls(definitions: Dictionary = {}) -> Dictionary:
	if definitions.is_empty():
		definitions = Upgrades.all()
	var out := {}
	for id in definitions:
		var upgrade: Dictionary = definitions[id]
		if not upgrade.get("dev") is Dictionary:
			continue
		var control: Dictionary = upgrade["dev"].duplicate(true)
		control["name"] = upgrade["name"]
		out[String(upgrade["stat"])] = control
	return out


## Every upgrade and every serialized ability needs an explicit dev decision.
## `stats` left empty means every stat Abilities declares.
static func problems(definitions: Dictionary = {}, stats: Array = []) -> Array[String]:
	if definitions.is_empty():
		definitions = Upgrades.all()
	var errors: Array[String] = []
	var known := controls(definitions)
	for id in definitions:
		var def: Dictionary = definitions[id]
		if not def.get("dev") is Dictionary:
			errors.append("Upgrade %s needs dev control metadata." % id)
			continue
		var control: Dictionary = def["dev"]
		if not ["bool", "int", "float", "effects", "unsupported"].has(control.get("type", "")):
			errors.append("Upgrade %s has an unknown dev control type." % id)
		if not control.has("section"):
			errors.append("Upgrade %s needs a dev section." % id)
		elif not section_ids().has(control["section"]):
			errors.append("Upgrade %s has an unknown dev section." % id)
		if control.get("type") == "unsupported" and String(control.get("reason", "")).is_empty():
			errors.append("Upgrade %s needs a reason for missing dev support." % id)
	if stats.is_empty():
		stats = Abilities.stats()
	for stat in stats:
		if not known.has(stat):
			errors.append("Ability %s needs a dev control or an explicit exception." % stat)
		if not Abilities.new().to_dict().has(stat):
			errors.append("Ability %s is missing from serialization." % stat)
	return errors


static func defaults() -> Dictionary:
	return {"abilities": Abilities.new().to_dict(), "tokens": 0, "health": Progression.BASE_HEALTH * Progression.HP_PER_HEART, "max_health": Progression.BASE_HEALTH, "health_unit": Progression.HP_PER_HEART}


static func capture(state: Dictionary) -> Dictionary:
	return {
		"abilities": state["abilities"].duplicate(true),
		"tokens": state["tokens"],
		"health": state["health"],
		"max_health": frame_for(int(state["health"]), int(state.get("max_health", 0))),
		"health_unit": Progression.HP_PER_HEART,
	}


## The frame, in hearts, for `hp` hit points and a wanted length of `hearts`.
static func frame_for(hp: int, hearts: int) -> int:
	return maxi(Progression.BASE_HEALTH, maxi(Progression.hearts_for(hp), hearts))


## The loadout a launch asks for, from a new game's: the first `level - 1` of
## `LAUNCH_POWERS` (level 1 is dev mode alone) and, if `hearts` is 1 or more, that
## many full hearts. Powers go on through `Abilities.apply`, as a pickup would give
## them, so a value is never lowered and `also` effects follow. Pure.
static func launch_loadout(level: int, hearts: int) -> Dictionary:
	var out := defaults()
	var abilities := Abilities.from_dict(out["abilities"])
	for i in mini(maxi(level - 1, 0), LAUNCH_POWERS.size()):
		abilities.apply(Upgrades.get_def(String(LAUNCH_POWERS[i][0])), LAUNCH_POWERS[i][1])
	out["abilities"] = abilities.to_dict()
	if hearts > 0:
		out["health"] = hearts * Progression.HP_PER_HEART
		out["max_health"] = frame_for(int(out["health"]), hearts)
	return out


## What is wrong with `LAUNCH_POWERS`: an id that is no upgrade, or one that only
## the dev tools may give (Imprint), or a power listed twice. Empty when it is right.
static func launch_problems() -> Array[String]:
	var errors: Array[String] = []
	var seen := {}
	for entry in LAUNCH_POWERS:
		var id := String(entry[0])
		if not Upgrades.all().has(id):
			errors.append("Launch power %s is not an upgrade." % id)
		elif Upgrades.get_def(id).dev_only:
			errors.append("Launch power %s is dev-only (legacy), so no launch code may give it." % id)
		if seen.has(id):
			errors.append("Launch power %s is listed twice." % id)
		seen[id] = true
	return errors


## Validate the entire candidate before any live state is changed.
static func validate(loadout: Dictionary) -> String:
	if not loadout.get("abilities") is Dictionary:
		return "The loadout needs abilities."
	var known := controls()
	var values: Dictionary = loadout["abilities"]
	for stat in values:
		if not known.has(stat):
			return "Unknown ability: %s" % stat
	for stat in known:
		if not values.has(stat):
			return "Missing ability: %s" % stat
		var error := check_value(values[stat], known[stat])
		if not error.is_empty():
			return "%s: %s" % [known[stat]["name"], error]
	for key in RESOURCES:
		var error := check_value(loadout.get(key), RESOURCES[key])
		if not error.is_empty():
			return "%s: %s" % [RESOURCES[key]["name"], error]
	return ""


static func check_value(value: Variant, control: Dictionary) -> String:
	match control["type"]:
		"bool":
			return "Choose on or off." if not value is bool else ""
		"int", "float":
			if not (value is int or value is float) or not is_finite(float(value)):
				return "Enter a finite number."
			if control["type"] == "int" and (float(value) != floorf(float(value)) or float(value) > MAX_INTEGER):
				return "Enter a whole number up to %d." % MAX_INTEGER
			if value < control.get("min", 0) or (control.has("max") and value > control["max"]):
				return "Outside the allowed range."
		"effects":
			if not value is Array:
				return "Choose supported effects."
			for effect in value:
				if not effect is String or not control.get("implemented", []).has(effect):
					return "Effect %s is not implemented." % str(effect)
		"unsupported":
			return ""
	return ""


## Overlay only powers/resources, preserving captured room progression.
static func with_loadout(state: Dictionary, loadout: Dictionary) -> Dictionary:
	var out := state.duplicate(true)
	out["abilities"] = loadout["abilities"].duplicate(true)
	for key in RESOURCES:
		out[key] = int(loadout.get(key, 0))
	out["max_health"] = frame_for(out["health"], out["max_health"])
	# These values are current ones: say so, or Progression would convert them
	# again (a fresh test starts from an empty state).
	out["health_base"] = Progression.BASE_HEALTH
	out["health_unit"] = Progression.HP_PER_HEART
	return out


## Old named loadouts pick up new defaults. Removed/unsupported entries are
## reported and dropped into a draft; selecting never applies that draft.
static func reconcile(saved: Dictionary) -> Dictionary:
	var draft := defaults()
	var warnings: Array[String] = []
	var known := controls()
	var abilities = saved.get("abilities", {})
	if not abilities is Dictionary:
		return {"error": "The stored abilities are invalid."}
	for key in abilities:
		# The gun became Tongue Lash. Its values were chosen on purpose, so they carry over.
		if LEGACY_KEYS.has(key):
			draft["abilities"][LEGACY_KEYS[key]] = abilities[key]
			continue
		if not known.has(key):
			warnings.append("Removed ability: %s" % key)
			continue
		var control: Dictionary = known[key]
		if control["type"] == "effects" and abilities[key] is Array:
			var supported: Array[String] = []
			for effect in abilities[key]:
				if control.get("implemented", []).has(effect):
					supported.append(String(effect))
				else:
					warnings.append("Unavailable effect: %s" % str(effect))
			draft["abilities"][key] = supported
		else:
			draft["abilities"][key] = abilities[key]
	for key in RESOURCES:
		if saved.has(key):
			draft[key] = saved[key]
	# Loadouts stored before half hearts counted health in whole hearts.
	var health = draft["health"]
	# Only a valid old value is doubled: 1.5 hearts must stay refused, not become 3.
	if saved.has("health") and not saved.has("health_unit") and check_value(health, RESOURCES["health"]).is_empty():
		draft["health"] = health * Progression.HP_PER_HEART
	# Loadouts stored before the base heart may have no frame at all.
	var frame = draft["max_health"]
	if (draft["health"] is int or draft["health"] is float) and (frame is int or frame is float) \
			and check_value(draft["health"], RESOURCES["health"]).is_empty() and frame >= 0:
		draft["max_health"] = frame_for(int(draft["health"]), int(frame))
	var error := validate(draft)
	return {"error": error, "loadout": draft, "warnings": warnings}
