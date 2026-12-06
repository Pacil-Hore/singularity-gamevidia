class_name SfxDef
extends Resource
## Data definition for one sound effect (S-02).
## Uses `streams` (round-robin) or `stream` when assigned; otherwise
## AudioManager falls back to synthesizing the procedural waveform fields.

enum Waveform { SINE, TRIANGLE, SQUARE, NOISE }

## Event id played through AudioManager.play_sfx / EventBus.sfx_requested.
@export var id: StringName = &""
@export var stream: AudioStream
@export var streams: Array[AudioStream] = []
@export var follow_up_stream: AudioStream
@export_range(0.0, 2.0, 0.01) var follow_up_delay_sec: float = 0.0
@export_range(-40.0, 6.0, 0.5) var follow_up_volume_db: float = -8.0
@export_range(-1.0, 0.5, 0.01) var pitch_jitter: float = -1.0
@export_range(0.25, 2.0, 0.01) var pitch_scale: float = 1.0
@export_range(1, 8, 1) var repeat_count: int = 1
@export_range(0.0, 0.5, 0.005) var repeat_interval_sec: float = 0.0

@export var waveform: Waveform = Waveform.SINE
## Start pitch of each note, played in order.
@export var notes_hz: PackedFloat32Array = PackedFloat32Array([880.0])
@export_range(0.005, 1.0, 0.005) var note_length_sec: float = 0.06
## End pitch / start pitch within each note (1 = flat, 2 = octave up, 0.5 = octave down).
@export_range(0.1, 4.0, 0.01) var pitch_sweep: float = 1.0
@export_range(0.0, 200.0, 1.0) var decay_per_sec: float = 30.0
## Noise mixed into the first 15% of each note (0 = none).
@export_range(0.0, 1.0, 0.05) var attack_noise: float = 0.0
@export_range(-40.0, 6.0, 0.5) var volume_db: float = -10.0
## Repeats of this sound inside this window are dropped (0 = use GameBalance.sfx_min_interval_sec).
@export_range(0.0, 1.0, 0.01) var min_interval_sec: float = 0.0
## True while this is a stand-in sound. Debug builds list every placeholder
## at startup; untick once the sound is final.
@export var placeholder: bool = true
