extends RefCounted
class_name JumpSettingsStore
## Persistent player settings.  Only settings live here; scores remain per-run.

const DEFAULT_PATH: String = "user://jump_settings.cfg"
const DEFAULT_MUSIC_VOLUME: float = 0.55
const DEFAULT_SFX_VOLUME: float = 0.80

var storage_path: String = DEFAULT_PATH
var music_volume: float = DEFAULT_MUSIC_VOLUME
var sfx_volume: float = DEFAULT_SFX_VOLUME
var muted: bool = false
var display_mode: String = "windowed"


func _init(p_path: String = DEFAULT_PATH) -> void:
	storage_path = p_path
	load_settings()


func load_settings() -> void:
	music_volume = DEFAULT_MUSIC_VOLUME
	sfx_volume = DEFAULT_SFX_VOLUME
	muted = false
	display_mode = "windowed"
	var config := ConfigFile.new()
	if config.load(storage_path) != OK:
		return
	music_volume = clampf(float(config.get_value("audio", "music_volume", DEFAULT_MUSIC_VOLUME)), 0.0, 1.0)
	sfx_volume = clampf(float(config.get_value("audio", "sfx_volume", DEFAULT_SFX_VOLUME)), 0.0, 1.0)
	muted = bool(config.get_value("audio", "muted", false))
	display_mode = str(config.get_value("display", "mode", "windowed"))
	if not display_mode in ["windowed", "fullscreen", "borderless"]:
		if bool(config.get_value("display", "fullscreen", false)):
			display_mode = "fullscreen"
		else:
			display_mode = "windowed"


func save_settings() -> bool:
	var config := ConfigFile.new()
	config.set_value("audio", "music_volume", clampf(music_volume, 0.0, 1.0))
	config.set_value("audio", "sfx_volume", clampf(sfx_volume, 0.0, 1.0))
	config.set_value("audio", "muted", muted)
	config.set_value("display", "mode", display_mode)
	return config.save(storage_path) == OK


func set_value(key: String, value: Variant) -> bool:
	match key:
		"music_volume":
			music_volume = clampf(float(value), 0.0, 1.0)
		"sfx_volume":
			sfx_volume = clampf(float(value), 0.0, 1.0)
		"muted":
			muted = bool(value)
		"display_mode":
			display_mode = str(value)
			if not display_mode in ["windowed", "fullscreen", "borderless"]:
				return false
		_:
			return false
	return true
