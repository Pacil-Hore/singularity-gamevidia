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


func _ready() -> void:
	_setup_intro_music()
	_setup_explosion_sfx()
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
	cosmic_canvas.queue_redraw()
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


func _unhandled_input(event: InputEvent) -> void:
	if _transitioning or _awaiting_choice:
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
	if _line_idx + 1 < _lines.size():
		_show_line(_line_idx + 1)
	else:
		_on_yes_pressed()


func _on_no_pressed() -> void:
	if _transitioning:
		return
	EventBus.sfx_requested.emit(&"dialogue_sfx")
	_awaiting_choice = false
	choice_row.visible = false
	continue_hint.visible = true
	speaker_label.text = "Being of Light"
	_set_body_text("Then the canvas will wait in the dark. Tell me when you are ready.")
	_line_idx = _lines.size() - 2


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
	var sz := cosmic_canvas.size
	if sz.x <= 0.0 or sz.y <= 0.0:
		sz = Vector2(480.0, 270.0)
	var bg := Color(0.04, 0.04, 0.06, 1.0).lerp(Color(0.97, 0.96, 0.93, 1.0), _invert_progress)
	cosmic_canvas.draw_rect(Rect2(Vector2.ZERO, sz), bg, true)

	# Being of Light radiance
	var being_pos := Vector2(sz.x * 0.5, sz.y * 0.36)
	var pulse := 1.0 + 0.14 * sin(_anim_t * 3.0)
	var light_col := Color(0.98, 0.97, 0.92, 1.0) if _invert_progress < 0.5 else Color(0.08, 0.08, 0.1, 1.0)
	for ring in range(3):
		var r := (18.0 + float(ring) * 14.0) * pulse
		cosmic_canvas.draw_arc(being_pos, r, 0.0, TAU, 36, Color(light_col.r, light_col.g, light_col.b, 0.25 / float(ring + 1)), 1.5, true)
	cosmic_canvas.draw_circle(being_pos, 7.0 * pulse, light_col)

	# Player Singularity point (white in void -> black on canvas after Big Bang)
	var player_pos := Vector2(sz.x * 0.5, sz.y * 0.54 + sin(_anim_t * 2.2) * 3.0)
	var dot_col := Color(0.98, 0.98, 0.98, 1.0).lerp(Color(0.04, 0.04, 0.05, 1.0), _invert_progress)
	cosmic_canvas.draw_rect(Rect2(player_pos - Vector2(6.0, 6.0), Vector2(12.0, 12.0)), dot_col, true)
