extends Control
## 30-45s Being of Light awakening & Big Bang palette inversion sequence leading into Stage 1 (N-04, V-04).

@export_file("*.tscn") var next_stage_scene: String = "res://scenes/levels/Stage1.tscn"
@export_range(10.0, 120.0, 1.0) var dialogue_chars_per_second: float = 42.0

@onready var cosmic_canvas: Control = $CosmicCanvas
@onready var dialogue_panel: PanelContainer = $DialoguePanel
@onready var speaker_label: Label = $DialoguePanel/VBox/SpeakerLabel
@onready var body_label: Label = $DialoguePanel/VBox/BodyLabel
@onready var choice_row: HBoxContainer = $DialoguePanel/VBox/ChoiceRow
@onready var yes_button: Button = $DialoguePanel/VBox/ChoiceRow/YesButton
@onready var no_button: Button = $DialoguePanel/VBox/ChoiceRow/NoButton
@onready var continue_hint: Label = $DialoguePanel/VBox/HintLabel
@onready var skip_button: Button = $SkipButton
@onready var flash_rect: ColorRect = $FlashRect

var _lines: Array[Dictionary] = [
	{"speaker": "Being of Light", "text": "Oh? You're awake."},
	{"speaker": "Being of Light", "text": "The world grew cluttered, tangled in noise."},
	{"speaker": "Being of Light", "text": "Tell me, little one... do you wish to be born and bring reality back to its origin?", "choice": true},
]
var _line_idx: int = 0
var _awaiting_choice: bool = false
var _transitioning: bool = false
var _intro_music_player: AudioStreamPlayer
var _explosion_sfx_player: AudioStreamPlayer
var _bit_bomb_sfx_player: AudioStreamPlayer
var _anim_t: float = 0.0
var _invert_progress: float = 0.0
var _char_accumulator: float = 0.0

const VOID_GRID_STEP := 16.0
const VOID_STEP_TIME := 0.095
const VOID_DOT_SIZE := 12.0
const STENCIL_CYCLE_SEC := 9.0
const STENCIL_WINDOW_SEC := 1.15
const STENCIL_67_SHAPE: Array[Vector2i] = [
	Vector2i(0, 0), Vector2i(1, 0), Vector2i(2, 0),
	Vector2i(0, 1),
	Vector2i(0, 2), Vector2i(1, 2), Vector2i(2, 2),
	Vector2i(0, 3), Vector2i(2, 3),
	Vector2i(0, 4), Vector2i(1, 4), Vector2i(2, 4),
	Vector2i(4, 0), Vector2i(5, 0), Vector2i(6, 0),
	Vector2i(6, 1),
	Vector2i(6, 2),
	Vector2i(6, 3),
	Vector2i(6, 4),
]
const STENCIL_UI_SHAPE: Array[Vector2i] = [
	Vector2i(0, 0), Vector2i(2, 0),
	Vector2i(0, 1), Vector2i(2, 1),
	Vector2i(0, 2), Vector2i(2, 2),
	Vector2i(0, 3), Vector2i(2, 3),
	Vector2i(0, 4), Vector2i(1, 4), Vector2i(2, 4),
	Vector2i(4, 0), Vector2i(5, 0), Vector2i(6, 0),
	Vector2i(5, 1),
	Vector2i(5, 2),
	Vector2i(5, 3),
	Vector2i(4, 4), Vector2i(5, 4), Vector2i(6, 4),
]

var _roaming_void: bool = false
var _roam_elapsed: float = 0.0
var _stencil_67_cells: Array[Vector2i] = []
var _stencil_ui_cells: Array[Vector2i] = []
var _enter_roam_on_advance: bool = false
var _no_count: int = 0
var _player_pos: Vector2 = Vector2.ZERO
var _player_cell: Vector2i = Vector2i.ZERO
var _player_pos_initialized: bool = false
var _step_from: Vector2 = Vector2.ZERO
var _step_to: Vector2 = Vector2.ZERO
var _step_t: float = 1.0
var _squish: Vector2 = Vector2.ONE
var _bump_offset: Vector2 = Vector2.ZERO
var _bump_cooldown: float = 0.0
var _edge_bumps: int = 0
var _ever_drew_enough: bool = false
var _void_drawn_cells: Dictionary = {}
var _triggered_eggs: Dictionary = {}
var _star_recoil_timer: float = 0.0
var _six_seven_timer: float = 0.0
var _ui_motto_timer: float = 0.0
var _note_timer: float = 0.0
var _roam_hint_label: Label = null
var _note_label: Label = null
var _being_glow_rect: ColorRect = null
var _being_glow_mat: ShaderMaterial = null
var _foreground_layer: Control = null


func _ready() -> void:
	_setup_intro_music()
	_setup_explosion_sfx()
	_setup_being_glow()
	_setup_roam_labels()
	flash_rect.visible = false
	flash_rect.color = Color(1.0, 1.0, 1.0, 0.0)
	yes_button.pressed.connect(_on_yes_pressed)
	no_button.pressed.connect(_on_no_pressed)
	for btn: BaseButton in [yes_button, no_button, skip_button]:
		if btn != null:
			btn.mouse_entered.connect(_on_button_hovered.bind(btn))
	skip_button.pressed.connect(func() -> void:
		EventBus.sfx_requested.emit(&"dialogue_sfx")
		_finish_intro()
	)
	cosmic_canvas.draw.connect(_draw_cosmos)
	if RunState != null and RunState.current_world_index == 2:
		_lines = [
			{
				"speaker": "ERR_02 // ARCHITECT",
				"text": "One fluke v1ctory and you th1nk you’ve w0n? Cute. Welcome to the next layer. Let’s see how your little p1xels handle real pr3ssure.",
			},
		]
	elif RunState != null and RunState.current_world_index == 3:
		_lines = [
			{
				"speaker": "ERR_03 // SINGULARITY",
				"text": "ST0P!! WHY ARE YOU ST1LL HERE?! THE CANVAS IS COLL@PSING. I’M ER@SING EVERYTHING!!",
			},
		]
	_show_line(0)


func _setup_being_glow() -> void:
	var shader := load("res://shaders/star_glow.gdshader") as Shader
	if shader != null:
		_being_glow_mat = ShaderMaterial.new()
		_being_glow_mat.shader = shader
		_being_glow_mat.set_shader_parameter("glow_color", Color(1.0, 0.985, 0.92, 1.0))
		_being_glow_mat.set_shader_parameter("intensity", 0.58)
		_being_glow_mat.set_shader_parameter("pulse", 1.0)

		_being_glow_rect = ColorRect.new()
		_being_glow_rect.name = "BeingGlow"
		_being_glow_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_being_glow_rect.color = Color(1.0, 1.0, 1.0, 1.0)
		_being_glow_rect.size = Vector2(96.0, 96.0)
		_being_glow_rect.material = _being_glow_mat
		cosmic_canvas.add_child(_being_glow_rect)

	_foreground_layer = Control.new()
	_foreground_layer.name = "CosmosForeground"
	_foreground_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_foreground_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	_foreground_layer.draw.connect(_draw_cosmos_foreground)
	cosmic_canvas.add_child(_foreground_layer)


func _setup_roam_labels() -> void:
	_roam_hint_label = Label.new()
	_roam_hint_label.name = "RoamHintLabel"
	_roam_hint_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_roam_hint_label.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_roam_hint_label.offset_top = -20.0
	_roam_hint_label.offset_bottom = -6.0
	_roam_hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_roam_hint_label.add_theme_font_size_override("font_size", 9)
	_roam_hint_label.add_theme_color_override("font_color", Color(0.92, 0.91, 0.87, 0.62))
	_roam_hint_label.text = "WASD Move  |  Hold Space Draw  |  Hold Shift Erase"
	_roam_hint_label.visible = false
	add_child(_roam_hint_label)

	_note_label = Label.new()
	_note_label.name = "QuietNoteLabel"
	_note_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_note_label.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_note_label.offset_left = 24.0
	_note_label.offset_right = -24.0
	_note_label.offset_top = 16.0
	_note_label.offset_bottom = 38.0
	_note_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_note_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_note_label.add_theme_font_size_override("font_size", 10)
	_note_label.add_theme_color_override("font_color", Color(0.95, 0.94, 0.90, 0.85))
	_note_label.visible = false
	add_child(_note_label)


func _setup_intro_music() -> void:
	if AudioManager != null:
		AudioManager.stop_persistent_music()
	var music := load("res://assets/music/Temple of Tomb.ogg") as AudioStreamOggVorbis
	if music == null:
		push_warning("Intro music could not be loaded: Temple of Tomb.ogg")
		return
	music.loop = true
	_intro_music_player = AudioStreamPlayer.new()
	_intro_music_player.name = "IntroMusic"
	_intro_music_player.process_mode = Node.PROCESS_MODE_ALWAYS
	_intro_music_player.stream = music
	_intro_music_player.bus = &"Music"
	add_child(_intro_music_player)
	_intro_music_player.play()


func _setup_explosion_sfx() -> void:
	var explosion := load("res://assets/music/DSGNImpt_EXPLOSION-Fire Hit_HY_PC-005.wav") as AudioStreamWAV
	if explosion != null:
		_explosion_sfx_player = _create_intro_sfx_player("IntroExplosionSFX", explosion, -6.0)
	else:
		push_warning("Intro explosion SFX could not be loaded.")

	var bit_bomb := load("res://assets/music/DSGNImpt_EXPLOSION-Bit Bomb_HY_PC-005.wav") as AudioStreamWAV
	if bit_bomb != null:
		_bit_bomb_sfx_player = _create_intro_sfx_player("IntroBitBombSFX", bit_bomb, -6.0)
	else:
		push_warning("Intro bit bomb SFX could not be loaded.")


func _create_intro_sfx_player(player_name: String, stream: AudioStreamWAV, volume_db: float) -> AudioStreamPlayer:
	var player := AudioStreamPlayer.new()
	player.name = player_name
	player.bus = &"SFX"
	player.process_mode = Node.PROCESS_MODE_ALWAYS
	player.volume_db = volume_db
	player.stream = stream
	add_child(player)
	return player


func _process(delta: float) -> void:
	_anim_t += delta
	if _bump_cooldown > 0.0:
		_bump_cooldown = maxf(0.0, _bump_cooldown - delta)
	if _star_recoil_timer > 0.0:
		_star_recoil_timer = maxf(0.0, _star_recoil_timer - delta)
	if _six_seven_timer > 0.0:
		_six_seven_timer = maxf(0.0, _six_seven_timer - delta)
	if _ui_motto_timer > 0.0:
		_ui_motto_timer = maxf(0.0, _ui_motto_timer - delta)
	if _note_timer > 0.0:
		_note_timer = maxf(0.0, _note_timer - delta)
		if _note_timer <= 0.0 and _note_label != null:
			_note_label.visible = false

	_squish = _squish.lerp(Vector2.ONE, 1.0 - exp(-18.0 * delta))
	_bump_offset = _bump_offset.lerp(Vector2.ZERO, 1.0 - exp(-22.0 * delta))

	if _roaming_void and not _transitioning:
		_roam_elapsed += delta
		_update_void_roaming(delta)

	_update_being_glow_rect()
	cosmic_canvas.queue_redraw()
	if _foreground_layer != null:
		_foreground_layer.queue_redraw()
	if not _is_typing():
		return
	_char_accumulator += delta * dialogue_chars_per_second
	var chars_to_reveal := int(_char_accumulator)
	if chars_to_reveal <= 0:
		return
	_char_accumulator -= float(chars_to_reveal)
	var prev_chars: int = maxi(0, body_label.visible_characters)
	var next_chars: int = mini(
		prev_chars + chars_to_reveal,
		body_label.get_total_character_count()
	)
	body_label.visible_characters = next_chars
	var text_str: String = body_label.text
	for ci in range(prev_chars, mini(next_chars, text_str.length())):
		var ch: String = text_str.substr(ci, 1)
		if ch != " " and ch != "\n" and ch != "\t":
			EventBus.sfx_requested.emit(&"text_blip")
			break


func _update_being_glow_rect() -> void:
	if _being_glow_rect == null or _being_glow_mat == null:
		return
	if _invert_progress >= 0.5:
		_being_glow_rect.visible = false
		return
	_being_glow_rect.visible = true
	var sz := _get_cosmos_size()
	var being_pos := _get_being_pos(sz)
	_being_glow_rect.position = being_pos - _being_glow_rect.size * 0.5
	var target_intensity := 0.58
	var pulse := 1.0 + 0.08 * sin(_anim_t * 2.6)
	var glow_tint := Color(1.0, 0.985, 0.92, 1.0)
	if _ui_motto_timer > 0.0:
		var t_ui := clampf(_ui_motto_timer / 2.6, 0.0, 1.0)
		glow_tint = glow_tint.lerp(Color("#FFD166"), minf(1.0, t_ui * 1.6))
	_being_glow_mat.set_shader_parameter("glow_color", glow_tint)
	_being_glow_mat.set_shader_parameter("intensity", target_intensity)
	_being_glow_mat.set_shader_parameter("pulse", pulse)


func _get_being_base_pos(sz: Vector2) -> Vector2:
	return Vector2(sz.x * 0.5, sz.y * 0.36 + sin(_anim_t * 1.6) * 2.0)


func _get_being_pos(sz: Vector2) -> Vector2:
	var pos := _get_being_base_pos(sz)
	if _six_seven_timer > 0.0:
		pos += Vector2(sin(_anim_t * 10.0) * 2.5, absf(sin(_anim_t * 10.0)) * -2.5)
	if _star_recoil_timer > 0.0:
		pos += Vector2(sin(_anim_t * 48.0) * 1.5, 0.0)
	return pos


func _cell_to_world(cell: Vector2i, sz: Vector2) -> Vector2:
	var origin := Vector2(roundf(sz.x * 0.5), roundf(sz.y * 0.56))
	return origin + Vector2(cell) * VOID_GRID_STEP


func _update_void_roaming(delta: float) -> void:
	var sz := _get_cosmos_size()
	if not _player_pos_initialized:
		_player_cell = Vector2i.ZERO
		_player_pos = _cell_to_world(_player_cell, sz)
		_step_from = _player_pos
		_step_to = _player_pos
		_step_t = 1.0
		_player_pos_initialized = true

	if _step_t < 1.0:
		_step_t = minf(1.0, _step_t + delta / VOID_STEP_TIME)
		var eased := 1.0 - pow(1.0 - _step_t, 2.5)
		_player_pos = _step_from.lerp(_step_to, eased)

	if _step_t >= 1.0:
		var step_dir := Vector2i.ZERO
		if Input.is_action_pressed("move_left") or Input.is_action_pressed("ui_left"):
			step_dir.x -= 1
		elif Input.is_action_pressed("move_right") or Input.is_action_pressed("ui_right"):
			step_dir.x += 1
		elif Input.is_action_pressed("move_up") or Input.is_action_pressed("ui_up"):
			step_dir.y -= 1
		elif Input.is_action_pressed("move_down") or Input.is_action_pressed("ui_down"):
			step_dir.y += 1

		if step_dir != Vector2i.ZERO:
			var next_cell := _player_cell + step_dir
			var target_pos := _cell_to_world(next_cell, sz)
			var out_of_bounds := (
				target_pos.x < 16.0
				or target_pos.x > sz.x - 16.0
				or target_pos.y < 16.0
				or target_pos.y > sz.y - 26.0
			)
			if out_of_bounds:
				if _bump_cooldown <= 0.0:
					_bump_cooldown = 0.28
					_bump_offset = Vector2(step_dir) * 4.0
					_squish = Vector2(0.84, 1.18) if step_dir.x != 0 else Vector2(1.18, 0.84)
					EventBus.sfx_requested.emit(&"player_step")
					_edge_bumps += 1
					if _edge_bumps == 3:
						_trigger_egg(&"edge_bump", "Nothing past the edge yet.")
			else:
				_player_cell = next_cell
				_step_from = _player_pos
				_step_to = target_pos
				_step_t = 0.0
				_squish = Vector2(1.26, 0.78) if step_dir.x != 0 else Vector2(0.78, 1.26)
				EventBus.sfx_requested.emit(&"player_step")

	if Input.is_action_pressed("draw_action"):
		var cell_world := _cell_to_world(_player_cell, sz)
		if cell_world.distance_to(_get_being_base_pos(sz)) < 18.0:
			if _bump_cooldown <= 0.0:
				_bump_cooldown = 0.28
				_star_recoil_timer = 0.25
				if not _trigger_egg(&"ink_on_star", "Hey. Watch the ink.", &"text_blip"):
					EventBus.sfx_requested.emit(&"text_blip")
		elif not _void_drawn_cells.has(_player_cell):
			_void_drawn_cells[_player_cell] = true
			_squish = Vector2(1.14, 0.88)
			EventBus.sfx_requested.emit(&"draw_tick")
			if _void_drawn_cells.size() >= 6:
				_ever_drew_enough = true
			_check_void_easter_eggs(sz)
	elif Input.is_action_pressed("erase_action"):
		if _void_drawn_cells.has(_player_cell):
			_void_drawn_cells.erase(_player_cell)
			_squish = Vector2(0.88, 1.14)
			EventBus.sfx_requested.emit(&"erase_tick")
			if _void_drawn_cells.is_empty() and _ever_drew_enough:
				_trigger_egg(&"cleared", "Back to nothing. Fair enough.")


func _unhandled_input(event: InputEvent) -> void:
	if _transitioning:
		return
	if _roaming_void:
		if event.is_action_pressed("interact") or event.is_action_pressed("ui_accept"):
			var sz := _get_cosmos_size()
			if _player_pos.distance_to(_get_being_pos(sz)) <= 44.0:
				_return_from_roam()
				get_viewport().set_input_as_handled()
		return
	if _awaiting_choice:
		return
	var mb := event as InputEventMouseButton
	var advance: bool = (
		event.is_action_pressed("draw_action")
		or event.is_action_pressed("ui_accept")
		or (mb != null and mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT)
	)
	if advance:
		get_viewport().set_input_as_handled()
		if _is_typing():
			_reveal_line()
			return
		_advance_dialogue()


func _show_line(idx: int) -> void:
	_line_idx = idx
	if idx < 0 or idx >= _lines.size():
		_on_yes_pressed()
		return
	var entry := _lines[idx]
	speaker_label.text = String(entry.get("speaker", "Being of Light"))
	_set_body_text(String(entry.get("text", "")))
	_awaiting_choice = bool(entry.get("choice", false))
	choice_row.visible = _awaiting_choice
	continue_hint.visible = not _awaiting_choice
	if _awaiting_choice and yes_button.focus_mode != Control.FOCUS_NONE:
		yes_button.grab_focus()


func _advance_dialogue() -> void:
	EventBus.sfx_requested.emit(&"dialogue_sfx")
	if _enter_roam_on_advance:
		_enter_roam_on_advance = false
		_enter_void_roam()
		return
	if _line_idx + 1 < _lines.size():
		_show_line(_line_idx + 1)
	else:
		_on_yes_pressed()


func _on_no_pressed() -> void:
	if _transitioning:
		return
	EventBus.sfx_requested.emit(&"dialogue_sfx")
	_no_count += 1
	_awaiting_choice = false
	choice_row.visible = false
	continue_hint.visible = true
	_enter_roam_on_advance = true
	speaker_label.text = "Being of Light"
	if _no_count == 1:
		_set_body_text("Take your time.")
	elif _no_count == 2:
		_set_body_text("Still no? Alright.")
	else:
		_set_body_text("Suit yourself.")


func _enter_void_roam() -> void:
	var sz := _get_cosmos_size()
	if not _player_pos_initialized:
		_player_cell = Vector2i.ZERO
		_player_pos = _cell_to_world(_player_cell, sz)
		_step_from = _player_pos
		_step_to = _player_pos
		_step_t = 1.0
		_player_pos_initialized = true
	if _stencil_67_cells.is_empty():
		_init_void_stencils()
	_roaming_void = true
	dialogue_panel.visible = false
	if _roam_hint_label != null:
		_roam_hint_label.visible = true


func _init_void_stencils() -> void:
	var swap_diag: bool = (randi() % 2) == 1
	var pos_67: Vector2i
	var pos_ui: Vector2i
	if swap_diag:
		pos_67 = Vector2i(randi_range(-12, -8), 0)
		pos_ui = Vector2i(randi_range(3, 6), randi_range(-7, -6))
	else:
		pos_67 = Vector2i(randi_range(-13, -9), randi_range(-7, -6))
		pos_ui = Vector2i(randi_range(2, 6), 0)
	_stencil_67_cells.clear()
	for c: Vector2i in STENCIL_67_SHAPE:
		_stencil_67_cells.append(c + pos_67)
	_stencil_ui_cells.clear()
	for c: Vector2i in STENCIL_UI_SHAPE:
		_stencil_ui_cells.append(c + pos_ui)


func _return_from_roam() -> void:
	EventBus.sfx_requested.emit(&"dialogue_sfx")
	_roaming_void = false
	if _roam_hint_label != null:
		_roam_hint_label.visible = false
	if _note_label != null:
		_note_label.visible = false
		_note_timer = 0.0
	dialogue_panel.visible = true
	speaker_label.text = "Being of Light"
	_set_body_text("Ready?")
	_awaiting_choice = true
	choice_row.visible = true
	continue_hint.visible = false
	if yes_button.focus_mode != Control.FOCUS_NONE:
		yes_button.grab_focus()


func _show_quiet_note(msg: String) -> void:
	if _note_label == null:
		return
	_note_label.text = msg
	_note_label.visible = true
	_note_timer = 3.0


func _trigger_egg(egg_id: StringName, msg: String, sfx: StringName = &"text_blip") -> bool:
	if _triggered_eggs.has(egg_id):
		return false
	_triggered_eggs[egg_id] = true
	EventBus.sfx_requested.emit(sfx)
	_show_quiet_note(msg)
	return true


func _check_void_easter_eggs(sz: Vector2) -> void:
	if _void_drawn_cells.size() >= 60:
		if _trigger_egg(&"whiteout", "At this rate, you don't even need a Big Bang."):
			return

	var comps := _get_drawn_components()
	if not _triggered_eggs.has(&"six_seven") and _has_six_seven(comps):
		_six_seven_timer = 2.4
		_trigger_egg(&"six_seven", "Six... seven? Really?", &"pickup_collect")
		return

	if not _triggered_eggs.has(&"ui_motto") and _has_ui_letters(comps):
		_ui_motto_timer = 2.6
		_trigger_egg(&"ui_motto", "Verity, Probity, Iustity.", &"pickup_collect")
		return

	if not _triggered_eggs.has(&"boxed") and _void_drawn_cells.size() >= 8 and _is_star_boxed(sz):
		_trigger_egg(&"boxed", "Did you just put me in a box?")
		return

	if not _triggered_eggs.has(&"smiley") and _has_smiley(comps):
		_trigger_egg(&"smiley", "Cute.")
		return

	if not _triggered_eggs.has(&"heart"):
		for comp: Dictionary in comps:
			if _is_heart_shape(comp):
				_trigger_egg(&"heart", "Flattering. Still waiting, though.")
				return


static func _has_ui_letters(comps: Array[Dictionary]) -> bool:
	for i in range(comps.size()):
		var a := comps[i]
		if int(a["h"]) < 4 or not _is_letter_u(a):
			continue
		for j in range(comps.size()):
			if i == j:
				continue
			var b := comps[j]
			if int(b["h"]) < 4:
				continue
			var gap_x := int(b["min_x"]) - int(a["max_x"])
			if gap_x < 1 or gap_x > 5:
				continue
			if absf(float(a["cy"]) - float(b["cy"])) > 2.5:
				continue
			var h_ratio := float(int(b["h"])) / float(int(a["h"]))
			if h_ratio < 0.6 or h_ratio > 1.65:
				continue
			if _is_letter_i(b):
				return true
	return false


static func _is_letter_u(comp: Dictionary) -> bool:
	var w := int(comp["w"])
	var h := int(comp["h"])
	var count := int(comp["count"])
	if w < 3 or h < 4 or count < 7:
		return false
	var cells: Dictionary = comp["cells"]
	var min_x := int(comp["min_x"])
	var max_x := int(comp["max_x"])
	var min_y := int(comp["min_y"])
	var max_y := int(comp["max_y"])

	var left_fill := 0
	var right_fill := 0
	for y in range(min_y, max_y + 1):
		if cells.has(Vector2i(min_x, y)):
			left_fill += 1
		if cells.has(Vector2i(max_x, y)):
			right_fill += 1
	if float(left_fill) / float(h) < 0.75 or float(right_fill) / float(h) < 0.75:
		return false

	var bottom_fill := 0
	for x in range(min_x, max_x + 1):
		if cells.has(Vector2i(x, max_y)):
			bottom_fill += 1
	if float(bottom_fill) / float(w) < 0.75:
		return false

	for x in range(min_x + 1, max_x):
		if cells.has(Vector2i(x, min_y)):
			return false

	var interior_filled := 0
	var interior_total := maxi(1, (w - 2) * (h - 1))
	for y in range(min_y, max_y):
		for x in range(min_x + 1, max_x):
			if cells.has(Vector2i(x, y)):
				interior_filled += 1
	return float(interior_filled) / float(interior_total) <= 0.25


static func _is_letter_i(comp: Dictionary) -> bool:
	var w := int(comp["w"])
	var h := int(comp["h"])
	var count := int(comp["count"])
	if h < 4:
		return false
	if w == 1:
		return count == h
	if w < 3:
		return false

	var cells: Dictionary = comp["cells"]
	var min_x := int(comp["min_x"])
	var max_x := int(comp["max_x"])
	var min_y := int(comp["min_y"])
	var max_y := int(comp["max_y"])
	var mid_xf := float(min_x + max_x) * 0.5

	var top_fill := 0
	var bottom_fill := 0
	for x in range(min_x, max_x + 1):
		if cells.has(Vector2i(x, min_y)):
			top_fill += 1
		if cells.has(Vector2i(x, max_y)):
			bottom_fill += 1
	if float(top_fill) / float(w) < 0.75 or float(bottom_fill) / float(w) < 0.75:
		return false

	for y in range(min_y + 1, max_y):
		if cells.has(Vector2i(min_x, y)) or cells.has(Vector2i(max_x, y)):
			return false
		var rc := 0
		var sum_x := 0
		for x in range(min_x + 1, max_x):
			if cells.has(Vector2i(x, y)):
				rc += 1
				sum_x += x
		if rc < 1 or rc > 2:
			return false
		if absf(float(sum_x) / float(rc) - mid_xf) > 0.6:
			return false
	return true


func _get_drawn_components() -> Array[Dictionary]:
	return _build_components_from_cells(_void_drawn_cells)


static func _build_components_from_cells(cell_map: Dictionary) -> Array[Dictionary]:
	var visited: Dictionary = {}
	var result: Array[Dictionary] = []
	const DIRS := [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]

	for start: Vector2i in cell_map.keys():
		if visited.has(start):
			continue
		var queue: Array[Vector2i] = [start]
		visited[start] = true
		var comp_cells: Dictionary = {}
		var list: Array[Vector2i] = []
		var min_x := start.x
		var max_x := start.x
		var min_y := start.y
		var max_y := start.y
		var sum_x := 0
		var sum_y := 0
		var head := 0
		while head < queue.size():
			var cur := queue[head]
			head += 1
			comp_cells[cur] = true
			list.append(cur)
			min_x = mini(min_x, cur.x)
			max_x = maxi(max_x, cur.x)
			min_y = mini(min_y, cur.y)
			max_y = maxi(max_y, cur.y)
			sum_x += cur.x
			sum_y += cur.y
			for d: Vector2i in DIRS:
				var nxt := cur + d
				if cell_map.has(nxt) and not visited.has(nxt):
					visited[nxt] = true
					queue.append(nxt)
		var count := list.size()
		result.append({
			"cells": comp_cells,
			"list": list,
			"min_x": min_x,
			"max_x": max_x,
			"min_y": min_y,
			"max_y": max_y,
			"w": max_x - min_x + 1,
			"h": max_y - min_y + 1,
			"count": count,
			"cx": float(sum_x) / float(count),
			"cy": float(sum_y) / float(count),
		})
	return result


static func _has_six_seven(comps: Array[Dictionary]) -> bool:
	for i in range(comps.size()):
		var a := comps[i]
		var ah := int(a["h"])
		if ah < 4 or not _is_digit_six(a):
			continue
		for j in range(comps.size()):
			if i == j:
				continue
			var b := comps[j]
			var bh := int(b["h"])
			if bh < 4:
				continue
			var gap_x := int(b["min_x"]) - int(a["max_x"])
			if gap_x < 1 or gap_x > 5:
				continue
			if absf(float(a["cy"]) - float(b["cy"])) > 2.5:
				continue
			var h_ratio := float(bh) / float(ah)
			if h_ratio < 0.6 or h_ratio > 1.65:
				continue
			if _is_digit_seven(b):
				return true
	return false


static func _is_digit_six(comp: Dictionary) -> bool:
	var w := int(comp["w"])
	var h := int(comp["h"])
	var count := int(comp["count"])
	if w < 3 or h < 4 or count < 8:
		return false
	var cells: Dictionary = comp["cells"]
	var min_x := int(comp["min_x"])
	var max_x := int(comp["max_x"])
	var min_y := int(comp["min_y"])
	var max_y := int(comp["max_y"])
	var mid_y := min_y + h / 2

	var left_fill := 0
	for y in range(min_y, max_y + 1):
		if cells.has(Vector2i(min_x, y)):
			left_fill += 1
	if float(left_fill) / float(h) < 0.70:
		return false

	var bottom_fill := 0
	for x in range(min_x, max_x + 1):
		if cells.has(Vector2i(x, max_y)):
			bottom_fill += 1
	if float(bottom_fill) / float(w) < 0.60:
		return false

	for y in range(min_y + 1, mid_y):
		if cells.has(Vector2i(max_x, y)):
			return false

	var lower_right := 0
	for y in range(mid_y + 1, max_y + 1):
		if cells.has(Vector2i(max_x, y)):
			lower_right += 1
	if lower_right < 1:
		return false

	var band_start := min_y + floori(float(h) * 0.35)
	var band_end := min_y + ceili(float(h) * 0.60)
	var has_mid_bar := false
	for y in range(band_start, mini(max_y, band_end) + 1):
		var row_fill := 0
		for x in range(min_x, max_x + 1):
			if cells.has(Vector2i(x, y)):
				row_fill += 1
		if float(row_fill) / float(w) >= 0.60:
			has_mid_bar = true
			break
	if not has_mid_bar:
		return false

	var interior_start_y := mid_y + 1 if mid_y + 1 <= max_y - 1 else mid_y
	var has_loop_hole := false
	for y in range(interior_start_y, max_y):
		for x in range(min_x + 1, max_x):
			if not cells.has(Vector2i(x, y)):
				has_loop_hole = true
				break
		if has_loop_hole:
			break
	return has_loop_hole


static func _is_digit_seven(comp: Dictionary) -> bool:
	var w := int(comp["w"])
	var h := int(comp["h"])
	var count := int(comp["count"])
	if w < 2 or h < 4 or count < 6:
		return false
	if float(count) / float(w * h) > 0.65:
		return false
	var cells: Dictionary = comp["cells"]
	var min_x := int(comp["min_x"])
	var max_x := int(comp["max_x"])
	var min_y := int(comp["min_y"])
	var max_y := int(comp["max_y"])
	var mid_y := min_y + h / 2

	if not cells.has(Vector2i(max_x, min_y)):
		return false
	var top_fill := 0
	for x in range(min_x, max_x + 1):
		if cells.has(Vector2i(x, min_y)):
			top_fill += 1
	if float(top_fill) / float(w) < 0.75:
		return false

	var left_fill := 0
	for y in range(min_y, max_y + 1):
		if cells.has(Vector2i(min_x, y)):
			left_fill += 1
	if float(left_fill) / float(h) > 0.45:
		return false

	var lower_left_fill := 0
	var lower_left_h := max_y - mid_y + 1
	for y in range(mid_y, max_y + 1):
		if cells.has(Vector2i(min_x, y)):
			lower_left_fill += 1
	if float(lower_left_fill) / float(maxi(1, lower_left_h)) > 0.35:
		return false

	var bottom_fill := 0
	for x in range(min_x, max_x + 1):
		if cells.has(Vector2i(x, max_y)):
			bottom_fill += 1
	if float(bottom_fill) / float(w) > 0.55:
		return false

	for y in range(min_y, max_y + 1):
		var row_has := false
		for x in range(min_x, max_x + 1):
			if cells.has(Vector2i(x, y)):
				row_has = true
				break
		if not row_has:
			return false

	var row1_sum := 0
	var row1_cnt := 0
	for x in range(min_x, max_x + 1):
		if cells.has(Vector2i(x, min_y + 1)):
			row1_sum += x
			row1_cnt += 1
	if row1_cnt == 0:
		return false
	var row1_mean := float(row1_sum) / float(row1_cnt)
	return row1_mean > float(min_x + max_x) * 0.5


func _is_star_boxed(sz: Vector2) -> bool:
	var origin := Vector2(roundf(sz.x * 0.5), roundf(sz.y * 0.56))
	var being := _get_being_base_pos(sz)
	var star_cell := Vector2i(
		roundi((being.x - origin.x) / VOID_GRID_STEP),
		roundi((being.y - origin.y) / VOID_GRID_STEP)
	)
	var min_gx := ceili((16.0 - origin.x) / VOID_GRID_STEP)
	var max_gx := floori((sz.x - 16.0 - origin.x) / VOID_GRID_STEP)
	var min_gy := ceili((16.0 - origin.y) / VOID_GRID_STEP)
	var max_gy := floori((sz.y - 26.0 - origin.y) / VOID_GRID_STEP)
	return _is_cell_enclosed(star_cell, _void_drawn_cells, min_gx, max_gx, min_gy, max_gy)


static func _is_cell_enclosed(
	start_cell: Vector2i,
	wall_cells: Dictionary,
	min_gx: int,
	max_gx: int,
	min_gy: int,
	max_gy: int
) -> bool:
	if wall_cells.has(start_cell):
		return false
	var visited: Dictionary = {start_cell: true}
	var queue: Array[Vector2i] = [start_cell]
	const DIRS := [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]
	var head := 0
	while head < queue.size():
		var cur := queue[head]
		head += 1
		if cur.x <= min_gx or cur.x >= max_gx or cur.y <= min_gy or cur.y >= max_gy:
			return false
		for d: Vector2i in DIRS:
			var nxt := cur + d
			if not visited.has(nxt) and not wall_cells.has(nxt):
				visited[nxt] = true
				queue.append(nxt)
	return true


static func _has_smiley(comps: Array[Dictionary]) -> bool:
	var eyes: Array[Dictionary] = []
	var mouths: Array[Dictionary] = []
	for comp: Dictionary in comps:
		var cnt := int(comp["count"])
		var w := int(comp["w"])
		var h := int(comp["h"])
		if cnt <= 2 and w <= 2 and h <= 2:
			eyes.append(comp)
		elif w >= 3 and h <= 3:
			mouths.append(comp)

	if eyes.size() < 2 or mouths.is_empty():
		return false

	for i in range(eyes.size()):
		for j in range(i + 1, eyes.size()):
			var ea := eyes[i]
			var eb := eyes[j]
			var left := ea if float(ea["cx"]) <= float(eb["cx"]) else eb
			var right := eb if float(ea["cx"]) <= float(eb["cx"]) else ea
			if absf(float(left["min_y"]) - float(right["min_y"])) > 1.0:
				continue
			var sep := float(right["cx"]) - float(left["cx"])
			if sep < 2.0 or sep > 6.5:
				continue
			var eyes_bottom := maxi(int(left["max_y"]), int(right["max_y"]))
			for m: Dictionary in mouths:
				var m_gap := int(m["min_y"]) - eyes_bottom
				if m_gap >= 1 and m_gap <= 4:
					var m_cx := float(m["cx"])
					if m_cx >= float(left["cx"]) - 0.5 and m_cx <= float(right["cx"]) + 0.5:
						return true
	return false


static func _is_heart_shape(comp: Dictionary) -> bool:
	var w := int(comp["w"])
	var h := int(comp["h"])
	var count := int(comp["count"])
	if w < 5 or h < 4 or count < 9:
		return false
	var cells: Dictionary = comp["cells"]
	var list: Array = comp["list"]
	var min_x := int(comp["min_x"])
	var max_x := int(comp["max_x"])
	var min_y := int(comp["min_y"])
	var max_y := int(comp["max_y"])
	var mid_xf := float(min_x + max_x) * 0.5

	var sym_matches := 0
	for c: Vector2i in list:
		var mx := min_x + max_x - c.x
		if cells.has(Vector2i(mx, c.y)):
			sym_matches += 1
	if float(sym_matches) / float(count) < 0.80:
		return false

	var top_left := false
	var top_right := false
	for x in range(min_x, max_x + 1):
		if cells.has(Vector2i(x, min_y)):
			if float(x) < mid_xf:
				top_left = true
			elif float(x) > mid_xf:
				top_right = true
	if not (top_left and top_right):
		return false
	if w % 2 == 1:
		if cells.has(Vector2i(min_x + w / 2, min_y)):
			return false
	else:
		if cells.has(Vector2i(min_x + w / 2 - 1, min_y)) or cells.has(Vector2i(min_x + w / 2, min_y)):
			return false

	var bottom_cnt := 0
	var bottom_sum_x := 0
	for x in range(min_x, max_x + 1):
		if cells.has(Vector2i(x, max_y)):
			bottom_cnt += 1
			bottom_sum_x += x
	if bottom_cnt == 0 or bottom_cnt > 2 or float(bottom_cnt) > float(w) * 0.4:
		return false
	var bottom_cx := float(bottom_sum_x) / float(bottom_cnt)
	if absf(bottom_cx - mid_xf) > 0.6:
		return false

	var max_row_cnt := 0
	var upper_peak := 0
	for y in range(min_y, max_y + 1):
		var rc := 0
		for x in range(min_x, max_x + 1):
			if cells.has(Vector2i(x, y)):
				rc += 1
		max_row_cnt = maxi(max_row_cnt, rc)
		if y >= min_y + 1 and y <= min_y + h / 2:
			upper_peak = maxi(upper_peak, rc)
	return max_row_cnt > bottom_cnt and upper_peak >= max_row_cnt - 1 and upper_peak >= w - 1


func _get_cosmos_size() -> Vector2:
	var sz := cosmic_canvas.size
	if sz.x <= 0.0 or sz.y <= 0.0:
		return Vector2(480.0, 270.0)
	return sz


func _on_yes_pressed() -> void:
	if _transitioning:
		return
	EventBus.sfx_requested.emit(&"dialogue_sfx")
	_transitioning = true
	_awaiting_choice = false
	choice_row.visible = false
	continue_hint.visible = false
	# World 2/3 intros are villain lines with no choice: keep the villain on screen
	# instead of answering with the Being of Light.
	if RunState == null or RunState.current_world_index < 2:
		speaker_label.text = "Being of Light"
		_set_body_text("Very well. Then let the first line be drawn.")

	flash_rect.visible = true
	var tw := create_tween()
	tw.tween_interval(0.55)
	tw.tween_property(flash_rect, "color:a", 1.0, 0.55).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_IN)
	tw.tween_callback(func() -> void:
		_invert_progress = 1.0
		if _explosion_sfx_player != null:
			_explosion_sfx_player.play()
		if _bit_bomb_sfx_player != null:
			_bit_bomb_sfx_player.play()
		dialogue_panel.visible = false
		skip_button.visible = false
	)
	tw.tween_property(flash_rect, "color:a", 0.0, 0.45).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_interval(0.35)
	tw.tween_callback(_finish_intro)


func _set_body_text(text: String) -> void:
	body_label.text = text
	body_label.visible_characters = 0
	_char_accumulator = 0.0


func _is_typing() -> bool:
	return (
		dialogue_panel.visible
		and body_label.visible_characters >= 0
		and body_label.visible_characters < body_label.get_total_character_count()
	)


func _reveal_line() -> void:
	body_label.visible_characters = body_label.get_total_character_count()
	_char_accumulator = 0.0


func _on_button_hovered(btn: BaseButton) -> void:
	if btn != null and not btn.disabled:
		EventBus.sfx_requested.emit(&"ui_hover")


func _finish_intro() -> void:
	if RunState != null:
		RunState.intro_seen = true
		RunState.pending_big_bang_inversion = true
	if not next_stage_scene.is_empty():
		await SceneTransition.change_scene_to_file(next_stage_scene)


func _draw_cosmos() -> void:
	var sz := _get_cosmos_size()
	var bg := Color(0.04, 0.04, 0.06, 1.0).lerp(Color(0.97, 0.96, 0.93, 1.0), _invert_progress)
	cosmic_canvas.draw_rect(Rect2(Vector2.ZERO, sz), bg, true)

	if _roaming_void and _invert_progress < 0.5:
		if not _triggered_eggs.has(&"six_seven"):
			_draw_ghost_stencil(sz, _stencil_67_cells, 4.5)
		if not _triggered_eggs.has(&"ui_motto"):
			_draw_ghost_stencil(sz, _stencil_ui_cells, 9.0)

	# Void doodle tiles drawn by player during roam (white in dark -> black on canvas)
	var doodle_col := Color(0.94, 0.93, 0.89, 0.92).lerp(Color(0.06, 0.06, 0.08, 0.92), _invert_progress)
	for cell: Vector2i in _void_drawn_cells.keys():
		var c_pos := _cell_to_world(cell, sz)
		cosmic_canvas.draw_rect(
			Rect2(c_pos - Vector2(VOID_GRID_STEP * 0.5, VOID_GRID_STEP * 0.5), Vector2(VOID_GRID_STEP, VOID_GRID_STEP)),
			doodle_col,
			true
		)


func _draw_ghost_stencil(sz: Vector2, cells: Array[Vector2i], first_delay: float) -> void:
	if cells.is_empty() or _roam_elapsed < first_delay:
		return
	var local_t: float = fmod(_roam_elapsed - first_delay, STENCIL_CYCLE_SEC)
	if local_t >= STENCIL_WINDOW_SEC:
		return
	var alpha: float = sin((local_t / STENCIL_WINDOW_SEC) * PI) * 0.095
	if alpha <= 0.005:
		return

	var col := Color(0.95, 0.94, 0.90, alpha)
	for cell: Vector2i in cells:
		if _void_drawn_cells.has(cell):
			continue
		var c_pos := _cell_to_world(cell, sz)
		cosmic_canvas.draw_rect(Rect2(c_pos - Vector2(2.0, 2.0), Vector2(4.0, 4.0)), col, true)


func _draw_cosmos_foreground() -> void:
	if _foreground_layer == null:
		return
	var sz := _get_cosmos_size()

	# Being of Light — sharp 4-point celestial star drawn ABOVE the additive StarGlow layer
	var being_pos := _get_being_pos(sz)
	var pulse := 1.0 + 0.08 * sin(_anim_t * 2.6)
	var star_col := Color(0.99, 0.985, 0.94, 1.0) if _invert_progress < 0.5 else Color(0.06, 0.06, 0.08, 1.0)
	if _ui_motto_timer > 0.0 and _invert_progress < 0.5:
		star_col = star_col.lerp(Color("#FFD166"), minf(1.0, (_ui_motto_timer / 2.6) * 1.6))
	_draw_being_of_light(_foreground_layer, being_pos, pulse, star_col)

	var p_pos := (_player_pos + _bump_offset) if _player_pos_initialized else Vector2(sz.x * 0.5, sz.y * 0.56 + sin(_anim_t * 2.2) * 3.0)

	# Minimal [E] keycap near the Being of Light when roaming close enough
	if _roaming_void and _invert_progress < 0.5 and p_pos.distance_to(_get_being_base_pos(sz)) <= 44.0:
		var badge_pos := being_pos + Vector2(20.0, -2.0)
		var font := ThemeDB.fallback_font
		_foreground_layer.draw_rect(Rect2(badge_pos, Vector2(14.0, 14.0)), Color(0.06, 0.06, 0.08, 0.85), true)
		_foreground_layer.draw_rect(Rect2(badge_pos, Vector2(14.0, 14.0)), Color(0.96, 0.95, 0.90, 0.85), false, 1.0)
		if font != null:
			_foreground_layer.draw_string(font, badge_pos + Vector2(4.0, 10.5), "E", HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color(0.98, 0.97, 0.93, 0.95))

	# Player Singularity point with jello squish (white in void -> black on canvas)
	var dot_col := Color(0.98, 0.98, 0.98, 1.0).lerp(Color(0.04, 0.04, 0.05, 1.0), _invert_progress)
	var dot_size := Vector2(VOID_DOT_SIZE * _squish.x, VOID_DOT_SIZE * _squish.y)
	_foreground_layer.draw_rect(Rect2(p_pos - dot_size * 0.5, dot_size), dot_col, true)


func _draw_being_of_light(target: Control, center: Vector2, pulse: float, star_col: Color) -> void:
	var glow_col := Color(1.0, 0.97, 0.88, 1.0) if _invert_progress < 0.5 else Color(0.08, 0.08, 0.1, 1.0)

	# Soft star-shaped bloom echo
	var bloom := _build_four_point_star(center, 18.0 * pulse, 22.5 * pulse, 4.2 * pulse)
	target.draw_colored_polygon(bloom, Color(glow_col.r, glow_col.g, glow_col.b, 0.18))

	# Crisp thin cardinal light rays extending past the tips
	var ray_col := Color(glow_col.r, glow_col.g, glow_col.b, 0.24)
	target.draw_line(center - Vector2(21.0 * pulse, 0.0), center + Vector2(21.0 * pulse, 0.0), ray_col, 1.0, true)
	target.draw_line(center - Vector2(0.0, 26.0 * pulse), center + Vector2(0.0, 26.0 * pulse), ray_col, 1.0, true)

	# 4 quiet slow-orbiting light motes
	for m in range(4):
		var ang := _anim_t * 0.55 + float(m) * (TAU * 0.25)
		var mote_pos := center + Vector2(cos(ang) * 19.0 * pulse, sin(ang) * 19.0 * pulse)
		var mote_alpha := 0.24 + 0.14 * sin(_anim_t * 2.1 + float(m))
		target.draw_rect(Rect2(mote_pos - Vector2(0.7, 0.7), Vector2(1.4, 1.4)), Color(glow_col.r, glow_col.g, glow_col.b, mote_alpha), true)

	# Sharp 4-point celestial star core
	var core := _build_four_point_star(center, 14.0 * pulse, 18.0 * pulse, 3.2 * pulse)
	target.draw_colored_polygon(core, star_col)


func _build_four_point_star(center: Vector2, outer_x: float, outer_y: float, inner_r: float) -> PackedVector2Array:
	var diag := inner_r * 0.7071
	return PackedVector2Array([
		center + Vector2(0.0, -outer_y),
		center + Vector2(diag, -diag),
		center + Vector2(outer_x, 0.0),
		center + Vector2(diag, diag),
		center + Vector2(0.0, outer_y),
		center + Vector2(-diag, diag),
		center + Vector2(-outer_x, 0.0),
		center + Vector2(-diag, -diag),
	])
