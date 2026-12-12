extends RefCounted
## Art for the shop (SHOP mode, gameplay/shop.gd), drawn by the art skin in its art pixels (half the world's). The
## pieces follow the shop thread's mockups (lobang/shop: shop menu, PUFF / ZIP / robot items, mech damage) drawn
## pixel by pixel in code: the menu next to the character, the trade (PUFF's recycler drone, ZIP's UFO beam, the
## robot's chest furnace), the gear on the characters, missiles, the remote's signal, bombs, the energy dome, the
## orbital satellite and its beams, the mech.
## The art skin calls draw_floor() (under everything that stands), list_actors() (depth-sorted with the walls and
## players), draws_player() (a pilot in the mech is drawn as the mech) and draw_top() (over everything).

const OUTL := Color("#0b111a")
const STEEL := Color("#8b9bb0")
const STEEL_D := Color("#4c5a6e")
const STEEL_DD := Color("#1d2b44")
const CYAN := Color("#80edff")
const RED := Color("#e0483f")
const RED_L := Color("#ff7a6e")
const GOLD := Color("#ffcd53")
## The ENERGY DOME's force field (user 12-12: the cyan one was hard to see): magenta, which neither base colour,
## the floor nor the lava uses.
const FIELD := Color("#ff4fd8")
const FIELD_L := Color("#ffc2f3")
const FIELD_D := Color("#7a1a72")
## A padlock, 9 x 11: K outline, W shackle, F body.
const LOCK_PIX := ["..KKKKK..", ".KWWWWWK.", ".KW...WK.", ".KW...WK.", "KKKKKKKKK", "KFFFFFFFK", "KFFFKFFFK",
	"KFFKKKFFK", "KFFFKFFFK", "KFFFFFFFK", "KKKKKKKKK"]
const WHITE := Color("#f5f8ff")
const ORANGE := Color("#ff963c")
const VIOLET := Color("#b07bff")
const DIM := Color("#5b6678")
const CARD := Color("#111925")

var skin: Node2D
var m: Node2D
var shop: LobangShop
var _seen := {}
var _fx: Array[Dictionary] = []


func _init(art_skin: Node2D) -> void:
	skin = art_skin
	m = skin.m
	shop = m.shop
	shop.visible = false
	shop.gear_arrived.connect(func(p: LobangPlayer, gear: String) -> void:
		_fx.append({"kind": "got", "who": p, "gear": gear, "t": skin._clock})
		skin._play("item_get_big", 1.0, -6.0))
	shop.cast_started.connect(func(_p: LobangPlayer, _n: int) -> void: skin._play("item_pop", 0.8, -10.0))
	shop.cast_broken.connect(func(p: LobangPlayer) -> void:
		_fx.append({"kind": "broke", "who": p, "t": skin._clock})
		skin._play("shield_break", 1.2, -8.0))
	shop.menu_opened.connect(func(_p: LobangPlayer) -> void: skin._play("item_pop", 1.3, -10.0))
	shop.gear_denied.connect(func(_p: LobangPlayer) -> void: skin._play("bonk", 1.4, -14.0))
	shop.missile_launched.connect(func(_mi: Dictionary) -> void: skin._play("bang_s", 1.6, -8.0))
	shop.missile_knocked.connect(func(mi: Dictionary) -> void:
		_fx.append({"kind": "spark", "at": mi.pos, "t": skin._clock})
		skin._play("clash", 1.3, -6.0))
	shop.missile_hit.connect(func(_mi: Dictionary, v: LobangPlayer) -> void:
		_fx.append({"kind": "explo", "at": v.position, "t": skin._clock, "size": 1.0, "seed": randi() % 97})
		skin._play("bang_l", 1.1, -4.0))
	# The bomb (approved mockup dave_study/bomb_fx): three fireballs fill the ring, steel shrapnel, two shock rings,
	# a big scorch; whoever it caught is sooty for a while, someone who got out gets a SAFE.
	shop.bomb_blew.connect(func(at: Vector2) -> void:
		var c: float = skin._clock
		var reach := LobangShop.BOMB_RADIUS * 0.42
		_fx.append({"kind": "explo", "at": at, "t": c, "size": 2.0, "seed": randi() % 97})
		_fx.append({"kind": "explo", "at": at + Vector2(-reach, reach * 0.25), "t": c + 0.06, "size": 1.4, "seed": randi() % 97})
		_fx.append({"kind": "explo", "at": at + Vector2(reach, -reach * 0.2), "t": c + 0.11, "size": 1.4, "seed": randi() % 97})
		_fx.append({"kind": "shock", "at": at, "t": c + 0.04})
		_fx.append({"kind": "shock", "at": at, "t": c + 0.16})
		_fx.append({"kind": "shrapnel", "at": at, "t": c, "seed": randi() % 97})
		_fx.append({"kind": "scorch", "at": at, "t": c, "size": 3.0})
		skin._play("bang_l", 0.75, -2.0))
	shop.bomb_done.connect(func(bomb: Dictionary, caught: Array) -> void:
		for who: LobangPlayer in caught:
			_fx.append({"kind": "soot", "who": who, "t": skin._clock})
		for who: LobangPlayer in m.players:
			if who != bomb.owner and not caught.has(who) and who.position.distance_to(bomb.to) < LobangShop.BOMB_RADIUS * 2.0:
				_fx.append({"kind": "safe", "who": who, "t": skin._clock}))
	shop.bomb_clanked.connect(func(_who: LobangPlayer, bomb: Dictionary) -> void:
		_fx.append({"kind": "clank", "at": bomb.to, "t": skin._clock})
		skin._play("hit", 1.7, -6.0))
	shop.claw_thrown.connect(func(_p: LobangPlayer, _c: bool) -> void: skin._play("bang_s", 0.7, -8.0))
	shop.mech_dented.connect(func(p: LobangPlayer, dmg: int) -> void:
		_fx.append({"kind": "dent", "who": p, "dmg": dmg, "t": skin._clock})
		skin._play("hit", 0.7, -6.0))
	shop.mech_wrecked.connect(func(p: LobangPlayer) -> void:
		_fx.append({"kind": "wreck", "at": p.position, "t": skin._clock, "flip": p.facing.x < -0.1})
		skin._play("crumble", 0.8, -4.0))
	shop.gear_lost.connect(func(p: LobangPlayer, gear: String) -> void:
		if gear == "mech":
			_fx.append({"kind": "eject", "at": p.position, "t": skin._clock, "flip": p.facing.x < -0.1}))
	shop.bomb_thrown.connect(func(_b: Dictionary) -> void: skin._play("item_pop", 0.7, -8.0))
	shop.magnet_pulled.connect(func(p: LobangPlayer) -> void:
		_fx.append({"kind": "magnet", "who": p, "t": skin._clock})
		skin._play("perfect_in", 0.6, -8.0))
	shop.strike_landed.connect(func(at: Vector2) -> void:
		_fx.append({"kind": "beam", "at": at, "t": skin._clock})
		_fx.append({"kind": "explo", "at": at, "t": skin._clock, "size": 1.3, "seed": randi() % 97})
		skin._play("bang_l", 0.8, -5.0))
	shop.dome_bounced.connect(func(who: LobangPlayer) -> void:
		_fx.append({"kind": "dome_hit", "at": who.position, "t": skin._clock})
		skin._play("shield_break", 1.6, -10.0))
	shop.gear_used.connect(func(p: LobangPlayer, gear: String) -> void:
		if gear == "dome":
			skin._play("perfect_go", 0.8, -6.0)
		elif gear == "remote":
			skin._play("perfect_in", 1.6, -8.0))


func _p(world: Vector2) -> Vector2:
	return (world * 0.5).round()


func _r(ci: CanvasItem, x: float, y: float, w: float, h: float, c: Color) -> void:
	skin._r(ci, x, y, w, h, c)


## A filled box with a dark outline, corners inclusive like the mockups' PIL rectangles.
func _box(ci: CanvasItem, x0: float, y0: float, x1: float, y1: float, fill: Color, outline := OUTL) -> void:
	var a := minf(x0, x1)
	var b := maxf(x0, x1)
	var c := minf(y0, y1)
	var d := maxf(y0, y1)
	_r(ci, a, c, b - a + 1, d - c + 1, outline)
	_r(ci, a + 1, c + 1, b - a - 1, d - c - 1, fill)


## A box given relative to x with side s (1 = facing right, -1 = mirrored).
func _sb(ci: CanvasItem, x: float, s: float, ax: float, y0: float, bx: float, y1: float, fill: Color, outline := OUTL) -> void:
	_box(ci, x + s * ax, y0, x + s * bx, y1, fill, outline)


func _sr(ci: CanvasItem, x: float, s: float, ax: float, y0: float, bx: float, y1: float, fill: Color) -> void:
	var a := minf(x + s * ax, x + s * bx)
	var b := maxf(x + s * ax, x + s * bx)
	_r(ci, a, y0, b - a + 1, y1 - y0 + 1, fill)


func _px(ci: CanvasItem, x: float, y: float, c: Color) -> void:
	_r(ci, roundf(x), roundf(y), 1, 1, c)


func _team(player: LobangPlayer) -> Dictionary:
	return skin.TEAMS[player.player_number - 1]


## The head of player i in art pixels (over the carried parts), from the skin's last draw.
func _head(i: int) -> Vector2:
	var st: Dictionary = skin._state[i]
	if st.has("over"):
		return st.over
	var player: LobangPlayer = m.players[i]
	return _p(player.position) - Vector2(0, 24 + lift(player))


## How high a jetpack hop has them off the ground (art px): an arc over the hop, the extra time over lava held high.
func lift(player: LobangPlayer) -> float:
	if player.hop_left <= 0.0 or player.hop_time <= 0.0:
		return 0.0
	var u := clampf(1.0 - player.hop_left / player.hop_time, 0.0, 1.0)
	return roundf(JET_LIFT * sin(u * PI)) if player.hop_left < player.hop_time else JET_LIFT

const JET_LIFT := 16.0


func _feet(player: LobangPlayer) -> Vector2:
	var kind: String = skin.SPRITE[player.kind]
	var p := _p(player.position)
	return Vector2(p.x, p.y + (26 - skin.CENTER_ROW[kind]) - lift(player))


# ================================================================ floor

func draw_floor(ci: CanvasItem) -> void:
	if not shop.active:
		return
	var clock: float = skin._clock
	# The energy dome's glow on the floor round the shut base (the field itself is drawn over everything).
	for b in 2:
		if shop.domes[b] > 0.0:
			var r := skin._a(m.banks[b].area_rect()) as Rect2
			for k in 3:
				var g := r.grow(5.0 + k * 3.0)
				_frame(ci, g, 3.0, Color(FIELD, 0.16 - k * 0.04))
	# Orbital strike warnings: a red ring that closes in, a cross in the middle. It follows the other player, then
	# locks (solid, brighter, a lock tick round it); the last one is gold, bigger and never locks.
	for strike in shop.strikes:
		if (strike.at as Vector2) == Vector2.INF or strike.t >= 0.0:
			continue
		var p := _p(strike.at)
		var u := clampf(1.0 + strike.t / LobangShop.STRIKE_WARN, 0.0, 1.0)
		var rr: float = float(strike.get("radius", LobangShop.STRIKE_RADIUS)) * 0.5
		var final: bool = strike.get("final", false)
		var locked: bool = strike.get("locked", false)
		var blink := int(clock * (16.0 if locked or final else 10.0)) % 2 == 0
		var col := (GOLD if blink else ORANGE) if final else (RED if blink else RED_L)
		skin._ring(ci, p, rr, Color(col, 0.95 if locked or final else 0.7))
		if locked or final:
			skin._ring(ci, p, rr - 1.0, Color(col, 0.95))
		skin._ring(ci, p, rr * (1.0 - 0.7 * u) + 1.0, Color(col, 0.6), 0.0, TAU, 3)
		skin._ellipse(ci, p.x, p.y, rr, rr * 0.9, Color(col, 0.10 + (0.2 if locked else 0.12) * u))
		_r(ci, p.x - 3, p.y, 7, 1, col)
		_r(ci, p.x, p.y - 3, 1, 7, col)
		if locked:
			for k in 4:
				var a := k * PI / 2.0 + PI / 4.0
				var q := p + Vector2(cos(a), sin(a)) * (rr + 3.0)
				_r(ci, q.x - 1, q.y - 1, 3, 3, col)
		if final:
			skin._text57(ci, "LOCKED ON", p.x - 22, p.y - rr - 10, col)
	# A bomb about to go: its blast ring on the floor.
	for bomb in shop.bombs:
		if bomb.landed:
			var p := _p(bomb.to)
			var fuse := clampf((bomb.t - LobangShop.BOMB_FLIGHT) / LobangShop.BOMB_FUSE, 0.0, 1.0)
			# The blast range (approved mockup): a red ring that blinks faster as the fuse runs down, a faint red floor
			# inside it, and an inner ring closing in on the bomb.
			var rr := LobangShop.BOMB_RADIUS * 0.5
			var on := int(clock * lerpf(4.0, 18.0, fuse)) % 2 == 0
			skin._ellipse(ci, p.x, p.y, rr, rr, Color(RED, 0.10 + 0.08 * fuse))
			skin._ring(ci, p, rr, Color(RED_L if on else RED, 0.95 if on else 0.6))
			skin._ring(ci, p, rr - 1.0, Color(RED, 0.7 if on else 0.4))
			skin._ring(ci, p, maxf(2.0, rr * (1.0 - fuse)), Color(RED_L, 0.55), 0.0, TAU, 3)
	# Scorch where a beam came down; the hole a mech's victim was dropped into.
	for fx in _fx:
		if fx.kind == "beam" or fx.kind == "scorch":
			var age: float = clock - fx.t
			if age < 5.0:
				var p := _p(fx.at)
				var big: float = fx.get("size", 2.0) if fx.kind == "scorch" else 1.0
				skin._ellipse(ci, p.x, p.y, 14.0 * big, 8.0 * big, Color(0.05, 0.03, 0.04, 0.5 * (1.0 - age / 5.0)))
	for i in 2:
		var st: Dictionary = shop.ps[i]
		if st.face_down > 0.0:
			var f := _feet(m.players[i])
			var a := clampf(st.face_down / 1.0, 0.0, 1.0)
			skin._ellipse(ci, f.x, f.y, 13.0, 5.0, Color(0.03, 0.03, 0.05, 0.7 * a))
			skin._ring(ci, f, 13.0, Color(STEEL_D, 0.6 * a), PI, PI)


func _dash_rect(ci: CanvasItem, r: Rect2, c: Color, phase: int) -> void:
	var x0 := r.position.x
	var y0 := r.position.y
	var x1 := r.end.x
	var y1 := r.end.y
	var k := phase
	for x in range(int(x0), int(x1)):
		if (x + k) % 6 < 3:
			_r(ci, x, y0, 1, 1, c)
			_r(ci, x, y1, 1, 1, c)
	for y in range(int(y0), int(y1)):
		if (y + k) % 6 < 3:
			_r(ci, x0, y, 1, 1, c)
			_r(ci, x1, y, 1, 1, c)


# ================================================================ standing things

func list_actors(ci: CanvasItem, list: Array) -> void:
	if not shop.active:
		return
	for bomb in shop.bombs:
		if bomb.landed:
			list.append([(bomb.to as Vector2).y + 4.0, _draw_bomb.bind(ci, bomb)])
	for missile in shop.missiles:
		if missile.state != "fly":
			list.append([(missile.pos as Vector2).y, _draw_dud.bind(ci, missile)])
	for fx in _fx:
		if fx.kind == "got" and (fx.who as LobangPlayer).kind == LobangCharacters.Kind.BALANCED and skin._clock - fx.t < 0.5:
			list.append([(fx.who as LobangPlayer).position.y + 30.0, _draw_crate_drop.bind(ci, fx)])
		elif fx.kind in ["wreck", "eject"] and skin._clock - fx.t < 1.0:
			list.append([(fx.at as Vector2).y + 20.0, _draw_scrap.bind(ci, fx)])


func _draw_bomb(ci: CanvasItem, bomb: Dictionary) -> void:
	var p := _p(bomb.to)
	var fuse := clampf((bomb.t - LobangShop.BOMB_FLIGHT) / LobangShop.BOMB_FUSE, 0.0, 1.0)
	skin._ellipse(ci, p.x, p.y + 6, 7.0, 2.0, Color(0, 0, 0, 0.35))
	_bomb_sprite(ci, p.x, p.y - 1, true, fuse)
	# A little dial over it that fills red as the fuse burns.
	var d := Vector2(p.x, p.y - 17)
	skin._ellipse(ci, d.x, d.y, 4.5, 4.5, OUTL)
	skin._ellipse(ci, d.x, d.y, 3.5, 3.5, Color("#f5f8ff"))
	var steps := int(ceilf(fuse * 16.0))
	for k in steps:
		var a := -PI / 2.0 + (k + 0.5) * TAU / 16.0
		skin._line(ci, d, d + Vector2(cos(a), sin(a)) * 3.5, RED)


## The robot's scrap bomb: riveted shell, glowing forge seam, a red eye that blinks faster as the fuse runs down,
## a spring fuse with sparks.
func _bomb_sprite(ci: CanvasItem, x: float, y: float, lit: bool, fuse: float) -> void:
	var clock: float = skin._clock
	skin._ellipse(ci, x + 0.5, y + 0.5, 7.5, 6.5, OUTL)
	skin._ellipse(ci, x + 0.5, y + 0.5, 6.5, 5.5, STEEL_DD)
	skin._ellipse(ci, x, y, 5.5, 4.5, STEEL_D)
	var seam := Color("#ffdc78") if lit and int(clock / 0.1) % 2 == 1 else ORANGE
	_r(ci, x - 6, y + 1, 13, 1, seam)
	for rx in [-4, 0, 4]:
		_px(ci, x + rx, y + 3, STEEL)
	var rate := 0.18 - 0.14 * fuse
	var on := not lit or int(clock / maxf(0.03, rate)) % 2 == 0
	_box(ci, x + 1, y - 3, x + 4, y - 1, Color("#ff3c32") if on else Color("#5a1414"))
	for k in 3:
		_px(ci, x + 3 + k, y - 7 - k, Color("#c8b48c"))
		_px(ci, x + 4 + k, y - 7 - k, Color("#786450"))
	if lit:
		var sx := x + 6
		var sy := y - 10
		_px(ci, sx, sy, WHITE)
		for k in 4:
			var a := clock * 23.0 + k * 1.7
			var rr := 2 + (k + int(clock / 0.05)) % 3
			_px(ci, sx + rr * cos(a), sy + rr * sin(a), GOLD if k % 2 == 1 else RED_L)


func _draw_dud(ci: CanvasItem, missile: Dictionary) -> void:
	var p := _p(missile.pos)
	var t: float = missile.t
	var fade := clampf(1.2 - t, 0.0, 1.0)
	var hop := absf(sin(t * 9.0)) * 6.0 * maxf(0.0, 1.0 - t * 1.5)
	var ang := t * 14.0 * maxf(0.0, 1.0 - t)
	_missile_sprite(ci, p - Vector2(0, hop), Vector2.from_angle(ang), Color(DIM, fade), false)
	if t < 0.6 and int(skin._clock * 20.0) % 2 == 0:
		_px(ci, p.x + 3, p.y - hop - 3, Color(CYAN, fade))
		_px(ci, p.x - 2, p.y - hop - 4, Color(WHITE, fade))


func _draw_crate_drop(ci: CanvasItem, fx: Dictionary) -> void:
	var who: LobangPlayer = fx.who
	var u := clampf((skin._clock - fx.t) / 0.25, 0.0, 1.0)
	var f := _feet(who) + Vector2(12, 0)
	var y := lerpf(f.y - 60.0, f.y, u * u)
	if u < 1.0:
		_draw_chute(ci, f.x, y - 8, 8.0)
	_box(ci, f.x - 5, y - 8, f.x + 5, y, STEEL)
	_r(ci, f.x - 4, y - 5, 9, 2, _team(who).M)
	_r(ci, f.x - 1, y - 7, 3, 7, GOLD)
	if u >= 1.0:
		var d := clampf((skin._clock - fx.t - 0.25) / 0.25, 0.0, 1.0)
		for k in 4:
			skin._ellipse(ci, f.x - 9 + k * 6, y - 1 - d * 3, 2.0 - d, 1.5 - d, Color(0.8, 0.75, 0.8, 0.7 * (1.0 - d)))


func _draw_chute(ci: CanvasItem, x: float, y: float, w: float) -> void:
	skin._ellipse(ci, x, y - 6, w, 5.0, OUTL)
	skin._ellipse(ci, x, y - 6, w - 1, 4.0, WHITE)
	_r(ci, x - w, y - 6, w * 2 + 1, 6, Color(0, 0, 0, 0))
	for k in 3:
		skin._line(ci, Vector2(x - w + k * w, y - 6), Vector2(x - 4 + k * 4, y + 6), Color("#c8d2e1"))


func _draw_scrap(ci: CanvasItem, fx: Dictionary) -> void:
	var u := clampf((skin._clock - fx.t) / 1.0, 0.0, 1.0)
	var p := _p(fx.at)
	var pieces := [[-12, -30, -30, 18], [8, -34, 25, 22], [0, -20, 10, 30], [-6, -10, -20, 26], [14, -14, 34, 16], [-16, -24, -38, 12]]
	if fx.kind == "eject":
		pieces = pieces.slice(0, 3)
	for pc in pieces:
		var xx: float = p.x + pc[0] * 0.6 + pc[2] * u
		var yy: float = minf(p.y + 8 + pc[1] * 0.6 - (pc[3] * u - 40.0 * u * u), p.y + 6)
		_box(ci, xx, yy, xx + 4, yy + 3, STEEL if int(pc[0]) % 4 != 0 else STEEL_D)
	if fx.kind == "wreck" and u < 0.4:
		var rr := 6.0 + u * 40.0
		skin._ring(ci, p - Vector2(0, 12), rr, GOLD)
		skin._ellipse(ci, p.x, p.y - 12, rr * 0.6, rr * 0.6, Color(1.0, 0.9, 0.6, 0.8 * (1.0 - u / 0.4)))


# ================================================================ the mech

## A pilot in the mech: the mech is drawn in place of the character (the shop mockup's mech2: hook claw on the far
## arm, iron fist on the near one, a red core in the back that pulses, the pilot behind the cockpit glass).
func draws_player(ci: CanvasItem, i: int) -> bool:
	if not shop.active or not shop.in_mech(m.players[i]):
		return false
	var player: LobangPlayer = m.players[i]
	var st: Dictionary = shop.ps[i]
	var clock: float = skin._clock
	var tm := _team(player)
	var p := _p(player.position)
	var g := p.y + 12.0
	var s := -1.0 if player.facing.x < -0.1 else 1.0
	var x := p.x
	var since_dent: float = 9.0
	for fx in _fx:
		if fx.kind == "dent" and fx.who == player:
			since_dent = minf(since_dent, clock - fx.t)
	if since_dent < 0.15:
		x += 1.0 if int(clock * 40.0) % 2 == 0 else -1.0
	skin._ellipse(ci, x + 0.5, g + 0.5, 15.0, 2.5, Color(0, 0, 0, 0.35))
	var walking := player.velocity.length() > 10.0
	var step := int(clock * 6.0) % 2 if walking else 0
	# Claw arm (far side): out along the facing while the claw flies.
	var claw_age: float = shop.clock - float(st.claw_t)  # shop time, not the skin clock
	var reach := 0.0
	if claw_age < LobangShop.CLAW_SHOW:
		var u := claw_age / LobangShop.CLAW_SHOW
		reach = sin(u * PI) * LobangShop.CLAW_REACH * 0.5
	var cdir: Vector2 = st.claw_dir if claw_age < LobangShop.CLAW_SHOW else Vector2(s, 0)
	var shoulder := Vector2(x + s * 14.0, g - 34.0)
	var hook := shoulder + Vector2(s * 4.0, 0) + cdir * reach
	if reach > 0.5:
		var n := maxi(1, int(shoulder.distance_to(hook) / 3.0))
		for k in n:
			var q := shoulder.lerp(hook, float(k) / n).round()
			_r(ci, q.x, q.y, 2, 2, GOLD if k % 2 == 1 else STEEL_D)
	_sb(ci, x, s, 6, g - 38, 14, g - 31, STEEL_DD)
	_box(ci, hook.x - 2, hook.y - 2, hook.x + 3, hook.y + 2, STEEL_D)
	var hs := s if reach <= 0.5 else signf(cdir.x if absf(cdir.x) > 0.1 else s)
	skin._line(ci, hook + Vector2(hs * 3, -2), hook + Vector2(hs * 7, -5), GOLD)
	skin._line(ci, hook + Vector2(hs * 7, -5), hook + Vector2(hs * 8, -2), GOLD)
	skin._line(ci, hook + Vector2(hs * 3, 2), hook + Vector2(hs * 7, 5), GOLD)
	skin._line(ci, hook + Vector2(hs * 7, 5), hook + Vector2(hs * 8, 2), GOLD)
	# Legs.
	for k in 2:
		var lx: float = [-9.0, 2.0][k]
		var lift := 1.0 if walking and step == k else 0.0
		_sb(ci, x, s, lx, g - 12 - lift, lx + 6, g - 2 - lift, STEEL_D)
		_sb(ci, x, s, lx - 1, g - 3 - lift, lx + 8, g - lift, STEEL_DD)
	_sb(ci, x, s, -11, g - 15, 10, g - 11, STEEL_DD)
	# Torso, team stripe, cockpit with the pilot.
	_sb(ci, x, s, -14, g - 38, 12, g - 14, STEEL)
	_sr(ci, x, s, -13, g - 22, 11, g - 20, tm.D)
	_sr(ci, x, s, -13, g - 37, 11, g - 36, Color("#c8d2e1"))
	_sb(ci, x, s, -3, g - 34, 9, g - 25, Color("#142846"))
	_sr(ci, x, s, -1, g - 31, 7, g - 27, tm.L)
	_sr(ci, x, s, 0, g - 30, 6, g - 28, STEEL_DD)
	_px(ci, x + s * 5, g - 30, WHITE)
	# Back core: the weak spot (red, pulsing).
	var pulse := 0.5 + 0.5 * sin(clock * 9.0)
	_sb(ci, x, s, -18, g - 32, -14, g - 20, STEEL_DD)
	_sr(ci, x, s, -17, g - 30, -15, g - 22, RED_L if pulse > 0.5 else RED)
	for k in 3:
		_px(ci, x + s * -12, g - 34 + k * 2, OUTL)
	# Iron fist (near side).
	var fist := 0.0
	if claw_age < LobangShop.CLAW_LAG:
		fist = -0.6 * sin(clampf(claw_age / LobangShop.CLAW_LAG, 0.0, 1.0) * PI)
	var fx := 12.0 + 8.0 + 6.0 * fist
	_sb(ci, x, s, 8, g - 24, fx, g - 18, STEEL_D)
	_sb(ci, x, s, fx, g - 27, fx + 9, g - 15, STEEL)
	for k in 3:
		_sr(ci, x, s, fx + 7, g - 26 + k * 4, fx + 8, g - 24 + k * 4, GOLD)
	# Steam after a swing.
	if claw_age < LobangShop.CLAW_LAG + 0.3 and claw_age > 0.2:
		for k in 3:
			var sy := g - 40 - fmod(clock * 30.0 + k * 5.0, 14.0)
			skin._ellipse(ci, x + s * (-14 + k * 4), sy, 2.0, 1.5, Color(0.86, 0.88, 0.92, 0.65))
	# Armour pips over the head.
	var hp: int = st.hp
	var flash := since_dent < 0.4 and int(clock * 16.0) % 2 == 0
	var px0 := x - 17.0
	for k in LobangShop.MECH_HP:
		var on := k < hp
		_box(ci, px0 + k * 6, g - 46, px0 + k * 6 + 4, g - 43, (WHITE if flash else Color("#7de36b")) if on else STEEL_DD)
	# Parts it carries ride on its shoulders.
	for k in player.inventory.size():
		var loot: Object = player.inventory[k]
		skin._frame(ci, skin._part_name(loot, k), 0, Vector2(x - 8 + s * (k - 1) * 8, g - 64 - k * 3))
	var state: Dictionary = skin._state[i]
	state.over = Vector2(x, g - 66 - player.inventory.size() * 3)
	state.sprite = {"name": "", "index": 0, "top": Vector2(x - 16, g - 40), "flip": s < 0.0, "key": player.position.y + player.body_radius}
	if since_dent < 0.3:
		for k in 5:
			var a := k * 1.3 + since_dent * 9.0
			var rr := 4.0 + since_dent * 40.0
			_px(ci, x + s * 6 + rr * cos(a), g - 26 + rr * sin(a), GOLD if k % 2 == 0 else WHITE)
	return true


# ================================================================ over everything

func draw_top(ci: CanvasItem) -> void:
	if not shop.active:
		return
	var clock: float = skin._clock
	for k in range(_fx.size() - 1, -1, -1):
		if clock - _fx[k].t > 6.0:
			_fx.remove_at(k)
	_draw_domes(ci)
	for i in 2:
		_draw_gear(ci, i)
		_draw_trade(ci, i)
	for missile in shop.missiles:
		if missile.state == "fly":
			_draw_missile(ci, missile)
	for bolt in shop.bolts:
		_draw_bolt(ci, bolt)
	for bomb in shop.bombs:
		if not bomb.landed:
			_draw_bomb_flight(ci, bomb)
	_draw_orbital(ci)
	_draw_fx(ci)
	# Every key hint first, then the menus, so an open menu is never covered by the other player's hint.
	for i in 2:
		_draw_hint(ci, i)
	for i in 2:
		_draw_menu(ci, i)


# ---- the menu

func _draw_menu(ci: CanvasItem, i: int) -> void:
	var player: LobangPlayer = m.players[i]
	var st: Dictionary = shop.ps[i]
	if not st.menu:
		return
	var tm := _team(player)
	var head := _head(i)
	var list: Array = shop.gear_list(player)
	var keys := _keys(player)
	var hint := "%s SELECT  %s BUY" % [keys[0], keys[1]]
	var w := maxf(104.0, float(skin._text57_w(hint)) + 8.0)
	var rh := 12.0
	var h := 4.0 * rh + 18.0
	var x := head.x + 14.0
	var view := skin._a(m.arena.floor_rect) as Rect2
	if x + w > view.end.x:
		x = head.x - 14.0 - w
	var y := clampf(head.y - 10.0, view.position.y + 2.0, view.end.y - h - 2.0)
	_r(ci, x + 2, y + 2, w, h, Color(0, 0, 0, 0.45))
	_r(ci, x - 1, y - 1, w + 2, h + 2, tm.L)
	_r(ci, x, y, w, h, CARD)
	_r(ci, x, y, w, 1, Color("#3a4d6a"))
	for k in 4:
		var ry := y + 3.0 + k * rh
		var sel: bool = k == st.sel
		var cost := k + 1
		var can: bool = k == 3 or player.inventory.size() >= cost
		if sel:
			_r(ci, x + 2, ry - 1, w - 4, rh - 1, tm.M if can else STEEL_D)
			skin._text57(ci, "▶", x + 3, ry + 1, OUTL)
		var label: String = "CANCEL" if k == 3 else LobangShop.NAMES[list[k]]
		var tc := OUTL if sel else (WHITE if can else DIM)
		skin._text57(ci, label, x + 11, ry + 1, tc)
		if k < 3:
			for c in cost:
				var cx := x + w - 8.0 - (cost - 1 - c) * 6.0
				_box(ci, cx, ry + 2, cx + 4, ry + 6, (GOLD if not sel else Color("#fff0b0")) if can else STEEL_DD)
	skin._text57(ci, hint, x + 4, y + h - 10, Color("#93a4b8"))
	if not can_afford(player, st.sel) and int(clock_ms() / 120) % 2 == 0 and shop.clock - float(st.deny_t) < 0.6:
		skin._text57(ci, "NOT ENOUGH PARTS", x + 4, y + h + 3, RED_L)


func can_afford(player: LobangPlayer, sel: int) -> bool:
	return sel >= 3 or player.inventory.size() >= sel + 1


func clock_ms() -> int:
	return int(skin._clock * 1000.0)


## [up/down, buy, use] key names for the hints.
func _keys(player: LobangPlayer) -> Array:
	if player.mouse_controls:
		return ["W/S", "R-CLICK", "R-CLICK"]
	if player.player_number == 1:
		return ["W/S", "R", "R"]
	return ["↑/↓", "2", "2"]


## Carrying parts with no gear: "R SHOP" over the head (humans only); gear that the key fires: "R USE".
func _draw_hint(ci: CanvasItem, i: int) -> void:
	var player: LobangPlayer = m.players[i]
	if player.is_bot or shop.cg_on():
		return
	var st: Dictionary = shop.ps[i]
	if shop.clock - float(st.got_t) < 1.3:
		return  # "+ GEAR NAME" floats up here first
	var word := ""
	if shop.can_shop(player):
		word = "SHOP"
	elif st.gear != "" and LobangShop.ACTIVE.has(st.gear) and not (st.gear == "missile" and st.cool > 0.0):
		word = "EXIT" if st.gear == "mech" else "USE"
	if word == "":
		return
	var head := _head(i)
	var key: String = _keys(player)[1]
	var kw: float = float(skin._text57_w(key) + 4)
	var ww: float = float(skin._text57_w(word))
	var total := kw + 3.0 + ww
	var x := roundf(head.x - total * 0.5)
	var y := head.y - 13.0 + roundf(sin(skin._clock * 4.0) * 0.6)
	_r(ci, x - 2, y - 2, total + 4, 13, Color(OUTL, 0.75))
	_r(ci, x, y, kw, 9, Color("#33435a"))
	_r(ci, x, y, kw, 1, Color("#4a5d78"))
	skin._text57(ci, key, x + 2, y + 1, WHITE)
	skin._text57(ci, word, x + kw + 3, y + 1, GOLD if word == "SHOP" else _team(player).L)


# ---- the trade

func _draw_trade(ci: CanvasItem, i: int) -> void:
	var player: LobangPlayer = m.players[i]
	var st: Dictionary = shop.ps[i]
	var cast: Dictionary = st.cast
	if cast.is_empty():
		return
	var clock: float = skin._clock
	var head := _head(i)
	var f := _feet(player)
	var u: float = cast.t / cast.total
	var n: int = cast.tier
	# The bar: one cell per part.
	var bw := 6 * n + (n - 1)
	var bx := roundf(head.x - bw * 0.5)
	var by := head.y - 8.0
	for k in n:
		var sx := bx + k * 7
		_box(ci, sx, by, sx + 5, by + 3, Color("#141c28"))
		var fill := clampf(u * n - k, 0.0, 1.0)
		if fill > 0.0:
			_r(ci, sx + 1, by + 1, roundf(4 * fill) + 1, 2, CYAN)
	match player.kind:
		LobangCharacters.Kind.BALANCED:
			# The recycler drone flies in, hovers by the head and sucks the parts up one by one.
			var arrive := clampf(cast.t / 0.5, 0.0, 1.0)
			var dx := lerpf(head.x - 60.0, head.x + 16.0, arrive * arrive * (3.0 - 2.0 * arrive))
			var dy := lerpf(head.y - 50.0, head.y - 4.0, arrive)
			_drone(ci, dx, dy)
			if arrive >= 1.0:
				for k in 4:
					_px(ci, lerpf(head.x, dx, k / 3.0), lerpf(head.y + 4.0, dy + 5.0, k / 3.0), CYAN)
		LobangCharacters.Kind.AGILE:
			# The UFO hovers overhead and beams the parts up.
			var arrive := clampf(cast.t / 0.4, 0.0, 1.0)
			var ux := head.x
			var uy := lerpf(head.y - 70.0, head.y - 26.0, arrive)
			_beam_cone(ci, ux, uy + 3.0, f.y, 6.0, 13.0, arrive)
			_ufo(ci, ux, uy)
		LobangCharacters.Kind.HEAVY:
			# The chest furnace glows, sparks fly with each hammer blow.
			var k := int(clock / 0.08) % 3
			var c := Vector2(f.x, f.y - 14.0)
			_box(ci, c.x - 4, c.y - 3, c.x + 3, c.y + 2, Color(1.0, (120 + 40 * k) / 255.0, 40 / 255.0))
			if int(clock / 0.16) % 2 == 1:
				for j in 2:
					_px(ci, c.x - 6 + j * 13 + k, c.y - 6 - k * 2, GOLD)
				skin._text(ci, "*", c.x + 9, c.y - 16, GOLD)


func _drone(ci: CanvasItem, x: float, y: float) -> void:
	_box(ci, x - 6, y - 2, x + 6, y + 3, STEEL)
	_r(ci, x - 5, y + 1, 11, 2, STEEL_D)
	_r(ci, x + 3, y, 2, 1, CYAN)
	_box(ci, x - 2, y + 3, x + 2, y + 5, STEEL_DD)
	var spin := int(skin._clock / 0.08) % 2
	for rx in [x - 5, x + 5]:
		_r(ci, rx, y - 4, 1, 2, OUTL)
		var half := 4 if spin == 1 else 2
		_r(ci, rx - half, y - 5, half * 2 + 1, 1, Color("#c8d2e1"))


func _ufo(ci: CanvasItem, x: float, y: float) -> void:
	skin._ellipse(ci, x + 0.5, y + 0.5, 13.5, 4.5, OUTL)
	skin._ellipse(ci, x + 0.5, y + 0.5, 12.5, 3.5, STEEL)
	skin._ellipse(ci, x + 0.5, y - 3.0, 6.5, 4.5, OUTL)
	skin._ellipse(ci, x + 0.5, y - 3.0, 5.5, 3.5, CYAN)
	for k in 5:
		var on := (int(skin._clock / 0.12) + k) % 3 == 0
		_px(ci, x - 10 + k * 5, y + 2, GOLD if on else STEEL_D)


func _beam_cone(ci: CanvasItem, x: float, y_top: float, y_bot: float, w_top: float, w_bot: float, a: float) -> void:
	var k := int(skin._clock / 0.1) % 2
	for y in range(int(y_top), int(y_bot) + 1):
		var u := (y - y_top) / maxf(1.0, y_bot - y_top)
		var w := lerpf(w_top, w_bot, u)
		_r(ci, x - w, y, w * 2 + 1, 1, Color(CYAN, (0.28 + 0.08 * k) * a))
	for j in 3:
		var yy := y_top + fmod(skin._clock * 40.0 + j * 9.0, maxf(1.0, y_bot - y_top))
		var ww := lerpf(w_top, w_bot, (yy - y_top) / maxf(1.0, y_bot - y_top))
		_r(ci, x - ww, yy, ww * 2 + 1, 1, Color(0.8, 1.0, 1.0, 0.45 * a))


# ---- gear on the characters

func _draw_gear(ci: CanvasItem, i: int) -> void:
	var player: LobangPlayer = m.players[i]
	var st: Dictionary = shop.ps[i]
	var clock: float = skin._clock
	var f := _feet(player)
	var s := -1.0 if player.facing.x < -0.1 else 1.0
	var head := _head(i)
	# Limping after a missile: a bandage and a plaster.
	if player.hurt_left > 0.0:
		var hy := f.y - 22.0
		_r(ci, f.x - 3, hy, 7, 2, WHITE)
		_r(ci, f.x - 1, hy - 1, 2, 4, WHITE)
		_px(ci, f.x, hy, RED)
		if int(clock * 2.0) % 2 == 0:
			skin._text(ci, "%d" % ceili(player.hurt_left), f.x + 8, hy - 2, Color(RED_L, 0.8))
	# Controls reversed: arrows going round and a question mark.
	if player.reverse_left > 0.0:
		var a := clock * 6.0
		for k in 2:
			var q := Vector2(head.x, head.y - 4) + Vector2.from_angle(a + k * PI) * Vector2(9, 3)
			skin._text57(ci, "↻", q.x - 2, q.y - 3, VIOLET)
		skin._text57(ci, "?", head.x - 1, head.y - 14 + roundf(sin(clock * 8.0)), Color("#dcbeff"))
	match st.gear:
		"missile":
			# The launcher on the shoulder; red-hot and smoking with a no-entry sign while it cools down.
			var y := f.y - 2.0
			var hot: float = clampf(st.cool / LobangShop.MISSILE_GAP, 0.0, 1.0)
			_sb(ci, f.x, s, -6, y - 16, 12, y - 10, STEEL_D.lerp(RED, hot * 0.8))
			_sr(ci, f.x, s, -4, y - 15, 10, y - 11, Color("#283246"))
			_sb(ci, f.x, s, 11, y - 17, 14, y - 9, RED)
			for k in int(st.ammo):
				_px(ci, f.x + s * (k * 3 - 2), y - 13, WHITE)
			if st.cool > 0.0:
				for k in 3:
					var sy := y - 20 - fmod(clock * 20.0 + k * 4.0, 10.0)
					skin._ellipse(ci, f.x + s * (12 + k), sy, 1.5, 1.0, Color(0.7, 0.7, 0.75, 0.6))
				var c := Vector2(head.x, head.y - 6)
				skin._ring(ci, c, 5.0, Color(RED, 0.9))
				skin._line(ci, c + Vector2(-3, 3), c + Vector2(3, -3), RED)
				skin._ring(ci, c, 7.0, Color(WHITE, 0.8), -PI / 2.0, TAU * hot)
		"jetpack":
			# Two tanks on the back; while hopping, long flames and a shadow left on the ground. Pips: hops left.
			var y := f.y
			var hopping := player.hop_left > 0.0
			for k in [0.0, 3.0]:
				_sb(ci, f.x, -s, 10 - k, y - 17, 8 - k, y - 10, STEEL)
				_px(ci, f.x - s * (9 - k), y - 16, RED)
				if hopping or player.velocity.length() > 10.0:
					var nlen := 2 + int(clock / 0.06) % 3 + (6 if hopping else 0)
					_r(ci, f.x - s * (9 - k), y - 9, 1, nlen, GOLD)
					_r(ci, f.x - s * (9 - k), y - 9 + nlen, 1, 2 if hopping else 1, ORANGE)
			if hopping:
				var g := _feet(player).y + lift(player)
				var sh := 7.0 - lift(player) * 0.2
				skin._ellipse(ci, f.x, g, sh, 2.0, Color(0, 0, 0, 0.35))
				for k in 3:
					var py := g - 1.0 - fmod(clock * 30.0 + k * 3.0, 8.0)
					skin._ellipse(ci, f.x - s * (6 + k * 2), py, 2.0, 1.2, Color(0.75, 0.72, 0.8, 0.35))
			for k in LobangShop.JET_USES:
				_box(ci, f.x - 8 + k * 6, f.y + 4, f.x - 5 + k * 6, f.y + 6, GOLD if k < int(st.uses) else STEEL_DD)
		"core":
			# A crackling cyan aura; no countdown (the core lasts until ZIP falls in the lava, user 12-12).
			var p := Vector2(f.x, f.y - 10)
			var rr := 9.0 + sin(clock * 10.0)
			skin._ring(ci, p, rr, Color(CYAN, 0.55), clock * 4.0, TAU * 0.6, 2)
			for k in 3:
				var a := clock * 7.0 + k * TAU / 3.0
				_px(ci, p.x + cos(a) * (rr + 1), p.y + sin(a) * (rr + 1), WHITE)
		"dome", "remote", "magnet", "orbital", "bomb":
			# Held up beside the head, bobbing, until it is used.
			var q := Vector2(head.x + s * 10.0, head.y - 4.0 + roundf(sin(clock * 5.0)))
			match st.gear:
				"remote":
					_box(ci, q.x, q.y - 7, q.x + 5, q.y, STEEL_D)
					_r(ci, q.x + 1, q.y - 11, 1, 4, OUTL)
					_px(ci, q.x + 1, q.y - 12, RED_L)
					_r(ci, q.x + 2, q.y - 5, 3, 3, RED)
				"dome":
					skin._ellipse(ci, q.x, q.y - 3, 5.0, 4.0, Color(FIELD, 0.6))
					skin._ring(ci, Vector2(q.x, q.y - 3), 5.0, FIELD_L, PI, PI)
					_r(ci, q.x - 5, q.y - 1, 11, 2, STEEL)
				"magnet":
					skin._ring(ci, Vector2(q.x, q.y - 3), 5.0, RED, PI * 0.5, PI)
					skin._ring(ci, Vector2(q.x, q.y - 3), 4.0, RED, PI * 0.5, PI)
					_r(ci, q.x, q.y - 9, 4, 2, WHITE)
					_r(ci, q.x, q.y + 1, 4, 2, WHITE)
				"orbital":
					_sat(ci, q.x, q.y - 4)
				"bomb":
					_bomb_sprite(ci, q.x, q.y - 4, false, 0.0)


func _sat(ci: CanvasItem, x: float, y: float) -> void:
	_box(ci, x - 3, y - 3, x + 3, y + 3, STEEL)
	for sx in [-1.0, 1.0]:
		_box(ci, x + sx * 4, y - 2, x + sx * 12, y + 2, Color("#2f7bc0"))
	_px(ci, x, y + 4, RED_L if int(skin._clock / 0.1) % 2 == 0 else RED)


# ---- missiles, the remote's signal, bombs in the air

func _draw_missile(ci: CanvasItem, missile: Dictionary) -> void:
	var p := _p(missile.pos)
	var dir: Vector2 = (missile.vel as Vector2).normalized()
	var trail: Array = missile.trail
	for k in trail.size():
		var q := _p(trail[k])
		_px(ci, q.x, q.y, Color(GOLD if k < 3 else Color("#a0a0b4"), 0.8 - k * 0.09))
	_missile_sprite(ci, p, dir, WHITE, true)
	# The ring round its target: BANG while the missile is inside it.
	var target: LobangPlayer = missile.target
	var d: float = (missile.pos as Vector2).distance_to(target.position)
	if d < 200.0:
		var c := _p(target.position)
		var rr := (LobangShop.MISSILE_RING + target.body_radius) * 0.5
		var inside := d <= LobangShop.MISSILE_RING + target.body_radius
		skin._ring(ci, c, rr, Color(GOLD if inside else RED_L, 0.9), skin._clock * 3.0, TAU, 0 if inside else 3)
		var hd := _head(target.player_number - 1)
		skin._text57(ci, "!", hd.x - 1, hd.y - 12 + roundf(sin(skin._clock * 14.0)), RED_L if not inside else GOLD)
		if inside and not target.is_bot:
			var key := "CLICK" if target.mouse_controls else ("E" if target.player_number == 1 else "1")
			skin._text57(ci, "BANG " + key + "!", c.x + rr + 3, c.y - 3, GOLD)


func _missile_sprite(ci: CanvasItem, p: Vector2, dir: Vector2, body: Color, flame: bool) -> void:
	var pts := PackedVector2Array()
	for q in [Vector2(5, 0), Vector2(2, -2), Vector2(-4, -2), Vector2(-4, 2), Vector2(2, 2)]:
		pts.append(p + Vector2(q.x * dir.x - q.y * dir.y, q.x * dir.y + q.y * dir.x))
	var outline := pts.duplicate()
	ci.draw_colored_polygon(pts, body)
	outline.append(pts[0])
	ci.draw_polyline(outline, OUTL, 1.0)
	_px(ci, p.x + 3 * dir.x, p.y + 3 * dir.y, RED if body == WHITE else STEEL_DD)
	if flame:
		var n := 2 + int(skin._clock / 0.08) % 2
		for k in range(1, n + 2):
			_px(ci, p.x - (4 + k) * dir.x, p.y - (4 + k) * dir.y, GOLD if k < 3 else ORANGE)


func _draw_bolt(ci: CanvasItem, bolt: Dictionary) -> void:
	var owner: LobangPlayer = bolt.owner
	var a := _p(owner.position) - Vector2(0, 12)
	var b := _p(bolt.pos)
	for k in 5:
		var u := fmod(skin._clock * 2.5 + k / 5.0, 1.0)
		var q := a.lerp(b, u)
		var dir := (b - a).normalized()
		for j in range(-3, 4):
			var side := dir.orthogonal() * j
			var bend := dir * (3.0 - absf(j)) * 0.8
			_px(ci, q.x + side.x + bend.x, q.y + side.y + bend.y, Color(VIOLET, 0.9))
	skin._ellipse(ci, b.x, b.y, 3.0, 3.0, Color(VIOLET, 0.7))
	_px(ci, b.x, b.y, WHITE)


func _draw_bomb_flight(ci: CanvasItem, bomb: Dictionary) -> void:
	var u := clampf(bomb.t / LobangShop.BOMB_FLIGHT, 0.0, 1.0)
	var p := _p(shop.bomb_pos(bomb))
	var lift := sin(u * PI) * 24.0
	skin._ellipse(ci, p.x, p.y + 6, 6.0, 2.0, Color(0, 0, 0, 0.3))
	_bomb_sprite(ci, p.x, p.y - 1 - lift, true, 0.0)


# ---- the dome, the satellite, beams, one-off effects

func _draw_domes(ci: CanvasItem) -> void:
	var clock: float = skin._clock
	for b in 2:
		var left: float = shop.domes[b]
		if left <= 0.0:
			continue
		var full := skin._a(m.banks[b].area_rect()).grow(2.0) as Rect2
		# It drops in from the top over DROP s (shop time), then holds; it blinks for its last 2 s.
		var age := LobangShop.DOME_TIME - left
		var drop := clampf(age / 0.35, 0.0, 1.0)
		var r := Rect2(full.position, Vector2(full.size.x, roundf(full.size.y * drop)))
		if left < 2.0 and int(clock * 8.0) % 2 == 1:
			_frame(ci, full, 1.0, Color(FIELD, 0.5))
			continue
		var pulse := 0.5 + 0.5 * sin(clock * 6.0)
		# A strong tint over the whole base.
		_r(ci, r.position.x, r.position.y, r.size.x, r.size.y, Color(FIELD, 0.24 + 0.06 * pulse))
		# Hex cells: rows of short bars, every other row shifted, a bright band sweeping down through them.
		var scan := fmod(clock * 70.0, full.size.y + 40.0) - 20.0
		var y := r.position.y + 3.0
		var row := 0
		while y < r.end.y - 2.0:
			var x := r.position.x + 2.0 + (4.0 if row % 2 == 1 else 0.0)
			var near := clampf(1.0 - absf(y - r.position.y - scan) / 18.0, 0.0, 1.0)
			var cell := Color(FIELD_L, 0.32 + 0.5 * near)
			while x < r.end.x - 3.0:
				_r(ci, x, y, 3, 1, cell)
				x += 8.0
			y += 4.0
			row += 1
		if drop >= 1.0 and scan > 0.0 and scan < full.size.y:
			_r(ci, full.position.x, full.position.y + scan, full.size.x, 1, Color(WHITE, 0.55))
		# The rim: dark outside, a thick bright band that pulses, white corners.
		_frame(ci, r.grow(1.0), 1.0, Color(FIELD_D, 0.95))
		_frame(ci, r, 2.0, FIELD.lerp(WHITE, 0.35 * pulse))
		var c := 5.0 + roundf(pulse)
		for corner in [r.position, Vector2(r.end.x - c, r.position.y), Vector2(r.position.x, r.end.y - 2.0), Vector2(r.end.x - c, r.end.y - 2.0)]:
			_r(ci, corner.x, corner.y, c, 2, WHITE)
		for corner in [r.position, Vector2(r.end.x - 2.0, r.position.y), Vector2(r.position.x, r.end.y - c), Vector2(r.end.x - 2.0, r.end.y - c)]:
			_r(ci, corner.x, corner.y, 2, c, WHITE)
		if drop < 1.0:
			# The leading edge of the field as it comes down.
			_r(ci, r.position.x - 2.0, r.end.y - 1.0, r.size.x + 4.0, 2, WHITE)
			continue
		# A big padlock in the middle with LOCKED over it and the seconds left under it. On a short, wide
		# home (the default map's homes sit side by side in the middle) the three go in a row instead, so
		# nothing spills out of the field.
		var mid := full.get_center() + Vector2(0.0, roundf(sin(clock * 3.0)))
		var k := 2.0
		var word := "LOCKED"
		var ww: float = skin._text57_w(word)
		var num := "%d" % ceili(left)
		var nw: float = skin._text57_w(num, 2)
		var tall := full.size.y >= 64.0
		var lx := roundf(mid.x - 4.5 * k)
		var ly := roundf(mid.y - 5.5 * k)
		if not tall:
			var gw := 9.0 * k + 6.0 + maxf(ww, nw)
			lx = roundf(mid.x - gw * 0.5)
		_r(ci, lx - 2, ly - 2, 9 * k + 4, 11 * k + 4, Color(FIELD_D, 0.55))
		for j in LOCK_PIX.size():
			var line: String = LOCK_PIX[j]
			for i in line.length():
				var ch := line[i]
				if ch == ".":
					continue
				var col: Color = OUTL if ch == "K" else (WHITE if ch == "W" else FIELD.lerp(WHITE, 0.25 * pulse))
				_r(ci, lx + i * k, ly + j * k, k, k, col)
		if not tall:
			var tx := lx + 9.0 * k + 6.0
			skin._text57(ci, word, tx + 1, ly + 1, OUTL)
			skin._text57(ci, word, tx, ly, WHITE)
			skin._text57(ci, num, tx + 1, ly + 10, OUTL, 2)
			skin._text57(ci, num, tx, ly + 9, WHITE, 2)
			continue
		skin._text57(ci, word, roundf(mid.x - ww * 0.5) + 1, ly - 11, OUTL)
		skin._text57(ci, word, roundf(mid.x - ww * 0.5), ly - 12, WHITE)
		skin._text57(ci, num, roundf(mid.x - nw * 0.5) + 1, ly + 11 * k + 5, OUTL, 2)
		skin._text57(ci, num, roundf(mid.x - nw * 0.5), ly + 11 * k + 4, WHITE, 2)


## A rectangle's outline, `t` pixels thick, inside `r`.
func _frame(ci: CanvasItem, r: Rect2, t: float, c: Color) -> void:
	_r(ci, r.position.x, r.position.y, r.size.x, t, c)
	_r(ci, r.position.x, r.end.y - t, r.size.x, t, c)
	_r(ci, r.position.x, r.position.y + t, t, r.size.y - 2.0 * t, c)
	_r(ci, r.end.x - t, r.position.y + t, t, r.size.y - 2.0 * t, c)


func _draw_orbital(ci: CanvasItem) -> void:
	if shop.strikes.is_empty():
		return
	var view := skin._a(m.arena.floor_rect) as Rect2
	var clock: float = skin._clock
	# The satellite cruises back and forth along the top while the strikes last.
	var sx := view.position.x + (0.5 + 0.45 * sin(clock * 0.9)) * view.size.x
	_sat(ci, sx, view.position.y + 8.0)
	for strike in shop.strikes:
		if strike.t < 0.0 or (strike.at as Vector2) == Vector2.INF:
			continue
		var p := _p(strike.at)
		var u: float = strike.t / 0.6
		var final: bool = strike.get("final", false)
		var w := lerpf(14.0 if final else 9.0, 0.0, u)
		var top := view.position.y + 8.0
		var rr: float = float(strike.get("radius", LobangShop.STRIKE_RADIUS)) * 0.5
		_r(ci, p.x - w, top, w * 2 + 1, p.y - top, Color(GOLD if final else RED_L, 0.55 * (1.0 - u)))
		_r(ci, p.x - w * 0.4, top, w * 0.8 + 1, p.y - top, Color(WHITE, 0.9 * (1.0 - u)))
		skin._ellipse(ci, p.x, p.y, rr * (0.6 + u), rr * 0.8 * (0.6 + u), Color(1.0, 0.8, 0.6, 0.5 * (1.0 - u)))


func _draw_fx(ci: CanvasItem) -> void:
	var clock: float = skin._clock
	for fx in _fx:
		var age: float = clock - fx.t
		match fx.kind:
			"explo":
				if age >= 0.0 and age < 1.4:
					_draw_explo(ci, fx, age)
			"shock":
				# A thin white shock ring racing out along the ground past the blast range.
				if age >= 0.0 and age < 0.4:
					var at := _p(fx.at)
					var u := age / 0.4
					var rr := LobangShop.BOMB_RADIUS * 0.5 * (0.3 + 1.0 * u)
					skin._ring(ci, at, rr, Color(WHITE, 0.9 * (1.0 - u)))
					skin._ring(ci, at, rr - 1.0, Color(GOLD, 0.5 * (1.0 - u)))
			"shrapnel":
				# Bits of the steel shell flung out in arcs, tumbling, then lying there a moment.
				if age < 0.9:
					var at := _p(fx.at)
					var rng := RandomNumberGenerator.new()
					rng.seed = int(fx.seed) + 7
					for k in 12:
						var a := rng.randf() * TAU
						var sp := rng.randf_range(50.0, 110.0)
						var t := minf(age, 0.55)
						var q := at + Vector2(cos(a), sin(a) * 0.6) * sp * t - Vector2(0, 60.0 * t - 110.0 * t * t)
						var col := STEEL if k % 3 else STEEL_D
						_r(ci, q.x, q.y, 2 if k % 2 else 1, 1 if k % 2 else 2, Color(col, clampf((0.9 - age) / 0.3, 0.0, 1.0)))
			"clank":
				# A BANG at the bomb does nothing: a grey clank star and a crossed-out BANG over it.
				if age < 0.8:
					var at := _p(fx.at)
					if age < 0.3:
						var rr := 4.0 + 10.0 * (age / 0.3)
						for k in 8:
							var a := k * TAU / 8.0
							var ln := rr * (1.0 if k % 2 == 0 else 0.55)
							skin._line(ci, at + Vector2(0, -2), at + Vector2(cos(a), sin(a) - 0.2) * ln, Color(STEEL if k % 2 else WHITE, 1.0 - age / 0.3))
					var word := "BANG"
					var ww: float = skin._text57_w(word)
					var y := at.y - 30.0 - age * 6.0
					var a2 := clampf((0.8 - age) / 0.25, 0.0, 1.0)
					_r(ci, at.x - ww * 0.5 - 3, y - 2, ww + 6, 11, Color(OUTL, 0.8 * a2))
					skin._text57(ci, word, at.x - ww * 0.5, y, Color(STEEL, a2))
					skin._line(ci, Vector2(at.x - ww * 0.5 - 3, y + 8), Vector2(at.x + ww * 0.5 + 3, y - 1), Color(RED_L, a2))
			"soot":
				# Caught by the bomb: dark soot specks on them and smoke curling off their head for a few seconds.
				if age < 3.0:
					var who: LobangPlayer = fx.who
					var head := _head(who.player_number - 1)
					var f := _feet(who)
					var a3 := clampf((3.0 - age) / 0.8, 0.0, 1.0)
					for k in 7:
						var q := Vector2(f.x - 6 + (k * 5) % 13, lerpf(head.y + 6.0, f.y - 3.0, float((k * 3) % 7) / 6.0))
						_r(ci, q.x, q.y, 2, 1, Color(0.06, 0.05, 0.07, 0.75 * a3))
					for k in 3:
						var py := head.y - 2.0 - fmod(age * 14.0 + k * 4.0, 12.0)
						skin._ellipse(ci, head.x + sin(age * 4.0 + k) * 2.0, py, 1.8, 1.4, Color(0.35, 0.33, 0.4, 0.5 * a3))
			"safe":
				# Got out of the ring in time.
				if age < 1.1:
					var who: LobangPlayer = fx.who
					var head := _head(who.player_number - 1)
					var word := "SAFE"
					var ww: float = skin._text57_w(word)
					var y := head.y - 14.0 - age * 8.0
					var a4 := clampf((1.1 - age) / 0.3, 0.0, 1.0)
					skin._text57(ci, word, head.x - ww * 0.5 + 1, y + 1, Color(OUTL, a4))
					skin._text57(ci, word, head.x - ww * 0.5, y, Color(CYAN, a4))
			"dome_hit":
				# The owner bounced off the field: a magenta ripple and a few sparks where they touched it.
				if age < 0.45:
					var at := _p(fx.at)
					var u := age / 0.45
					skin._ring(ci, at, 4.0 + 18.0 * u, Color(FIELD_L, 1.0 - u))
					skin._ring(ci, at, 2.0 + 10.0 * u, Color(WHITE, 0.8 * (1.0 - u)))
					for k in 6:
						var an := k * TAU / 6.0 + 0.4
						_px(ci, at.x + cos(an) * (6.0 + 22.0 * u), at.y + sin(an) * (6.0 + 22.0 * u), Color(FIELD, 1.0 - u))
			"got":
				if age < 1.4:
					var who: LobangPlayer = fx.who
					var head := _head(who.player_number - 1)
					var word: String = "+ " + LobangShop.NAMES[fx.gear]
					var ww: float = skin._text57_w(word)
					var y := head.y - 16.0 - age * 10.0
					var a := clampf((1.4 - age) / 0.4, 0.0, 1.0)
					skin._text57(ci, word, head.x - ww * 0.5 + 1, y + 1, Color(OUTL, a))
					skin._text57(ci, word, head.x - ww * 0.5, y, Color(GOLD, a))
					if who.kind == LobangCharacters.Kind.AGILE and age < 0.5:
						var f := _feet(who)
						var rr := 2.0 + 18.0 * age
						for k in 4:
							var an := k * PI / 2.0 + age
							skin._line(ci, Vector2(f.x, f.y - 12), Vector2(f.x + rr * cos(an), f.y - 12 + rr * sin(an)), CYAN)
					elif who.kind == LobangCharacters.Kind.HEAVY and age < 0.3:
						var f := _feet(who)
						skin._ring(ci, Vector2(f.x, f.y - 14), 4.0 + age * 40.0, Color(GOLD, 1.0 - age / 0.3))
			"broke":
				if age < 0.6:
					var who: LobangPlayer = fx.who
					var head := _head(who.player_number - 1)
					skin._text57(ci, "BROKEN!", head.x - 16, head.y - 16 - age * 8.0, Color(RED_L, 1.0 - age / 0.6))
			"spark":
				if age < 0.4:
					var p := _p(fx.at)
					var rr := 3.0 + age * 30.0
					for k in 6:
						var an := k * PI / 3.0 + 0.3
						_px(ci, p.x + rr * cos(an), p.y + rr * sin(an), WHITE if k % 2 == 0 else GOLD)
					if age < 0.25:
						skin._text57(ci, "DEFLECT!", p.x - 18, p.y - 14, GOLD)
			"wreck":
				if age < 1.2:
					var p := _p(fx.at)
					skin._text57(ci, "WRECKED!", p.x - 19, p.y - 40 - age * 6.0, Color(RED_L, clampf((1.2 - age) / 0.4, 0.0, 1.0)))
			"magnet":
				if age < LobangShop.MAGNET_TIME:
					var who: LobangPlayer = fx.who
					var p := _p(who.position)
					for k in 3:
						var rr := fmod(LobangShop.MAGNET_REACH * 0.5 * (1.0 - age * 1.5 - k * 0.3), LobangShop.MAGNET_REACH * 0.5)
						if rr > 4.0:
							skin._ring(ci, p, rr, Color(RED_L, 0.35), 0.0, TAU, 4)



# ================================================================ explosion

const FIRE := [Color("#5a1410"), Color("#e8541e"), Color("#ff9759"), Color("#ffcd53"), Color("#f5f8ff")]
const SMOKE := [Color8(40, 34, 52), Color8(70, 64, 86), Color8(104, 98, 122)]
const FIRE_K := Color("#1a0d10")


## A missile hit, a bomb or a beam going off (the missile-hit mockup's explosion, dave_study/tools/missile_hit.py):
## a white flash, a fireball that blooms for 0.16 s, breaks into smoke that rises and thins, bits thrown out, and a
## shock ring along the ground. size scales it (missile 1, beam 1.3, bomb 2). It runs on the skin clock, so it blooms
## in slow motion under the hit camera.
func _draw_explo(ci: CanvasItem, fx: Dictionary, g: float) -> void:
	var sc: float = fx.size
	var p := _p(fx.at)
	var bx := p.x
	var by := p.y - 8.0 * sc
	var gy := p.y + 3.0
	var seed: int = fx.seed
	if g < 0.035:
		skin._ellipse(ci, bx, by, 11.0 * sc, 10.0 * sc, Color(WHITE, 0.7))
	if g < 0.5:
		var wv := (8.0 + g * 150.0) * sc * 0.7
		var rc := WHITE if g < 0.16 else STEEL
		var n := int(wv * 3.0) + 16
		for k in n:
			var a := TAU * k / n
			_px(ci, bx + cos(a) * wv, gy + sin(a) * wv * 0.3, Color(rc, 1.0 - g / 0.5))
	if g < 0.16:
		var k := g / 0.16
		_fireball(ci, bx, by - k * 5.0 * sc, (6.0 + 14.0 * (1.0 - pow(1.0 - k, 3.0))) * sc, seed + int(k * 3.0), 5 if k < 0.7 else 4)
	elif g < 0.4:
		var k := (g - 0.16) / 0.24
		var puffs := [[-9, -6, 9], [7, -10, 10], [0, -20, 8], [-12, -22, 5], [12, -26, 5]]
		for i in puffs.size():
			var q: Array = puffs[i]
			var rr: float = q[2] * (1.0 - 0.5 * k) * sc
			_smoke(ci, bx + q[0] * sc * (1.0 + k * 0.3), by + (q[1] - k * (10 + i * 3)) * sc, rr, 0 if i < 2 else 1)
		_fireball(ci, bx, by - (8.0 + k * 6.0) * sc, (10.0 * (1.0 - k) + 2.0) * sc, seed + 7, 4)
	else:
		var k := clampf((g - 0.4) / 0.9, 0.0, 1.0)
		var puffs := [[-10, -16, 6], [8, -22, 7], [0, -34, 5], [-13, -38, 3], [13, -44, 3]]
		for i in puffs.size():
			var q: Array = puffs[i]
			var rr: float = q[2] * (1.0 - k) * sc
			if rr >= 1.0:
				_smoke(ci, bx + q[0] * 1.3 * sc, by + (q[1] - k * (14 + i * 4)) * sc, rr, 1 if i < 3 else 2)
	if g < 0.7:
		_sparks(ci, bx, by, clampf(g / 0.6, 0.0, 1.0), seed + 4, 12 + int(sc * 4.0), 46.0 * sc)


func _fireball(ci: CanvasItem, x: float, y: float, r: float, seed: int, layers: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var lobes: Array = []
	for k in 7:
		lobes.append([rng.randf_range(-0.4, 0.4) * r, rng.randf_range(-0.4, 0.4) * r, rng.randf_range(0.5, 0.75) * r])
	lobes.append([0.0, 0.0, r * 0.8])
	for q in lobes:
		skin._ellipse(ci, x + q[0], y + q[1], q[2] + 1.0, q[2] + 1.0, FIRE_K)
	var steps := [1.0, 0.84, 0.64, 0.42, 0.22]
	for layer in mini(layers, 5):
		for q in lobes:
			var rr: float = q[2] * steps[layer]
			if rr >= 0.8:
				skin._ellipse(ci, x + q[0], y + q[1], rr, rr, FIRE[layer])


func _smoke(ci: CanvasItem, x: float, y: float, r: float, shade: int) -> void:
	skin._ellipse(ci, x, y, r, r, SMOKE[shade])
	if r >= 2.0:
		skin._ellipse(ci, x - 0.5, y - 1.0, r - 1.5, r - 1.0, SMOKE[mini(2, shade + 1)])


## Bits thrown out of the blast, k = 0..1: they fly out, then drop.
func _sparks(ci: CanvasItem, x: float, y: float, k: float, seed: int, n: int, far: float) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var cols := [GOLD, WHITE, FIRE[2], FIRE[1]]
	for i in n:
		var a := rng.randf_range(-PI, 0.25)
		var sp := rng.randf_range(0.5, 1.0) * far
		var c: Color = cols[rng.randi() % cols.size()]
		var px := x + cos(a) * sp * k
		var py := y + sin(a) * sp * k + 26.0 * k * k
		if i % 3 == 0:
			_r(ci, roundf(px), roundf(py), 2, 2, FIRE_K if i % 2 else SMOKE[1])
		else:
			skin._line(ci, Vector2(px, py).round(), Vector2(px - cos(a) * 3.0, py - sin(a) * 3.0).round(), c)
