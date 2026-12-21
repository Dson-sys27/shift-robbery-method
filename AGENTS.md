# AGENTS.md — Coordination guide for AI assistants

This file is for the AI assistants (Claude, Copilot, Cursor, ChatGPT…) used by each team member.
**Read it fully before changing anything**, together with the GDD.

Team (6): Hugo, Daniel, Sam, Samuel, Álvaro, David. Each person works with their own AI; you are
one of several agents committing to the same repository.

## 1. Sources of truth

| What | Where | Language |
|---|---|---|
| Game design (GDD) | [`docs/GDD_SHIFT_Methods_for_Robbery.md`](docs/GDD_SHIFT_Methods_for_Robbery.md) | Spanish |
| Coordination rules (this file) | `AGENTS.md` | English |
| Work split (owners, folders, contracts) | [`docs/WORK_SPLIT.md`](docs/WORK_SPLIT.md) | Spanish |
| Code, comments, node names, file names, commit messages | the repo | **English** |
| Conversation with your human | — | Spanish |

The GDD marks items as ✅ defined, ❓ **Pn** open question, 💡 proposal, ⚠️ assumption.
**Never treat ❓ or 💡 items as decided.**

## 2. Design assumptions rule

If you need a design decision that the GDD does not define (anything ❓, or not mentioned at all):

1. Ask your human first if the decision is significant.
2. If you must assume something to keep working, implement the **simplest reversible** option, and
3. **Add a row to GDD section 16.3 "Supuestos de diseño de la IA (sin confirmar)"** (in Spanish):
   next free ID (`S8`, `S9`…), the assumption, related GDD question, where it is applied in code, and
   `IA de <name> · <date>`. Also leave a `# TODO: ... (Pn / Sn)` comment at that spot in the code.

Never silently decide game design. Never edit the confirmed (✅) parts of the GDD unless your human
asks for it explicitly.

## 3. Project facts

- **Engine:** Godot 4.7 (GDD targets 4.7.2; 4.7.1 also works). All members must use the same minor version.
- **Language:** GDScript with static typing (`var x: int`, `-> void`).
- **Run it:** F5 starts the run-flow menu. F6 runs the scene currently open (use it for prototypes).
- **Casino prototype check:** open `Scenes/main.tscn` and press F6. Press F1 to advance one day and
  regenerate the map (more rooms and a bigger map) to simulate the day progression.
- **Pixel art:** 16×16, texture filter `Nearest` (project-wide), snap 2D transforms to pixel.
- **Input actions:** `move_left/right/up/down` (WASD, arrows, gamepad), `e_interact` (E), `shift_interact` (Shift).

### Known gap between prototype and GDD

The current prototype (casino map, slot machine, refill table, stalker NPC, real-time player movement)
is **top-down and real-time**. The GDD describes **isometric, turn-based, grid movement in 4 directions**.
The team has not yet decided how to migrate. Do not rewrite the prototype to match the GDD on your own;
raise it with your human.

## 4. Repository layout

```
docs/                    GDD and WORK_SPLIT.md (work split), both in Spanish
Scripts/core/            Run flow: RunManager (autoload), RunLog
Scripts/phases/          Phase screens (currently one placeholder)
Scripts/singleton/       Prototype autoloads: GameManager, TerrainGenerator
Scripts/interactive/     Interactive props (InteractivePref base class)
Scripts/player.gd        Player controller
Scenes/phases/           Phase scenes
Scenes/main.tscn         Casino prototype (open it and press F6)
Scenes/scenario|prefabs|npcs|player/
Resources/               TileSets, SpriteFrames
Textures/                Art assets (see licenses below)
```

Conventions: `snake_case` for files, folders, functions and variables; `PascalCase` for node names and
`class_name`; `UPPER_CASE` for constants and enum values. One script per scene, same base name.
Comments are short, in English, using `##` doc comments for classes, exports and public functions.

## 5. Run-flow base (how to plug in your work)

`RunManager` (autoload, `Scripts/core/run_manager.gd`) owns the run state and the loop from GDD 4.1:

```
MENU → SEARCH → HEIST → INVEST → (next day) SEARCH … → RUN_END → MENU
                  └── fail_run() (captured) → GAME_OVER → MENU
```

- **SEARCH:** inspect the level and plan. **HEIST:** turn-based robbery; escaping adds the loot to `money`.
  **INVEST:** a menu where the money is spent on items for the next heist.
- There is **no Investigate phase** (removed in GDD v0.4). When and how errors are evaluated is still open (GDD P95).

- State: `day`, `total_days`, `money`, `run_seed`, `phase`, `run_log`.
- Signals: `phase_changed(phase)`, `money_changed(money)`.
- API for phase scenes: `advance()`, `fail_run()`, `spend(amount) -> bool`, `start_run(seed)`.
- `RunLog` (`Scripts/core/run_log.gd`) records the current heist: `add_loot(value)`,
  `add_error(id, weight)`. The HEIST phase writes to it; it is evaluated when the player escapes.
- Phase scenes **never call `change_scene_*` themselves**; they call `RunManager` and it loads the next scene.

**To build a phase:** create its scene under `Scenes/phases/` (e.g. `heist.tscn`), then replace that
entry in `RunManager.PHASE_SCENES`. Until then every phase uses `phase_placeholder.tscn`, which has
buttons to simulate the flow.

The prototype `GameManager` (`bounty`, `map_size`) overlaps with `RunManager` (`money`). Do not add new
run-level state to `GameManager`; the team will decide how to merge them.

## 6. Git workflow (everyone pushes to `main`, no branches)

Because six people push to the same branch, follow these rules strictly:

1. **Before starting:** `git pull --rebase`.
2. **Small commits, push often** (at least at the end of every work session). Never sit on local work for days.
3. **Before pushing:** `git pull --rebase`, open the project in Godot, run it (F5) and check there are no
   errors in the Output panel. Never push something that does not start.
4. **Scenes (`.tscn`) and `project.godot` merge badly.** Do not edit a scene someone else is working on
   (see section 8). When adding autoloads, input actions or project settings, pull right before and push
   right after.
5. If a rebase hits a conflict in a `.tscn`/`.tres`, do not hand-merge blindly: keep the other person's
   version, then redo your change in the editor.
6. Never commit `.godot/` (already ignored). Do commit `.import` and `.uid` files.
7. **Never** `git push --force`, rewrite history, or delete files you did not create without asking your human.
8. Commit message format: `<type>: <short description>` in English, e.g. `feat: guard vision cone`,
   `fix: player stuck on door caps`, `docs: update GDD assumptions`, `refactor: …`, `art: …`.

Nota: la rama local `terrain-day-dave` se integró en `main` el 2026-12-09 y se mantiene sincronizada;
sustituye a `terrain-day-save`, que quedó sin usar. La rama anterior `grid-prototype` se eliminó al estar
ya integrada.

## 7. Before you finish a task

- The project opens and runs without new errors.
- New assumptions are listed in GDD 16.3.
- Section 8 and `docs/WORK_SPLIT.md` are updated (task status, requests).
- Tell your human what you changed and what is left.

## 8. Work in progress

The project is split into 6 workstreams, one per person: see **[`docs/WORK_SPLIT.md`](docs/WORK_SPLIT.md)**
for owners, owned folders, contracts between workstreams and the first milestone.
**Only edit the folders of your own workstream**; ask for anything else in its section 5 ("Peticiones entre bloques").

Update this table when you start and finish a task, so other agents avoid the same files.

| WS | Task | Owner | Files / scenes being touched | Status |
|---|---|---|---|---|
| 1 | Run flow base (`RunManager`, placeholder phases) | Daniel | `Scripts/core/`, `Scripts/phases/`, `Scenes/phases/` | Done |
| — | Casino prototype (procedural grid, room movement, alert NPCs) | David | `Scripts/singleton/`, `Scripts/interactive/`, `Scripts/player.gd`, `Scenes/main.tscn`, `Scenes/npcs/`, `docs/GDD_*.md`, `docs/WORK_SPLIT.md` | In progress (branch `terrain-day-dave`) |
| — | Terrain patterns, day growth, slot-machine rows, 1-cell/s NPC, high score | David | `Scripts/singleton/game_manager.gd`, `Scripts/singleton/casino_grid.gd`, `Scripts/singleton/terrain_generator.gd`, `Scenes/npcs/stalker.gd`, `Scripts/phases/phase_placeholder.gd`, `Scenes/scenario/casino.tscn` | In progress (branch `terrain-day-dave`) |
| — | Preset-style generation: slot grid, rooms 7–20, 1–4 doors, straight 2-cell corridors, 4-row back wall, map up to 112 | David | `Scripts/singleton/casino_grid.gd`, `Scripts/singleton/terrain_generator.gd`, `Scripts/singleton/game_manager.gd`, `docs/GDD_*.md`, `docs/WORK_SPLIT.md`, `AGENTS.md` | Integrated in `main`; F6 visual check pending |
| — | Square room board: fixed 5×5 rooms, 1-cell corridors, growth by room count, room-to-room movement (player + NPC), fixed full-map camera | David | `Scripts/singleton/casino_grid.gd`, `Scripts/singleton/game_manager.gd`, `Scripts/player.gd`, `Scenes/npcs/stalker.gd`, `Scenes/main.tscn`, `docs/GDD_*.md`, `docs/WORK_SPLIT.md`, `AGENTS.md` | Integrated in `main`; F6/F1 visual check pending |
| — | Doubled rooms, smooth follow camera, random lower-corner refill tables, 3-step turn system with Shift, ~1 NPC per 5 rooms | David | `Scripts/singleton/game_manager.gd`, `Scripts/player.gd`, `Scenes/npcs/stalker.gd`, `Scenes/npcs/stalker.tscn`, `Scenes/player/player.tscn`, `Scenes/main.tscn`, `Scripts/interactive/`, `docs/GDD_*.md`, `docs/WORK_SPLIT.md`, `AGENTS.md` | In progress (headless check passed); F6/F1 visual check pending |
| 3 | Prototype security: capture on chase, vision after every step, lost-sight search, seeded patrols (S28–S30) | Daniel | `Scenes/npcs/stalker.gd`, `Scripts/singleton/game_manager.gd`, `Scripts/player.gd`, `docs/GDD_*.md`, `docs/WORK_SPLIT.md` | Done (headless check passed); F6 visual check pending |
| 3 | Security overlay: guard state icons, watched-room tint, spotted/caught feedback, turn label, error count, off-screen arrows (S31) | Daniel | `Scripts/security/`, `Scenes/security/`, `Scenes/npcs/stalker.gd`, `Scripts/singleton/game_manager.gd` | Done (headless + screenshot check); F6 check pending |
| — | HUD `SCORE` (Micro 5 font, `bounty_changed`), no refill tables spawned, E uses closest room prop, slot machine spends 1 move | David | `Scripts/ui/`, `Scenes/ui/`, `Scripts/singleton/game_manager.gd`, `Scripts/interactive/refill_table.gd`, `Scripts/interactive/slot_machine.gd`, `Scenes/main.tscn`, `Fonts/`, `docs/GDD_*.md`, `docs/WORK_SPLIT.md`, `AGENTS.md` | In progress (headless check passed); F6 visual check pending |
| — | Black-market shop prototype: 3 perk cards from a Resource pool, buy with accumulated run bounty (`total_bounty`), every 3 days, effects for one day (S32) | David | `Scripts/shop/`, `Resources/skills/`, `Scripts/ui/carta_habilidad.gd`, `Scripts/ui/tienda_ui.gd`, `Scenes/ui/carta_habilidad.tscn`, `Scenes/ui/tienda_ui.tscn`, `Scripts/singleton/game_manager.gd`, `Scripts/interactive/slot_machine.gd`, `Scenes/npcs/stalker.gd`, `Textures/UI/black_market/`, `docs/GDD_*.md`, `docs/WORK_SPLIT.md`, `AGENTS.md` | Done on branch `feat/shop-black-market` (headless flow check passed); F6/F1 visual check pending |
| 5 | Search phase, Heist HUD (`[V]`/`[N]`/`[R]` layers, `Pass Turn` button, `SongCasino.mp3`), redesigned Main Menu, visual Invest mockup (`SongShop.mp3`), Options, Pause, Heist Result, Game Over, Run End, `Pixelify Sans` + `Jersey 10` fonts & ES/EN `Localization/` (S33–S39) | Samuel | `Scripts/ui/`, `Scenes/ui/`, `Scenes/phases/`, `Scripts/phases/`, `Fonts/`, `Localization/`, minimal hooks in `Scripts/singleton/game_manager.gd`, `Scripts/core/run_manager.gd`, `Scripts/security/security_overlay.gd`, `project.godot`, `docs/GDD_*.md`, `docs/WORK_SPLIT.md`, `AGENTS.md` | Done (headless check passed); F5/F6 visual check pending |
| 3 | Room-based guard vision, hearing radius, security per day, cameras, motion detectors, reinforcements, slot machine fixes (S41–S47) | Daniel | `Scripts/security/`, `Scenes/security/`, `Scenes/npcs/stalker.gd`, `Scripts/singleton/game_manager.gd`, `Scripts/singleton/casino_grid.gd`, `Scripts/interactive/slot_machine.gd`, `Scripts/phases/search_phase.gd`, `Scripts/phases/main_menu.gd`, `Scripts/ui/heist_tactical_layers.gd`, `Scripts/ui/heist_result.gd`, `Localization/`, `docs/` | Done (headless + screenshot check); F5 playtest pending |
| 6 | Heist outcome SFX: `SoundWin.mp3` on victorious heist/run end and `SoundLose.mp3` on capture (S48) | Álvaro | `Scripts/singleton/game_manager.gd`, `docs/GDD_SHIFT_Methods_for_Robbery.md`, `docs/WORK_SPLIT.md`, `AGENTS.md` | Done (F5/F6 audio check pending) |
| — | Board layout tests: merged room types (1x1/2x1/1x2/3x1/1x3), corridor wall grammar from `casino.tscn` example, +10% board size (S40), guide-based player/NPC movement without painting guides (S49) | David | `Scripts/singleton/casino_grid.gd`, `Scripts/singleton/terrain_generator.gd`, `Scripts/singleton/game_manager.gd`, `Scripts/player.gd`, `Scenes/npcs/stalker.gd`, `docs/GDD_*.md`, `docs/WORK_SPLIT.md`, `AGENTS.md` | In progress on `board-layout-tests` (merged main; headless checks pending after merge) |
| 3 | Zones as the unit of sight, noise, capture, devices and Search routes on the merged-room board; cameras watch whole rooms and re-detect each round in big ones (S50–S52) | Daniel | `Scripts/singleton/casino_grid.gd`, `Scripts/singleton/game_manager.gd`, `Scenes/npcs/stalker.gd`, `Scripts/security/`, `Scripts/phases/search_phase.gd`, `Scripts/ui/heist_tactical_layers.gd`, `Scripts/ui/heist_result.gd`, `Localization/`, `docs/` | Done (headless + screenshot check); F5 playtest pending |
| 6 | Camera sprite + 1s `SoundCameraAlert.mp3`, doorway `metal_detector_arch.png` detectors, breakable pot rooms (`day > 4`, 0–2 rooms, 1s `SoundPlayerNoise3.mp3`), and themed casino room decorations (S53–S55) | Álvaro | `Scenes/security/`, `Scripts/security/`, `Scenes/prefabs/casino_decor.tscn`, `Scripts/interactive/casino_decor.gd`, `Scripts/singleton/game_manager.gd`, `Scripts/phases/search_phase.gd`, `Scripts/ui/heist_tactical_layers.gd`, `Scripts/ui/heist_result.gd`, `Localization/translations.csv`, `docs/` | Done (F5/F6 visual & audio check pending) |
| 6 | Perimeter-only 4-prop casino decor, Minor Treasures (`gold_bullion_pallet.png` + `SoundCoins.wav`), 1 Major Safe per map (`SafeClose`/`SafeOpen`, 2-turn silent `[E]` vs instant loud `[F]`), and 10 usable tactical shop items (`[1]`–`[3]` / HUD click) (S55–S58) | Álvaro | `Scripts/shop/shop_catalog.gd`, `Scripts/interactive/minor_treasure.gd`, `Scripts/interactive/safe_treasure.gd`, `Scenes/prefabs/`, `Scripts/singleton/game_manager.gd`, `Scripts/security/`, `Scenes/npcs/stalker.gd`, `Scripts/phases/invest_phase.gd`, `Scripts/phases/search_phase.gd`, `Scripts/ui/tienda_ui.gd`, `Scripts/ui/carta_habilidad.gd`, `Scripts/ui/hud.gd`, `Localization/translations.csv`, `docs/` | Done (F5/F6 playtest pending) |
| 5 | Mandatory Safe before exit (`[F]` loud = 1 turn), error loot penalty (`-5%`/weight, cap `-35%`), High-Alert instant bust (`3.0`/`2.0`/`1.0`), Balatro-style 5 Antes × 3 days + exponential Endless (`12G/9C/9D`, Boss `+35%` Safe, double waves D21+), 1-zone cameras (fixed + 1-zone pan), `SHIFT ROBBERY METHOD` title, `Jersey 25` font, custom icons, loop-rich corridors, and luxury Casino art (cocktail/ATM props, wall frames, corridor runners, stanchions) (S58–S65) | Samuel | `Fonts/Jersey25/`, `Scripts/scenario/casino_atmosphere.gd`, `Scripts/singleton/`, `Scripts/core/`, `Scripts/security/`, `Scripts/interactive/`, `Scripts/shop/shop_catalog.gd`, `Scripts/phases/`, `Scripts/ui/`, `Scenes/npcs/stalker.gd`, `Textures/Icons/`, `Localization/translations.csv`, `docs/` | Done (verified in Godot 4.7.2) |
| 6 | Expanded Black Market catalog (14 active gadgets + 7 run-permanent upgrades = 21 items) with 11 new `32×32` pixel-art icons, 4-card mixed Invest shelf, passive HUD/Search badges & full mechanics (S66) | Álvaro | `Scripts/shop/shop_catalog.gd`, `Textures/Icons/icon_*.png`, `Scripts/singleton/game_manager.gd`, `Scripts/player.gd`, `Scripts/core/run_log.gd`, `Scripts/interactive/`, `Scripts/security/`, `Scenes/npcs/stalker.gd`, `Scripts/phases/invest_phase.gd`, `Scripts/phases/search_phase.gd`, `Scripts/ui/tienda_ui.gd`, `Scripts/ui/carta_habilidad.gd`, `Scripts/ui/hud.gd`, `Localization/translations.csv`, `docs/` | Done (F5/F6 playtest pending) |

## 9. Art and assets

Art is **part of the team's work**, not something already solved. The current textures only cover a
casino prototype. Still needed (GDD 10):

- A distinct tileset and props for each location: **Bank, Museum, Casino**.
- **Guards** (4-direction animations), the player, cameras, lasers, exits.
- Loot objects, Invest items and their icons, UI (HUD, menus).

Rules:

- 16×16 pixel art, 4 directions; keep a consistent palette and scale across locations.
  The GDD targets an **isometric** view: confirm the tile size with the team before producing tilesets (GDD P92).
- Folder layout: `Textures/<location>/` (`bank`, `museum`, `casino`), `Textures/characters/`,
  `Textures/items/`, `Textures/ui/`. Keep third-party packs in their own subfolder with their license file.
- **Every third-party asset must have a license that allows our use.** Add it to the list below
  (name, author, source URL, license) in the same commit that adds the files.
- Prefer one shared `TileSet` per location so rooms built by different people match.

### Asset licenses

| Asset | Folder | License |
|---|---|---|
| Modern Interiors (free version) | `Textures/Interiors`, `Textures/Characters` | **Non-commercial use only** (`Textures/Interiors/LICENSE.txt`) |
| 2D Top Down Pixel Art Tileset Casino | `Textures/casino_assets` | See its `ReadMe.txt` |
| Black-market shop background and perk icons | `Textures/UI/black_market/` | Provided by David for the shop prototype; origin/licence not documented yet — confirm before shipping (S32) |
| Pixelify Sans (Stefie Justprince, Google Fonts) | `Fonts/PixelifySans/` | **SIL Open Font License 1.1** (`Fonts/PixelifySans/OFL.txt`, `https://github.com/google/fonts/tree/main/ofl/pixelifysans`) |
| Jersey 10 (Sarah Cadigan-Fried, Google Fonts) | `Fonts/Jersey10/` | **SIL Open Font License 1.1** (`Fonts/Jersey10/OFL.txt`, `https://github.com/google/fonts/tree/main/ofl/jersey10`) |
| Chakra Petch (Cadson Demak, Google Fonts) | `Fonts/ChakraPetch/` | **SIL Open Font License 1.1** (`Fonts/ChakraPetch/OFL.txt`, `https://github.com/google/fonts/tree/main/ofl/chakrapetch`) |
| Jersey 25 (Sarah Cadigan-Fried, Google Fonts) | `Fonts/Jersey25/` | **SIL Open Font License 1.1** (`Fonts/Jersey25/OFL.txt`, `https://github.com/google/fonts/tree/main/ofl/jersey25`) |
