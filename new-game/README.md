# Lobang!

A shared-keyboard, two-player Godot prototype. Grab gold in the middle and carry it home. The first player to bank five wins.

## Play

Open `project.godot` in Godot 4.7.2 and press F5. Select **Start match**.

| Player | Move | BANG | Dash | Cancel BANG |
| --- | --- | --- | --- | --- |
| Blue | WASD | E | Q | R |
| Orange | Arrow keys | Enter | Slash (/) | Backspace |

Walk over gold to pick it up and into your own bank to score. You can carry three pieces, and each piece slows you down. Your own bank protects you from blasts.

Three gold pieces appear at random spots at the start. Picking up a piece or moving it off its spawn with a blast queues a replacement. Each spawn flashes for one second. There are nine pieces per match, and the ninth appears in the center with a shared alert. Gold lost in the pit or to a fuse returns on a flash as the same piece.

- **Quick BANG** interrupts charge. **Medium BANG** briefly disables the opponent. **Perfect BANG** interrupts, stuns, and adds knockback with a shorter cooldown. Release during the cyan window immediately before full charge.
- **Full BANG** launches targets in a cone facing the direction you last moved. Nearby blasts released within 0.13 seconds clash if their ranges overlap. Similar charges cancel, and the stronger blast fires when their charges differ enough.
- BANG recoils against your facing direction. Dash for a separate burst of movement, or cancel a charge for a partial cooldown.
- Hits throw carried gold toward the attacker and award a short speed boost. Loose gold bounces off walls. Some pieces reveal a timed bomb when picked up or struck. Bank one before it goes off, or blast it toward the other player.
- Falling into the pit returns you to your base and costs your held loot. BANG detonates barrels, which can set off nearby barrels.

## Where to edit

- `main.tscn` contains the arena walls, banks, two player instances, camera, and UI layout.
- `gameplay/match.gd` coordinates round state, spawning, scoring, and blasts. Select **Main** to tune score target, gold count, carry limit, clash timing, and pickup lockout.
- `gameplay/player.tscn` and `player.gd` contain shared movement and BANG timing. Tune both players together on the reusable scene, or override one instance in Main.
- `gameplay/base.tscn`, `loot.tscn`, and `bang.tscn` are reusable nodes. Their scripts handle bank geometry, pickup eligibility, and blast detection and visuals.
- `ui/interface.gd` draws scores, charge and cooldown meters, and manages start and victory overlays.

## Playtest and export

1. Try moving both players at once, including diagonals. Run into each other and into the walls.
2. Carry several pieces, then try dashing and canceling a charge. Release in the cyan window for a Perfect BANG. Check that a hit pulls loot toward the attacker and that a fully charged blast only hits targets in front.
3. Score five and select **Rematch**. Check that both scores are zero, players return to their banks, and three gold pieces appear.
4. With the matching Godot export templates installed, use **Project → Export → Web** and export a release build to `build/web/index.html`. Put an empty `.gdignore` in `build/` before exporting so the editor skips previous builds. Use a local HTTP server or an itch.io draft to play the export. For itch.io, zip the files inside the export folder so `index.html` sits at the archive root.
