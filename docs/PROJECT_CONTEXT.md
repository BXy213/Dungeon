# Project Context

Human-maintained handoff for this repository. Read alongside the generated `PROJECT_SNAPSHOT.md`.

## Project And Current Status

Godot 4.7.1, GDScript, 2D open-map combat prototype. The open map and XP-based skill progression are part of `master` as of `9f52d84`. They replace the generated room dungeon and key/chest rewards. The .NET assembly setting exists but gameplay is GDScript.

The 晴风草甸 map in 边境遗迹 spans 3840x3072 world units with nine resident 1280x1024 chunks, six authored encounter points, safe southwest spawn, southern/eastern route, central route and western ruins detour. There are no room transitions or combat-locked corridors.

Direction: an open-map roguelike with MOBA-style combat, free route choice and XP-driven builds. The prototype still uses WASD, right-click attacks and slots 1-4. Difficulty and route pressure need playtesting.

## Entrypoints And Runtime Flow

- `project.godot` starts `Scenes/MainScene.tscn`; Start loads `Scenes/GameScene.tscn`.
- The main menu uses a transparent stone wordmark in `VBoxContainer/Title` (TextureRect). Its default texture is `art/ruins_title_en.png` (Ruins). Assign `art/ruins_title_zh.png` (边境遗迹) to the same Texture property for the Chinese variant. Both images use a 3:1 aspect ratio.
- `Scenes/WorldTestScene.tscn` inherits GameScene for direct F6 testing. F5 follows the menu.
- Open `Scenes/CombatTestScene.tscn` and press F6 to practice with all 18 skills. `tests/CombatPlaytest.gd` gives the first four registry entries (fireball, ice spike, heal, meteor). Use B to swap. F1–F4 jump to the crossroads, west ruins, elite pass and boss court. Respawn returns to the selected encounter. These shortcuts and the complete library are exclusive to this fixture. F5 and WorldTestScene keep normal progression.
- GameScene composes Player, WorldManager/WorldMap, CombatFeedback, SkillEffects, SkillIndicator, UI/UIManager and GameManager.
- WorldMap builds authored terrain in the editor and at runtime. WorldManager builds AStarGrid2D navigation, registers placed encounters, assigns the safe spawn and whole-map camera bounds.
- WorldManager ticks encounter activation/discovery at 10 Hz. Enemy movement is still physics-driven.
- GameManager shares `UI/RunPanel` between pause, death, level-up choices and victory. Continue after death respawns at the safe camp and retains progress. Restart reloads the scene and clears the run. There is no permadeath yet.
- Clearing the final encounter, including all summons, splits and pending spawns, wins immediately. Victory takes priority over any level-up choices from the same frame.

## World Responsibilities

- `scripts/world/WorldLayout.gd`: fixed dimensions, spawn, rock-shelf obstacle rectangles and three authored roads. Terrain and navigation derive from the same layout.
- `WorldMap.gd` builds nine terrain chunks, StaticBody2D world obstacles and the editor preview. It rasterizes a shared distance field from roads, spawn and placed encounter centers at load time. The `art/environment/meadow.gdshader` canvas shader blends grass and dirt in world coordinates across chunk seams.
- `MeadowScenery.gd` draws the forest perimeter, limestone terraces, flowers, tents and flags from the prop atlas using a local fixed seed. These decorations have no collision. Only layout obstacles block movement. Reload the scene to rebuild scenery after repositioning encounter points.
- `WorldManager.gd`: world orchestration, 64-unit AStarGrid2D with obstacle clearance, reachable spawn positions, safe blink landing positions, camera bounds, kill counts, kill/clear XP, final objective signal and UI queries.
- `EncounterConfig.gd`: reusable Resource for name, threat, roster, activation/leash/reset radii, reset policy, clear XP and final objective flag.
- `EncounterSpawnGroup.gd`: typed Resource for group ID, factory type or custom PackedScene, count, offsets, spread and health/damage multipliers.
- `EncounterPoint.gd`: unique placed identity and DORMANT/ACTIVE/LEASHING/RESETTING/CLEARED state machine; owns enemy membership and pending summons.
- `WorldState.gd`: in-memory per-run discovery, dead member IDs, clear flags and a per-member XP ledger. No disk save or streaming restore API.
- `WorldHUD.gd`: world-coordinate minimap, discovered chunks, encounter threat/state, final objective and player position.

Configuration lives in `resources/encounters/*.tres`; point placement lives in `Scenes/world/WorldMap.tscn`. Copying a template should not require controller edits. `encounter_id` is unique per placed point, separate from its reusable config. Member IDs are `group_id/index`; summons/splits have deterministic child IDs.

## Combat And Reused Systems

- `CharacterBase.gd`: common character stats, combat and BuffSystem integration.
- `PlayerCharacter.gd` handles input, movement/basic attacks, skills, XP, levels and death/respawn. The four rows in `art/traveler_walk.png` face down, left, up and right, each with four poses. Sprite scale is independent of the player collision box.
- `EnemyCharacter.gd`: encounter ownership, home/return behavior, collision-aware navigation, XP value and feedback. Subclasses call the base physics method then gate their own AI with `can_process_enemy_ai()`; timers must honor the same gate.
- `scripts/enemies/EnemyFootRing.gd` draws the ground shadow and coral ring for every `EnemyCharacter` after `setup_visuals()`. It sizes the ring once from the resting sprite. The encounter marker and rings render beneath enemy bodies. Returning and dormant enemies use a muted dashed ring. Death hides it immediately.
- The ring listens for BuffSystem additions and removals. The front arc shows up to three distinct status marks in `COLORS` order. Reapplying a status retains its mark. Add new buff types to that palette and choose a glyph in `_draw_mark()`. The ring has no gameplay collision or independent timers.
- `scripts/enemies/`: melee, ranged, elite, boss, healer, bomber and splitter variants. Boss/splitter request reinforcements through their encounter. Healers do not heal neighboring encounters or returning enemies.
- `SoldierEnemy.gd` shares a physics clock for melee soldiers, elites and archers. The cooldown starts when windup begins. Aim tracks until lock. Stun, death or retreat cancels a pending release and hides the warning. Pausing freezes it. The melee attack locks at 0.20 s and tests the player's collider once at 0.45 s against the same 90-unit sector drawn on the ground. Cover blocks the hit. Archers lock at 0.35 s and release a straight arrow at 0.55 s. A released arrow can outlive its archer.
- In `scripts/combat/`, `SoldierPose.gd` draws hands and weapons over the body region of the 64px infantry and 80px elite sprites. Check its body UVs when replacing those sprites. `AttackWarning.gd` draws the sector or wall-limited aim line. Both the pose and foot ring sample the attack clock. Damage shake moves the sprite independently from collision and camera.
- Elites predict movement and use a heavy 150-unit sweep (0.35 s lock, 0.75 s contact, 0.40 s recovery). Within 40 units they roll once per eligible swing for a green poison blade. The extra damage and poison require close contact, with an 8 s poison cooldown.
- Bombers stop within 80 units and show a 100-unit, 0.70 s fuse that follows displacement. Killing a bomber still detonates it immediately. At or below half HP, the boss alternates an attack on a fixed ground position (110 units, 0.90 s) with a straight orb. The boss summons on engagement and every 15 s of active AI time. Physics drives both enemies' warning rings and damage. Stun or retreat cancels pending casts. Death clears warnings.
- `scripts/factories/EnemyFactory.gd`: factory for eight canonical string IDs. Legacy room IDs, integer mappings and room-specific static constructors were removed.
- `SkillManager.gd`: rolls up to three unique unlearned entries from `registries/SkillRegistry.gd`, auto-equips into four slots, stores overflow in the library. Slots reference the learned `SkillBase` instances. Cooldowns start only on cast and survive re-equipping. Blink delegates landing validation to WorldManager.
- `SkillEffect.gd`: shared effects/projectiles. World blocking is determined by StaticBody2D world collision layer, not legacy RoomWall names. Existing intentional piercing skills retain their behavior.
- `SkillEffect.skill_type` controls movement and collision. `visual_id` selects `ProjectileArt.gd` for player and enemy shots, rotating funnels and waves. Piercing spells emit contact effects once per victim. Only the primary arrow of split shot plays caster recoil. `CombatFX.gd` supplies the palette and brief launch, hit and cover accents.
- `FieldArt.gd` draws ground areas, warnings, impacts, summon and split animations without colliders. Meteor snapshots damage on cast and samples victims at impact after 0.42 s. Void prison resolves once at 0.50 s and stun remains visible on foot rings. Flame storm pulses at its 0.50 s tick interval. Blink marks departure and validated arrival.
- `SpellLink.gd` draws lightning and snipe at contact positions. Life drain and ally healing follow moving endpoints. `BuffArt.gd` follows regeneration, mana regeneration, speed and frost armor via BuffSystem signals. Damage boost retains caster embers.
- The scene's `CombatFeedback.gd` plays six positional WAV cues from `art/audio/`, with a 65 ms per-sound retrigger interval and at most ten voices. Nearby heavy impacts animate the player camera offset for 0.14 s without moving physics bodies or changing game speed.
- `UIManager.gd` handles the skill/status HUD, B-key library, pause input and `WorldHUD` refresh. `SkillButton.gd` renders each quick slot including targeting, affordability and cooldown. `FloatingLabel` draws combat text below the HUD.
- `scripts/ui/UIStyleFactory.gd` supplies the shared meadow theme and maps skill IDs to `art/skill_icons.png` in atlas order. Keep the ID list aligned with the art when adding skills. The main and help menus share `art/environment/frontier.png`.

## State And Gameplay Contracts

- Radii must satisfy `0 < activation < leash < reset`; measured from the point, not from chunk edges.
- PARTIAL_PERSIST retains dead members and heals surviving returned members; FULL_RESET rebuilds the roster after return/reset; NO_RESET retains survivors' health.
- Return clears buffs and suppresses damage/AI until enemies are home. Reset requires all surviving members home and the player outside reset_radius for reset_delay.
- Cleared encounters never respawn within the run. FULL_RESET preserves the per-member XP ledger, preventing repeated XP farming.
- Dynamic summons/splits count toward encounter completion but grant no XP. Pending member reservations prevent a parent death from prematurely clearing the camp.
- Threat level is UI metadata. Actual difficulty comes from roster, health/damage multipliers and terrain, not automatic threat scaling.
- `EncounterPoint` listens for `character_died` and emits `enemy_killed(xp)` and `completed(point)`. WorldManager adds the configured `clear_experience` once. The first camp grants 3 x 30 + 60 = 150 XP.
- Every 150 XP gives +20 max HP, +15 max MP, a refill and one skill choice. Overflow carries. Multiple level-ups queue choices; an exhausted skill pool grants only stats. Selecting a skill resumes play after the last choice. Cooldowns, projectiles and delayed effects pause during selection.
- WorldMap/WorldManager currently assume world origin zero and unscaled placement. Encounter points support translation only.
- All nine chunks remain resident; distant unvisited encounters have no enemy instances, returned encounters sleep. Profile before adding streaming.

## Commands And Verification

Use Godot 4.7.1. Installed Windows executable:

`D:/Program Files/Godot_v4.7.1-stable_win64.exe/Godot_v4.7.1-stable_win64_console.exe`

Commands below use `godot` as an alias for that executable:

```powershell
godot --editor --path .
godot --headless --editor --path . --import --quit
godot --headless --path . --script tests/world_integration.gd
godot --headless --path . --script tests/combat.gd --fixed-fps 60
godot --path . --script tests/combat.gd --fixed-fps 60 --resolution 1280x720
godot --headless --path . --script tests/showcase.gd --fixed-fps 60
godot --path . --script tests/showcase.gd --fixed-fps 60 --resolution 800x450 -- --record
godot --path . --script tests/world_visual.gd --rendering-method forward_plus --resolution 1280x720
godot --path . --script tests/world_visual.gd --rendering-method gl_compatibility --resolution 1280x720
godot --path . --script tests/world_visual.gd --rendering-method gl_compatibility --resolution 1024x576
python "C:/Users/yangbo.ran/.codex/skills/project-context-maintainer/scripts/update_project_snapshot.py" --project .
```

Integration tests cover 204 assertions including directional walk frames, skill icon coverage, enemy ring positioning and status changes, world navigation, activation, retreat, reset policies, per-member XP, queued skill choices, the exhausted pool, swapping, cooldowns, paused effects, custom PackedScene, summons/splits, final victory, death, restart and menu navigation.

The separate combat suite runs 36 checks at 60 ticks per second. It covers strike timing, evasion, interruption, cover, projectile behavior, buff feedback and the F6 fixture. A rendered run writes key frames to ignored `.godot/world-qa/combat/`. Append `-- --record` to also capture every other frame of the five attacks.

Both combat suites use `tests/CombatArena.gd`. The showcase runs 88 checks across the remaining 16 spells, support and split variants, elite and bomber timing, boss phases, evasion, interruption, feedback cleanup and F6 shortcuts. Its rendered mode writes stills under ignored `.godot/world-qa/showcase/`. Add `-- --record` for a 20 fps sequence. The arena uses fixed targets, refills mana and hides the HUD for capture.

Visual checks write twelve screenshots under ignored `.godot/world-qa/` and sample canvas colors. They click a level-up choice, check that combat resumes, fill the library, select a targeting skill and exercise the menu and help screens. The aiming capture fixes the reticle position after selection. The `enemy-status` capture stages all eight enemy variants with example effects at 2.5× zoom. The `enemy-crowd` capture checks overlap alongside the player at normal zoom. Review screenshots at 1280x720 and 1024x576. Gameplay balance and long-duration performance still require playtesting.

The current host blocks some native executables in the default sandbox; Godot, Git and Python commands may need tool approval. Do not interpret that as a project parse error.

## Documentation And Change Guidelines

- Optional local references: `docs/ROADMAP.md` contains provisional priorities and playtest questions. `docs/ENCOUNTER_AUTHORING.md` covers Inspector workflows, camp XP, resource sharing and custom enemies. These files may be absent in a fresh clone.
- Keep stable behavior and verification commands here. Do not treat tentative design ideas as implemented features.
- `docs/PROJECT_SNAPSHOT.md`: generated inventory, never edit by hand.
- AGENTS.md opts this repository into project-context-maintainer. Read AGENTS, maintenance config, this file and the snapshot before architecture-sensitive work.
- Update this context and regenerate the snapshot after structural/behavioral changes.
- Preserve existing unrelated edits. No automatic commit/push.
- Git tracks `AGENTS.md`, `docs/PROJECT_CONTEXT.md` and `docs/PROJECT_SNAPSHOT.md`. Keep `.codex/`, plans, checklists and the authoring guide local. Put local Markdown files directly under `docs/` so the existing `/docs/*.md` ignore rule applies.
- Do not manually edit Godot-generated .uid/.import files. Several existing files contain Unicode comments or BOMs; preserve encoding.

## Known Limitations

- No full cross-launch save, streaming, patrol/ambush event system, automatic threat scaling or procedural world generation.
- The 150 XP threshold, attribute growth and route balance are provisional. Encounter difficulty does not multiply XP.
- Custom static monsters use enemy_scene; new dynamic reinforcement types still need a factory registration/API extension.
- Removed runtime modules: DungeonGenerator, Room, Room.tscn, EnemySpawnPlanner, RoomSaveCodec, room minimap/corridor display, room enemy ownership and obsolete key/chest progression. Legacy Obstacle and duplicate DamageNumber were removed; art assets remain. Recover historical behavior through Git, not a parallel legacy runtime.
