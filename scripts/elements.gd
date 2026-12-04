extends RefCounted
## ELEMENT DATA - single source of truth for every tunable number per element.
## Gameplay code in player.gd reads from here, so balancing = editing this file.
##
## Each element has: identity (name/colors/role), base stats, a passive, and
## four ability slots: attack (LMB / J), skill_1 (RMB / Q), skill_2 (E), dodge (Space).
## The *logic* for each ability lives in player.gd as a function named
## _<element>_<slot>, e.g. _fire_skill_2().

const ORDER := ["earth", "fire", "water", "wind"]

## BASIC ATTACK RANGES - every class's left-click reach is BASE_RANGE x its "range_mult".
## Earth is the standard (x1.0). Change BASE_RANGE to scale every class at once.
const BASE_RANGE := 85.0
## Air's launch speed; the other projectile speeds are defined relative to it.
const AIR_SPEED := 900.0

static func attack_range(id: String) -> float:
	return BASE_RANGE * DATA[id]["attack"]["range_mult"]


## CASTING - CORE MECHANIC: you can't move and cast at the same time.
##  * Every ability has a wind-up ("cast", seconds) before it takes effect. You must be standing
##    still to START one (otherwise "Stand still to cast" and nothing is spent).
##  * Pressing any movement key while an ability is winding up, while dodging/dashing, or while
##    channeling CANCELS it - the Aether is still spent and the ability still goes on cooldown.
##  * Being stunned also interrupts casts and channels.
##  * Abilities with "channel" (Healing Spring) keep working only while you stay still.
##  * Enemies and the ally follow the same rule: they stop and telegraph before attacking.
## Set block_start_while_moving = false for the strict version (pressing an ability while moving
## starts it and immediately cancels it, spending the Aether).
const CASTING := {"block_start_while_moving": true}

static func cast_time(id: String, slot: String) -> float:
	return DATA[id][slot].get("cast", 0.0)


## AETHER - the energy every hero spends on abilities (see the project lore: Aether is the
## "fifth element", the medium through which each element's power is channelled).
## Same for all classes for now. To give one class different numbers later, add e.g.
##   "aether": {"max": 120.0, "regen": 1.5, "costs": {"skill_1": 15.0}}
## to its DATA entry - anything it doesn't override falls back to these defaults.
const AETHER := {
	"max": 100.0, # pool size (heroes start full)
	"regen": 1.0, # per second
	"costs": {"attack": 2.0, "skill_1": 20.0, "skill_2": 20.0, "dodge": 3.0},
}

static func aether_max(id: String) -> float:
	return DATA[id].get("aether", {}).get("max", AETHER["max"])

static func aether_regen(id: String) -> float:
	return DATA[id].get("aether", {}).get("regen", AETHER["regen"])

static func aether_cost(id: String, slot: String) -> float:
	return DATA[id].get("aether", {}).get("costs", {}).get(slot, AETHER["costs"][slot])

const DATA := {
	"earth": {
		"name": "Earth",
		"character": "The Steadfast Monk",
		"sprite": "res://assets/sprites/earth.png",
		"portrait": "res://assets/portraits/earth.png",
		"bio": "A steadfast monk who finds peace in any battle.",
		"color": Color(0.55, 0.40, 0.22),
		"accent": Color(0.85, 0.70, 0.40),
		"role": "Bruiser / Crowd Control",
		"tagline": "Slow but immovable. Hits hard and reshapes the battlefield.",
		"max_hp": 180.0,
		"move_speed": 150.0,
		"defense": 0.30, # 30% damage reduction
		"passive": "Stalwart - takes 30% less damage and cannot be knocked back.",
		"attack": {"cast": 0.30, "name": "Boulder Smash", "desc": "Heavy melee cone that knocks enemies back.",
			"cooldown": 0.75, "damage": 34.0, "range_mult": 1.0, "half_angle_deg": 65.0, "knockback": 280.0},
		"skill_1": {"cast": 0.45, "name": "Fissure", "desc": "A line of erupting spikes that stuns everything it touches.",
			"cooldown": 5.0, "damage": 22.0, "segments": 7, "spacing": 45.0, "radius": 34.0, "stun": 1.6},
		"skill_2": {"cast": 0.50, "name": "Stone Wall", "desc": "Raise a wall of rock that blocks enemies and their projectiles.",
			"cooldown": 8.0, "rocks": 7, "rock_radius": 15.0, "duration": 7.0, "damage": 12.0},
		"dodge": {"cast": 0.0, "name": "Rock Roll", "desc": "Short, sturdy roll.", "cooldown": 1.2, "distance": 100.0, "duration": 0.25},
	},
	"wind": {
		"name": "Wind",
		"character": "The Serene Windwalker",
		"sprite": "res://assets/sprites/wind.png",
		"portrait": "res://assets/portraits/wind.png",
		"bio": "A serene soul who drifts through life like a cloud.",
		"color": Color(0.56, 0.44, 0.84),
		"accent": Color(0.86, 0.80, 1.0),
		"role": "Skirmisher / Projectile Control",
		"tagline": "Swift and relentless. Bends every projectile on the field to your will.",
		"max_hp": 95.0,
		"move_speed": 265.0,
		"defense": 0.0,
		"passive": "Slipstream - fastest movement and the shortest dodge cooldown.",
		"attack": {"cast": 0.10, "name": "Wind Blades", "desc": "Hold to fire a rapid stream of light blades.",
			"cooldown": 0.11, "damage": 7.0, "range_mult": 2.0, "spread": 0.07,
			# launches at full AIR_SPEED (fastest in the game) and slows to 40% by the end of its range
			"speed_start_mult": 1.0, "speed_end_mult": 0.4},
		"skill_1": {"cast": 0.20, "name": "Gale Burst", "desc": "Shockwave that REFLECTS enemy projectiles and SUPERCHARGES ally projectiles.",
			"cooldown": 4.0, "radius": 170.0, "damage": 8.0, "knockback": 380.0, "reflect_mult": 1.6, "boost_mult": 1.6},
		"skill_2": {"cast": 0.35, "name": "Tailwind", "desc": "For 6s, all friendly projectiles home in, ally fires 2x faster, you move 30% faster.",
			"cooldown": 11.0, "duration": 6.0},
		"dodge": {"cast": 0.0, "name": "Zephyr Dash", "desc": "Long, very fast dash.", "cooldown": 0.6, "distance": 200.0, "duration": 0.16},
	},
	"water": {
		"name": "Water",
		"character": "The Adventurous Tidecaller",
		"sprite": "res://assets/sprites/water.png",
		"portrait": "res://assets/portraits/water.png",
		"bio": "An adventurous soul who dreams of the open seas.",
		"color": Color(0.25, 0.55, 0.95),
		"accent": Color(0.6, 0.85, 1.0),
		"role": "Balanced / Support",
		"tagline": "Fluid and adaptable. Balanced damage with healing and shields for the team.",
		"max_hp": 130.0,
		"move_speed": 205.0,
		"defense": 0.1,
		"passive": "Flow - regenerate 3 HP/s while moving.",
		"passive_regen": 3.0,
		"attack": {"cast": 0.18, "name": "Water Lash", "desc": "Piercing water bolt that slows.",
			"cooldown": 0.35, "damage": 14.0, "range_mult": 2.5, "slow": 0.35, "slow_time": 1.2,
			# starts at 0.8x Air's speed and accelerates to 1.1x Air's speed at the end of its range
			"speed_start_mult": 0.8, "speed_end_mult": 1.1},
		"skill_1": {"cast": 0.25, "name": "Tidal Surge", "desc": "Surge forward, crashing through enemies; leaves a healing pool.",
			"cooldown": 5.0, "distance": 240.0, "duration": 0.22, "damage": 26.0, "knockback": 220.0,
			"pool_radius": 70.0, "pool_heal": 10.0, "pool_time": 4.0},
		"skill_2": {"cast": 0.40, "channel": 3.5, "name": "Healing Spring", "desc": "Channel a spring that heals allies, shields and slows enemies while you stand still.",
			"cooldown": 10.0, "radius": 130.0, "heal": 22.0, "duration": 3.5, "shield": 30.0, "slow": 0.35},
		"dodge": {"cast": 0.0, "name": "Flowing Step", "desc": "Smooth, medium slide.", "cooldown": 0.9, "distance": 135.0, "duration": 0.2},
	},
	"fire": {
		"name": "Fire",
		"character": "The Battle-Hungry Pyromancer",
		"sprite": "res://assets/sprites/fire.png",
		"portrait": "res://assets/portraits/fire.png",
		"bio": "A battle-hungry fighter who craves strong opponents.",
		"color": Color(0.95, 0.35, 0.15),
		"accent": Color(1.0, 0.75, 0.3),
		"role": "Glass Cannon / AoE",
		"tagline": "Devastating area damage. Fragile - one mistake can be your last.",
		"max_hp": 75.0,
		"move_speed": 210.0,
		"defense": -0.2, # takes 20% MORE damage
		"passive": "Kindling - fireballs scorch (+10% over 0.75s, stacks); skills burn. Takes 20% more damage.",
		"attack": {"cast": 0.22, "name": "Fireball", "desc": "Fireball that explodes in an area on impact.",
			"cooldown": 0.45, "damage": 18.0, "range_mult": 1.5, "explode_radius": 55.0,
			# slowest projectile (constant 1/3 of Air's speed); every hit adds a stacking DoT
			# worth +10% of the hit's damage over 0.75 s
			"speed_start_mult": 0.33, "speed_end_mult": 0.33, "dot_frac": 0.10, "dot_time": 0.75},
		"skill_1": {"cast": 0.40, "name": "Flame Nova", "desc": "Erupt in a ring of fire around yourself.",
			"cooldown": 5.0, "radius": 150.0, "damage": 42.0, "knockback": 200.0, "burn_dps": 6.0, "burn_time": 3.0},
		"skill_2": {"cast": 0.55, "name": "Meteor", "desc": "Call down a meteor at the cursor. Huge damage, leaves burning ground.",
			"cooldown": 9.0, "range": 420.0, "delay": 0.9, "radius": 120.0, "damage": 85.0, "stun": 0.4,
			"ground_radius": 90.0, "ground_dps": 18.0, "ground_time": 3.5},
		"dodge": {"cast": 0.12, "name": "Blink", "desc": "Instant teleport; leaves a burst of flame behind.",
			"cooldown": 1.4, "distance": 160.0, "damage": 10.0},
	},
}
