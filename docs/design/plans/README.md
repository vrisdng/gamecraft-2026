# What's next for Lobang! (plans, not in the game yet)

This page lists what I am working on or planning that is **not** in `main` yet, and asks for your help testing. Everything below is a *plan or proposal*: numbers are starting points and nothing here is final. Please tell me what you think, especially if something sounds wrong.

## Please help test (about 10 minutes)

### 1. Hit-feel lab

Open [`../hitlab/index.html`](../hitlab/index.html) in a browser (download the file and double-click it; it works offline apart from the pixel font).

- Blue is you, orange is a practice dummy. Hold **E** or **Space** to charge, release to lunge and BANG. You can also hold the left mouse button and aim with the cursor.
- The cards under the stage show how long the dummy was stunned, how far it slid and how much gold it dropped.
- Every hit setting is a slider. Values shown in gold differ from the current game.
- The rules are ported from the game code, so the numbers match the graybox (walls and pits aside).

What I would like from you:

1. Try the three **charge tier schemes** (the "Scheme" menu): *Current game*, *New: stronger the longer you hold, PERFECT last*, and *Patch only*. Which one feels best?
2. Try each body type against each other. Does Mid feel too weak against Heavy? Does Heavy send Agile too far?
3. If you find settings you like, press **Copy changed values** and paste the result into the PR or our chat.

### 2. Play the current build

Play a few rounds of `main` (two players on one keyboard, or against a bot) and note anything that feels off: hits that do not land where the aim fan says, getting stuck, a body type that always wins.

## Planned changes

### BANG hit fixes (done on my side, not merged yet)

- **Lunging players no longer pass through each other.** Two players lunging at each other could cross within one physics frame and end up on the wrong sides. They are now put back where they first touched.
- **BANGs wait until both players have moved.** A BANG fired during the movement step went off from where the player was *before* being pushed apart, so two head-on BANGs fired from inside each other. Now they go off after both players have moved and been separated.
- **Art skin draws the real shape.** Every BANG drew a full 360-degree ring, which made the hit area look round. The full ring is now only for all-round blasts (barrel, clash); a BANG shows just its 120-degree arc.

### Still to decide (please weigh in using the lab)

- **Aim fan vs real hit area.** The aim fan is drawn at the player's current position, but the blast is centred where the lunge ends (30 to 135 px further ahead for Mid), so the preview undersells the reach. The lab can draw both.
- **Charge tier order.** Proposal: the longer you hold, the stronger it gets, and PERFECT comes last instead of in the middle.
- **Knockback and stun.** Some cases are too strong: a Heavy ram plus a full BANG can send Agile over 1100 px, and two full charges that clash send each player 600 to 770 px. Numbers will be set after testing in the lab.

### Walls that grow back (prototype)

- Some brick walls rebuild themselves 8 to 14 seconds after they are smashed, with a 2-second warning flash. They wait if someone or something is standing in the way.
- Some walls have a narrow **grate** (two vertical bars) that only Agile can squeeze through, even while carrying gold.
- A test level exists (Four Corners plus 8 regrowing walls). In bot tests nothing got stuck and a round took about 44 s instead of 41 s.

### Making wall-smashing worth it (proposal)

Problem: Mid and Heavy spend time opening walls early, but Agile simply uses the same holes later, so the work does not pay off. Plans:

- **Doors close behind you:** a smashed wall grows back a few seconds after the smasher passes, so it is less useful to the opponent. The delay still needs testing.
- **Heavy pays a cost for ramming walls.** Right now ramming through brick is actually *faster* than walking around, which is too generous.
- **Some walls hide loot:** smashing certain walls drops an item for the smasher.
- **Idea being explored:** each body type deals with walls differently. Agile slips through, Mid opens a wall like a door and can BANG it shut again, Heavy smashes straight through.

### Three stages per match (idea, undecided)

A match could start on one map and, when the fight heats up, an event in the background moves everyone to a new connected map (up to three). For example: a rooftop that collapses into the office floor below, then into the car park. The score carries over. Proposed: 19 gold across the three stages (5, 6 and 8), first to bank 10 wins. Not decided whether we do this at all.

### Theme music

A relaxed, looping 8-bit theme (128 BPM, about 60 seconds per loop, no lyrics) is ready, with a small `Music` autoload that plays it on loop. Not pushed yet.

### Pixel art for the menus

The menu screens (main menu, lobby, online, in-match HUD, results, pause, settings, how to play) have been redrawn in the game's pixel style and are being hooked into the art skin. The aim fan and facing arrow also get pixel versions. The menu will **not** have a map picker (matches start on the first stage).

## How to reply

Comment on this PR, or message me directly. Short notes like "scheme 2 feels better, Heavy still too strong" are perfect.
