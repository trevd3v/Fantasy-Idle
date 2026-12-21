extends Control
## Draws the current monster as a placeholder pixel sprite with a simple
## weapon overlay, plus hit flash, squash and a death fade.

const Data := preload("res://scripts/game_data.gd")

var monster_id := ""
var hp_ratio := 1.0
var show_hp_bar := true
var fill := 0.62  # share of the control the sprite fills (before monster scale)
var _sprite_rect := Rect2()
var _flash := 0.0
var _squash := 0.0
var _fade := 1.0
var _dying := false
var _t := 0.0


func show_monster(id: String) -> void:
	monster_id = id
	hp_ratio = 1.0
	visible = true
	_dying = false
	_fade = 0.0
	_flash = 0.0
	queue_redraw()


func hit() -> void:
	_flash = 1.0
	_squash = 1.0


func die() -> void:
	_dying = true


func clear() -> void:
	monster_id = ""
	_dying = false
	visible = false


func is_alive() -> bool:
	return visible and monster_id != "" and not _dying


## The sprite's area in this control's local coordinates, for tap hit tests.
func sprite_rect() -> Rect2:
	return _sprite_rect


func _process(delta: float) -> void:
	_t += delta
	_flash = maxf(_flash - delta * 6.0, 0.0)
	_squash = maxf(_squash - delta * 8.0, 0.0)
	if _dying:
		_fade = maxf(_fade - delta * 5.0, 0.0)
		if _fade <= 0.0:
			clear()
	else:
		_fade = minf(_fade + delta * 6.0, 1.0)
	queue_redraw()


func _draw() -> void:
	if monster_id == "":
		return
	var m: Dictionary = Data.MONSTERS[monster_id]
	var rows: Array = Data.SPRITES[m.sprite]
	var palette: Dictionary = Data.BASE_PALETTE.duplicate()
	palette.merge(m.palette, true)

	var scale_f: float = m.scale
	var px := floorf(minf(size.x, size.y) / 16.0 * fill * scale_f)
	var bob := sin(_t * 3.0) * px * 0.25
	var sx := 1.0 + _squash * 0.12
	var sy := 1.0 - _squash * 0.12
	var w := 16.0 * px * sx
	var h := 16.0 * px * sy
	var origin := Vector2((size.x - w) * 0.5, size.y - h - px * 1.5 + bob)
	var alpha := _fade
	_sprite_rect = Rect2(origin, Vector2(w, h))

	# Shadow
	draw_set_transform(Vector2(size.x * 0.5, size.y - px * 1.2), 0.0, Vector2(1.0, 0.25))
	draw_circle(Vector2.ZERO, w * 0.38, Color(0, 0, 0, 0.35 * alpha))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	_draw_weapon(m.weapon, origin, px * sx, px * sy, alpha, true)
	for y in rows.size():
		var row: String = rows[y]
		for x in row.length():
			var ch := row[x]
			if ch == "." or not palette.has(ch):
				continue
			var c: Color = palette[ch]
			c = c.lerp(Color.WHITE, _flash * 0.8)
			c.a = alpha
			draw_rect(Rect2(origin + Vector2(x * px * sx, y * px * sy), Vector2(ceilf(px * sx), ceilf(px * sy))), c)
	_draw_weapon(m.weapon, origin, px * sx, px * sy, alpha, false)

	if show_hp_bar and not _dying:
		var bw := maxf(w * 0.7, 90.0)
		var bar := Rect2(Vector2((size.x - bw) * 0.5, origin.y - px * 2.2), Vector2(bw, maxf(px * 0.8, 8.0)))
		draw_rect(bar.grow(2.0), Color(0.05, 0.03, 0.08, 0.85 * alpha))
		draw_rect(Rect2(bar.position, Vector2(bar.size.x * clampf(hp_ratio, 0.0, 1.0), bar.size.y)), Color(0.85, 0.29, 0.29, alpha))


func _draw_weapon(kind: String, o: Vector2, pw: float, ph: float, alpha: float, behind: bool) -> void:
	var wood := Color("8a5a33", alpha)
	var metal := Color("c8c8d0", alpha)
	var dark := Color("1a1020", alpha)
	var p := func(x: float, y: float) -> Vector2: return o + Vector2(x * pw, y * ph)
	match kind:
		"dagger":
			if not behind:
				draw_line(p.call(14.5, 11.0), p.call(14.5, 7.5), metal, pw * 1.0)
				draw_line(p.call(13.8, 11.0), p.call(15.2, 11.0), dark, pw * 0.6)
		"spear":
			if behind:
				draw_line(p.call(14.5, 15.5), p.call(14.5, 0.5), wood, pw * 0.8)
				draw_colored_polygon(PackedVector2Array([p.call(13.6, 1.5), p.call(14.5, -1.5), p.call(15.4, 1.5)]), metal)
		"bow":
			if behind:
				var pts := PackedVector2Array()
				for i in 13:
					var a := lerpf(-1.2, 1.2, i / 12.0)
					pts.append(p.call(13.0 + cos(a) * 2.6, 10.0 + sin(a) * 6.0))
				draw_polyline(pts, wood, pw * 0.8)
				draw_line(pts[0], pts[pts.size() - 1], Color(0.9, 0.9, 0.85, alpha), pw * 0.25)
		"club":
			if not behind:
				draw_line(p.call(14.5, 11.5), p.call(15.5, 4.0), wood, pw * 1.2)
				draw_circle(p.call(15.6, 3.8), pw * 1.5, Color("6a4428", alpha))
		"staff":
			if behind:
				draw_line(p.call(14.5, 15.5), p.call(14.5, 2.5), wood, pw * 0.8)
				var glow := 0.6 + sin(_t * 4.0) * 0.4
				draw_circle(p.call(14.5, 2.0), pw * (1.4 + glow * 0.4), Color(0.6, 0.3, 1.0, 0.35 * alpha))
				draw_circle(p.call(14.5, 2.0), pw * 0.9, Color(0.85, 0.6, 1.0, alpha))
		"axe":
			if not behind:
				draw_line(p.call(14.5, 12.0), p.call(14.5, 2.0), wood, pw * 0.9)
				draw_colored_polygon(PackedVector2Array([p.call(14.5, 2.5), p.call(17.5, 1.0), p.call(17.5, 6.5), p.call(14.5, 5.0)]), metal)
				# Crown spikes on the elite
				for x in [5.5, 8.0, 10.5]:
					draw_colored_polygon(PackedVector2Array([p.call(x - 0.8, 1.2), p.call(x, -0.8), p.call(x + 0.8, 1.2)]), Color("e8c040", alpha))
