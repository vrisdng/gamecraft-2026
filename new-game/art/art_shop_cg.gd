extends Node
## The shop's three close-ups (user 12-12: only the 3-part items get one, and it plays in full every time): the mech
## throwing its catch round the planet, the remote's zap, the orbital strike being called. The frames are the
## opening-film thread's storyboards (art/shop/cg_*.png + .gd), 280x180 shown 2x in the middle of the screen like
## the opening film. The match stands still while one plays (gameplay/shop.gd keeps the time: cg.t from 0 to
## cg.total); first the black bars slide in over the game for LobangShop.CG_BARS, then the film, then the bars
## slide away again. ArtUI calls draw() over the play screen.

const DATA := {"mech": preload("res://art/shop/cg_mech.gd"), "remote": preload("res://art/shop/cg_remote.gd"),
	"orbital": preload("res://art/shop/cg_orbital.gd")}
const SHEET := "res://art/shop/cg_%s.png"
const SND := "res://art/snd/"
## The letterbox in the film frames is 12 of 180 rows: the bars over the game slide in to the same height.
const BAR := 24.0

var ui: CanvasLayer
var _tex := {}
var _starts := {}
var _length := {}
var _shown := -1
var _cg_id := -1
var _sounds := {}
var _voices: Array[AudioStreamPlayer] = []
var _voice := 0


func setup(art_ui: CanvasLayer) -> void:
	ui = art_ui
	for name in DATA:
		var ms: Array = DATA[name].MS
		var starts := PackedFloat32Array()
		var acc := 0.0
		for v in ms:
			starts.append(acc)
			acc += float(v) / 1000.0
		_starts[name] = starts
		_length[name] = acc
	for name in ["bang_l", "bang_m", "perfect_in", "perfect_go", "bonk"]:
		if ResourceLoader.exists(SND + name + ".wav"):
			_sounds[name] = load(SND + name + ".wav")
	for i in 3:
		var voice := AudioStreamPlayer.new()
		voice.bus = "SFX"
		add_child(voice)
		_voices.append(voice)
	var shop: LobangShop = ui.m.shop
	shop.cg_started.connect(_on_started)


## Load the three sheets now (a SHOP match is starting), so the first close-up doesn't stop to load.
func warm() -> void:
	for name in DATA:
		if not _tex.has(name):
			_tex[name] = load(SHEET % name)


func _on_started(cg: Dictionary) -> void:
	_cg_id += 1
	_shown = -1
	if not _tex.has(cg.name):
		_tex[cg.name] = load(SHEET % cg.name)
	_sound("perfect_go", 0.8, -8.0)


func _sound(name: String, pitch: float, db: float) -> void:
	if not _sounds.has(name):
		return
	var voice := _voices[_voice]
	_voice = (_voice + 1) % _voices.size()
	voice.stream = _sounds[name]
	voice.pitch_scale = pitch
	voice.volume_db = db
	voice.play()


## Drawn in ArtUI's 640x360 art pixels.
func draw() -> void:
	var shop: LobangShop = ui.m.shop
	if not shop.cg_on():
		return
	var cg: Dictionary = shop.cg
	var name: String = cg.name
	var t: float = cg.t
	var bars := LobangShop.CG_BARS
	var film: float = _length.get(name, 0.0)
	if t < bars:
		_bars(t / bars)
		return
	if t >= bars + film:
		_bars(1.0 - (t - bars - film) / bars)
		return
	var ft := t - bars
	var starts: PackedFloat32Array = _starts[name]
	var at := 0
	while at < starts.size() - 1 and ft >= starts[at + 1]:
		at += 1
	if at != _shown:
		if (DATA[name].FLASH as Array).has(at):
			_sound("bang_l", 0.9 + 0.1 * (at % 3), -5.0)
		_shown = at
	ui._r(0, 0, 640, 360, Color("#05080c"))
	var tex: Texture2D = _tex.get(name)
	if tex != null:
		var data = DATA[name]
		var src := Rect2((at % data.COLS) * data.W, (at / data.COLS) * data.H, data.W, data.H)
		ui._c.draw_texture_rect_region(tex, Rect2(320 - data.W, 0, data.W * 2, data.H * 2), src)


func _bars(u: float) -> void:
	var h := roundf(BAR * clampf(u, 0.0, 1.0))
	ui._r(0, 0, 640, h, Color("#05080c"))
	ui._r(0, 360 - h, 640, h, Color("#05080c"))
