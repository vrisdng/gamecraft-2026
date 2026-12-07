# Lobang!

A shared-keyboard, two-player Godot prototype. Grab gold in the middle and carry it home. The first player to bank five wins.

## Play

Open `project.godot` in Godot 4.7.2 and press F5. Select **Start match**.

| Player | Move | BANG |
| --- | --- | --- |
| Blue | WASD | E |
| Orange | Arrow keys | Enter |

Walk over gold to pick it up and into your own bank to score. You move more slowly while carrying. Tap BANG for a quick blast, or hold and release for more reach and knockback. When the charge indicator turns red, release before the blast misfires. A hit knocks the other player back, interrupts their charge, briefly stuns them, and makes them drop any gold. Your own bank protects you from opposing blasts.

## Where to edit

- `main.tscn` contains the arena walls, banks, two player instances, camera, and UI layout.
- `gameplay/match.gd` coordinates round state, spawning, scoring, and blasts. Select **Main** to tune score target, spawn timing, gold count, and pickup lockout.
- `gameplay/player.tscn` and `player.gd` contain shared movement and BANG timing. Tune both players together on the reusable scene, or override one instance in Main.
- `gameplay/base.tscn`, `loot.tscn`, and `bang.tscn` are reusable nodes. Their scripts handle bank geometry, pickup eligibility, and blast detection and visuals.
- `ui/interface.gd` draws scores, charge and cooldown meters, and manages start and victory overlays.

## Playtest and export

1. Try moving both players at once, including diagonals. Run into each other and into the walls.
2. Carry one gold, bank it, and check that more gold spawns. An opponent's quick blast at close range should force a drop outside your bank. Hold BANG for a longer-range hit and hold it past the warning to check the misfire.
3. Score five and select **Rematch**. Check that both scores are zero, players return to their banks, and three gold pieces appear.
4. With the matching Godot export templates installed, use **Project → Export → Web** and export a release build to `build/web/index.html`. Put an empty `.gdignore` in `build/` before exporting so the editor skips previous builds. Use a local HTTP server or an itch.io draft to play the export. For itch.io, zip the files inside the export folder so `index.html` sits at the archive root.
