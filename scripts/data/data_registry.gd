extends Node
## Read-only registry loading data Resources from res://data/ so adding new
## roles, patterns, buffs, enemies, spells, stages, or sfx requires zero code changes.

const BALANCE_PATH := "res://data/balance/default_balance.tres"
const ROLES_DIR := "res://data/roles"
const PATTERNS_DIR := "res://data/patterns"
const BUFFS_DIR := "res://data/buffs"
const ENEMIES_DIR := "res://data/enemies"
const SPELLS_DIR := "res://data/spells"
const STAGES_DIR := "res://data/stages"
const SFX_DIR := "res://data/sfx"

var balance: GameBalance
var roles: Dictionary = {} # StringName -> RoleDef
var patterns: Dictionary = {} # StringName -> PatternDef
var buffs: Dictionary = {} # StringName -> BuffDef
var enemies: Dictionary = {} # StringName -> EnemyDef
var spells: Dictionary = {} # StringName -> SpellDef
var stages: Dictionary = {} # StringName -> StageDef
var sfx: Dictionary = {} # StringName -> SfxDef


func _ready() -> void:
	reload_all()


## Reloads all data directories into typed lookup dictionaries.
func reload_all() -> void:
	balance = load(BALANCE_PATH) as GameBalance
	if balance == null:
		balance = GameBalance.new()

	roles = _load_dir(ROLES_DIR, RoleDef)
	patterns = _load_dir(PATTERNS_DIR, PatternDef)
	buffs = _load_dir(BUFFS_DIR, BuffDef)
	enemies = _load_dir(ENEMIES_DIR, EnemyDef)
	spells = _load_dir(SPELLS_DIR, SpellDef)
	stages = _load_dir(STAGES_DIR, StageDef)
	sfx = _load_dir(SFX_DIR, SfxDef)


func get_role(id: StringName) -> RoleDef:
	return roles.get(id) as RoleDef


func get_pattern(id: StringName) -> PatternDef:
	return patterns.get(id) as PatternDef


func get_buff(id: StringName) -> BuffDef:
	return buffs.get(id) as BuffDef


func get_enemy(id: StringName) -> EnemyDef:
	return enemies.get(id) as EnemyDef


func get_spell(id: StringName) -> SpellDef:
	return spells.get(id) as SpellDef


func get_stage(id: StringName) -> StageDef:
	return stages.get(id) as StageDef


func get_all_patterns() -> Array[PatternDef]:
	var out: Array[PatternDef] = []
	for p: PatternDef in patterns.values():
		out.append(p)
	return out


func get_all_buffs() -> Array[BuffDef]:
	var out: Array[BuffDef] = []
	for b: BuffDef in buffs.values():
		out.append(b)
	return out


func get_ordered_stages() -> Array[StageDef]:
	var out: Array[StageDef] = []
	for s: StageDef in stages.values():
		out.append(s)
	out.sort_custom(func(a: StageDef, b: StageDef) -> bool:
		return a.stage_index < b.stage_index
	)
	return out


func _load_dir(dir_path: String, expected_type: Variant) -> Dictionary:
	var result: Dictionary = {}
	var files := _list_tres_files(dir_path)
	for file_name: String in files:
		var full_path := dir_path.path_join(file_name)
		var res := ResourceLoader.load(full_path)
		if res != null and is_instance_of(res, expected_type):
			var id_val: StringName = res.get("id")
			if id_val != &"":
				result[id_val] = res
	return result


func _list_tres_files(dir_path: String) -> PackedStringArray:
	var seen: Dictionary = {}
	var out: PackedStringArray = []
	var listed := ResourceLoader.list_directory(dir_path)
	for entry: String in listed:
		var clean := entry.trim_suffix(".remap")
		if clean.ends_with(".tres") and not seen.has(clean):
			seen[clean] = true
			out.append(clean)
	return out
