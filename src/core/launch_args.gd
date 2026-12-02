class_name LaunchArgs
extends RefCounted

## Launch options: `--name=value` or `--name` on the command line, or
## `?name=value` on the web page's address.


## The most hearts `hp=` may start a test with. A number past it is lowered to it.
const MAX_HEARTS := 20


## The value of option `name`, "1" for a bare `--name`, or empty if it was not
## given.
static func value(name: String) -> String:
	for arg in OS.get_cmdline_user_args():
		if arg == "--" + name:
			return "1"
		if arg.begins_with("--%s=" % name):
			return arg.substr(name.length() + 3)
	if OS.has_feature("web"):
		var found = JavaScriptBridge.eval("new URLSearchParams(window.location.search).get('%s')" % name)
		if found != null:
			return String(found)
	return ""


## What a `dev` code means: 0 for none (or anything that is not only `1`s), else
## how many `1`s it has. `dev=1` is dev mode, and each further `1` gives the next
## power on `DevCatalog.LAUNCH_POWERS`: `dev=11` double jump, `dev=111` and Tongue
## Lash, `dev=1111` and Tongue Climb. Pure, so a test can try codes.
static func dev_level_of(text: String) -> int:
	if text.is_empty():
		return 0
	for letter in text:
		if letter != "1":
			return 0
	return text.length()


## The dev code of this launch (`--dev`, `--dev=111`, `?dev=1111`), or 0.
static func dev_level() -> int:
	return dev_level_of(value("dev"))


## What an `hp` value means: the hearts to start with, 1 to `MAX_HEARTS`, or 0 for
## none given or not a whole number of 1 or more. Pure.
static func hearts_of(text: String) -> int:
	if not text.is_valid_int():
		return 0
	return clampi(text.to_int(), 0, MAX_HEARTS)


## The hearts this launch asks for (`--hp=3`, `?hp=3`), or 0.
static func hearts() -> int:
	return hearts_of(value("hp"))
