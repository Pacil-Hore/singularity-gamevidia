extends Node
## Central event bus (N-01) decoupling drawing, pattern detection, economy,
## army manipulation, battle waves, audio, and UI notifications.

const MAX_EVENT_LOG := 64

# --- Drawing & Pattern Signals (pure spatial/pattern events; no enemy/buff coupling) ---
signal petak_cells_changed(petak_id: StringName, cells: Array[Vector2i])
signal pattern_found(army_id: StringName, pattern_id: StringName)
@warning_ignore("unused_signal")
signal pattern_near_miss(army_id: StringName, pattern_id: StringName, missing_cells: Array[Vector2i])
## One pixel painted / erased by the player (army petak or battle rune). Feeds the S-01 ticks.
@warning_ignore("unused_signal")
signal pixel_drawn(world_cell: Vector2i)
@warning_ignore("unused_signal")
signal pixel_erased(world_cell: Vector2i)

# --- Army Lifecycle Signals ---
signal army_deployed(army_id: StringName)
@warning_ignore("unused_signal")
signal army_recalled(army_id: StringName)
signal army_recycled(army_id: StringName, ink_refunded: int)
@warning_ignore("unused_signal")
signal army_damaged(army_id: StringName, amount: int)
@warning_ignore("unused_signal")
signal army_destroyed(army_id: StringName)

# --- Economy Signals ---
signal ink_changed(new_amount: int, delta: int)

# --- Manipulation Signals ---
@warning_ignore("unused_signal")
signal army_lassoed(army_id: StringName)
@warning_ignore("unused_signal")
signal army_released(army_id: StringName)
@warning_ignore("unused_signal")
signal armies_tethered(army_a: StringName, army_b: StringName)
@warning_ignore("unused_signal")
signal armies_untethered(army_a: StringName, army_b: StringName)

# --- Battle & Stage Signals ---
signal battle_phase_changed(phase: StringName)
@warning_ignore("unused_signal")
signal wave_started(wave_index: int)
@warning_ignore("unused_signal")
signal wave_cleared(wave_index: int)
@warning_ignore("unused_signal")
signal stage_completed(stage_id: StringName)
@warning_ignore("unused_signal")
signal stage_failed(stage_id: StringName)

# --- Narrative / UI / Audio Hooks ---
@warning_ignore("unused_signal")
signal dialogue_requested(speaker: String, lines: PackedStringArray, on_finished: Callable)
@warning_ignore("unused_signal")
signal status_toast_requested(world_pos: Vector2, text: String)
@warning_ignore("unused_signal")
signal sfx_requested(event_id: StringName)
signal sfx_requested_unthrottled(event_id: StringName)

var log_to_console: bool = false
var recent_events: Array[String] = []


func _ready() -> void:
	petak_cells_changed.connect(func(petak_id: StringName, cells: Array[Vector2i]) -> void:
		log_event(&"petak_cells_changed", "%s (%d)" % [petak_id, cells.size()])
	)
	pattern_found.connect(func(army_id: StringName, pattern_id: StringName) -> void:
		log_event(&"pattern_found", "%s -> %s" % [army_id, pattern_id])
	)
	army_deployed.connect(func(army_id: StringName) -> void:
		log_event(&"army_deployed", army_id)
	)
	army_recycled.connect(func(army_id: StringName, ink_refunded: int) -> void:
		log_event(&"army_recycled", "%s (+%d)" % [army_id, ink_refunded])
	)
	ink_changed.connect(func(new_amount: int, delta: int) -> void:
		log_event(&"ink_changed", "%d (%+d)" % [new_amount, delta])
	)
	battle_phase_changed.connect(func(phase: StringName) -> void:
		log_event(&"battle_phase_changed", phase)
	)


## Records an event entry for debugging and optional console output.
func log_event(event_name: StringName, payload: Variant = null) -> void:
	var entry := "[EventBus] %s" % String(event_name)
	if payload != null:
		entry += ": %s" % str(payload)
	recent_events.append(entry)
	if recent_events.size() > MAX_EVENT_LOG:
		recent_events.pop_front()
	if log_to_console:
		print(entry)
