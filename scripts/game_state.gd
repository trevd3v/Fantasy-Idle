extends Node
## Autoload "GameState": owns the run's numbers, combat on the current floor,
## purchases, and saving. The UI listens to the signals below.

const Data := preload("res://scripts/game_data.gd")
const SAVE_PATH := "user://save.json"
const SAVE_VERSION := 1
const RESPAWN_DELAY := 0.25

signal changed
signal monster_spawned(monster_id: String, max_hp: float, is_guardian: bool)
signal monster_hit(amount: float, crit: bool, from_tap: bool)
signal monster_killed(monster_id: String, gold: float, essence: int, xp: float)
signal leveled_up(level: int)
signal floor_changed(floor_num: int)
signal guardian_failed
signal guardian_defeated
signal offline_earned(summary: Dictionary)

# Saved state
var gold := 0.0
var essence := 0
var crystals := 0
var souls := 0
var xp := 0.0
var party_level := 1
var floor_num := 1
var highest_floor := 1
var kills_on_floor := 0
var zone_cleared := false
var auto_advance := true
var gear := {"weapon": 0, "ring": 0, "amulet": 0, "banner": 0}
var adventurers := {"squire": 0, "archer": 0}
var total_kills := 0
var premium := false
## Quick buttons on the bottom bar (panel ids), customisable by the player.
var pins: Array = ["gear", "adventurers", "furnace"]
const MAX_PINS := 4

# Runtime combat state
var monster_id := ""
var monster_hp := 0.0
var monster_max_hp := 0.0
var is_guardian := false
var guardian_time_left := 0.0
var respawn_timer := 0.0
var rng := RandomNumberGenerator.new()
var _save_timer := 0.0


func _ready() -> void:
	rng.randomize()
	load_game()
	_spawn_monster()


func _process(delta: float) -> void:
	if respawn_timer > 0.0:
		respawn_timer -= delta
		if respawn_timer <= 0.0:
			_spawn_monster()
	elif monster_hp > 0.0:
		var dps := party_dps()
		if dps > 0.0:
			_damage(dps * delta, false, false)
		if is_guardian and monster_hp > 0.0:
			guardian_time_left -= delta
			if guardian_time_left <= 0.0:
				_fail_guardian()

	_save_timer += delta
	if _save_timer >= 10.0:
		_save_timer = 0.0
		save_game()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_APPLICATION_PAUSED:
		save_game()


# ---------------------------------------------------------------- stats

func damage_mult() -> float:
	return 1.0 + Data.DAMAGE_PER_LEVEL * (party_level - 1)


func party_dps() -> float:
	var base := 0.0
	for id in Data.ADVENTURER_ORDER:
		base += Data.adventurer_dps(id, adventurers[id])
	return base * damage_mult() * Data.amulet_mult(gear.amulet)


func tap_damage() -> float:
	return Data.weapon_damage(gear.weapon) * damage_mult() + party_dps() * Data.TAP_DPS_SHARE


func crit_chance() -> float:
	return Data.crit_chance(gear.ring)


func gold_mult() -> float:
	return Data.banner_mult(gear.banner)


func xp_needed() -> float:
	return Data.xp_to_next(party_level)


func at_level_cap() -> bool:
	return party_level >= Data.PARTY_LEVEL_CAP


# ---------------------------------------------------------------- combat

func tap() -> void:
	if monster_hp <= 0.0 or respawn_timer > 0.0:
		return
	var dmg := tap_damage()
	var crit := rng.randf() < crit_chance()
	if crit:
		dmg *= Data.CRIT_MULT
	_damage(dmg, crit, true)


func _damage(amount: float, crit: bool, from_tap: bool) -> void:
	monster_hp = maxf(monster_hp - amount, 0.0)
	monster_hit.emit(amount, crit, from_tap)
	if monster_hp <= 0.0:
		_kill()


func _spawn_monster() -> void:
	respawn_timer = 0.0
	var guardian_up := floor_num == Data.GUARDIAN_FLOOR and not zone_cleared \
		and kills_on_floor == Data.MONSTERS_PER_FLOOR - 1
	is_guardian = guardian_up
	if guardian_up:
		monster_id = Data.GUARDIAN_ID
		guardian_time_left = Data.GUARDIAN_TIME
	else:
		monster_id = Data.pick_monster(floor_num, rng)
	monster_max_hp = Data.floor_hp(floor_num) * Data.MONSTERS[monster_id].hp
	monster_hp = monster_max_hp
	monster_spawned.emit(monster_id, monster_max_hp, is_guardian)


func _kill() -> void:
	var m: Dictionary = Data.MONSTERS[monster_id]
	var g: float = Data.floor_gold(floor_num) * m.gold * gold_mult()
	var e: int = m.essence
	var x := Data.floor_xp(floor_num) * (10.0 if is_guardian else 1.0)
	gold += g
	essence += e
	total_kills += 1
	_add_xp(x)
	monster_killed.emit(monster_id, g, e, x)

	if is_guardian:
		is_guardian = false
		souls += 1
		zone_cleared = true
		guardian_defeated.emit()

	kills_on_floor += 1
	if kills_on_floor >= Data.MONSTERS_PER_FLOOR:
		kills_on_floor = 0
		if floor_num == highest_floor and floor_num < Data.LAST_FLOOR:
			highest_floor += 1
		if auto_advance and floor_num < highest_floor:
			floor_num += 1
			floor_changed.emit(floor_num)
	changed.emit()
	respawn_timer = RESPAWN_DELAY


func _add_xp(amount: float) -> void:
	if at_level_cap():
		return
	xp += amount
	while xp >= xp_needed() and not at_level_cap():
		xp -= xp_needed()
		party_level += 1
		leveled_up.emit(party_level)
	if at_level_cap():
		xp = 0.0


func _fail_guardian() -> void:
	# Drop back to farm the floor below, as in the design doc.
	is_guardian = false
	auto_advance = false
	floor_num = Data.GUARDIAN_FLOOR - 1
	kills_on_floor = 0
	guardian_failed.emit()
	floor_changed.emit(floor_num)
	changed.emit()
	_spawn_monster()


func can_challenge_guardian() -> bool:
	return not zone_cleared and highest_floor >= Data.GUARDIAN_FLOOR and not is_guardian


func challenge_guardian() -> void:
	if not can_challenge_guardian():
		return
	floor_num = Data.GUARDIAN_FLOOR
	kills_on_floor = Data.MONSTERS_PER_FLOOR - 1
	auto_advance = true
	floor_changed.emit(floor_num)
	changed.emit()
	_spawn_monster()


func change_floor(delta_floor: int) -> void:
	var target := clampi(floor_num + delta_floor, 1, highest_floor)
	if target == floor_num:
		return
	floor_num = target
	kills_on_floor = 0
	is_guardian = false
	floor_changed.emit(floor_num)
	changed.emit()
	_spawn_monster()


func set_auto_advance(on: bool) -> void:
	auto_advance = on
	changed.emit()


# ---------------------------------------------------------------- shop

func can_afford(gold_cost: float, crystal_cost: int = 0) -> bool:
	return gold >= gold_cost and crystals >= crystal_cost


func gear_maxed(slot: String) -> bool:
	return gear[slot] >= Data.GEAR[slot].max


func buy_gear(slot: String) -> bool:
	if gear_maxed(slot):
		return false
	var lvl: int = gear[slot]
	var gc := Data.gear_gold_cost(slot, lvl)
	var cc := Data.gear_crystal_cost(slot, lvl)
	if not can_afford(gc, cc):
		return false
	gold -= gc
	crystals -= cc
	gear[slot] = lvl + 1
	changed.emit()
	return true


func adventurer_unlocked(id: String) -> bool:
	# Fixed hiring order: each adventurer needs the previous one hired.
	var idx := Data.ADVENTURER_ORDER.find(id)
	return idx <= 0 or adventurers[Data.ADVENTURER_ORDER[idx - 1]] > 0


func buy_adventurer(id: String) -> bool:
	if not adventurer_unlocked(id):
		return false
	var cost := Data.adventurer_cost(id, adventurers[id])
	if not can_afford(cost):
		return false
	gold -= cost
	adventurers[id] += 1
	changed.emit()
	return true


func refine_all() -> int:
	var made := essence / Data.ESSENCE_PER_CRYSTAL
	if made <= 0:
		return 0
	essence -= made * Data.ESSENCE_PER_CRYSTAL
	crystals += made
	changed.emit()
	return made


# ---------------------------------------------------------------- save / load

func save_game() -> void:
	var d := {
		"version": SAVE_VERSION,
		"time": Time.get_unix_time_from_system(),
		"gold": gold, "essence": essence, "crystals": crystals, "souls": souls,
		"xp": xp, "party_level": party_level,
		"floor_num": floor_num, "highest_floor": highest_floor,
		"kills_on_floor": kills_on_floor, "zone_cleared": zone_cleared,
		"auto_advance": auto_advance, "gear": gear, "adventurers": adventurers,
		"total_kills": total_kills, "premium": premium, "pins": pins,
	}
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(d))


func load_game() -> void:
	if not FileAccess.file_exists(SAVE_PATH):
		return
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(SAVE_PATH))
	if typeof(parsed) != TYPE_DICTIONARY:
		return
	var d: Dictionary = parsed
	gold = float(d.get("gold", 0.0))
	essence = int(d.get("essence", 0))
	crystals = int(d.get("crystals", 0))
	souls = int(d.get("souls", 0))
	xp = float(d.get("xp", 0.0))
	party_level = int(d.get("party_level", 1))
	highest_floor = clampi(int(d.get("highest_floor", 1)), 1, Data.LAST_FLOOR)
	floor_num = clampi(int(d.get("floor_num", 1)), 1, highest_floor)
	kills_on_floor = clampi(int(d.get("kills_on_floor", 0)), 0, Data.MONSTERS_PER_FLOOR - 1)
	zone_cleared = bool(d.get("zone_cleared", false))
	auto_advance = bool(d.get("auto_advance", true))
	total_kills = int(d.get("total_kills", 0))
	premium = bool(d.get("premium", false))
	var sp = d.get("pins", null)
	if typeof(sp) == TYPE_ARRAY:
		pins = sp.slice(0, MAX_PINS)
	var sg: Dictionary = d.get("gear", {})
	for k in gear.keys():
		gear[k] = int(sg.get(k, 0))
	var sa: Dictionary = d.get("adventurers", {})
	for k in adventurers.keys():
		adventurers[k] = int(sa.get(k, 0))
	_apply_offline(Time.get_unix_time_from_system() - float(d.get("time", 0.0)))


func offline_cap_seconds() -> float:
	return (Data.OFFLINE_CAP_HOURS_PREMIUM if premium else Data.OFFLINE_CAP_HOURS) * 3600.0


func _apply_offline(seconds: float) -> void:
	if seconds < 60.0:
		return
	var r := simulate_offline(seconds)
	if r.kills > 0:
		# Emit after the UI has connected.
		offline_earned.emit.call_deferred(r)


## Adventurers keep fighting while the game is closed: they farm the current
## floor and, with Climb on, go up floors. They never fight the zone guardian
## offline, so there is always something to do on return. Time is capped.
## Returns a summary dictionary.
func simulate_offline(seconds: float) -> Dictionary:
	var capped := minf(seconds, offline_cap_seconds())
	var r := {"seconds": seconds, "used": capped, "gold": 0.0, "essence": 0,
		"xp": 0.0, "kills": 0, "levels": 0, "start_floor": floor_num, "end_floor": floor_num}
	var remaining := capped
	var guard := 0
	while remaining > 0.0 and guard < 100000:
		guard += 1
		var dps := party_dps()
		if dps <= 0.0:
			break
		# Average monster on this floor.
		var avg_hp := 0.0
		var avg_gold := 0.0
		var avg_ess := 0.0
		for entry in Data.FLOOR_MIX[floor_num]:
			var m: Dictionary = Data.MONSTERS[entry[0]]
			avg_hp += Data.floor_hp(floor_num) * m.hp * entry[1]
			avg_gold += Data.floor_gold(floor_num) * m.gold * entry[1]
			avg_ess += m.essence * entry[1]
		var kill_time := avg_hp / dps + RESPAWN_DELAY
		var xp_each := Data.floor_xp(floor_num)
		# Kills until something changes: floor cleared, guardian reached, or level up.
		var n := Data.MONSTERS_PER_FLOOR - kills_on_floor
		var guardian_next := floor_num == Data.GUARDIAN_FLOOR and not zone_cleared
		if guardian_next:
			n = Data.MONSTERS_PER_FLOOR - 1 - kills_on_floor
			if n <= 0:
				# Guardian waits for the player: farm this floor's normal monsters.
				kills_on_floor = 0
				n = Data.MONSTERS_PER_FLOOR - 1
		if not at_level_cap():
			n = mini(n, maxi(1, ceili((xp_needed() - xp) / xp_each)))
		n = mini(n, int(remaining / kill_time))
		if n <= 0:
			break
		remaining -= n * kill_time
		var g := avg_gold * gold_mult() * n
		var e := roundi(avg_ess * n)
		gold += g
		essence += e
		total_kills += n
		r.gold += g
		r.essence += e
		r.kills += n
		r.xp += xp_each * n
		var before := party_level
		_add_xp(xp_each * n)
		r.levels += party_level - before
		kills_on_floor += n
		if kills_on_floor >= Data.MONSTERS_PER_FLOOR:
			kills_on_floor = 0
			if floor_num == highest_floor and floor_num < Data.LAST_FLOOR:
				highest_floor += 1
			if auto_advance and floor_num < highest_floor:
				floor_num += 1
	r.end_floor = floor_num
	if r.end_floor != r.start_floor:
		floor_changed.emit(floor_num)
	changed.emit()
	return r


## Admin: skip forward in time. With check_ins_per_day > 0 the player is
## assumed to open the game that many times a day, so each gap is capped
## separately (how real play would look). Otherwise one capped offline period.
func admin_skip(days: float, check_ins_per_day: int) -> Dictionary:
	var total := {"seconds": days * 86400.0, "used": 0.0, "gold": 0.0, "essence": 0,
		"xp": 0.0, "kills": 0, "levels": 0, "start_floor": floor_num, "end_floor": floor_num, "sessions": 0}
	var sessions := 1
	var gap := days * 86400.0
	if check_ins_per_day > 0:
		sessions = maxi(1, roundi(days * check_ins_per_day))
		gap = 86400.0 / check_ins_per_day
	for i in sessions:
		var r := simulate_offline(gap)
		for k in ["used", "gold", "essence", "xp", "kills", "levels"]:
			total[k] += r[k]
	total.sessions = sessions
	total.end_floor = floor_num
	_spawn_monster()
	save_game()
	return total


func admin_add(g: float, e: int, c: int) -> void:
	gold += g
	essence += e
	crystals += c
	changed.emit()


func toggle_pin(id: String) -> bool:
	if pins.has(id):
		pins.erase(id)
	elif pins.size() < MAX_PINS:
		pins.append(id)
	else:
		return false
	changed.emit()
	save_game()
	return true


func set_premium(on: bool) -> void:
	premium = on
	changed.emit()


func reset_save() -> void:
	if FileAccess.file_exists(SAVE_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE_PATH))
	gold = 0.0
	essence = 0
	crystals = 0
	souls = 0
	xp = 0.0
	party_level = 1
	floor_num = 1
	highest_floor = 1
	kills_on_floor = 0
	zone_cleared = false
	auto_advance = true
	total_kills = 0
	for k in gear.keys():
		gear[k] = 0
	for k in adventurers.keys():
		adventurers[k] = 0
	floor_changed.emit(floor_num)
	changed.emit()
	_spawn_monster()
