class_name BasicsTutorial
extends Node
## L-08: the single step-by-step tutorial (replaces Tutorial 1-3 on the title
## screen). Each step shows one dialogue line and one checklist goal (L-07),
## and advances when the game state shows the player did it.

enum Step {
	MOVE, DRAW_MODE, DRAW, ERASE, DEPLOY, LASSO, GUARDIAN, MEDIC, TETHER,
	START_WAVE, RUNE, FINISH_WAVE, SHOP, LAST_WAVE, DONE,
}

const MIN_DRAWN_PIXELS := 4
const MIN_WALK_TILES := 3

## [goal shown in the checklist, dialogue shown when the step starts]
const STEPS: Array = [
	["Walk with W A S D",
		"Welcome! Walk around with W A S D. Take a few steps."],
	["Switch to Draw mode (2)",
		"Your army is drawn pixel by pixel. Press 2, or click Draw at the top left, to switch to Draw mode."],
	["Draw 4 pixels in the Striker plot",
		"Walk into the Striker plot on the right. Every tile you walk over in Draw mode becomes a pixel and costs 1 ink. Draw at least 4 pixels."],
	["Erase a pixel (hold Shift)",
		"Made a mistake? Hold Shift while walking, or press 3 for Erase mode, to remove a pixel. Its ink comes back."],
	["Deploy the Striker (Enter)",
		"More pixels give more HP, and pixels on the edge add attack. When you like the shape, stand in the plot and press Enter to deploy it."],
	["Lasso it: L, walk, L again",
		"Deployed armies can be moved. Stand near the Striker and press L to lasso it, walk to drag it, then press L again to let go. Let go while walking to throw it."],
	["Draw and deploy the Guardian",
		"Press 1 for Walk mode when you just want to move. The Guardian plot is below the Striker. Draw a Guardian and deploy it: it links itself to your Striker and blocks part of the damage aimed at allies near it."],
	["Draw and deploy the Medic",
		"The Medic plot is on the left. A Medic heals allies inside its green ring, and in battle it walks to whoever needs it. Draw and deploy one."],
	["Tether: T at Medic, T at Guardian",
		"The line between Striker and Guardian is a tether: tethered armies stay close. Make your own: press T next to the Medic, then T next to the Guardian."],
	["Hold Enter to Start Wave",
		"Your team is ready. Hold Enter until the wave banner fills. Armies fight on their own, and you can still lasso and tether them."],
	["Cast a rune: P, draw +, Enter",
		"You can fight too. Press P (or right-click) to open the rune grid around you, hold Space while walking (or click tiles) to draw a plus (+), then press Enter to cast Heal. The bar at the bottom shows every rune."],
	["Win the wave",
		"Now finish off the enemies."],
	["Buy a buff, then close the shop",
		"Between waves the Buff Shop opens. Buffs cost ink. A pattern buff powers up any army whose drawing contains its shape. Buy one if you can, then close the shop."],
	["Start the last wave and win",
		"Fix or redeploy your armies if you like (press E next to an army), then hold Enter to start the last wave."],
	["Tutorial complete", ""],
]

var _level: Node
var _step: int = Step.MOVE
var _spawn_cell: Vector2i
var _erased := false
var _released := false
var _medic_tethered := false
var _spell_cast := false
var _shop_closed := false


func setup(level: Node) -> void:
	_level = level
	_spawn_cell = level.player.grid_cell
	EventBus.pixel_erased.connect(func(_c: Vector2i) -> void: _erased = true)
	EventBus.army_released.connect(func(_id: StringName) -> void: _released = true)
	EventBus.armies_tethered.connect(func(a: StringName, b: StringName) -> void:
		if a == &"army_3" or b == &"army_3":
			_medic_tethered = true
	)
	if level.spell_caster != null:
		level.spell_caster.spell_cast.connect(func(_s: SpellDef, _p: Vector2) -> void: _spell_cast = true)
	if level.hud != null:
		level.hud.buff_shop_closed.connect(func() -> void: _shop_closed = true)
	_enter_step(Step.MOVE)


func _process(_delta: float) -> void:
	if _level == null or _step >= Step.DONE:
		return
	var advanced := false
	while _step < Step.DONE and _is_step_done(_step):
		_step += 1
		_reset_flags_for(_step)
		advanced = true
	if advanced:
		_enter_step(_step)


## Checklist lines for the HUD: the step just finished and the current one.
func get_objective_items() -> Array:
	var items: Array = []
	if _step > 0 and _step < Step.DONE:
		items.append({"text": STEPS[_step - 1][0], "done": true})
	var goal: String = STEPS[_step][0]
	if _step == Step.LASSO and not _has_army(&"army_1"):
		goal = "Deploy the Striker again (Enter)"
	items.append({"text": goal, "done": _step >= Step.DONE})
	items.append({"text": "Tutorial %d/%d" % [mini(_step + 1, Step.DONE), Step.DONE], "note": true})
	return items


func _enter_step(step: int) -> void:
	var msg: String = STEPS[step][1]
	if not msg.is_empty():
		_level.call_deferred("_show_tutorial_message", msg)


## Event flags only count once their step is active, so doing something early
## (e.g. erasing before the erase step) still asks for it again.
func _reset_flags_for(step: int) -> void:
	match step:
		Step.ERASE:
			_erased = false
		Step.LASSO:
			_released = false
		Step.TETHER:
			_medic_tethered = false
		Step.RUNE:
			_spell_cast = false
		Step.SHOP:
			_shop_closed = false


func _is_step_done(step: int) -> bool:
	var phase: int = _level.battle_manager.current_phase if _level.battle_manager != null else BattleManager.Phase.PREP
	match step:
		Step.MOVE:
			var d: Vector2i = _level.player.grid_cell - _spawn_cell
			return absi(d.x) + absi(d.y) >= MIN_WALK_TILES
		Step.DRAW_MODE:
			return _level.current_mode == _level.Mode.DRAW
		Step.DRAW:
			var petak: PetakPlot = _level.find_petak_by_id(&"army_1")
			return _has_army(&"army_1") or (petak != null and petak.get_drawn_local_cells().size() >= MIN_DRAWN_PIXELS)
		Step.ERASE:
			return _erased
		Step.DEPLOY:
			return _has_army(&"army_1")
		Step.LASSO:
			# Letting go over its own plot during prep pulls the army back into
			# the plot; the step then waits for a redeploy and another throw.
			return _released and _has_army(&"army_1")
		Step.GUARDIAN:
			return _has_army(&"army_2")
		Step.MEDIC:
			return _has_army(&"army_3")
		Step.TETHER:
			return _medic_tethered
		Step.START_WAVE:
			return phase != BattleManager.Phase.PREP
		Step.RUNE:
			# If the wave ends before a cast, move on rather than block the lesson.
			return _spell_cast or phase != BattleManager.Phase.BATTLE
		Step.FINISH_WAVE:
			return phase != BattleManager.Phase.BATTLE
		Step.SHOP:
			var shop_open: bool = _level.hud.buff_shop_view.visible or _level.hud.is_wave_clear_transition_active()
			return _shop_closed or not shop_open or phase == BattleManager.Phase.BATTLE
		Step.LAST_WAVE:
			return phase == BattleManager.Phase.VICTORY
	return false


func _has_army(army_id: StringName) -> bool:
	return _level.army_manager != null and _level.army_manager.has_deployed_army(army_id)
