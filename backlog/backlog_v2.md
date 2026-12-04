# **Back to Basics Battler (Singularity): Design Rules & Product Backlog (v2)**

*Theme: Back to basics. Everything is built from one primitive, the pixel. Complexity comes from shape.*  
*Pitch: Draw your army pixel by pixel, tether it, lasso it, and fight beside it.*  
*Last Updated: December 1, 2026*

---

# **System Conventions & Priorities**

* **Priority Definitions:**  
  * **P0:** Critical core functionality. Cannot ship without it.  
  * **P1:** Strongly recommended (adds depth, replayability, and polish).  
  * **P2:** Stretch goals / cut candidates if time-boxed.
* **Estimation Points:** 1 pt ≈ 2 hours, 3 pts ≈ 0.5 days, 5 pts ≈ 1 full day.
* **Status Tags (Updated for v2):**
  * `[DONE]` — Implemented and integrated in the codebase/scenes.
  * `[PARTIAL]` — Core logic or schema exists; specific UI, content, or edge behavior remains.
  * `[NEW]` — Not yet implemented.
  * `[DROP]` — Cut from scope.

---

# **1. Architecture & Codebase Snapshot (v2)**

* **Inherited Stage Scenes:** `scenes/levels/StageBase.tscn` holds all shared managers, layers, player, effects, and HUD. `Stage1.tscn`–`Stage5.tscn` inherit from `StageBase.tscn` and override only `BattleManager.stage_def`, `SolidLayer.tile_map_data`, petaks, and neutral zones.
* **Modular Scripts:**
  * `scripts/level.gd`: Stage coordinator, input routing (`Walk/Draw/Erase`, `Space` hold-to-draw, `Deploy/Lasso/Tether`), and phase/buff orchestration.
  * `scripts/world/arena_effects.gd`: Camera zoom smoothing, screen haze shader uniforms, ambient particles, and ink splotches.
  * `scripts/ui/stat_preview_panel.gd` & `scripts/ui/buff_shop_panel.gd`: Dedicated HUD controllers attached inside `scenes/ui/GameHUD.tscn`.
  * `scripts/army/`: `army_entity.gd`, `army_manager.gd`, `stat_calculator.gd`.
  * `scripts/battle/`: `battle_manager.gd`, `enemy_entity.gd`, `spell_caster.gd`, `barricade_entity.gd`, `edge_telegraph.gd`, `spell_pulse_vfx.gd`.
  * `scripts/drawing/pattern_detector.gd`, `scripts/world/petak_plot.gd`, `scripts/world/neutral_zone.gd`, `scripts/manipulation/manipulation_controller.gd`, `scripts/economy/{ink_manager,buff_manager}.gd`.
* **Data-Driven Registry:** `DataRegistry` autoload loads `.tres` assets from `data/{balance,buffs,enemies,patterns,roles,spells,stages}/`.

---

# **2. Rules & Decisions (Updated v2)**

* **Drawing & Slowdown:** Modes `1` (Walk), `2` (Draw), `3` (Erase), plus **`Space` hold-to-draw** while in Walk mode (release `Space` returns to Walk). `Shift` toggles auto-walk. During active battle waves, entering Draw mode or holding `Space` triggers battle time slowdown (~30%).
* **Drawing Boundaries:** `PatternDetector` & `PetakPlot` stay decoupled from enemies/buffs/story and only emit signals. Surviving armies persist across waves within a stage, and reset cleanly between stages and on stage retry/restart.
* **Roles (`data/roles/`):**
  * **Striker:** Primary attacker; outer edge pixels scale ATK.
  * **Guardian (`15 HP/px`):** Absorbs up to 50% of incoming damage within `aura_radius_px` (covers player + nearby allies); requires a tethered host army to deploy; orphaned Guardians warn in HUD; recycling a tethered host requires confirmation.
  * **Medic (`1 HP/px/sec`):** Pulses healing to nearby allies and the player (`aura_radius_px`), is directly targetable by enemies, drops healing output as pixels are destroyed, and gives 50% protection against pixel destruction in range.
* **Subpixel Buffs & Near-Miss Visual Rule (NEW v2 Clarification):**
  * Subpixel buff cards and Near-Miss overlays must **not spoil pattern names with text** (e.g., avoid `"T-Crest"`, `"2x2"` labels). Display the **actual pixel pattern visually** (and blinking missing-cell highlights) so the player deduces the shape themselves.
* **Manipulation (`ManipulationController`):**
  * **Lasso (`L`):** Grabs nearest army with physical rope lag; releasing imparts air-hockey velocity & friction. Held armies cannot attack (Guardians keep absorbing).
  * **Tether (`T`):** Links two armies (or untethers on repeat); tethered partners follow lassoed armies with spring physics.
* **Battle Spell Stencils:** Draw `Plus` (Heal), `Bolt` (Speed), or `Box` (Barricade) in world Draw space (`SpellCaster`) during battle at ink cost: 1 Ink per pixel drawn in the 5x5 spell zone, refunded on cancel, spent on cast (no per-spell cost field).
* **Gold Enemies & Neutral Zones:**
  * **Gold Enemy:** Glowing animated white-to-gold wave outline; killing within `15s` awards `2x` ink.
  * **Neutral Zones:** `NeutralZone.tscn` reduces incoming damage (`0.65x`) for all entities inside (allies, player, and enemies), placed on `Stage2`–`Stage5`.

---

# **3. Milestone Status Overview**

| Milestone | Key Outcome | Status | Notes |
| :---- | :---- | :---- | :---- |
| **M1: Core Battle** | Petak drawing, shape stats, deployment, auto-battle, win/loss loop. | **Completed** | All core loops implemented in `StageBase` + managers. |
| **M2: Manipulation & Roles** | Lasso, Tether, Striker + Guardian + Medic, Player HP. | **Completed** | All 3 roles (`striker`, `guardian`, `medic`), rope, and spring tether live. |
| **M3: Economy & Depth** | Unified Ink, Buff Shop, Subpixel Buffs, Spell Stencils, Gold Enemies. | **Completed** | Visual pattern cards, timed/expansion/density/hitbox buffs, & near-miss visuals done. |
| **M4: Content & Polish** | 5 Stages, Neutral Zones, Menus, Intro/Outro, Scars, Audio, QA. | **In Progress** | Non-asset backlog done (Tutorials, Intro/Outro, Scars, Wave Intel, Stars, Pickups, Exports); Audio (`S-01`–`S-03`) & playtest/itch remain. |

---

# **4. Product Backlog (v2)**

## **Epic C: Core Framework**

| ID | Item | Acceptance Criteria / Notes | Pri | Pts | Status |
| :---- | :---- | :---- | :---- | :---- | :---- |
| C-01 | Grid & Camera | Follow camera with smooth zoom (`ArenaEffects`) + dotted paper grid. | P0 | 0 | `[DONE]` |
| C-02 | Movement | 8-direction grid movement, Shift auto-walk, and input buffering. | P0 | 0 | `[DONE]` |
| C-03 | Mode Switching | `1`/`2`/`3` modes + `Space` hold-to-draw in Walk mode; HUD indicators. | P0 | 0 | `[DONE]` |
| C-04 | Petak Drawing Rules | Drawing restricted inside active petak bounds; protected/wall tiles enforced. | P0 | 3 | `[DONE]` |
| C-05 | Pattern Data Schema | `PatternDef` (`.tres`) with `id`, `cells`, `allow_rotation`, etc. | P0 | 3 | `[DONE]` |
| C-06 | Pattern Detector | Scans drawn cells across rotations; emits `pattern_found` / `pattern_near_miss`. | P0 | 5 | `[DONE]` |
| C-07 | Near-Miss Visual Overlay | Blinking cell highlight & non-spoiler `PatternSpriteSlot` thumbnails in `StatPreviewPanel` (`"1px short:"`). | P1 | 2 | `[DONE]` |
| C-08 | Void/Hazard Layer | `SolidLayer` blocks movement while world stencils/petaks work independently. | P1 | 3 | `[DONE]` |
| C-09 | Diagonal Rules | Connected components treat diagonal neighbors as connected (`shape_utils.gd`). | P0 | 1 | `[DONE]` |

## **Epic D: Army Drawing, Stats & Deployment**

| ID | Item | Acceptance Criteria / Notes | Pri | Pts | Status |
| :---- | :---- | :---- | :---- | :---- | :---- |
| D-01 | Petak System | World-space `PetakPlot` supporting rectangular & `custom_local_cells` shapes (e.g. L-shape/hollow). | P0 | 5 | `[DONE]` |
| D-02 | Shape Conversion | Drawn cells convert into `ArmyEntity`; 1-pixel armies valid. | P0 | 5 | `[DONE]` |
| D-03 | Stat Calculation | `StatCalculator`: HP, ATK (edge pixels), Speed (width), role multipliers, subpixel bonuses. | P0 | 3 | `[DONE]` |
| D-04 | Live Stat Preview | `StatPreviewPanel` shows HP, ATK, Speed, subpixel pattern badges & near-miss cue while drawing. | P0 | 3 | `[DONE]` |
| D-05 | Deploy Confirmation | `Enter`/HUD button triggers deploy & floating army preview; updates deployed armies cleanly. | P0 | 3 | `[DONE]` |
| D-06 | Wave & Stage Reset Rules | Surviving armies persist across waves within a stage and reset between stages and on retry/restart. | P0 | 3 | `[DONE]` |
| D-07 | Recycle Function | Refunds `floor(pixels / 2)` ink; requires confirmation if unit hosts a tethered Guardian. | P0 | 2 | `[DONE]` |
| D-08 | Pixel Scars | Eraser (`destroys_pixels`) removes pixels (`pop_back()`), triggers live pattern/buff rescan, and marks scar tiles on petak/unit. | P1 | 3 | `[DONE]` |
| D-09 | Scar Repair | Draw scarred cells or click `Repair Scars` in Prep/Inter-wave to restore lost scar pixels cleanly at 1 Ink/px. | P1 | 2 | `[DONE]` |
| D-10 | Mirror Draw | Toggle `[M]` to draw/erase symmetrically across the active petak's horizontal axis. | P2 | 3 | `[DONE]` |

## **Epic R: Roles**

| ID | Item | Acceptance Criteria / Notes | Pri | Pts | Status |
| :---- | :---- | :---- | :---- | :---- | :---- |
| R-01 | Role Data Schema | `RoleDef` `.tres` defines HP/px, role perks, aura radius, default footprint. Loads Striker, Guardian, Medic. | P0 | 3 | `[DONE]` |
| R-02 | Striker | Offensive unit; edge pixels add directly to ATK. | P0 | 2 | `[DONE]` |
| R-03 | Guardian | Requires tethered host to deploy; absorbs up to 50% hit damage (`15 HP/px`); orphaned warning supported. | P0 | 5 | `[DONE]` |
| R-04 | Guardian & Medic Visuals | Visible aura ring rendered during prep & battle for aura roles. | P1 | 2 | `[DONE]` |
| R-05 | Medic | Pulses `1 HP/px/sec` healing to nearby allies & player; slows pixel destruction by 50%; targetable. | P1 | 3 | `[DONE]` |
| R-06 | Role Unlocks / Expansion | Petak expansion wired (`PetakPlot.expand_grid` + `petak_expand_col`/`row` buffs) and Medic/Guardian stage progression active. | P1 | 2 | `[DONE]` |

## **Epic M: Manipulation Mechanics**

| ID | Item | Acceptance Criteria / Notes | Pri | Pts | Status |
| :---- | :---- | :---- | :---- | :---- | :---- |
| M-01 | Lasso System | `L` grabs nearest army with rope lag; `L` releases with air-hockey glide & friction; pauses unit attacks. | P0 | 5 | `[DONE]` |
| M-02 | Tether System | `T` links Army A and Army B (and Guardian-host constraint); `T` unlinks. | P0 | 5 | `[DONE]` |
| M-03 | Interaction Rules | Tethered partner follows lassoed army via spring physics; lassoed Guardians still absorb. | P1 | 3 | `[DONE]` |
| M-04 | Visual Effects | Dynamic rope, tether link lines, and focus selection highlights rendered in `ManipulationController`. | P1 | 3 | `[DONE]` |

## **Epic B: Battle System**

| ID | Item | Acceptance Criteria / Notes | Pri | Pts | Status |
| :---- | :---- | :---- | :---- | :---- | :---- |
| B-01 | Battle Loop | Untimed Prep → real-time Battle → Wave Clear / Victory / Defeat transitions. | P0 | 5 | `[DONE]` |
| B-02 | Wave Controller | Multi-wave spawning, `EdgeTelegraph` directional markers (incl. gold cue), inter-wave prep. | P0 | 5 | `[DONE]` |
| B-03 | Player Health | Player HP bar, damage handling, Medic/spell healing, defeat trigger. | P0 | 3 | `[DONE]` |
| B-04 | Enemy Targeting | Nearest target acquisition with priority rules across armies, player, and barricades. | P0 | 3 | `[DONE]` |
| B-05 | Enemy Data Schema | `EnemyDef` `.tres` configures pixel mask, speed, HP, damage, `destroys_pixels`, `is_gold_variant_allowed`. | P0 | 3 | `[DONE]` |
| B-06 | Starter Enemy Roster | `line_runner`, `block_tank`, `swarm_dot`, `eraser`, `boss_core` `.tres` + runtime behaviors. | P0 | 8 | `[DONE]` |
| B-07 | Battle Ink Rewards | Ink awarded on kills & wave clears with floating text feedback & HUD counter. | P0 | 2 | `[DONE]` |
| B-08 | Gold Enemy | White-to-gold wave-pulsing outline; `2x` ink reward if killed within 15 seconds. | P0 | 3 | `[DONE]` |
| B-09 | Battle Slowdown | Time slows (~30%) when in Draw mode or holding `Space` to draw mid-battle. | P0 | 2 | `[DONE]` |
| B-10 | Spell Stencils | Draw `Plus` (Heal), `Bolt` (Speed), `Box` (Barricade) stencils mid-battle using ink + `SpellPulseVfx`. | P0 | 5 | `[DONE]` |
| B-11 | Spell Data Config | `SpellDef` `.tres` schema + 3 spell configs (`plus_heal`, `bolt_speed`, `box_barricade`). | P1 | 2 | `[DONE]` |
| B-12 | Neutral Zones | `NeutralZone.tscn` mitigates damage (`0.65x`) for all entities inside. | P1 | 3 | `[DONE]` |
| B-13 | Zone Pickups | Spawns temporary `ZonePickup` buffs (`+3 Ink`, `+18 HP`, `Zone Haste`) inside Neutral Zones mid-wave. | P2 | 3 | `[DONE]` |
| B-14 | Result Screen | Stage end overlay with victory/defeat, 1–3 star rating (Stage Cleared, Pixel Integrity, Ink Mastery), & retry/next stage. | P1 | 2 | `[DONE]` |

## **Epic E: Economy & Buffs**

| ID | Item | Acceptance Criteria / Notes | Pri | Pts | Status |
| :---- | :---- | :---- | :---- | :---- | :---- |
| E-01 | Unified Ink Pool | `InkManager`: 1 pixel = 1 ink, 100% refund on prep erase, 50% on deploy recycle. | P0 | 3 | `[DONE]` |
| E-02 | Buff Selection | `BuffManager` rolls 3 compatible offers between waves; `BuffShopView` + `try_purchase()` validation. | P0 | 5 | `[DONE]` |
| E-03 | Subpixel Buffs | Pattern-triggered role boosts (`striker_2x2_atk`, `striker_t_hp`, `striker_line3_spd`, `guardian_*`, `medic_*`). | P0 | 5 | `[DONE]` |
| E-04 | Replacement Warning | Confirmation dialog when purchasing a subpixel buff that overwrites an active pattern on that role. | P0 | 2 | `[DONE]` |
| E-05 | Petak Compatibility | Offer filter checks whether pattern rotations physically fit inside target role's petak. | P0 | 3 | `[DONE]` |
| E-06 | Permanent & Additive Caps | Global stage buffs (`global_enemy_slow`, additive caps via `GameBalance`). | P1 | 3 | `[DONE]` |
| E-07 | Multi-Wave Buffs | `duration_waves` + `multiwave_atk_surge.tres` + active HUD wave countdown badge (`(2w)`). | P1 | 2 | `[DONE]` |
| E-08 | Petak Expansion | `PetakPlot.expand_grid()` (incl. custom shapes) wired to `petak_expand_col.tres` & `petak_expand_row.tres`. | P1 | 2 | `[DONE]` |
| E-09 | Enemy Slow Buff | `global_enemy_slow.tres` (15%, capped at 30%). | P1 | 1 | `[DONE]` |
| E-10 | Stat Density Buff | `global_stat_density.tres` (`+3 HP/px` permanent stage buff in shop). | P1 | 2 | `[DONE]` |
| E-11 | Buff Data Format | `BuffDef` schema supporting subpixel, global slow, hitbox shrink, rarity, cost, duration. | P0 | 3 | `[DONE]` |
| E-12 | Hitbox Shrink | `HITBOX_SHRINK` wired in `BuffManager` / `StatCalculator` / `ArmyEntity` + `global_hitbox_shrink.tres`. | P2 | 1 | `[DONE]` |
| E-13 | Rarity Weighting | Weighted roll with usable-item guarantee in `BuffManager`. | P1 | 2 | `[DONE]` |
| E-14 | **Visual Pattern Buff Cards** | Visual `PatternSpriteSlot` grid mask on Buff Shop cards, active badges, & sanitized overwrite confirm with zero pattern-name spoilers. | P0 | 3 | `[DONE]` |

## **Epic L: Levels & Stages**

| ID | Item | Acceptance Criteria / Notes | Pri | Pts | Status |
| :---- | :---- | :---- | :---- | :---- | :---- |
| L-01 | Stage Data & Inheritance | `StageDef` `.tres` + `StageBase.tscn` inheritance for fast stage creation. | P0 | 5 | `[DONE]` |
| L-02 | Tutorial Stage | Guided interactive `Tutorial1.tscn` & `Tutorial2.tscn` accessible from Title Screen (`origin/tutorial` merged). | P0 | 3 | `[DONE]` |
| L-03 | Demo Stages (1–5) | `Stage1.tscn`–`Stage5.tscn` + `stage_01.tres`–`stage_05.tres` covering Tank, Pierce, Swarm, Eraser, Boss. | P0 | 8 | `[DONE]` |
| L-04 | Asymmetric Petaks | `Stage3` (L-shaped Striker) and `Stage4` (hollow O-shaped Striker) + custom Medic/Guardian setups. | P1 | 3 | `[DONE]` |
| L-05 | Wave Intel Panel | `WaveIntelPanel` prep-phase HUD panel previewing incoming enemy pixel shapes, Gold tags, & counter hints. | P1 | 3 | `[DONE]` |
| L-06 | Zone Placement | Custom `NeutralZone` layouts integrated into `Stage2`–`Stage5`. | P1 | 2 | `[DONE]` |

## **Epic N: Narrative**

| ID | Item | Acceptance Criteria / Notes | Pri | Pts | Status |
| :---- | :---- | :---- | :---- | :---- | :---- |
| N-01 | Event Bus | Central `EventBus` autoload dispatching gameplay/UI signals. | P0 | 3 | `[DONE]` |
| N-02 | Run State | `RunState` autoload handling stage progression, army persistence, and run resets. | P0 | 3 | `[DONE]` |
| N-03 | Dialogue System | `HUD.show_dialogue()` & multi-line `show_dialogue_sequence()` queueing implemented. | P0 | 3 | `[DONE]` |
| N-04 | Intro Sequence | `IntroSequence.tscn`: Being of Light prompt, Yes/No branch, Big Bang flash & inversion into `Stage1`. | P0 | 3 | `[DONE]` |
| N-05 | Outro Sequence | Boss defeat ending sequence returning Being of Light upon clearing `Stage5`. | P1 | 2 | `[DONE]` |
| N-06 | Advisor Prompts | Contextual single-line hints from Square, Triangle, and Circle once per run across Stages 1–5. | P2 | 2 | `[DONE]` |

## **Epic V: Art, UI & Visual Effects**

| ID | Item | Acceptance Criteria / Notes | Pri | Pts | Status |
| :---- | :---- | :---- | :---- | :---- | :---- |
| V-01 | Style Guide / Theme | `game_theme.tres`, `canvas_tileset.tres`, 1-bit pixel/paper rules applied across HUD & world. | P0 | 2 | `[DONE]` |
| V-02 | Sprite Readability | Contrast, gold wave outline, petak highlights, neutral zones, and subpixel markers legible at 480×270. | P0 | 5 | `[DONE]` |
| V-03 | Interface Layout | Modular `GameHUD.tscn` (`StatPreviewPanel`, `BuffShopView`, Ink/HP/Wave/Action bars, Pause/End modals). | P0 | 5 | `[DONE]` |
| V-04 | Palette Inversion | `invert_amount` uniform in `screen_haze.gdshader` + `ArenaEffects.play_palette_inversion()` triggered after Big Bang intro. | P0 | 2 | `[DONE]` |
| V-05 | Combat VFX | Ink splotches (`SplotchParticles`), floating ink/heal text, `SpellPulseVfx`, Guardian/Medic rings. | P1 | 3 | `[DONE]` |
| V-06 | Menus | `TitleScreen.tscn` (incl. Tutorial selector), Pause menu, and Retry/Victory overlays implemented. | P1 | 1 | `[DONE]` |
| V-07 | Marketing Visuals | GIF-ready gameplay loop capture showing draw → deploy → lasso → combat. | P1 | 2 | `[NEW]` |

## **Epic S: Audio**

| ID | Item | Acceptance Criteria / Notes | Pri | Pts | Status |
| :---- | :---- | :---- | :---- | :---- | :---- |
| S-01 | Audio Engine & Tick | `EventBus`-driven audio manager + crisp draw/erase tick SFX. | P0 | 2 | `[NEW]` |
| S-02 | Sound Effects Pass | SFX for draw, erase, deploy, lasso, tether, damage, spell cast, gold kill, shop buy. | P1 | 3 | `[NEW]` |
| S-03 | Music Tracks | Calm prep loop and dynamic combat music track. | P1 | 5 | `[NEW]` |

## **Epic Q: Quality Assurance & Submission**

| ID | Item | Acceptance Criteria / Notes | Pri | Pts | Status |
| :---- | :---- | :---- | :---- | :---- | :---- |
| Q-01 | Build Automation | `export_presets.cfg` configured & verified for WebGL (no-threads itch build) and Windows `.exe` (`builds/`). | P0 | 2 | `[DONE]` |
| Q-02 | End-to-End Test | Headless import, shader compile, & boot checks passed across Title, Intro, Tutorials, & Stages 1–5; full manual playthrough recommended. | P0 | 5 | `[PARTIAL]` |
| Q-03 | Balance Pass | Tune HP/px, ink drops, buff prices, enemy waves (`Stage1`–`Stage5`), and `default_balance.tres`. | P0 | 5 | `[PARTIAL]` |
| Q-04 | External Playtest | Playtest with 3+ testers; verify pattern discovery without text spoilers (`E-14`) & tutorial clarity. | P0 | 3 | `[NEW]` |
| Q-05 | Soft-Lock Audit | Verified 1px minimum army, 100% prep erase / 50% recycle refunds, spell zone cancel refund, & out-of-resources defeat detection. | P0 | 3 | `[DONE]` |
| Q-06 | Extensibility Docs | `docs/EXTENSIBILITY.md` detailing adding `.tres` patterns, buffs, enemies, roles, spells, and `StageBase` stages. | P1 | 2 | `[DONE]` |
| Q-07 | Final Submission | Final export validation, itch/submission copy, screenshots/GIFs. | P0 | 2 | `[NEW]` |

---

# **5. Immediate Next Priorities (Recommended Sprint Order)**

1. **Verify Current Refactor in Godot (`Q-02` partial):** Run F5 across `TitleScreen` and `Stage1`–`Stage5` to validate inherited scenes and modular HUD scripts.
2. **Subpixel Pattern Visual Cards (`E-14`, `C-07`):** Draw mini pixel-grid widgets on Buff Shop cards and Near-Miss previews with zero pattern-name spoilers.
3. **Audio Pass (`S-01`, `S-02`):** Add draw/erase ticks and core combat/UI SFX hooked to `EventBus` for game feel.
4. **Tutorial & Intro/Outro (`L-02`, `N-04`, `N-05`, `V-04`):** Add guided `Stage1` tutorial beats + Being of Light intro/outro + Big Bang inversion.
5. **Remaining Polish (`L-05`, `D-08`/`D-09`, `B-14`, `Q-03`–`Q-05`):** Wave Intel panel, scar persistence/repair, stage result star rating, and full balance + soft-lock playtesting.
