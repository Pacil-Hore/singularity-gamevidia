extends Control
## Minimal 1-bit title screen (V-06).

@export_file("*.tscn") var first_stage_scene: String = "res://scenes/levels/Stage1.tscn"

@onready var play_button: Button = $CenterBox/Panel/VBox/PlayButton
@onready var quit_button: Button = $CenterBox/Panel/VBox/QuitButton


func _ready() -> void:
	if play_button != null:
		play_button.pressed.connect(_on_play_pressed)
	if quit_button != null:
		quit_button.pressed.connect(_on_quit_pressed)
		if OS.has_feature("web"):
			quit_button.visible = false


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("deploy") or event.is_action_pressed("ui_accept"):
		_on_play_pressed()
		get_viewport().set_input_as_handled()


func _on_play_pressed() -> void:
	if RunState != null:
		RunState.reset_run()
	if not first_stage_scene.is_empty():
		get_tree().change_scene_to_file(first_stage_scene)


func _on_quit_pressed() -> void:
	get_tree().quit()
