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

@onready var paper_bg: ColorRect = get_node_or_null("PaperBG") as ColorRect
@onready var backdrop_canvas: Control = get_node_or_null("BackdropCanvas") as Control
@onready var menu_panel: PanelContainer = get_node_or_null("CenterBox/Panel") as PanelContainer
@onready var emblem_slot: Control = get_node_or_null("CenterBox/Panel/VBox/EmblemSlot") as Control
@onready var title_label: Label = get_node_or_null("CenterBox/Panel/VBox/TitleLabel") as Label
@onready var subtitle_label: Label = get_node_or_null("CenterBox/Panel/VBox/SubtitleLabel") as Label
@onready var controls_label: Label = get_node_or_null("CenterBox/Panel/VBox/ControlsLabel") as Label
@onready var play_button: Button = $CenterBox/Panel/VBox/PlayButton
@onready var tutorial_button: Button = $CenterBox/Panel/VBox/TutorialButton
@onready var settings_button: Button = get_node_or_null("CenterBox/Panel/VBox/SettingsButton") as Button
@onready var quit_button: Button = $CenterBox/Panel/VBox/QuitButton
@onready var tutorial_panel: PanelContainer = $CenterBox/TutorialPanel
@onready var tutorial_stage_button: Button = $CenterBox/TutorialPanel/VBox/TutorialStageButton
@onready var tutorial_tactics_button: Button = $CenterBox/TutorialPanel/VBox/TutorialTacticsButton
@onready var tutorial_medic_button: Button = $CenterBox/TutorialPanel/VBox/TutorialMedicButton
@onready var tutorial_back_button: Button = $CenterBox/TutorialPanel/VBox/BackButton

var _tutorial_list_open: bool = false
var _settings_panel: SettingsPanel = null
var _world2_distortion_countdown: float = 0.0
var _world2_distortion_remaining: float = 0.0
var _world2_distortion_active: bool = false
var _world2_title_base_position: Vector2 = Vector2.ZERO
var _world2_title_base_color: Color = Color(0.05, 0.05, 0.06, 1.0)
var _world2_ink_specks: Array[Dictionary] = []
var _world2_glitch_material: ShaderMaterial = null
var _world2_glitch_countdown: float = 0.0
var _world2_glitch_remaining: float = 0.0
var _world3_mosaic_overlay: Control = null
var _world3_mosaic_timer: float = 0.0
var _world3_mosaic_seed: int = 1
var _world3_title_base_pos: Vector2 = Vector2.ZERO
var _world3_title_base_captured: bool = false
var _world3_glitch_material: ShaderMaterial = null
var _world3_glitch_countdown: float = 0.0
var _world3_glitch_remaining: float = 0.0
var _title_music_player: AudioStreamPlayer

const WORLD2_INK_BLACK: Color = Color("#111111")
const WORLD2_PANEL_BG: Color = Color("#1A1114")
const WORLD2_CRIMSON: Color = Color("#C82841")
const WORLD2_HIGHLIGHT: Color = Color("#FF4D6D")
const WORLD2_HOVER_BG: Color = Color("#3A121B")
const WORLD2_VELLUM: Color = Color("#F4F1EA")

const WORLD3_VOID_BG: Color = Color("#050508")
const WORLD3_PANEL_BG: Color = Color("#050508")
const WORLD3_WHITE: Color = Color("#F4F1EA")
const WORLD3_CRIMSON: Color = Color("#FF4D6D")
const WORLD3_PURPLE: Color = Color("#9D4EDD")
const WORLD3_GOLD: Color = Color("#FFD166")
const WORLD3_BTN_BG: Color = Color("#0C0B10")
const WORLD3_BTN_HOVER: Color = Color("#1E1A2B")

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
	_setup_title_music()
	if play_button != null:
		play_button.pressed.connect(_on_play_pressed)
	if tutorial_button != null:
		tutorial_button.pressed.connect(_on_basics_tutorial_pressed)
	if settings_button != null:
		settings_button.pressed.connect(_open_settings)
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
				subtitle_label.text = "A w@r f0ught with whatever you c@n dr@w."
			_apply_world2_menu_theme()
			_setup_world2_glitch_overlay()
			if title_label != null:
				_world2_title_base_color = title_label.get_theme_color("font_color")
			_world2_distortion_countdown = randf_range(1.5, 3.0)
		elif RunState.current_world_index == 3:
			if paper_bg != null:
				paper_bg.material = null
				paper_bg.color = WORLD3_VOID_BG
			if play_button != null:
				play_button.text = "Enter Singularity [Win: %d]" % RunState.win_count
			if subtitle_label != null:
				subtitle_label.text = "The canvas collapses. White becomes void."
			_apply_world3_menu_theme()
			_setup_world3_mosaic_and_glitch()
	if quit_button != null:
		quit_button.pressed.connect(_on_quit_pressed)
		if OS.has_feature("web"):
			quit_button.visible = false

	_init_drifters()
	if backdrop_canvas != null:
		backdrop_canvas.draw.connect(_draw_backdrop)
	if emblem_slot != null:
		emblem_slot.draw.connect(_draw_emblem)
	_connect_button_clicks(self)
	var center_box := get_node_or_null("CenterBox") as Control
	if center_box != null:
		_settings_panel = SettingsPanel.new()
		_settings_panel.name = "SettingsPanel"
		_settings_panel.closed.connect(_close_settings)
		center_box.add_child(_settings_panel)


func _connect_button_clicks(node: Node) -> void:
	for child in node.get_children():
		if child is BaseButton:
			var btn := child as BaseButton
			if not btn.pressed.is_connected(_on_ui_button_pressed):
				btn.pressed.connect(_on_ui_button_pressed)
			var hover_cb := _on_ui_button_hovered.bind(btn)
			if not btn.mouse_entered.is_connected(hover_cb):
				btn.mouse_entered.connect(hover_cb)
		_connect_button_clicks(child)


func _on_ui_button_pressed() -> void:
	EventBus.sfx_requested.emit(&"ui_click")


func _on_ui_button_hovered(btn: BaseButton) -> void:
	if btn != null and not btn.disabled:
		EventBus.sfx_requested.emit(&"ui_hover")


func _setup_title_music() -> void:
	var music_path := "res://assets/music/Origins.ogg"
	if RunState != null and RunState.current_world_index == 2:
		music_path = "res://assets/music/Spider's Grotto.ogg"
	elif RunState != null and RunState.current_world_index == 3:
		music_path = "res://assets/music/Altered Paths.ogg"
	if music_path == "res://assets/music/Origins.ogg" and AudioManager != null:
		AudioManager.play_persistent_music(music_path)
		return
	if AudioManager != null:
		AudioManager.stop_persistent_music()
	var music := load(music_path) as AudioStreamOggVorbis
	if music == null:
		push_warning("Title screen music could not be loaded: %s" % music_path)
		return
	music.loop = true
	_title_music_player = AudioStreamPlayer.new()
	_title_music_player.name = "TitleMusic"
	_title_music_player.process_mode = Node.PROCESS_MODE_ALWAYS
	_title_music_player.stream = music
	_title_music_player.bus = &"Music"
	add_child(_title_music_player)
	_title_music_player.play()


func _process(delta: float) -> void:
	_anim_t += delta
	if RunState != null and RunState.current_world_index == 2:
		_update_world2_distortion(delta)
		_update_world2_glitch_overlay(delta)
	elif RunState != null and RunState.current_world_index == 3:
		_update_world3_mosaic_and_glitch(delta)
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
			title_label.modulate = Color(1.0, 0.92, 0.94, 1.0)
			var flicker_color: Color = WORLD2_HIGHLIGHT if randf() < 0.5 else WORLD2_VELLUM
			title_label.add_theme_color_override("font_color", flicker_color)
		for speck_index: int in range(_world2_ink_specks.size()):
			var speck_entry: Dictionary = _world2_ink_specks[speck_index]
			var speck_position: Vector2 = speck_entry["pos"]
			speck_position += Vector2(randf_range(-4.0, 4.0), randf_range(-3.0, 3.0)) * delta
			speck_entry["pos"] = speck_position
			_world2_ink_specks[speck_index] = speck_entry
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
	for speck_index: int in range(8):
		var use_crimson: bool = (speck_index % 2) == 1
		var speck_color: Color = WORLD2_CRIMSON if use_crimson else WORLD2_INK_BLACK
		_world2_ink_specks.append({
			"pos": Vector2(randf_range(0.0, view_size.x), randf_range(0.0, view_size.y)),
			"size": randf_range(2.0, 3.5),
			"color": Color(speck_color.r, speck_color.g, speck_color.b, 0.9),
		})


func _apply_world2_menu_theme() -> void:
	if menu_panel != null:
		var panel_style: StyleBoxFlat = StyleBoxFlat.new()
		panel_style.content_margin_left = 14.0
		panel_style.content_margin_top = 12.0
		panel_style.content_margin_right = 14.0
		panel_style.content_margin_bottom = 12.0
		panel_style.bg_color = Color(WORLD2_PANEL_BG.r, WORLD2_PANEL_BG.g, WORLD2_PANEL_BG.b, 0.97)
		panel_style.set_border_width_all(2)
		panel_style.border_color = WORLD2_CRIMSON
		panel_style.shadow_color = Color(0.05, 0.02, 0.03, 0.95)
		panel_style.shadow_size = 2
		panel_style.shadow_offset = Vector2(4.0, 4.0)
		menu_panel.add_theme_stylebox_override("panel", panel_style)

	if title_label != null:
		title_label.add_theme_color_override("font_color", WORLD2_VELLUM)
		title_label.add_theme_color_override("font_shadow_color", WORLD2_CRIMSON)
		title_label.add_theme_constant_override("shadow_offset_x", 2)
		title_label.add_theme_constant_override("shadow_offset_y", 1)

	if subtitle_label != null:
		subtitle_label.add_theme_color_override("font_color", WORLD2_HIGHLIGHT)
		subtitle_label.add_theme_color_override("font_shadow_color", Color(0.05, 0.02, 0.03, 0.85))
		subtitle_label.add_theme_constant_override("shadow_offset_x", 1)
		subtitle_label.add_theme_constant_override("shadow_offset_y", 1)

	if controls_label != null:
		controls_label.add_theme_color_override("font_color", Color(WORLD2_VELLUM.r, WORLD2_VELLUM.g, WORLD2_VELLUM.b, 0.78))

	var buttons: Array[Button] = [play_button, tutorial_button, settings_button, quit_button]
	for btn: Button in buttons:
		if btn == null:
			continue
		var btn_normal: StyleBoxFlat = StyleBoxFlat.new()
		btn_normal.content_margin_left = 8.0
		btn_normal.content_margin_top = 4.0
		btn_normal.content_margin_right = 8.0
		btn_normal.content_margin_bottom = 4.0
		btn_normal.bg_color = WORLD2_PANEL_BG
		btn_normal.set_border_width_all(2)
		btn_normal.border_color = WORLD2_CRIMSON
		btn_normal.shadow_color = Color(0.05, 0.02, 0.03, 0.95)
		btn_normal.shadow_size = 1
		btn_normal.shadow_offset = Vector2(3.0, 3.0)

		var btn_hover: StyleBoxFlat = btn_normal.duplicate() as StyleBoxFlat
		btn_hover.bg_color = WORLD2_HOVER_BG
		btn_hover.border_color = WORLD2_HIGHLIGHT
		btn_hover.shadow_color = WORLD2_CRIMSON

		var btn_pressed: StyleBoxFlat = btn_normal.duplicate() as StyleBoxFlat
		btn_pressed.bg_color = WORLD2_CRIMSON
		btn_pressed.border_color = WORLD2_VELLUM
		btn_pressed.shadow_offset = Vector2(1.0, 1.0)

		btn.add_theme_stylebox_override("normal", btn_normal)
		btn.add_theme_stylebox_override("hover", btn_hover)
		btn.add_theme_stylebox_override("focus", btn_hover)
		btn.add_theme_stylebox_override("pressed", btn_pressed)
		btn.add_theme_color_override("font_color", WORLD2_VELLUM)
		btn.add_theme_color_override("font_hover_color", WORLD2_VELLUM)
		btn.add_theme_color_override("font_focus_color", WORLD2_VELLUM)
		btn.add_theme_color_override("font_pressed_color", WORLD2_VELLUM)


func _apply_world3_menu_theme() -> void:
	if menu_panel != null:
		var panel_style: StyleBoxFlat = StyleBoxFlat.new()
		panel_style.content_margin_left = 14.0
		panel_style.content_margin_top = 12.0
		panel_style.content_margin_right = 14.0
		panel_style.content_margin_bottom = 12.0
		panel_style.bg_color = WORLD3_PANEL_BG
		panel_style.set_border_width_all(1)
		panel_style.border_color = WORLD3_WHITE
		panel_style.shadow_color = Color(0.0, 0.0, 0.0, 0.9)
		panel_style.shadow_size = 2
		panel_style.shadow_offset = Vector2(4.0, 4.0)
		menu_panel.add_theme_stylebox_override("panel", panel_style)

	if title_label != null:
		title_label.add_theme_color_override("font_color", WORLD3_WHITE)
		title_label.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.95))
		title_label.add_theme_constant_override("shadow_offset_x", 2)
		title_label.add_theme_constant_override("shadow_offset_y", 1)

	if subtitle_label != null:
		subtitle_label.add_theme_color_override("font_color", WORLD3_GOLD)
		subtitle_label.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.9))
		subtitle_label.add_theme_constant_override("shadow_offset_x", 1)
		subtitle_label.add_theme_constant_override("shadow_offset_y", 1)

	if controls_label != null:
		controls_label.add_theme_color_override("font_color", Color(WORLD3_WHITE.r, WORLD3_WHITE.g, WORLD3_WHITE.b, 0.72))

	var buttons: Array[Button] = [play_button, tutorial_button, settings_button, quit_button]
	for btn: Button in buttons:
		if btn == null:
			continue
		var btn_normal: StyleBoxFlat = StyleBoxFlat.new()
		btn_normal.content_margin_left = 8.0
		btn_normal.content_margin_top = 4.0
		btn_normal.content_margin_right = 8.0
		btn_normal.content_margin_bottom = 4.0
		btn_normal.bg_color = WORLD3_BTN_BG
		btn_normal.set_border_width_all(1)
		btn_normal.border_color = WORLD3_WHITE
		btn_normal.shadow_color = Color(0.0, 0.0, 0.0, 0.9)
		btn_normal.shadow_size = 1
		btn_normal.shadow_offset = Vector2(2.0, 2.0)

		var btn_hover: StyleBoxFlat = btn_normal.duplicate() as StyleBoxFlat
		btn_hover.bg_color = WORLD3_BTN_HOVER
		btn_hover.border_color = WORLD3_GOLD
		btn_hover.shadow_color = Color(0.0, 0.0, 0.0, 0.95)

		var btn_pressed: StyleBoxFlat = btn_normal.duplicate() as StyleBoxFlat
		btn_pressed.bg_color = WORLD3_VOID_BG
		btn_pressed.border_color = WORLD3_WHITE
		btn_pressed.shadow_offset = Vector2(1.0, 1.0)

		btn.add_theme_stylebox_override("normal", btn_normal)
		btn.add_theme_stylebox_override("hover", btn_hover)
		btn.add_theme_stylebox_override("focus", btn_hover)
		btn.add_theme_stylebox_override("pressed", btn_pressed)
		btn.add_theme_color_override("font_color", WORLD3_WHITE)
		btn.add_theme_color_override("font_hover_color", WORLD3_WHITE)
		btn.add_theme_color_override("font_focus_color", WORLD3_WHITE)
		btn.add_theme_color_override("font_pressed_color", WORLD3_GOLD)


func _setup_world3_mosaic_and_glitch() -> void:
	_world3_mosaic_overlay = Control.new()
	_world3_mosaic_overlay.name = "World3MosaicOverlay"
	_world3_mosaic_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_world3_mosaic_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_world3_mosaic_overlay)
	_world3_mosaic_overlay.draw.connect(_draw_world3_ui_mosaic)

	var glitch_shader: Shader = load("res://shaders/world3_void_glitch.gdshader") as Shader
	if glitch_shader == null:
		return
	var glitch_layer: CanvasLayer = CanvasLayer.new()
	glitch_layer.name = "World3GlitchLayer"
	glitch_layer.layer = 90
	glitch_layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(glitch_layer)

	var rect: ColorRect = ColorRect.new()
	rect.name = "VoidGlitchRect"
	rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_world3_glitch_material = ShaderMaterial.new()
	_world3_glitch_material.shader = glitch_shader
	_world3_glitch_material.set_shader_parameter("vignette_strength", 0.22)
	_world3_glitch_material.set_shader_parameter("glitch_intensity", 0.0)
	rect.material = _world3_glitch_material
	glitch_layer.add_child(rect)
	_world3_glitch_countdown = randf_range(3.0, 5.0)


func _update_world3_mosaic_and_glitch(delta: float) -> void:
	var w3_stage: int = clampi(RunState.current_stage_index, 1, 3) if RunState != null else 1
	if title_label != null and w3_stage >= 2:
		if not _world3_title_base_captured:
			_world3_title_base_pos = title_label.position
			_world3_title_base_captured = true
		var shake_amp: float = 3.5 if w3_stage >= 3 else 1.8
		title_label.position = _world3_title_base_pos + Vector2(randf_range(-shake_amp, shake_amp), randf_range(-shake_amp * 0.5, shake_amp * 0.5))

	_world3_mosaic_timer += delta
	if _world3_mosaic_timer >= 0.30:
		_world3_mosaic_timer = 0.0
		_world3_mosaic_seed += 1
		if _world3_mosaic_overlay != null:
			_world3_mosaic_overlay.queue_redraw()

	if _world3_glitch_material == null:
		return
	if _world3_glitch_remaining > 0.0:
		_world3_glitch_remaining -= delta
		if _world3_glitch_remaining <= 0.0:
			_world3_glitch_material.set_shader_parameter("glitch_intensity", 0.0)
			_world3_glitch_countdown = randf_range(3.0, 5.0)
		else:
			_world3_glitch_material.set_shader_parameter("glitch_seed", randf_range(0.0, 999.0))
		return
	_world3_glitch_countdown -= delta
	if _world3_glitch_countdown <= 0.0:
		_world3_glitch_remaining = 0.15
		_world3_glitch_material.set_shader_parameter("glitch_seed", randf_range(0.0, 999.0))
		_world3_glitch_material.set_shader_parameter("glitch_intensity", 0.90)


func _draw_world3_ui_mosaic() -> void:
	if _world3_mosaic_overlay == null:
		return
	var w3_stage: int = clampi(RunState.current_stage_index, 1, 3) if RunState != null else 1
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 3001 + _world3_mosaic_seed * 17
	var colors: Array[Color] = [Color("#050508"), Color("#1A1922"), Color("#3A3845")]

	if menu_panel != null and menu_panel.visible:
		var r: Rect2 = menu_panel.get_global_rect()
		var edge_count: int = 16 if w3_stage == 1 else (28 if w3_stage == 2 else 40)
		for i: int in range(edge_count):
			var sz: float = 8.0 if (i % 3) == 0 else 4.0
			var edge: int = i % 4
			var px: float = 0.0
			var py: float = 0.0
			if edge == 0:
				px = rng.randf_range(r.position.x - 2.0, r.end.x - sz + 2.0)
				py = r.position.y - sz * 0.5
			elif edge == 1:
				px = rng.randf_range(r.position.x - 2.0, r.end.x - sz + 2.0)
				py = r.end.y - sz * 0.5
			elif edge == 2:
				px = r.position.x - sz * 0.5
				py = rng.randf_range(r.position.y - 2.0, r.end.y - sz + 2.0)
			else:
				px = r.end.x - sz * 0.5
				py = rng.randf_range(r.position.y - 2.0, r.end.y - sz + 2.0)
			var col: Color = colors[rng.randi() % colors.size()]
			_world3_mosaic_overlay.draw_rect(Rect2(Vector2(px, py), Vector2(sz, sz)), col, true)

	if w3_stage >= 2:
		var vp: Vector2 = get_viewport_rect().size
		if vp.x <= 0.0 or vp.y <= 0.0:
			vp = Vector2(480.0, 270.0)
		var encroach_ratio: float = 0.35 if w3_stage == 2 else 0.65
		var screen_blocks: int = 44 if w3_stage == 2 else 96
		for b_idx: int in range(screen_blocks):
			var b_sz: float = 12.0 if (b_idx % 3) == 0 else 8.0
			var side: int = b_idx % 4
			var depth: float = rng.randf_range(0.0, encroach_ratio * 0.5)
			var bx: float = 0.0
			var by: float = 0.0
			if side == 0:
				bx = depth * vp.x
				by = rng.randf_range(0.0, vp.y - b_sz)
			elif side == 1:
				bx = vp.x - depth * vp.x - b_sz
				by = rng.randf_range(0.0, vp.y - b_sz)
			elif side == 2:
				bx = rng.randf_range(0.0, vp.x - b_sz)
				by = depth * vp.y
			else:
				bx = rng.randf_range(0.0, vp.x - b_sz)
				by = vp.y - depth * vp.y - b_sz
			var b_col: Color = colors[rng.randi() % colors.size()]
			if w3_stage >= 3 and (b_idx % 9) == 0:
				b_col = WORLD3_GOLD if (b_idx % 18) == 0 else WORLD3_PURPLE
			_world3_mosaic_overlay.draw_rect(Rect2(Vector2(bx, by), Vector2(b_sz, b_sz)), b_col, true)


func _setup_world2_glitch_overlay() -> void:
	var glitch_shader: Shader = load("res://shaders/world2_red_glitch.gdshader") as Shader
	if glitch_shader == null:
		return
	var glitch_layer: CanvasLayer = CanvasLayer.new()
	glitch_layer.name = "World2GlitchLayer"
	glitch_layer.layer = 90
	glitch_layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(glitch_layer)

	var rect: ColorRect = ColorRect.new()
	rect.name = "RedGlitchRect"
	rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_world2_glitch_material = ShaderMaterial.new()
	_world2_glitch_material.shader = glitch_shader
	_world2_glitch_material.set_shader_parameter("vignette_strength", 0.25)
	_world2_glitch_material.set_shader_parameter("scanline_alpha", 0.06)
	_world2_glitch_material.set_shader_parameter("glitch_intensity", 0.0)
	rect.material = _world2_glitch_material
	glitch_layer.add_child(rect)
	_world2_glitch_countdown = randf_range(3.0, 5.0)


func _update_world2_glitch_overlay(delta: float) -> void:
	if _world2_glitch_material == null:
		return
	if _world2_glitch_remaining > 0.0:
		_world2_glitch_remaining -= delta
		if _world2_glitch_remaining <= 0.0:
			_world2_glitch_material.set_shader_parameter("glitch_intensity", 0.0)
			_world2_glitch_countdown = randf_range(3.0, 5.0)
		else:
			_world2_glitch_material.set_shader_parameter("glitch_seed", randf_range(0.0, 999.0))
		return
	_world2_glitch_countdown -= delta
	if _world2_glitch_countdown <= 0.0:
		_world2_glitch_remaining = 0.14
		_world2_glitch_material.set_shader_parameter("glitch_seed", randf_range(0.0, 999.0))
		_world2_glitch_material.set_shader_parameter("glitch_intensity", 0.85)


func _unhandled_input(event: InputEvent) -> void:
	if _settings_panel != null and _settings_panel.visible:
		if event.is_action_pressed("ui_cancel"):
			_close_settings()
			get_viewport().set_input_as_handled()
		return
	if _tutorial_list_open and event.is_action_pressed("ui_cancel"):
		_close_tutorial_list()
		get_viewport().set_input_as_handled()
		return
	if _tutorial_list_open:
		return
	if event.is_action_pressed("deploy") or event.is_action_pressed("ui_accept"):
		EventBus.sfx_requested.emit(&"ui_click")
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


func _open_settings() -> void:
	if _settings_panel == null:
		return
	if menu_panel != null:
		menu_panel.visible = false
	var w_idx: int = RunState.current_world_index if RunState != null else 1
	_settings_panel.open(w_idx)


func _close_settings() -> void:
	if _settings_panel != null:
		_settings_panel.visible = false
	if menu_panel != null:
		menu_panel.visible = true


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
	var is_world3: bool = RunState != null and RunState.current_world_index == 3
	if is_world3:
		_draw_world3_void_backdrop()
	elif RunState != null and RunState.current_world_index == 2:
		_draw_world2_recursive_frames()
	for d: Dictionary in _drifters:
		var shape: Array = d["shape"]
		var base_pos: Vector2 = d["pos"]
		var phase: float = float(d["phase"])
		var bob: float = sin(_anim_t * 1.8 + phase) * 3.0
		var cs: float = float(d["cell_px"])
		var col: Color = d["color"]
		if is_world3:
			col = Color(WORLD3_CRIMSON.r, WORLD3_CRIMSON.g, WORLD3_CRIMSON.b, 0.72) if col.r > 0.5 else Color(WORLD3_WHITE.r, WORLD3_WHITE.g, WORLD3_WHITE.b, 0.65)
		var draw_pos: Vector2 = base_pos + Vector2(0.0, bob)

		# Soft drop shadow underneath drifting shape
		var shadow_col: Color = Color(WORLD3_PURPLE.r, WORLD3_PURPLE.g, WORLD3_PURPLE.b, 0.18) if is_world3 else Color(0.06, 0.06, 0.08, 0.12)
		backdrop_canvas.draw_rect(Rect2(base_pos + Vector2(-cs, cs * 1.6), Vector2(cs * 2.2, 3.0)), shadow_col, true)

		for c_var in shape:
			var c: Vector2i = c_var as Vector2i
			var r: Rect2 = Rect2(draw_pos + Vector2(c) * cs, Vector2(cs - 0.8, cs - 0.8))
			backdrop_canvas.draw_rect(r, col, true)

		# Blinking 1-bit eyes on the first cell
		var blink: bool = fmod(_anim_t + phase, 4.2) < 0.14
		if not blink and not shape.is_empty():
			var c0: Vector2i = shape[0] as Vector2i
			var eye_origin: Vector2 = draw_pos + Vector2(c0) * cs + Vector2(cs * 0.25, cs * 0.35)
			var eye_col: Color = WORLD3_VOID_BG if is_world3 else Color(0.96, 0.945, 0.90, 0.95)
			backdrop_canvas.draw_rect(Rect2(eye_origin, Vector2(1.6, 2.2)), eye_col, true)
			backdrop_canvas.draw_rect(Rect2(eye_origin + Vector2(cs * 0.35, 0.0), Vector2(1.6, 2.2)), eye_col, true)
	for speck_entry: Dictionary in _world2_ink_specks:
		var speck_position: Vector2 = speck_entry["pos"]
		var speck_size: float = float(speck_entry["size"])
		var speck_color: Color = speck_entry["color"]
		backdrop_canvas.draw_rect(
			Rect2(speck_position, Vector2(speck_size, speck_size)),
			speck_color,
			true
		)


func _draw_world2_recursive_frames() -> void:
	var view_size: Vector2 = get_viewport_rect().size
	if view_size.x <= 0.0 or view_size.y <= 0.0:
		view_size = Vector2(480.0, 270.0)
	var center: Vector2 = view_size * 0.5
	var frame_count: int = 5
	for depth: int in range(frame_count):
		var inset_ratio: float = 0.04 + float(depth) * 0.075
		var frame_w: float = maxf(24.0, view_size.x * (1.0 - inset_ratio * 2.0))
		var frame_h: float = maxf(24.0, view_size.y * (1.0 - inset_ratio * 2.0))
		var drift_x: float = sin(_anim_t * 0.65 + float(depth) * 1.1) * float(depth + 1) * 1.1
		var drift_y: float = cos(_anim_t * 0.55 + float(depth) * 0.9) * float(depth + 1) * 0.8
		var skew_offset: Vector2 = Vector2(drift_x + float(depth) * 1.5, drift_y - float(depth) * 1.0)
		var frame_rect: Rect2 = Rect2(center - Vector2(frame_w, frame_h) * 0.5 + skew_offset, Vector2(frame_w, frame_h))
		var is_crimson: bool = (depth % 2) == 1
		var base_col: Color = WORLD2_CRIMSON if is_crimson else WORLD2_INK_BLACK
		var alpha: float = maxf(0.14, 0.48 - float(depth) * 0.06)
		var line_w: float = 1.8 if depth == 0 else 1.1
		backdrop_canvas.draw_rect(frame_rect, Color(base_col.r, base_col.g, base_col.b, alpha), false, line_w)

	var ambient_speck_count: int = 12
	for s_idx: int in range(ambient_speck_count):
		var angle: float = float(s_idx) * 2.39996 + _anim_t * 0.08
		var rx: float = (0.18 + 0.30 * fmod(float(s_idx) * 0.37, 1.0)) * view_size.x
		var ry: float = (0.18 + 0.30 * fmod(float(s_idx) * 0.53, 1.0)) * view_size.y
		var pos: Vector2 = center + Vector2(cos(angle) * rx, sin(angle) * ry)
		var col: Color = WORLD2_CRIMSON if (s_idx % 2) == 0 else WORLD2_INK_BLACK
		backdrop_canvas.draw_rect(Rect2(pos, Vector2(2.0, 2.0)), Color(col.r, col.g, col.b, 0.55), true)


func _draw_world3_void_backdrop() -> void:
	var view_size: Vector2 = get_viewport_rect().size
	if view_size.x <= 0.0 or view_size.y <= 0.0:
		view_size = Vector2(480.0, 270.0)
	backdrop_canvas.draw_rect(Rect2(Vector2.ZERO, view_size), WORLD3_VOID_BG, true)

	var center: Vector2 = view_size * 0.5
	var max_radius: float = view_size.length() * 0.55
	var ring_count: int = 5
	for r_idx: int in range(ring_count):
		var radius: float = 44.0 + float(r_idx) * (max_radius / float(ring_count))
		var pulse: float = sin(_anim_t * 0.9 + float(r_idx) * 0.8) * 3.0
		var ring_alpha: float = maxf(0.07, 0.24 - float(r_idx) * 0.035)
		backdrop_canvas.draw_arc(
			center,
			radius + pulse,
			0.0,
			TAU,
			48,
			Color(WORLD3_PURPLE.r, WORLD3_PURPLE.g, WORLD3_PURPLE.b, ring_alpha),
			1.2,
			true
		)

	var spoke_count: int = 8
	for s_idx: int in range(spoke_count):
		var angle: float = _anim_t * 0.05 + float(s_idx) * (TAU / float(spoke_count))
		var p_in: Vector2 = center + Vector2.from_angle(angle) * 48.0
		var p_out: Vector2 = center + Vector2.from_angle(angle) * max_radius
		backdrop_canvas.draw_line(
			p_in,
			p_out,
			Color(WORLD3_PURPLE.r, WORLD3_PURPLE.g, WORLD3_PURPLE.b, 0.09),
			1.0
		)

	var star_count: int = 28
	for idx: int in range(star_count):
		var orbit_r: float = 36.0 + fmod(float(idx) * 37.3, max_radius * 0.92)
		var base_ang: float = float(idx) * 2.39996 + _anim_t * (0.04 + fmod(float(idx) * 0.013, 0.08))
		var star_pos: Vector2 = center + Vector2(cos(base_ang) * orbit_r * 1.15, sin(base_ang) * orbit_r * 0.72)
		var is_gold: bool = (idx % 3) != 0
		var star_col: Color = WORLD3_GOLD if is_gold else WORLD3_CRIMSON
		var twinkle: float = 0.45 + 0.50 * (0.5 + 0.5 * sin(_anim_t * 2.4 + float(idx)))
		var sz: float = 2.2 if is_gold else 1.8
		backdrop_canvas.draw_rect(
			Rect2(star_pos, Vector2(sz, sz)),
			Color(star_col.r, star_col.g, star_col.b, twinkle),
			true
		)


func _draw_emblem() -> void:
	if emblem_slot == null:
		return
	var is_world3: bool = RunState != null and RunState.current_world_index == 3
	var center: Vector2 = emblem_slot.size * 0.5
	var ink: Color = WORLD3_GOLD if is_world3 else Color(0.06, 0.06, 0.08, 1.0)
	var accent: Color = WORLD3_PURPLE if is_world3 else Color(0.18, 0.35, 0.65, 0.85)
	var pulse: float = 1.0 + 0.14 * sin(_anim_t * 3.2)

	# Orbiting dashed/segmented ring
	var r: float = 15.0
	for i: int in range(8):
		var a0: float = _anim_t * 0.85 + float(i) * (TAU / 8.0)
		var a1: float = a0 + (TAU / 16.0)
		emblem_slot.draw_arc(center, r, a0, a1, 8, Color(ink.r, ink.g, ink.b, 0.55), 1.4, true)

	# 4 orbiting primitive pixels
	for j: int in range(4):
		var oa: float = -_anim_t * 1.4 + float(j) * (TAU * 0.25)
		var op: Vector2 = center + Vector2.from_angle(oa) * r
		emblem_slot.draw_rect(Rect2(op - Vector2(2.0, 2.0), Vector2(4.0, 4.0)), accent if j == 0 else ink, true)

	# Central pulsing solid Singularity square
	var sz: float = 10.0 * pulse
	emblem_slot.draw_rect(Rect2(center - Vector2(sz * 0.5, sz * 0.5), Vector2(sz, sz)), ink, true)
