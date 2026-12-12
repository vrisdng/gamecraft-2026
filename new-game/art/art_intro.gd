extends Node
## The opening film (user 12-12: "it plays as soon as the game opens, with a replay option in the menu"). Three
## travellers, three ships collide, everybody falls to the planet; they plan to rebuild, find there are not enough
## parts, and the fight is on. Baked frames (art/ui/intro_open.gd + its sheets), drawn 2x like the tutorial's goal
## intro. Any key or click skips it.
## ArtUI owns the screen (Screen.INTRO) and calls play() / frame() / draw(); `finished` tells it the film is over.
## The big sheets are loaded only while the film runs, one at a time (the second comes in right before a cut).
signal finished(skipped: bool)

const DATA := preload("res://art/ui/intro_open.gd")
const SHEET := "res://art/ui/intro_open_p%d.png"
const SND := "res://art/snd/"
const GRACE := 0.4          ## keys in the first moments don't skip (the key or click that opened the game)
const HINT_TIME := 5.0      ## the skip hint shows this long, then leaves the picture alone
const FADE := 0.35          ## the fade to black at the end, and the next screen fading in after the film
const DUCK_DB := -7.0       ## the theme sits lower under the film's own sounds, back to normal at the title
const TITLE_FRAME := 592    ## the LOBANG! title card
## Sound cues, [frame, sound, pitch, volume dB], on the film's frame numbers. All the game's own sounds, plus the
## cockpit alarm (intro_alarm.wav, repeated while the red lights flash: frames ALARM[0]..ALARM[1], every ALARM[2]).
const ALARM := [78, 144, 6]
const CUES := [
	[62, "perfect_in", 1.8, -20.0], [68, "perfect_in", 1.8, -20.0], [74, "perfect_in", 1.8, -18.0],   # radar pings
	[145, "bang_l", 0.9, -5.0],                                                                        # the crash
	[156, "item_pop", 1.0, -15.0], [160, "item_pop", 1.1, -15.0], [163, "item_pop", 1.2, -15.0],      # parts break off
	[166, "item_pop", 1.3, -15.0], [169, "item_pop", 1.4, -15.0],
	[212, "pod_fall", 0.9, -12.0],                                                                     # falling to the planet
	[238, "pod_land", 0.9, -9.0], [240, "pod_land", 1.0, -9.0], [242, "pod_land", 1.1, -9.0],         # the three wrecks land
	[246, "item_pop", 0.9, -16.0], [250, "item_pop", 1.0, -16.0], [254, "item_pop", 1.1, -16.0], [258, "item_pop", 0.95, -16.0],
	[386, "rocket_part", 1.0, -11.0], [391, "rocket_part", 1.06, -11.0], [396, "rocket_part", 1.12, -11.0],   # the plan: five parts
	[401, "rocket_part", 1.18, -11.0], [406, "rocket_part", 1.25, -11.0], [410, "rocket_full", 1.0, -12.0],
	[453, "rocket_part", 1.0, -11.0],                                                                  # the first real part: 1/5
	[471, "rocket_part", 1.0, -14.0], [481, "rocket_part", 1.06, -14.0], [487, "rocket_part", 1.12, -14.0],
	[526, "perfect_in", 1.4, -12.0],                                                                   # all three see the last part
	[571, "bang_m", 1.0, -9.0], [574, "bonk", 1.0, -10.0], [577, "bonk", 1.15, -10.0], [580, "bonk", 0.9, -10.0],
	[591, "bang_l", 1.0, -5.0],                                                                        # the title lands
]

var ui: CanvasLayer
var active := false
var t := 0.0                ## seconds into the film
var at := 0                 ## the frame on screen
var total := 0.0            ## the film's length in seconds
var veil := 0.0             ## 1..0: black over the screen that follows the film (ArtUI draws it)
var _starts := PackedFloat32Array()
var _sheet: Texture2D
var _sheet_no := -1
## The second sheet, loaded together with the first when the film starts (12-12: loading it mid-film cost a 60 ms
## hitch at frame 308; at the start it hides in the first black frame).
var _sheet2: Texture2D
var _cues: Array = []
var _cue := 0
var _sounds := {}
var _voices: Array[AudioStreamPlayer] = []
var _voice := 0
var _music_db := 0.0
var _ducked := false


func setup(art_ui: CanvasLayer) -> void:
	ui = art_ui
	_starts.resize(DATA.MS.size())
	var acc := 0.0
	for i in DATA.MS.size():
		_starts[i] = acc
		acc += DATA.MS[i] / 1000.0
	total = acc
	_cues = CUES.duplicate()
	for f in range(ALARM[0], ALARM[1], ALARM[2]):
		_cues.append([f, "intro_alarm", 1.0, -13.0])
	_cues.sort_custom(func(a, b): return a[0] < b[0])
	for cue in _cues:
		var name: String = cue[1]
		if not _sounds.has(name) and ResourceLoader.exists(SND + name + ".wav"):
			_sounds[name] = load(SND + name + ".wav")
	for i in 4:
		var voice := AudioStreamPlayer.new()
		voice.bus = "SFX"
		add_child(voice)
		_voices.append(voice)


func frames() -> int:
	return DATA.MS.size()


## Start the film from its first frame.
func play() -> void:
	active = true
	t = 0.0
	at = 0
	_cue = 0
	veil = 0.0
	_page(0)
	_sheet2 = load(SHEET % 1)
	if ui.music != null and not _ducked:
		_music_db = ui.music.volume_db
		ui.music.volume_db = _music_db + DUCK_DB
		_ducked = true


## Sheet `i`. A plain load (about a tenth of a second): threaded loading crashed the engine when the film started
## from the main scene's _ready, and the only change of sheet falls one frame before a cut.
func _page(i: int) -> Texture2D:
	if _sheet_no != i:
		_sheet = null
		if i == 1 and _sheet2 != null:
			_sheet = _sheet2
			_sheet2 = null
		else:
			_sheet = load(SHEET % i)
		_sheet_no = i
	return _sheet


## Called by ArtUI every frame while the film is on screen.
func frame(delta: float) -> void:
	if not active:
		return
	t += delta
	while at < DATA.MS.size() - 1 and t >= _starts[at + 1]:
		at += 1
	while _cue < _cues.size() and int(_cues[_cue][0]) <= at:
		var cue: Array = _cues[_cue]
		_cue += 1
		# A long hitch can jump over several cues: only the ones that are still current are heard.
		if at - int(cue[0]) <= 2:
			_sound(cue[1], cue[2], cue[3])
	if at >= TITLE_FRAME:
		_unduck()
	if t >= total + FADE:
		_end(false)


## Any key or click: the film stops and the next screen comes in.
func skip() -> void:
	if active and t >= GRACE:
		_end(true)


func _end(skipped: bool) -> void:
	active = false
	veil = 1.0
	_sheet = null
	_sheet2 = null
	_sheet_no = -1
	if skipped:
		for voice in _voices:
			voice.stop()
	_unduck()
	finished.emit(skipped)


func _unduck() -> void:
	if _ducked:
		_ducked = false
		if ui.music != null:
			ui.music.volume_db = _music_db


func _sound(name: String, pitch: float, db: float) -> void:
	if not _sounds.has(name):
		return
	var voice := _voices[_voice]
	_voice = (_voice + 1) % _voices.size()
	voice.stream = _sounds[name]
	voice.pitch_scale = pitch
	voice.volume_db = db
	voice.play()


## Called by ArtUI every frame: the black left by the film clears off the screen that follows it.
func fade(delta: float) -> void:
	if not active and veil > 0.0:
		veil = maxf(0.0, veil - delta / FADE)


## Drawn in ArtUI's 640x360 art pixels: the 280x180 frame 2x in the middle (560x360, like the playfield).
func draw() -> void:
	ui._r(0, 0, 640, 360, Color("#05080c"))
	if not active:
		return
	var tex := _page(at / DATA.PER_PAGE)
	if tex != null:
		var k := at % DATA.PER_PAGE
		var src := Rect2((k % DATA.COLS) * DATA.W, (k / DATA.COLS) * DATA.H, DATA.W, DATA.H)
		ui._c.draw_texture_rect_region(tex, Rect2(320 - DATA.W, 0, DATA.W * 2, DATA.H * 2), src)
	if t < HINT_TIME:
		ui._tc("PRESS ANY KEY TO SKIP", 320, 8, Color(ui.C.mut, clampf((HINT_TIME - t) / 0.6, 0.0, 1.0)), true, false)
	if t > total:
		ui._r(0, 0, 640, 360, Color("#05080c", clampf((t - total) / FADE, 0.0, 1.0)))
