# Lobang!

A shared-keyboard, two-player Godot prototype. Grab gold in the middle and carry it home. The first player to bank five wins.

## Play

Open `project.godot` in Godot 4.7.2 and press F5. Select **Start match**.

| Player | Move | BANG (hold, release) | Cancel charge | Pick character (before a match) |
| --- | --- | --- | --- | --- |
| Blue | WASD | E | R | A / D |
| Orange | Arrow keys | Enter | Backspace | Left / Right |

Press **M** on the start screen to switch maps: "back to back" first (both homes in the middle, gold at the two ends, taking turns), then the wide version 3.1 map, then the stretched old map. Press **B** on the start screen to hand P2, P1 or both to a bot (only shown once `bot/bot_brain.gd` exists). **F11** toggles full screen; the window starts maximized and the 1280×720 picture scales to fit (exactly 1.5× on a 1920×1080 screen). This is a graybox: no art, every number is a starting point.

The field is 1472×672 (it was 1056×468), shown at zoom 0.83, so it is about 1.4× bigger relative to the characters.

Walk over gold to pick it up and into your own bank to score. You can carry three pieces, and each piece slows you down. Your own bank protects you from blasts. Gold appears three at a time, nine per match. On maps with several gold zones the opening gold all appears in one (random each match) and each refill appears at the other end.

- **Charging slows you down.** The longer you hold, the slower you walk (down to 35%). On release you lunge forward, then the blast goes off. The lunge makes up for the slowdown. It stops at walls and never crosses a pit.
- The bar over your head shows the tier: TAP, MID, FULL, then red (hold too long and it misfires). The cyan **PERFECT** zone is a short window in the middle (1.0–1.1 s, full is 1.5 s). A chime plays when you enter it.
- **Quick BANG** interrupts charge. **Medium BANG** briefly disables the opponent. **Perfect BANG** stuns, adds knockback and has a shorter cooldown. **Full BANG** launches targets.
- No CLASH defence (12-08): when both players' BANGs go off within 0.13 seconds and overlap, both land and the two are knocked apart.
- A BANG or ram that knocks gold off someone scatters it on the floor around them (it no longer flies to the attacker).
- Players can't walk through each other. Walking into someone stops you (you slide round them); nobody gets shoved.
- Hits knock carried gold loose (it scatters) and give the attacker a short speed boost. Loose gold bounces off walls.

### Walls, characters, map pieces

- **Steel** never breaks. **Brick** breaks in one hit. **Thick** walls take 3 hits and show the hits left.
- A blast sweep counts 1 hit (tap 1, full or PERFECT 2), and both players' hits add up. A barrel blast shatters any breakable wall.
- By character: **Agile** can't break any wall (crates still break). **Balanced** breaks brick and removes 1 thick layer per hit. **Heavy** removes 3 thick layers per hit. Its lunge smashes straight through brick walls and crates, carries on 56 px and gives a 0.6 s speed boost. Its lunge into the other player shoves them, stuns them 0.4 s and shakes their gold loose. Its BANG throws people 1.4× as hard, and after a hit its speed boost lasts 1.5× as long. A tap or medium BANG only knocks one piece of gold off the Heavy; full and PERFECT knock everything loose.
- Broken walls throw bricks. A brick that hits the opponent stuns them for 0.3 seconds (no gold lost).
- Walls block BANG. Only **Agile** fits through the slits in thick walls. Doors fit everyone.
- **Speed strips** make you faster when you walk along the arrows. **Pits** send you home and cost your gold. A lunge stops at a pit's edge (walking in, or being blasted in, still counts). **Crates** break in one hit. Hit the **SWITCH** in the middle to open or shut both gates (maps without a switch don't draw one).
- **Corner doors** (blue-gray steel with a hinge) swing to their other position whenever a BANG or barrel reaches them (0.3 s cooldown). Anyone standing where the door lands is shoved out and stunned 0.3 s; loose gold there is pushed out.
- **Serving hatches** (light, slatted low walls) stop people but not gold or blasts: you can BANG through them and gold slides through.
- **Change slots** (corner marks on the floor): from 25 s, every 15 s one empty slot and its turned twin flash for 3 s, then grow a brick block, a crate or a barrel. A slot waits while someone or loose gold is on it.

| Character | Size (diameter) | Speed empty | Speed per gold carried | Knocked back |
| --- | --- | --- | --- | --- |
| Agile | 18 | 235 | 142 × 0.7 per piece | × 1.3 |
| Balanced | 28 | 215 | 142 × 0.8 per piece | × 1.0 |
| Heavy | 38 | 185 | 124 × 0.9 per piece | × 0.7 |

## Where to edit

- `levels/` holds the maps as plain data. See `levels/README.md` for the format. Add a map by adding its file to `levels/levels.gd`.
- `gameplay/arena.gd` builds a map from a level file. `gameplay/wall.gd` is one wall (steel, thick, brick, crate, gate, swing door). Bots plug in through `player.gd` (`is_bot`, `bot_move`, `bot_press`) and `match.gd` (`BOT_BRAIN`, signals `match_over`, `gold_picked`, `gold_banked`, `gold_knocked_loose`). `gameplay/debris.gd` is flying bricks. `gameplay/characters.gd` holds the three characters' numbers.
- `main.tscn` contains the banks, two player instances, camera, and UI layout.
- `gameplay/match.gd` coordinates round state, spawning, scoring, and blasts. Select **Main** to tune score target, gold count, carry limit, clash timing, and pickup lockout.
- `gameplay/player.tscn` and `player.gd` contain shared movement and BANG timing. Tune both players together on the reusable scene, or override one instance in Main.
- `gameplay/base.tscn`, `loot.tscn`, and `bang.tscn` are reusable nodes. Their scripts handle bank geometry, pickup eligibility, and blast detection and visuals.
- `ui/interface.gd` draws scores, charge and cooldown meters, and manages start and victory overlays.

## Playtest and export

1. Try moving both players at once, including diagonals. Run into each other and into the walls.
2. Carry several pieces, then try charging (you slow down) and canceling a charge. Release in the cyan zone for a Perfect BANG. Break a brick wall, then chip a thick wall with each character. Check that a hit scatters the other player's gold and that a fully charged blast only hits targets in front.
3. Score five and select **Rematch**. Check that both scores are zero, players return to their banks, and three gold pieces appear.
4. With the matching Godot export templates installed, use **Project → Export → Web** and export a release build to `build/web/index.html`. Put an empty `.gdignore` in `build/` before exporting so the editor skips previous builds. Use a local HTTP server or an itch.io draft to play the export. For itch.io, zip the files inside the export folder so `index.html` sits at the archive root.
