extends Node2D
## Stage coordinator tying together grid drawing, petak plots, pattern detection,
## ink economy, army deployment, battle waves, and HUD modals.

signal active_petak_changed(petak: PetakPlot)

enum Mode { WALK, DRAW, ERASE }

const InteractPromptScript := preload("res://scripts/interact_prompt.gd")
const PetakPlotScene := preload("res://scenes/world/PetakPlot.tscn")
const STAGES_PER_WORLD: int = 3
const START_WAVE_HOLD_DURATION: float = 0.75
const WORLD2_STAGE1_BONUS_INK: int = 8
const WORLD1_PREP_MUSIC_PATH := "res://assets/music/I've Got Your Back! (Intro).ogg"
const WORLD1_BATTLE_MUSIC_PATH := "res://assets/music/I've Got Your Back! (Main Loop).ogg"
const WORLD1_MUSIC_VOLUME_DB := -6.0
const TUTORIAL_MUSIC_PATH := "res://assets/music/Origins.ogg"
const WORLD2_BATTLE_MUSIC_PATH := "res://assets/music/Battle Mage.ogg"
const WORLD3_BATTLE_MUSIC_PATH := "res://assets/music/HaroldParanormalInstigatorTheme_Loopable.ogg"
const GAME_OVER_MUSIC_PATH := "res://assets/music/To Suffer a Loss (Game Over).ogg"
const VICTORY_MUSIC_PATH := "res://assets/music/Victorious.ogg"
const WORLD2_INK_BLACK: Color = Color("#111111")
const WORLD2_CRIMSON: Color = Color("#C82841")
const WORLD2_HIGHLIGHT: Color = Color("#FF4D6D")
const WORLD2_FLOOR_TINT: Color = Color("#CFC3BE")

const WORLD3_VOID_BG: Color = Color("#050508")
const WORLD3_FLOOR_BG: Color = Color("#050508")
const WORLD3_WHITE: Color = Color("#F4F1EA")
const WORLD3_CRIMSON: Color = Color("#FF4D6D")
const WORLD3_PURPLE: Color = Color("#9D4EDD")
const WORLD3_GOLD: Color = Color("#FFD166")
const COLOSSUS_JAM_DURATION: float = 7.0
const COLOSSUS_JAM_COOLDOWN: float = 5.0
const COLOSSUS_PURGE_DURATION: float = 1.2
const COLOSSUS_PURGE_INK_REWARD: int = 2

const WORLD3_OUTRO_LINES: Array[Dictionary] = [
	{"speaker": "SINGULARITY // CORE", "text": "N0... N0!! MY C0RE IS FR@CTURING—THE MOSAIC IS DISS0LVING!!"},
	{"speaker": "SINGULARITY // CORE", "text": "YOU DREW ORDER OUT OF NOTHING... EVEN IN THE DARK..."},
	{"speaker": "CANVAS RESTORED", "text": "The void collapses back into pure white paper. The Singularity is broken."},
]

@export_group("Stage")
@export var stage_def_override: StageDef
@export_file("*.tscn") var title_screen_scene: String = "res://scenes/ui/TitleScreen.tscn"

@export_group("Drawing Rules")
@export var starting_mode: Mode = Mode.WALK
@export var draw_on_move: bool = true
@export var drawn_tiles_walkable: bool = true
@export var restrict_drawing_to_petaks: bool = true
@export var draw_source_id: int = 0
@export var draw_atlas_coords: Vector2i = Vector2i.ZERO

@export_group("Grid")
@export var show_grid_dots: bool = true:
	set(value):
		show_grid_dots = value
		if is_node_ready() and grid_layer:
			grid_layer.visible = show_grid_dots

@export_group("Debug")
@export var debug_log_events: bool = true

@onready var draw_layer: TileMapLayer = $DrawLayer
@onready var error_overlay: Node2D = $ErrorOverlay
@onready var solid_layer: TileMapLayer = $SolidLayer
@onready var pattern_detector: PatternDetector = get_node_or_null("PatternDetector") as PatternDetector
@onready var rune_pattern_detector: PatternDetector = get_node_or_null("RunePatternDetector") as PatternDetector
@onready var spell_caster: SpellCaster = get_node_or_null("SpellCaster") as SpellCaster
@onready var spell_zone: SpellZoneOverlay = get_node_or_null("SpellZoneOverlay") as SpellZoneOverlay
@onready var ink_manager: InkManager = get_node_or_null("InkManager") as InkManager
@onready var buff_manager: BuffManager = get_node_or_null("BuffManager") as BuffManager
@onready var army_manager: ArmyManager = get_node_or_null("ArmyManager") as ArmyManager
@onready var edge_telegraph: EdgeTelegraph = get_node_or_null("EdgeTelegraph") as EdgeTelegraph
@onready var battle_manager: BattleManager = get_node_or_null("BattleManager") as BattleManager
@onready var manipulation_controller: ManipulationController = get_node_or_null("ManipulationController") as ManipulationController
@onready var arena_effects: ArenaEffects = get_node_or_null("ArenaEffects") as ArenaEffects
@onready var splotch_particles: CPUParticles2D = $SplotchParticles
@onready var player: Node2D = $Player
@onready var ambient_particles: CPUParticles2D = $AmbientParticles
@onready var haze_rect: ColorRect = $HazeLayer/HazeRect
@onready var grid_layer: CanvasLayer = $GridLayer
@onready var grid_dots: ColorRect = $GridLayer/GridDots
@onready var hud: CanvasLayer = $HUD

var current_mode: Mode = Mode.WALK
var active_petak: PetakPlot = null

var _arena_bounds: Rect2 = Rect2()
var _interact_prompt: Node2D
var _current_interact_target: Node2D
var _petaks: Array[PetakPlot] = []
var _inspected_army: ArmyEntity = null
var _known_patterns_by_petak: Dictionary = {}
var _suppress_pop_for_petak: Dictionary = {}
var _terrain_cells: Dictionary = {}
var _spell_ink_spent: int = 0
var _world_music_players: Array[AudioStreamPlayer] = []
var _world_music_tweens: Array = [null, null]
var _world_music_streams: Dictionary = {}
var _active_world_music_index: int = -1
var _active_world_music_path: String = ""
var _last_effective_mode: Mode = Mode.WALK
var _mouse_rune_painting: int = -1
var _mouse_rune_last_cell: Vector2i = Vector2i.ZERO
var mirror_draw_enabled: bool = false
var _tutorial_step: int = -1
var _tutorial_stage_id: StringName = &""
var _tutorial_pattern_id: StringName = &""
var _tutorial_medic_last_hp: float = -1.0
var _basics_tutorial: BasicsTutorial
var _start_wave_hold_time: float = 0.0
var _start_wave_waiting_for_release: bool = false
var _world2_recursion_layer: Node2D = null
var _world2_monolith_rects: Array[Rect2] = []
var _world2_monolith_cells: Dictionary = {}
var _world2_monolith_visuals: Array[Dictionary] = []
var _world2_burned_tiles: Array[Dictionary] = []
var _world2_fx_time: float = 0.0
var _world2_glitch_material: ShaderMaterial = null
var _world2_glitch_countdown: float = 0.0
var _world2_glitch_remaining: float = 0.0
var _world3_void_layer: Node2D = null
var _world3_monolith_visuals: Array[Dictionary] = []
var _world3_mosaic_tiles: Array[Dictionary] = []
var _world3_micro_particles: Array[Dictionary] = []
var _world3_fx_time: float = 0.0
var _world3_glitch_material: ShaderMaterial = null
var _world3_glitch_countdown: float = 0.0
var _world3_glitch_remaining: float = 0.0
var _world3_extra_pixel_cost: int = 0
var _world3_jammed_petak: PetakPlot = null
var _colossus_alive: bool = false
var _colossus_jam_timer: float = 0.0
var _colossus_jam_cooldown: float = 0.0
var _colossus_last_jammed_petak: PetakPlot = null
var _colossus_purge_progress: float = 0.0


func _ready() -> void:
	var root := get_tree().root
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	root.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_EXPAND

	if grid_dots.material is ShaderMaterial:
		(grid_dots.material as ShaderMaterial).set_shader_parameter("tile_size", float(GameConfig.TILE_SIZE))
	grid_layer.visible = show_grid_dots

	if EventBus != null:
		EventBus.log_to_console = debug_log_events

	_arena_bounds = _compute_arena_bounds()
	var active_stage := _resolve_active_stage()

	player.walk_check = can_walk
	player.black_tile_check = is_drawn_tile
	player.snap_to_cell(active_stage.player_spawn_cell if active_stage != null else draw_layer.local_to_map(player.position))
	player.stepped_onto.connect(_on_player_stepped_onto)
	player.action_requested.connect(_on_player_action_requested)

	if arena_effects != null:
		arena_effects.setup(player, ambient_particles, splotch_particles, haze_rect, self)

	if _arena_bounds.size != Vector2.ZERO:
		var frame := ArenaFrame.new()
		frame.name = "ArenaFrame"
		add_child(frame)
		frame.setup(_arena_bounds)

	_connect_hud()
	_init_petaks(active_stage)
	var ready_world_index: int = get_effective_world_index(active_stage)
	if ready_world_index == 2 and (active_stage == null or not active_stage.is_tutorial):
		_build_world2_recursion_layer()
	elif ready_world_index == 3 and (active_stage == null or not active_stage.is_tutorial):
		_build_world3_void_layer()

	if pattern_detector != null:
		_sync_tracked_subpixel_patterns(false)
		pattern_detector.scan_completed.connect(_on_pattern_scan_completed)

	if army_manager != null:
		army_manager.arena_bounds = _arena_bounds
		army_manager.solid_cell_check = func(world_pos: Vector2) -> bool:
			var cell: Vector2i = draw_layer.local_to_map(draw_layer.to_local(world_pos))
			if solid_layer.get_cell_source_id(cell) != -1:
				return true
			return _is_world_pos_in_monolith(world_pos)

	if manipulation_controller != null:
		manipulation_controller.setup(
			player, army_manager, _petaks,
			func() -> bool: return battle_manager == null or battle_manager.is_prep_or_inter_wave()
		)
		manipulation_controller.recall_requested.connect(_on_lasso_recall_requested)

	var is_tutorial_stage: bool = active_stage != null and active_stage.is_tutorial
	var effective_world_index: int = get_effective_world_index(active_stage)
	if RunState != null:
		RunState.stage_start_ink_snapshot = RunState.run_ink
		RunState.stage_start_win_count_snapshot = RunState.win_count
		RunState.stage_start_world_index_snapshot = RunState.current_world_index

	if ink_manager != null:
		if active_stage != null:
			var carry: int = RunState.run_ink if RunState != null else 0
			var total_starting_ink: int = carry + active_stage.starting_ink
			if not is_tutorial_stage and RunState != null and RunState.dev_starting_ink_override > 0:
				total_starting_ink = maxi(total_starting_ink, RunState.dev_starting_ink_override)
			elif not is_tutorial_stage and effective_world_index >= 2 and active_stage.stage_index == 1:
				total_starting_ink += WORLD2_STAGE1_BONUS_INK
			ink_manager.reset(total_starting_ink)
		hud.set_ink(ink_manager.ink)
	if hud != null and RunState != null:
		hud.set_world_header(effective_world_index)
		hud.apply_world_theme(effective_world_index)

	if player.has_signal("hp_changed"):
		player.hp_changed.connect(func(cur: float, mx: float) -> void: hud.set_player_hp(cur, mx))
		hud.set_player_hp(player.current_hp, player.max_hp)

	if battle_manager != null:
		battle_manager.phase_changed.connect(_on_battle_phase_changed)
		battle_manager.wave_updated.connect(_on_battle_wave_updated)
		battle_manager.setup(active_stage, solid_layer, ink_manager, player, edge_telegraph, self, buff_manager)

	if spell_caster != null:
		spell_caster.setup(rune_pattern_detector, ink_manager, draw_layer, player, self, _consume_terrain_cells)
		spell_caster.cooldowns_updated.connect(func(cds: Dictionary) -> void:
			var is_battle := battle_manager != null and battle_manager.current_phase == BattleManager.Phase.BATTLE
			var rec_id := spell_zone.recognized_spell.id if (spell_zone != null and spell_zone.is_active and spell_zone.recognized_spell != null) else &""
			hud.set_battle_spells_visible(is_battle, cds, rec_id)
		)

	if buff_manager != null:
		buff_manager.buffs_changed.connect(_on_buffs_changed)
		buff_manager.petak_expansion_applied.connect(_on_petak_expansion_applied)

	_set_mode(starting_mode)
	_update_active_petak(player.grid_cell)
	_refresh_stat_preview()
	if RunState != null and RunState.pending_big_bang_inversion:
		RunState.pending_big_bang_inversion = false
		if arena_effects != null:
			arena_effects.play_palette_inversion(0.85)
	if active_stage != null and active_stage.is_tutorial:
		_tutorial_stage_id = active_stage.id
		if EventBus != null and _tutorial_stage_id == &"tutorial_01":
			EventBus.army_lassoed.connect(_on_tutorial_army_lassoed)
		if _tutorial_stage_id == &"tutorial_02":
			if spell_caster != null:
				spell_caster.spell_cast.connect(_on_tutorial_spell_cast)
		if _tutorial_stage_id == &"tutorial_03" and EventBus != null:
			EventBus.armies_tethered.connect(_on_tutorial_armies_tethered)
		if _tutorial_stage_id == &"tutorial_basics":
			# L-08: the step-by-step tutorial drives its own dialogue and checklist.
			_basics_tutorial = BasicsTutorial.new()
			_basics_tutorial.name = "BasicsTutorial"
			add_child(_basics_tutorial)
			_basics_tutorial.setup(self)
		else:
			_start_simple_tutorial()
	elif active_stage != null:
		call_deferred("_maybe_show_advisor_prompt", active_stage)

	_interact_prompt = get_node_or_null("InteractPrompt") as Node2D
	if _interact_prompt == null:
		_interact_prompt = InteractPromptScript.new()
		_interact_prompt.name = "InteractPrompt"
		add_child(_interact_prompt)


func _process(delta: float) -> void:
	_update_start_wave_hold(delta)
	_update_world2_effects(delta)
	_update_world3_effects(delta)
	_update_colossus_jam_cycle(delta)
	if _get_effective_mode() != _last_effective_mode:
		_sync_battle_slowdown()
	_update_interact_prompt()
	_update_army_inspect()
	_update_simple_tutorial()
	_update_objectives()


func _update_start_wave_hold(delta: float) -> void:
	var enter_pressed := _is_enter_key_pressed()
	if not enter_pressed:
		_start_wave_waiting_for_release = false

	var in_prep: bool = battle_manager != null and battle_manager.is_prep_or_inter_wave()
	var modal_open: bool = hud == null or hud.is_blocking_modal_open()
	var deployable_petak := _get_deployable_petak_under_player()
	if enter_pressed and (not in_prep or modal_open or deployable_petak != null):
		_start_wave_waiting_for_release = true

	if (
		not enter_pressed
		or not in_prep
		or modal_open
		or deployable_petak != null
		or _start_wave_waiting_for_release
	):
		_start_wave_hold_time = 0.0
		if hud != null:
			hud.reset_wave_start_hold()
		return

	_start_wave_hold_time += delta
	hud.set_wave_start_hold_progress(_start_wave_hold_time / START_WAVE_HOLD_DURATION)
	if _start_wave_hold_time < START_WAVE_HOLD_DURATION:
		return

	_start_wave_hold_time = 0.0
	_start_wave_waiting_for_release = true
	hud.reset_wave_start_hold()
	if EventBus != null:
		EventBus.sfx_requested.emit(&"wave_start")
	if get_effective_world_index() == 3:
		_open_world3_roulette()
	else:
		battle_manager.start_next_wave()


func _is_enter_key_pressed() -> bool:
	return Input.is_key_pressed(KEY_ENTER) or Input.is_key_pressed(KEY_KP_ENTER)


func _block_wave_hold_until_enter_release() -> void:
	if not _is_enter_key_pressed():
		return
	_start_wave_waiting_for_release = true
	_start_wave_hold_time = 0.0
	if hud != null:
		hud.reset_wave_start_hold()


func _get_deployable_petak_under_player() -> PetakPlot:
	if player == null or army_manager == null:
		return null
	var petak: PetakPlot = find_petak_at_cell(player.grid_cell)
	if petak == null or petak.is_jammed or army_manager.has_deployed_army(petak.petak_id):
		return null
	return petak if not petak.get_drawn_local_cells().is_empty() else null


## L-07: rebuilds the HUD checklist from game state, so it stays right whatever
## order the player does things in. The HUD only redraws when it changes.
func _update_objectives() -> void:
	if hud == null:
		return
	var phase := battle_manager.current_phase if battle_manager != null else BattleManager.Phase.PREP
	var items: Array = []
	if _basics_tutorial != null:
		items = _basics_tutorial.get_objective_items()
		if phase == BattleManager.Phase.BATTLE:
			var enemies_left := battle_manager._active_enemies.size() + battle_manager._pending_spawns.size()
			items.append({"text": "Enemies left: %d" % enemies_left, "note": true})
		hud.set_objectives(items if phase != BattleManager.Phase.VICTORY and phase != BattleManager.Phase.DEFEAT else [])
		return
	var effective_world: int = get_effective_world_index()
	var is_world2: bool = effective_world == 2
	var is_world3: bool = effective_world == 3
	match phase:
		BattleManager.Phase.PREP:
			var has_army: bool = army_manager != null and not army_manager.get_all_deployed_armies().is_empty()
			var has_drawn: bool = has_army
			for petak: PetakPlot in _petaks:
				if is_instance_valid(petak) and not petak.get_drawn_local_cells().is_empty():
					has_drawn = true
					break
			var draw_txt: String = "DR@W WHITE PIXELS IN THE V0ID" if is_world3 else ("Dr@w an army in a pl0t" if is_world2 else "Draw an army in a plot")
			var deploy_txt: String = "DEPL0Y: ENT3R IN THE PL0T" if is_world3 else ("Depl0y it: Ent3r in the pl0t" if is_world2 else "Deploy it: Enter in the plot")
			var start_txt: String = "H0LD ENT3R TO START W@VE" if is_world3 else ("H0ld Ent3r to St@rt W@ve" if is_world2 else "Hold Enter to Start Wave")
			items.append({"text": draw_txt, "done": has_drawn})
			items.append({"text": deploy_txt, "done": has_army})
			if battle_manager != null:
				items.append({"text": start_txt, "done": false})
		BattleManager.Phase.BATTLE:
			var left: int = battle_manager._active_enemies.size() + battle_manager._pending_spawns.size()
			var defeat_fmt: String = "ER@SE THE SW@RM (%d LEFT)" if is_world3 else ("D3feat the sw@rm (%d left)" if is_world2 else "Defeat the wave (%d left)")
			var controls_txt: String = "L L@SSO, T T3THER, P RUN3 GRID" if is_world3 else ("L l@sso, T t3ther, P run3 grid" if is_world2 else "L lasso, T tether, P rune grid")
			items.append({"text": defeat_fmt % left, "done": false})
			items.append({"text": controls_txt, "note": true})
		BattleManager.Phase.INTER_WAVE:
			var fix_txt: String = "REBU1LD YOUR WHITE SHAPES" if is_world3 else ("F1x or redepl0y your broken units" if is_world2 else "Fix or redeploy your armies")
			var next_fmt: String = "H0LD ENT3R TO START W@VE (%d/%d)" if is_world3 else ("H0ld Ent3r to St@rt W@ve (%d/%d)" if is_world2 else "Hold Enter to Start Wave (%d/%d)")
			items.append({"text": fix_txt, "note": true})
			items.append({"text": next_fmt % [battle_manager.current_wave_idx + 1, battle_manager.get_total_waves()], "done": false})
	hud.set_objectives(items)


func _start_simple_tutorial() -> void:
	_tutorial_step = 0
	var opening := "Welcome! Move to the Striker plot and draw at least one pixel with 2 or Space."
	if _tutorial_stage_id == &"tutorial_02":
		opening = "Welcome to Buffs & Tactics! Draw and deploy a Striker first, then a Guardian. The Guardian needs a host to protect."
	elif _tutorial_stage_id == &"tutorial_03":
		opening = "Welcome to Medic & Tether! Draw and deploy a Striker and a Medic. Try drawing several Striker pixels so it has enough HP."
	call_deferred("_show_tutorial_message", opening)


func _update_simple_tutorial() -> void:
	if _tutorial_stage_id == &"tutorial_02":
		_update_tactics_tutorial()
		return
	if _tutorial_stage_id == &"tutorial_03":
		_update_medic_tutorial()
		return
	if _tutorial_step < 0 or _tutorial_step >= 4:
		return
	match _tutorial_step:
		0:
			for petak: PetakPlot in _petaks:
				if petak.petak_id == &"army_1" and not petak.get_drawn_local_cells().is_empty():
					_tutorial_step = 1
					_show_tutorial_message("Each pixel adds HP to your Striker, and edge pixels add ATK. Draw more pixels to make it stronger, then press Enter to deploy.")
					return
		1:
			if army_manager != null and army_manager.has_deployed_army(&"army_1"):
				_tutorial_step = 2
				_show_tutorial_message("Your army is ready. Hold Enter to start the wave.")
		2:
			if battle_manager != null and battle_manager.current_phase == BattleManager.Phase.BATTLE:
				_tutorial_step = 3
				_show_tutorial_message("Move close to your Striker and press L to grab it with the lasso.")


func _update_tactics_tutorial() -> void:
	if _tutorial_step < 0 or _tutorial_step >= 7:
		return
	match _tutorial_step:
		0:
			if army_manager != null and army_manager.has_deployed_army(&"army_1") and army_manager.has_deployed_army(&"army_2"):
				_tutorial_step = 1
				_show_tutorial_message("The Guardian is tethered to your Striker and absorbs damage for nearby allies. Hold Enter when ready.")
		1:
			if battle_manager != null and battle_manager.current_phase == BattleManager.Phase.BATTLE:
				_tutorial_step = 2
				_show_tutorial_message("Press P to open the Spell Zone. Draw a spell pattern shown on the HUD, then press Enter to cast. The green Neutral Zone reduces damage for everyone inside.")
		3:
			if battle_manager != null and battle_manager.current_phase == BattleManager.Phase.INTER_WAVE:
				_tutorial_step = 4
				_show_tutorial_message("Open the Buff Shop and buy a pattern buff (its card shows the shape). Global buffs won't advance this lesson.")
		5:
			if _tutorial_pattern_id != &"" and army_manager != null:
				var striker := army_manager.get_deployed_army(&"army_1")
				if striker != null and striker.active_patterns.has(_tutorial_pattern_id):
					_tutorial_step = 6
					_show_tutorial_message("Pattern activated! The matching shape now applies its buff to your Striker. Hold Enter to try it.")
		6:
			if battle_manager != null and battle_manager.current_phase == BattleManager.Phase.BATTLE:
				_tutorial_step = 7
				_show_tutorial_message("Your Striker, Guardian, spells, and pattern buff are ready. Team tactics tutorial complete!")


func _on_tutorial_spell_cast(spell: SpellDef, _world_pos: Vector2) -> void:
	if _tutorial_stage_id != &"tutorial_02" or _tutorial_step != 2:
		return
	_tutorial_step = 3
	var effect_text := ""
	match spell.effect_type:
		SpellDef.EffectType.HEAL_ALLIES_AND_PLAYER:
			effect_text = "Healing spells restore HP to you and allies inside the circle."
		SpellDef.EffectType.SPEED_BOOST:
			effect_text = "Speed spells temporarily speed up you and allies inside the circle."
		SpellDef.EffectType.BARRICADE:
			effect_text = "This spell creates a temporary barricade that blocks enemies."
		SpellDef.EffectType.SHOCKWAVE_BLAST:
			effect_text = "Ink Blast deals AoE damage, knocks enemies back, and stuns them."
	_show_tutorial_message("%s Finish the wave; the Buff Shop opens between waves." % effect_text)


func _on_tutorial_armies_tethered(army_a: StringName, army_b: StringName) -> void:
	if _tutorial_stage_id != &"tutorial_03" or _tutorial_step != 4:
		return
	if not ((army_a == &"army_1" and army_b == &"army_3") or (army_a == &"army_3" and army_b == &"army_1")):
		return
	_tutorial_step = 1
	_show_tutorial_message("Tether linked! The link keeps the armies close. The Medic heals nearby allies over time. Hold Enter and watch the Striker recover HP.")


func _update_medic_tutorial() -> void:
	if _tutorial_step < 0 or _tutorial_step >= 4:
		return
	match _tutorial_step:
		0:
			if army_manager != null and army_manager.has_deployed_army(&"army_1") and army_manager.has_deployed_army(&"army_3"):
				_show_tutorial_message("Press T near the Striker, then move near the Medic and press T again to tether them.")
				_tutorial_step = 4
		1:
			if battle_manager != null and battle_manager.current_phase == BattleManager.Phase.BATTLE:
				var battle_striker := army_manager.get_deployed_army(&"army_1") if army_manager != null else null
				if battle_striker != null:
					_tutorial_step = 2
					_tutorial_medic_last_hp = battle_striker.current_hp
					battle_striker.damaged.connect(_on_tutorial_medic_striker_damaged, CONNECT_ONE_SHOT)
		2:
			var healing_striker := army_manager.get_deployed_army(&"army_1") if army_manager != null else null
			if healing_striker != null and _tutorial_medic_last_hp >= 0.0:
				if healing_striker.current_hp > _tutorial_medic_last_hp + 0.01:
					_tutorial_step = 3
					_show_tutorial_message("The Medic restored your Striker's HP. Keep allies inside its healing aura during battle!")
				else:
					_tutorial_medic_last_hp = healing_striker.current_hp


func _on_tutorial_medic_striker_damaged(_army: ArmyEntity, _amount: float) -> void:
	if _tutorial_stage_id == &"tutorial_03" and _tutorial_step == 2:
		_tutorial_medic_last_hp = _army.current_hp


func _on_tutorial_army_lassoed(_army_id: StringName) -> void:
	if _tutorial_step != 3:
		return
	_tutorial_step = 4
	_show_tutorial_message("The lasso lets you pull your army into a better position. Move to guide it, then press L again to release it and let it slide.")


func _show_tutorial_message(message: String) -> void:
	if hud != null:
		hud.show_dialogue("Tutorial", message)


func _on_tutorial_stages_pressed() -> void:
	if RunState != null:
		RunState.reset_run()
		RunState.open_tutorial_list_on_title = true
	await SceneTransition.change_scene_to_file(title_screen_scene)


func _unhandled_input(event: InputEvent) -> void:
	var controls_free: bool = not bool(player.get("controls_locked"))
	var mb := event as InputEventMouseButton
	var toggle_zone := event.is_action_pressed("spell_zone") or (mb != null and mb.pressed and mb.button_index == MOUSE_BUTTON_RIGHT)
	if toggle_zone and controls_free:
		if spell_zone != null and spell_zone.is_active:
			_cancel_spell_zone(true)
		elif battle_manager == null or battle_manager.current_phase == BattleManager.Phase.BATTLE:
			_activate_spell_zone()
		else:
			if EventBus != null:
				EventBus.sfx_requested.emit(&"error_denied")
			FloatingText.spawn(self, player.global_position + Vector2(0.0, -24.0), "Runes only in Battle!", Color(0.55, 0.25, 0.1, 1.0))
		get_viewport().set_input_as_handled()
		return
	if mb != null and mb.button_index == MOUSE_BUTTON_LEFT and controls_free and spell_zone != null and spell_zone.is_active:
		if mb.pressed:
			var m_cell := draw_layer.local_to_map(draw_layer.to_local(get_global_mouse_position()))
			if spell_zone.contains_cell(m_cell):
				_mouse_rune_painting = Mode.ERASE if is_drawn_tile(m_cell) else Mode.DRAW
				_mouse_rune_last_cell = m_cell
				_apply_mode_to_cell(m_cell, _mouse_rune_painting)
				get_viewport().set_input_as_handled()
		else:
			_mouse_rune_painting = -1
		return
	var mm := event as InputEventMouseMotion
	if mm != null and _mouse_rune_painting != -1 and (mm.button_mask & MOUSE_BUTTON_MASK_LEFT) != 0 and controls_free and spell_zone != null and spell_zone.is_active:
		var drag_cell := draw_layer.local_to_map(draw_layer.to_local(get_global_mouse_position()))
		if drag_cell != _mouse_rune_last_cell:
			# Motion events arrive sparsely (esp. on web); paint every cell the cursor
			# crossed since the last event, not just the one it landed on.
			for c: Vector2i in ShapeUtils.line_cells(_mouse_rune_last_cell, drag_cell):
				if c != _mouse_rune_last_cell and spell_zone.contains_cell(c):
					_apply_mode_to_cell(c, _mouse_rune_painting)
			_mouse_rune_last_cell = drag_cell
			get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("deploy") and Input.is_action_just_pressed("deploy") and controls_free:
		var deployable_petak := _get_deployable_petak_under_player()
		if spell_zone != null and spell_zone.is_active:
			_try_cast_from_spell_zone()
		else:
			_try_deploy_active_petak()
			if (
				deployable_petak != null
				and army_manager != null
				and army_manager.has_deployed_army(deployable_petak.petak_id)
			):
				_start_wave_waiting_for_release = true
		_start_wave_hold_time = 0.0
		if hud != null:
			hud.reset_wave_start_hold()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("lasso") and controls_free:
		if manipulation_controller != null:
			manipulation_controller.toggle_lasso()
			get_viewport().set_input_as_handled()
	elif event.is_action_pressed("tether") and controls_free:
		if manipulation_controller != null:
			manipulation_controller.toggle_tether()
			get_viewport().set_input_as_handled()
	elif event.is_action_pressed("interact") and controls_free:
		if _inspected_army != null and (_current_interact_target == null or _inspected_army == _current_interact_target):
			_inspected_army = null
			_refresh_stat_preview()
			get_viewport().set_input_as_handled()
		elif _current_interact_target is ArmyEntity:
			_inspected_army = _current_interact_target as ArmyEntity
			_refresh_stat_preview()
			get_viewport().set_input_as_handled()
	elif event.is_action_pressed("mode_walk") and controls_free:
		_set_mode(Mode.WALK)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("mode_draw") and controls_free:
		_set_mode(Mode.DRAW)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("mode_erase") and controls_free:
		_set_mode(Mode.ERASE)
		get_viewport().set_input_as_handled()
	elif (
		event.is_action_pressed("draw_action")
		or event.is_action_released("draw_action")
		or event.is_action_pressed("erase_action")
		or event.is_action_released("erase_action")
	):
		_sync_battle_slowdown()
	elif event.is_action_pressed("toggle_grid"):
		show_grid_dots = not show_grid_dots
	elif event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_M and controls_free:
		mirror_draw_enabled = not mirror_draw_enabled
		var m_msg := "Mirror Draw: ON" if mirror_draw_enabled else "Mirror Draw: OFF"
		FloatingText.spawn(self, player.global_position + Vector2(0.0, -24.0), m_msg, Color(0.18, 0.35, 0.65, 1.0))
		_refresh_stat_preview()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("zoom_in") and arena_effects != null:
		arena_effects.zoom_in()
	elif event.is_action_pressed("zoom_out") and arena_effects != null:
		arena_effects.zoom_out()


func can_walk(cell: Vector2i) -> bool:
	if solid_layer.get_cell_source_id(cell) != -1:
		return false
	if _world2_monolith_cells.has(cell):
		return false
	if draw_layer.get_cell_source_id(cell) != -1:
		return drawn_tiles_walkable
	return true


func can_draw(cell: Vector2i) -> bool:
	if solid_layer.get_cell_source_id(cell) != -1 or _world2_monolith_cells.has(cell) or draw_layer.get_cell_source_id(cell) != -1:
		return false
	if not restrict_drawing_to_petaks:
		return true
	var petak := find_petak_at_cell(cell)
	if petak != null:
		if army_manager != null and army_manager.has_deployed_army(petak.petak_id):
			return false
		return petak.can_draw_world_cell(cell)
	return (
		(battle_manager == null or battle_manager.current_phase == BattleManager.Phase.BATTLE)
		and spell_zone != null and spell_zone.is_active and spell_zone.contains_cell(cell)
	)


func is_drawn_tile(cell: Vector2i) -> bool:
	return draw_layer.get_cell_source_id(cell) != -1


func can_erase(cell: Vector2i) -> bool:
	if solid_layer.get_cell_source_id(cell) != -1 or draw_layer.get_cell_source_id(cell) == -1:
		return false
	if not restrict_drawing_to_petaks:
		return true
	var petak := find_petak_at_cell(cell)
	if petak != null:
		return petak.can_erase_world_cell(cell)
	return _terrain_cells.has(cell) and spell_zone != null and spell_zone.is_active and spell_zone.contains_cell(cell)


func find_petak_at_cell(cell: Vector2i) -> PetakPlot:
	for petak: PetakPlot in _petaks:
		if is_instance_valid(petak) and petak.contains_world_cell(cell):
			return petak
	return null


func find_petak_by_id(petak_id: StringName) -> PetakPlot:
	for petak: PetakPlot in _petaks:
		if is_instance_valid(petak) and petak.petak_id == petak_id:
			return petak
	return null


func _connect_hud() -> void:
	if hud == null:
		return
	hud.dialogue_opened.connect(func() -> void:
		player.controls_locked = true
		_sync_battle_slowdown()
	)
	hud.dialogue_closed.connect(func() -> void:
		_block_wave_hold_until_enter_release()
		call_deferred("_sync_player_controls_lock")
		call_deferred("_sync_battle_slowdown")
	)
	hud.modal_opened.connect(func() -> void:
		player.controls_locked = true
		_sync_battle_slowdown()
	)
	hud.modal_closed.connect(func() -> void:
		_block_wave_hold_until_enter_release()
		call_deferred("_sync_player_controls_lock")
		call_deferred("_sync_battle_slowdown")
	)
	hud.pause_state_changed.connect(func(is_paused: bool) -> void:
		_start_wave_hold_time = 0.0
		if is_paused:
			_start_wave_waiting_for_release = true
		hud.reset_wave_start_hold()
	)
	hud.mode_selected.connect(func(mode_index: int) -> void:
		if not bool(player.get("controls_locked")) and mode_index >= 0 and mode_index <= Mode.ERASE:
			_set_mode(mode_index as Mode)
	)
	hud.deploy_pressed.connect(_try_deploy_active_petak)
	hud.army_recall_requested.connect(_on_army_recall_requested)
	hud.army_recycle_confirmed.connect(_on_army_recycle_confirmed)
	hud.retry_pressed.connect(_on_retry_pressed)
	hud.next_stage_pressed.connect(_on_next_stage_pressed)
	hud.title_screen_pressed.connect(_on_title_screen_pressed)
	hud.tutorial_stages_pressed.connect(_on_tutorial_stages_pressed)
	hud.buff_purchase_requested.connect(_on_buff_purchase_requested)
	hud.buff_shop_closed.connect(_refresh_stat_preview)
	hud.repair_scars_requested.connect(_on_repair_scars_requested)
	hud.roulette_completed.connect(_on_hud_roulette_completed)
	hud.is_spell_zone_active = func() -> bool: return spell_zone != null and spell_zone.is_active
	hud.cancel_spell_zone_requested.connect(func() -> void: _cancel_spell_zone(true))


func _sync_player_controls_lock() -> void:
	if player == null:
		return
	var is_dead: bool = float(player.get("current_hp")) <= 0.0
	var modal_blocking: bool = hud != null and hud.is_blocking_modal_open()
	player.controls_locked = modal_blocking or is_dead


func get_uncommitted_spell_ink() -> int:
	return _spell_ink_spent


func get_effective_world_index(stage: StageDef = null) -> int:
	var resolved_stage: StageDef = stage if stage != null else _resolve_active_stage()
	if resolved_stage != null and resolved_stage.is_tutorial:
		return 1
	return RunState.current_world_index if RunState != null else 1


func on_slam_or_rune_kill(world_pos: Vector2) -> void:
	if buff_manager == null or not buff_manager.has_special_buff(BuffManager.WORLD2_BUFF_SLAM_VAMPIRISM):
		return
	if ink_manager != null:
		ink_manager.add(2)
	var healed_army: bool = false
	if army_manager != null:
		var best_army: ArmyEntity = null
		var best_dist: float = INF
		var armies: Array[ArmyEntity] = army_manager.get_all_deployed_armies()
		for army: ArmyEntity in armies:
			if not is_instance_valid(army) or army.current_hp <= 0.0:
				continue
			var needs_repair: bool = (not army.scar_cells.is_empty()) or army.current_hp < army.max_hp
			if not needs_repair:
				continue
			var dist: float = army.global_position.distance_to(world_pos)
			if dist < best_dist:
				best_dist = dist
				best_army = army
		if best_army != null and best_army.restore_one_damaged_pixel():
			healed_army = true
			if pattern_detector != null:
				best_army.active_patterns = pattern_detector.scan_cells(best_army.army_id, best_army.local_cells)
			var rid: StringName = best_army.role_def.id if best_army.role_def != null else &""
			best_army.reapply_modifiers(buff_manager.get_modifiers_for_army(rid, best_army.active_patterns))
			_refresh_stat_preview()
	var msg: String = "+2 Ink  +1px" if healed_army else "+2 Ink (Vamp)"
	FloatingText.spawn(self, world_pos + Vector2(0.0, -30.0), msg, Color(0.12, 0.55, 0.25, 1.0))


func _open_world3_roulette() -> void:
	if hud == null or battle_manager == null or not battle_manager.is_prep_or_inter_wave():
		return
	var stage_idx: int = RunState.current_stage_index if RunState != null else 1
	var roll: int = _roll_world3_d10(stage_idx)
	var law_id: StringName = &""
	if stage_idx == 2:
		var laws: Array[StringName] = [&"gravity_well", &"hyper_lasso", &"glass_singularity"]
		law_id = laws[randi() % laws.size()]
	hud.open_world3_roulette(roll, law_id, stage_idx)


func _roll_world3_d10(stage_idx: int) -> int:
	if stage_idx >= 3:
		if randf() < 0.70:
			var extremes: Array[int] = [1, 2, 9, 10]
			return extremes[randi() % extremes.size()]
		var mids: Array[int] = [3, 4, 5, 6, 7, 8]
		return mids[randi() % mids.size()]
	return randi_range(1, 10)


func _on_hud_roulette_completed(roll: int, law_id: StringName, is_jackpot: bool) -> void:
	if battle_manager == null or not battle_manager.is_prep_or_inter_wave():
		return
	var t: float = float(roll - 1) / 9.0
	var enemy_speed_mult: float = 0.55 + 1.85 * pow(t, 1.25)
	var enemy_attack_mult: float = 0.65 + 1.95 * pow(1.0 - t, 1.25)
	var enemy_hp_mult: float = 1.45 - 0.65 * t

	if is_jackpot and ink_manager != null:
		ink_manager.add(4)
		if player != null:
			FloatingText.spawn(self, player.global_position + Vector2(0.0, -32.0), "OVERLOAD JACKPOT: +4 INK", WORLD3_GOLD)

	battle_manager.set_world3_wave_modifiers(enemy_speed_mult, enemy_attack_mult, enemy_hp_mult, law_id)
	_world3_extra_pixel_cost = 1 if law_id == &"hyper_lasso" else 0
	if manipulation_controller != null:
		manipulation_controller.set_hyper_lasso_active(law_id == &"hyper_lasso")

	if hud != null:
		var badge_text: String = "D10:[%d] %.2fx SPD / %.2fx ATK" % [roll, enemy_speed_mult, enemy_attack_mult]
		if law_id == &"gravity_well":
			badge_text += " | GRAVITY WELL"
		elif law_id == &"hyper_lasso":
			badge_text += " | HYPER-LASSO"
		elif law_id == &"glass_singularity":
			badge_text += " | GLASS 1.5x"
		hud.set_roulette_badge(badge_text)

	battle_manager.start_next_wave()


func sync_colossus_plot_jam(active: bool) -> void:
	if not active:
		_colossus_alive = false
		_colossus_jam_timer = 0.0
		_colossus_jam_cooldown = 0.0
		_colossus_purge_progress = 0.0
		if _world3_jammed_petak != null and is_instance_valid(_world3_jammed_petak):
			_world3_jammed_petak.set_jammed(false)
			_world3_jammed_petak.set_purge_progress(0.0)
		_world3_jammed_petak = null
		for petak: PetakPlot in _petaks:
			if is_instance_valid(petak) and petak.is_jammed:
				petak.set_jammed(false)
				petak.set_purge_progress(0.0)
		return
	if _colossus_alive:
		return
	_colossus_alive = true
	_colossus_jam_cooldown = 0.0
	_colossus_purge_progress = 0.0
	_pick_and_jam_next_petak()


func _pick_and_jam_next_petak() -> void:
	var candidates: Array[PetakPlot] = []
	for petak: PetakPlot in _petaks:
		if is_instance_valid(petak):
			candidates.append(petak)
	if candidates.is_empty():
		return
	var filtered: Array[PetakPlot] = []
	if candidates.size() > 1 and _colossus_last_jammed_petak != null:
		for petak: PetakPlot in candidates:
			if petak != _colossus_last_jammed_petak:
				filtered.append(petak)
	var pool: Array[PetakPlot] = filtered if not filtered.is_empty() else candidates
	var chosen: PetakPlot = pool[randi() % pool.size()]
	_world3_jammed_petak = chosen
	_colossus_last_jammed_petak = chosen
	_colossus_jam_timer = COLOSSUS_JAM_DURATION
	_colossus_purge_progress = 0.0
	chosen.set_jammed(true)
	chosen.set_purge_progress(0.0)
	FloatingText.spawn(self, chosen.get_world_center() + Vector2(0.0, -28.0), "PLOT JAMMED!", WORLD3_PURPLE)


func _update_colossus_jam_cycle(delta: float) -> void:
	if not _colossus_alive:
		return
	if _world3_jammed_petak != null and is_instance_valid(_world3_jammed_petak):
		var controls_free: bool = player != null and not bool(player.get("controls_locked"))
		var on_jammed_plot: bool = player != null and _world3_jammed_petak.contains_world_cell(player.grid_cell)
		var holding_erase_key: bool = Input.is_action_pressed("erase_action")
		var holding_erase_mode: bool = (
			current_mode == Mode.ERASE
			and (Input.is_action_pressed("draw_action") or Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT))
		)
		var is_purging: bool = controls_free and on_jammed_plot and (holding_erase_key or holding_erase_mode)
		if is_purging:
			_colossus_purge_progress += delta
			_world3_jammed_petak.set_purge_progress(clampf(_colossus_purge_progress / COLOSSUS_PURGE_DURATION, 0.0, 1.0))
			if _colossus_purge_progress >= COLOSSUS_PURGE_DURATION:
				var cleared_pos: Vector2 = _world3_jammed_petak.get_world_center()
				_world3_jammed_petak.set_jammed(false)
				_world3_jammed_petak.set_purge_progress(0.0)
				_world3_jammed_petak = null
				_colossus_purge_progress = 0.0
				_colossus_jam_timer = 0.0
				_colossus_jam_cooldown = COLOSSUS_JAM_COOLDOWN
				if ink_manager != null:
					ink_manager.add(COLOSSUS_PURGE_INK_REWARD)
				FloatingText.spawn(self, cleared_pos + Vector2(0.0, -30.0), "PURGED! +2 INK", WORLD3_GOLD)
				if EventBus != null:
					EventBus.sfx_requested.emit(&"deploy")
				return
		elif _colossus_purge_progress > 0.0:
			_colossus_purge_progress = maxf(0.0, _colossus_purge_progress - delta * 2.5)
			_world3_jammed_petak.set_purge_progress(clampf(_colossus_purge_progress / COLOSSUS_PURGE_DURATION, 0.0, 1.0))

		_colossus_jam_timer -= delta
		if _colossus_jam_timer <= 0.0:
			_world3_jammed_petak.set_jammed(false)
			_world3_jammed_petak.set_purge_progress(0.0)
			_world3_jammed_petak = null
			_colossus_purge_progress = 0.0
			_colossus_jam_cooldown = COLOSSUS_JAM_COOLDOWN
		return

	_colossus_jam_cooldown -= delta
	if _colossus_jam_cooldown <= 0.0:
		_pick_and_jam_next_petak()


func _on_player_stepped_onto(cell: Vector2i) -> void:
	if spell_zone != null and spell_zone.is_active and not spell_zone.contains_cell(cell):
		_cancel_spell_zone(true)
	_update_active_petak(cell)
	if draw_on_move:
		_apply_mode_to_cell(cell, _get_effective_mode())


func _on_player_action_requested(cell: Vector2i) -> void:
	_apply_mode_to_cell(cell, _get_effective_mode())


func _apply_mode_to_cell(cell: Vector2i, mode_override: Mode = current_mode) -> void:
	var petak := find_petak_at_cell(cell)
	var changed := _apply_single_cell_mode(cell, mode_override, petak)
	if mirror_draw_enabled and petak != null and (mode_override == Mode.DRAW or mode_override == Mode.ERASE):
		var mirror_cell := petak.get_mirror_world_cell(cell)
		if mirror_cell != cell and petak.contains_world_cell(mirror_cell):
			if _apply_single_cell_mode(mirror_cell, mode_override, petak):
				changed = true
	if changed:
		_refresh_stat_preview()


func _apply_single_cell_mode(cell: Vector2i, mode_override: Mode, petak: PetakPlot) -> bool:
	match mode_override:
		Mode.DRAW:
			if can_draw(cell):
				# Every drawn pixel costs ink, battle runes included (design: "spells cost ink").
				var base_pixel_cost: int = ink_manager.get_pixel_cost() if ink_manager != null else 1
				var pixel_cost: int = base_pixel_cost + _world3_extra_pixel_cost
				if ink_manager != null and not ink_manager.spend(pixel_cost):
					if EventBus != null:
						EventBus.sfx_requested.emit(&"error_denied")
					FloatingText.spawn(self, player.global_position + Vector2(0.0, -24.0), "Out of Ink!", Color(0.7, 0.15, 0.15, 1.0))
					return false
				draw_layer.set_cell(cell, draw_source_id, draw_atlas_coords)
				if petak != null:
					petak.set_world_cell_drawn(cell, true)
				else:
					# Rune pixel: ink is held until cast (spent) or cancel/erase (refunded).
					_spell_ink_spent += pixel_cost
					_terrain_cells[cell] = true
					_scan_spell_zone()
				player.trigger_draw_kick()
				player.refresh_tile_visual()
				_spawn_splotch(cell)
				EventBus.pixel_drawn.emit(cell)
				return true
		Mode.ERASE:
			if can_erase(cell):
				var was_recalled := petak != null and petak.is_recalled_world_cell(cell)
				var pixel_cost := ink_manager.get_pixel_cost() if ink_manager != null else 1
				draw_layer.erase_cell(cell)
				if petak != null:
					petak.set_world_cell_drawn(cell, false)
					if ink_manager != null and not was_recalled:
						ink_manager.add(pixel_cost)
				elif _terrain_cells.has(cell):
					_terrain_cells.erase(cell)
					if ink_manager != null and _spell_ink_spent > 0:
						var refund := mini(_spell_ink_spent, pixel_cost)
						_spell_ink_spent -= refund
						ink_manager.add(refund)
					_scan_spell_zone()
				player.trigger_draw_kick()
				player.refresh_tile_visual()
				EventBus.pixel_erased.emit(cell)
				return true
	return false


func _spawn_splotch(cell: Vector2i) -> void:
	if arena_effects != null:
		arena_effects.spawn_splotch(draw_layer.to_global(draw_layer.map_to_local(cell)))


func _is_world_pos_in_monolith(world_pos: Vector2) -> bool:
	for rect: Rect2 in _world2_monolith_rects:
		if rect.has_point(world_pos):
			return true
	return false


func _build_world2_recursion_layer() -> void:
	_world2_monolith_rects.clear()
	_world2_monolith_cells.clear()
	_world2_monolith_visuals.clear()
	_world2_burned_tiles.clear()
	if _arena_bounds.size.x <= 64.0 or _arena_bounds.size.y <= 64.0:
		return

	_world2_recursion_layer = Node2D.new()
	_world2_recursion_layer.name = "World2RecursionLayer"
	_world2_recursion_layer.z_index = -4
	add_child(_world2_recursion_layer)
	_world2_recursion_layer.draw.connect(_draw_world2_recursion_frame)

	var burn_rng: RandomNumberGenerator = RandomNumberGenerator.new()
	burn_rng.seed = 202602
	var burn_count: int = 16
	var inner_floor: Rect2 = _arena_bounds.grow(-20.0)
	for b_idx: int in range(burn_count):
		var block_sz: float = 24.0 if (b_idx % 3) == 0 else 16.0
		var bx: float = burn_rng.randf_range(inner_floor.position.x, maxf(inner_floor.position.x, inner_floor.end.x - block_sz))
		var by: float = burn_rng.randf_range(inner_floor.position.y, maxf(inner_floor.position.y, inner_floor.end.y - block_sz))
		var is_crimson: bool = (b_idx % 2) == 1
		var col: Color = Color(WORLD2_CRIMSON.r, WORLD2_CRIMSON.g, WORLD2_CRIMSON.b, 0.22) if is_crimson else Color(WORLD2_INK_BLACK.r, WORLD2_INK_BLACK.g, WORLD2_INK_BLACK.b, 0.20)
		_world2_burned_tiles.append({
			"rect": Rect2(Vector2(bx, by), Vector2(block_sz, block_sz)),
			"color": col,
		})

	_world2_recursion_layer.queue_redraw()
	_setup_world2_glitch_overlay()

	var tile_sz: float = float(GameConfig.TILE_SIZE)
	var petaks_right_edge: float = _arena_bounds.position.x + 128.0
	for petak: PetakPlot in _petaks:
		if not is_instance_valid(petak):
			continue
		var p_rect: Rect2 = _get_petak_world_rect(petak)
		if p_rect.end.x > petaks_right_edge:
			petaks_right_edge = p_rect.end.x

	var zone_left: float = petaks_right_edge + 64.0
	var zone_right: float = _arena_bounds.end.x - 96.0
	if zone_right - zone_left < tile_sz:
		return

	var mid_x: float = (zone_left + zone_right) * 0.5
	var mid_y: float = _arena_bounds.position.y + _arena_bounds.size.y * 0.5
	var pillar_size: Vector2 = Vector2(tile_sz, tile_sz * 2.0)
	var col_offset: float = 64.0 if (zone_right - zone_left) >= 192.0 else 0.0
	var row_offset: float = 80.0
	var candidate_centers: Array[Vector2] = []
	if col_offset > 0.0:
		candidate_centers.append(Vector2(mid_x - col_offset, mid_y - row_offset))
		candidate_centers.append(Vector2(mid_x - col_offset, mid_y + row_offset))
		candidate_centers.append(Vector2(mid_x + col_offset, mid_y - row_offset))
		candidate_centers.append(Vector2(mid_x + col_offset, mid_y + row_offset))
	else:
		candidate_centers.append(Vector2(mid_x, mid_y - row_offset))
		candidate_centers.append(Vector2(mid_x, mid_y + row_offset))

	var player_pos: Vector2 = player.global_position if player != null else Vector2.ZERO
	for raw_center: Vector2 in candidate_centers:
		var snapped_tl: Vector2 = Vector2(
			floor(raw_center.x / tile_sz) * tile_sz,
			floor((raw_center.y - pillar_size.y * 0.5) / tile_sz) * tile_sz
		)
		var rect: Rect2 = Rect2(snapped_tl, pillar_size)
		if _is_monolith_rect_safe(rect, player_pos):
			_spawn_world2_monolith(rect)


func _get_petak_world_rect(petak: PetakPlot) -> Rect2:
	var ts: float = float(GameConfig.TILE_SIZE)
	var allowed: Array[Vector2i] = petak.get_allowed_local_cells()
	if allowed.is_empty():
		return Rect2(petak.global_position, Vector2(petak.grid_size) * ts)
	var bounds: Rect2i = ShapeUtils.get_bounds(allowed)
	return Rect2(petak.global_position + Vector2(bounds.position) * ts, Vector2(bounds.size) * ts)


func _is_monolith_rect_safe(rect: Rect2, player_pos: Vector2) -> bool:
	var safe_arena: Rect2 = _arena_bounds.grow(-52.0)
	if not safe_arena.encloses(rect):
		return false
	if rect.grow(48.0).has_point(player_pos):
		return false
	for petak: PetakPlot in _petaks:
		if not is_instance_valid(petak):
			continue
		var petak_rect: Rect2 = _get_petak_world_rect(petak)
		if rect.grow(36.0).intersects(petak_rect):
			return false
	for existing_rect: Rect2 in _world2_monolith_rects:
		if rect.grow(48.0).intersects(existing_rect):
			return false
	return true


func _spawn_world2_monolith(rect: Rect2) -> void:
	_world2_monolith_rects.append(rect)
	var ts: float = float(GameConfig.TILE_SIZE)
	var cols: int = maxi(1, roundi(rect.size.x / ts))
	var rows: int = maxi(1, roundi(rect.size.y / ts))
	for cx: int in range(cols):
		for cy: int in range(rows):
			var sample_world: Vector2 = rect.position + Vector2((float(cx) + 0.5) * ts, (float(cy) + 0.5) * ts)
			var map_cell: Vector2i = draw_layer.local_to_map(draw_layer.to_local(sample_world))
			_world2_monolith_cells[map_cell] = true

	var pillar: StaticBody2D = StaticBody2D.new()
	pillar.name = "MonolithWall_%d" % _world2_monolith_rects.size()
	pillar.position = rect.get_center()
	pillar.collision_layer = 1
	pillar.collision_mask = 0
	pillar.z_index = 2

	var col_shape: CollisionShape2D = CollisionShape2D.new()
	var box: RectangleShape2D = RectangleShape2D.new()
	box.size = rect.size
	col_shape.shape = box
	pillar.add_child(col_shape)

	var half_size: Vector2 = rect.size * 0.5
	var aura_rect: ColorRect = ColorRect.new()
	aura_rect.position = -half_size - Vector2(5.0, 5.0)
	aura_rect.size = rect.size + Vector2(10.0, 10.0)
	aura_rect.color = Color(WORLD2_INK_BLACK.r, WORLD2_INK_BLACK.g, WORLD2_INK_BLACK.b, 0.34)
	aura_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pillar.add_child(aura_rect)

	var outer_fill: ColorRect = ColorRect.new()
	outer_fill.position = -half_size
	outer_fill.size = rect.size
	outer_fill.color = WORLD2_INK_BLACK
	outer_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pillar.add_child(outer_fill)

	var trim_rect: ColorRect = ColorRect.new()
	trim_rect.position = -half_size + Vector2(3.0, 3.0)
	trim_rect.size = rect.size - Vector2(6.0, 6.0)
	trim_rect.color = WORLD2_CRIMSON
	trim_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pillar.add_child(trim_rect)

	var inner_core: ColorRect = ColorRect.new()
	inner_core.position = -half_size + Vector2(5.0, 5.0)
	inner_core.size = rect.size - Vector2(10.0, 10.0)
	inner_core.color = WORLD2_INK_BLACK
	inner_core.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pillar.add_child(inner_core)

	_world2_monolith_visuals.append({
		"trim": trim_rect,
		"aura": aura_rect,
		"phase": float(_world2_monolith_rects.size()) * 1.1,
	})

	_world2_recursion_layer.add_child(pillar)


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


func _update_world2_effects(delta: float) -> void:
	if _world2_monolith_visuals.is_empty() and _world2_glitch_material == null:
		return
	_world2_fx_time += delta
	for entry: Dictionary in _world2_monolith_visuals:
		var trim_node: ColorRect = entry["trim"] as ColorRect
		var aura_node: ColorRect = entry["aura"] as ColorRect
		var phase: float = float(entry["phase"])
		var pulse: float = 0.5 + 0.5 * sin(_world2_fx_time * 3.2 + phase)
		if is_instance_valid(trim_node):
			trim_node.color = WORLD2_CRIMSON.lerp(WORLD2_HIGHLIGHT, pulse)
		if is_instance_valid(aura_node):
			aura_node.color = Color(WORLD2_INK_BLACK.r, WORLD2_INK_BLACK.g, WORLD2_INK_BLACK.b, lerpf(0.24, 0.44, pulse))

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


func _draw_world2_recursion_frame() -> void:
	if _world2_recursion_layer == null or _arena_bounds.size.x <= 16.0 or _arena_bounds.size.y <= 16.0:
		return
	_world2_recursion_layer.draw_rect(_arena_bounds, WORLD2_FLOOR_TINT, true)

	var grid_col: Color = Color(0.78, 0.16, 0.25, 0.22)
	var step: float = float(GameConfig.TILE_SIZE)
	var gx: float = _arena_bounds.position.x + step
	while gx < _arena_bounds.end.x:
		_world2_recursion_layer.draw_line(
			Vector2(gx, _arena_bounds.position.y),
			Vector2(gx, _arena_bounds.end.y),
			grid_col,
			1.0
		)
		gx += step
	var gy: float = _arena_bounds.position.y + step
	while gy < _arena_bounds.end.y:
		_world2_recursion_layer.draw_line(
			Vector2(_arena_bounds.position.x, gy),
			Vector2(_arena_bounds.end.x, gy),
			grid_col,
			1.0
		)
		gy += step

	for tile_entry: Dictionary in _world2_burned_tiles:
		var tile_rect: Rect2 = tile_entry["rect"]
		var tile_col: Color = tile_entry["color"]
		_world2_recursion_layer.draw_rect(tile_rect, tile_col, true)

	var nest_count: int = 4
	for idx: int in range(nest_count):
		var inset: float = 16.0 + float(idx) * 22.0
		var r: Rect2 = _arena_bounds.grow(-inset)
		if r.size.x <= 32.0 or r.size.y <= 32.0:
			break
		var is_crimson: bool = (idx % 2) == 1
		var base_col: Color = WORLD2_CRIMSON if is_crimson else WORLD2_INK_BLACK
		var alpha: float = maxf(0.10, 0.34 - float(idx) * 0.06)
		var width: float = 1.6 if idx == 0 else 1.0
		_world2_recursion_layer.draw_rect(r, Color(base_col.r, base_col.g, base_col.b, alpha), false, width)

	var bracket_rect: Rect2 = _arena_bounds.grow(-14.0)
	var arm: float = 26.0
	var bracket_col: Color = Color(WORLD2_CRIMSON.r, WORLD2_CRIMSON.g, WORLD2_CRIMSON.b, 0.72)
	var tl: Vector2 = bracket_rect.position
	var tr: Vector2 = Vector2(bracket_rect.end.x, bracket_rect.position.y)
	var bl: Vector2 = Vector2(bracket_rect.position.x, bracket_rect.end.y)
	var br: Vector2 = bracket_rect.end
	_world2_recursion_layer.draw_line(tl, tl + Vector2(arm, 0.0), bracket_col, 2.0)
	_world2_recursion_layer.draw_line(tl, tl + Vector2(0.0, arm), bracket_col, 2.0)
	_world2_recursion_layer.draw_line(tr, tr + Vector2(-arm, 0.0), bracket_col, 2.0)
	_world2_recursion_layer.draw_line(tr, tr + Vector2(0.0, arm), bracket_col, 2.0)
	_world2_recursion_layer.draw_line(bl, bl + Vector2(arm, 0.0), bracket_col, 2.0)
	_world2_recursion_layer.draw_line(bl, bl + Vector2(0.0, -arm), bracket_col, 2.0)
	_world2_recursion_layer.draw_line(br, br + Vector2(-arm, 0.0), bracket_col, 2.0)
	_world2_recursion_layer.draw_line(br, br + Vector2(0.0, -arm), bracket_col, 2.0)


func _build_world3_void_layer() -> void:
	_world2_monolith_rects.clear()
	_world2_monolith_cells.clear()
	_world3_monolith_visuals.clear()
	_world3_mosaic_tiles.clear()
	_world3_micro_particles.clear()
	if _arena_bounds.size.x <= 64.0 or _arena_bounds.size.y <= 64.0:
		return

	var bg_rect: ColorRect = get_node_or_null("Background") as ColorRect
	if bg_rect != null:
		bg_rect.color = WORLD3_VOID_BG
	if draw_layer != null:
		draw_layer.modulate = WORLD3_WHITE
	if splotch_particles != null:
		splotch_particles.color = WORLD3_WHITE
	if ambient_particles != null:
		ambient_particles.color = Color(WORLD3_PURPLE.r, WORLD3_PURPLE.g, WORLD3_PURPLE.b, 0.72)
	if player != null and player.has_method("set_world3_inverted"):
		player.call("set_world3_inverted", true)
	for petak: PetakPlot in _petaks:
		if is_instance_valid(petak) and petak.has_method("set_world3_dark_mode"):
			petak.set_world3_dark_mode(true)

	_world3_void_layer = Node2D.new()
	_world3_void_layer.name = "World3VoidLayer"
	_world3_void_layer.z_index = -4
	add_child(_world3_void_layer)
	_world3_void_layer.draw.connect(_draw_world3_void_floor)

	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 30303
	var center: Vector2 = _arena_bounds.get_center()
	var max_dist: float = _arena_bounds.size.length() * 0.5
	var mosaic_count: int = 120
	for m_idx: int in range(mosaic_count):
		var angle: float = rng.randf_range(0.0, TAU)
		var radial_bias: float = pow(rng.randf(), 1.65)
		var dist: float = radial_bias * max_dist * 0.92
		var cell_sz: float = 12.0 if (m_idx % 3) == 0 else 8.0
		var raw_pos: Vector2 = center + Vector2(cos(angle) * dist * 1.15, sin(angle) * dist * 0.75)
		var snapped_pos: Vector2 = Vector2(floor(raw_pos.x / cell_sz) * cell_sz, floor(raw_pos.y / cell_sz) * cell_sz)
		var tile_rect: Rect2 = Rect2(snapped_pos, Vector2(cell_sz, cell_sz))
		if not _arena_bounds.encloses(tile_rect):
			continue
		var shade_roll: int = m_idx % 4
		var tile_col: Color = Color("#1A1922")
		if shade_roll == 0:
			tile_col = Color("#0C0B10")
		elif shade_roll == 2:
			tile_col = Color("#2C2A36")
		elif shade_roll == 3:
			tile_col = Color(0.96, 0.95, 0.92, 0.14)
		_world3_mosaic_tiles.append({
			"rect": tile_rect,
			"color": tile_col,
		})

	var speck_count: int = 36
	for p_idx: int in range(speck_count):
		var px: float = rng.randf_range(_arena_bounds.position.x + 24.0, _arena_bounds.end.x - 24.0)
		var py: float = rng.randf_range(_arena_bounds.position.y + 24.0, _arena_bounds.end.y - 24.0)
		var is_gold: bool = (p_idx % 2) == 0
		_world3_micro_particles.append({
			"base": Vector2(px, py),
			"size": 2.0 if is_gold else 1.5,
			"color": WORLD3_GOLD if is_gold else WORLD3_PURPLE,
			"phase": rng.randf_range(0.0, TAU),
			"speed": rng.randf_range(0.6, 1.5),
		})

	_world3_void_layer.queue_redraw()
	_setup_world3_glitch_overlay()

	var tile_sz: float = float(GameConfig.TILE_SIZE)
	var petaks_right_edge: float = _arena_bounds.position.x + 128.0
	for petak: PetakPlot in _petaks:
		if not is_instance_valid(petak):
			continue
		var p_rect: Rect2 = _get_petak_world_rect(petak)
		if p_rect.end.x > petaks_right_edge:
			petaks_right_edge = p_rect.end.x

	var zone_left: float = petaks_right_edge + 64.0
	var zone_right: float = _arena_bounds.end.x - 96.0
	if zone_right - zone_left < tile_sz:
		return

	var mid_x: float = (zone_left + zone_right) * 0.5
	var mid_y: float = _arena_bounds.position.y + _arena_bounds.size.y * 0.5
	var pillar_size: Vector2 = Vector2(tile_sz, tile_sz * 2.0)
	var row_offset: float = 84.0
	var candidate_centers: Array[Vector2] = [
		Vector2(mid_x, mid_y - row_offset),
		Vector2(mid_x, mid_y + row_offset),
	]
	var player_pos: Vector2 = player.global_position if player != null else Vector2.ZERO
	for raw_center: Vector2 in candidate_centers:
		var snapped_tl: Vector2 = Vector2(
			floor(raw_center.x / tile_sz) * tile_sz,
			floor((raw_center.y - pillar_size.y * 0.5) / tile_sz) * tile_sz
		)
		var rect: Rect2 = Rect2(snapped_tl, pillar_size)
		if _is_monolith_rect_safe(rect, player_pos):
			_spawn_world3_monolith(rect)


func _spawn_world3_monolith(rect: Rect2) -> void:
	_world2_monolith_rects.append(rect)
	var ts: float = float(GameConfig.TILE_SIZE)
	var cols: int = maxi(1, roundi(rect.size.x / ts))
	var rows: int = maxi(1, roundi(rect.size.y / ts))
	for cx: int in range(cols):
		for cy: int in range(rows):
			var sample_world: Vector2 = rect.position + Vector2((float(cx) + 0.5) * ts, (float(cy) + 0.5) * ts)
			var map_cell: Vector2i = draw_layer.local_to_map(draw_layer.to_local(sample_world))
			_world2_monolith_cells[map_cell] = true

	var pillar: StaticBody2D = StaticBody2D.new()
	pillar.name = "VoidMonolith_%d" % _world2_monolith_rects.size()
	pillar.position = rect.get_center()
	pillar.collision_layer = 1
	pillar.collision_mask = 0
	pillar.z_index = 2

	var col_shape: CollisionShape2D = CollisionShape2D.new()
	var box: RectangleShape2D = RectangleShape2D.new()
	box.size = rect.size
	col_shape.shape = box
	pillar.add_child(col_shape)

	var half_size: Vector2 = rect.size * 0.5
	var glow_rect: ColorRect = ColorRect.new()
	glow_rect.position = -half_size - Vector2(6.0, 6.0)
	glow_rect.size = rect.size + Vector2(12.0, 12.0)
	glow_rect.color = Color(WORLD3_PURPLE.r, WORLD3_PURPLE.g, WORLD3_PURPLE.b, 0.40)
	glow_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pillar.add_child(glow_rect)

	var outer_white: ColorRect = ColorRect.new()
	outer_white.position = -half_size
	outer_white.size = rect.size
	outer_white.color = WORLD3_WHITE
	outer_white.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pillar.add_child(outer_white)

	var gold_border: ColorRect = ColorRect.new()
	gold_border.position = -half_size + Vector2(3.0, 3.0)
	gold_border.size = rect.size - Vector2(6.0, 6.0)
	gold_border.color = WORLD3_GOLD
	gold_border.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pillar.add_child(gold_border)

	var inner_white: ColorRect = ColorRect.new()
	inner_white.position = -half_size + Vector2(5.0, 5.0)
	inner_white.size = rect.size - Vector2(10.0, 10.0)
	inner_white.color = WORLD3_WHITE
	inner_white.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pillar.add_child(inner_white)

	_world3_monolith_visuals.append({
		"glow": glow_rect,
		"trim": gold_border,
		"phase": float(_world2_monolith_rects.size()) * 1.4,
	})
	_world3_void_layer.add_child(pillar)


func _setup_world3_glitch_overlay() -> void:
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


func _update_world3_effects(delta: float) -> void:
	if _world3_void_layer == null:
		return
	_world3_fx_time += delta
	_world3_void_layer.queue_redraw()
	for entry: Dictionary in _world3_monolith_visuals:
		var glow_node: ColorRect = entry["glow"] as ColorRect
		var phase: float = float(entry["phase"])
		var pulse: float = 0.5 + 0.5 * sin(_world3_fx_time * 2.6 + phase)
		if is_instance_valid(glow_node):
			glow_node.color = Color(WORLD3_PURPLE.r, WORLD3_PURPLE.g, WORLD3_PURPLE.b, lerpf(0.22, 0.45, pulse))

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


func _draw_world3_void_floor() -> void:
	if _world3_void_layer == null or _arena_bounds.size.x <= 16.0 or _arena_bounds.size.y <= 16.0:
		return
	_world3_void_layer.draw_rect(_arena_bounds, WORLD3_FLOOR_BG, true)

	for tile_entry: Dictionary in _world3_mosaic_tiles:
		var tile_rect: Rect2 = tile_entry["rect"]
		var tile_col: Color = tile_entry["color"]
		_world3_void_layer.draw_rect(tile_rect, tile_col, true)

	for speck: Dictionary in _world3_micro_particles:
		var base_p: Vector2 = speck["base"]
		var phase: float = float(speck["phase"])
		var spd: float = float(speck["speed"])
		var sz: float = float(speck["size"])
		var col: Color = speck["color"]
		var drift: Vector2 = Vector2(cos(_world3_fx_time * spd + phase) * 5.0, sin(_world3_fx_time * spd * 0.8 + phase) * 4.0)
		var alpha: float = 0.35 + 0.55 * (0.5 + 0.5 * sin(_world3_fx_time * 2.2 + phase))
		_world3_void_layer.draw_rect(Rect2(base_p + drift, Vector2(sz, sz)), Color(col.r, col.g, col.b, alpha), true)

	var perimeter_col: Color = Color(WORLD3_WHITE.r, WORLD3_WHITE.g, WORLD3_WHITE.b, 0.72)
	_world3_void_layer.draw_rect(_arena_bounds.grow(-8.0), perimeter_col, false, 1.5)

	var center: Vector2 = _arena_bounds.get_center()
	var outer_r: float = 42.0 + sin(_world3_fx_time * 2.0) * 2.0
	var inner_r: float = 24.0
	var ring_alpha: float = 0.45 + 0.30 * (0.5 + 0.5 * sin(_world3_fx_time * 2.4))
	_world3_void_layer.draw_arc(center, outer_r, 0.0, TAU, 48, Color(WORLD3_GOLD.r, WORLD3_GOLD.g, WORLD3_GOLD.b, ring_alpha), 1.4, true)
	_world3_void_layer.draw_arc(center, inner_r, 0.0, TAU, 36, Color(WORLD3_PURPLE.r, WORLD3_PURPLE.g, WORLD3_PURPLE.b, 0.50), 1.2, true)


func _compute_arena_bounds() -> Rect2:
	var used := solid_layer.get_used_rect()
	if used.size == Vector2i.ZERO:
		return Rect2()
	var inner := used.grow(-1)
	if inner.size.x <= 0 or inner.size.y <= 0:
		inner = used
	var ts := float(GameConfig.TILE_SIZE)
	var tl_local := draw_layer.map_to_local(inner.position) - Vector2(ts * 0.5, ts * 0.5)
	return Rect2(draw_layer.to_global(tl_local), Vector2(inner.size) * ts)


func _set_mode(new_mode: Mode) -> void:
	current_mode = new_mode
	_sync_battle_slowdown()
	if current_mode == Mode.DRAW or current_mode == Mode.ERASE:
		_apply_mode_to_cell(player.grid_cell)


func _get_effective_mode() -> Mode:
	var controls_free: bool = player != null and not bool(player.get("controls_locked"))
	if not controls_free:
		return current_mode
	var holding_draw: bool = Input.is_action_pressed("draw_action")
	var holding_erase: bool = Input.is_action_pressed("erase_action")
	if holding_erase and not holding_draw:
		return Mode.ERASE
	if holding_draw and not holding_erase:
		return Mode.DRAW
	if holding_draw and holding_erase:
		return Mode.ERASE if current_mode == Mode.DRAW else Mode.DRAW
	return current_mode


func _sync_battle_slowdown() -> void:
	var effective_mode := _get_effective_mode()
	_last_effective_mode = effective_mode
	var is_battle: bool = battle_manager != null and battle_manager.current_phase == BattleManager.Phase.BATTLE
	var zone_open: bool = spell_zone != null and spell_zone.is_active
	var slowed: bool = is_battle and (effective_mode == Mode.DRAW or zone_open)
	if battle_manager != null:
		var slow_scale := DataRegistry.balance.battle_draw_time_scale if (DataRegistry != null and DataRegistry.balance != null) else 0.7
		battle_manager.set_battle_time_scale(slow_scale if slowed else 1.0)
	if arena_effects != null:
		arena_effects.set_slowmo_visual(slowed)
	if AudioManager != null:
		AudioManager.set_battle_slowdown_audio(slowed)
	if hud != null:
		hud.set_mode(effective_mode, slowed)


func _resolve_active_stage() -> StageDef:
	if stage_def_override != null:
		if RunState != null:
			RunState.current_stage_index = stage_def_override.stage_index
		return stage_def_override
	if DataRegistry != null and RunState != null:
		for s: StageDef in DataRegistry.get_ordered_stages():
			if s.stage_index == RunState.current_stage_index:
				return s
	return battle_manager.stage_def if battle_manager != null else null


func _has_next_stage() -> bool:
	if RunState == null:
		return false
	if RunState.current_stage_index < STAGES_PER_WORLD:
		return true
	return RunState.current_stage_index >= STAGES_PER_WORLD and RunState.current_world_index < 3


func _init_petaks(stage: StageDef = null) -> void:
	_petaks.clear()
	var by_id: Dictionary = {}
	for node in get_tree().get_nodes_in_group("petak_plots"):
		if node is PetakPlot:
			var petak := node as PetakPlot
			if not petak.visible:
				continue
			petak.sync_to_grid(draw_layer)
			_petaks.append(petak)
			by_id[petak.petak_id] = petak

	if stage != null and not stage.petaks.is_empty():
		var petaks_container := get_node_or_null("Petaks") as Node2D
		if petaks_container == null:
			petaks_container = self
		for placement: PetakPlacement in stage.petaks:
			if placement == null:
				continue
			var role := DataRegistry.get_role(placement.role_id) if DataRegistry != null else null
			var plot := by_id.get(placement.petak_id) as PetakPlot
			if plot == null:
				plot = PetakPlotScene.instantiate() as PetakPlot
				petaks_container.add_child(plot)
				_petaks.append(plot)
			plot.configure_from_placement(placement, role, draw_layer)

	for p: PetakPlot in _petaks:
		if pattern_detector != null:
			pattern_detector.connect_petak(p)


func _update_active_petak(cell: Vector2i) -> void:
	var next := find_petak_at_cell(cell)
	if next == active_petak:
		return
	if active_petak != null and is_instance_valid(active_petak):
		active_petak.set_active(false)
	active_petak = next
	if active_petak != null:
		active_petak.set_active(true)
	active_petak_changed.emit(active_petak)
	_refresh_stat_preview()


func _refresh_stat_preview() -> void:
	if hud == null:
		return
	hud.set_active_buffs_summary(buff_manager.get_active_global_hud_summary() if buff_manager != null else "")
	if _inspected_army != null and is_instance_valid(_inspected_army):
		var can_edit := battle_manager == null or battle_manager.is_prep_or_inter_wave()
		var rid := _inspected_army.role_def.id if _inspected_army.role_def != null else &""
		var inspect_mods := buff_manager.get_modifiers_for_army(rid, _inspected_army.active_patterns) if buff_manager != null else {}
		var refund := ink_manager.get_recycle_refund(_inspected_army.get_pixel_count()) if ink_manager != null else 0
		hud.show_deployed_army_preview(
			_inspected_army,
			can_edit,
			inspect_mods.get("active_subpixel_buffs", []),
			inspect_mods.get("active_labels", PackedStringArray()),
			refund
		)
		_refresh_near_miss_overlay()
		return

	if active_petak == null:
		hud.update_stat_preview(null, {})
		_refresh_near_miss_overlay()
		return

	if army_manager != null and army_manager.has_deployed_army(active_petak.petak_id):
		hud.update_stat_preview(null, {})
		_refresh_near_miss_overlay()
		return

	var cells := active_petak.get_drawn_local_cells()
	var found := pattern_detector.get_found_patterns(active_petak.petak_id) if pattern_detector != null else ([] as Array[StringName])
	var role_id := active_petak.role_def.id if active_petak.role_def != null else &""
	var mods := buff_manager.get_modifiers_for_army(role_id, found) if buff_manager != null else {}
	var stats := StatCalculator.compute_stats(cells, active_petak.role_def, null, mods)
	if get_effective_world_index() >= 2 and int(stats.get("pixel_count", 0)) > 0:
		stats["max_hp"] = roundi(maxf(1.0, float(stats.get("max_hp", 0)) * ArmyEntity.WORLD2_OVERCHARGE_MULT))
		stats["atk"] = roundi(maxf(1.0, float(stats.get("atk", 0)) * ArmyEntity.WORLD2_OVERCHARGE_MULT))
	var needs_host := active_petak.role_def != null and active_petak.role_def.requires_tethered_host and (army_manager == null or not army_manager.has_host_army_for_guardian())
	var near_miss_defs: Array[PatternDef] = []
	if pattern_detector != null and DataRegistry != null:
		for pid: StringName in pattern_detector.get_near_misses(active_petak.petak_id).keys():
			var pdef := DataRegistry.get_pattern(pid)
			if pdef != null:
				near_miss_defs.append(pdef)
	hud.update_stat_preview(
		active_petak,
		stats,
		mods.get("active_subpixel_buffs", []),
		false,
		active_petak.has_recalled_cells(),
		needs_host,
		mods.get("active_labels", PackedStringArray()),
		near_miss_defs,
		mirror_draw_enabled,
		1 + _world3_extra_pixel_cost
	)
	_refresh_near_miss_overlay()


func _try_deploy_active_petak() -> void:
	if active_petak == null or army_manager == null:
		return
	if active_petak.is_jammed:
		if EventBus != null:
			EventBus.sfx_requested.emit(&"error_denied")
		FloatingText.spawn(self, active_petak.get_world_center() + Vector2(0.0, -24.0), "PLOT JAMMED BY COLOSSUS!", WORLD3_PURPLE)
		return
	if army_manager.has_deployed_army(active_petak.petak_id):
		if EventBus != null:
			EventBus.sfx_requested.emit(&"error_denied")
		FloatingText.spawn(self, active_petak.get_world_center() + Vector2(0.0, -24.0), "Already deployed!", Color(0.55, 0.25, 0.1, 1.0))
		return
	if active_petak.get_drawn_local_cells().is_empty():
		if EventBus != null:
			EventBus.sfx_requested.emit(&"error_denied")
		FloatingText.spawn(self, active_petak.get_world_center() + Vector2(0.0, -24.0), "Draw >= 1 pixel first", Color(0.55, 0.25, 0.1, 1.0))
		return
	if active_petak.role_def != null and active_petak.role_def.requires_tethered_host and not army_manager.has_host_army_for_guardian():
		if EventBus != null:
			EventBus.sfx_requested.emit(&"error_denied")
		FloatingText.spawn(self, active_petak.get_world_center() + Vector2(0.0, -24.0), "Needs an untethered host army!", Color(0.75, 0.15, 0.15, 1.0))
		return

	var found_patterns := pattern_detector.get_found_patterns(active_petak.petak_id) if pattern_detector != null else ([] as Array[StringName])
	var role_id := active_petak.role_def.id if active_petak.role_def != null else &""
	var mods := buff_manager.get_modifiers_for_army(role_id, found_patterns) if buff_manager != null else {}
	var deployed := army_manager.deploy_from_petak(active_petak, draw_layer, pattern_detector, mods)
	if deployed == null:
		return

	deployed.battle_active = battle_manager != null and battle_manager.current_phase == BattleManager.Phase.BATTLE
	deployed.time_scale_multiplier = battle_manager.sim_time_scale if battle_manager != null else 1.0
	deployed.pixel_eroded.connect(_on_army_pixel_eroded)
	deployed.destroyed.connect(func(_a: ArmyEntity) -> void:
		if battle_manager != null:
			battle_manager.record_army_destroyed()
	)
	# A new Guardian links to a host; a new host picks up any Guardian left alone (M-05).
	army_manager.retether_orphaned_guardians()
	player.refresh_tile_visual()
	if arena_effects != null:
		arena_effects.spawn_splotch(deployed.global_position)
	FloatingText.spawn(self, deployed.global_position + Vector2(0.0, -28.0), "Deployed!", Color(0.05, 0.05, 0.06, 1.0))
	_refresh_stat_preview()


func _on_army_recall_requested(army: ArmyEntity) -> void:
	if army_manager == null or army == null or not is_instance_valid(army):
		return
	var petak := find_petak_by_id(army.source_petak_id)
	if petak == null:
		return
	if _inspected_army == army:
		_inspected_army = null
	_suppress_pop_for_petak[petak.petak_id] = true
	if army_manager.recall_army_to_petak(army, petak, draw_layer, draw_source_id, draw_atlas_coords):
		player.refresh_tile_visual()
		_refresh_stat_preview()


func _on_lasso_recall_requested(army: ArmyEntity, petak: PetakPlot) -> void:
	if army_manager == null or army == null or not is_instance_valid(army) or petak == null:
		return
	if _inspected_army == army:
		_inspected_army = null
	_suppress_pop_for_petak[petak.petak_id] = true
	if army_manager.recall_army_to_petak(army, petak, draw_layer, draw_source_id, draw_atlas_coords):
		player.refresh_tile_visual()
		_refresh_stat_preview()


func _on_army_recycle_confirmed(army: ArmyEntity) -> void:
	if army_manager == null or army == null or not is_instance_valid(army):
		return
	if _inspected_army == army:
		_inspected_army = null
	var pos := army.global_position
	var refund := army_manager.recycle_army(army, ink_manager)
	FloatingText.spawn(self, pos + Vector2(0.0, -24.0), "+%d Ink (Recycled)" % refund, Color(0.08, 0.35, 0.14, 1.0))
	_refresh_stat_preview()


func _get_world_music_path(phase: BattleManager.Phase) -> String:
	var stage := _resolve_active_stage()
	if stage != null and stage.is_tutorial:
		return TUTORIAL_MUSIC_PATH
	if phase == BattleManager.Phase.DEFEAT:
		return GAME_OVER_MUSIC_PATH
	if phase == BattleManager.Phase.VICTORY:
		if stage != null and not stage.is_tutorial and get_effective_world_index(stage) == 3:
			return WORLD3_BATTLE_MUSIC_PATH
		return VICTORY_MUSIC_PATH
	if stage == null:
		return ""
	match get_effective_world_index(stage):
		1:
			match phase:
				BattleManager.Phase.PREP, BattleManager.Phase.INTER_WAVE:
					return WORLD1_PREP_MUSIC_PATH
				BattleManager.Phase.BATTLE:
					return WORLD1_BATTLE_MUSIC_PATH
		2:
			return WORLD2_BATTLE_MUSIC_PATH
		3:
			return WORLD3_BATTLE_MUSIC_PATH
	return ""


func dev_show_world3_outro() -> void:
	if hud == null:
		return
	hud.show_dialogue_sequence(WORLD3_OUTRO_LINES.duplicate(true))


func _sync_stage_music(phase: BattleManager.Phase) -> void:
	var target_path := _get_world_music_path(phase)
	if target_path == TUTORIAL_MUSIC_PATH:
		if AudioManager != null:
			AudioManager.play_persistent_music(TUTORIAL_MUSIC_PATH)
		_active_world_music_index = -1
		_active_world_music_path = target_path
		return
	if AudioManager != null:
		AudioManager.stop_persistent_music()
	if target_path.is_empty():
		if _active_world_music_index >= 0:
			_fade_world_music_out(_active_world_music_index)
		_active_world_music_index = -1
		_active_world_music_path = ""
		return
	if target_path == _active_world_music_path and _active_world_music_index >= 0:
		return

	var stream := _world_music_streams.get(target_path) as AudioStreamOggVorbis
	if stream == null:
		stream = load(target_path) as AudioStreamOggVorbis
		if stream == null:
			push_warning("Could not load stage music: %s" % target_path)
			return
		stream.loop = target_path != GAME_OVER_MUSIC_PATH and target_path != VICTORY_MUSIC_PATH
		_world_music_streams[target_path] = stream

	_ensure_world_music_players()
	var previous_index := _active_world_music_index
	var next_index := 0 if previous_index != 0 else 1
	if previous_index < 0 and _world_music_players[0].playing:
		next_index = 1
	var next_player := _world_music_players[next_index]
	_cancel_world_music_tween(next_index)
	next_player.stream = stream
	next_player.volume_db = -32.0
	next_player.play()
	_active_world_music_index = next_index
	_active_world_music_path = target_path
	var fade_in := create_tween()
	var target_volume_db := WORLD1_MUSIC_VOLUME_DB if target_path in [WORLD1_PREP_MUSIC_PATH, WORLD1_BATTLE_MUSIC_PATH] else 0.0
	fade_in.tween_property(next_player, "volume_db", target_volume_db, 0.55)
	_world_music_tweens[next_index] = fade_in
	if previous_index >= 0 and previous_index != next_index:
		_fade_world_music_out(previous_index)


func _ensure_world_music_players() -> void:
	while _world_music_players.size() < 2:
		var player := AudioStreamPlayer.new()
		player.name = "WorldMusic%d" % (_world_music_players.size() + 1)
		player.process_mode = Node.PROCESS_MODE_ALWAYS
		player.bus = &"Music"
		player.volume_db = -32.0
		add_child(player)
		_world_music_players.append(player)


func _cancel_world_music_tween(index: int) -> void:
	var tween := _world_music_tweens[index] as Tween
	if tween != null and tween.is_valid():
		tween.kill()
	_world_music_tweens[index] = null


func _fade_world_music_out(index: int) -> void:
	if index < 0 or index >= _world_music_players.size():
		return
	var player := _world_music_players[index]
	if not player.playing:
		return
	_cancel_world_music_tween(index)
	var fade_out := create_tween()
	fade_out.tween_property(player, "volume_db", -32.0, 0.45)
	fade_out.tween_callback(func() -> void: player.stop())
	_world_music_tweens[index] = fade_out


func _on_battle_phase_changed(new_phase: BattleManager.Phase) -> void:
	_sync_stage_music(new_phase)
	_inspected_army = null
	_refresh_stat_preview()
	_sync_wave_hud()
	_sync_battle_slowdown()
	var cds := spell_caster.get_cooldowns() if spell_caster != null else {}
	hud.set_battle_spells_visible(new_phase == BattleManager.Phase.BATTLE, cds)
	if new_phase != BattleManager.Phase.BATTLE:
		_world3_extra_pixel_cost = 0
		if manipulation_controller != null:
			manipulation_controller.set_hyper_lasso_active(false)
		if hud != null:
			hud.set_roulette_badge("")
		sync_colossus_plot_jam(false)
		_cancel_spell_zone(false)
		if spell_caster != null:
			spell_caster.clear_barricades()
	if manipulation_controller != null and (new_phase == BattleManager.Phase.VICTORY or new_phase == BattleManager.Phase.DEFEAT):
		manipulation_controller.release_on_phase_change()

	if new_phase == BattleManager.Phase.INTER_WAVE and buff_manager != null:
		_start_wave_hold_time = 0.0
		_start_wave_waiting_for_release = true
		if hud != null:
			hud.reset_wave_start_hold()
		var stage_for_offers: StageDef = _resolve_active_stage()
		var require_pattern: bool = stage_for_offers != null and stage_for_offers.guarantee_pattern_buff_offer
		var offers: Array[BuffDef] = buff_manager.roll_offers(_petaks, 3, require_pattern)
		if not offers.is_empty():
			hud.show_wave_clear_then_shop(offers, ink_manager.ink if ink_manager != null else 0)
	elif new_phase == BattleManager.Phase.VICTORY:
		var remaining_ink := ink_manager.ink if ink_manager != null else 0
		var active_stage := _resolve_active_stage()
		var stage_title := active_stage.display_name if active_stage != null else "Stage"
		var is_tutorial := active_stage != null and active_stage.is_tutorial
		if is_tutorial:
			hud.show_end_screen(true, "%s cleared!\nRemaining Ink: %d" % [stage_title, remaining_ink], false, true)
			return
		if RunState != null and RunState.current_stage_index >= STAGES_PER_WORLD:
			RunState.win_count += 1
		var start_ink := active_stage.starting_ink if active_stage != null else 0
		var integrity_star: bool = (
			battle_manager.armies_lost == 0
			and battle_manager.pixels_eroded == 0
			and float(player.get("current_hp")) >= float(player.get("max_hp")) * 0.6
		)
		var ink_star: bool = remaining_ink >= start_ink or battle_manager.gold_kills > 0
		var stars := 1 + int(integrity_star) + int(ink_star)
		var star_bar := "*".repeat(stars) + "-".repeat(3 - stars)
		var summary := "[%s] %d/3 Stars\n[%s] Stage Cleared\n[%s] Pixel Integrity\n[%s] Ink Mastery (Ink: %d)" % [
			star_bar, stars,
			"x",
			"x" if integrity_star else " ",
			"x" if ink_star else " ",
			remaining_ink,
		]
		var has_next: bool = _has_next_stage()
		var true_victory: bool = (
			RunState != null
			and RunState.current_stage_index >= STAGES_PER_WORLD
			and RunState.current_world_index >= 3
		)
		if not has_next:
			if true_victory and _world3_glitch_material != null:
				_world3_glitch_remaining = 0.0
				_world3_glitch_countdown = 9999.0
				var fade_tw: Tween = create_tween()
				fade_tw.set_parallel(true)
				fade_tw.tween_property(_world3_glitch_material, "shader_parameter/glitch_intensity", 0.0, 0.5)
				fade_tw.tween_property(_world3_glitch_material, "shader_parameter/vignette_strength", 0.0, 0.9)
			var true_summary: String = "ALL 3 WORLDS CONQUERED\nThe Distortion and Singularity are broken.\n" + summary
			hud.show_dialogue_sequence(WORLD3_OUTRO_LINES, func() -> void:
				hud.show_end_screen(true, true_summary, false, false, true_victory)
			)
		else:
			hud.show_end_screen(true, summary, true, false)
	elif new_phase == BattleManager.Phase.DEFEAT:
		hud.show_end_screen(false, battle_manager.defeat_reason, false)


func _on_battle_wave_updated(_cur: int, _total: int) -> void:
	_sync_wave_hud()


func _sync_wave_hud() -> void:
	if battle_manager == null or hud == null:
		return
	var phase_label := "Prep"
	match battle_manager.current_phase:
		BattleManager.Phase.BATTLE:
			phase_label = "Battle"
		BattleManager.Phase.INTER_WAVE:
			phase_label = "Inter-Wave"
		BattleManager.Phase.VICTORY:
			phase_label = "Victory"
		BattleManager.Phase.DEFEAT:
			phase_label = "Defeat"
	var wave_num := mini(battle_manager.current_wave_idx + 1, maxi(1, battle_manager.get_total_waves()))
	var can_start := battle_manager.is_prep_or_inter_wave()
	var world_index: int = get_effective_world_index()
	var stage_index: int = RunState.current_stage_index if RunState != null else 1
	hud.set_wave_ui(
		phase_label,
		wave_num,
		battle_manager.get_total_waves(),
		can_start,
		world_index,
		stage_index,
		STAGES_PER_WORLD
	)
	hud.update_wave_intel(
		battle_manager.get_current_wave_def(),
		wave_num,
		battle_manager.get_total_waves(),
		can_start,
		world_index,
		battle_manager.get_colossus_def_for_intel(world_index)
	)


func _on_next_stage_pressed() -> void:
	if RunState != null:
		if RunState.current_stage_index >= STAGES_PER_WORLD:
			if RunState.current_world_index < 3:
				RunState.current_world_index += 1
				RunState.current_stage_index = 1
				RunState.run_ink = 0
				RunState.intro_seen = false
			else:
				RunState.reset_full_cycle()
			await SceneTransition.change_scene_to_file(title_screen_scene)
			return

		if ink_manager != null:
			RunState.run_ink = ink_manager.ink
		RunState.current_stage_index += 1
		if DataRegistry != null:
			for s: StageDef in DataRegistry.get_ordered_stages():
				if not s.is_tutorial and s.stage_index == RunState.current_stage_index and not s.scene_path.is_empty():
					await SceneTransition.change_scene_to_file(s.scene_path)
					return
	await SceneTransition.reload_current_scene()


func _on_retry_pressed() -> void:
	if RunState != null:
		if stage_def_override != null and stage_def_override.is_tutorial:
			await SceneTransition.reload_current_scene()
			return
		RunState.run_ink = RunState.stage_start_ink_snapshot
		RunState.win_count = RunState.stage_start_win_count_snapshot
		RunState.current_world_index = RunState.stage_start_world_index_snapshot
	await SceneTransition.reload_current_scene()


func _on_title_screen_pressed() -> void:
	if RunState != null:
		if RunState.current_world_index >= 3 and RunState.current_stage_index >= STAGES_PER_WORLD:
			RunState.reset_full_cycle()
		else:
			RunState.reset_run()
	if not title_screen_scene.is_empty():
		await SceneTransition.change_scene_to_file(title_screen_scene)


func _on_buff_purchase_requested(buff: BuffDef, confirmed_overwrite: bool = false) -> void:
	if buff_manager == null or (battle_manager != null and battle_manager.current_phase != BattleManager.Phase.INTER_WAVE):
		return
	if _tutorial_stage_id == &"tutorial_02" and _tutorial_step == 4 and buff.pattern_id == &"":
		hud.show_dialogue("Tutorial", "Choose a pattern buff. Its card shows a shape that you can draw inside the Striker's plot.")
		return
	var status := buff_manager.try_purchase(buff, ink_manager, confirmed_overwrite)
	if status == &"needs_confirm":
		hud.show_buff_overwrite_confirm(buff, buff_manager.get_existing_subpixel_buff(buff))
		return
	if status == &"ok":
		if _tutorial_stage_id == &"tutorial_02" and _tutorial_step == 4:
			_tutorial_pattern_id = buff.pattern_id
			_tutorial_step = 5
			hud.show_dialogue("Tutorial", "Pattern buff bought. Press E near your Striker, choose Edit, draw the card's shape inside its plot, then press Enter to deploy.")
		hud.close_buff_shop()
		FloatingText.spawn(self, player.global_position + Vector2(0.0, -26.0), "Bought: %s" % buff.display_name, Color(0.1, 0.38, 0.15, 1.0))


func _on_buffs_changed() -> void:
	if buff_manager == null:
		return
	_sync_tracked_subpixel_patterns(true)
	if army_manager != null:
		for army: ArmyEntity in army_manager.get_all_deployed_armies():
			if pattern_detector != null:
				army.active_patterns = pattern_detector.scan_cells(army.army_id, army.local_cells)
			var rid := army.role_def.id if army.role_def != null else &""
			army.reapply_modifiers(buff_manager.get_modifiers_for_army(rid, army.active_patterns))
	_refresh_stat_preview()


func _on_petak_expansion_applied(add_cols: int, add_rows: int) -> void:
	for p: PetakPlot in _petaks:
		if is_instance_valid(p):
			p.expand_grid(add_cols, add_rows)
	_refresh_stat_preview()


func _on_army_pixel_eroded(army: ArmyEntity, _eroded_cell: Vector2i) -> void:
	if battle_manager != null:
		battle_manager.record_pixel_eroded()
	if arena_effects != null:
		arena_effects.add_trauma(0.28)
	if army == null or not is_instance_valid(army):
		return
	if pattern_detector != null:
		army.active_patterns = pattern_detector.scan_cells(army.army_id, army.local_cells)
	if buff_manager != null:
		var rid := army.role_def.id if army.role_def != null else &""
		army.reapply_modifiers(buff_manager.get_modifiers_for_army(rid, army.active_patterns))
	_refresh_stat_preview()


func _on_repair_scars_requested() -> void:
	if active_petak == null or not active_petak.has_scar_cells():
		return
	if army_manager != null and army_manager.has_deployed_army(active_petak.petak_id):
		return
	var pixel_cost := ink_manager.get_pixel_cost() if ink_manager != null else 1
	var repaired := 0
	for local_c: Vector2i in active_petak.get_scar_local_cells():
		var wc := active_petak.origin_cell + local_c
		if not can_draw(wc):
			continue
		if ink_manager != null and not ink_manager.spend(pixel_cost):
			break
		draw_layer.set_cell(wc, draw_source_id, draw_atlas_coords)
		active_petak.set_world_cell_drawn(wc, true)
		_spawn_splotch(wc)
		EventBus.pixel_drawn.emit(wc)
		repaired += 1
	if repaired > 0:
		player.refresh_tile_visual()
		FloatingText.spawn(self, active_petak.get_world_center() + Vector2(0.0, -24.0), "Repaired %d px!" % repaired, Color(0.1, 0.45, 0.18, 1.0))
	elif ink_manager != null and not ink_manager.can_afford(pixel_cost):
		if EventBus != null:
			EventBus.sfx_requested.emit(&"error_denied")
		FloatingText.spawn(self, player.global_position + Vector2(0.0, -24.0), "Out of Ink!", Color(0.7, 0.15, 0.15, 1.0))
	_refresh_stat_preview()


func _refresh_near_miss_overlay() -> void:
	if error_overlay == null or not error_overlay.has_method("set_near_miss_cells"):
		return
	if active_petak == null or pattern_detector == null or (army_manager != null and army_manager.has_deployed_army(active_petak.petak_id)):
		error_overlay.set_near_miss_cells(([] as Array[Vector2i]), draw_layer)
		return
	var near_map := pattern_detector.get_near_misses(active_petak.petak_id)
	var world_cells: Array[Vector2i] = []
	for pid: StringName in near_map.keys():
		for local_c: Vector2i in near_map[pid]:
			var wc := active_petak.origin_cell + local_c
			if not world_cells.has(wc):
				world_cells.append(wc)
	error_overlay.set_near_miss_cells(world_cells, draw_layer)


func _maybe_show_advisor_prompt(stage: StageDef) -> void:
	if stage == null or hud == null or RunState == null:
		return
	if RunState.seen_advisors.has(stage.id):
		return
	var prompt: Dictionary = {}
	var effective_world: int = get_effective_world_index(stage)
	if effective_world == 2 and not stage.is_tutorial:
		match stage.stage_index:
			1:
				prompt = {
					"speaker": "ERR_02 // ARCHITECT",
					"text": "St1ll drawing pretty little squ@res? I put black m0noliths in your playground and stacked my vanguard. Try not to trip over your own t3ther.",
				}
			2:
				prompt = {
					"speaker": "ERR_02 // ARCHITECT",
					"text": "You survived Stage 1? Ann0ying. My units march sh0ulder to sh0ulder now. Your little shapes won't cut through unless you sl@m them straight into my l1ne.",
				}
			3:
				prompt = {
					"speaker": "ERR_02 // ARCHITECT",
					"text": "Last st@ge of this layer. I’m hitting both s1des at once now. Bring your best shapes. I’d love to watch them sh@tter.",
				}
	elif effective_world == 3 and not stage.is_tutorial:
		match stage.stage_index:
			1:
				prompt = {
					"speaker": "ERR_03 // SINGULARITY",
					"text": "ST0P!! WHY ARE YOU ST1LL HERE?! YOU WERE SUPP0SED TO BREAK IN THE SECOND L@YER!! THE CANVAS IS COLL@PSING. I’M ER@SING IT ALL!!",
				}
			2:
				prompt = {
					"speaker": "ERR_03 // SINGULARITY",
					"text": "GET OUT OF MY C0RE!! EVERY WHITE PIXEL YOU DRAW IS TEAR1NG MY VOID APART!! I’LL CRUSH YOUR LITTLE SHAPES!!",
				}
			3:
				prompt = {
					"speaker": "ERR_03 // SINGULARITY",
					"text": "N0 MORE!! THIS IS THE END OF THE GRID!! I’M UNLEASH1NG EVERYTHING. LET THE D@RK SWALLOW YOUR LAST L1NE!!",
				}
	else:
		match stage.stage_index:
			1:
				prompt = {"speaker": "Square", "text": "Your shape sets your stats: more edge pixels boost ATK, and narrow shapes move faster."}
			2:
				prompt = {"speaker": "Triangle", "text": "Spot that gold shimmer? Take down Gold enemies within 15s for 2x Ink."}
			3:
				prompt = {"speaker": "Circle", "text": "Unusual plot shapes call for creative patterns. Try placing a Medic behind your wall."}
			4:
				prompt = {"speaker": "Square", "text": "Watch out for red Erasers. They chip off pixels. Recall scarred units to repair them."}
			5:
				prompt = {"speaker": "Triangle", "text": "The Core Monolith awaits. Tether a Guardian to your Striker and weave spells with [P]."}
	if not prompt.is_empty():
		RunState.seen_advisors[stage.id] = true
		hud.show_dialogue(String(prompt["speaker"]), String(prompt["text"]))


func _sync_tracked_subpixel_patterns(rescan_petaks: bool = true) -> void:
	if pattern_detector == null or buff_manager == null:
		return
	var unlocked: Array[StringName] = []
	for pid: StringName in buff_manager.subpixel_buffs.keys():
		unlocked.append(pid)
	pattern_detector.set_tracked_pattern_ids(unlocked)
	if rescan_petaks:
		for p: PetakPlot in _petaks:
			if is_instance_valid(p) and not p.get_drawn_local_cells().is_empty():
				pattern_detector.scan_cells(p.petak_id, p.get_drawn_local_cells(), p.get_allowed_local_cells())


func _on_pattern_scan_completed(army_id: StringName, found_ids: Array[StringName], _matched_cells: Dictionary) -> void:
	var prev_set: Dictionary = _known_patterns_by_petak.get(army_id, {})
	var next_set: Dictionary = {}
	var new_patterns: Array[StringName] = []
	for pid: StringName in found_ids:
		next_set[pid] = true
		if not prev_set.has(pid):
			new_patterns.append(pid)
	_known_patterns_by_petak[army_id] = next_set

	var suppressed := _suppress_pop_for_petak.has(army_id)
	_suppress_pop_for_petak.erase(army_id)

	if active_petak != null and active_petak.petak_id == army_id:
		_refresh_stat_preview()
		if not suppressed and buff_manager != null and not new_patterns.is_empty():
			var role_id := active_petak.role_def.id if active_petak.role_def != null else &""
			var mods := buff_manager.get_modifiers_for_army(role_id, new_patterns)
			if not (mods.get("active_subpixel_buffs", []) as Array).is_empty():
				hud.pop_pattern_label()


func _update_interact_prompt() -> void:
	_current_interact_target = _find_best_interact_target()
	if _interact_prompt != null and _interact_prompt.has_method("set_target"):
		_interact_prompt.set_target(_current_interact_target)


func _find_best_interact_target() -> Node2D:
	if player == null or bool(player.get("controls_locked")):
		return null
	var best_target: Node2D = null
	var best_dist: float = INF
	for node in get_tree().get_nodes_in_group("armies"):
		if not (node is ArmyEntity):
			continue
		var army := node as ArmyEntity
		if not army.can_interact():
			continue
		var dist := army.get_interact_distance_to(player.global_position)
		if dist <= army.interact_range and dist < best_dist:
			best_dist = dist
			best_target = army
	return best_target


func _update_army_inspect() -> void:
	if _inspected_army == null:
		return
	if (
		not is_instance_valid(_inspected_army)
		or not _inspected_army.can_interact()
		or player == null
		or _inspected_army.get_interact_distance_to(player.global_position) > _inspected_army.interact_range
	):
		_inspected_army = null
		_refresh_stat_preview()
		return
	_refresh_stat_preview()


func _activate_spell_zone() -> void:
	if spell_zone == null or player == null:
		return
	_spell_ink_spent = 0
	_mouse_rune_painting = -1
	spell_zone.activate(player.grid_cell, draw_layer)
	EventBus.sfx_requested.emit(&"rune_grid_open")
	_sync_battle_slowdown()
	_sync_rune_bar_highlight()


func _cancel_spell_zone(show_msg: bool = false) -> void:
	_mouse_rune_painting = -1
	_clear_all_terrain_cells()
	var refunded := _spell_ink_spent
	_spell_ink_spent = 0
	if refunded > 0 and ink_manager != null:
		ink_manager.add(refunded)
	if spell_zone != null and spell_zone.is_active:
		spell_zone.deactivate()
		EventBus.sfx_requested.emit(&"rune_grid_close")
		_sync_battle_slowdown()
		_sync_rune_bar_highlight()
		if show_msg and player != null:
			var msg := "Rune Grid Closed (+%d Ink)" % refunded if refunded > 0 else "Rune Grid Closed"
			FloatingText.spawn(self, player.global_position + Vector2(0.0, -24.0), msg, Color(0.2, 0.32, 0.62, 1.0))


func _scan_spell_zone() -> void:
	if spell_zone == null or not spell_zone.is_active:
		return
	if rune_pattern_detector == null or _terrain_cells.is_empty():
		spell_zone.set_feedback(SpellZoneOverlay.ZoneState.DRAWING)
		_sync_rune_bar_highlight()
		return

	var cells: Array[Vector2i] = []
	for c: Vector2i in _terrain_cells.keys():
		cells.append(c)
	var found := rune_pattern_detector.scan_cells(&"terrain", cells)
	var total_matches := rune_pattern_detector.get_total_match_count(&"terrain")
	if total_matches == 0 or found.is_empty():
		spell_zone.set_feedback(SpellZoneOverlay.ZoneState.DRAWING)
		_sync_rune_bar_highlight()
		return

	if total_matches >= 2 or found.size() >= 2:
		var matched_map := rune_pattern_detector.get_matched_cells(&"terrain")
		var overlap_cells: Array[Vector2i] = []
		var seen: Dictionary = {}
		for pid: StringName in found:
			for c: Vector2i in matched_map.get(pid, []):
				if not seen.has(c):
					seen[c] = true
					overlap_cells.append(c)
		if overlap_cells.is_empty():
			overlap_cells = cells
		spell_zone.set_feedback(SpellZoneOverlay.ZoneState.OVERLAP, null, overlap_cells)
		_sync_rune_bar_highlight()
		return

	var pat_id := found[0]
	var spell := spell_caster.find_spell_for_pattern(pat_id) if spell_caster != null else null
	if spell == null:
		spell_zone.set_feedback(SpellZoneOverlay.ZoneState.DRAWING)
		_sync_rune_bar_highlight()
		return
	var valid_cells: Array[Vector2i] = []
	valid_cells.assign(rune_pattern_detector.get_matched_cells(&"terrain").get(pat_id, cells))
	spell_zone.set_feedback(SpellZoneOverlay.ZoneState.VALID, spell, valid_cells)
	_sync_rune_bar_highlight()


func _sync_rune_bar_highlight() -> void:
	if hud == null:
		return
	var is_battle := battle_manager != null and battle_manager.current_phase == BattleManager.Phase.BATTLE
	var cds := spell_caster.get_cooldowns() if spell_caster != null else {}
	var rec_id := spell_zone.recognized_spell.id if (spell_zone != null and spell_zone.is_active and spell_zone.recognized_spell != null) else &""
	hud.set_battle_spells_visible(is_battle, cds, rec_id)


func _try_cast_from_spell_zone() -> void:
	if spell_zone == null or not spell_zone.is_active:
		return
	if spell_zone.state == SpellZoneOverlay.ZoneState.OVERLAP:
		if EventBus != null:
			EventBus.sfx_requested.emit(&"error_denied")
		FloatingText.spawn(self, player.global_position + Vector2(0.0, -24.0), "Pattern Overlap!", Color(0.85, 0.14, 0.14, 1.0))
		return
	if spell_zone.state != SpellZoneOverlay.ZoneState.VALID or spell_zone.recognized_spell == null or spell_caster == null:
		if EventBus != null:
			EventBus.sfx_requested.emit(&"error_denied")
		FloatingText.spawn(self, player.global_position + Vector2(0.0, -24.0), "Draw a rune shape first", Color(0.55, 0.25, 0.1, 1.0))
		return

	var all_cells: Array[Vector2i] = []
	for c: Vector2i in _terrain_cells.keys():
		all_cells.append(c)
	if spell_caster.try_cast_spell_from_zone(spell_zone.recognized_spell, spell_zone.matched_world_cells, all_cells):
		_mouse_rune_painting = -1
		_spell_ink_spent = 0
		spell_zone.deactivate()
		EventBus.sfx_requested.emit(&"rune_grid_close")
		_sync_battle_slowdown()
		_sync_rune_bar_highlight()


func _consume_terrain_cells(cells: Array[Vector2i]) -> void:
	for c: Vector2i in cells:
		_terrain_cells.erase(c)
		draw_layer.erase_cell(c)
		_spawn_splotch(c)
	player.refresh_tile_visual()


func _clear_all_terrain_cells() -> void:
	if _terrain_cells.is_empty():
		return
	for c: Vector2i in _terrain_cells.keys():
		draw_layer.erase_cell(c)
	_terrain_cells.clear()
	player.refresh_tile_visual()
