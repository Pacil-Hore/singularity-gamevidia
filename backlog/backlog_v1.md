# **Back to Basics Battler: Design Rules & Product Backlog (v2, retcon)**

*Theme: Back to basics. Everything is built from one primitive, the pixel. Complexity comes from shape.*  
*Pitch: Draw your army pixel by pixel, tether it, lasso it, and fight beside it.*

# **System Conventions & Priorities**

* **Priority Definitions:**  
  * **P0:** Critical core functionality. Cannot ship without it.  
  * **P1:** Strongly recommended (adds depth, replayability, and extensibility for judges).  
  * **P2:** Stretch goals.  
* **Estimation Points:** 1 point ≈ 2 hours, 3 points ≈ 0.5 days, 5 points ≈ 1 full day. Split any task at 8 points.  
* **Status Tags:** `[REUSE]` (exists in build, kept), `[ADAPT]` (exists, needs modification), `[NEW]` (needs to be created), `[DROP]` (removed).

# **1\. Rules as Currently Decided**

* **Drawing:** Controls include Walk / Draw / Erase (1, 2, 3, Space), Shift auto-walk, and draw-on-move. Drawing takes place inside a petak (plot) dedicated to each army. Prep phase has no timer, preventing walk-to-draw fatigue.  
* **Army Persistence:** Armies are saved between attempts and stages. The player edits existing designs rather than redrawing from scratch.  
* **Roles:**  
  * **Striker:** Primary attacker.  
  * **Guardian:** Absorbs damage for nearby allies. Can only be created if an army exists to attach to. Absorbs damage within its radius at 15 to 20 HP per pixel (starts at 15).  
  * **Medic:** Heals 1 HP per pixel per second (subject to tuning). Vulnerable to direct attacks. Healing output drops as pixels are destroyed.  
  * *Note:* Each role has a distinct petak shape and size. Expanding the petak unlocks additional roles.  
* **Player Character:** Has a distinct HP bar and can be targeted. Spells (heal, speed, etc.) affect the player. The player cannot lose pixels.  
* **Army Damage & Repair:** Standard damage reduces current HP. Specific pixel-destroying enemies reduce max HP and can break subpixel patterns. Scars remain where pixels were destroyed and must be repaired with ink during prep.  
* **Recycling:** Removing an army refunds `floor(pixels / 2)` ink.  
* **Manipulation Mechanics:**  
  * **Lasso (L):** Pressing `L` near an army grabs it with a rope, allowing it to be dragged. Pressing `L` again releases it; it slides with air-hockey-style friction and stops on its own, beginning combat from that exact position. Lassoed armies cannot attack but still take damage.  
  * **Tether (T):** Pressing `T` on army A and then army B tethers them, forcing them to remain close. Pressing `T` on either untethers them.  
* **Battle Involvement:** Players walk and draw during battle to place spell stencils, collect buffs, and lasso armies toward gold enemies. Time slows down while in Draw mode during battle.  
* **Special Entities & Zones:**  
  * **Gold Enemy:** Glowing unit. Defeating it within 15 seconds of spawning grants 2x ink.  
  * **Neutral Zones:** Jungle-style map zones offering reduced damage taken inside. Buffs may also spawn within these zones.  
* **Buff Systems:**  
  * **Wave Buff Offers:** 3 random buffs offered per wave, purchasable strictly between waves.  
  * **Subpixel Buffs:** Role-specific pixel patterns (e.g., 2x2). Buying a pattern for a role that already has one overwrites it after confirmation. Patterns must fit within that role's petak.

# **2\. Design Review: Issues & Fixes**

| \# | Issue | Fix in this Backlog |
| :---- | :---- | :---- |
| 1 | Currency is undefined. | Unified under one pool: **Ink**. 1 pixel \= 1 ink. Recycle refunds `floor(n/2)`. Buffs, spells, and repairs cost ink. Sources: wave clears, kills, gold enemies, zone pickups. |
| 2 | Erase could be an infinite refund. | Erasing during the active prep session refunds 100% (undo action). Deployed armies only refund 50% via Recycle. |
| 3 | Guardian stacking causes immortality. | Each hit is absorbed by one guardian (nearest in range) up to a cap of 50% of the incoming hit. Max 1 Guardian per tethered army. |
| 4 | Guardian soft-lock upon host death. | Orphaned Guardians remain operational but display a prep warning. Recycling a host requires explicit confirmation. |
| 5 | Pixel scars lead to a death spiral. | Only specific enemy types destroy pixels. Scars display visually and are repaired with ink in prep. Medics slow pixel loss during battle. |
| 6 | Overpowered buff stacking. | All stage and wave buffs stack additively with hard caps (e.g., enemy slow max 30%, damage reduction max 50%). |
| 7 | Grid rounding issues ("1.1x petak"). | Converted petak expansions to fixed grid increments (+1 row or column). |
| 8 | Unclear "1.1x army size reduction". | Defined strictly as hitbox \-10% with identical pixel count and stats. Marked as P2 stretch. |
| 9 | Subpixel pattern fitting. | Offer logic filters available patterns to ensure at least one rotation fits inside the role's current petak layout. |
| 10 | Unclear Lasso \+ Guardian \+ Tether interplay. | Tethered partners follow a lassoed army with a spring delay. Lassoed Guardians continue absorbing damage. |
| 11 | Undefined targeting and player fragility. | Enemies target the nearest target (player, army, or Medic) with a minor bias toward armies. Guardian radius covers the player. |
| 12 | Neutral zone rules ambiguity. | Damage reduction applies to all entities inside (players, allies, enemies) to emphasize positional play. |
| 13 | High scope risk (8 distinct systems). | Structured strict milestone progression and defined a clear cut list. Data-driven architecture for rapid content scaling. |

# **3\. Retcon Story Outline (30–60 Seconds)**

* **Opening:** The Being of Light asks, *"Do you wish to be born?"* A Big Bang inversion transition occurs (white canvas flips to black player entity), serving as the initial drawing tutorial.  
* **Conflict:** The world became cluttered and over-complicated. The player's goal is to reduce reality back to primitive geometric shapes.  
* **Characters:** Square, Triangle, and Circle serve as unit archetypes and narrative advisors. The Being of Light reappears upon beating the final boss.  
* **Dropped Content:** Prophecies, modifier stencils, bridge puzzles, and multi-chapter sequences are cut to maintain scope.

# **4\. Milestones & Scoping**

| Milestone | Key Outcome | Epics Included |
| :---- | :---- | :---- |
| **M1: Core Battle** | Draw army in petak, derive stats from shape, deploy to auto-battle against 2 enemy types, win/lose condition. | C, D, B (basic) |
| **M2: Manipulation & Roles** | Lasso, tether, Striker \+ Guardian roles, player HP integration. | M, R |
| **M3: Economy & Depth** | Ink economy, buff selection system, subpixel buffs, spell stencils, gold enemies. | E, B (spells) |
| **M4: Content & Polish** | Full stages, complete enemy roster, neutral zones, Medic role, scars, intro narrative, audio, QA. | L, N, V, S, Q |

## **Feature Cut Order (First to Cut → Last to Cut)**

1. Kill-hitbox buff (`E-12`)  
2. Neutral zone buff pickups (`B-13`)  
3. Medic role & scars (`R-05`, `D-08`)  
4. Timed wave buffs  
5. Stage-permanent buffs  
6. \+1 Petak expansion buff  
7. Neutral zones

## **Core Essentials (Never Cut)**

Drawing in petak, deployment, shape-derived stats, lasso mechanic, subpixel buffs, gold enemies, and one functional stage loop.

# **5\. Product Backlog**

## **Epic C: Core Framework**

| ID | Item | Acceptance Criteria | Pri | Pts | Status | Depends On |
| :---- | :---- | :---- | :---- | :---- | :---- | :---- |
| C-01 | Grid & Camera | Existing grid system with follow camera, zoom, and pan controls. | P0 | 0 | `[REUSE]` | None |
| C-02 | Movement | 8-direction grid movement, Shift auto-walk, and input buffering. | P0 | 0 | `[REUSE]` | C-01 |
| C-03 | Mode Switching | Toggle Walk/Draw/Erase modes (Keys 1/2/3/Space); clear HUD indicators. | P0 | 0 | `[REUSE]` | C-02 |
| C-04 | Petak Drawing Rules | Drawing actions restricted strictly to the active petak boundaries; protected tiles locked. | P0 | 3 | `[ADAPT]` | C-03, D-01 |
| C-05 | Pattern Data Schema | Structure: `id`, `tile_mask`, `rotation_allowed`. Data-driven loading without code changes. | P0 | 3 | `[ADAPT]` | C-01 |
| C-06 | Pattern Detector | Scans for patterns inside shapes across valid rotations; emits `pattern_found(army_id, pattern_id)`. | P0 | 5 | `[ADAPT]` | C-05 |
| C-07 | Near-Miss Preview | UI highlights incomplete patterns (e.g., "1 pixel short of Armor") with blinking overlay. | P1 | 3 | `[ADAPT]` | C-06 |
| C-08 | Void/Hazard Layer | Map layer that blocks movement but allows drawing stencils across it. | P1 | 3 | `[NEW]` | C-04 |
| C-09 | Diagonal Rules | Formalized and documented rule treating diagonal tiles as connected for shape detection. | P0 | 1 | `[NEW]` | None |

## **Epic D: Army Drawing, Stats & Deployment**

| ID | Item | Acceptance Criteria | Pri | Pts | Status | Depends On |
| :---- | :---- | :---- | :---- | :---- | :---- | :---- |
| D-01 | Petak System | Roles defined by petak size/shape in world space; player enters zone to draw. | P0 | 5 | `[NEW]` | C-04 |
| D-02 | Shape Conversion | Drawn pixels converted into a single army entity; 1-pixel armies are valid. | P0 | 5 | `[NEW]` | D-01 |
| D-03 | Stat Calculation | HP \= pixels × role multiplier; ATK derived from edge pixels; Speed derived from width. | P0 | 3 | `[NEW]` | D-02 |
| D-04 | Live Stat Preview | Real-time panel showing HP, ATK, Speed, active patterns, and near-miss previews while drawing. | P0 | 3 | `[NEW]` | D-03, C-06 |
| D-05 | Deploy Confirmation | Enter key or HUD button triggers pop, shake, and shrink animation, leaving the unit floating in space at its deployed position. | P0 | 3 | `[ADAPT]` | D-02 |
| D-06 | Army Persistence | Army shapes persist across stages; editing reopens saved grid configuration. | P0 | 3 | `[NEW]` | D-05 |
| D-07 | Recycle Function | Removes unit, refunds `floor(pixels / 2)` ink, requires explicit user confirmation. | P0 | 2 | `[NEW]` | D-05, E-01 |
| D-08 | Pixel Scars | Specific enemy hits destroy pixels, lowering max HP, altering shape, and creating scar tiles. | P1 | 5 | `[NEW]` | D-03, C-06 |
| D-09 | Scar Repair | Repair broken pixel scars during prep phase using ink. | P1 | 2 | `[NEW]` | D-08, E-01 |
| D-10 | Mirror Draw | Unlockable toggle: draw symmetrically across axes to reduce movement. | P2 | 3 | `[NEW]` | C-04 |

## **Epic R: Roles**

| ID | Item | Acceptance Criteria | Pri | Pts | Status | Depends On |
| :---- | :---- | :---- | :---- | :---- | :---- | :---- |
| R-01 | Role Data Schema | Defines petak shape, HP per pixel, and special ability ID. Loads 3 default roles. | P0 | 3 | `[NEW]` | D-01 |
| R-02 | Striker | Standard offensive unit; outer edge pixel count adds directly to ATK stat. | P0 | 2 | `[NEW]` | R-01 |
| R-03 | Guardian | Requires tethered host army; absorbs up to 50% damage to nearby allies; 15 HP/pixel. | P0 | 5 | `[NEW]` | R-01, M-02 |
| R-04 | Guardian Visuals | Render visible radius ring during both prep and battle phases. | P1 | 2 | `[NEW]` | R-03 |
| R-05 | Medic | Heals nearby units by 1 HP/pixel/sec; health drops as pixels are destroyed; targetable. | P1 | 3 | `[NEW]` | R-01 |
| R-06 | Role Unlocks | Expanding petak boundaries unlocks progressive role slots. | P1 | 2 | `[NEW]` | R-01, E-05 |

## **Epic M: Manipulation Mechanics**

| ID | Item | Acceptance Criteria | Pri | Pts | Status | Depends On |
| :---- | :---- | :---- | :---- | :---- | :---- | :---- |
| M-01 | Lasso System | Key `L` grabs nearest army with physical rope lag; `L` releases & glides with air-hockey physics/friction. Cannot attack while held. | P0 | 5 | `[NEW]` | D-05 |
| M-02 | Tether System | Key `T` links Army A to Army B; maintains close physical proximity; `T` unlinks. | P0 | 5 | `[NEW]` | D-05 |
| M-03 | Interaction Rules | Tethered partners follow lassoed units with spring physics; lassoed Guardians maintain absorption. | P1 | 3 | `[NEW]` | M-01, M-02 |
| M-04 | Visual Effects | Render dynamic rope lines, tether links, and grab focus highlights. | P1 | 3 | `[NEW]` | M-01, M-02 |

## **Epic B: Battle System**

| ID | Item | Acceptance Criteria | Pri | Pts | Status | Depends On |
| :---- | :---- | :---- | :---- | :---- | :---- | :---- |
| B-01 | Battle Loop | Prep phase (untimed) → Battle phase (real-time) → Win/Loss screen logic. | P0 | 5 | `[NEW]` | D-05 |
| B-02 | Wave Controller | 2–3 waves per stage; enemy edge indicators; short inter-wave prep window. | P0 | 5 | `[NEW]` | B-01 |
| B-03 | Player Health | Player HP bar; enemy damage interaction; spells correctly apply to player entity. | P0 | 3 | `[NEW]` | B-01 |
| B-04 | Enemy Targeting | Nearest target logic with weighted priority bias toward player armies. | P0 | 3 | `[NEW]` | B-01 |
| B-05 | Enemy Data Schema | Config: pixel mask, AI behavior script, counter hint; fully data-driven. | P0 | 3 | `[NEW]` | B-01 |
| B-06 | Starter Enemy Roster | Implement Line (fast), Block (tank), Swarm (dots), Eraser (destroys pixels), Boss (core pixel). | P0 | 8 | `[NEW]` | B-05 |
| B-07 | Battle Ink Rewards | Collect ink from enemy kills and wave completion; updated real-time on HUD. | P0 | 2 | `[NEW]` | B-01, E-01 |
| B-08 | Gold Enemy | Special glowing mob; grants 2x ink if eliminated within 15 seconds. | P0 | 3 | `[NEW]` | B-07 |
| B-09 | Battle Slowdown | Time slows by \~30% when switching to Draw mode mid-battle. | P0 | 2 | `[NEW]` | B-01 |
| B-10 | Spell Stencils | Draw 3x3 stencils on terrain to cast: Plus (Heal), Bolt (Speed), Box (Barricade). Costs ink. | P0 | 5 | `[ADAPT]` | C-06, B-07 |
| B-11 | Spell Data Config | Data structure for pattern, effect, cost, cooldown. Includes 2 base spells. | P1 | 2 | `[NEW]` | B-10 |
| B-12 | Neutral Zones | Map areas providing defensive damage mitigation to all contained entities. | P1 | 3 | `[NEW]` | B-01 |
| B-13 | Zone Pickups | Spawns temporary tactical buff items inside neutral zones during waves. | P2 | 3 | `[NEW]` | B-12, E-08 |
| B-14 | Result Screen | End-of-stage evaluation displaying stars for victory, ink efficiency, and pixel integrity. | P1 | 3 | `[NEW]` | B-01 |

## **Epic E: Economy & Buffs**

| ID | Item | Acceptance Criteria | Pri | Pts | Status | Depends On |
| :---- | :---- | :---- | :---- | :---- | :---- | :---- |
| E-01 | Unified Ink Pool | 1 pixel \= 1 ink; global HUD counter; full refund on immediate erase in prep. | P0 | 3 | `[NEW]` | C-04 |
| E-02 | Buff Selection | Offers 3 randomized, compatible buffs between waves; blocked mid-wave. | P0 | 5 | `[NEW]` | E-01 |
| E-03 | Subpixel Buffs | Subpixel patterns grant role-specific stat boosts upon pattern detection. | P0 | 5 | `[NEW]` | C-06, R-01 |
| E-04 | Replacement Warning | Prompt confirmation modal when purchasing a subpixel buff that overwrites an existing one. | P0 | 2 | `[NEW]` | E-03 |
| E-05 | Petak Compatibility | Filter card offers to only display subpixel patterns that physically fit the petak. | P0 | 3 | `[NEW]` | E-02, D-01 |
| E-06 | Permanent Buffs | Global stage upgrades (speed, max HP, ink generation) with additive hard caps. | P1 | 3 | `[NEW]` | E-02 |
| E-07 | Multi-Wave Buffs | Buffs lasting N waves; visible counter on active status bar. | P1 | 3 | `[NEW]` | E-02 |
| E-08 | Petak Expansion | Adds \+1 row or column to petak bounds; expands total unlocked role capacity. | P1 | 3 | `[NEW]` | E-02, D-01 |
| E-09 | Enemy Slow Buff | Reduces enemy movement speed by 15% (hard cap 30%). | P1 | 1 | `[NEW]` | E-06 |
| E-10 | Stat Density Buff | Increases base HP per pixel for a selected role. | P1 | 2 | `[NEW]` | E-06 |
| E-11 | Buff Data Format | Data schema defining type, target, value, cost, rarity, and caps. | P0 | 3 | `[NEW]` | E-02 |
| E-12 | Hitbox Shrink | Reduces army hitboxes by 10% without altering pixel count or visuals. | P2 | 2 | `[NEW]` | E-06 |
| E-13 | Rarity Weighting | Weighted random draw for buff shop; guarantees at least 1 usable item per roll. | P1 | 2 | `[NEW]` | E-02 |

## **Epic L: Levels & Stages**

| ID | Item | Acceptance Criteria | Pri | Pts | Status | Depends On |
| :---- | :---- | :---- | :---- | :---- | :---- | :---- |
| L-01 | Stage Data Config | External files defining tilemap, petak layouts, enemy waves, zones, and starting ink. | P0 | 5 | `[NEW]` | B-02 |
| L-02 | Tutorial Stage | Interactive tutorial introducing drawing, deployment, and shape stats in \<60 seconds. | P0 | 3 | `[NEW]` | L-01 |
| L-03 | Demo Stages (1–5) | 5 stages featuring distinct archetypes (Tank, Pierce, Swarm, Eraser, Boss). | P0 | 8 | `[NEW]` | L-01, B-06 |
| L-04 | Asymmetric Petaks | Stages utilizing custom L-shaped, narrow, or hollow petaks to force layout adaptations. | P1 | 3 | `[NEW]` | D-01 |
| L-05 | Wave Intel Panel | Free prep-phase HUD panel displaying incoming enemy shapes. | P1 | 3 | `[NEW]` | B-02 |
| L-06 | Zone Placement | Custom neutral zones integrated into stage maps 2 through 5\. | P1 | 2 | `[NEW]` | B-12 |

## **Epic N: Narrative**

| ID | Item | Acceptance Criteria | Pri | Pts | Status | Depends On |
| :---- | :---- | :---- | :---- | :---- | :---- | :---- |
| N-01 | Event Bus | Central event dispatcher logging game events. | P0 | 3 | `[REUSE]` | None |
| N-02 | Run State | Game state management for progress, flags, and game reset cycles. | P0 | 3 | `[ADAPT]` | N-01 |
| N-03 | Dialogue System | Multi-line text system supporting speaker names and external data files. | P0 | 5 | `[ADAPT]` | N-01 |
| N-04 | Intro Sequence | 30–60s intro featuring Being of Light prompt, canvas inversion, and petak setup. | P0 | 3 | `[ADAPT]` | N-03 |
| N-05 | Outro Sequence | Boss defeat sequence returning Being of Light for conclusion. | P1 | 2 | `[ADAPT]` | N-03 |
| N-06 | Advisor Prompts | Contextual single-line strategic tips from Square, Triangle, and Circle. | P2 | 2 | `[ADAPT]` | N-03 |

## **Epic V: Art, UI & Visual Effects**

| ID | Item | Acceptance Criteria | Pri | Pts | Status | Depends On |
| :---- | :---- | :---- | :---- | :---- | :---- | :---- |
| V-01 | Style Guide | 1-page design spec defining 1-bit palette rules, outline widths, and grid units. | P0 | 2 | `[ADAPT]` | None |
| V-02 | Sprite Readability | Clear visual contrast for units, scars, gold glows, and subpixel highlights at game scale. | P0 | 5 | `[NEW]` | V-01 |
| V-03 | Interface Layout | Integrated UI for live stats, buff cards, confirm popups, and ink counters. | P0 | 5 | `[NEW]` | D-04, E-02 |
| V-04 | Palette Inversion | Screen shader transition for Big Bang narrative beat. | P0 | 3 | `[REUSE]` | None |
| V-05 | Combat VFX | Particle effects for unit creation, pixel damage, healing pulses, and Guardian rings. | P1 | 3 | `[ADAPT]` | A-06 |
| V-06 | Menus | Title screen, pause menu, and game over retry interfaces. | P1 | 3 | `[NEW]` | None |
| V-07 | Marketing Visuals | High-visibility moment tuned for GIF capture showing army creation to combat. | P1 | 2 | `[NEW]` | B-01 |

## **Epic S: Audio**

| ID | Item | Acceptance Criteria | Pri | Pts | Status | Depends On |
| :---- | :---- | :---- | :---- | :---- | :---- | :---- |
| S-01 | Audio Engine & Tick | Event-driven audio player; immediate draw-tick audio feedback for editing feel. | P0 | 2 | `[NEW]` | N-01 |
| S-02 | Sound Effects Pass | Complete SFX coverage: draw, erase, deploy, lasso, tether, damage, gold kill, buy. | P1 | 3 | `[NEW]` | S-01 |
| S-03 | Music Tracks | Ambient prep loop and active combat music track. | P1 | 5 | `[NEW]` | None |

## **Epic Q: Quality Assurance & Submission**

| ID | Item | Acceptance Criteria | Pri | Pts | Status | Depends On |
| :---- | :---- | :---- | :---- | :---- | :---- | :---- |
| Q-01 | Build Automation | Executable builds correctly on clean target machines in under 5 minutes. | P0 | 2 | `[NEW]` | None |
| Q-02 | End-to-End Test | Playable loop from intro through boss using placeholder assets. | P0 | 5 | `[NEW]` | M1, M2 |
| Q-03 | Balance Pass | Mathematical tuning of HP/pixel, absorb limits, costs, and buff values to prevent degenerate builds. | P0 | 5 | `[NEW]` | Q-02 |
| Q-04 | External Playtest | External playtest round with 3+ neutral testers; log progression bottlenecks. | P0 | 3 | `[NEW]` | Q-02 |
| Q-05 | Soft-Lock Audit | Verify economic safety nets: recycling, repairs, and 1-pixel units guarantee retry capability. | P0 | 3 | `[NEW]` | Q-02 |
| Q-06 | Extensibility Documentation | 1-page guide detailing steps to define new patterns, buffs, enemies, roles, and stages. | P1 | 2 | `[NEW]` | E-11, B-05 |
| Q-07 | Final Submission | Final clean-machine validation, submission page documentation, and screenshot gallery. | P0 | 2 | `[NEW]` | Q-04 |

# **6\. Open Decisions & Recommendations**

| ID | Open Decision | Recommended Resolution |
| :---- | :---- | :---- |
| **D1** | Single ink pool for pixels, buffs, spells, and repairs? | **Yes.** Simplifies mental model and resolves economy contradictions. |
| **D2** | Base stat calculation formulas. | `HP = pixels × role_multiplier`, `ATK = edge_pixels`, `Speed = 1 / width`. Tune during `Q-03`. |
| **D3** | Does Guardian radius cover the player character? | **Yes.** Prevents player death while drawing in combat. |
| **D4** | Do neutral zone damage reductions apply to enemies? | **Yes.** Applies universally at first to encourage positional tactics. Re-evaluate post-playtest. |
| **D5** | Is Medic heal rate calculated per second or per tick? | **Per second**, scaled directly by remaining pixel count. |
| **D6** | Connectivity rules for diagonal pixel placements. | **Count diagonals as connected** for shape detection (matches 8-direction movement). |
| **D7** | Behavior of orphaned Guardians. | Guardian remains active with warning prompt; recycling host requires confirmation. |
| **D8** | Schedule buffer and days remaining. | Adjust milestone breadth for M3 and M4 once team velocity is established. |

# **7\. Rubric & Judging Alignment**

| Evaluation Criteria | Covered Systems & Technical Implementations |
| :---- | :---- |
| **Gameplay & Design (25) / Fun (20)** | Tactical drawing mechanics, physical Lasso/Tether manipulation, real-time spell stencils, high-value gold enemies. |
| **Originality (10)** | Shape-derived entity stats, physical unit manipulation, subpixel pattern detection per role. |
| **Theme Fit (10)** | Single primitive construction (pixel), 1-bit aesthetics, pixel-efficiency stars (pixel golf). |
| **Technical Execution (20)** | Data-driven architecture for pattern matching, buff schemas, enemy behaviors, and stage manifests. |
| **Visual (10) & Audio (5)** | Strict 1-bit style guide, high-readability combat layer, responsive drawing audio ticks. |
| **Extensibility & Replay** | Custom subpixel buff slots, rating stars, randomized draft offers, structured extension guide (`Q-06`). |

