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
var _volume_db: Dictionary = {}  # StringName -> float
var _last_play_msec: Dictionary = {}  # StringName -> int
var _min_interval_msec: Dictionary = {}  # StringName -> int (per-sound override)
var _voices: Array[AudioStreamPlayer] = []
var _next_voice: int = 0
var _balance: GameBalance
var _battle_slowdown_filter: AudioEffectLowPassFilter
var _battle_slowdown_tween: Tween
var _battle_slowdown_audio_active := false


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
	register_sfx(DRAW_TICK, _make_tick(_balance.draw_tick_hz), _balance.tick_volume_db)
	register_sfx(ERASE_TICK, _make_tick(_balance.erase_tick_hz), _balance.tick_volume_db)
	EventBus.pixel_drawn.connect(func(_cell: Vector2i) -> void: play_sfx(DRAW_TICK))
	EventBus.pixel_erased.connect(func(_cell: Vector2i) -> void: play_sfx(ERASE_TICK))
	var placeholders: PackedStringArray = []
	for def: SfxDef in DataRegistry.sfx.values():
		register_sfx(def.id, _synthesize(def), def.volume_db)
		if def.min_interval_sec > 0.0:
			_min_interval_msec[def.id] = int(def.min_interval_sec * 1000.0)
		if def.placeholder:
			placeholders.append(String(def.id))
	if OS.is_debug_build() and not placeholders.is_empty():
		placeholders.sort()
		print("[Audio] placeholder SFX: ", ", ".join(placeholders))
	_connect_events()
	EventBus.sfx_requested.connect(play_sfx)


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


## Gameplay signals -> SfxDef ids (sounds without a signal use sfx_requested).
func _connect_events() -> void:
	EventBus.army_deployed.connect(func(_id: StringName) -> void: play_sfx(&"deploy"))
	EventBus.army_lassoed.connect(func(_id: StringName) -> void: play_sfx(&"lasso"))
	EventBus.armies_tethered.connect(func(_a: StringName, _b: StringName) -> void: play_sfx(&"tether"))
	EventBus.army_damaged.connect(func(_id: StringName, _amount: int) -> void: play_sfx(&"army_hit"))


## Registers (or replaces) the stream played for an sfx event id.
func register_sfx(event_id: StringName, stream: AudioStream, volume_db: float = 0.0) -> void:
	_streams[event_id] = stream
	_volume_db[event_id] = volume_db


func has_sfx(event_id: StringName) -> bool:
	return _streams.has(event_id)


## Plays a registered sfx on the next free voice. Unknown ids are ignored so
## EventBus.sfx_requested can be emitted before S-02 assets exist. Repeats
## of the same id inside sfx_min_interval_sec are dropped so drag-painting
## stays a crisp tick instead of a buzz.
func play_sfx(event_id: StringName) -> void:
	var stream: AudioStream = _streams.get(event_id)
	if stream == null:
		return
	var now := Time.get_ticks_msec()
	var min_gap := int(_min_interval_msec.get(event_id, int(_balance.sfx_min_interval_sec * 1000.0)))
	if now - int(_last_play_msec.get(event_id, -min_gap)) < min_gap:
		return
	_last_play_msec[event_id] = now
	var player := _pick_voice()
	player.stream = stream
	var jitter := _balance.sfx_pitch_jitter
	player.pitch_scale = 1.0 + randf_range(-jitter, jitter)
	player.volume_db = float(_volume_db.get(event_id, 0.0))
	player.play()


func _pick_voice() -> AudioStreamPlayer:
	for i in _voices.size():
		var idx := (_next_voice + i) % _voices.size()
		if not _voices[idx].playing:
			_next_voice = (idx + 1) % _voices.size()
			return _voices[idx]
	# All busy: steal the oldest (round-robin).
	var stolen := _voices[_next_voice]
	_next_voice = (_next_voice + 1) % _voices.size()
	return stolen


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
