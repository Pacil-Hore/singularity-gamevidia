extends Control
## Minimal 1-bit title screen (V-06).

@export_file("*.tscn") var intro_scene: String = "res://scenes/narrative/IntroSequence.tscn"
@export_file("*.tscn") var first_stage_scene: String = "res://scenes/levels/Stage1.tscn"
@export_file("*.tscn") var first_tutorial_scene: String = "res://scenes/levels/Tutorial1.tscn"
@export_file("*.tscn") var second_tutorial_scene: String = "res://scenes/levels/Tutorial2.tscn"
@export_file("*.tscn") var third_tutorial_scene: String = "res://scenes/levels/Tutorial3.tscn"

@onready var play_button: Button = $CenterBox/Panel/VBox/PlayButton
@onready var tutorial_button: Button = $CenterBox/Panel/VBox/TutorialButton
@onready var quit_button: Button = $CenterBox/Panel/VBox/QuitButton
@onready var tutorial_panel: PanelContainer = $CenterBox/TutorialPanel
@onready var tutorial_stage_button: Button = $CenterBox/TutorialPanel/VBox/TutorialStageButton
@onready var tutorial_tactics_button: Button = $CenterBox/TutorialPanel/VBox/TutorialTacticsButton
@onready var tutorial_medic_button: Button = $CenterBox/TutorialPanel/VBox/TutorialMedicButton
@onready var tutorial_back_button: Button = $CenterBox/TutorialPanel/VBox/BackButton

var _tutorial_list_open: bool = false


func _ready() -> void:
	if play_button != null:
		play_button.pressed.connect(_on_play_pressed)
	if tutorial_button != null:
		tutorial_button.pressed.connect(_open_tutorial_list)
	if tutorial_stage_button != null:
		tutorial_stage_button.pressed.connect(_on_tutorial_stage_pressed)
	if tutorial_tactics_button != null:
		tutorial_tactics_button.pressed.connect(_on_tutorial_tactics_pressed)
	if tutorial_medic_button != null:
		tutorial_medic_button.pressed.connect(_on_tutorial_medic_pressed)
	if tutorial_back_button != null:
		tutorial_back_button.pressed.connect(_close_tutorial_list)
	if tutorial_panel != null:
		tutorial_panel.visible = false
	if RunState != null and RunState.open_tutorial_list_on_title:
		RunState.open_tutorial_list_on_title = false
		_open_tutorial_list()
	if quit_button != null:
		quit_button.pressed.connect(_on_quit_pressed)
		if OS.has_feature("web"):
			quit_button.visible = false


func _unhandled_input(event: InputEvent) -> void:
	if _tutorial_list_open and event.is_action_pressed("ui_cancel"):
		_close_tutorial_list()
		get_viewport().set_input_as_handled()
		return
	if _tutorial_list_open:
		return
	if event.is_action_pressed("deploy") or event.is_action_pressed("ui_accept"):
		_on_play_pressed()
		get_viewport().set_input_as_handled()


func _on_play_pressed() -> void:
	if RunState != null:
		RunState.reset_run()
		if not RunState.intro_seen and not intro_scene.is_empty():
			get_tree().change_scene_to_file(intro_scene)
			return
	if not first_stage_scene.is_empty():
		get_tree().change_scene_to_file(first_stage_scene)


func _open_tutorial_list() -> void:
	_tutorial_list_open = true
	$CenterBox/Panel.visible = false
	tutorial_panel.visible = true
	tutorial_stage_button.grab_focus()


func _close_tutorial_list() -> void:
	_tutorial_list_open = false
	tutorial_panel.visible = false
	$CenterBox/Panel.visible = true
	tutorial_button.grab_focus()


func _on_tutorial_stage_pressed() -> void:
	if RunState != null:
		RunState.reset_run()
	if not first_tutorial_scene.is_empty():
		get_tree().change_scene_to_file(first_tutorial_scene)


func _on_tutorial_tactics_pressed() -> void:
	if RunState != null:
		RunState.reset_run()
	if not second_tutorial_scene.is_empty():
		get_tree().change_scene_to_file(second_tutorial_scene)


func _on_tutorial_medic_pressed() -> void:
	if RunState != null:
		RunState.reset_run()
	if not third_tutorial_scene.is_empty():
		get_tree().change_scene_to_file(third_tutorial_scene)


func _on_quit_pressed() -> void:
	get_tree().quit()
