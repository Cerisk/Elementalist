# ELEMENTALIST — Game Design & Technical Handoff

> This document is written so a human **or another AI coding agent** can pick up the project
> with no other context. It describes the vision, the current demo, the code architecture,
> conventions, and a prioritized roadmap.

---

## 1. Vision

**Elementalist** is a 2D top-down action RPG. The player chooses one of four elements at the
start of a run. Each element is a distinct playstyle, not just a color swap:

| Element | Fantasy | Design pillars |
|---|---|---|
| **Earth** | Immovable juggernaut | Slow, high HP, heavy hits. **Terrain creation + crowd control** (stuns, knockback, walls). |
| **Wind** | Untouchable duelist | Fastest movement, rapid low-damage attacks. **Projectile manipulation** — reflect enemy projectiles, empower/redirect teammates' projectiles. |
| **Water** | Adaptive guardian | Fluid movement, **balanced offense/defense**, **support** (healing, shields, slows). |
| **Fire** | Reckless artillery | **Glass cannon**: lowest HP, highest damage, **AoE** focus, damage-over-time (burn). |

Core loop (target): pick element → fight through rooms/arenas with AI or co-op teammates →
earn upgrades that deepen your element's identity → boss → repeat.

Team play is central: several kits (Wind, Water) are designed around *teammates*. The demo
includes an AI Penguin Engineer ally so those mechanics are already testable.

---

## 2. What the demo contains (v0.8)

- **CORE MECHANIC - move OR cast, never both** (see section 3, "Casting"). Every ability has a wind-up;
  you must stand still to start it, and moving during a wind-up, dodge/dash or channel cancels it
  (Aether + cooldown still spent). Enemies and the ally obey the same rule with telegraphed wind-ups.

- **Aether resource** for every hero (see section 3): 100 pool, starts full, regenerates 1/s; basic attack 2,
  skills 20 each, dodge 3. Bar under the HP bar; costs shown on the ability slots.

- **Themed Survival stages** (`scripts/arena_theme.gd` + `scripts/theme_fx.gd`), picked from the hero's element:
  | Element | Stage | Floor | Surroundings / backdrop | Obstacles | Animated |
  |---|---|---|---|---|---|
  | Earth | Sunbaked Canyon | ochre sand, cracks, pebbles, dry brush | canyon strata; desert sky, sun, mountains, mesas | striped sandstone boulders | drifting dust |
  | Wind | Cloudtop Sanctuary | fluffy cloud island, wind sigil | open sky, floating isles, cloud sea | broken marble columns on cloud puffs | wind streaks, drifting clouds |
  | Water | Tidepool Shore | beach sand, tide pools, shells, starfish, seaweed | ocean, sea stacks, lighthouse | barnacled sea rocks with seaweed + foam | pool shimmer, waves, shoreline foam |
  | Fire | Molten Caldera | basalt, glowing lava cracks, magma pools, obsidian shards | lava sea with crust plates; volcano with lava streams | obsidian boulders with lava cracks | pulsing lava glow, rising embers |
  All procedural (no image files), fixed random seed per stage. The stage name shows as a banner when the
  run starts and in the pause menu. Arena is now `Rect2(40, 190, 1200, 585)` (ground units) so the top of
  the screen shows each stage's backdrop. Decorations are visual only (no gameplay effect yet).

- **Main menu** on launch (`scripts/title_menu.gd`), background `assets/ui/main_menu_bg.png` (the four
  heroes walking their elemental paths toward the shadowed spire). Options:
  | Option | Status |
  |---|---|
  | Single Player | not implemented (shows "coming soon") |
  | Survival | opens the character select -> 3-wave arena (the current demo) |
  | Multiplayer | not implemented (shows "coming soon") |
  | Options | opens the Options menu (Display / Audio / Controls) |
  | Exit | quits the game |
  Screen flow: main menu -> character select -> game; **Esc** goes back one step on menus and opens the
  pause menu in game.
- **Pause menu** (`scripts/pause_menu.gd`), opened in-game with the Pause key (Options > Controls >
  Back / Pause, Esc by default; Esc always works too). Same look as the main menu. The SAME three options in
  every mode: **Resume Game** (unfreeze) / **Options** (opens the Options screen over the frozen game, Back
  returns to the pause menu) / **Return to Main Menu** (asks "Progress in this run will be lost" - Yes/No,
  defaults to No). Freezing is per mode via `MODE_FREEZES` in `main.gd`: Single Player and Survival freeze
  (`get_tree().paused`), Multiplayer keeps running (menu shows "Game is still running"). The world's `mode`
  field ("single" | "survival" | "multi") selects this. Pause menu + Options live on a CanvasLayer (layer 10)
  with `PROCESS_MODE_ALWAYS`; everything in the world pauses (including `world.delay()` timers).
- **Options menu** (`scripts/options_menu.gd`, values in `scripts/settings.gd`), saved instantly to
  `user://settings.cfg` (Windows: `%APPDATA%\Godot\app_userdata\Elementalist\settings.cfg`):
  - *Display:* resolution (1280x720 to 3840x2160, filtered to the monitor), window mode
    (Windowed / Fullscreen / Exclusive Fullscreen), VSync. The game always renders at 1280x720 and scales.
    Godot 4.4+ runs the game *embedded* in the editor by default, and an embedded game cannot resize its
    window ("Embedded window can't be resized"). `Settings.is_embedded()` detects this and skips window
    changes (the Options screen shows a note). To test resolution/window mode from the editor:
    Game tab > uncheck "Embed Game on Next Play". Exported builds are unaffected.
  - *Audio:* Master, Music, Ambient, Sound Effects (VFX), Main Menu / Pause sliders (0-100%, 0 = muted),
    each with a preview tone. They drive audio buses named `Master`, `Music`, `Ambient`, `VFX`, `Menu`
    (created at startup). Menu/pause music and menu sounds use `Menu`, the level ambience uses
    `Ambient`; new sounds just set their AudioStreamPlayer's `bus` to the matching name.
  - *Controls:* primary + secondary binding (keyboard key or mouse button) for Move Up/Down/Left/Right,
    Basic Attack, Skill 1, Skill 2, Dodge, Restart Run, Back/Pause. Assigning a key that is already used
    moves it (one key never triggers two actions). Del clears a slot; each tab has Reset to defaults.
    The HUD ability bar and on-screen hints show the current bindings.

- **3/4 "2.5D" view** (Pokémon-style): tilted ground plane, standing pixel-art characters with
  shadows, depth sorting, boulders/walls with height, projectiles that fly above the ground.
- **Art direction** is set by the owner's art in `docs/`: `art_character_sprite_sheet.png` (official
  hero sprites: portrait + front/back/side/walk frames) and `art_reference_character_select.png` (UI mood).
  Hero portraits and in-game sheets are imported directly from the sprite sheet
  (`tools/import_character_sheet.py`). Enemies are generated pixel art in the same style
  (dark outline, 3-tone shading, 2x chunky pixels) by `tools/generate_enemies.py`.
- **Playable characters** (select-screen order: Earth, Fire, Water, Wind):
  - Earth — *The Steadfast Monk*: "A steadfast monk who finds peace in any battle." Burly, bald, heavy brows, two-tone ochre/brown robe with wide sleeves, black belt, sandals.
  - Fire — *The Battle-Hungry Pyromancer*: "A battle-hungry fighter who craves strong opponents." Wild-eyed girl, messy red hair in a high ponytail, red sleeveless top + sash, arm wraps, dark baggy pants, boots.
  - Water — *The Adventurous Tidecaller*: "An adventurous soul who dreams of the open seas." Teenage boy, white sailor cap with blue band, brown hair, open blue shirt over white tee, shoulder bag, denim shorts, sneakers.
  - Wind — *The Serene Windwalker*: "A serene soul who drifts through life like a cloud." Slender woman, long flowing purple hair, closed calm eyes, white robe with lavender skirt/sash, floating lavender ribbons. (Wind's theme color is purple/lavender.)
  - Ally — *Penguin Engineer*: goggles, leather cap, tool backpack and wrench; follows the hero and
    throws spinning bolts. About 1/3 of a hero's height. Sprite: `assets/sprites/penguin_engineer.png`.
- **Enemies:** red horned imp (Grunt), purple floating spore-eye (Spitter), horned ogre (Brute) — 4-frame animated sprites.
- **Select screen**: dark night-teal backdrop, dark navy panels with steel-blue borders and light text
  (gold border on the highlighted hero), colored name tabs; each panel shows bio, role,
  HP/Speed/Defense bars, abilities, passive.

- Element select screen (4 cards with stats, abilities, passive).
- One arena (1200×610) with permanent rock obstacles.
- Main-menu cursor: the Penguin Engineer walks (front-facing walk cycle) beside the highlighted option.
- Player with 4 ability slots per element: **attack, skill_1, skill_2, dodge**, plus a passive.
- AI teammate **Penguin Engineer**: follows player, auto-throws bolts at the nearest enemy, gets back up 6 s after being downed.
- 3 enemy types: **Grunt** (melee chaser), **Spitter** (ranged kiter), **Brute** (slow tank).
- 3 waves → Victory, or Defeat if the player dies. R restarts, Esc returns to menu.
- Status effects: **stun, slow, burn, knockback, shield**, invulnerability frames on dodge.
- HUD: HP/shield bar, ally HP, wave/score, cooldown bar, banners. Screen shake, damage numbers.
- Headless self-test mode (`-- --autotest`).

Characters use generated pixel-art sprite sheets; enemies, terrain and effects are still drawn
in code with `_draw()`.

**Audio (placeholder, 8-bit dark fantasy)** - `scripts/audio.gd`, files in `assets/audio/`:

| When | File | Bus | Notes |
|---|---|---|---|
| Title, character select, Options | `music/main_menu.wav` | Menu | 40 s loop, four sections: wind, water, earth, fire |
| Pause menu (and Options opened from it) | `music/pause_menu.wav` | Menu | 14 s loop, faster/brighter; the level ambience is paused underneath and resumes where it left off |
| In a stage (all four for now) | `music/cave_ambient.wav` | Ambient | 48 s loop, faint cave tune + wind + drips |
| Menu: up / previous | `ui/move_up_wind.wav` | Menu | wind |
| Menu: down / next | `ui/move_down_water.wav` | Menu | water |
| Menu: OK / select | `ui/select_earth.wav` | Menu | earth |
| Menu: back / Esc | `ui/back_fire.wav` | Menu | fire |

Tracks cross-fade (0.6 s). Menu sounds are only triggered from menu code (title, character select,
pause, options), never in gameplay; mouse hover plays up/down by direction. Loops are set in each
music file's `.import` (`edit/loop_mode=2`). The source synth is kept in the project files
(`audio/placeholder/make_audio.py`).

---

## 3. Full ability reference (numbers live in `scripts/elements.gd`)

### Casting - core mechanic (move OR cast, never both)
Applies to every hero, enemy and the ally. Settings in `Elements.CASTING`; per-ability `"cast"` (wind-up
seconds) and `"channel"` (seconds) in each ability's data.
- **Start:** you must be standing still (no movement key held). Otherwise "Stand still to cast" - nothing spent.
- **Wind-up:** Aether is paid and the cooldown starts immediately; the hero is rooted, a cast bar fills over
  their head and the ability slot fills. Pressing any movement key **cancels** it ("Cancelled!") - the
  Aether and cooldown are NOT refunded. Stuns also interrupt.
- **Dodges / dashes** (Rock Roll, Zephyr Dash, Flowing Step, Tidal Surge's surge): moving during the dash
  cancels it (stops in place; Tidal Surge leaves no pool). Dodges go toward the cursor.
- **Channels:** Healing Spring heals only while you keep still (up to 3.5 s); moving breaks the channel.
- Strict variant: `CASTING.block_start_while_moving = false` -> pressing an ability while moving starts it
  and cancels it immediately (spending the Aether).
| Ability | Earth | Wind | Water | Fire |
|---|---|---|---|---|
| Basic attack | 0.30 s | 0.10 s | 0.18 s | 0.22 s |
| Skill 1 | Fissure 0.45 s | Gale Burst 0.20 s | Tidal Surge 0.25 s (+ dash) | Flame Nova 0.40 s |
| Skill 2 | Stone Wall 0.50 s | Tailwind 0.35 s | Healing Spring 0.40 s + 3.5 s channel | Meteor 0.55 s |
| Dodge | instant (dash) | instant (dash) | instant (dash) | Blink 0.12 s |
**Enemies** stop and telegraph every attack (red ring filling at the feet + "!"): Grunt 0.35 s, Spitter
0.5 s (charges its shot), Brute 0.7 s. Melee hits only land if the target is still in reach when the
wind-up ends - step away or dodge to make them miss. Stun or heavy knockback interrupts them.
**Ally** (Penguin Engineer) stops for 0.25 s to throw each bolt.

### Aether (ability energy)
Lore: Aether is the mythical "fifth element" - the medium through which each hero channels their
element's power; each element's land holds a spring of Aether used to develop skills.
Gameplay: every hero has an Aether pool shown under the HP bar (greyish-gold bar labelled "Aether").
Same values for all classes for now (`Elements.AETHER`):
| Pool | Start | Regen | Basic attack | Skill 1 | Skill 2 | Dodge (Space) |
|---|---|---|---|---|---|---|
| 100 | full | 1 / s | 2 | 20 | 20 | 3 |
Casting without enough Aether does nothing: the bar flashes red and "Not enough Aether" pops up
(throttled). Each ability slot in the HUD shows its cost (gold diamond, red when unaffordable).
Per-class overrides: add `"aether": {"max": .., "regen": .., "costs": {slot: ..}}` to that element's DATA
entry; `Elements.aether_max/aether_regen/aether_cost(id, ...)` fall back to the defaults.
Balance note: with these placeholder numbers, rapid basic attacks drain the pool quickly (e.g. Wind Blades
~9/s x 2 = 18 Aether/s vs 1/s regen) - tune `costs`/`regen` or attack cooldowns together.

### Basic attack ranges (left click)
All reaches are `BASE_RANGE x range_mult` (`Elements.BASE_RANGE = 85 px`, Earth = the standard x1.0).
Projectile speeds are multiples of `Elements.AIR_SPEED = 900 px/s` and change linearly over the range;
projectiles stop exactly at their range (fireballs explode there). Change `BASE_RANGE` to rescale all classes.
| Class | Range | Reach | Travel |
|---|---|---|---|
| Earth | x1.0 | 85 px | instant cone - hits everything in the AoE at once |
| Air (Wind) | x2.0 | 170 px | starts fastest (900 px/s) and slows to 40% (360) by the end |
| Fire | x1.5 | ~128 px | slowest, constant 1/3 of Air (~300 px/s); each hit adds a stacking DoT = +10% of the hit's damage over 0.75 s |
| Water | x2.5 | ~213 px | starts at 0.8x Air (720) and accelerates to 1.1x Air (990) by the end |

### Earth — Bruiser / Crowd Control (HP 180, speed 150, 30% damage reduction)
- **Passive – Stalwart:** −30% damage taken, immune to knockback.
- **Attack – Boulder Smash:** 34 dmg melee cone (base range 85 px, 130°) hitting everything inside at once, strong knockback, briefly slows you (wind-up feel).
- **Skill 1 – Fissure (5 s):** 7 spike eruptions travel along aim line; 22 dmg + 1.6 s stun each.
- **Skill 2 – Stone Wall (8 s):** 7 rock pillars perpendicular to aim for 7 s. Block enemy movement and enemy projectiles. Small damage + knockback on raise.
- **Dodge – Rock Roll:** short roll, i-frames.

### Wind — Skirmisher / Projectile Control (HP 95, speed 265)
- **Passive – Slipstream:** fastest move speed, 0.6 s dodge cooldown.
- **Attack – Wind Blades:** hold to fire ~9 blades/s, 7 dmg each, slight spread; 170 px, fast-then-slowing.
- **Skill 1 – Gale Burst (4 s):** 170 px shockwave. **Enemy projectiles in range are reflected** (become friendly, ×1.6 dmg/speed). **Friendly projectiles in range (yours and the ally's) are supercharged** (×1.6 dmg/speed, +1 pierce). Enemies knocked back + slowed.
- **Skill 2 – Tailwind (11 s):** 6 s buff — all friendly projectiles home toward enemies, the ally fires 2× faster, you move +30%.
- **Dodge – Zephyr Dash:** long, very fast dash with i-frames.

### Water — Balanced / Support (HP 130, speed 205, 10% damage reduction)
- **Passive – Flow:** regenerate 3 HP/s while moving (a nice counterweight to having to stand still to cast).
- **Attack – Water Lash:** 14 dmg piercing bolt (hits 2 targets), 35% slow 1.2 s; ~213 px, accelerating.
- **Skill 1 – Tidal Surge (5 s):** dash 240 px dealing 26 dmg + knockback to everything passed through; leaves a healing pool (10 HP/s, 4 s).
- **Skill 2 – Healing Spring (10 s):** CHANNEL - 130 px zone that lasts while you stand still (up to 3.5 s) — heals friendlies 22 HP/s, slows enemies 35%; grants a 30-pt shield to friendlies in range on cast. Moving breaks it.
- **Dodge – Flowing Step:** medium slide.

### Fire — Glass Cannon / AoE (HP 75, speed 210, takes +20% damage)
- **Passive – Kindling:** fireball hits add a stacking scorch DoT (+10% of the hit over 0.75 s); Fire's skills
  apply burn (3 dps, 2 s) if not already burning harder. Stacking DoTs live in `entity.gd` (`apply_dot`, `dots`).
- **Attack – Fireball:** slow (~300 px/s), ~128 px range, explodes for 18 dmg in 55 px radius (also at max range) + scorch DoT.
- **Skill 1 – Flame Nova (5 s):** 150 px ring around self, 42 dmg + knockback + burn.
- **Skill 2 – Meteor (9 s):** telegraphed at cursor (max 420 px), lands after 0.9 s: 85 dmg in 120 px, stun 0.4 s, leaves burning ground (18 dps, 3.5 s).
- **Dodge – Blink:** instant teleport 160 px, flame burst left behind.

### Enemies (`scripts/enemy.gd` → `TYPES`)
| Type | HP | Speed | Behavior |
|---|---|---|---|
| Grunt | 42 | 115 | Chases nearest friendly, contact damage 10 |
| Spitter | 32 | 95 | Keeps ~260 px range, strafes, shoots 9-dmg orbs every 1.8 s |
| Brute | 280 | 62 | Slow tank, 26 contact damage, big knockback |

Waves (`scripts/world.gd` → `WAVES`): `5 grunts` → `6 grunts + 3 spitters` → `6 grunts + 4 spitters + 1 brute`.

---

## 4. Engine & architecture

**Engine: Godot 4.3+ (GDScript), GL Compatibility renderer** (developed on 4.7; autotest passes on 4.3 and 4.7). Chosen because it is free/open source,
purpose-built for 2D, light enough for any PC, and every file is plain text — ideal for AI agents
to read, diff and edit. The demo deliberately builds almost everything **in code** (one tiny
`.tscn`), so an agent never has to hand-edit complex scene files.

```
project.godot          engine config (1280x720, main scene, nearest-neighbour texture filter)
assets/sprites/<hero>.png      hero sheets (imported from docs/art_character_sprite_sheet.png)
assets/sprites/penguin_engineer.png  ally sheet (owner art, 4x4 grid of 18x16 frames; rows down/up/left/right)
assets/sprites/rook.png        old placeholder ally (unused)
assets/sprites/enemy_*.png     enemy animation strips (generated)
assets/portraits/*.png         select-screen portraits (imported from the sprite sheet)
docs/art_character_sprite_sheet.png       OFFICIAL hero art (source for the import script)
docs/art_reference_character_select.png   select-screen mood reference
tools/import_character_sheet.py  slices the hero art sheet -> game sheets + portraits
tools/generate_enemies.py        draws enemy pixel art
tools/generate_sprites.py        draws the ally (legacy generator)
tools/generate_sprites.py  regenerates the sheets (Python + Pillow)
scenes/Main.tscn       single root node -> scripts/main.gd
scripts/
  main.gd              input map, screen flow (title -> character select -> game), select screen, autotest
  title_menu.gd        main menu (options list, background, embers); emits chosen(id)
  options_menu.gd      Options screen (tabs, sliders, rebinding capture); open(from_game) dims the game
  pause_menu.gd        in-game pause menu (Resume / Options / Return to Main Menu + confirm)
  settings.gd          all settings (static): defaults, load/save, apply display/audio/bindings
  audio.gd             music/ambience cross-fades + menu sounds; static API: play_track(), play_over(), resume_held(), ui()
  elements.gd          ALL element stats & ability numbers (data only)
  view.gd              3/4-view constants + drawing helpers (DEPTH, upright(), ellipse(), shadow())
  rock.gd              terrain with height: themed boulders/columns (`style`) + Earth Stone Wall pillars
  arena_theme.gd       stage looks per element: draw_static() (backdrop/floor/decor), draw_fx(), rock_style()
  theme_fx.gd          draws the stage's animated effects every frame (z_index 1, pauses with the game)
  world.gd             arena, waves, terrain, entity queries, shared ability helpers
  entity.gd            base class: HP, shield, damage, stun/slow/burn/knockback, movement
  player.gd            player; one function per ability: _<element>_<slot>()
  ally.gd              AI teammate the ally
  enemy.gd             enemy archetypes (TYPES dict) + AI
  projectile.gd        generic projectile (reflect()/boost() used by Wind)
  zone.gd              persistent ground areas (heal pools, burning ground, slow fields)
  effect.gd            visual-only effects (rings, bursts, arcs, spikes, telegraph, text)
  hud.gd               HUD drawn on a CanvasLayer
```

### The 3/4 view (how the 2.5D illusion works)
- All gameplay runs on a flat **ground plane** — positions, collision radii and AoE sizes are ground units.
- `World` is scaled by `(1, View.DEPTH)` (0.8), squashing the ground: circles on the ground (AoE, zones,
  shadows, status rings) automatically render as ellipses, reading as a tilted floor.
- Anything that **stands up** (characters, rocks, spikes, flying projectiles, HP bars, text) calls
  `View.upright(self)` in `_draw()` to cancel the squash and draws in screen pixels upward from its feet
  (negative y = up). Call `View.ground(self)` to return to ground units.
- `World.y_sort_enabled = true`: children are depth-sorted by their y (their feet). z_index layers:
  ground decals/zones/telegraphs 1 → y-sorted actors (entities, rocks, projectiles, spikes) 2 → text 5.
- **Always use `position`, never `global_position`** for gameplay math (global includes the squash).
  Mouse aim = `world.get_local_mouse_position()` (already in ground units).
- Projectiles have a `height` (screen px above ground) and a ground shadow; collision is at ground level.

### Sprite sheets
- Heroes/ally: one PNG each, **6 columns** (idle, walk 1–4, cast) × **4 rows** (down, left, right, up),
  **64×80 px frames**, feet at y = 76, drawn 1:1. Front/back walks use the art's 3 frames (step, stand,
  step, stand); side walks use its 4 frames; left = mirrored right; "cast" = the second side pose / idle.
- **Per-character layouts:** `entity.gd` exposes `frame_size`, `feet_y`, `sprite_scale`, `row_for_dir`
  (sheet row for down/left/right/up), `anchor_x` (feet x per facing), `idle_col`, `walk_cols`, `cast_col`.
  The penguin uses 18x16 frames at 1.5x with rows [0, 2, 3, 1] and per-facing foot anchors
  [7.5, 9.5, 6.5, 7.5] (its wrench sticks out to one side, so frame-centering would drift off its shadow).
- Enemies: `enemy_<kind>.png`, 4 frames in one row facing right (mirrored for left), bottom edge = ground.
- `entity.gd` handles them: `sheet`, `update_anim(delta, move_dir, face_dir)`, `draw_sprite()`, `cast_t`
  (set when an ability fires to show the cast pose).
- **Updating hero art:** replace `docs/art_character_sprite_sheet.png` with a sheet in the same arrangement
  (4 columns: tab, portrait, 3 front, 3 back, 2 side-idle facing right, 4 side-walk facing right; transparent
  background) and run `python tools/import_character_sheet.py`. Or edit the PNGs in `assets/` directly.
- **Next art steps:** dedicated cast/attack/hurt poses for heroes and the penguin; enemy redesigns by hand.

### Key conventions
- **Teams:** `team = "player"` (player + allies, group `"friendly"`) vs `team = "enemy"` (group `"enemies"`). Projectiles have their own `team` and are in group `"projectiles"`.
- **Collision** is simple circle math on the ground plane (no physics bodies). `world.resolve_position(ent)` pushes entities out of obstacles and clamps to the arena. Obstacles are `rock.gd` nodes in `world.obstacles` (`r` = radius, `life = -1` permanent).
- **Abilities** call world helpers instead of touching other nodes directly:
  - `world.damage_area(center, radius, dmg, target_team, knockback, stun, slow, slow_time, burn_dps, burn_time)`
  - `world.spawn_projectile({...})`, `world.spawn_zone({...})`, `world.spawn_effect({...})`, `world.spawn_text(...)`
  - `world.add_obstacle(pos, r, life)`, `world.delay(seconds, callable)`, `world.shake(amount)`
  - Queries: `world.enemies()`, `world.friendlies()`, `world.projectiles()`, `world.nearest_enemy(pos, max)`.
- Config dicts for projectiles/zones/effects set any matching property by name (see `configure()`), so new options = add a `var` to the script.
- HUD is on a CanvasLayer (unaffected by screen shake and the ground squash).

### How to add things
- **New stage / theme:** add an id to `ArenaTheme.THEMES`, generate its decorations in `_generate()`, and
  write `_bg_<id>`, `_floor_<id>`, `_standing_<id>`, `_rim_<id>` (+ cases in `update()` / `draw_fx()`).
  To give a stage its own ground hazards later (e.g. lava pools that burn), read `theme.pools` in world.gd.
- **New game mode (Single Player / Multiplayer):** create the world with `w.mode = "single"` or `"multi"`;
  the pause menu then works automatically (freezing per `MODE_FREEZES`).
- **New rebindable action:** add it to `Settings.ACTIONS` + `Settings.DEFAULT_BINDINGS`; it appears in the
  Controls tab automatically. Read it with `Input.is_action_pressed("<name>")`.
- **New sound:** AudioStreamPlayer with `bus = "VFX"` (or Music / Ambient / Menu). New music track: add it to
  `Audio.TRACKS` in `audio.gd` and set `edit/loop_mode=2` in its `.import`; a new menu sound goes in `UI_SOUNDS`.
- **Wire up a main-menu option:** in `title_menu.gd` set the option's `"enabled": true`, then handle its id
  in `main.gd` -> `_on_title_chosen()`.
- **New ability / rebalance:** edit numbers in `elements.gd`; logic in `player.gd` `_<element>_<slot>()`.
- **New element (e.g. Lightning):** add an entry to `Elements.DATA` + `ORDER` (incl. `sprite`, `portrait`, `bio`, `character`), then write four functions `_lightning_attack/_skill_1/_skill_2/_dodge` in `player.gd`. The menu, HUD and autotest pick it up automatically (menu layout assumes 4 columns — adjust `_card_rect`).
- **New enemy:** add to `enemy.gd` `TYPES`, add behavior branch in `_process()` if needed, add to a wave in `world.gd` `WAVES`.
- **Verify:** `godot --headless --path . -- --autotest` must print a report per element with no `SCRIPT ERROR` lines.

---

## 5. Roadmap (suggested order)

1. **Art & feel:** hand-drawn/refined character sheets (more walk frames, per-ability cast poses, hurt/death), enemy + terrain sprites, 3/4-view TileMap tileset, hit-stop, particles, SFX/music.
2. **Convert to physics nodes** if levels get complex: `CharacterBody2D` for entities, `Area2D` for projectiles/zones, TileMapLayer for terrain (Earth walls become tiles/StaticBody2D).
3. **Real levels:** room-based dungeon or overworld with TileMaps, doors, camera follow (`Camera2D`).
4. **Progression:** XP/levels, per-element skill tree (e.g. Earth: bigger walls / walls that explode; Wind: reflected shots chain; Water: heal → shield conversion; Fire: burn spreading).
5. **Element combos (team synergy):** Wind + Fire = fire tornado (Gale Burst spreads burning ground); Water + Earth = mud (slow field); Water + Fire = steam (blind); Wind + Water = storm.
6. **Co-op:** local 2-player first (second input set), then online via Godot's MultiplayerAPI. the ally's AI stays as filler.
7. **Bosses** with patterns that test each element (projectile spam for Wind, swarms for Fire, burst damage for Water, mobility checks for Earth).
8. **Save system, menus, settings, controller support.**

## 6. Known demo limitations
- Character sprites are simple generated pixel art (3-frame walk); enemies/terrain are code-drawn. Audio is placeholder (menus + ambience only, no combat SFX yet).
- Single arena, fixed camera, no progression between runs.
- Balance is first-pass; autotest shows all four elements can clear all 3 waves, but Fire/Wind are riskier (by design).
- Menu layout is hard-coded for 4 elements.
