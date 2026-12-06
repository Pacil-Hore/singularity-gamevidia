extends Node
## S-01: EventBus-driven audio manager (autoload "AudioManager").
##
## Listens to EventBus and plays sounds; gameplay code never touches audio
## nodes directly. Owns the "SFX" and "Music" buses and a small pool of
## voices. The draw/erase ticks are synthesized in code at startup (no
## audio files), tuned by the "Audio" group in GameBalance.
## S-02: every SfxDef in res://data/sfx is synthesized the same way and
## played on the gameplay events wired in _connect_events(); code that has
## no EventBus signal emits EventBus.sfx_requested(<SfxDef.id>).

const SFX_BUS := &"SFX"
const MUSIC_BUS := &"Music"
const DRAW_TICK := &"draw_tick"
const ERASE_TICK := &"erase_tick"
const MIX_RATE := 22050

var _streams: Dictionary = {}  # StringName -> AudioStream
var _stream_lists: Dictionary = {}  # StringName -> Array[AudioStream]
var _stream_indices: Dictionary = {}  # StringName -> int
var _follow_ups: Dictionary = {}  # StringName -> Dictionary
var _pitch_jitters: Dictionary = {}  # StringName -> float
var _pitch_scales: Dictionary = {}  # StringName -> float
var _repeats: Dictionary = {}  # StringName -> Dictionary
var _volume_db: Dictionary = {}  # StringName -> float
var _last_play_msec: Dictionary = {}  # StringName -> int
var _min_interval_msec: Dictionary = {}  # StringName -> int (per-sound override)
var _voices: Array[AudioStreamPlayer] = []
var _next_voice: int = 0
var _balance: GameBalance
var _battle_slowdown_filter: AudioEffectLowPassFilter
var _battle_slowdown_tween: Tween
var _battle_slowdown_audio_active := false
var _persistent_music_player: AudioStreamPlayer
var _persistent_music_tween: Tween
var _persistent_music_path := ""


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_balance = DataRegistry.balance if DataRegistry.balance != null else GameBalance.new()
	_ensure_bus(SFX_BUS, _balance.sfx_bus_volume_db)
	_ensure_bus(MUSIC_BUS, _balance.music_bus_volume_db)
	_setup_battle_slowdown_filter()
	for i in maxi(1, _balance.sfx_voice_count):
		var p := AudioStreamPlayer.new()
		p.bus = SFX_BUS
		add_child(p)
		_voices.append(p)
	EventBus.pixel_drawn.connect(func(_cell: Vector2i) -> void: play_sfx(DRAW_TICK))
	EventBus.pixel_erased.connect(func(_cell: Vector2i) -> void: play_sfx(ERASE_TICK))
	var placeholders: PackedStringArray = []
	for def: SfxDef in DataRegistry.sfx.values():
		_register_def(def)
		if def.min_interval_sec > 0.0:
			_min_interval_msec[def.id] = int(def.min_interval_sec * 1000.0)
		if def.placeholder:
			placeholders.append(String(def.id))
	if not has_sfx(DRAW_TICK):
		register_sfx(DRAW_TICK, _make_tick(_balance.draw_tick_hz), _balance.tick_volume_db)
	if not has_sfx(ERASE_TICK):
		register_sfx(ERASE_TICK, _make_tick(_balance.erase_tick_hz), _balance.tick_volume_db)
	if OS.is_debug_build() and not placeholders.is_empty():
		placeholders.sort()
		print("[Audio] placeholder SFX: ", ", ".join(placeholders))
	_connect_events()
	EventBus.sfx_requested.connect(play_sfx)
	EventBus.sfx_requested_unthrottled.connect(play_sfx_unthrottled)
	SettingsStore.load_and_apply(_balance.music_bus_volume_db, _balance.sfx_bus_volume_db)


func _setup_battle_slowdown_filter() -> void:
	var music_bus_index := AudioServer.get_bus_index(MUSIC_BUS)
	if music_bus_index < 0:
		return
	for effect_index in AudioServer.get_bus_effect_count(music_bus_index):
		var existing := AudioServer.get_bus_effect(music_bus_index, effect_index) as AudioEffectLowPassFilter
		if existing != null:
			_battle_slowdown_filter = existing
			break
	if _battle_slowdown_filter == null:
		_battle_slowdown_filter = AudioEffectLowPassFilter.new()
		AudioServer.add_bus_effect(music_bus_index, _battle_slowdown_filter, 0)
	_battle_slowdown_filter.cutoff_hz = 20000.0
	_battle_slowdown_filter.resonance = 0.7


func set_battle_slowdown_audio(active: bool) -> void:
	if _battle_slowdown_filter == null or active == _battle_slowdown_audio_active:
		return
	_battle_slowdown_audio_active = active
	if _battle_slowdown_tween != null and _battle_slowdown_tween.is_valid():
		_battle_slowdown_tween.kill()
	_battle_slowdown_tween = create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	var cutoff := 2600.0 if active else 20000.0
	_battle_slowdown_tween.tween_property(_battle_slowdown_filter, "cutoff_hz", cutoff, 0.22)
	_battle_slowdown_tween.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)


func play_persistent_music(stream_path: String, should_loop: bool = true) -> void:
	if stream_path.is_empty():
		return
	if (
		stream_path == _persistent_music_path
		and _persistent_music_player != null
		and _persistent_music_player.playing
	):
		return
	var stream := load(stream_path) as AudioStreamOggVorbis
	if stream == null:
		push_warning("Persistent music could not be loaded: %s" % stream_path)
		return
	if _persistent_music_player == null:
		_persistent_music_player = AudioStreamPlayer.new()
		_persistent_music_player.name = "PersistentMusic"
		_persistent_music_player.bus = MUSIC_BUS
		_persistent_music_player.process_mode = Node.PROCESS_MODE_ALWAYS
		add_child(_persistent_music_player)
	if _persistent_music_tween != null and _persistent_music_tween.is_valid():
		_persistent_music_tween.kill()
	stream.loop = should_loop
	_persistent_music_player.stream = stream
	_persistent_music_player.volume_db = -32.0
	_persistent_music_player.play()
	_persistent_music_path = stream_path
	_persistent_music_tween = create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_persistent_music_tween.tween_property(_persistent_music_player, "volume_db", 0.0, 0.55)


func stop_persistent_music() -> void:
	if _persistent_music_player == null or not _persistent_music_player.playing:
		_persistent_music_path = ""
		return
	if _persistent_music_tween != null and _persistent_music_tween.is_valid():
		_persistent_music_tween.kill()
	_persistent_music_path = ""
	_persistent_music_tween = create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_persistent_music_tween.tween_property(_persistent_music_player, "volume_db", -32.0, 0.4)
	_persistent_music_tween.tween_callback(_persistent_music_player.stop)


func _register_def(def: SfxDef) -> void:
	var valid_list: Array[AudioStream] = []
	for s: AudioStream in def.streams:
		if s != null:
			valid_list.append(s)
	if not valid_list.is_empty():
		_stream_lists[def.id] = valid_list
		_stream_indices[def.id] = 0
		register_sfx(def.id, valid_list[0], def.volume_db)
	elif def.stream != null:
		register_sfx(def.id, def.stream, def.volume_db)
	else:
		register_sfx(def.id, _synthesize(def), def.volume_db)

	if def.follow_up_stream != null:
		_follow_ups[def.id] = {
			"stream": def.follow_up_stream,
			"delay": maxf(0.0, def.follow_up_delay_sec),
			"volume_db": def.follow_up_volume_db,
		}
	if def.pitch_jitter >= 0.0:
		_pitch_jitters[def.id] = def.pitch_jitter
	if not is_equal_approx(def.pitch_scale, 1.0):
		_pitch_scales[def.id] = maxf(0.1, def.pitch_scale)
	if def.repeat_count > 1:
		_repeats[def.id] = {
			"count": def.repeat_count,
			"interval": maxf(0.01, def.repeat_interval_sec),
		}


## Gameplay signals -> SfxDef ids (sounds without a signal use sfx_requested).
func _connect_events() -> void:
	EventBus.wave_started.connect(func(_wave_index: int) -> void: play_sfx(&"wave_start"))
	EventBus.wave_cleared.connect(func(_wave_index: int) -> void: play_sfx(&"wave_cleared"))
	EventBus.army_deployed.connect(func(_id: StringName) -> void: play_sfx(&"deploy"))
	EventBus.army_recalled.connect(func(_id: StringName) -> void: play_sfx(&"army_recall"))
	EventBus.army_recycled.connect(func(_id: StringName, _refund: int) -> void: play_sfx(&"army_recycle"))
	EventBus.army_lassoed.connect(func(_id: StringName) -> void: play_sfx(&"lasso"))
	EventBus.army_released.connect(func(_id: StringName) -> void: play_sfx(&"lasso_release"))
	EventBus.armies_tethered.connect(func(_a: StringName, _b: StringName) -> void: play_sfx(&"tether"))
	EventBus.armies_untethered.connect(func(_a: StringName, _b: StringName) -> void: play_sfx(&"tether_unlink"))
	EventBus.army_damaged.connect(func(_id: StringName, _amount: int) -> void: play_sfx(&"army_hit"))


## Registers (or replaces) the stream played for an sfx event id.
func register_sfx(event_id: StringName, stream: AudioStream, volume_db: float = 0.0) -> void:
	_streams[event_id] = stream
	_volume_db[event_id] = volume_db


func has_sfx(event_id: StringName) -> bool:
	return _streams.has(event_id) or _stream_lists.has(event_id)


## Plays a registered sfx on the next free voice. Unknown ids are ignored so
## EventBus.sfx_requested can be emitted before S-02 assets exist. Repeats
## of the same id inside sfx_min_interval_sec are dropped so drag-painting
## stays a crisp tick instead of a buzz.
func play_sfx(event_id: StringName) -> void:
	_play_sfx(event_id, false)


func play_sfx_unthrottled(event_id: StringName) -> void:
	_play_sfx(event_id, true)


func _play_sfx(event_id: StringName, bypass_min_interval: bool) -> void:
	if not has_sfx(event_id):
		return
	var now := Time.get_ticks_msec()
	var min_gap := int(_min_interval_msec.get(event_id, int(_balance.sfx_min_interval_sec * 1000.0)))
	if not bypass_min_interval and now - int(_last_play_msec.get(event_id, -min_gap)) < min_gap:
		return
	var stream: AudioStream = null
	if _stream_lists.has(event_id):
		var list: Array = _stream_lists[event_id]
		if not list.is_empty():
			var idx: int = int(_stream_indices.get(event_id, 0)) % list.size()
			stream = list[idx] as AudioStream
			_stream_indices[event_id] = (idx + 1) % list.size()
	else:
		stream = _streams.get(event_id) as AudioStream
	if stream == null:
		return
	_last_play_msec[event_id] = now

	var jitter := float(_pitch_jitters.get(event_id, _balance.sfx_pitch_jitter))
	var base_pitch := float(_pitch_scales.get(event_id, 1.0))
	var vol_db := float(_volume_db.get(event_id, 0.0))
	_play_stream_direct(stream, vol_db, jitter, base_pitch)

	if _repeats.has(event_id) and get_tree() != null:
		var rep: Dictionary = _repeats[event_id]
		var rep_count: int = int(rep.get("count", 1))
		var rep_interval: float = float(rep.get("interval", 0.06))
		for idx in range(1, rep_count):
			var delay: float = rep_interval * float(idx)
			get_tree().create_timer(delay).timeout.connect(func() -> void:
				if is_instance_valid(self):
					_play_stream_direct(stream, vol_db, jitter, base_pitch)
			)

	if _follow_ups.has(event_id):
		var fu: Dictionary = _follow_ups[event_id]
		var fu_stream := fu.get("stream") as AudioStream
		var fu_delay := float(fu.get("delay", 0.0))
		var fu_vol := float(fu.get("volume_db", vol_db))
		if fu_stream != null:
			if fu_delay <= 0.005 or get_tree() == null:
				_play_stream_direct(fu_stream, fu_vol, jitter)
			else:
				get_tree().create_timer(fu_delay).timeout.connect(func() -> void:
					if is_instance_valid(self):
						_play_stream_direct(fu_stream, fu_vol, jitter)
				)


func _play_stream_direct(stream: AudioStream, volume_db: float, jitter: float, base_pitch: float = 1.0) -> void:
	var player := _pick_voice()
	player.stream = stream
	var jitter_mult := 1.0 + randf_range(-jitter, jitter) if jitter > 0.0 else 1.0
	player.pitch_scale = base_pitch * jitter_mult
	player.volume_db = volume_db
	player.play()


func _pick_voice() -> AudioStreamPlayer:
	for i in _voices.size():
		var idx := (_next_voice + i) % _voices.size()
		if not _voices[idx].playing:
			_next_voice = (idx + 1) % _voices.size()
			return _voices[idx]
	# All busy (including silent tails): steal the voice furthest into playback.
	var best_idx := _next_voice
	var best_pos := -1.0
	for i in _voices.size():
		var pos := _voices[i].get_playback_position()
		if pos > best_pos:
			best_pos = pos
			best_idx = i
	_next_voice = (best_idx + 1) % _voices.size()
	return _voices[best_idx]


func _ensure_bus(bus_name: StringName, volume_db: float) -> void:
	var idx := AudioServer.get_bus_index(bus_name)
	if idx == -1:
		AudioServer.add_bus()
		idx = AudioServer.bus_count - 1
		AudioServer.set_bus_name(idx, bus_name)
		AudioServer.set_bus_send(idx, &"Master")
	AudioServer.set_bus_volume_db(idx, volume_db)


## Synthesizes a short percussive tick: a sine at `freq_hz` with a fast
## exponential decay plus a little noise on the attack for a pen-click edge.
func _make_tick(freq_hz: float) -> AudioStreamWAV:
	var length := maxf(0.005, _balance.tick_length_sec)
	var frames := int(MIX_RATE * length)
	var data := PackedByteArray()
	data.resize(frames * 2)
	var decay := _balance.tick_decay_per_sec
	var noise_frames := int(frames * 0.15)
	for i in frames:
		var t := float(i) / MIX_RATE
		var env := exp(-decay * t)
		var s := sin(TAU * freq_hz * t) * env
		if i < noise_frames:
			s += randf_range(-0.35, 0.35) * (1.0 - float(i) / noise_frames)
		data.encode_s16(i * 2, int(clampf(s, -1.0, 1.0) * 32767.0 * 0.8))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = MIX_RATE
	wav.stereo = false
	wav.data = data
	return wav


## Renders an SfxDef: its notes back to back, each sweeping from its pitch
## to pitch * pitch_sweep with an exponential decay, a 2 ms fade-in to avoid
## clicks, and optional attack noise.
func _synthesize(def: SfxDef) -> AudioStreamWAV:
	var note_frames := maxi(1, int(MIX_RATE * maxf(0.005, def.note_length_sec)))
	var notes := def.notes_hz if not def.notes_hz.is_empty() else PackedFloat32Array([440.0])
	var data := PackedByteArray()
	data.resize(note_frames * notes.size() * 2)
	var fade_in := maxi(1, int(MIX_RATE * 0.002))
	var noise_frames := int(note_frames * 0.15)
	var frame := 0
	for f0 in notes:
		var phase := 0.0
		for i in note_frames:
			var t := float(i) / MIX_RATE
			var progress := float(i) / note_frames
			var freq := f0 * pow(def.pitch_sweep, progress)
			phase = fmod(phase + freq / MIX_RATE, 1.0)
			var s := _wave(def.waveform, phase)
			if i < noise_frames and def.attack_noise > 0.0:
				s += randf_range(-1.0, 1.0) * def.attack_noise * (1.0 - float(i) / noise_frames)
			var env := exp(-def.decay_per_sec * t) * minf(1.0, float(i) / fade_in)
			data.encode_s16(frame * 2, int(clampf(s * env, -1.0, 1.0) * 32767.0 * 0.7))
			frame += 1
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = MIX_RATE
	wav.stereo = false
	wav.data = data
	return wav


func _wave(kind: SfxDef.Waveform, phase: float) -> float:
	match kind:
		SfxDef.Waveform.TRIANGLE:
			return 1.0 - 4.0 * absf(phase - 0.5)
		SfxDef.Waveform.SQUARE:
			return 0.5 if phase < 0.5 else -0.5
		SfxDef.Waveform.NOISE:
			return randf_range(-1.0, 1.0)
	return sin(TAU * phase)
