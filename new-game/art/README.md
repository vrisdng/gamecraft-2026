# Pixel-art skin (art/)

An optional skin that draws the graybox with the pixel art and swaps in the 8-bit sounds. Gameplay is identical: the skin hides the graybox drawing and redraws the same nodes every frame. It changes no gameplay code.

- **With the art**: run the project (F5). The Web export also starts from `art/art_main.tscn` and includes Online 1v1.
- **Graybox**: open `main.tscn` and press **F6** (Run Current Scene).

## Files
- `art_main.tscn` / `art_main.gd`: loads `main.tscn` and adds the skin under `World`.
- `art_ui.gd`: the pixel menus and HUD, drawn in art pixels with the 5×7 / 3×5 pixel fonts. Main menu, fighter select (player/bot per side, ready, first-to, 3·2·1 countdown), online room (host code, join code, server address under Advanced), in-game HUD with banners (BANG!, GOLD!, MATCH POINT), bot-vs-bot watch bar (speed, auto next game, series), pause (Esc), results with stats (rematch needs both players in local 2P), settings (saved to `user://lobang_settings.cfg`) and two how-to-play pages. It hides the graybox `ui/interface.gd` and drives the match through `picks`, `bots`, `target_score`, `start_match()`, `return_to_menu()` and the online session; no gameplay code changes.
- `ui/`: images for `art_ui.gd` made by the art tools (`uiassets.mjs`): font atlases + `ui_font.gd` (glyph x and width), title words, small icons, the menu background, the stage picture, the minimap and the two how-to-play pages.
- `art_skin.gd`: hides the graybox drawing, paints the floor image for each map, and draws walls, doors, pits, belts, players, gold, items, blasts, debris and the charge bar from the sprite sheets. Plays the sounds from match events.
- `img/`: sprite sheets named `name_WxH_Nf.png`, a horizontal strip of N frames of W×H pixels. 1 art pixel = 2 world pixels. Characters: the space cast `zip` (agile, small alien), `puff` (mid, astronaut) and `robot` (heavy), each in `_blue` and `_orange`, all three facing right (ZIP and PUFF side on; the robot is the comic thread's front view turned slightly right, `art/pixel/robot_turn.py`, since v3.3); the old round `agile`, `mid`, `heavyA` are still there.
- `art_cast.gd`: which sheets draw the three body types (`SpaceCast.on`, on by default; off = the old round characters).
- `art_lava.gd`: lava pits (`Lava.on`, on by default; off = the old black pits). The space comic thread's lava: baked ground glow, crust, cracks and rock lip in the floor image, the molten surface is a small shader (24 steps of 130 ms round a loop), ten bubbles.
- The rocket at home (`art_skin.gd`, `_draw_rockets`, with the space cast on): a launch deck in the team colour and the comic thread's rocket lying on its cradles, one piece per part banked (engine, tank, window, fins, nose; 3 parts = about two pieces a bank). Read from the base's `parts_built` / `parts_total`. Sheets `rocket_{lying,up}_{blue,orange}_*_6f.png` (+ `_seg_` flash silhouettes), sounds `rocket_part.wav` and `rocket_full.wav`. The finished rocket fires for 1.4 s before the results (`art_ui.gd` `LIFTOFF_HOLD`). The announcement band says PART! and moves off the homes (`_banner_y`).
- `art_walls.gd`: the standing walls (`Walls.style` 1, on by default; 0 = the old flat walls) and the low-wall look (`Walls.low_look`: `field` force field, `pipe`, `rollers`).
- Hit cameras (v3.4, `art_ui.gd`, the "Hit cameras" section): on a strong hit or ram (`player_hit`), a 0.07 s freeze with a white flash, the camera snaps in on the two (1.5×, 1.75× for full or PERFECT), the world runs at 0.22 speed for 0.55 s real time so the loose parts float out, then the camera eases back to the whole map in 0.34 s. Speed lines rush in, a comic burst lands on the one hit. An edge struggle (`struggle_started`) zooms in 2× with bars top and bottom, darkens round the pair and draws the tug bar (each side in the colour of whoever stands there, their key lights on each press, press counts, a time line); the result says CRUSHED! (with the hit camera) or LUCKY DODGE! (the one hit leaves afterimages). `_end_cine()` puts the time scale and camera back whenever you leave the match. Test: `tests/test_art_cine.gd`.
- Carried parts (v3.4, `art_skin.gd`): drawn full size, stacked 7 art px apart over the head, the top one animated. Knocked-loose parts glow for 2.4 s (light column, pulsing ring on the floor, white outline, bouncing arrow, a trail while they fly).
- `snd/`: 8-bit placeholder sounds.
- `tests/test_art.gd`: runs a bot match on every map with the skin on and checks the pit-fall effect.
- `tests/test_art_ui.gd`: walks through the menus with key presses: fighter select and countdown, pause, results and rematch, bot vs bot, settings, how to play, the online room.

## Not done yet
- No art yet for items (SPD, MAG, FULL, SHLD) and the old map's switch and gate. They use simple pixel stand-ins.
- Online goes straight from the room to the match (no fighter select online yet), and online results only show the score.
- Stage 1 / 3 in the menus is for the planned scene switch; the game still plays one map.
- Drawn but not hooked up: dust and spark effects, wall push, impact, the PERFECT special moves, respawn.
- Only the Four Corners map is at exactly 2x. The larger maps are zoomed out, so their pixels are uneven.
- Bot debug labels and paths still show when bots play.
- Theme music (v3.2): `art_ui.gd` `_start_music()` loops `res://audio/theme.ogg` (the theme thread's relaxed A2 loop, 60 s, imported with loop on) from the main menu on, through matches and pause, on the Music bus, so the MUSIC setting is its volume. If a `Music` autoload (`audio/music.gd`) is ever added, that one plays and is moved to the Music bus instead. Test: `tests/test_art_music.gd`.
