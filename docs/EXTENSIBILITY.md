# Singularity — Data-Driven Extensibility Guide (`Q-06`)

`DataRegistry` (`scripts/data/data_registry.gd`) automatically discovers and loads all `.tres` resources under `res://data/` at boot. Adding new gameplay content requires **zero GDScript changes**.

---

## 1. Adding a Subpixel or Spell Pattern (`data/patterns/`)
1. Create a new `PatternDef` resource (`res://data/patterns/<id>.tres`).
2. Set `id` (unique `StringName`), `pattern_group` (`&"subpixel"` for army buffs or `&"rune"` for battle spells), and `tile_mask` (`Array[Vector2i]` normalized to top-left `(0,0)`).
3. Toggle `rotation_allowed` (allow 90° rotations) and `allow_extra_pixels`.
4. Optional: assign a custom `Sprite2D` scene to `sprite_scene` (see `scenes/patterns/`). If omitted, `PatternDef` auto-renders a crisp pixel-grid sprite.

## 2. Adding a Buff (`data/buffs/`)
1. Create a `BuffDef` resource (`res://data/buffs/<id>.tres`).
2. Choose `category`: `0` (`SUBPIXEL_PATTERN`), `1` (`PERMANENT`), `2` (`MULTI_WAVE`), or `3` (`PETAK_EXPANSION`).
3. For `SUBPIXEL_PATTERN`: set `pattern_id` and populate `role_effects` (`RoleBuffEffect` entries mapping `role_id`, `stat_target`, `value`, `hard_cap`). Buff cards automatically hide pattern-name text spoilers and render the visual grid mask.
4. For `MULTI_WAVE`: set `duration_waves > 0`. For `PETAK_EXPANSION`: use `stat_target = 7` (`PETAK_ROW`) or `8` (`PETAK_COL`).

## 3. Adding an Enemy (`data/enemies/`)
1. Create an `EnemyDef` resource (`res://data/enemies/<id>.tres`).
2. Define `pixel_mask` (`Array[Vector2i]`), combat stats (`max_hp`, `attack_damage`, `attack_interval`, `move_speed`, `attack_range_px`, `ink_reward`), `visual_color`, and `counter_hint` (automatically displayed on the Prep-phase `WaveIntelPanel`).
3. Set `destroys_pixels = true` for Eraser-type threats, or `is_gold_variant_allowed = true` for 2x Ink Gold eligibility.

## 4. Adding a Role (`data/roles/`) or Spell (`data/spells/`)
* **Role:** Create a `RoleDef` in `data/roles/<id>.tres` configuring `hp_per_pixel`, `default_petak_size` (or `custom_petak_cells`), `aura_radius_px`, `special_ability_id`, and `requires_tethered_host`.
* **Spell:** Create a `SpellDef` in `data/spells/<id>.tres` referencing a `&"rune"` `pattern_id`, `effect_type`, `cooldown_sec`, `magnitude`, `duration_sec`, `radius_px` (plus `short_name` / `bar_order` for the rune bar, and `knockback_speed` for blasts). There is no ink cost field: a rune costs 1 Ink per pixel drawn, so its price is the size of its pattern.

## 5. Adding a Stage (`data/stages/` + `scenes/levels/`)
1. Create a `StageDef` in `data/stages/stage_XX.tres` with `stage_index`, `starting_ink`, `petaks` (`PetakPlacement` array supporting custom `override_cells` / `protected_cells`), and `waves` (`WaveDef` / `WaveSpawnEntry`).
2. In Godot, create an inherited scene from `scenes/levels/StageBase.tscn` (`StageX.tscn`), set `BattleManager.stage_def`, paint `SolidLayer` walls, and optionally place `NeutralZone.tscn` instances.
