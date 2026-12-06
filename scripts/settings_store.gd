class_name SettingsStore
extends Object
## Persistent audio & display settings stored in user://settings.cfg.

const SETTINGS_PATH := "user://settings.cfg"

static var master_volume: float = 1.0
static var music_volume: float = 1.0
static var sfx_volume: float = 1.0
static var fullscreen: bool = false
static var screen_shake: bool = true

static var _loaded: bool = false
static var _base_music_db: float = -10.0
static var _base_sfx_db: float = -6.0


static func load_and_apply(base_music_db: float = -10.0, base_sfx_db: float = -6.0, force: bool = false) -> void:
	_base_music_db = base_music_db
	_base_sfx_db = base_sfx_db
	if not _loaded or force:
		_loaded = true
		var cfg := ConfigFile.new()
		if cfg.load(SETTINGS_PATH) == OK:
			master_volume = clampf(float(cfg.get_value("audio", "master", 1.0)), 0.0, 1.0)
			music_volume = clampf(float(cfg.get_value("audio", "music", 1.0)), 0.0, 1.0)
			sfx_volume = clampf(float(cfg.get_value("audio", "sfx", 1.0)), 0.0, 1.0)
			fullscreen = bool(cfg.get_value("display", "fullscreen", false))
			screen_shake = bool(cfg.get_value("display", "screen_shake", true))
	apply_audio()
	apply_display()


static func apply_audio() -> void:
	var master_idx := AudioServer.get_bus_index(&"Master")
	if master_idx >= 0:
		var muted := master_volume <= 0.001
		AudioServer.set_bus_mute(master_idx, muted)
		if not muted:
			AudioServer.set_bus_volume_db(master_idx, linear_to_db(master_volume))

	var music_idx := AudioServer.get_bus_index(&"Music")
	if music_idx >= 0:
		var muted := music_volume <= 0.001
		AudioServer.set_bus_mute(music_idx, muted)
		if not muted:
			AudioServer.set_bus_volume_db(music_idx, _base_music_db + linear_to_db(music_volume))

	var sfx_idx := AudioServer.get_bus_index(&"SFX")
	if sfx_idx >= 0:
		var muted := sfx_volume <= 0.001
		AudioServer.set_bus_mute(sfx_idx, muted)
		if not muted:
			AudioServer.set_bus_volume_db(sfx_idx, _base_sfx_db + linear_to_db(sfx_volume))


static func apply_display() -> void:
	if OS.has_feature("web") or DisplayServer.get_name() == "headless":
		return
	var target_mode := DisplayServer.WINDOW_MODE_FULLSCREEN if fullscreen else DisplayServer.WINDOW_MODE_WINDOWED
	if DisplayServer.window_get_mode() != target_mode:
		DisplayServer.window_set_mode(target_mode)


static func save() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("audio", "master", master_volume)
	cfg.set_value("audio", "music", music_volume)
	cfg.set_value("audio", "sfx", sfx_volume)
	cfg.set_value("display", "fullscreen", fullscreen)
	cfg.set_value("display", "screen_shake", screen_shake)
	cfg.save(SETTINGS_PATH)


static func reset_defaults() -> void:
	master_volume = 1.0
	music_volume = 1.0
	sfx_volume = 1.0
	fullscreen = false
	screen_shake = true
	apply_audio()
	apply_display()
	save()
