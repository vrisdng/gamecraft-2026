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
const TITLE_FRAME := 592    ## the LOBANG! title card
const VOICES := 10          ## players for the cues, used in turn (the longest sound, the wind, overlaps seven others)
## Sound cues, [frame, sound, pitch, volume dB], on the film's frame numbers. The game's own sounds, the cockpit
## alarm (intro_alarm.wav, repeated while the red lights flash: frames ALARM[0]..ALARM[1], every ALARM[2]) and the
## film's own intro_*.wav (made by intro_sounds.py). User 12-12: "no BGM in the intro" and "sound feels missing,
## e.g. no music when ZIP dances": the theme is paused for the whole film, and every shot has a sound of its own.
## The only music is ZIP's dance tune, from the saucer's speaker: muffled in the space shot, clear in the cockpit.
const ALARM := [78, 144, 6]
const CUES := [
	[0, "intro_dance", 1.0, -9.0], [0, "intro_hum", 1.0, -16.0],                                       # the trip: engines, ZIP's tune
	[36, "intro_snore", 1.0, -10.0],                                                                   # PUFF asleep
	[48, "intro_beep", 1.0, -18.0], [51, "intro_beep", 1.2, -18.0], [53, "intro_beep", 1.0, -18.0],   # the robot's screen
	[56, "intro_beep", 0.9, -18.0], [58, "intro_beep", 1.2, -18.0],
	[62, "perfect_in", 1.8, -20.0], [68, "perfect_in", 1.8, -20.0], [74, "perfect_in", 1.8, -18.0],   # radar pings
	[78, "intro_scratch", 1.0, -9.0], [80, "intro_alert", 1.0, -12.0],                                 # alarm: ZIP's music is cut off
	[96, "intro_glitch", 1.0, -10.0], [107, "intro_err", 1.0, -10.0], [112, "intro_err", 0.9, -12.0],  # the robot locks up
	[117, "intro_snore", 1.0, -9.0], [128, "intro_snore", 0.95, -9.0],                                 # PUFF sleeps on
	[136, "intro_whoosh", 1.0, -8.0],                                                                  # too late
	[145, "bang_l", 0.9, -5.0],                                                                        # the crash
	[156, "item_pop", 1.0, -15.0], [160, "item_pop", 1.1, -15.0], [163, "item_pop", 1.2, -15.0],      # parts break off
	[166, "item_pop", 1.3, -15.0], [169, "item_pop", 1.4, -15.0],
	[183, "item_get", 1.0, -15.0], [186, "item_get", 1.06, -15.0], [189, "item_get", 1.12, -15.0],     # SHIP PARTS: one by one
	[192, "item_get", 1.18, -15.0], [195, "item_get", 1.25, -15.0], [198, "item_get_big", 1.0, -13.0],
	[212, "pod_fall", 0.9, -12.0],                                                                     # falling to the planet
	[238, "pod_land", 0.9, -9.0], [240, "pod_land", 1.0, -9.0], [242, "pod_land", 1.1, -9.0],         # the three wrecks land
	[246, "item_pop", 0.9, -16.0], [250, "item_pop", 1.0, -16.0], [254, "item_pop", 1.1, -16.0], [258, "item_pop", 0.95, -16.0],
	[234, "intro_wind", 1.0, -12.0],                                                                   # the quiet planet
	[281, "intro_step", 1.2, -14.0], [289, "intro_blip", 1.0, -13.0],                                  # ZIP wakes up: "?"
	[298, "intro_boot", 1.0, -11.0], [307, "intro_idea", 1.4, -16.0],                                  # the robot reboots
	[311, "intro_snore", 1.0, -11.0], [319, "intro_blip", 0.9, -13.0], [325, "intro_alert", 1.0, -12.0],   # PUFF wakes at last
	[334, "item_pop", 0.8, -16.0], [337, "item_pop", 0.9, -16.0], [342, "item_pop", 1.0, -16.0],       # three thoughts of home
	[364, "intro_blip", 1.0, -13.0], [367, "intro_idea", 1.0, -10.0],                                  # PUFF's idea
	[371, "intro_paper", 1.0, -10.0],                                                                  # the blueprint unrolls
	[386, "rocket_part", 1.0, -11.0], [391, "rocket_part", 1.06, -11.0], [396, "rocket_part", 1.12, -11.0],   # the plan: five parts
	[401, "rocket_part", 1.18, -11.0], [406, "rocket_part", 1.25, -11.0], [410, "rocket_full", 1.0, -12.0],
	[420, "intro_tap", 1.0, -14.0], [423, "intro_tap", 1.1, -14.0], [426, "intro_tap", 0.95, -14.0],   # three launch pads go up
	[429, "intro_tap", 1.05, -14.0], [432, "intro_tap", 1.0, -14.0], [435, "intro_tap", 1.1, -14.0],
	[442, "intro_step", 1.0, -15.0], [445, "intro_step", 1.1, -15.0], [448, "intro_step", 1.0, -15.0], [451, "intro_step", 1.1, -15.0],
	[453, "rocket_part", 1.0, -11.0],                                                                  # the first real part: 1/5
	[463, "intro_step", 1.0, -17.0], [466, "intro_step", 1.15, -17.0], [469, "intro_step", 0.9, -17.0],   # everybody collects
	[474, "intro_step", 1.1, -17.0], [477, "intro_step", 1.0, -17.0], [484, "intro_step", 1.15, -17.0], [490, "intro_step", 0.9, -17.0],
	[471, "rocket_part", 1.0, -14.0], [481, "rocket_part", 1.06, -14.0], [487, "rocket_part", 1.12, -14.0],
	[496, "intro_blip", 1.0, -14.0], [501, "intro_blip", 0.9, -14.0], [505, "intro_blip", 1.1, -14.0],   # looking for more: nothing
	[511, "intro_err", 1.2, -14.0], [513, "intro_sad", 1.0, -10.0],                                    # still three short
	[526, "perfect_in", 1.4, -12.0],                                                                   # all three see the last part
	[540, "item_get_big", 1.0, -12.0], [543, "intro_step", 1.0, -14.0], [545, "intro_step", 1.2, -14.0], [547, "intro_step", 0.85, -14.0],
	[552, "intro_swish", 1.0, -10.0], [555, "intro_swish", 1.1, -10.0], [561, "intro_swish", 0.85, -9.0],   # nobody backs off
	[564, "intro_step", 1.0, -13.0], [565, "intro_step", 1.2, -13.0], [567, "intro_step", 0.9, -13.0],     # the rush for it
	[568, "intro_step", 1.1, -13.0], [569, "intro_step", 1.0, -13.0], [570, "intro_step", 1.2, -13.0],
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
var _paused_music := false   ## the film paused the theme, and puts it back when it ends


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
	for i in VOICES:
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
	if ui.music != null and not _paused_music:
		ui.music.stream_paused = true
		_paused_music = true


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
	_resume_music()
	finished.emit(skipped)


## The theme comes back when the film is over (or skipped), never during it.
func _resume_music() -> void:
	if _paused_music:
		_paused_music = false
		if ui.music != null:
			ui.music.stream_paused = false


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
