# Lanista

Lanista is a single-player ludus (gladiator school) management game built in Godot. You found a house, manage a roster through training, injuries, scouting, and transfers, then send four gladiators into round-based 4v4 auto-battles on an arena circuit.

The project is at version **0.2.4**.

## Gameplay

### Campaign setup

Choose a ludus name, a starting treasury (**Scavenger** 250G, **Standard** 500G, or **Patron-Backed** 900G), and a starting squad tier (**Rookies**, **Seasoned**, or **Veterans**). Each campaign opens with eight gladiators: four starters and four reserves.

### Camp management

- Scout six regions — Rome, Britain, Siam, Africa, Germania, and the Middle East. Each region has its own names, appearance options, histories, favored traits, and favored classes.
- Hire and upgrade a scout network from level 1 to 5. Higher levels return more prospects and cap prospect quality (up to 5★ at level 5). Scout reports expire after three days by default.
- Sign recruits, buy from the rival-house transfer market, or list reserves with a custom asking price and accept or reject incoming offers.
- Train five stats (`STR`, `AGI`, `VIT`, `SKL`, `MOR`), rest to recover fatigue and injuries, and spend EXP upgrade points manually.
- Upgrade four facilities — Training Yard, Infirmary, Scout Hall, and Market Contacts — each up to level 3.
- Follow a calendar of scheduled arena offers, enter three tournament tiers (Bronze Pit, Marble League, Imperial Games), and track season standings against eight rival houses.
- Manage fatigue, injuries, morale, traits, scars, fighter relationships, and a memorial for fallen gladiators. Advancing a day charges no upkeep.

### Tactics

- Battles use a 3x3 grid: frontline, midfield, and backline rows over left, center, and right lanes.
- Nine tactical roles are locked to their rows:
  - **Frontline:** Breaker, Bulwark, Interceptor
  - **Midfield:** Duelist, Flanker, Skirmisher
  - **Backline:** Aegis, Marksman, Warden
- Gladiators have one of four background classes — Iron Wall, Reaper, Viper, or Harrier — and a 1–5 star affinity for each tactical role.
- In camp, drag starters between slots, drag reserves onto the grid, or drag a starter to the bench to set the starting four.
- Choose one of five postures (Balanced, All-Out Offense, Iron Guard, Dirty Tricks, Flank & Blitz). Formation, roles, and posture can be changed during a match.

### Combat

- A 4v4 auto-battler runs for at most six rounds of 30 seconds each. If both sides still have fighters after the final round, the side with the higher remaining team HP ratio wins on points.
- Each bout has one of five arena conditions. Crowd favor, crowd intensity, guards, crits, bleeding, role peaks, traits, morale, fatigue, and Rome's formation bonus all affect the fight.
- Match speed is adjustable between `x0` (pause), `x1`, `x2`, `x5`, and `x10`.
- Surrender ends a bout as a loss. Crowd intensity determines whether the crowd turns thumbs up (all four deployed fighters survive) or thumbs down (all four die). A normal defeat does not trigger the thumb roll.
- Bouts award purses and reputation, add fatigue and injuries, grant EXP and upgrade points, update circuit standings and rivalries, and advance the calendar. The camp feed keeps a post-bout debrief with key moments, squad consequences, and a next action.

## Getting started

Lanista requires **Godot 4.7** (the project declares the 4.7 feature set and was verified with 4.7.2). It has no third-party dependencies or asset packs.

Run from the project root:

```sh
godot --path .
```

Alternatively, open `project.godot` in the Godot editor and press F5. The main scene is `scenes/start_menu.tscn`.

The interface is mouse-driven. Press **F11** to toggle fullscreen.

Choose **Save Campaign** from the camp header to write to one of three slots. Occupied slots ask for confirmation before replacing the saved campaign. Choose **Load Campaign** on the title screen to see saved houses and campaign days. Save files are versioned JSON documents in `user://saves/`.

Saves preserve the roster, tactics, scout reports, transfers, calendar, circuit, and tournament progress. A prepared bout resumes from its opening. If a fighter on a prepared card has since left the roster, the tournament remains open for a new lineup. Save and load are available outside the arena.

Use **Main Menu** in camp to save and return to the title, leave without saving, or cancel. Settings are available from the title and camp. Display mode and window resolution apply immediately. The combat speed preference applies when each bout starts (Normal ×1, Fast ×5, or Instant). Preferences are stored separately in `user://settings.json`.

## Initial database

The game reads `data/initial/initial_database.json` once per launch. Schema version 2 separates `regions`, `houses`, and `gladiators` from `house_rosters`. Region IDs link houses and gladiators to regional catalogs. Roster rows link a house ID and a gladiator ID to starter/reserve status, a tactical role, and a slot for starters. The loader validates these links before building the campaign's squads. Each shipped rival house opens with four starters and four reserves.

New campaigns copy the installed rival baseline. Existing saves that contain a baseline continue using their saved copy. Older v0.2.x slots without a stored baseline use the installed one for future rivals and keep any bout already prepared. To edit or replace the baseline, preserve region and house IDs for campaign continuity and restart the game. When exporting, include `data/initial/initial_database.json` in the export preset's non-resource file filter.

In camp, open **Handbook & Memorial → Factions & Regions** to inspect regional perks, scouting tendencies, and associated houses, or select a house to see its identity and founding squad. In **Schedule & Circuit → Circuit Standings**, select a rival name to see its starters, reserves, stats, baseline condition, and opening 3×3 formation. Rival arena deaths are recorded separately from the living squad. The house promotes a reserve where available and recruits to replace each casualty.

## Tests

The test scripts extend `SceneTree` and can be run from the project root:

```sh
godot --headless --path . --script res://tests/camp_smoke.gd
godot --headless --path . --script res://tests/combat_smoke.gd
godot --headless --path . --script res://tests/phase1_smoke.gd
godot --headless --path . --script res://tests/start_menu_smoke.gd
godot --headless --path . --script res://tests/ui_smoke.gd
godot --headless --path . --script res://tests/upgrade_ui_smoke.gd
godot --headless --path . --script res://tests/responsive_check.gd
godot --headless --path . --script res://tests/save_smoke.gd
godot --headless --path . --script res://tests/initial_database_smoke.gd
godot --headless --path . --script res://tests/load_inspect_smoke.gd
godot --headless --path . --script res://tests/session_settings_smoke.gd
```

| Script | Focus |
| --- | --- |
| `camp_smoke.gd` | Campaign setup, roster and lineup, tactical grid, scouting, transfers, facilities, calendar, and match resolution |
| `combat_smoke.gd` | Combat setup, live tactics and formation, role affinity, surrender, crowd favor, and arena conditions |
| `phase1_smoke.gd` | Region catalogs, scout generation, and the standalone scouting scene |
| `start_menu_smoke.gd` | Campaign setup flow and campaign bootstrap |
| `ui_smoke.gd` | Camp sections, tactics grid and drop validation, scouting and transfer UI, match flow, summary overlay, and surrender |
| `upgrade_ui_smoke.gd` | Manual EXP upgrade popup |
| `responsive_check.gd` | Window-size and screenshot probe |
| `save_smoke.gd` | Campaign round trip, deterministic continuation, slot operations, invalid saves, and the save/load menus |
| `initial_database_smoke.gd` | Fixed rivals, random player/scout generation, faction directory, legacy save compatibility, and header geometry |
| `load_inspect_smoke.gd` | Load picker states, valid slot restoration, title geometry, and rival standings inspection |
| `session_settings_smoke.gd` | Settings persistence, combat pacing, and return-to-title flows |

All eleven scripts exit with status 0 under Godot 4.7.2 in headless mode. Run the responsive probe in a window to exercise real resizing and screenshots.

## Project structure

```text
project.godot              Godot project configuration and autoload
data/
  initial/initial_database.json  Canonical versioned baseline
  initial_database.gd      Versioned baseline file reader
  regions.gd               Regional catalog and appearance lookup
scenes/
  start_menu.tscn/.gd      New-campaign setup (main scene)
  camp_screen.tscn/.gd     Camp, squad, tactics, training, scouting, and schedule UI
  match_3col.tscn/.gd      Live match UI and pacing
  scout_test.tscn/.gd      Standalone Phase 1 scouting bench
scripts/
  game_state.gd            Autoload holding the current campaign
  campaign_saves.gd        Versioned JSON slot storage
  campaign_snapshot.gd    Campaign state encoding and validation
  campaign_slot_menu.gd   Shared camp and title-screen slot picker
  camp_manager.gd          Economy, roster, progression, calendar, transfers, and results
  combat_engine.gd         4v4 auto-battle simulation
  gladiator.gd             Gladiator data, stats, fatigue, injuries, and stars
  scout_manager.gd         Recruit generation and roster membership
  tactical_roles.gd        3x3 grid and nine row-locked tactical roles
  tactics.gd               Five battle postures
  arena_conditions.gd      Arena modifiers
  rival_houses.gd          Rival baseline validation and fighter creation
  faction_directory.gd     Read-only handbook directory
  rival_inspector.gd        Rival squad and formation view
  facilities.gd            Facility definitions and costs
  start_menu.gd            Campaign setup logic
  scout_test.gd            Standalone scouting bench logic
  ui_kit.gd, tooltips.gd   Shared UI styling and rules text
  match_fx.gd              Match visual effects
  fighter_drag_source.gd, tactics_slot.gd, tactics_bench_drop.gd
                           Drag-and-drop support for the tactics grid
tests/                     Headless SceneTree checks
icon.svg                   Project icon
```

The `.tscn` files are minimal scene wrappers; most interface layout is constructed in the corresponding `.gd` scripts.
