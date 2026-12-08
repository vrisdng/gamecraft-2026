# Bots (bot/)

A bot plays like a person at the keyboard: every frame it picks a direction and holds or releases BANG. It follows exactly the same rules as a human. This folder only adds files; it doesn't change gameplay code.

## Watch in the game
- **Option 1**: run the game (F5). On the start screen press **B** to cycle who is a bot: P2 → P1 → both → none. Then start.
- **Option 2**: open `bot/watch.tscn` in Godot and press **F6**. Both sides are bots, and a new match starts when one ends.
  - F1 / F2: blue / orange is a bot or a human (from the next match)
  - F3 / F4: change the blue / orange bot's style (AUTO / STEADY / MIXED / GREEDY / HUNTER)
  - F6: show / hide each bot's planned path and what it is doing
  - F7: game speed ×1 / ×2 / ×4
  - Characters and maps as usual: A/D, ←/→, M
- Text above a bot: `style · doing`. GET GOLD goes for gold, MORE GOLD goes for another piece while carrying, HOME heads home, RUN HOME runs home because the opponent is close, CHASE xN chases an opponent carrying N pieces, WAIT waits for gold.

## Styles
| Name | Pieces before heading home | Chases people |
| --- | --- | --- |
| STEADY | 1 | sometimes |
| MIXED | 2 | sometimes |
| GREEDY | 3 | rarely |
| HUNTER | 1 | a lot |

AUTO = small character STEADY, middle MIXED, big GREEDY. The numbers are in STYLES at the top of `bot_brain.gd`.

## Batch runs (headless)
```
godot --headless --fixed-fps 60 --path <project> --script res://bot/sim.gd -- matches=60 p1=agile p2=heavy s1=AUTO s2=AUTO map=0 seed=1 out=results.jsonl
```
One JSON line per match.

## Files
- `bot_brain.gd`: the bot's brain (where to go, when to hit people, which walls to break)
- `nav_grid.gd`: pathfinding grid (8 px cells; knows which walls it can break through)
- `bot_stats.gd`: records while watching (pieces per trip, whether it was intercepted, which route, who got the first gold)
- `sim.gd`: headless batch runs
- `watch.gd` / `watch.tscn`: the scene for watching bots play each other
