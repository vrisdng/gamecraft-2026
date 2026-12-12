## Made by lobang/dave_study/tools/intro_crash_v2.py (bake_pages): the opening film that plays when the game opens
## (art/art_intro.gd). Frames are W x H cells on PAGES sheets (intro_open_p<n>.png: COLS cells a row, PER_PAGE cells
## a sheet). MS = how long each frame stays, in milliseconds. SCENES = [first frame, what the shot shows].
const W := 280
const H := 180
const COLS := 14
const PER_PAGE := 308
const PAGES := 2
const MS := [80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 50, 70, 70, 90, 90, 90, 90, 90, 90, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 600, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 700, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 450, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 320, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 300, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 320, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 400, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 300, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 350, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 300, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 300, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 300, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 300, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 260, 90, 90, 90, 90, 90, 90, 90, 90, 90, 90, 90, 90, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 50, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 1800]
const SCENES := [
	[0, "Three travellers, each on their own trip"],
	[24, "Inside: ZIP has music on, PUFF is asleep, the robot watches its screen"],
	[60, "The radar: three dots, closer and closer"],
	[78, "Alarm! ZIP panics"],
	[96, "The robot stares at the screen and freezes"],
	[116, "PUFF sleeps on"],
	[136, "Too late"],
	[145, "BANG!"],
	[154, "Parts break off the three ships"],
	[181, "Ship parts"],
	[207, "Pilots and parts fall to the planet below"],
	[234, "A quiet planet. Then things start to land"],
	[280, "ZIP wakes up and sees the wrecks"],
	[297, "The robot reboots"],
	[309, "PUFF finally wakes up"],
	[330, "All three want to go home"],
	[357, "PUFF spots the battery: an idea"],
	[371, "The plan: five parts make a ship that can fly home"],
	[417, "Three launch pads, three ship outlines"],
	[439, "The first part goes in: 1/5"],
	[461, "Everybody collects what is around"],
	[493, "They look for more. Nothing"],
	[509, "Still three pieces short"],
	[525, "One last part, and all three see it"],
	[539, "The last part"],
	[551, "Nobody backs off"],
	[563, "Grab parts, build your ship, go home!"],
]
