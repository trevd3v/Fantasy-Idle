extends SceneTree
## Headless balance + smoke test. Run from the project folder:
##   godot --headless -s res://tests/balance_sim.gd
## Simulates an active player (3 taps/s, greedy buying) and prints milestones,
## then checks offline progress and the admin time skip.

const Data := preload("res://scripts/game_data.gd")

func _initialize() -> void:
	var gs: Node = root.get_node_or_null("GameState")
	if gs == null:
		gs = load("res://scripts/game_state.gd").new()
		root.add_child(gs)
	gs.set_process(false)
	gs.reset_save()
	var t := 0.0
	var dt := 0.1
	var tap_acc := 0.0
	var marks := {}
	var log_mark := func(key: String, text: String, now: float) -> void:
		if not marks.has(key):
			marks[key] = now
			print("%6.1f min  %s" % [now / 60.0, text])
	while t < 3600.0 * 2:
		t += dt
		tap_acc += dt * 3.0
		while tap_acc >= 1.0:
			tap_acc -= 1.0
			gs.tap()
		gs._process(dt)
		# Greedy shopper: refine, then buy the cheapest affordable thing.
		gs.refine_all()
		var best := ""
		var best_cost := INF
		for slot in Data.GEAR_ORDER:
			if not gs.gear_maxed(slot):
				var c := Data.gear_gold_cost(slot, gs.gear[slot])
				if c < best_cost and gs.crystals >= Data.gear_crystal_cost(slot, gs.gear[slot]):
					best = "g:" + slot
					best_cost = c
		# Prefer an adventurer when it costs at most 3x the cheapest gear (save up for it).
		for id in Data.ADVENTURER_ORDER:
			var c := Data.adventurer_cost(id, gs.adventurers[id])
			if gs.adventurer_unlocked(id) and c <= best_cost * 3.0:
				best = "a:" + id
				best_cost = c
				break
		if best_cost > gs.gold:
			best = ""
		if best.begins_with("g:"):
			gs.buy_gear(best.substr(2))
		elif best.begins_with("a:"):
			gs.buy_adventurer(best.substr(2))
		for id in Data.ADVENTURER_ORDER:
			if gs.adventurers[id] > 0:
				log_mark.call("hire_" + id, "hired " + id, t)
		for f in range(2, 11):
			if gs.highest_floor >= f:
				log_mark.call("floor_%d" % f, "reached floor %d (party lv %d, tap %s, dps %s)" % [f, gs.party_level, Data.fmt(gs.tap_damage()), Data.fmt(gs.party_dps())], t)
		if not gs.zone_cleared and gs.floor_num == 9 and not gs.auto_advance:
			log_mark.call("fail", "first guardian fail", t)
			if gs.party_dps() * 30.0 + gs.tap_damage() * 90.0 > Data.floor_hp(10) * Data.MONSTERS["goblin_elite"].hp * 1.1:
				gs.challenge_guardian()
		if gs.zone_cleared:
			log_mark.call("clear", "Goblin Elite defeated", t)
			break
	print("end: floor %d, lv %d, gold %s, gear %s, adv %s" % [gs.floor_num, gs.party_level, Data.fmt(gs.gold), gs.gear, gs.adventurers])

	# Offline checks from a fresh early state with a squire.
	gs.reset_save()
	gs.gold = 1000.0
	gs.buy_adventurer("squire")
	var r: Dictionary = gs.simulate_offline(30 * 3600.0)
	assert(is_equal_approx(r.used, 12 * 3600.0), "offline should cap at 12h")
	print("offline 30h (cap 12h): kills %d gold %s floor %d->%d lv +%d" % [r.kills, Data.fmt(r.gold), r.start_floor, r.end_floor, r.levels])
	gs.set_premium(true)
	r = gs.simulate_offline(30 * 3600.0)
	assert(is_equal_approx(r.used, 24 * 3600.0), "premium offline should cap at 24h")
	print("premium 30h (cap 24h): kills %d gold %s floor %d->%d" % [r.kills, Data.fmt(r.gold), r.start_floor, r.end_floor])
	gs.set_premium(false)
	var s: Dictionary = gs.admin_skip(3.0, 2)
	print("admin skip 3 days, 2 check-ins/day: sessions %d, counted %.1fh, kills %d, floor %d" % [s.sessions, s.used / 3600.0, s.kills, gs.floor_num])
	assert(gs.floor_num <= 10)
	gs.reset_save()
	print("OK")
	quit()
