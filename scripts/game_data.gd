extends RefCounted
## Static game data for the prototype: monsters, floors, gear and adventurers.
## Numbers here are first-pass tuning values; change them freely.

const ZONE_NAME := "Goblin Warrens"
const LAST_FLOOR := 10
const MONSTERS_PER_FLOOR := 10
const GUARDIAN_FLOOR := 10
const GUARDIAN_TIME := 30.0

## Floor scaling (design doc: monster health grows about 15% per floor).
const HP_BASE := 20.0
const HP_GROWTH := 1.15
const GOLD_BASE := 1.5
const GOLD_GROWTH := 1.12
const XP_BASE := 1.0
const XP_GROWTH := 1.12

## Party level (design doc: +4% damage per level, capped by Boss Level, 30 at the start).
const PARTY_LEVEL_CAP := 30
const DAMAGE_PER_LEVEL := 0.04
const XP_TO_LEVEL_BASE := 8.0
const XP_TO_LEVEL_GROWTH := 1.28

## Taps deal weapon damage plus 10% of party DPS.
const TAP_DPS_SHARE := 0.10
const CRIT_MULT := 2.0

## Arcane Furnace: 10 essence -> 1 crystal (instant in the prototype).
const ESSENCE_PER_CRYSTAL := 10

## Offline: adventurers keep fighting (and climbing) while the game is closed.
## Capped at 12 hours, or 24 hours with premium.
const OFFLINE_CAP_HOURS := 12.0
const OFFLINE_CAP_HOURS_PREMIUM := 24.0

## Monster types. hp/gold are multipliers on the floor's base value.
const MONSTERS := {
	"cave_rat": {
		"name": "Cave Rat", "hp": 1.0, "gold": 1.0, "essence": 1, "scale": 0.85,
		"sprite": "rat", "palette": {"R": Color("7a6a5e"), "p": Color("d98c9a")},
		"weapon": "",
	},
	"goblin_scavenger": {
		"name": "Goblin Scavenger", "hp": 1.3, "gold": 1.2, "essence": 1, "scale": 0.9,
		"sprite": "goblin", "palette": {"c": Color("8a6a44"), "b": Color("5e4630")},
		"weapon": "dagger",
	},
	"goblin_spearman": {
		"name": "Goblin Spearman", "hp": 1.7, "gold": 1.4, "essence": 1, "scale": 1.0,
		"sprite": "goblin", "palette": {"c": Color("6c7a8c"), "b": Color("3f4856")},
		"weapon": "spear",
	},
	"goblin_archer": {
		"name": "Goblin Archer", "hp": 1.6, "gold": 1.5, "essence": 2, "scale": 1.0,
		"sprite": "goblin", "palette": {"c": Color("4f7a3a"), "b": Color("2f4a22")},
		"weapon": "bow",
	},
	"goblin_brute": {
		"name": "Goblin Brute", "hp": 2.6, "gold": 2.0, "essence": 2, "scale": 1.2,
		"sprite": "goblin", "palette": {"G": Color("4f8a3e"), "g": Color("3a6a2e"), "c": Color("7a4a2a"), "b": Color("4a2a18")},
		"weapon": "club",
	},
	"goblin_shaman": {
		"name": "Goblin Shaman", "hp": 2.2, "gold": 2.2, "essence": 3, "scale": 1.0,
		"sprite": "goblin", "palette": {"c": Color("6a3f8a"), "b": Color("40245a")},
		"weapon": "staff",
	},
	"goblin_elite": {
		"name": "Goblin Elite", "hp": 10.0 * 2.6, "gold": 25.0, "essence": 20, "scale": 1.45,
		"sprite": "goblin", "palette": {"G": Color("3f7a34"), "g": Color("2e5a26"), "c": Color("9a2a2a"), "b": Color("c8c8d0"), "y": Color("ff5a3a")},
		"weapon": "axe",
	},
}

## Monster mix per floor, from the design doc (odd floor 80/20, even floor 50/50).
const FLOOR_MIX := {
	1: [["cave_rat", 0.8], ["goblin_scavenger", 0.2]],
	2: [["cave_rat", 0.5], ["goblin_scavenger", 0.5]],
	3: [["goblin_scavenger", 0.8], ["goblin_spearman", 0.2]],
	4: [["goblin_scavenger", 0.5], ["goblin_spearman", 0.5]],
	5: [["goblin_spearman", 0.8], ["goblin_archer", 0.2]],
	6: [["goblin_spearman", 0.5], ["goblin_archer", 0.5]],
	7: [["goblin_archer", 0.8], ["goblin_brute", 0.2]],
	8: [["goblin_archer", 0.5], ["goblin_brute", 0.5]],
	9: [["goblin_brute", 0.8], ["goblin_shaman", 0.2]],
	10: [["goblin_brute", 0.5], ["goblin_shaman", 0.5]],
}
const GUARDIAN_ID := "goblin_elite"

## Gear: four slots. Each level costs gold; higher levels also cost green crystals.
## Tier name changes every 5 levels.
const GEAR := {
	"weapon": {
		"label": "Sword", "effect": "Tap damage",
		"tiers": ["Wooden", "Iron", "Steel", "Mithril", "Dragonbone"],
		"gold_base": 10.0, "gold_growth": 1.5, "crystal_from": 4, "max": 25,
	},
	"ring": {
		"label": "Ring", "effect": "Crit chance",
		"tiers": ["Copper", "Silver", "Gold", "Mithril", "Dragonbone"],
		"gold_base": 30.0, "gold_growth": 1.6, "crystal_from": 2, "max": 20,
	},
	"amulet": {
		"label": "Amulet", "effect": "Party damage",
		"tiers": ["Bone", "Copper", "Silver", "Gold", "Starlit"],
		"gold_base": 60.0, "gold_growth": 1.55, "crystal_from": 2, "max": 25,
	},
	"banner": {
		"label": "Banner", "effect": "Gold found",
		"tiers": ["Tattered", "Linen", "Silk", "Royal", "Legendary"],
		"gold_base": 40.0, "gold_growth": 1.5, "crystal_from": 3, "max": 25,
	},
}
const GEAR_ORDER := ["weapon", "ring", "amulet", "banner"]

## Adventurers are hired in a fixed order and leveled with gold. They auto-attack.
const ADVENTURERS := {
	"squire": {"name": "Squire", "hire": 100.0, "dps": 3.0, "level_growth": 1.22, "color": Color("c8a14a")},
	"archer": {"name": "Archer", "hire": 1000.0, "dps": 15.0, "level_growth": 1.22, "color": Color("5aa0d8")},
}
const ADVENTURER_ORDER := ["squire", "archer"]

## Pixel sprites (16x16). Letters map to colours via the default palette plus
## each monster's palette overrides. '.' is transparent.
const SPRITES := {
	"rat": [
		"................",
		"................",
		"................",
		"................",
		"................",
		"................",
		"..........kk.kk.",
		".........kpRkpk.",
		"....kkkkkRRRRRk.",
		"...kRRRRRRRRyRRk",
		"..kRRRRRRRRRRRRp",
		".kRRRRRRRRRRRRk.",
		"pkRRRRRRRRRRRk..",
		"p.kkRkkkkRkkk...",
		".p..k....k......",
		"..pp............",
	],
	"goblin": [
		"................",
		".....kkkkkk.....",
		"....kGGGGGGk....",
		"kk.kGGGGGGGGk.kk",
		"kGkGGyyGGyyGGkGk",
		".kGGGkkGGkkGGGk.",
		"..kkGGGGGGGGkk..",
		"....kGgkkgGk....",
		"...kkGGGGGGkk...",
		"..kGkccccccckGk.",
		"..kGkcbccbcckGk.",
		"...kkccccccckk..",
		"....kcbccccbk...",
		"....kGk..kGk....",
		"....kGk..kGk....",
		"...kkkk..kkkk...",
	],
}
const BASE_PALETTE := {
	"k": Color("1a1020"),
	"G": Color("6fb04e"),
	"g": Color("4f8a3a"),
	"y": Color("ffe14d"),
	"c": Color("8a6a44"),
	"b": Color("5e4630"),
	"R": Color("7a6a5e"),
	"p": Color("d98c9a"),
}


static func floor_hp(floor_num: int) -> float:
	return HP_BASE * pow(HP_GROWTH, floor_num - 1)


static func floor_gold(floor_num: int) -> float:
	return GOLD_BASE * pow(GOLD_GROWTH, floor_num - 1)


static func floor_xp(floor_num: int) -> float:
	return XP_BASE * pow(XP_GROWTH, floor_num - 1)


static func xp_to_next(level: int) -> float:
	return floor(XP_TO_LEVEL_BASE * pow(XP_TO_LEVEL_GROWTH, level - 1))


static func pick_monster(floor_num: int, rng: RandomNumberGenerator) -> String:
	var mix: Array = FLOOR_MIX.get(clampi(floor_num, 1, LAST_FLOOR))
	var roll := rng.randf()
	var acc := 0.0
	for entry in mix:
		acc += entry[1]
		if roll <= acc:
			return entry[0]
	return mix[-1][0]


static func weapon_damage(level: int) -> float:
	return 2.0 * pow(1.3, level)


static func crit_chance(level: int) -> float:
	return minf(0.05 + 0.02 * level, 0.5)


static func amulet_mult(level: int) -> float:
	return 1.0 + 0.15 * level


static func banner_mult(level: int) -> float:
	return 1.0 + 0.10 * level


static func gear_gold_cost(slot: String, level: int) -> float:
	var g: Dictionary = GEAR[slot]
	return ceil(g.gold_base * pow(g.gold_growth, level))


static func gear_crystal_cost(slot: String, level: int) -> int:
	var g: Dictionary = GEAR[slot]
	if level < g.crystal_from:
		return 0
	return 1 + (level - g.crystal_from) * 2


static func gear_name(slot: String, level: int) -> String:
	var g: Dictionary = GEAR[slot]
	var tiers: Array = g.tiers
	var tier := mini(level / 5, tiers.size() - 1)
	var plus := level - tier * 5
	var n := "%s %s" % [tiers[tier], g.label]
	if plus > 0:
		n += " +%d" % plus
	return n


static func gear_effect_text(slot: String, level: int) -> String:
	match slot:
		"weapon":
			return "%s tap dmg" % fmt(weapon_damage(level))
		"ring":
			return "%d%% crit" % roundi(crit_chance(level) * 100.0)
		"amulet":
			return "+%d%% party dmg" % roundi((amulet_mult(level) - 1.0) * 100.0)
		"banner":
			return "+%d%% gold" % roundi((banner_mult(level) - 1.0) * 100.0)
	return ""


static func adventurer_dps(id: String, level: int) -> float:
	if level <= 0:
		return 0.0
	var a: Dictionary = ADVENTURERS[id]
	# Each level adds the base DPS again, with a x2 bonus every 10 levels.
	return a.dps * level * pow(2.0, level / 10)


static func adventurer_cost(id: String, level: int) -> float:
	var a: Dictionary = ADVENTURERS[id]
	if level <= 0:
		return a.hire
	return ceil(a.hire * 0.6 * pow(a.level_growth, level))


static func fmt(n: float) -> String:
	var a := absf(n)
	if a < 1000.0:
		if a < 10.0 and absf(n - roundf(n)) > 0.05:
			return "%.1f" % n
		return str(int(roundf(n)))
	var units := ["K", "M", "B", "T", "Qa", "Qi"]
	var i := -1
	while a >= 1000.0 and i < units.size() - 1:
		a /= 1000.0
		n /= 1000.0
		i += 1
	if a >= 100.0:
		return "%d%s" % [int(n), units[i]]
	if a >= 10.0:
		return "%.1f%s" % [n, units[i]]
	return "%.2f%s" % [n, units[i]]
