extends Node
## Settings and records, saved on the device (user://, IndexedDB on the web).

const PATH := "user://save.cfg"
var _cfg := ConfigFile.new()


func _ready() -> void:
	_cfg.load(PATH)


func get_value(key: String, default_value: Variant) -> Variant:
	return _cfg.get_value("save", key, default_value)


func set_value(key: String, value: Variant) -> void:
	_cfg.set_value("save", key, value)
	_cfg.save(PATH)


var haptics: bool:
	get: return get_value("haptics", true)
	set(v): set_value("haptics", v)

## false: fly on the left, fire on the right. true: the other way round.
var swap_controls: bool:
	get: return get_value("swap_controls", false)
	set(v): set_value("swap_controls", v)

## true: rapid fire. false: one bouncy ball you throw and catch.
var rapid_fire: bool:
	get: return get_value("rapid_fire", true)
	set(v): set_value("rapid_fire", v)

## Enables corn protection and the depleting spirit reserve.
var life_system: bool:
	get: return bool(get_value("life_system", true))
	set(v): set_value("life_system", v)

var sound_on: bool:
	get: return get_value("sound_on", true)
	set(v): set_value("sound_on", v)

var music_on: bool:
	get: return get_value("music_on", true)
	set(v): set_value("music_on", v)

## "es" or "en". Starts from the device or browser language; can be switched in Settings.
var language: String:
	get: return get_value("language", "es" if OS.get_locale_language() == "es" else "en")
	set(v): set_value("language", v)

var best_score: int:
	get: return get_value("best_score", 0)
	set(v): set_value("best_score", v)

var best_day: int:
	get: return get_value("best_day", 0)
	set(v): set_value("best_day", v)

var tutorial_done: bool:
	get: return get_value("tutorial_done", false)
	set(v): set_value("tutorial_done", v)


## A short buzz, if vibration is on (Android phones; most browsers on Android too).
func buzz(ms: int) -> void:
	if haptics and (OS.has_feature("mobile") or OS.has_feature("web_android")):
		Input.vibrate_handheld(ms)
