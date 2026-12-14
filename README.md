# Elementalist — 2D Action RPG Demo (Godot 4)

Pick one of four elements (**Earth, Wind, Water, Fire**), fight alongside an AI Penguin Engineer
teammate, and survive three waves of enemies.

## Run it
1. Download **Godot 4.3 or newer** (standard edition, not .NET): https://godotengine.org/download
2. Open Godot → **Import** → choose this folder's `project.godot` → **Import & Edit**.
3. Press **F5** (or the ▶ Play button).

No plugins needed. The game uses a Pokémon-style 3/4 view; character sprite sheets are in
`assets/sprites/` (regenerate/tweak them with `python tools/generate_sprites.py`).

## Menus
The game opens on the **main menu**: Single Player, Survival, Multiplayer, Options, Exit.
**Survival** leads to character select and the demo arena; **Options** sets resolution,
window mode, VSync, five volume sliders and custom key bindings (saved automatically).
Single Player and Multiplayer are placeholders for now. Use W/S or arrows + Enter, or the mouse. Esc goes back.

## Core rule: move OR cast
You can't move and use abilities at the same time. **Stand still** to start an attack, skill or dodge;
pressing a movement key while it's winding up (cast bar over your head), while dodging, or while
channeling (Healing Spring) **cancels** it - the Aether and cooldown are still spent. Enemies follow the
same rule: watch for the red ring + "!" and step out of reach before it fills.

## Aether
Abilities cost **Aether**, the greyish-gold bar under your HP (100 max, starts full, +1 per second).
Basic attack 2 - Skill 1 20 - Skill 2 20 - Dodge 3. Each ability slot shows its cost.

## Stages
Each element fights in its own Survival stage: **Earth** - Sunbaked Canyon, **Wind** - Cloudtop
Sanctuary, **Water** - Tidepool Shore, **Fire** - Molten Caldera.

## Audio
Placeholder 8-bit music: a main menu theme, a faster pause theme, and a faint cave ambience in
the stages. Menus have elemental sounds: up = wind, down = water, select = earth, back = fire.
Volumes: Options > Audio ("Main Menu / Pause" for menu music and sounds, "Ambient" for the stage).

## Pause menu
Press **Esc** (or your Back / Pause key) in game: **Resume Game**, **Options**, **Return to Main Menu**
(with confirmation). The game freezes while paused.

## Controls (defaults - rebind them in Options > Controls)
| Action | Keys |
|---|---|
| Move | WASD / arrow keys |
| Aim | Mouse |
| Basic attack (hold) | Left mouse / J |
| Skill 1 | Right mouse / Q / K |
| Skill 2 | E / L |
| Dodge | Space / Shift |
| Restart run | R |
| Pause menu (in game) / back (menus) | Esc |

## The four elements
| | Earth | Wind | Water | Fire |
|---|---|---|---|---|
| Role | Bruiser / crowd control | Skirmisher / projectile control | Balanced / support | Glass cannon / AoE |
| HP / Speed | 180 / slow | 95 / fastest | 130 / medium | 75 / medium |
| Attack | Boulder Smash (melee cone, knockback) | Wind Blades (rapid stream) | Water Lash (piercing, slows) | Fireball (explodes) |
| Skill 1 | Fissure (line of stunning spikes) | Gale Burst (reflect enemy shots, supercharge ally shots) | Tidal Surge (damaging dash, leaves healing pool) | Flame Nova (fire ring around you) |
| Skill 2 | Stone Wall (terrain that blocks enemies + shots) | Tailwind (friendly shots home in, ally fires 2x) | Healing Spring (heal + shield team, slow enemies) | Meteor (huge delayed AoE + burning ground) |
| Passive | 30% damage reduction, no knockback | Fastest dodge | Regen while moving | Hits burn; takes 20% extra damage |

## Automated test (for CI or AI agents)
```
godot --headless --path . -- --autotest
```
Each element plays itself for ~14 s and prints a one-line report (wave, kills, HP, ability use).
Add `--shots` (with a real display/renderer) to save screenshots to `user://shots/`.

See **GAME_DESIGN.md** for the full design + architecture handoff.
