extends Control
## Main screen: builds the portrait UI in code and connects it to GameState.

const Data := preload("res://scripts/game_data.gd")
const MonsterView := preload("res://scripts/monster_view.gd")

const COL_BG := Color("1d1626")
const COL_PANEL := Color("2b2140")
const COL_PANEL_LIGHT := Color("3a2d55")
const COL_GOLD := Color("f2c14e")
const COL_ESSENCE := Color("7fd36a")
const COL_CRYSTAL := Color("5fe0c8")
const COL_SOUL := Color("c08cff")
const COL_TEXT := Color("ece6f5")
const COL_DIM := Color("a89cc0")
const COL_HP := Color("d84a4a")
const COL_XP := Color("5aa0d8")

var gs: Node

var gold_label: Label
var essence_label: Label
var crystal_label: Label
var soul_label: Label
var level_label: Label
var xp_bar: ProgressBar
var xp_label: Label
var floor_label: Label
var prev_btn: Button
var next_btn: Button
var auto_check: CheckButton
var kills_bar: ProgressBar
var kills_label: Label
var arena: Control
var monster_name: Label
var hp_bar: ProgressBar
var hp_label: Label
var timer_label: Label
var monster_view: Control
var party_box: HBoxContainer
var stats_label: Label
var challenge_btn: Button
var toast: Label
var tap_hint: Label

var gear_rows := {}
var adv_rows := {}
var refine_btn: Button
var furnace_label: Label
var premium_check: CheckButton

var _auto_accum := 0.0
var _auto_float_timer := 0.0
var _toast_tween: Tween
var _taps := 0


func _ready() -> void:
	gs = get_node("/root/GameState")
	set_anchors_preset(Control.PRESET_FULL_RECT)
	theme = _make_theme()
	_build_ui()

	gs.changed.connect(_refresh)
	gs.monster_spawned.connect(_on_monster_spawned)
	gs.monster_hit.connect(_on_monster_hit)
	gs.monster_killed.connect(_on_monster_killed)
	gs.leveled_up.connect(func(l: int) -> void: _show_toast("Party level %d!  +4%% damage" % l, COL_XP))
	gs.floor_changed.connect(func(_f: int) -> void: _refresh())
	gs.guardian_failed.connect(func() -> void: _show_toast("The Goblin Elite holds! Get stronger and challenge it again.", COL_HP))
	gs.guardian_defeated.connect(func() -> void: _show_toast("Goblin Elite defeated! +1 Goblin Soul. Goblin Warrens cleared!", COL_SOUL))
	gs.offline_earned.connect(_on_offline)

	if gs.monster_id != "":
		_on_monster_spawned(gs.monster_id, gs.monster_max_hp, gs.is_guardian)
	_refresh()


func _process(delta: float) -> void:
	hp_bar.max_value = gs.monster_max_hp
	hp_bar.value = gs.monster_hp
	hp_label.text = "%s / %s" % [Data.fmt(ceilf(gs.monster_hp)), Data.fmt(gs.monster_max_hp)]
	timer_label.visible = gs.is_guardian
	if gs.is_guardian:
		timer_label.text = "%.1fs" % maxf(gs.guardian_time_left, 0.0)
		timer_label.modulate = COL_HP if gs.guardian_time_left < 10.0 else COL_TEXT

	_auto_float_timer += delta
	if _auto_float_timer >= 0.6:
		_auto_float_timer = 0.0
		if _auto_accum > 0.0:
			_spawn_float(Data.fmt(_auto_accum), Color("9fd0ff"), false, true)
			_auto_accum = 0.0
			for chip in party_box.get_children():
				var tw := create_tween()
				chip.scale = Vector2(1.08, 1.08)
				tw.tween_property(chip, "scale", Vector2.ONE, 0.2)


# ---------------------------------------------------------------- events

func _on_arena_input(event: InputEvent) -> void:
	var pressed := false
	if event is InputEventScreenTouch and event.pressed:
		pressed = true
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		# Touch is emulated from the mouse in project settings, so ignore the
		# emulated mouse events on devices to avoid double hits.
		pressed = not DisplayServer.is_touchscreen_available()
	if pressed:
		gs.tap()
		_taps += 1
		if _taps == 5:
			create_tween().tween_property(tap_hint, "modulate:a", 0.0, 0.6)
		arena.accept_event()


func _on_monster_spawned(id: String, _max_hp: float, guardian: bool) -> void:
	var m: Dictionary = Data.MONSTERS[id]
	monster_name.text = ("GUARDIAN: " if guardian else "") + m.name
	monster_name.modulate = COL_SOUL if guardian else COL_TEXT
	monster_view.show_monster(id)
	_refresh()


func _on_monster_hit(amount: float, crit: bool, from_tap: bool) -> void:
	if from_tap:
		monster_view.hit()
		_spawn_float(("CRIT " if crit else "") + Data.fmt(amount), COL_GOLD if crit else COL_TEXT, crit, false)
	else:
		_auto_accum += amount


func _on_monster_killed(_id: String, g: float, e: int, _x: float) -> void:
	monster_view.die()
	_spawn_float("+%s gold  +%d essence" % [Data.fmt(g), e], COL_GOLD, false, false, true)


func _on_offline(r: Dictionary) -> void:
	_show_toast("Welcome back! " + _summary_text(r), COL_GOLD, 5.0)
	_refresh()


func _summary_text(r: Dictionary) -> String:
	var t := "Away %s" % _dur(r.seconds)
	if r.used < r.seconds - 1.0:
		t += " (%s counted)" % _dur(r.used)
	t += ". Adventurers defeated %s monsters: +%s gold, +%s essence" % [
		Data.fmt(r.kills), Data.fmt(r.gold), Data.fmt(r.essence)]
	if r.levels > 0:
		t += ", +%d party level%s" % [r.levels, "" if r.levels == 1 else "s"]
	if r.end_floor != r.start_floor:
		t += ", climbed floor %d -> %d" % [r.start_floor, r.end_floor]
	return t + "."


func _dur(seconds: float) -> String:
	var mins := int(seconds / 60.0)
	if mins >= 1440:
		return "%dd %dh" % [mins / 1440, (mins % 1440) / 60]
	if mins >= 60:
		return "%dh %dm" % [mins / 60, mins % 60]
	return "%dm" % mins


# ---------------------------------------------------------------- refresh

func _refresh() -> void:
	gold_label.text = Data.fmt(gs.gold)
	essence_label.text = str(gs.essence)
	crystal_label.text = str(gs.crystals)
	soul_label.text = str(gs.souls)

	level_label.text = "Party Lv %d%s" % [gs.party_level, " (cap)" if gs.at_level_cap() else ""]
	xp_bar.max_value = gs.xp_needed()
	xp_bar.value = gs.xp if not gs.at_level_cap() else gs.xp_needed()
	xp_label.text = "%s / %s XP" % [Data.fmt(gs.xp), Data.fmt(gs.xp_needed())]

	floor_label.text = "%s · Floor %d" % [Data.ZONE_NAME, gs.floor_num]
	prev_btn.disabled = gs.floor_num <= 1
	next_btn.disabled = gs.floor_num >= gs.highest_floor
	auto_check.set_pressed_no_signal(gs.auto_advance)
	kills_bar.max_value = Data.MONSTERS_PER_FLOOR
	kills_bar.value = gs.kills_on_floor
	kills_label.text = "Monsters %d / %d" % [gs.kills_on_floor, Data.MONSTERS_PER_FLOOR]
	if gs.zone_cleared and gs.floor_num == Data.LAST_FLOOR:
		kills_label.text += "  ·  Zone cleared (end of prototype)"

	stats_label.text = "Tap %s   ·   Party %s/s   ·   Crit %d%%" % [
		Data.fmt(gs.tap_damage()), Data.fmt(gs.party_dps()), roundi(gs.crit_chance() * 100.0)]
	challenge_btn.visible = gs.can_challenge_guardian() and gs.floor_num != Data.GUARDIAN_FLOOR

	for slot in Data.GEAR_ORDER:
		var row: Dictionary = gear_rows[slot]
		var lvl: int = gs.gear[slot]
		row.title.text = Data.gear_name(slot, lvl)
		if gs.gear_maxed(slot):
			row.desc.text = "%s: %s (max)" % [Data.GEAR[slot].effect, Data.gear_effect_text(slot, lvl)]
			row.button.text = "MAX"
			row.button.disabled = true
			continue
		row.desc.text = "%s: %s  ->  %s" % [Data.GEAR[slot].effect,
			Data.gear_effect_text(slot, lvl), Data.gear_effect_text(slot, lvl + 1)]
		var gc := Data.gear_gold_cost(slot, lvl)
		var cc := Data.gear_crystal_cost(slot, lvl)
		row.button.text = "%s gold" % Data.fmt(gc) + ("\n%d crystal%s" % [cc, "" if cc == 1 else "s"] if cc > 0 else "")
		row.button.disabled = not gs.can_afford(gc, cc)

	party_box.get_children().map(func(c: Node) -> void: c.queue_free())
	for id in Data.ADVENTURER_ORDER:
		var row: Dictionary = adv_rows[id]
		var a: Dictionary = Data.ADVENTURERS[id]
		var lvl: int = gs.adventurers[id]
		var unlocked: bool = gs.adventurer_unlocked(id)
		row.root.visible = unlocked or lvl > 0
		var cost := Data.adventurer_cost(id, lvl)
		if lvl == 0:
			row.title.text = a.name
			row.desc.text = "Auto-attacks for %s dmg/s. Keeps fighting while you're away." % Data.fmt(Data.adventurer_dps(id, 1))
			row.button.text = "Hire\n%s gold" % Data.fmt(cost)
		else:
			row.title.text = "%s  Lv %d" % [a.name, lvl]
			row.desc.text = "%s dmg/s  ->  %s dmg/s (before bonuses)" % [
				Data.fmt(Data.adventurer_dps(id, lvl)), Data.fmt(Data.adventurer_dps(id, lvl + 1))]
			row.button.text = "Level up\n%s gold" % Data.fmt(cost)
			party_box.add_child(_make_chip(a.name, lvl, a.color))
		row.button.disabled = not (unlocked and gs.can_afford(cost))

	var can_make: int = gs.essence / Data.ESSENCE_PER_CRYSTAL
	furnace_label.text = "The Arcane Furnace turns %d Goblin essence into 1 green crystal.\nCrystals are needed for higher gear levels.\n\nGoblin essence: %d\nGreen crystals: %d\nGoblin souls: %d" % [
		Data.ESSENCE_PER_CRYSTAL, gs.essence, gs.crystals, gs.souls]
	refine_btn.text = "Refine %d crystal%s" % [can_make, "" if can_make == 1 else "s"] if can_make > 0 else "Need %d essence" % Data.ESSENCE_PER_CRYSTAL
	refine_btn.disabled = can_make <= 0
	premium_check.set_pressed_no_signal(gs.premium)


# ---------------------------------------------------------------- effects

func _spawn_float(text: String, color: Color, big: bool, small: bool, reward := false) -> void:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", 44 if big else (24 if small else 34))
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	l.add_theme_constant_override("outline_size", 8)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	arena.add_child(l)
	var center := arena.size * Vector2(0.5, 0.55)
	var jitter := Vector2(randf_range(-110, 110), randf_range(-60, 30))
	if reward:
		jitter = Vector2(0, 80)
	elif small:
		jitter = Vector2(randf_range(-160, -80), randf_range(0, 60))
	l.position = center + jitter - Vector2(60, 0)
	var tw := create_tween().set_parallel(true)
	tw.tween_property(l, "position:y", l.position.y - (140.0 if reward else 110.0), 0.9).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tw.tween_property(l, "modulate:a", 0.0, 0.9).set_delay(0.35)
	tw.chain().tween_callback(l.queue_free)


func _show_toast(text: String, color: Color, seconds := 2.5) -> void:
	toast.text = text
	toast.add_theme_color_override("font_color", color)
	toast.modulate.a = 1.0
	toast.visible = true
	if _toast_tween:
		_toast_tween.kill()
	_toast_tween = create_tween()
	_toast_tween.tween_interval(seconds)
	_toast_tween.tween_property(toast, "modulate:a", 0.0, 0.5)


# ---------------------------------------------------------------- building

func _build_ui() -> void:
	var bg := ColorRect.new()
	bg.color = COL_BG
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 18)
	add_child(margin)

	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 10)
	margin.add_child(root)

	# Currencies
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 8)
	root.add_child(top)
	gold_label = _currency(top, "Gold", COL_GOLD)
	essence_label = _currency(top, "Essence", COL_ESSENCE)
	crystal_label = _currency(top, "Crystal", COL_CRYSTAL)
	soul_label = _currency(top, "Soul", COL_SOUL)

	# Party level
	var lv_row := HBoxContainer.new()
	root.add_child(lv_row)
	level_label = Label.new()
	level_label.custom_minimum_size.x = 210
	lv_row.add_child(level_label)
	var xp_stack := Control.new()
	xp_stack.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	xp_stack.custom_minimum_size.y = 34
	lv_row.add_child(xp_stack)
	xp_bar = _bar(COL_XP)
	xp_stack.add_child(xp_bar)
	xp_bar.set_anchors_preset(Control.PRESET_FULL_RECT)
	xp_label = _small_label("", COL_TEXT)
	xp_label.set_anchors_preset(Control.PRESET_FULL_RECT)
	xp_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	xp_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	xp_stack.add_child(xp_label)

	# Floor navigation
	var floor_row := HBoxContainer.new()
	root.add_child(floor_row)
	prev_btn = Button.new()
	prev_btn.text = " < "
	prev_btn.pressed.connect(func() -> void: gs.change_floor(-1))
	floor_row.add_child(prev_btn)
	floor_label = Label.new()
	floor_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	floor_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	floor_label.add_theme_font_size_override("font_size", 30)
	floor_row.add_child(floor_label)
	next_btn = Button.new()
	next_btn.text = " > "
	next_btn.pressed.connect(func() -> void: gs.change_floor(1))
	floor_row.add_child(next_btn)
	auto_check = CheckButton.new()
	auto_check.text = "Climb"
	auto_check.tooltip_text = "Automatically go up a floor after clearing it"
	auto_check.toggled.connect(func(on: bool) -> void: gs.set_auto_advance(on))
	floor_row.add_child(auto_check)

	var kills_stack := Control.new()
	kills_stack.custom_minimum_size.y = 26
	root.add_child(kills_stack)
	kills_bar = _bar(Color("8a6a44"))
	kills_bar.set_anchors_preset(Control.PRESET_FULL_RECT)
	kills_stack.add_child(kills_bar)
	kills_label = _small_label("", COL_TEXT)
	kills_label.set_anchors_preset(Control.PRESET_FULL_RECT)
	kills_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	kills_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	kills_stack.add_child(kills_label)

	# Arena
	arena = Panel.new()
	arena.size_flags_vertical = Control.SIZE_EXPAND_FILL
	arena.custom_minimum_size.y = 420
	arena.clip_contents = true
	arena.mouse_filter = Control.MOUSE_FILTER_STOP
	arena.add_theme_stylebox_override("panel", _box(Color("261d36"), 16))
	arena.gui_input.connect(_on_arena_input)
	root.add_child(arena)

	var arena_v := VBoxContainer.new()
	arena_v.set_anchors_preset(Control.PRESET_FULL_RECT)
	arena_v.offset_left = 20
	arena_v.offset_right = -20
	arena_v.offset_top = 14
	arena_v.offset_bottom = -14
	arena_v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	arena.add_child(arena_v)

	var name_row := HBoxContainer.new()
	name_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	arena_v.add_child(name_row)
	monster_name = Label.new()
	monster_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	monster_name.add_theme_font_size_override("font_size", 30)
	name_row.add_child(monster_name)
	timer_label = Label.new()
	timer_label.add_theme_font_size_override("font_size", 30)
	name_row.add_child(timer_label)

	var hp_stack := Control.new()
	hp_stack.custom_minimum_size.y = 30
	hp_stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
	arena_v.add_child(hp_stack)
	hp_bar = _bar(COL_HP)
	hp_bar.set_anchors_preset(Control.PRESET_FULL_RECT)
	hp_stack.add_child(hp_bar)
	hp_label = _small_label("", COL_TEXT)
	hp_label.set_anchors_preset(Control.PRESET_FULL_RECT)
	hp_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hp_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	hp_stack.add_child(hp_label)

	monster_view = MonsterView.new()
	monster_view.size_flags_vertical = Control.SIZE_EXPAND_FILL
	monster_view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	arena_v.add_child(monster_view)

	party_box = HBoxContainer.new()
	party_box.add_theme_constant_override("separation", 10)
	party_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	arena_v.add_child(party_box)

	tap_hint = _small_label("Tap to attack!", COL_DIM)
	tap_hint.set_anchors_preset(Control.PRESET_CENTER_TOP)
	tap_hint.position.y = 90
	tap_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tap_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	arena.add_child(tap_hint)
	tap_hint.resized.connect(func() -> void: tap_hint.position.x = (arena.size.x - tap_hint.size.x) * 0.5)
	arena.resized.connect(func() -> void: tap_hint.position.x = (arena.size.x - tap_hint.size.x) * 0.5)

	stats_label = Label.new()
	stats_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	stats_label.add_theme_color_override("font_color", COL_DIM)
	root.add_child(stats_label)

	challenge_btn = Button.new()
	challenge_btn.text = "Challenge the Goblin Elite (floor 10)"
	challenge_btn.add_theme_color_override("font_color", COL_SOUL)
	challenge_btn.pressed.connect(func() -> void: gs.challenge_guardian())
	root.add_child(challenge_btn)

	# Shop tabs
	var tabs := TabContainer.new()
	tabs.custom_minimum_size.y = 440
	root.add_child(tabs)
	tabs.add_child(_build_gear_tab())
	tabs.add_child(_build_party_tab())
	tabs.add_child(_build_furnace_tab())
	tabs.add_child(_build_admin_tab())

	# Toast on top of everything
	toast = Label.new()
	toast.set_anchors_preset(Control.PRESET_TOP_WIDE)
	toast.offset_top = 560
	toast.offset_left = 30
	toast.offset_right = -30
	toast.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	toast.add_theme_font_size_override("font_size", 30)
	toast.add_theme_color_override("font_outline_color", Color.BLACK)
	toast.add_theme_constant_override("outline_size", 10)
	toast.mouse_filter = Control.MOUSE_FILTER_IGNORE
	toast.visible = false
	add_child(toast)


func _build_gear_tab() -> Control:
	var scroll := ScrollContainer.new()
	scroll.name = "Gear"
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 8)
	scroll.add_child(list)
	for slot in Data.GEAR_ORDER:
		var row := _shop_row(list)
		row.button.pressed.connect(func() -> void: gs.buy_gear(slot))
		gear_rows[slot] = row
	return scroll


func _build_party_tab() -> Control:
	var scroll := ScrollContainer.new()
	scroll.name = "Adventurers"
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 8)
	scroll.add_child(list)
	for id in Data.ADVENTURER_ORDER:
		var row := _shop_row(list)
		row.button.pressed.connect(func() -> void:
			var first: bool = gs.adventurers[id] == 0
			if gs.buy_adventurer(id) and first:
				_show_toast("%s joined! Adventurers keep fighting while you're away." % Data.ADVENTURERS[id].name, COL_GOLD, 3.5))
		adv_rows[id] = row
	var note := _small_label("More adventurers (Cleric, Rogue...) join in later builds.", COL_DIM)
	list.add_child(note)
	return scroll


func _build_furnace_tab() -> Control:
	var box := VBoxContainer.new()
	box.name = "Furnace"
	box.add_theme_constant_override("separation", 14)
	furnace_label = Label.new()
	furnace_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(furnace_label)
	refine_btn = Button.new()
	refine_btn.custom_minimum_size.y = 70
	refine_btn.pressed.connect(func() -> void:
		var made: int = gs.refine_all()
		if made > 0:
			_show_toast("Refined %d green crystal%s" % [made, "" if made == 1 else "s"], COL_CRYSTAL))
	box.add_child(refine_btn)
	return box


func _build_admin_tab() -> Control:
	var scroll := ScrollContainer.new()
	scroll.name = "Admin"
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var box := VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_theme_constant_override("separation", 10)
	scroll.add_child(box)

	premium_check = CheckButton.new()
	premium_check.text = "Premium (24h offline cap instead of 12h)"
	premium_check.add_theme_font_size_override("font_size", 22)
	premium_check.toggled.connect(func(on: bool) -> void: gs.set_premium(on))
	box.add_child(premium_check)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	box.add_child(row)
	row.add_child(_small_label("Skip days", COL_TEXT))
	var days := SpinBox.new()
	days.min_value = 0.05
	days.max_value = 365
	days.step = 0.05
	days.value = 1
	row.add_child(days)
	row.add_child(_small_label("Check-ins/day", COL_TEXT))
	var checks := SpinBox.new()
	checks.min_value = 0
	checks.max_value = 24
	checks.value = 2
	checks.tooltip_text = "0 = stay away the whole time (one capped offline period)"
	row.add_child(checks)

	box.add_child(_small_label("Check-ins/day 0 = away the whole time (one capped period).", COL_DIM))
	var skip := Button.new()
	skip.text = "Skip forward"
	box.add_child(skip)
	var result := _small_label("", COL_DIM)
	result.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(result)
	skip.pressed.connect(func() -> void:
		var r: Dictionary = gs.admin_skip(days.value, int(checks.value))
		var head := "%d check-in%s. " % [r.sessions, "" if r.sessions == 1 else "s"]
		result.text = head + _summary_text(r)
		_refresh())

	var cheats := HBoxContainer.new()
	cheats.add_theme_constant_override("separation", 8)
	box.add_child(cheats)
	for c in [["+10K gold", 10000.0, 0, 0], ["+100 essence", 0.0, 100, 0], ["+20 crystals", 0.0, 0, 20]]:
		var b := Button.new()
		b.text = c[0]
		b.add_theme_font_size_override("font_size", 20)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(func() -> void: gs.admin_add(c[1], c[2], c[3]))
		cheats.add_child(b)

	var reset := Button.new()
	reset.text = "Reset progress"
	reset.add_theme_color_override("font_color", COL_HP)
	var confirm := ConfirmationDialog.new()
	confirm.dialog_text = "Erase the save and start over?"
	confirm.confirmed.connect(func() -> void:
		gs.reset_save()
		result.text = "")
	box.add_child(confirm)
	reset.pressed.connect(func() -> void: confirm.popup_centered())
	box.add_child(reset)
	return scroll


func _shop_row(parent: Control) -> Dictionary:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", _box(COL_PANEL_LIGHT, 12, 12))
	parent.add_child(panel)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 12)
	panel.add_child(h)
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 2)
	h.add_child(v)
	var title := Label.new()
	v.add_child(title)
	var desc := _small_label("", COL_DIM)
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(desc)
	var btn := Button.new()
	btn.custom_minimum_size = Vector2(190, 76)
	btn.add_theme_font_size_override("font_size", 22)
	h.add_child(btn)
	return {"root": panel, "title": title, "desc": desc, "button": btn}


func _make_chip(n: String, lvl: int, color: Color) -> Control:
	var p := PanelContainer.new()
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_theme_stylebox_override("panel", _box(color.darkened(0.55), 10, 8))
	var h := HBoxContainer.new()
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(h)
	var icon := ColorRect.new()
	icon.color = color
	icon.custom_minimum_size = Vector2(18, 18)
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(icon)
	var l := _small_label("%s %d" % [n, lvl], COL_TEXT)
	h.add_child(l)
	p.pivot_offset = Vector2(60, 20)
	return p


func _currency(parent: Control, n: String, color: Color) -> Label:
	var p := PanelContainer.new()
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	p.add_theme_stylebox_override("panel", _box(COL_PANEL, 10, 8))
	parent.add_child(p)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 0)
	p.add_child(v)
	var cap := HBoxContainer.new()
	v.add_child(cap)
	var icon := ColorRect.new()
	icon.color = color
	icon.custom_minimum_size = Vector2(14, 14)
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	cap.add_child(icon)
	cap.add_child(_small_label(n, COL_DIM))
	var value := Label.new()
	value.add_theme_color_override("font_color", color)
	value.add_theme_font_size_override("font_size", 30)
	v.add_child(value)
	return value


func _small_label(t: String, color: Color) -> Label:
	var l := Label.new()
	l.text = t
	l.add_theme_font_size_override("font_size", 20)
	l.add_theme_color_override("font_color", color)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


func _bar(color: Color) -> ProgressBar:
	var b := ProgressBar.new()
	b.show_percentage = false
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_theme_stylebox_override("background", _box(Color("140e1c"), 8))
	b.add_theme_stylebox_override("fill", _box(color, 8))
	return b


func _box(color: Color, radius := 8, pad := 0) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = color
	s.set_corner_radius_all(radius)
	s.set_content_margin_all(pad)
	return s


func _make_theme() -> Theme:
	var t := Theme.new()
	t.default_font_size = 26
	t.set_color("font_color", "Label", COL_TEXT)
	var normal := _box(Color("4a3a6a"), 10, 10)
	var hover := _box(Color("5a4880"), 10, 10)
	var pressed := _box(Color("3a2d55"), 10, 10)
	var disabled := _box(Color("2a2238"), 10, 10)
	for st in [["normal", normal], ["hover", hover], ["pressed", pressed], ["disabled", disabled], ["focus", StyleBoxEmpty.new()]]:
		t.set_stylebox(st[0], "Button", st[1])
	t.set_color("font_color", "Button", COL_TEXT)
	t.set_color("font_disabled_color", "Button", Color("6e6484"))
	t.set_stylebox("panel", "TabContainer", _box(COL_PANEL, 12, 12))
	t.set_stylebox("tab_selected", "TabContainer", _box(COL_PANEL, 10, 12))
	t.set_stylebox("tab_unselected", "TabContainer", _box(Color("221a33"), 10, 12))
	t.set_stylebox("tab_hovered", "TabContainer", _box(COL_PANEL_LIGHT, 10, 12))
	return t
