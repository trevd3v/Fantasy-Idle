extends Control
## Placeholder 12x12 pixel icons drawn from text, scaled to fit the control.

const PALETTE := {
	"k": Color("1a1020"),
	"W": Color("e8e4f0"),
	"M": Color("9a96a8"),
	"G": Color("e8c040"),
	"Y": Color("f2c14e"),
	"O": Color("e8742a"),
	"R": Color("d84a4a"),
	"B": Color("8a5a33"),
	"P": Color("a070e0"),
	"N": Color("5fa04e"),
	"C": Color("5fe0c8"),
}

const ICONS := {
	"gear": [
		"..........kk",
		".........kWk",
		"........kWk.",
		".......kWk..",
		"......kWk...",
		".k...kWk....",
		".kk.kWk.....",
		"..kkWk......",
		"...kGk......",
		"..kGkkk.....",
		".kGk..kk....",
		".kk.........",
	],
	"adventurers": [
		"....kkkk....",
		"..kkMMMMkk..",
		".kMMMMMMMMk.",
		".kMMMMMMMMk.",
		"kMMMkkkkMMMk",
		"kMMk.kk.kMMk",
		"kMMk.kk.kMMk",
		"kMMMMkkMMMMk",
		".kMMMkkMMMk.",
		"..kkMkkMkk..",
		"....kkkk....",
		"............",
	],
	"furnace": [
		".....k......",
		"....kOk.....",
		"....kOk..k..",
		"...kOOOk.kk.",
		"..kOOYOOkOk.",
		"..kOYYYOOOk.",
		".kOOYYYYOOk.",
		".kOYYWWYYOk.",
		".kOYWWWWYOk.",
		"..kOYWWYOk..",
		"...kkkkkk...",
		"............",
	],
	"admin": [
		"............",
		"..kkkkkk....",
		".kMMMMMMk...",
		".kMMMMMMk...",
		"..kkkBkk....",
		"....kBk.....",
		"....kBk.....",
		"....kBk.....",
		"....kBk.....",
		"....kBk.....",
		"....kkk.....",
		"............",
	],
	"stats": [
		"............",
		"........kkk.",
		"........kNk.",
		"....kkk.kNk.",
		"....kCk.kNk.",
		"kkk.kCk.kNk.",
		"kRk.kCk.kNk.",
		"kRk.kCk.kNk.",
		"kRk.kCk.kNk.",
		"kkk.kkk.kkk.",
		"............",
		"............",
	],
	"options": [
		".....kk.....",
		"..kk.kk.kk..",
		"..kMkMMkMk..",
		"...kMMMMk...",
		".kkMMkkMMkk.",
		"kMMMk..kMMMk",
		"kMMMk..kMMMk",
		".kkMMkkMMkk.",
		"...kMMMMk...",
		"..kMkMMkMk..",
		"..kk.kk.kk..",
		".....kk.....",
	],
	"lock": [
		"....kkkk....",
		"...kMMMMk...",
		"..kMk..kMk..",
		"..kMk..kMk..",
		"..kMk..kMk..",
		".kkkkkkkkkk.",
		".kYYYYYYYYk.",
		".kYYYkkYYYk.",
		".kYYYkkYYYk.",
		".kYYYYYYYYk.",
		".kkkkkkkkkk.",
		"............",
	],
	"menu": [
		"............",
		".kkkk..kkkk.",
		".kWWk..kWWk.",
		".kWWk..kWWk.",
		".kkkk..kkkk.",
		"............",
		"............",
		".kkkk..kkkk.",
		".kWWk..kWWk.",
		".kWWk..kWWk.",
		".kkkk..kkkk.",
		"............",
	],
	"close": [
		"............",
		".kk......kk.",
		".kWk....kWk.",
		"..kWk..kWk..",
		"...kWkkWk...",
		"....kWWk....",
		"....kWWk....",
		"...kWkkWk...",
		"..kWk..kWk..",
		".kWk....kWk.",
		".kk......kk.",
		"............",
	],
	"up": [
		".....kk.....",
		"....kWWk....",
		"...kWWWWk...",
		"..kWWWWWWk..",
		".kWWWWWWWWk.",
		".kkkkWWkkkk.",
		"....kWWk....",
		"....kWWk....",
		"....kWWk....",
		"....kWWk....",
		"....kkkk....",
		"............",
	],
	"down": [
		"............",
		"....kkkk....",
		"....kWWk....",
		"....kWWk....",
		"....kWWk....",
		"....kWWk....",
		".kkkkWWkkkk.",
		".kWWWWWWWWk.",
		"..kWWWWWWk..",
		"...kWWWWk...",
		"....kWWk....",
		".....kk.....",
	],
	"prestige": [
		".....kk.....",
		"....kYYk....",
		"....kYYk....",
		"kkkkYYYYkkkk",
		"kYYYYYYYYYYk",
		".kYYYYYYYYk.",
		"..kYYYYYYk..",
		"..kYYYYYYk..",
		".kYYYkkYYYk.",
		".kYYk..kYYk.",
		".kkk....kkk.",
		"............",
	],
	"chest": [
		"............",
		"..kkkkkkkk..",
		".kBBBBBBBBk.",
		".kBBBBBBBBk.",
		".kkkkYYkkkk.",
		".kBBBYYBBBk.",
		".kBBBkkBBBk.",
		".kBBBBBBBBk.",
		".kBBBBBBBBk.",
		".kkkkkkkkkk.",
		"............",
		"............",
	],
	"rune": [
		".....kk.....",
		"....kPPk....",
		"...kPPPPk...",
		"..kPPWWPPk..",
		".kPPWPPWPPk.",
		"kPPPWPPWPPPk",
		"kPPPWPPWPPPk",
		".kPPWPPWPPk.",
		"..kPPWWPPk..",
		"...kPPPPk...",
		"....kPPk....",
		".....kk.....",
	],
	"store": [
		"............",
		".kkkkkkkkkk.",
		"kRWRWRWRWRWk",
		"kRWRWRWRWRWk",
		".kkkkkkkkkk.",
		".kBk....kBk.",
		".kBk.kk.kBk.",
		".kBk.kYkkBk.",
		".kBkkkYkkBk.",
		".kBBBBBBBBk.",
		".kkkkkkkkkk.",
		"............",
	],
}

@export var icon := "":
	set(v):
		icon = v
		queue_redraw()
var dim := false:
	set(v):
		dim = v
		queue_redraw()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	if not ICONS.has(icon):
		return
	var rows: Array = ICONS[icon]
	var px := floorf(minf(size.x, size.y) / 12.0)
	var origin := ((size - Vector2(12, 12) * px) * 0.5).floor()
	for y in rows.size():
		var row: String = rows[y]
		for x in row.length():
			var ch := row[x]
			if not PALETTE.has(ch):
				continue
			var c: Color = PALETTE[ch]
			if dim:
				c = c.darkened(0.45)
			draw_rect(Rect2(origin + Vector2(x, y) * px, Vector2(px, px)), c)
