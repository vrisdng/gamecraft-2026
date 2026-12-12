# Lobang!

A two-player Godot prototype with shared-screen and online play. Grab the spaceship wreckage and carry it home: every part you bank adds a piece to the rocket in your base, and the first full rocket wins (5 parts by default; pick 3, 4 or 5 in the setup menu). In the code and the rest of this page the parts are still called gold.

## Play

Open `project.godot` in Godot 4.7.2 and press F5. Choose a mode, then pick a map and characters.

- **Shared-screen Play (beta)** supports two players on one keyboard. Use the bot toggle above either character slot to give it to a bot.
- **PvE** puts you on Blue against the Orange bot. Pick a character for each side.
- **PvP (online)** lets you create or join a room. The host chooses the map and each player chooses their own character.

| Player | Move | Aim | BANG (hold, release) | Item / shop |
| --- | --- | --- | --- | --- |
| Shared-screen Blue | WASD | Movement direction | E | R |
| Shared-screen Orange | Arrow keys | Movement direction | 1 (or numpad 1) | 2 (or numpad 2) |
| PvE and PvP | WASD | Mouse | Left click | Right click |

A charge can't be cancelled any more (12-11): once you hold BANG, it goes off. The item / shop key is reserved for the shop; it does nothing yet.

In local matches, press **P** to pause and **P** again to resume. Press **Esc** to leave a match. **F11** toggles full screen. The project starts with the pixel-art skin. To run the graybox, open `main.tscn` and press F6 (see `art/README.md`).

The field is 1472×672 (it was 1056×468), shown at zoom 0.83, so it is about 1.4× bigger relative to the characters.

Walk over gold to pick it up and into your own bank to score. You can carry three pieces, and each piece slows you down. Your own bank protects you from blasts. Gold appears three at a time, nine per match. On maps with several gold zones the opening gold appears two in one zone and one in another (both random each match), and each refill appears in a random zone other than the one the taken piece came from (with two zones, the other end).

- **BANG is a straight line (12-09).** On release you lunge straight ahead and hit everything in a strip from where you started to just past where you stop. The aim arrow shows the strip while you charge. A tap lunges 80 px; a full charge lunges 350 px (Agile), 280 px (Balanced) or 230 px (Heavy). The strip is 40, 56 or 80 px wide. A wall or hatch that stops your lunge doesn't shorten the strip, but walls still block the hit (hatches don't).
- **Edge struggle (12-10).** The strip has a 12 px edge band on each side. If a medium, full or PERFECT BANG only catches the other player in that band (and no shield blocks it), the world freezes and both mash BANG for up to 1.6 s (after a 0.35 s "ready"). Each press moves the tug bar 8.5% towards your side. The attacker wins if the bar ends on their side: the hit lands 1.6× as hard, stuns at least 1 s and knocks every carried part loose. Otherwise (a draw too) the one hit escapes with a short hop sideways (away from a lava pit if one is on that side, never into one). Bots mash at 6–9.5 presses a second. Off with `edge_struggles = false` on Main; the numbers are the `edge_margin`, `struggle_*`, `dodge_hop` and `bot_mash` exports there.
- **Head-on clash (12-11).** If both players lunge into each other with a medium, full or PERFECT BANG (their strips meet with a clear line between them, or they ram mid-dash), neither hit lands: they are pushed apart and mash BANG exactly like the edge struggle. Whoever ends with the bar on their side lands their own hit on the other one (1.6× as hard, at least 1 s stun, every part loose; a shield still blocks it). A draw knocks them apart (CLASH!). Walls and loose parts in the strips are still hit. Off with `clash_struggles = false` on Main; `clash_gap` is the space between them while they mash. Not online.
- **Restless planet (12-11).** Every 14–20 s (first at 8 s) a lava pit rumbles for 1.3 s and then erupts for 5 s, throwing 6–8 lava blobs one after another. Each flies 1.1 s and lands 50–190 px past the pit edge; a red ring marks the landing spot. A player within 26 px of it (outside their own bank, no shield) is knocked back 380, stunned 0.45 s and loses one part; loose parts are shoved away. The splash stays red-hot for 5 s: walking on it slows you to 55% (your character hops on hot feet). Then it crusts over and fades (7 s in all). Off with `lava_eruptions = false` on Main; the numbers are on the `Hazards` node (`gameplay/hazards.gd`).
- **Cargo pods (12-11).** The fixed wooden crates are gone. Space cargo containers (56×24) fall from orbit onto random open floor instead: two at the start (first after 2.5 s), then one every 8–13 s, at most 4 on the map. A 1.5 s shadow with blinking red corners warns where. A pod landing on a player throws them clear (knockback 460, 0.6 s stun, every part loose). Smash a pod like a crate for an item. Off with `cargo_drops = false` on Main (the level's fixed crates come back); the numbers are on `Hazards`.
- **Charging slows you down.** The longer you hold, the slower you walk (down to 35%). The lunge stops at walls and never crosses a pit.
- The bar over your head shows the tier: TAP, MID, FULL, then red (hold too long and it misfires). The cyan **PERFECT** zone sits just before Full. Balanced takes 1.5 s to charge fully (PERFECT 1.35–1.45 s); Agile is quicker (1.2 s) and Heavy slower (1.9 s), and all the tier times stretch with it. A chime plays when you enter PERFECT.
- **Quick BANG** interrupts charge. **Medium BANG** briefly disables the opponent. **Perfect BANG** stuns, adds knockback and has a shorter cooldown. **Full BANG** launches targets.
- No CLASH defence (12-08): when both players' BANGs go off within 0.13 seconds and overlap, both land and the two are knocked apart.
- A BANG or ram that knocks gold off someone scatters it on the floor around them (it no longer flies to the attacker). For a moment nobody can pick it up (12-09): the attacker can after 0.25 s, the one who lost it only after 1 s (0.4 s for the other player after a misfire). Locked pieces blink and show a countdown ring in the colour of each player who has to wait.
- Players can't walk through each other. Walking into someone stops you (you slide round them); nobody gets shoved.
- Hits knock carried gold loose (it scatters) and give the attacker a short speed boost. Loose gold bounces off walls.

### Walls, characters, map pieces

- **Steel** never breaks. **Brick** breaks in one hit. **Thick** walls take 3 hits and show the hits left.
- A blast sweep counts 1 hit (tap 1, full or PERFECT 2), and both players' hits add up. A barrel blast shatters any breakable wall.
- By character: **Agile** can't break any wall (crates still break). **Balanced** breaks brick and removes 1 thick layer per hit. **Heavy** removes 3 thick layers per hit. Its lunge smashes straight through brick walls and crates, carries on 56 px and gives a 0.6 s speed boost. Its lunge into the other player shoves them, stuns them 0.4 s and shakes their gold loose. Its BANG throws people 1.4× as hard, and after a hit its speed boost lasts 1.5× as long. A tap or medium BANG only knocks one piece of gold off the Heavy; full and PERFECT knock everything loose.
- Broken walls throw bricks. A brick that hits the opponent stuns them for 0.3 seconds (no gold lost).
- Walls block BANG. Only **Agile** fits through the slits in thick walls. Doors fit everyone.
- **Speed strips** make you faster when you walk along the arrows. **Belts** (speed strips with gold edges) also carry loose gold along the arrows at 150 px/s until it rolls off the end or hits a wall. **Pits** send you home and cost your gold. A lunge stops at a pit's edge (walking in, or being blasted in, still counts). **Crates** break in one hit. Hit the **SWITCH** in the middle to open or shut both gates (maps without a switch don't draw one).
- **Corner doors** (blue-gray steel with a hinge) swing to their other position whenever a BANG or barrel reaches them (0.3 s cooldown). Anyone standing where the door lands is shoved out and stunned 0.3 s; loose gold there is pushed out.
- **Serving hatches** (light, slatted low walls) stop people but not gold or blasts: you can BANG through them and gold slides through.
- **Change slots** (corner marks on the floor): from 25 s, every 15 s one empty slot and its turned twin flash for 3 s, then grow a brick block, a crate or a barrel. A slot waits while someone or loose gold is on it. A level can make a slot always grow the same piece (for example only crates).

### Items

Every broken crate drops one item where it stood. Walk over it to take it (anyone can). It works at once: there is no extra key. A tag under your character shows what you have and the seconds left. Items on the floor vanish after 20 s. All numbers are starting points.

- Weak (grey ring): **SPD** shoes, 1.35× speed for 6 s (doesn't stack with the boost after a hit). **MAG** magnet, for 5 s loose gold within 150 px slides to you (not while you stand in a bank).
- Strong (gold ring): **FULL**, your next BANG press fires a full BANG at once (kept until used). **SHLD** shield, blocks the next hit (BANG, ram, barrel or flying brick) for up to 10 s.
- Whoever breaks the crate decides the odds: a strong item 25% of the time when the scores are level, +15% for each gold behind (up to 70%), 10% when ahead.

| Character | Size (diameter) | Speed empty | Speed per gold carried | Knocked back |
| --- | --- | --- | --- | --- |
| Agile | 18 | 235 | 142 × 0.7 per piece | × 1.3 |
| Balanced | 28 | 215 | 142 × 0.8 per piece | × 1.0 |
| Heavy | 38 | 170 | 110 × 0.9 per piece | × 0.7 |

## Where to edit

- `levels/` holds the maps as plain data. See `levels/README.md` for the format. Add a map by adding its file to `levels/levels.gd`.
- `gameplay/arena.gd` builds a map from a level file. `gameplay/wall.gd` is one wall (steel, thick, brick, crate, gate, swing door). Bots plug in through `player.gd` (`is_bot`, `bot_move`, `bot_press`) and `match.gd` (`BOT_BRAIN`, signals `match_over`, `gold_picked`, `gold_banked`, `gold_knocked_loose`). `gameplay/debris.gd` is flying bricks. `gameplay/item.gd` is an item on the floor (the effects live in `player.gd`, drops and odds in `match.gd`, signal `item_picked`). `gameplay/characters.gd` holds the three characters' numbers.
- `main.tscn` contains the banks, two player instances, camera, and UI layout.
- `gameplay/match.gd` coordinates round state, spawning, scoring, and blasts. Select **Main** to tune score target, gold count, carry limit, clash timing, and pickup lockout.
- `gameplay/player.tscn` and `player.gd` contain shared movement and BANG timing. Tune both players together on the reusable scene, or override one instance in Main.
- `gameplay/base.tscn`, `loot.tscn`, and `bang.tscn` are reusable nodes. Their scripts handle bank geometry, pickup eligibility, and blast detection and visuals.
- The straight-line BANG numbers: per character in `gameplay/characters.gd` (`charge_time`, `dash_full`, `bang_width`), the rest in the BANG group of `player.gd` (`tip_min`, `tip_max`, `side_push`, `dash_to_end`, base tier times). The pickup lock is `drop_lockout`, `drop_lock_attacker` and `drop_lock_others` on Main. The edge struggle is `edge_struggles`, `edge_margin`, `struggle_intro`, `struggle_time`, `struggle_step`, `struggle_knock`, `struggle_stun`, `dodge_hop` and `bot_mash` on Main; it emits `struggle_started` and `struggle_ended`, and every landed hit or ram emits `player_hit`. The head-on clash is `clash_struggles` and `clash_gap`. `gameplay/hazards.gd` (`LobangHazards`, the `Hazards` child of `World`) runs the eruptions and cargo pods (`lava_eruptions`, `cargo_drops` on Main); it emits `rumbled`, `erupted`, `lava_thrown` (each blob), `lava_landed`, `cargo_falling` and `cargo_landed`, and sets `player.floor_slow` (`lava_hot`, `lava_slow`) while a player stands on hot lava, and Main emits `player_hurt(player, cause)` when lava or a pod hits someone.
- `ui/interface.gd` draws scores, charge and cooldown meters, and manages start and victory overlays.

## Playtest and export

1. Try moving both players at once, including diagonals. Run into each other and into the walls.
2. Carry several pieces, then try charging (you slow down) and canceling a charge. Release in the cyan zone for a Perfect BANG. Break a brick wall, then chip a thick wall with each character. Check that a hit scatters the other player's gold, that nobody can grab it for a moment, and that a BANG only hits what is inside the aim arrow.
3. Break a crate and take the item. Check the tag under your character, and that a shield takes one hit for you.
4. Score five and select **Rematch**. Check that both scores are zero, players return to their banks, and three gold pieces appear.
5. With the matching Godot export templates installed, use **Project → Export → Web** and export a release build to `build/web/index.html`. Put an empty `.gdignore` in `build/` before exporting so the editor skips previous builds. Use a local HTTP server or an itch.io draft to play the export. For itch.io, zip the files inside the export folder so `index.html` sits at the archive root.

## Online 1v1 prototype

Run a loopback server from this directory:

```sh
godot --headless --path . -- --server
```

Use Godot 4.7.2, or replace `godot` with the path to the installed binary.
Launch two game instances from the editor or run the same command without
`--headless` and `-- --server` in two other terminals. On the title screen,
choose **PvP (online)** in both, pick your characters, then open **Room setup** and enter `ws://127.0.0.1:8080` for local testing.
Create a room in one client and enter its six-character code in the other.
Both players use WASD to move and their mouse to aim. Hold the left mouse
button to charge BANG and release to fire. Escape leaves
the online session. Both players must select Rematch to start another round.

The server handles one room at a time and keeps the host’s map and both character choices for rematches. Update the deployed server build to enable those selections online. Clients display server snapshots at 20 Hz. This version does not do prediction, interpolation, or latency compensation.

For a Linux x86-64 server, install matching Godot export templates and use
the **Linux Server** preset. Keep the executable and its PCK together.
On the Droplet, run `./lobang-server.x86_64 --headless -- --server`.
The server binds to loopback only. Set `LOBANG_PORT` to override port 8080.
For Web play from an HTTPS page, put a TLS reverse proxy such as Caddy on
the same Droplet and forward the public WebSocket endpoint to
`127.0.0.1:8080`. The room form defaults to `wss://168-144-242-215.sslip.io/`.

## Credits

Music: Tatamusic (the background track, `audio/bgm_tatamusic.ogg`). Check the track's license before any public release.
