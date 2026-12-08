# Pixel-art skin (art/)

An optional skin that draws the graybox with the pixel art and swaps in the 8-bit sounds. Gameplay is identical: the skin hides the graybox drawing and redraws the same nodes every frame. It changes no gameplay code.

- **Graybox**: run the project (F5) as usual. The main scene is still `main.tscn`.
- **With the art**: open `art/art_main.tscn` in Godot and press **F6** (Run Current Scene). Keys, maps (M) and bots (B) work the same.

## Files
- `art_main.tscn` / `art_main.gd`: loads `main.tscn` and adds the skin under `World`.
- `art_skin.gd`: hides the graybox drawing, paints the floor image for each map, and draws walls, doors, pits, belts, players, gold, items, blasts, debris and the charge bar from the sprite sheets. Plays the sounds from match events.
- `img/`: sprite sheets named `name_WxH_Nf.png`, a horizontal strip of N frames of W×H pixels. 1 art pixel = 2 world pixels. Characters: `agile`, `mid`, `heavyA`, each in `_blue` and `_orange`.
- `snd/`: 8-bit placeholder sounds.
- `tests/test_art.gd`: runs a bot match on every map with the skin on and checks the pit-fall effect.

## Not done yet
- No art yet for items (SPD, MAG, FULL, SHLD), the old map's switch and gate, the start screen or the HUD. They use simple pixel stand-ins or the graybox UI.
- Drawn but not hooked up: dust and spark effects, wall push, impact, the PERFECT special moves, respawn.
- Only the Four Corners map is at exactly 2x. The larger maps are zoomed out, so their pixels are uneven.
- Bot debug labels and paths still show when bots play.
