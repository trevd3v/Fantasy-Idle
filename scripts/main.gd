extends Control
## Main screen: a thin resource bar on top, a full-screen fight area, and a
## bottom bar with customisable quick buttons plus a menu button. Menus open on
## a semi-transparent overlay above the fight, which keeps running underneath.

const Data := preload("res://scripts/game_data.gd")
const MonsterView := preload("res://scripts/monster_view.gd")
const PixelIcon := preload("res://scripts/pixel_icon.gd")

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
const COL_BAR := Color("120c1a")

const TOP_H := 92.0
## Where each monster slot sits in the fight area (fractions of its size).
## Slots 0-2 hold normal monsters; slot 3 is the guardian's.
const SLOT_RECTS := [
	Rect2(0.00, 0.02, 0.46, 0.44),
	Rect2(0.40, 0.24, 0.46, 0.44),
	Rect2(0.04, 0.54, 0.46, 0.44),
	Rect2(0.04, 0.08, 0.80, 0.92),
]
const BOTTOM_H := 124.0

## Panels that open on the overlay. "section" places them in the menu.
const PANELS := {
	"gear": {"title": "Gear", "icon": "gear", "section": "prestige"},
	"adventurers": {"title": "Adventurers", "icon": "adventurers", "section": "prestige"},
	"furnace": {"title": "Furnace", "icon": "furnace", "section": "prestige"},
	"stats": {"title": "Stats", "icon": "stats", "section": "misc"},
	"admin": {"title": "Admin", "icon": "admin", "section": "misc"},
}
const PANEL_ORDER := ["gear", "adventurers", "furnace", "stats", "admin"]
## Systems from the design doc that are not in the prototype yet.
const LOCKED := [
	["Prestige", "prestige", "Party Lv 20"],
	["Soul Altar", "rune", "Boss Lv 1"],
	["Chests", "chest", "Soon"],
	["Store", "store", "Soon"],
]

var gs: Node
var top_inset := 0.0

# Top bar
var level_label: Label
var xp_bar: ProgressBar
var xp_label: Label
var gold_label: Label
var essence_label: Label
var crystal_label: Label
var soul_label: Label

# Fight area
var arena: Control
var zone_label: Label
var monster_name: Label
var hp_bar: ProgressBar
var hp_label: Label
var kills_bar: ProgressBar
var timer_label: Label
var monster_views: Array = []  # one per slot; the last is the guardian
var monster_area: Control
var guardian_box: Control
var party_box: HBoxContainer
var stats_label: Label
var challenge_btn: Button
var tap_hint: Label
var up_btn: Button
var down_btn: Button
var floor_num_label: Label
var auto_btn: Button
var toast: Label

# Bottom bar and overlay
var pin_bar: HBoxContainer
var menu_btn: Button
var menu_icon: Control
var overlay: Panel
var overlay_title: Label
var back_btn: Button
var setup_pins_btn: Button
var pin_hint: Label
var pages := {}
var menu_items := {}
var current_page := ""
var opened_from_menu := false
var pin_edit := false
var _pins_drawn := ""

# Panel contents
var gear_rows := {}
var adv_rows := {}
var refine_btn: Button
var furnace_label: Label
var premium_check: CheckButton
var stats_page_label: Label

var _auto_accum := 0.0
var _auto_slot := 0
var _auto_float_timer := 0.0
var _toast_tween: Tween
var _taps := 0


func _ready() -> void:
	gs = get_node("/root/GameState")
	set_anchors_preset(Control.PRESET_FULL_RECT)
	theme = _make_theme()
	top_inset = _safe_top_inset()
	_build_ui()

	gs.changed.connect(_refresh)
	gs.monster_spawned.connect(_on_monster_spawned)
	gs.monster_hit.connect(_on_monster_hit)
	gs.monster_killed.connect(_on_monster_killed)
	gs.monsters_cleared.connect(func() -> void:
		for v in monster_views:
			v.clear())
	gs.leveled_up.connect(func(l: int) -> void: _show_toast("Party level %d!  +4%% damage" % l, COL_XP))
	gs.floor_changed.connect(func(_f: int) -> void: _refresh())
	gs.guardian_failed.connect(func() -> void: _show_toast("The Goblin Elite holds! Get stronger and challenge it again.", COL_HP))
	gs.guardian_defeated.connect(func() -> void: _show_toast("Goblin Elite defeated! +1 Goblin Soul. Goblin Warrens cleared!", COL_SOUL))
	gs.offline_earned.connect(_on_offline)

	for m in gs.monsters:
		_on_monster_spawned(m.slot, m.id, m.guardian)
	_refresh()


func _safe_top_inset() -> float:
	# Keep the top bar below a phone's notch or status bar.
	if not OS.has_feature("mobile"):
		return 0.0
	var safe := DisplayServer.get_display_safe_area()
	var screen := DisplayServer.screen_get_size()
	if screen.y <= 0:
		return 0.0
	return safe.position.y * get_viewport_rect().size.y / screen.y


func _process(delta: float) -> void:
	for m in gs.monsters:
		monster_views[m.slot].hp_ratio = m.hp / m.max_hp
		if m.guardian:
			hp_bar.max_value = m.max_hp
			hp_bar.value = m.hp
			hp_label.text = "%s / %s" % [Data.fmt(ceilf(m.hp)), Data.fmt(m.max_hp)]
	guardian_box.visible = gs.is_guardian
	tap_hint.visible = not gs.is_guardian
	if gs.is_guardian:
		timer_label.text = "%.1fs" % maxf(gs.guardian_time_left, 0.0)
		timer_label.modulate = COL_HP if gs.guardian_time_left < 10.0 else COL_TEXT

	_auto_float_timer += delta
	if _auto_float_timer >= 0.6:
		_auto_float_timer = 0.0
		if _auto_accum > 0.0:
			_spawn_float(Data.fmt(_auto_accum), Color("9fd0ff"), false, true, false, _auto_slot)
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
		gs.tap(_monster_at(event.position))
		_taps += 1
		if _taps == 5:
			create_tween().tween_property(tap_hint, "modulate:a", 0.0, 0.6)
		arena.accept_event()


## Index in gs.monsters of the monster under a tap, or the nearest one, so a
## tap anywhere in the fight area still hits something.
func _monster_at(p: Vector2) -> int:
	var best := -1
	var best_d := INF
	for i in gs.monsters.size():
		var v: Control = monster_views[gs.monsters[i].slot]
		var r: Rect2 = v.sprite_rect()
		r.position += v.position + monster_area.position
		if r.grow(10.0).has_point(p):
			return i
		var d := p.distance_squared_to(r.get_center())
		if d < best_d:
			best_d = d
			best = i
	return best


func _slot_center(slot: int) -> Vector2:
	var v: Control = monster_views[slot]
	var r: Rect2 = v.sprite_rect()
	if r.size == Vector2.ZERO:
		return monster_area.position + v.position + v.size * 0.5
	return monster_area.position + v.position + r.get_center()


func _on_monster_spawned(slot: int, id: String, guardian: bool) -> void:
	monster_views[slot].show_monster(id)
	if guardian:
		monster_name.text = "GUARDIAN: " + Data.MONSTERS[id].name
	_refresh()


func _on_monster_hit(slot: int, amount: float, crit: bool, from_tap: bool) -> void:
	if from_tap:
		monster_views[slot].hit()
		_spawn_float(("CRIT " if crit else "") + Data.fmt(amount), COL_GOLD if crit else COL_TEXT, crit, false, false, slot)
	else:
		_auto_accum += amount
		_auto_slot = slot


func _on_monster_killed(slot: int, _id: String, g: float, e: int, _x: float) -> void:
	monster_views[slot].die()
	_spawn_float("+%s gold  +%d essence" % [Data.fmt(g), e], COL_GOLD, false, false, true, slot)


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


# ---------------------------------------------------------------- overlay

## Open a page on the overlay: "menu" or a panel id. "" closes the overlay.
func open_page(id: String, from_menu := false) -> void:
	current_page = id
	opened_from_menu = from_menu
	if id != "menu":
		pin_edit = false
	overlay.visible = id != ""
	for k in pages:
		pages[k].visible = k == id
	if id == "menu":
		overlay_title.text = "Menu"
	elif id != "":
		overlay_title.text = PANELS[id].title
	back_btn.visible = id != "" and id != "menu" and from_menu
	setup_pins_btn.visible = id == "menu"
	menu_icon.icon = "menu" if id == "" else "close"
	_refresh()


func _on_menu_pressed() -> void:
	open_page("" if current_page != "" else "menu")


func _on_pin_pressed(id: String) -> void:
	open_page("" if current_page == id else id)


func _on_menu_item(id: String) -> void:
	if pin_edit:
		if not gs.toggle_pin(id):
			_show_toast("You can pin up to %d buttons. Unpin one first." % gs.MAX_PINS, COL_DIM)
		return
	open_page(id, true)


# ---------------------------------------------------------------- refresh

func _refresh() -> void:
	gold_label.text = Data.fmt(gs.gold)
	essence_label.text = Data.fmt(gs.essence)
	crystal_label.text = Data.fmt(gs.crystals)
	soul_label.text = str(gs.souls)

	level_label.text = "Lv %d" % gs.party_level
	xp_bar.max_value = gs.xp_needed()
	xp_bar.value = gs.xp if not gs.at_level_cap() else gs.xp_needed()
	xp_label.text = "Level capped" if gs.at_level_cap() else "%s / %s XP" % [Data.fmt(gs.xp), Data.fmt(gs.xp_needed())]

	zone_label.text = "%s · Floor %d · %d/%d" % [Data.ZONE_NAME, gs.floor_num, gs.kills_on_floor, Data.MONSTERS_PER_FLOOR]
	if gs.zone_cleared and gs.floor_num == Data.LAST_FLOOR:
		zone_label.text += " · cleared (end of prototype)"
	kills_bar.max_value = Data.MONSTERS_PER_FLOOR
	kills_bar.value = gs.kills_on_floor
	floor_num_label.text = str(gs.floor_num)
	up_btn.disabled = gs.floor_num >= gs.highest_floor
	down_btn.disabled = gs.floor_num <= 1
	auto_btn.set_pressed_no_signal(gs.auto_advance)
	auto_btn.text = "Auto" if gs.auto_advance else "Stay"

	stats_label.text = "Tap %s  ·  Party %s/s" % [Data.fmt(gs.tap_damage()), Data.fmt(gs.party_dps())]
	challenge_btn.visible = gs.can_challenge_guardian() and gs.floor_num != Data.GUARDIAN_FLOOR

	_refresh_pins()
	_refresh_menu()
	_refresh_panels()


func _refresh_pins() -> void:
	var sig := ",".join(PackedStringArray(gs.pins))
	if sig != _pins_drawn:
		_pins_drawn = sig
		for c in pin_bar.get_children():
			c.queue_free()
		for id in gs.pins:
			if not PANELS.has(id):
				continue
			var b := _icon_button(PANELS[id].icon, PANELS[id].title, Vector2(104, 104))
			b.pressed.connect(_on_pin_pressed.bind(id))
			b.set_meta("panel", id)
			var hl := _box(Color("5a4880"), 10, 10)
			hl.border_color = COL_GOLD
			hl.set_border_width_all(3)
			b.add_theme_stylebox_override("pressed", hl)
			b.add_theme_stylebox_override("hover_pressed", hl)
			pin_bar.add_child(b)
	for b in pin_bar.get_children():
		if b.has_meta("panel"):
			b.button_pressed = b.get_meta("panel") == current_page


func _refresh_menu() -> void:
	setup_pins_btn.text = "Done" if pin_edit else "Setup pins"
	pin_hint.visible = pin_edit
	pin_hint.text = "Tap a button to pin or unpin it on the bottom bar (%d/%d)." % [gs.pins.size(), gs.MAX_PINS]
	for id in menu_items:
		var marker: Control = menu_items[id]
		marker.visible = pin_edit and gs.pins.has(id)


func _refresh_panels() -> void:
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

	for c in party_box.get_children():
		c.queue_free()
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

	stats_page_label.text = "\n".join(PackedStringArray([
		"Tap damage: %s" % Data.fmt(gs.tap_damage()),
		"Party damage: %s/s" % Data.fmt(gs.party_dps()),
		"Crit chance: %d%% (x%d damage)" % [roundi(gs.crit_chance() * 100.0), int(Data.CRIT_MULT)],
		"Gold found: +%d%%" % roundi((gs.gold_mult() - 1.0) * 100.0),
		"Party level: %d / %d  (+%d%% damage)" % [gs.party_level, Data.PARTY_LEVEL_CAP, roundi((gs.damage_mult() - 1.0) * 100.0)],
		"Highest floor: %d" % gs.highest_floor,
		"Monsters defeated: %s" % Data.fmt(gs.total_kills),
		"Offline limit: %d hours%s" % [int(gs.offline_cap_seconds() / 3600.0), " (premium)" if gs.premium else ""],
	]))


# ---------------------------------------------------------------- effects

func _spawn_float(text: String, color: Color, big: bool, small: bool, reward := false, slot := 0) -> void:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", 44 if big else (22 if small else (26 if reward else 34)))
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	l.add_theme_constant_override("outline_size", 8)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	arena.add_child(l)
	var center := _slot_center(slot)
	var jitter := Vector2(randf_range(-70, 70), randf_range(-70, 10))
	if reward:
		jitter = Vector2(-40, 40)
	elif small:
		jitter = Vector2(randf_range(-110, -60), randf_range(10, 60))
	l.position = center + jitter - Vector2(60, 0)
	var tw := create_tween().set_parallel(true)
	tw.tween_property(l, "position:y", l.position.y - (150.0 if reward else 120.0), 0.9).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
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

	_build_arena()
	_build_top_bar()
	_build_bottom_bar()
	_build_overlay()

	toast = Label.new()
	toast.set_anchors_preset(Control.PRESET_TOP_WIDE)
	toast.offset_top = TOP_H + top_inset + 140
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


func _build_top_bar() -> void:
	var bar := PanelContainer.new()
	bar.set_anchors_preset(Control.PRESET_TOP_WIDE)
	bar.offset_bottom = TOP_H + top_inset
	var sb := _box(Color(COL_PANEL, 0.96), 0)
	sb.content_margin_left = 12
	sb.content_margin_right = 12
	sb.content_margin_top = 8 + top_inset
	sb.content_margin_bottom = 8
	bar.add_theme_stylebox_override("panel", sb)
	add_child(bar)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	bar.add_child(v)

	var row1 := HBoxContainer.new()
	row1.add_theme_constant_override("separation", 10)
	v.add_child(row1)
	level_label = Label.new()
	level_label.add_theme_font_size_override("font_size", 24)
	level_label.add_theme_color_override("font_color", COL_XP)
	level_label.custom_minimum_size.x = 80
	row1.add_child(level_label)
	var xp_stack := Control.new()
	xp_stack.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	xp_stack.custom_minimum_size.y = 28
	row1.add_child(xp_stack)
	xp_bar = _bar(COL_XP)
	xp_bar.set_anchors_preset(Control.PRESET_FULL_RECT)
	xp_stack.add_child(xp_bar)
	xp_label = _small_label("", COL_TEXT)
	xp_label.set_anchors_preset(Control.PRESET_FULL_RECT)
	xp_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	xp_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	xp_stack.add_child(xp_label)

	var row2 := HBoxContainer.new()
	row2.add_theme_constant_override("separation", 8)
	v.add_child(row2)
	gold_label = _currency(row2, COL_GOLD)
	essence_label = _currency(row2, COL_ESSENCE)
	crystal_label = _currency(row2, COL_CRYSTAL)
	soul_label = _currency(row2, COL_SOUL)


func _build_arena() -> void:
	arena = Control.new()
	arena.set_anchors_preset(Control.PRESET_FULL_RECT)
	arena.offset_top = TOP_H + top_inset
	arena.offset_bottom = -BOTTOM_H
	arena.clip_contents = true
	arena.mouse_filter = Control.MOUSE_FILTER_STOP
	arena.gui_input.connect(_on_arena_input)
	add_child(arena)

	# Simple layered cave backdrop (placeholder art).
	var back := ColorRect.new()
	back.color = Color("231a30")
	back.set_anchors_preset(Control.PRESET_FULL_RECT)
	back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	arena.add_child(back)
	var floor_rect := ColorRect.new()
	floor_rect.color = Color("2e2238")
	floor_rect.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	floor_rect.offset_top = -330
	floor_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	arena.add_child(floor_rect)

	var head := VBoxContainer.new()
	head.set_anchors_preset(Control.PRESET_TOP_WIDE)
	head.offset_left = 18
	head.offset_right = -18
	head.offset_top = 12
	head.add_theme_constant_override("separation", 6)
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	arena.add_child(head)

	zone_label = _small_label("", COL_DIM)
	head.add_child(zone_label)
	kills_bar = _bar(Color("8a6a44"))
	kills_bar.custom_minimum_size.y = 8
	head.add_child(kills_bar)

	var gbox := VBoxContainer.new()
	gbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	gbox.add_theme_constant_override("separation", 6)
	head.add_child(gbox)
	guardian_box = gbox
	var name_row := HBoxContainer.new()
	name_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	gbox.add_child(name_row)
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
	gbox.add_child(hp_stack)
	hp_bar = _bar(COL_HP)
	hp_bar.set_anchors_preset(Control.PRESET_FULL_RECT)
	hp_stack.add_child(hp_bar)
	hp_label = _small_label("", COL_TEXT)
	hp_label.set_anchors_preset(Control.PRESET_FULL_RECT)
	hp_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hp_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	hp_stack.add_child(hp_label)

	# Monsters stand in slots spread over the fight area; the guardian gets
	# the whole area to itself.
	monster_area = Control.new()
	monster_area.set_anchors_preset(Control.PRESET_FULL_RECT)
	monster_area.offset_top = 110
	monster_area.offset_bottom = -150
	monster_area.offset_left = 10
	monster_area.offset_right = -10
	monster_area.mouse_filter = Control.MOUSE_FILTER_IGNORE
	arena.add_child(monster_area)
	for slot in gs.MAX_ALIVE + 1:
		var v := MonsterView.new()
		v.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.visible = false
		var r: Rect2 = SLOT_RECTS[slot]
		v.anchor_left = r.position.x
		v.anchor_top = r.position.y
		v.anchor_right = r.end.x
		v.anchor_bottom = r.end.y
		if slot == gs.GUARDIAN_SLOT:
			v.show_hp_bar = false
		else:
			v.fill = 0.82
		monster_area.add_child(v)
		monster_views.append(v)

	tap_hint = _small_label("Tap anywhere to attack!", COL_DIM)
	tap_hint.set_anchors_preset(Control.PRESET_TOP_WIDE)
	tap_hint.offset_top = 60
	tap_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	arena.add_child(tap_hint)

	# Floor controls on the right edge.
	var side := VBoxContainer.new()
	side.set_anchors_preset(Control.PRESET_CENTER_RIGHT)
	side.offset_left = -96
	side.offset_right = -12
	side.offset_top = -170
	side.offset_bottom = 170
	side.alignment = BoxContainer.ALIGNMENT_CENTER
	side.add_theme_constant_override("separation", 8)
	arena.add_child(side)
	up_btn = _icon_button("up", "", Vector2(84, 72))
	up_btn.tooltip_text = "Next floor"
	up_btn.pressed.connect(func() -> void: gs.change_floor(1))
	side.add_child(up_btn)
	floor_num_label = Label.new()
	floor_num_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	floor_num_label.add_theme_font_size_override("font_size", 32)
	var fl_panel := PanelContainer.new()
	fl_panel.add_theme_stylebox_override("panel", _box(Color(0, 0, 0, 0.45), 10, 6))
	fl_panel.add_child(floor_num_label)
	side.add_child(fl_panel)
	down_btn = _icon_button("down", "", Vector2(84, 72))
	down_btn.tooltip_text = "Previous floor"
	down_btn.pressed.connect(func() -> void: gs.change_floor(-1))
	side.add_child(down_btn)
	auto_btn = Button.new()
	auto_btn.toggle_mode = true
	auto_btn.custom_minimum_size = Vector2(84, 56)
	auto_btn.add_theme_font_size_override("font_size", 22)
	auto_btn.tooltip_text = "Auto: climb a floor after clearing it. Stay: farm this floor."
	auto_btn.add_theme_stylebox_override("pressed", _box(Color("3f8a3a"), 10, 6))
	auto_btn.add_theme_stylebox_override("hover_pressed", _box(Color("4f9a4a"), 10, 6))
	auto_btn.toggled.connect(func(on: bool) -> void: gs.set_auto_advance(on))
	side.add_child(auto_btn)

	# Bottom of the fight area: guardian challenge, stats, party.
	var foot := VBoxContainer.new()
	foot.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	foot.offset_left = 18
	foot.offset_right = -18
	foot.offset_bottom = -14
	foot.offset_top = -150
	foot.alignment = BoxContainer.ALIGNMENT_END
	foot.add_theme_constant_override("separation", 8)
	foot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	arena.add_child(foot)
	challenge_btn = Button.new()
	challenge_btn.text = "Challenge the Goblin Elite"
	challenge_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	challenge_btn.add_theme_color_override("font_color", COL_SOUL)
	challenge_btn.pressed.connect(func() -> void: gs.challenge_guardian())
	foot.add_child(challenge_btn)
	stats_label = _small_label("", COL_DIM)
	foot.add_child(stats_label)
	party_box = HBoxContainer.new()
	party_box.add_theme_constant_override("separation", 10)
	party_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	foot.add_child(party_box)


func _build_bottom_bar() -> void:
	var bar := PanelContainer.new()
	bar.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	bar.offset_top = -BOTTOM_H
	var sb := _box(COL_PANEL, 0, 10)
	bar.add_theme_stylebox_override("panel", sb)
	add_child(bar)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	bar.add_child(h)
	pin_bar = HBoxContainer.new()
	pin_bar.add_theme_constant_override("separation", 10)
	pin_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(pin_bar)
	menu_btn = _icon_button("menu", "Menu", Vector2(104, 104))
	menu_btn.toggle_mode = false
	menu_icon = menu_btn.get_meta("icon")
	menu_btn.pressed.connect(_on_menu_pressed)
	h.add_child(menu_btn)


func _build_overlay() -> void:
	overlay = Panel.new()
	overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	overlay.offset_top = TOP_H + top_inset
	overlay.offset_bottom = -BOTTOM_H
	overlay.add_theme_stylebox_override("panel", _box(Color(0.05, 0.03, 0.08, 0.86), 0))
	overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	overlay.visible = false
	add_child(overlay)

	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 18)
	overlay.add_child(margin)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	margin.add_child(v)

	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 12)
	v.add_child(header)
	back_btn = Button.new()
	back_btn.text = "< Menu"
	back_btn.pressed.connect(func() -> void: open_page("menu"))
	header.add_child(back_btn)
	overlay_title = Label.new()
	overlay_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	overlay_title.add_theme_font_size_override("font_size", 34)
	header.add_child(overlay_title)
	setup_pins_btn = Button.new()
	setup_pins_btn.add_theme_font_size_override("font_size", 22)
	setup_pins_btn.pressed.connect(func() -> void:
		pin_edit = not pin_edit
		_refresh())
	header.add_child(setup_pins_btn)

	var body := Control.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(body)
	var add_page := func(id: String, page: Control) -> void:
		page.set_anchors_preset(Control.PRESET_FULL_RECT)
		page.visible = false
		body.add_child(page)
		pages[id] = page
	add_page.call("menu", _build_menu_page())
	add_page.call("gear", _build_gear_tab())
	add_page.call("adventurers", _build_party_tab())
	add_page.call("furnace", _build_furnace_tab())
	add_page.call("stats", _build_stats_page())
	add_page.call("admin", _build_admin_tab())


func _build_menu_page() -> Control:
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 14)
	scroll.add_child(v)

	pin_hint = _small_label("", COL_GOLD)
	pin_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(pin_hint)

	var sections := [["Permanent", "permanent"], ["This Prestige", "prestige"], ["Miscellaneous", "misc"]]
	for sec in sections:
		var title := Label.new()
		title.text = sec[0]
		title.add_theme_font_size_override("font_size", 26)
		var tp := PanelContainer.new()
		var tsb := _box(Color("4a3a5a"), 6, 6)
		tsb.content_margin_left = 16
		tp.add_theme_stylebox_override("panel", tsb)
		tp.add_child(title)
		v.add_child(tp)
		var grid := GridContainer.new()
		grid.columns = 4
		grid.add_theme_constant_override("h_separation", 24)
		grid.add_theme_constant_override("v_separation", 14)
		var center := CenterContainer.new()
		center.add_child(grid)
		v.add_child(center)
		if sec[1] == "permanent":
			for l in LOCKED:
				grid.add_child(_menu_tile(l[1], l[0], "", l[2]))
		else:
			for id in PANEL_ORDER:
				if PANELS[id].section == sec[1]:
					grid.add_child(_menu_tile(PANELS[id].icon, PANELS[id].title, id, ""))
	return scroll


func _menu_tile(icon_name: String, title: String, id: String, locked_text: String) -> Control:
	var tile := VBoxContainer.new()
	tile.add_theme_constant_override("separation", 4)
	var b := _icon_button("lock" if locked_text != "" else icon_name, "", Vector2(112, 104))
	tile.add_child(b)
	var l := _small_label(title if locked_text == "" else "%s\n%s" % [title, locked_text], COL_TEXT if locked_text == "" else COL_DIM)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tile.add_child(l)
	if locked_text != "":
		b.disabled = true
		b.get_meta("icon").dim = true
		b.tooltip_text = "Not in the prototype yet"
	else:
		b.pressed.connect(_on_menu_item.bind(id))
		var marker := _small_label("PIN", COL_GOLD)
		marker.add_theme_font_size_override("font_size", 16)
		marker.position = Vector2(6, 2)
		b.add_child(marker)
		menu_items[id] = marker
	return tile


func _build_stats_page() -> Control:
	var v := VBoxContainer.new()
	stats_page_label = Label.new()
	stats_page_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(stats_page_label)
	return v


func _icon_button(icon_name: String, caption: String, min_size: Vector2) -> Button:
	var b := Button.new()
	b.custom_minimum_size = min_size
	b.toggle_mode = caption != ""
	b.action_mode = BaseButton.ACTION_MODE_BUTTON_PRESS if caption != "" else BaseButton.ACTION_MODE_BUTTON_RELEASE
	var icon := PixelIcon.new()
	icon.icon = icon_name
	icon.set_anchors_preset(Control.PRESET_FULL_RECT)
	icon.offset_left = 12
	icon.offset_right = -12
	icon.offset_top = 10
	icon.offset_bottom = -26 if caption != "" else -10
	b.add_child(icon)
	b.set_meta("icon", icon)
	if caption != "":
		var l := _small_label(caption, COL_TEXT)
		l.add_theme_font_size_override("font_size", 16)
		l.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
		l.offset_top = -26
		l.offset_bottom = -4
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		b.add_child(l)
	b.disabled = false
	return b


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


func _currency(parent: Control, color: Color) -> Label:
	var h := HBoxContainer.new()
	h.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_theme_constant_override("separation", 6)
	parent.add_child(h)
	var icon := ColorRect.new()
	icon.color = color
	icon.custom_minimum_size = Vector2(16, 16)
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(icon)
	var value := Label.new()
	value.add_theme_color_override("font_color", color)
	value.add_theme_font_size_override("font_size", 24)
	h.add_child(value)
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
