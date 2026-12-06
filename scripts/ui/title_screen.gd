extends Control
## Living 1-bit architectural title screen with drifting pixel creatures and Singularity core emblem (V-06).

@export_file("*.tscn") var intro_scene: String = "res://scenes/narrative/IntroSequence.tscn"
@export_file("*.tscn") var first_stage_scene: String = "res://scenes/levels/Stage1.tscn"
@export_file("*.tscn") var first_tutorial_scene: String = "res://scenes/levels/Tutorial1.tscn"
@export_file("*.tscn") var second_tutorial_scene: String = "res://scenes/levels/Tutorial2.tscn"
@export_file("*.tscn") var third_tutorial_scene: String = "res://scenes/levels/Tutorial3.tscn"
## L-08: the Tutorial button opens this single step-by-step tutorial. The old
## Tutorial 1-3 list stays in the scene, hidden, until it is removed.
@export_file("*.tscn") var basics_tutorial_scene: String = "res://scenes/levels/TutorialBasics.tscn"

@onready var backdrop_canvas: Control = get_node_or_null("BackdropCanvas") as Control
@onready var emblem_slot: Control = get_node_or_null("CenterBox/Panel/VBox/EmblemSlot") as Control
@onready var title_label: Label = get_node_or_null("CenterBox/Panel/VBox/TitleLabel") as Label
@onready var subtitle_label: Label = get_node_or_null("CenterBox/Panel/VBox/SubtitleLabel") as Label
@onready var play_button: Button = $CenterBox/Panel/VBox/PlayButton
@onready var tutorial_button: Button = $CenterBox/Panel/VBox/TutorialButton
@onready var quit_button: Button = $CenterBox/Panel/VBox/QuitButton
@onready var tutorial_panel: PanelContainer = $CenterBox/TutorialPanel
@onready var tutorial_stage_button: Button = $CenterBox/TutorialPanel/VBox/TutorialStageButton
@onready var tutorial_tactics_button: Button = $CenterBox/TutorialPanel/VBox/TutorialTacticsButton
@onready var tutorial_medic_button: Button = $CenterBox/TutorialPanel/VBox/TutorialMedicButton
@onready var tutorial_back_button: Button = $CenterBox/TutorialPanel/VBox/BackButton

var _tutorial_list_open: bool = false
var _world2_distortion_countdown: float = 0.0
var _world2_distortion_remaining: float = 0.0
var _world2_distortion_active: bool = false
var _world2_title_base_position: Vector2 = Vector2.ZERO
var _world2_title_base_color: Color = Color(0.05, 0.05, 0.06, 1.0)
var _world2_ink_specks: Array[Vector2] = []

const DRIFT_SHAPES := [
	[Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1)],
	[Vector2i(0, 0), Vector2i(1, 0), Vector2i(2, 0), Vector2i(1, 1)],
	[Vector2i(0, 0), Vector2i(1, 0), Vector2i(2, 0)],
	[Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1), Vector2i(2, 1), Vector2i(1, 2)],
	[Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1)],
]

var _drifters: Array[Dictionary] = []
var _anim_t: float = 0.0


func _ready() -> void:
	if play_button != null:
		play_button.pressed.connect(_on_play_pressed)
	if tutorial_button != null:
		tutorial_button.pressed.connect(_on_basics_tutorial_pressed)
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
	if RunState != null:
		RunState.open_tutorial_list_on_title = false
		if RunState.current_world_index == 2:
			if play_button != null:
				play_button.text = "Continue [Win: %d]" % RunState.win_count
			if subtitle_label != null:
				subtitle_label.text = "Draw your army pixel by pixel.\nTether it, l@sso it, f1ght b3side it."
			if title_label != null:
				_world2_title_base_color = title_label.get_theme_color("font_color")
			_world2_distortion_countdown = randf_range(1.5, 3.0)
	if quit_button != null:
		quit_button.pressed.connect(_on_quit_pressed)
		if OS.has_feature("web"):
			quit_button.visible = false

	_init_drifters()
	if backdrop_canvas != null:
		backdrop_canvas.draw.connect(_draw_backdrop)
	if emblem_slot != null:
		emblem_slot.draw.connect(_draw_emblem)


func _process(delta: float) -> void:
	_anim_t += delta
	if RunState != null and RunState.current_world_index == 2:
		_update_world2_distortion(delta)
	var view_size := get_viewport_rect().size
	if view_size.x <= 0.0 or view_size.y <= 0.0:
		view_size = Vector2(480.0, 270.0)
	for d: Dictionary in _drifters:
		var pos: Vector2 = d["pos"] + d["vel"] * delta
		if pos.x < -40.0:
			pos.x = view_size.x + 40.0
		elif pos.x > view_size.x + 40.0:
			pos.x = -40.0
		if pos.y < -40.0:
			pos.y = view_size.y + 40.0
		elif pos.y > view_size.y + 40.0:
			pos.y = -40.0
		d["pos"] = pos
	if backdrop_canvas != null:
		backdrop_canvas.queue_redraw()
	if emblem_slot != null:
		emblem_slot.queue_redraw()


func _update_world2_distortion(delta: float) -> void:
	if _world2_distortion_active:
		_world2_distortion_remaining -= delta
		if _world2_distortion_remaining <= 0.0:
			_world2_distortion_active = false
			_world2_distortion_countdown = randf_range(1.5, 3.0)
			_world2_ink_specks.clear()
			if title_label != null:
				title_label.position = _world2_title_base_position
				title_label.modulate = Color.WHITE
				title_label.add_theme_color_override("font_color", _world2_title_base_color)
			return

		if title_label != null:
			var jitter_direction: float = -1.0 if randf() < 0.5 else 1.0
			title_label.position.x = _world2_title_base_position.x + jitter_direction * randf_range(2.0, 4.0)
			title_label.modulate = Color(1.0, 0.82, 0.88, 1.0)
			var flicker_color: Color = Color(0.32, 0.12, 0.17, 1.0) if randf() < 0.5 else Color(0.16, 0.07, 0.1, 1.0)
			title_label.add_theme_color_override("font_color", flicker_color)
		for speck_index: int in range(_world2_ink_specks.size()):
			var speck_position: Vector2 = _world2_ink_specks[speck_index]
			speck_position += Vector2(randf_range(-4.0, 4.0), randf_range(-3.0, 3.0)) * delta
			_world2_ink_specks[speck_index] = speck_position
		return

	_world2_distortion_countdown -= delta
	if _world2_distortion_countdown > 0.0:
		return

	_world2_distortion_active = true
	_world2_distortion_remaining = 0.12
	if title_label != null:
		_world2_title_base_position = title_label.position
	_world2_ink_specks.clear()
	var view_size: Vector2 = get_viewport_rect().size
	if view_size.x <= 0.0 or view_size.y <= 0.0:
		view_size = Vector2(480.0, 270.0)
	for speck_index: int in range(4):
		_world2_ink_specks.append(Vector2(randf_range(0.0, view_size.x), randf_range(0.0, view_size.y)))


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
			await SceneTransition.change_scene_to_file(intro_scene)
			return
	if not first_stage_scene.is_empty():
		await SceneTransition.change_scene_to_file(first_stage_scene)


func _on_basics_tutorial_pressed() -> void:
	if RunState != null:
		RunState.reset_run()
	if not basics_tutorial_scene.is_empty():
		await SceneTransition.change_scene_to_file(basics_tutorial_scene)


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
		await SceneTransition.change_scene_to_file(first_tutorial_scene)


func _on_tutorial_tactics_pressed() -> void:
	if RunState != null:
		RunState.reset_run()
	if not second_tutorial_scene.is_empty():
		await SceneTransition.change_scene_to_file(second_tutorial_scene)


func _on_tutorial_medic_pressed() -> void:
	if RunState != null:
		RunState.reset_run()
	if not third_tutorial_scene.is_empty():
		await SceneTransition.change_scene_to_file(third_tutorial_scene)


func _on_quit_pressed() -> void:
	get_tree().quit()


func _init_drifters() -> void:
	_drifters.clear()
	var view_size := get_viewport_rect().size
	if view_size.x <= 0.0 or view_size.y <= 0.0:
		view_size = Vector2(480.0, 270.0)
	for i in range(9):
		var shape: Array = DRIFT_SHAPES[i % DRIFT_SHAPES.size()]
		var is_crimson := (i % 4 == 3)
		var angle := randf_range(0.0, TAU)
		var speed := randf_range(9.0, 18.0)
		_drifters.append({
			"shape": shape,
			"pos": Vector2(randf_range(24.0, view_size.x - 24.0), randf_range(24.0, view_size.y - 24.0)),
			"vel": Vector2.from_angle(angle) * speed,
			"phase": randf() * TAU,
			"cell_px": randf_range(7.0, 10.0),
			"color": Color(0.76, 0.16, 0.16, 0.72) if is_crimson else Color(0.08, 0.08, 0.1, 0.75),
		})


func _draw_backdrop() -> void:
	if backdrop_canvas == null:
		return
	for d: Dictionary in _drifters:
		var shape: Array = d["shape"]
		var base_pos: Vector2 = d["pos"]
		var phase: float = float(d["phase"])
		var bob := sin(_anim_t * 1.8 + phase) * 3.0
		var cs: float = float(d["cell_px"])
		var col: Color = d["color"]
		var draw_pos := base_pos + Vector2(0.0, bob)

		# Soft drop shadow underneath drifting shape
		backdrop_canvas.draw_rect(Rect2(base_pos + Vector2(-cs, cs * 1.6), Vector2(cs * 2.2, 3.0)), Color(0.06, 0.06, 0.08, 0.12), true)

		for c_var in shape:
			var c := c_var as Vector2i
			var r := Rect2(draw_pos + Vector2(c) * cs, Vector2(cs - 0.8, cs - 0.8))
			backdrop_canvas.draw_rect(r, col, true)

		# Blinking 1-bit eyes on the first cell
		var blink := fmod(_anim_t + phase, 4.2) < 0.14
		if not blink and not shape.is_empty():
			var c0 := shape[0] as Vector2i
			var eye_origin := draw_pos + Vector2(c0) * cs + Vector2(cs * 0.25, cs * 0.35)
			var eye_col := Color(0.96, 0.945, 0.90, 0.95)
			backdrop_canvas.draw_rect(Rect2(eye_origin, Vector2(1.6, 2.2)), eye_col, true)
			backdrop_canvas.draw_rect(Rect2(eye_origin + Vector2(cs * 0.35, 0.0), Vector2(1.6, 2.2)), eye_col, true)
	for speck_position: Vector2 in _world2_ink_specks:
		backdrop_canvas.draw_rect(
			Rect2(speck_position, Vector2(2.0, 2.0)),
			Color(0.035, 0.035, 0.05, 0.9),
			true
		)


func _draw_emblem() -> void:
	if emblem_slot == null:
		return
	var center := emblem_slot.size * 0.5
	var ink := Color(0.06, 0.06, 0.08, 1.0)
	var accent := Color(0.18, 0.35, 0.65, 0.85)
	var pulse := 1.0 + 0.14 * sin(_anim_t * 3.2)

	# Orbiting dashed/segmented ring
	var r := 15.0
	for i in range(8):
		var a0 := _anim_t * 0.85 + float(i) * (TAU / 8.0)
		var a1 := a0 + (TAU / 16.0)
		emblem_slot.draw_arc(center, r, a0, a1, 8, Color(ink.r, ink.g, ink.b, 0.45), 1.4, true)

	# 4 orbiting primitive pixels
	for j in range(4):
		var oa := -_anim_t * 1.4 + float(j) * (TAU * 0.25)
		var op := center + Vector2.from_angle(oa) * r
		emblem_slot.draw_rect(Rect2(op - Vector2(2.0, 2.0), Vector2(4.0, 4.0)), accent if j == 0 else ink, true)

	# Central pulsing Singularity pixel with vellum inner spark
	var sz := 10.0 * pulse
	emblem_slot.draw_rect(Rect2(center - Vector2(sz * 0.5, sz * 0.5), Vector2(sz, sz)), ink, true)
	emblem_slot.draw_rect(Rect2(center - Vector2(1.5, 1.5), Vector2(3.0, 3.0)), Color(0.97, 0.955, 0.915, 1.0), true)
