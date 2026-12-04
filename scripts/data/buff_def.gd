class_name BuffDef
extends Resource
## Data definition for wave shop, permanent, multi-wave, petak, and subpixel buffs (E-11).

## RUNE_UNLOCK (B-20) opens a rune spell for the rest of the run.
enum Category { SUBPIXEL_PATTERN, PERMANENT, MULTI_WAVE, PETAK_EXPANSION, RUNE_UNLOCK }
enum StatTarget {
	ATK_FLAT,
	ATK_MULT,
	HP_PER_PIXEL,
	SPEED_MULT,
	DAMAGE_REDUCTION,
	ENEMY_SLOW,
	INK_BONUS,
	PETAK_ROW,
	PETAK_COL,
	HITBOX_SHRINK,
}

@export var id: StringName = &""
@export var display_name: String = ""
@export_multiline var description: String = ""
@export var category: Category = Category.SUBPIXEL_PATTERN
## Target role id (&"" applies globally or uses role_effects for subpixel patterns).
@export var target_role_id: StringName = &""
## Pattern required to activate this buff when category == SUBPIXEL_PATTERN.
@export var pattern_id: StringName = &""
## Spell opened when category == RUNE_UNLOCK (B-20).
@export var spell_id: StringName = &""
## Per-role effects assigned to this pattern (one unified pattern buff, different effects per role).
@export var role_effects: Array[RoleBuffEffect] = []
@export var stat_target: StatTarget = StatTarget.ATK_FLAT
@export var value: float = 0.0
## Additive hard cap (<= 0.0 means uncapped).
@export var hard_cap: float = 0.0
@export var cost_ink: int = 5
## 0 = stage/permanent, > 0 = lasts N waves (E-07).
@export var duration_waves: int = 0
@export_range(0.05, 10.0, 0.05) var rarity_weight: float = 1.0


## Returns the effect dictionary { "stat_target", "value", "hard_cap" } for a given role,
## or empty dictionary if this buff does not apply to that role.
func get_effect_for_role(role_id: StringName) -> Dictionary:
	if not role_effects.is_empty():
		for entry: RoleBuffEffect in role_effects:
			if entry != null and (entry.role_id == role_id or entry.role_id == &""):
				return {
					"stat_target": entry.stat_target,
					"value": entry.value,
					"hard_cap": entry.hard_cap,
				}
		return {}

	if target_role_id == &"" or target_role_id == role_id:
		return {
			"stat_target": int(stat_target),
			"value": value,
			"hard_cap": hard_cap,
		}
	return {}


func get_short_effect_text(role_id: StringName = &"") -> String:
	var eff := get_effect_for_role(role_id) if role_id != &"" else {"stat_target": int(stat_target), "value": value}
	if eff.is_empty():
		return ""
	return format_short_effect(int(eff["stat_target"]), float(eff["value"]), description)


func get_effect_callout_text(role_id: StringName = &"") -> String:
	var eff := get_effect_for_role(role_id) if role_id != &"" else {"stat_target": int(stat_target), "value": value}
	if eff.is_empty():
		return ""
	return format_effect_callout(int(eff["stat_target"]), float(eff["value"]), description)


## Builds multi-line role summary text for a unified subpixel pattern card.
func get_shop_effects_summary() -> String:
	if category != Category.SUBPIXEL_PATTERN or role_effects.is_empty():
		return get_effect_callout_text(target_role_id)
	var lines: PackedStringArray = []
	for entry: RoleBuffEffect in role_effects:
		if entry == null:
			continue
		var rname := "All"
		if entry.role_id != &"":
			rname = String(entry.role_id).capitalize()
			if DataRegistry != null:
				var rdef := DataRegistry.get_role(entry.role_id)
				if rdef != null and not rdef.display_name.is_empty():
					rname = rdef.display_name
		lines.append("%s: %s" % [rname, format_effect_callout(entry.stat_target, entry.value, description)])
	return "\n".join(lines)


static func format_short_effect(target: int, val: float, fallback: String = "") -> String:
	match target:
		StatTarget.HP_PER_PIXEL:
			return "+%d HP/px" % roundi(val)
		StatTarget.ATK_FLAT:
			return "+%d ATK" % roundi(val)
		StatTarget.ATK_MULT:
			return "+%d%% ATK" % roundi(val * 100.0)
		StatTarget.SPEED_MULT:
			return "+%d%% SPD" % roundi(val * 100.0)
		StatTarget.DAMAGE_REDUCTION:
			return "-%d%% DMG" % roundi(val * 100.0)
		StatTarget.ENEMY_SLOW:
			return "-%d%% Enemy SPD" % roundi(val * 100.0)
		StatTarget.INK_BONUS:
			return "+%d Ink" % roundi(val)
		StatTarget.PETAK_ROW:
			return "+%d Row" % roundi(val)
		StatTarget.PETAK_COL:
			return "+%d Col" % roundi(val)
		StatTarget.HITBOX_SHRINK:
			return "-%d%% Size" % roundi(val * 100.0)
	return fallback


static func format_effect_callout(target: int, val: float, fallback: String = "") -> String:
	match target:
		StatTarget.HP_PER_PIXEL:
			return "Increase HP/px by %d" % roundi(val)
		StatTarget.ATK_FLAT:
			return "Increase Attack by %d" % roundi(val)
		StatTarget.ATK_MULT:
			return "Increase Attack by %d%%" % roundi(val * 100.0)
		StatTarget.SPEED_MULT:
			return "Increase Speed by %d%%" % roundi(val * 100.0)
		StatTarget.DAMAGE_REDUCTION:
			return "Reduce Damage by %d%%" % roundi(val * 100.0)
		StatTarget.ENEMY_SLOW:
			return "Slow Enemies by %d%%" % roundi(val * 100.0)
		StatTarget.INK_BONUS:
			return "Gain +%d Bonus Ink" % roundi(val)
		StatTarget.PETAK_ROW:
			return "Expand Plot +1 Row"
		StatTarget.PETAK_COL:
			return "Expand Plot +1 Col"
		StatTarget.HITBOX_SHRINK:
			return "Shrink Hitbox by %d%%" % roundi(val * 100.0)
	return fallback
