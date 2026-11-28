extends CanvasLayer
## Minimal HUD displaying the active player mode.
##
## What to edit in the Inspector (TestLevel.tscn -> HUD / ModeLabel):
## - HUD -> label_prefix, mode_names: Text shown for Walk / Draw / Erase.
## - ModeLabel -> Position, Theme Overrides (Font, Font Size, Colors), or Label Settings.

@export var label_prefix: String = "Mode: "
@export var mode_names: PackedStringArray = ["Walk", "Draw", "Erase"]

@onready var mode_label: Label = $ModeLabel


func set_mode(mode_index: int) -> void:
	if mode_index >= 0 and mode_index < mode_names.size():
		mode_label.text = label_prefix + mode_names[mode_index]
