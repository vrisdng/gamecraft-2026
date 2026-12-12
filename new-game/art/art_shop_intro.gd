extends Node
## The shop intro (user 12-12: "the first time someone plays shop mode, an animated intro explains the shop system").
## Plays once before the first SHOP match against a human; any key skips it. How to call the shop, pick, the cast
## bar, the drop, using the gear; then every crew's three items, each told in a few slow steps with a caption.
## Baked scenes (art/ui/shop_intro.gd + its sheets: the shop mockups at 240x92), captions and the menu drawn here.
## ArtUI owns the screen and calls play() / frame() / draw() / skip() / fade(), like art/art_intro.gd.
signal finished(skipped: bool)

const DATA := preload("res://art/ui/shop_intro.gd")
const SHEET := "res://art/ui/shop_intro_p%d.png"
const GRACE := 0.4          ## keys in the first moments don't skip (the key that started the match)
const FADE := 0.35
const SLOW := 0.6           ## the item scenes play at this speed (user 12-12: "too fast, not explained clearly")
const HOLD := 0.7           ## and every step holds its last picture this long, so the caption can be read
const MENU_SLOW := 0.75
const TITLE := 2.0
const CARD := 1.4           ## a crew's title card
const END := 1.8
const VIEW := Rect2(0, 34, 640, 245)   ## where the 240x92 scene sits on the 640x360 canvas
const MENU_ROWS := [["HOMING MISSILE", 1], ["JETPACK", 2], ["EXO MECH", 3], ["CANCEL", 0]]

var ui: CanvasLayer
var active := false
var t := 0.0
var total := 0.0
var veil := 0.0
## The film as a list of shots: {kind, t0, dur, ...}. kind: "title", "menu", "card", "step", "end".
var shots: Array[Dictionary] = []
var at := 0                 ## the shot on screen
var _pages: Array = []


func setup(art_ui: CanvasLayer) -> void:
	ui = art_ui
	shots.clear()
	shots.append({"kind": "title", "dur": TITLE})
	shots.append({"kind": "menu", "dur": float(DATA.MENU[1]) / float(DATA.MENU[2]) / MENU_SLOW})
	for c in DATA.CREWS.size():
		shots.append({"kind": "card", "dur": CARD, "crew": c})
		var items: Array = DATA.CREWS[c][3]
		for k in items.size():
			var steps: Array = items[k][2]
			for j in steps.size():
				shots.append({"kind": "step", "crew": c, "item": k, "step": j,
					"dur": float(steps[j][1] - 1) / float(DATA.STEP_FPS) / SLOW + HOLD})
	shots.append({"kind": "end", "dur": END})
	var acc := 0.0
	for shot in shots:
		shot["t0"] = acc
		acc += float(shot.dur)
	total = acc


func play() -> void:
	active = true
	t = 0.0
	at = 0
	veil = 0.0
	_pages.clear()
	for i in DATA.PAGES:
		_pages.append(load(SHEET % i))


func frame(delta: float) -> void:
	if not active:
		return
	t += delta
	while at < shots.size() - 1 and t >= float(shots[at + 1].t0):
		at += 1
		if shots[at].kind in ["step", "card"]:
			ui._play("item_pop", 1.0 if shots[at].kind == "step" else 0.8, -16.0)
	if t >= total + FADE:
		_end(false)


func skip() -> void:
	if active and t >= GRACE:
		_end(true)


func _end(skipped: bool) -> void:
	active = false
	veil = 1.0
	_pages.clear()
	finished.emit(skipped)


## Called by ArtUI every frame: the black left by the intro clears off the match that follows.
func fade(delta: float) -> void:
	if not active and veil > 0.0:
		veil = maxf(0.0, veil - delta / FADE)


func _scene(frame_no: int) -> void:
	var cell: int = DATA.FRAMES[clampi(frame_no, 0, DATA.FRAMES.size() - 1)]
	var page: int = cell / DATA.PER_PAGE
	if page >= _pages.size() or _pages[page] == null:
		return
	var k: int = cell % DATA.PER_PAGE
	var src := Rect2((k % DATA.COLS) * DATA.W, (k / DATA.COLS) * DATA.H, DATA.W, DATA.H)
	ui._c.draw_texture_rect_region(_pages[page], VIEW, src)


func _to_view(x: float, y: float) -> Vector2:
	return VIEW.position + Vector2(x, y) * (VIEW.size.x / DATA.W)


## Top and bottom bars with the caption (big) and its small line.
func _chrome(cap: String, sub: String) -> void:
	var C: Dictionary = ui.C
	ui._r(0, 0, 640, VIEW.position.y, Color("#000000"))
	ui._r(0, VIEW.end.y, 640, 360 - VIEW.end.y, Color("#000000"))
	ui._t("SHOP MODE", 10, 9, C.G, true, false)
	var hint := "ANY KEY: SKIP"
	ui._t(hint, 630 - ui._tw(hint, true), 9, C.mut, true, false)
	ui._tc(cap, 320, VIEW.end.y + 20, C.w, true, true, 2)
	if sub != "":
		ui._tc(sub, 320, VIEW.end.y + 48, C.u, true, false)


func _keycap(x: float, y: float, label: String, down: bool) -> float:
	var w: float = ui._tw(label, true) + 12.0
	var d := 2.0 if down else 0.0
	ui._r(x, y + d, w, 15 - d, ui.K)
	ui._r(x + 1, y + 1 + d, w - 2, 13 - d, ui.C.G if down else Color("#3c4250"))
	ui._t(label, x + 6, y + 4 + d, ui.K if down else ui.C.w, true, false)
	return w


func _draw_menu(anchor: Vector2, row: int, held: int) -> void:
	var w := 180.0
	var rh := 21.0
	var h := rh * 4 + 6
	var x := roundf(anchor.x + 20)
	var y := maxf(VIEW.position.y + 3, roundf(anchor.y - h / 2.0 + 20))
	ui._r(x + 2, y + 2, w, h, Color(0, 0, 0, 0.55))
	ui._r(x - 1, y - 1, w + 2, h + 2, Color("#61bfff"))
	ui._r(x, y, w, h, Color("#101624"))
	for i in MENU_ROWS.size():
		var ry := y + 3 + i * rh
		var cost: int = MENU_ROWS[i][1]
		var ok := cost <= held
		if i == row:
			ui._r(x + 3, ry, w - 6, rh - 1, Color("#2f7bc0"))
			if int(t / 0.25) % 2 == 1:
				ui._r(x + 6, ry + 7, 4, 6, ui.C.G)
		ui._t(MENU_ROWS[i][0], x + 16, ry + 7, ui.C.w if ok else Color("#6e7687"), true, false)
		for k in cost:
			var px := x + w - 15 - k * 11
			ui._r(px, ry + 6, 9, 9, ui.K)
			ui._r(px + 1, ry + 7, 7, 7, Color("#ff963c") if ok else Color("#5a5a64"))


func _draw_title() -> void:
	var C: Dictionary = ui.C
	var age: float = t - float(shots[at].t0)
	ui._tc("SHOP MODE", 320, 120, C.G, true, true, 4 if age > 0.12 else 5)
	if age > 0.5:
		ui._tc("TRADE SHIP PARTS FOR POWER GEAR", 320, 190, C.u, true, false, 2)
	if age > 1.0:
		ui._tc("EVERY CREW GETS ITS OWN", 320, 225, C.mut, true, false)
	var hint := "ANY KEY: SKIP"
	ui._t(hint, 630 - ui._tw(hint, true), 9, C.mut, true, false)


func _draw_menu_shot() -> void:
	var age: float = (t - float(shots[at].t0)) * MENU_SLOW   # on the walk-through's own clock
	var n: int = clampi(int(age * float(DATA.MENU[2])), 0, int(DATA.MENU[1]) - 1)
	_scene(int(DATA.MENU[0]) + n)
	var x: int = DATA.MENU_META[n * 5]
	var head: int = DATA.MENU_META[n * 5 + 1]
	var row: int = DATA.MENU_META[n * 5 + 2]
	var held: int = DATA.MENU_META[n * 5 + 3]
	var flags: int = DATA.MENU_META[n * 5 + 4]
	var anchor := _to_view(x, head)
	if flags & 1:
		_draw_menu(anchor, row, held)
	elif flags & 2:
		var bw: float = ui._tw("R SHOP", true) + 12.0
		ui._r(anchor.x - bw / 2.0 - 1, anchor.y - 27, bw + 2, 17, Color("#61bfff"))
		ui._r(anchor.x - bw / 2.0, anchor.y - 26, bw, 15, Color("#101624"))
		ui._tc("R SHOP", anchor.x, anchor.y - 22, ui.C.G, true, false)
	var open_t: float = DATA.MENU_AT[0]
	var buy: float = DATA.MENU_AT[1]
	var drop: float = DATA.MENU_AT[2]
	var land: float = DATA.MENU_AT[3]
	if age < open_t - 0.05:
		_chrome("GOT PARTS AND NO GEAR? CALL THE SHOP", "")
		var labels := ["BLUE: R", "ORANGE: 2", "VS BOTS: RIGHT CLICK"]
		var wsum := -12.0
		for label: String in labels:
			wsum += ui._tw(label, true) + 24.0
		var kx := roundf(320.0 - wsum / 2.0)
		for k in labels.size():
			kx += _keycap(kx, VIEW.end.y + 46, labels[k], k == 0 and age > open_t - 0.35) + 12.0
	elif age < buy - 0.05:
		_chrome("W / S TO PICK. MORE PARTS, BIGGER GEAR", "GREYED OUT = NOT ENOUGH PARTS. YOU STAND STILL WHILE IT IS OPEN")
	elif age < drop:
		_chrome("R TO BUY. YOUR PARTS GO, THE BAR FILLS", "1 PART 1.5 S    2 PARTS 2.4 S    3 PARTS 3.6 S    GET HIT AND IT STOPS")
	elif age < land + 0.5:
		_chrome("THEN IT DROPS FROM THE SKY: GEAR ON!", "")
	else:
		_chrome("R AGAIN TO USE IT", "ONE PIECE OF GEAR AT A TIME")


func _draw_card() -> void:
	var crew: Array = DATA.CREWS[shots[at].crew]
	var age: float = t - float(shots[at].t0)
	ui._tc(String(crew[0]), 320, 120, Color(String(crew[2])), true, true, 4 if age > 0.12 else 5)
	ui._tc("HAS ITS OWN GEAR", 320, 185, ui.C.w, true, false, 2)
	ui._tc(String(crew[1]), 320, 222, ui.C.u, true, false)
	var hint := "ANY KEY: SKIP"
	ui._t(hint, 630 - ui._tw(hint, true), 9, ui.C.mut, true, false)


func _draw_step() -> void:
	var shot: Dictionary = shots[at]
	var crew: Array = DATA.CREWS[shot.crew]
	var item: Array = crew[3][shot.item]
	var steps: Array = item[2]
	var step: Array = steps[shot.step]
	var age: float = t - float(shot.t0)
	var n: int = mini(int(age * SLOW * float(DATA.STEP_FPS)), int(step[1]) - 1)
	_scene(int(step[0]) + n)
	_chrome(String(step[2]), String(step[3]))
	var col := Color(String(crew[2]))
	# the crew, and where this step is in the item's story
	ui._r(8, VIEW.position.y + 6, ui._tw(String(crew[0]), true) * 2 + 10, 20, Color(0, 0, 0, 0.6))
	ui._t(String(crew[0]), 13, VIEW.position.y + 9, col, true, false, 2)
	var dx := 630.0 - steps.size() * 13.0
	for j in steps.size():
		ui._r(dx + j * 13.0, VIEW.position.y + 8, 10, 10, ui.K)
		ui._r(dx + j * 13.0 + 1, VIEW.position.y + 9, 8, 8, col if j <= int(shot.step) else Color("#323242"))
	# the item's name and price, on a strip at the foot of the scene
	var parts: int = item[0]
	var label := "%s   %d PART%s" % [String(item[1]), parts, "" if parts == 1 else "S"]
	var lw: float = ui._tw(label, true) + parts * 12.0 + 4.0
	var lx := roundf(320.0 - lw / 2.0)
	var ly := VIEW.end.y - 17.0
	ui._r(0, ly - 3, 640, 20, Color(0, 0, 0, 0.75))
	for k in parts:
		ui._r(lx + k * 12.0, ly + 1, 10, 10, ui.K)
		ui._r(lx + k * 12.0 + 1, ly + 2, 8, 8, Color("#ff963c"))
	ui._t(label, lx + parts * 12.0 + 4.0, ly + 2, ui.C.G, true, false)


## Drawn in ArtUI's 640x360 art pixels.
func draw() -> void:
	ui._r(0, 0, 640, 360, Color("#0c0b14"))
	if not active:
		return
	match String(shots[at].kind):
		"title":
			_draw_title()
		"menu":
			_draw_menu_shot()
		"card":
			_draw_card()
		"step":
			_draw_step()
		"end":
			ui._tc("GO GET THOSE PARTS!", 320, 140, ui.C.G, true, true, 3)
			ui._tc("PRESS ANY KEY", 320, 200, ui.C.w if int(t * 3.0) % 2 == 0 else ui.C.mut, true, false)
	if t > total:
		ui._r(0, 0, 640, 360, Color("#05080c", clampf((t - total) / FADE, 0.0, 1.0)))
