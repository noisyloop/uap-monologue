# UAP-51 — Godot Project Roadmap

A hyper-speed 2D side-scrolling platformer where you pilot a small UFO. Mario-inspired
pacing and level structure, but the movement is thrust-based instead of jump-based.
First release: short, fast, fun, 6-8 levels, one original music track per level.

This document is the build spec.

---

## Status

Phases 0 through 8 are built, with the exceptions listed below. The project runs,
all eight levels are playable start to finish, and `tools/smoke_test.gd` passes
53 checks headlessly.

| Phase | State | Notes |
|-------|-------|-------|
| 0 Skeleton | done | Settings, input map, folder tree, three autoloads |
| 1 Movement | done | Thrust flight, momentum, tilt, all values `@export`ed |
| 2 Levels | done | TileSet, TileMapLayer terrain, camera limits, kill zones, instant restart |
| 3 Audio | done | Crossfading music, SFX pool, buses. **No audio files exist yet** — see below |
| 4 Interactions | done | Tractor beam, cows, boosts, drifter, chaser, sub-second death |
| 5 Shell | done | HUD, main menu, pause, level complete, level select, JSON save |
| 6 Content | done | 8 levels, one `LevelData` each, campaign in one resource |
| 7 Polish | mostly | Shake, trail, fades, coyote time, input buffering. **No ghost/par replay** |
| 8 Export | partial | `export_presets.cfg` is written; the builds themselves need a machine with export templates |

**Not done, deliberately:**

- **No audio files.** Rule 8 says all audio is supplied by the developer, so
  nothing was generated, not even silent stand-ins. The playback path is built and
  tested; every level simply plays silence and logs one warning until the `.wav`
  files land. `assets/audio/music/README.md` and `assets/audio/sfx/README.md` list
  the exact filenames the code already expects.
- **No ghost or par-time replay** (Phase 7, listed as optional). Par time is
  recorded and shown on the level complete screen, and the time turns green when
  you beat it, but there is no ghost to race.
- **No exported builds.** Export presets are configured; producing the binaries
  requires Godot's export templates and a run of Project → Export.

**Deviations from the folder structure in section 1**, all additive:

- `src/ui/level_select/` — Phase 5 asks for a level select grid but the tree in
  section 1 did not list a folder for it.
- `src/level/level_data.gd` and `src/level/level_list.gd` — the scripts that
  define the resource types whose `.tres` files live in `resources/`.
- `src/level/camera_rig.tscn|gd` and `src/player/saucer_visuals.tscn|gd` — both
  splits forced by rule 3. Camera behaviour was making `level.gd` too long, and
  sprite tilt plus engine trail was making `player.gd` too long.
- `src/level/checkpoint.tscn|gd` — Phase 4 says "respawn at the last checkpoint",
  which needs a checkpoint to exist.
- `tools/` — the placeholder art generator, the level builder and the headless
  smoke test. None of it ships; none of it is loaded at runtime.

---

## 0. Ground rules for whoever is writing the code (human or AI)

These are non-negotiable. The point of this project is that the developer understands
every line of it.

1. **Godot 4.4 or newer, GDScript only.** No C#, no GDExtension, no addons unless this
   document names one.
2. **One script per scene, and the script sits next to its scene file.** `player.tscn`
   and `player.gd` live in the same folder.
3. **No file over ~200 lines.** If a script is growing past that, it is doing more than
   one job. Split it and say why.
4. **No magic numbers in code.** Anything tunable (speed, gravity, jump force, timers)
   is an `@export` variable with a sensible default, so it can be adjusted in the
   inspector while playing.
5. **Signals go up, method calls go down.** A child never reaches up with
   `get_parent()`. It emits a signal, the parent decides what to do. The only global
   access allowed is to autoloads.
6. **Explain before you generate.** Before writing a new system, state in two or three
   sentences what it does and how it connects to the rest. Then write it.
7. **Every phase must end with a runnable game.** Never leave the project in a state
   that will not launch.
8. **No generated audio, ever.** No procedural music, no synthesised tracks, no
   AI-generated sound. All music and sound effects are supplied by the developer as
   files. Code only ever loads and plays them.
9. **Placeholder art is coloured rectangles**, clearly labelled as placeholder, until
   real sprites are dropped in. Never source art from anywhere else.

---

## 1. Folder structure

```
uap-monologue/
├── project.godot
├── export_presets.cfg
├── default_bus_layout.tres
├── .gitignore
├── README.md
│
├── src/                          # everything that has behaviour
│   ├── autoload/                 # singletons, registered in Project Settings
│   │   ├── game_state.gd         # current level, unlocks, best times
│   │   ├── audio_manager.gd      # all music + sfx playback goes through here
│   │   └── scene_loader.gd       # level changes and fade transitions
│   │
│   ├── player/
│   │   ├── player.tscn / .gd            # flight model, signals
│   │   ├── saucer_visuals.tscn / .gd    # tilt and engine trail
│   │   └── tractor_beam.tscn / .gd      # the abduction cone
│   │
│   ├── enemies/
│   │   ├── enemy_base.gd         # shared: health, death, hit detection
│   │   ├── drifter/              # slow floating enemy
│   │   └── chaser/               # accelerates toward the player
│   │
│   ├── pickups/
│   │   ├── cow.tscn / .gd        # abductable, the "coin" of this game
│   │   └── boost.tscn / .gd      # temporary speed pickup
│   │
│   ├── level/
│   │   ├── level.tscn / .gd      # base scene every level inherits from
│   │   ├── level_data.gd         # the LevelData resource type
│   │   ├── level_list.gd         # the LevelList resource type
│   │   ├── camera_rig.tscn / .gd # follow, look-ahead, shake
│   │   ├── goal.tscn / .gd
│   │   ├── checkpoint.tscn / .gd
│   │   └── kill_zone.tscn / .gd
│   │
│   └── ui/
│       ├── hud/  main_menu/  pause_menu/  level_complete/  level_select/
│
├── levels/                       # level scenes only, no scripts
│   ├── level_01.tscn ... level_08.tscn
│
├── assets/                       # raw files, no code
│   ├── sprites/{player,enemies,pickups,tiles,ui}
│   ├── audio/{music,sfx}
│   ├── fonts/                    # ui_theme.tres
│   └── tilesets/                 # terrain.tres
│
├── resources/
│   ├── level_list.tres           # the campaign, in order
│   └── level_data/               # one .tres per level
│
├── tools/                        # dev-only, never loaded by the game
│   ├── generate_placeholder_art.py
│   ├── build_levels.py
│   └── smoke_test.tscn / .gd
│
└── docs/
    └── ROADMAP.md                # this file
```

**Why this shape:** `src/` is behaviour, `assets/` is raw material, `levels/` is
content. When something breaks you always know which of the three to look in. It scales
to a much bigger game without reorganising, but it is small enough right now to hold in
your head.

---

## 2. Project settings (Phase 0)

- **Base resolution:** 384 x 216. Scales cleanly to 1920x1080 (5x) and 1280x720 (3.33x).
- **Stretch mode:** `viewport`. **Aspect:** `keep`. This gives crisp pixels at any
  window size with zero effort.
- **Rendering:** default texture filter set to **Nearest** so pixel art is not blurred.
  Renderer is Compatibility (OpenGL), which is what you want for 2D and for web.
- **Physics tick:** 60. All movement in `_physics_process`.
- **Window mode:** windowed by default at 3x (1152x648), resizable.

**Input map** (define these once, never check raw keys anywhere in code):

| Action        | Keyboard        | Gamepad         |
|---------------|-----------------|-----------------|
| `move_left`   | A / Left        | D-pad, stick    |
| `move_right`  | D / Right       | D-pad, stick    |
| `thrust`      | Space / W / Up  | A / bottom face |
| `abduct`      | J / Shift       | X / left face   |
| `pause`       | Escape          | Start           |
| `restart`     | R               | Select          |

`fullscreen` on F11 was added as well; the game does not read raw keys anywhere.

---

## 3. Phases

Each phase ends with something you can run and play.

### Phase 0 — Skeleton
- Create the project, apply the settings above, set up the input map.
- `git init`, add a Godot `.gitignore` (ignore `.godot/`, `export/`).
- Create the full folder tree from section 1.
- Register the three autoloads.
- **Done when:** the project runs and prints three lines.

### Phase 1 — Movement feel (the most important phase)
- `player.tscn`: `CharacterBody2D` + sprite + `CollisionShape2D`.
- Thrust-based flight, not jumping: constant weak gravity, hold `thrust` for upward
  acceleration, left/right accelerate to a hard top speed, momentum carries.
- Starting values, all `@export` on `player.gd`:
  `gravity = 900`, `thrust_force = 1500`, `max_fall_speed = 400`,
  `move_accel = 1800`, `max_speed = 260`, `air_friction = 900`.
- Tilt the sprite with speed. Lerp the rotation, do not snap it.
- **Done when:** flying a rectangle around an empty screen is fun on its own.

### Phase 2 — Levels and collision
- Tileset as a `TileSet` resource, `TileMapLayer` terrain, spawn `Marker2D`,
  `Camera2D` with smoothing and limits from the level bounds.
- `kill_zone.tscn` under the level; `goal.tscn` emitting `reached`.
- `R` restarts instantly. Instant restarts are essential for a speed game.
- **Done when:** you can fly a level, die by falling, and restart.

### Phase 3 — Audio
- `audio_manager.gd` owns two music players for crossfading plus a pool of SFX players.
- Public API, and nothing else in the game touches audio directly:
  `play_music`, `play_music_path`, `stop_music`, `play_sfx`, `play_sfx_path`.
- Buses: `Master` → `Music`, `Master` → `SFX` (`default_bus_layout.tres`).
- Music: one `.wav` per level in `assets/audio/music/`, Loop enabled in the Import tab.
- SFX: short `.wav` files, with random pitch variation on repeated sounds.
- **Done when:** each level starts its own track and the goal plays a sting.

### Phase 4 — Interactions
- `cow.tscn`: fly near it with `abduct` held and the tractor beam pulls it in.
- Tractor beam: an `Area2D` cone below the player, enabled while `abduct` is held.
- `boost.tscn`: temporary max-speed increase with a HUD meter.
- Enemies: `drifter` (fixed path) and `chaser` (accelerates toward you in range),
  both extending `enemy_base.gd`.
- Death: brief freeze, screen flash, respawn at the last checkpoint. Under one second.
- **Done when:** a level has a real objective and real danger.

### Phase 5 — Shell
- HUD: timer to hundredths, cows collected out of total, boost meter.
- Main menu, pause menu, level complete screen with time and best time.
- `game_state.gd` saves best times and unlocks to `user://save.json`.
- Level select grid.
- **Done when:** you can play start to finish without touching the editor.

### Phase 6 — Content
- One `LevelData` resource per level: id, display name, scene path, music file,
  cow total, par time. `resources/level_list.tres` holds them in order, so adding a
  level is a data change and not a code change.
- Eight levels: 1 wide open teaches thrust, 2 introduces cows, 3 tight corridors,
  4 introduces the drifter, 5 vertical climb, 6 introduces the chaser, 7 the long
  flowing showpiece, 8 everything at once.

### Phase 7 — Polish
- Screen shake on death and boost pickup. Subtle. Then halve it.
- Particle trail behind the saucer, scaled to speed.
- Fade transitions between scenes via `scene_loader.gd`.
- Coyote time (~0.1s) and input buffering (~0.1s).
  In a thrust game these mean something slightly different than in a jump game:
  `ground_grace_time` keeps the takeoff kick available for 0.1s after you leave the
  ground, and `input_buffer_time` remembers a thrust press made while the saucer was
  not accepting input, so a fast retry is not eaten.
- A ghost or par-time indicator, if speedrunning is the intent. *(Not built.)*

### Phase 8 — Export
- Project → Export. Presets for **Windows Desktop**, **macOS** and **Web** are in
  `export_presets.cfg`.
- Godot downloads export templates once, then cross-compiles.
- **Embed PCK** is on for Windows so the build is a single self-contained `.exe`.
- Test the Windows build by copying it to a clean folder and double-clicking it.
- macOS builds from an unpaid developer account show a Gatekeeper warning on other
  people's machines. For itch that is acceptable; note it on the page.
- **Generative AI disclosure on itch:** answer yes for **Code** only, no for Graphics,
  Sound and Text. Art and music are hand-made.
