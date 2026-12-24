# Frag to Fame: FPS Career Simulator (F2F)

An original commercial PC game that combines an individual esports **player career**, a deep
**Football Manager-style** persistent world, and fully playable **tactical 5v5 first-person**
matches. Built with Godot 4.7.2 (typed GDScript, Forward+). Target platform: Windows / Steam.

> **Status:** Pre-alpha — Milestone 13 league seasons in progress. See [`docs/ROADMAP.md`](docs/ROADMAP.md).

## Documentation

| File | Purpose |
|---|---|
| [`docs/GAME_VISION.md`](docs/GAME_VISION.md) | Canonical long-term game design |
| [`docs/ARCHITECTURE.md`](docs/ARCHITECTURE.md) | Module boundaries, data rules, decisions log |
| [`docs/ROADMAP.md`](docs/ROADMAP.md) | Milestones, dependencies, progress |
| [`CLAUDE.md`](CLAUDE.md) | Coding standards and working rules for AI-assisted development |

## Setup

1. Install **Godot 4.7.2 Stable** (standard build is fine; the .NET build also works — the project
   uses GDScript only). On the owner's PC a self-contained copy lives in `C:\GrevCo\Tools\Godot\`
   (run `Godot_v4.7.2-stable_mono_win64.exe`).
2. Clone: `git clone https://github.com/Grevyo/FragToFame.git C:\GrevCo\FragToFame`
3. Open Godot → **Import** → select `C:\GrevCo\FragToFame\project.godot` → **Import & Edit**.
4. Press **F5** (Run Project). The main menu opens.

## Controls

**Main menu / Career Hub:** mouse, or Tab/arrow keys + Enter.

**FPS Sandbox**

| Input | Action |
|---|---|
| W A S D | Move |
| Mouse | Look |
| Space | Jump |
| Shift (hold) | Walk (slower, more accurate, quieter later) |
| Ctrl or C (hold) | Crouch (slower, more accurate; you stay crouched under low ceilings) |
| Left click | Fire · knife slash · full grenade throw (or recapture the mouse if it was released) |
| Right click | Knife stab · grenade lob (both buttons together: a medium throw) |
| R | Reload |
| 1 / 2 / 3 · mouse wheel | Primary / secondary / knife · cycle (AK-47, G17 and knife in the sandbox by default) |
| 4 | Utility; press again for the next kind carried |
| F | Inspect the weapon in hand |
| B | Buy menu (practice match, in your buy zone during the buy window) |
| E (hold) | Plant the bomb on a bombsite / defuse a planted bomb (practice match) |

Practice matches are 5v5: you + 4 bot teammates (orange) vs 5 bots (teal), normal skill.

| Esc | Pause menu / release mouse (Esc again resumes; closes the buy menu first) |

The ten weapon models use the game's own balance values. See CREDITS.md for model attributions.

**Creation Studio**

| Input | Action |
|---|---|
| Right mouse (hold) | Look around (captures mouse) |
| RMB + W A S D | Fly |
| RMB + E / Q | Fly up / down |
| RMB + Shift | Fly faster |
| RMB + mouse wheel | Change fly speed |
| Mouse wheel | Dolly forward / back |
| F | Reset view |
| Left click | Select tool: select a piece and drag to move it · Place tool: place a piece |
| 1 / 2 | Select tool / Place tool (last palette piece) |
| R / Shift+R | Rotate selected piece (or placement ghost) by ±90° |
| Arrow keys | Nudge selected piece by one snap step on X / Z |
| PgUp / PgDn | Nudge selected piece up / down, or raise / lower the build height |
| Delete / Backspace | Delete selected piece |
| Ctrl+D | Duplicate selected piece |
| Ctrl+Z · Ctrl+Y / Ctrl+Shift+Z | Undo · Redo |
| Ctrl+S · Ctrl+O · Ctrl+N | Save · Open · New |
| F5 | Validate and playtest the map in the FPS runtime |
| Esc | Cancel drag / leave Place tool / deselect |
| Snap dropdown | Change grid / placement snap (0.25–4 m) |

Maps are saved to `%APPDATA%\Godot\app_userdata\Frag to Fame\maps\*.f2fmap.json`
(the previous version is kept as `.bak`).

### Tactical Play Creator

Open a saved map in **Creation Studio** and select **Tactics**. The tool uses the map's saved
revision. To try it on the sandbox arena, open the template and save the resulting map first.

1. Select a player from **Player 1–5**, choose **Set start**, and click a walkable surface.
2. Choose **Add waypoint** and click the route points in traversal order. The map shows coloured
   routes and numbered markers for the selected player. To relocate a point, select it in the
   list, choose **Move selected point**, and click its new position. **Remove selected waypoint**
   deletes the selected waypoint. A player without waypoints holds at their start.
3. Name the tactic and press **Save**. To reopen it, load the same saved map and use **Tactics →
   Open**. Tactics live under `user://tactics` as `*.f2ftactic.json`. Re-saving also keeps the previous
   tactic as `.bak`.
4. Press **Preview** to spawn the five navigation bots, then watch their progress in the sidebar.
   **Stop** removes them. **Preview** starts again at the authored positions. Unreachable points
   are reported per player. **Map Creator** returns to the saved map.

## Testing

Automated (headless) validation — imports the project and runs `tests/run_tests.gd`:

```powershell
powershell -ExecutionPolicy Bypass -File tools\validate.ps1
```

The script finds Godot 4.7.2 automatically (PATH, known local installs, then a shallow search of
`C:\GrevCo` and common install folders). To use a specific binary, pass
`-Godot "C:\path\to\Godot_v4.7.2-stable_win64_console.exe"` or set `$env:GODOT_BIN`.

Or directly:

```powershell
& $env:GODOT_BIN --headless --path . --import
& $env:GODOT_BIN --headless --path . --script res://tests/run_tests.gd
```

Exit code 0 means all tests passed. Two `ERROR:` lines in the output (`unknown page
'does_not_exist'`, `unknown scene id 'nope'`) are expected — they come from negative tests.

### Manual test checklist (Milestone 1)

- [ ] Main menu shows **FRAG TO FAME** / **FPS Career Simulator** and four buttons.
- [ ] **Career Hub** opens; all six sidebar pages switch; the active item is highlighted;
      the yellow *development sample data* badge is visible; **Main Menu** returns.
- [ ] **FPS Sandbox** captures the mouse; WASD/mouse/jump/Shift-walk feel correct; you collide with
      walls and crates; you can walk up the ramp and the stairs onto the platform.
- [ ] Esc shows the pause menu and frees the mouse; **Resume** recaptures; **Return to Main Menu** works
      and the cursor is visible in the menu.
- [ ] **Creation Studio** shows the grid with red X / blue Z axes and an orange snapped cursor under
      the mouse; RMB fly controls work; snap dropdown changes grid density and cursor size;
      **Main Menu** returns.
- [ ] **Quit** closes the game.
- [ ] Window resizing keeps layouts usable.

### Manual test checklist (Milestones 2 and 15 — playing together)

Run two game instances. In the Godot editor: **Debug → Customize Run Instances…**, enable
*Enable Multiple Instances*, set the count to **2**, then press F5. (Or export and run the
build twice.) Windows may show a firewall prompt the first time you host — allow it for
private networks if you want LAN friends to join; local two-instance testing works either way.

Co-op career (two computers in one network, or two instances with separate user folders):

- [ ] Host: open a career, **Friends → Open to friends**. The page shows a code, addresses and two ports.
- [ ] Friend: **Careers → Join a friend** with address and code. A wrong code is turned away.
- [ ] Friend: choose **A manager**, a name, a background and a club, **Start here**. The hub opens in the host's world;
      both see the other on **Friends**, and the news tells of the new manager.
- [ ] Friend: change the five, the tactics, the week's orders; bid for a player. The host's pages show it.
- [ ] The top bar says **Ready? 0/2**. When both press it the days pass, and stop when either is needed.
- [ ] Friend: lead a match on match day. The result is the same on both sides.
- [ ] Second friend (or the same with another user folder): choose **A player**. Schedule an amateur match, play
      it, and see it saved. The days do not pass while it is waiting to be played.
- [ ] Close the host during that match: the match goes on, and after joining again **Retry saving result** saves it.
- [ ] Host as **a player**, friend as **a player**, the host opens **Matchmaking**, invites the friend under
      **In this career now**, queues and starts the match. The friend is asked to join; both are in one team, see each other move, shoot and die, buy and plant, and the
      result counts for both.
- [ ] Two friends as players, the host a manager: one friend invites the other to their lobby, queues and starts the match, the
      other is asked to join. They play together without the host, and the result counts for both.
- [ ] Same again, and the friend leaves mid-match: a bot plays on for them. **Not this time** gives a bot from the start.
- [ ] Host and friend as managers: bid for a player of the other club (player page). The other one sees it under Inbox and
      Transfers, asks for more or accepts; then the buyer agrees terms with the player.
- [ ] Host and friend as managers of clubs that meet: one opens Match Day, the other sees a notice in the top bar and comes too.
      Both press start; rounds run by themselves; each talks to their own team in breaks. One leaves: their staff take over.
- [ ] A manager offers a contract to a friend who plays; the friend answers from Home.
- [ ] Friend: **Friends → Leave**, then join again: same manager, no questions. While they are away the host
      continues alone.
- [ ] Host: **Close to friends** or quit. The friend is told and is back on the Careers screen.

Match netcode (FPS Sandbox → Esc → *Local match network*):

- [ ] Instance A: **Host match**. Badge shows `NET HOST · peer 1 · 1 player(s)`.
- [ ] Instance B: **Join** 127.0.0.1. Both badges show 2 players.
- [ ] Each instance sees a coloured capsule for the other player that follows its movement and
      faces the way it looks (the dark visor marks the front).
- [ ] **Leave** on B: the capsule disappears on A. Re-join works.
- [ ] Hosting a match does not disconnect the career session, and vice versa.

Ports: career sync **24560**, match **24570** (UDP).

### Manual test checklist (Milestone 3 — map editing)

- [ ] **Creation Studio → Open → Templates → Sandbox Arena (dev)**: the arena appears with coloured
      spawn markers, translucent bombsite / buy-zone volumes and floating labels.
- [ ] Click a palette piece (e.g. *Crate*): a ghost follows the mouse, snapped to the grid and
      stacking on top of solid pieces; **R** rotates it; left click places it.
- [ ] **1** then click a piece: it gets a yellow outline and the inspector shows its position,
      rotation and size. Drag moves it on the grid; arrows / PgUp / PgDn nudge it.
- [ ] Edit a size in the inspector: the piece resizes. **Ctrl+Z** undoes each step, **Ctrl+Y**
      redoes; a whole drag undoes in one step.
- [ ] **Delete** and **Ctrl+D** work on the selection.
- [ ] **Validate** lists errors / warnings (try deleting all attacker spawns: Playtest is blocked).
- [ ] Rename the map in the inspector, **Save**, **New**, then **Open** the saved map: it comes
      back identical. Closing with unsaved changes asks for confirmation.
- [ ] **Playtest** (F5): you spawn at the attacker spawn and can walk up the ramp and stairs and
      onto the platform. Esc → **Return to editor** brings back the map, unsaved edits and camera.
- [ ] **FPS Sandbox** from the main menu still loads the default arena (not the last playtest).

### Manual test checklist (Milestone 4 — FPS mechanics)

- [ ] FPS Sandbox: four target dummies face the spawn (one close, one far behind low cover,
      one strafing, one on the platform). A gun model is visible bottom right.
- [ ] Left click fires: muzzle flash, tracer, a hit marker on hits, floating damage numbers on the
      dummy (yellow-red for headshots), dark impact marks on walls. Ammo counts down.
- [ ] Hold fire with the rifle: the spray climbs, then drifts left and right in the same pattern
      every time; pulling the mouse down compensates. Releasing lets the view settle back.
- [ ] The crosshair opens while running/jumping and tightens when still or crouched; first shots
      while standing still land on the crosshair, running shots scatter.
- [ ] One rifle headshot (or one close pistol headshot) eliminates a dummy: it tips over, the kill
      feed and training stats update, and it stands back up after ~2.5 s.
- [ ] **R** reloads (bar under the ammo); an empty magazine reloads on the next click.
      Switching weapons cancels a reload and has a short draw delay; each weapon keeps its ammo.
- [ ] Crouch lowers the view and slows you down. To check ceilings, place a block in the studio
      raised 1.3 m (PgUp) over open floor, playtest, crouch under it and release: you stay crouched.
- [ ] Movement (debug line shows speed in m/s and u/s): with the rifle you top out at 215 u/s,
      with the G17 250 u/s; Shift-walk 130, crouch 85 (G17). Releasing a key coasts to a
      stop in about 0.4 s; tapping the opposite key (counter-strafe) stops you about three times
      faster. Holding forward + strafe is no faster than one key.
- [ ] Jumping: a fresh jump clears about 1.4 m and crouching mid-air clears a slightly taller
      ledge. At running pace, tap jump again within 25 ms either side of touchdown to carry
      momentum. Holding jump will not repeat it. An ordinary jump caps at 106% of the held
      weapon's run speed. Chained hops gradually raise the cap to 200%, with sustained air
      strafing needed to gain speed.
- [ ] Bots move the same way: in a bot practice match they accelerate, stop, crouch and slow down
      when engaging (walk speed) like you do; none glides faster than you with the same weapon.
- [ ] Jump off the arena (or fly off in a playtest map without walls): the ELIMINATED overlay
      counts down and you respawn at the spawn with full health and ammo.
- [ ] Creation Studio: the **Training → Target dummy** piece can be placed, set to *strafe* in the
      inspector and shot at in Playtest.

### Manual test checklist (utility and knife)

In the FPS Sandbox, press **B** to take utility (free there), then **4** to hold it.

- [ ] Hold left click to ready a grenade and let go to throw it; right click lobs it, both buttons
      together throw it medium distance. Throws feel right in distance and arc, bounce off walls
      and roll to a stop, and the same throw from the same spot lands in the same place.
- [ ] **Smoke**: pops once it settles, blooms in about a second, hides what is behind it and lasts
      about 18 s. Walking into it greys the screen. Bots cannot see you through it.
- [ ] **Flashbang**: looking at it whites the screen for up to about 5 s; turning away, distance or
      a wall makes it weaker or harmless. A flashed bot stops shooting at you.
- [ ] **Frag**: hurts within about 7 m, less further off, and not behind a wall. Your own frag
      hurts you.
- [ ] **Incendiary**: bursts on the first floor it touches, spreads over the ground (not up walls),
      burns for 7 s and hurts anyone standing in it. A smoke thrown onto it puts it out; one thrown
      into a smoke fizzles.
- [ ] **Knife (3)**: left click slashes (quick, repeats), right click stabs. A stab in the back
      kills; from the front it takes more. A knife kill in a match pays $1,500.
- [ ] Practice match: the buy menu sells the four kinds (2 flashbangs, 1 of each other, 4 in all).
      Unused utility stays with you if you survive and is lost if you die. The kill feed names the
      grenade or knife.
- [ ] The weapon panel shows the grenade or knife in hand and lists the utility you carry.
- [ ] **F** with each grenade in hand plays its own inspection: the frag is tossed and caught, the
      flashbang turned to read its side, the smoke shaken like a can, the incendiary swirled.

Bots carry the knife but do not buy or throw utility yet (team tactics, Milestone 7).

### Manual test checklist (knife looks)

- [ ] **Armoury**: the seven knives follow the guns as "Knife · ...", the carried one ticked.
      Each shows without Magnet slots. **Carry this knife**, then **Save customisation**.
- [ ] FPS Sandbox or a practice match, key **3**: the chosen knife is in your hand. Slash and stab.
- [ ] FPS Sandbox, **B**: the **Knife** column beside the shop lists all seven, the carried one
      ticked. Pick one: it goes straight into your hand, the shop stays open, and the Armoury
      shows it as carried.
- [ ] **F** with each knife: the combat knife rolls face to face, the bayonet spins twice about
      its guard, the butterfly knife folds its handles shut and flips them open, the karambit
      spins round its ring, the nomad is tossed and caught, the skeleton knife wheels in the
      palm, the T-handle dagger punches and twists.
- [ ] Knife Coats: open `authoring/coat_kits/<Knife>/Start_Here.png`, paint on
      `Coat_BaseColor.png` using a mask from `Masks/`, export 2048 x 2048, and import it in the
      Armoury with that knife selected. It shows on the knife and only on that knife.

### Manual test checklist (Milestone 5 — competitive match rules)

Start from **FPS Sandbox → Esc → Start practice match** (MR3, first to 4). Since Milestone 6 the
practice match uses bots, so the opposing team now fights back and the scoreboard shows
"Practice Bots".

- [ ] Round 1 opens in freeze time: scoreboard `You [ATT] 0 · BUY 0:05 · 0 [DEF] Training Targets`,
      you cannot move or shoot but can look around; "Press B to buy" shows at spawn.
- [ ] **B** opens the buy menu: $900; buy a vest ($650) → money $250, rifle disabled (too
      expensive), defuse kit marked *defence only*. B / Esc closes it. The menu closes by itself
      when the buy window ends or you walk out of the buy zone.
- [ ] Kill all five targets: "ATTACKERS WIN · Enemy team eliminated", money rises by kill rewards
      plus the win reward, next round starts after a few seconds with your vest kept.
- [ ] Walk to bombsite B (far-left corner) or A (top of the platform): "Hold E to plant"; holding
      E freezes you, shows a progress bar, then "BOMB PLANTED"; the clock turns red and the bomb
      blinks faster until it detonates → attackers win.
- [ ] After round 3 the sides switch: you defend from the north spawn with money reset to $900.
      Letting the clock run out wins the round for defence.
- [ ] Falling off the map in a match shows "You will respawn next round" (no instant respawn).
- [ ] Reaching 4 rounds shows VICTORY / DEFEAT with the final score and the recorded result ID;
      **Play again** restarts, **Return to Main Menu** leaves.
- [ ] Esc during a match pauses the clock; Resume continues.

### Manual test checklist (Milestone 19 — Database Editor)

Start from **Main menu → Database Editor**.

- [ ] Create a copy of the default world. Rename an organisation, change its colour, and give a
      player other abilities and a trait. Choosing another record saves what you changed.
- [ ] Release a starter: Overview says what is missing and Publish is off. Sign someone: it is on again.
- [ ] Add a competition and let another lead into it.
- [ ] Publish, then start a new career with this world database: your changes are in it.
- [ ] Save a copy to share, delete the draft, and check the published world is still offered.

### Manual test checklist (Milestone 9 — player/team database)

Start from **Main menu → Player Career** or **Manager Career**; **Continue** returns to the career that is open.

- [ ] With no careers, the left card says "No careers yet". Fill in the new career form (try
      leaving the nickname empty first: a clear error appears and nothing is created).
- [ ] Select the default world template. **Create career** opens the hub with the career name and
      the date `01 Jan Y1` in the top bar.
- [ ] **Home** greets your nickname, shows you as a free agent with a reputation matching the
      difficulty, world counts (40 organisations, ~296 professionals) and the top organisations.
- [ ] **Player Profile** shows your professional with perceived attributes only.
- [ ] **Teams** lists organisations by tier; selecting one shows its info and a 5–6 player roster
      with roles, ages, nations, perceived ratings and contract end dates. Names are original.
- [ ] **Players**: search by nickname, filter by role, region and free agents; selecting a player
      shows identity, contract, reputation, scouting confidence, traits and perceived attributes.
- [ ] **Practice match vs <team>** starts a match against that organisation's starters (their
      nicknames in the kill feed and scoreboard); a tier-1 side should feel clearly harder than an
      amateur side.
- [ ] Back to the main menu, quit the game, relaunch: **Player Career → Continue** reopens the same
      world with the same players.
- [ ] Create two careers from the same world database. Confirm they start with the same
      organisations, professionals, rosters and competitions, and appear as separate saves.
- [ ] In a live practice round with bots, press Esc. The clock, bots and combat stop. Resume and
      verify they continue. **Play again** and **Restart practice match** retain the opponent and
      its roster, with a fresh score.
- [ ] From Career Select, use **Import world template** on a valid standalone `.f2fdb`. Select
      it for a new career. Re-importing that ID asks before replacing it and keeps the previous
      file as `.bak`. A rejected import leaves it available.
- [ ] With a disposable career only, test restoring from a known-good snapshot through Career
      Select. Reopen the career and verify the original database is retained under a
      `career.db.damaged-…` filename. Close other game instances before restoring.

Saves live in `%APPDATA%\Godot\app_userdata\Frag to Fame\careers\<save>\career.db` with
snapshots in `backups\`.

### Manual test checklist (Sandbox free-for-all bots)

- [ ] In the FPS Sandbox pause menu add 4–6 bots and resume. Bots spread out across the map
      instead of all heading for you. Each has its own colour.
- [ ] Bots fight each other as well as you. Bot-on-bot kills appear in the kill feed
      ("Bot 2 [rifle] Bot 4 · 18 m"); a killed bot respawns after about 3 s away from others.
- [ ] Watch one bot: it travels to a site, area or corner, pauses to look around, then moves on
      to somewhere it has not just been.
- [ ] Fire a few shots out of sight of a bot within about 45 m: healthy bots come to investigate,
      walking as they get close. Hurt bots move away.
- [ ] Hide and stay quiet: bots should not find you unless their roaming brings them past.

### Manual test checklist (Milestone 6 — combat and navigation AI)

Start from **FPS Sandbox → Esc → Start practice match (MR3 · 5v5 with bots)**.

- [ ] The notice reads "PRACTICE · 5v5 with bots (normal)"; four
      teammates stand beside you and five opponents at the far spawn.
- [ ] During freeze time nobody moves; when the round goes live bots run to bombsites using the
      ramp and stairs, not through walls or off ledges.
- [ ] Bots spot you only when you are in front of them or close, after a short reaction delay;
      they miss sometimes; hiding behind walls breaks line of sight.
- [ ] Bots reload behind cover when possible and search where they last saw you.
- [ ] Teammate bots never shoot you; kills appear in the kill feed with weapon and headshot tag.
- [ ] As attacker, die with the bomb: a teammate bot picks it up and plants on a site.
- [ ] On defence, after a plant, bots go to the bomb and defuse when they see no enemy.
- [ ] Bots buy an AK-47 or SKS and armour when they can afford them (watch round 2+).
- [ ] The match finishes with VICTORY / DEFEAT as before.

Known limits: bots do not coordinate as a team yet (M7), there is no audio so bots cannot hear
you, and there are no grenades/utility. On the open sandbox arena both teams can see each other
from spawn, so rounds often start with a long-range fight.

### Manual test checklist (Milestone 8 — tactical route authoring)

- [ ] Open a saved map, switch to **Tactics**, and place all five starts and several waypoints
      for each player. Check that the selected slot, numbered points and coloured routes agree.
- [ ] Move a waypoint and delete another. Add its replacement and verify the displayed order.
- [ ] Save, quit, relaunch and reopen the map and tactic. Start preview, watch all five bots
      attempt their routes, then stop and replay from the starts.
- [ ] Edit and save the tactic again. Reopen it and verify the edits and route order.
- [ ] Try an unreachable surface and confirm the affected slot reports the issue. Return to Map
      Creator, save a new map revision, and try opening the old tactic. Check that the editor
      reports the mismatch and the tactic file is preserved.
- [ ] Return to Map Creator and use normal map selection, save/open and FPS playtest. Try leaving
      Tactical Play Creator with unsaved edits and verify the discard prompt.

### Manual test checklist (Milestone 10 — playable career fixtures)

- [ ] Continue an existing career or create one. From **Career Hub → Home**, choose **Queue
      solo**. Check the opponent, date and MR5 format, then check Calendar for the entry.
- [ ] Choose **Play fixture**. Confirm it opens five versus five against the scheduled roster.
      Pause and return to the Career Hub mid-match. The same fixture and date remain available.
- [ ] Play again and complete the match. Check the final score and saved-result message. Return
      to the Hub and confirm the clock in the top bar has moved past the match and Calendar records the score.
- [ ] Quit and reopen the career. The score and date persist. Scheduling another match creates
      a new fixture later the same day. Ordinary practice from Teams stays off the career calendar.

### Manual test checklist (A month as a player)

- [ ] Start a **Standard** player career. **Home → Offers** says clubs have to see you in 3 amateur
      matches first. **Any map** is the first choice for a match; the opponents are amateurs
      ("somebody's mix"), different every time and harder as your ELO rises.
- [ ] In the match, hold **Tab**: both teams with kills and deaths, and money for your own team.
      The controls list goes away after the first buy time. The final scoreboard is on the end screen.
- [ ] Die in a round: after a moment you watch a teammate; **fire** moves to the next one. The next
      round starts from your own eyes.
- [ ] Press **Continue** with nothing planned: it stops at 9:00 the next morning and suggests a match. After
      three matches or more, a club that has watched you may invite you to a trial.
- [ ] To move faster, **Simulate match (testing)** on Home plays a match for you.

### Manual test checklist (Matchmaking lobby)

- [ ] **Matchmaking → Queue solo**: you play with and against strangers of your level, with or without a club.
- [ ] After a match, **People you met** lists the other nine. **Add friend** after a win you played well in; somebody
      much better than you, or who lost with you, may say no.
- [ ] **Your lobby** shows friends and, once you have a club, teammates: online, offline, injured, resting or with a
      match soon. **Invite** up to four; the button says how many queue, and they are on your side in the match.
- [ ] Later in the day, or the next day, other people are online; most in the evening.

### Manual test checklist (Manager, agent and loans)

- [ ] Sign for a club: the offer on Home has **Ask for more** and **Ask for a starting place**. You can ask for one of the two.
- [ ] By the evening **My Manager** shows who leads the team, what they said, what they see in you and who is after
      your place.
- [ ] Play badly or skip the team's scrims for a while with a good substitute behind you: a warning comes on a Monday, with a goal and
      a day, also shown on Home. Reach it and you keep the place; miss it and you are on the bench.
- [ ] Ask for a raise, another role or to leave, with and without **Insist**. Asking again too soon is not possible.
- [ ] On the bench, ask for your place and for **a loan**. If a smaller club wants you, the loan is an offer on Home; you
      start there for the same pay and come back when it ends.
- [ ] **My Agent**: sign with one who would take you. On the 1st their share leaves your balance. Have them look for another
      club: bids come more often, and sooner or later your manager may hear of it.

### Manual test checklist (Finding and looking back)

- [ ] Press **Ctrl+F** on any career page and type part of a name: players, clubs, staff, competitions, nations and pages. Enter opens the first;
      Escape or a click elsewhere closes the list.
- [ ] **World → Players**: filter by role, region, nation, age, contract and rating, sort, and page on. Open a player and come back: the filters are still set.
- [ ] **World → News**: choose a topic, and go back page by page with **Older**.
- [ ] **World → Hall of Fame → Team of the week**; on Mondays it is in the news too.
- [ ] As a manager: **Squad & Tactics → Plans for each player**. Give a young player something to work on and a mentor; play somebody in another role and have them learn it.
- [ ] As a manager: **My Club → Boardroom**. Ask the owner for something, move money between transfers and wages, look at the month-by-month chart. In a club of your own, set the budgets and build.
- [ ] **Transfers & Contracts → What your scouts look for**: give them a role and an age, and see whom they name on Mondays.
- [ ] A team's **History** tab has its club records.
- [ ] **World → The Feed**: people talk about real results and signings. As a professional, say something after a good and after a bad match.
- [ ] **World → Hall of Fame → Legends**, and who is on the way there.
- [ ] Menu and career music: does it suit the game, and is it too loud? **Settings → Sound → Music**; it stops in matches.
- [ ] **Settings → Graphics → Size of the interface**; Space continues, Alt+Left or the mouse's side button goes back.
- [ ] Buy-outs: as a manager, find a player with one (their page says so), bid it and talk to them at once; offer one in a contract and see them ask for less. As a player, ask for one in contract talks.
- [ ] Press **Follow** on a player and on a club, then **Me → Following**: write a note, come back later and see how they have moved.
- [ ] **Me → Year in Review**: choose up to three goals for the year and watch the bars move; reaching one is in the news.
- [ ] After 1 January: **Me → Year in Review**, for you, your club and the world. Older years stay there.

### Manual test checklist (National teams)

- [ ] **World → National Teams** after mid-April: all nations with points and coach; press one for its players, squad and history.
- [ ] Press Continue past June: qualifying groups fill up. Past December: groups, knockouts, champions and the best player.
- [ ] As a player with a club, good enough for your nation: in June or December you are called up. Answer on **Home** and play the
      matches yourself in your country's colours. Statistics can show them alone ("For your country").
- [ ] **Calendar → The season ahead**: the next competitions, the Nations Cup and the prizes, with yours marked.
- [ ] As a well-known manager: in April your nation may ask you to coach. The squad and the five are then changed on your nation's page.

### Manual test checklist (Achievements, guide, reports and saves)

- [ ] **Me → Achievements**: what you have reached with its date, and how far along the rest is. A manager career has its own list.
- [ ] The **?** at the top of any career page opens the Guide at that page's topic; the search finds words in every topic.
- [ ] Play a match yourself, then press its score under **Play → Statistics → Recent matches**: the scoreboard and every round's kills.
- [ ] Main menu → **Credits**: weapon models, characters, engine and licences.
- [ ] **Player Career** → **Manage** next to a save: rename it, go back to its latest backup, or delete it. Each asks first; a deleted
      career is in the Windows recycle bin.

### Manual test checklist (Teammates, fans and statistics)

- [ ] **Team → Teammates**: everybody in the squad with their character and mood. Choose one and spend the evening with them; what came
      of it is told, and there is one evening a day. Buttons that make no sense with that person say why in their tooltip.
- [ ] Press Continue for a week or two: sooner or later a teammate **wants a word**. The clock stops, Home and Inbox show it, and
      what your answer does depends on them. Leave one unanswered and they notice.
- [ ] **Me → Fans & Sponsors**: stream for an evening. On Mondays the count moves, with the main reason. From 1,000 fans companies
      turn up on the first of a month: sign one, and keep or break the bargain.
- [ ] **Play → Statistics**: switch between club and matchmaking matches and between periods. After a match you played
      yourself, **Situations** shows both sides, pistol rounds, saves and what happened after a plant.

### Manual test checklist (Prizes and history)

- [ ] **World → Hall of Fame**: the race for player of the year fills after 25 maps, with you in it once you have played as many.
      **All-time records** lists titles, ratings, kills, single maps and fees.
- [ ] When a cup or a league ends, News names its most valuable player. Win one yourself and it is a headline.
- [ ] Take a holiday to the end of a year: on 31 December the prizes are given, and Hall of Fame shows them by year.
- [ ] **My Profile → Year by year**: your clubs, maps, rating, titles and what you earned each year, your prizes and the moments
      to remember. Any other player's **Career** tab has the same without the money.

### Manual test checklist (Settings)

- [ ] **Main menu → Settings**: change sensitivity and field of view, then try them in the FPS Sandbox. Make the window larger or
      smaller: the same hand movement turns you as far as before.
- [ ] Change the crosshair: the preview follows. In a match, Esc → **Settings** does the same and applies on **Back**.
- [ ] **Graphics → Window**: switch between a window and fullscreen; it is remembered next time. The options under *In matches* are the
      same as in a match's own Graphics menu.

### Manual test checklist (The clock)

- [ ] The top bar shows the date and the time. **Continue** runs the clock and stops when something comes in, with the time it
      came: an offer, a headline, your match, or 9:00 the next morning.
- [ ] Play or simulate a match: the clock moves on by about half an hour, and you can **queue again** the same day.
- [ ] Accept a trial: it is booked for later that day (or the next afternoon). There is time for a match before it, but not
      just before it. **Continue** takes you to its start.
- [ ] After 23:00 nobody queues any more.
- [ ] As a manager, Continue stops at your team's kick-off. Lead the match, or press Continue again and your staff do.

### Manual test checklist (Player and manager careers)

- [ ] The main menu has **Player Career** and **Manager Career**. Each opens its own list of careers and its
      own form; the two buttons at the top of that screen switch between them.
- [ ] A player's sidebar has Matchmaking, Training and Statistics and no transfers; a manager's has the club,
      squad, training week, transfers and staff and no wardrobe or crates. **Your road to the top** on Home
      shows the next goal, and **Go there** opens the right page.
- [ ] New manager, **Starting your own club**: name, region, colour. You start with some money and no
      players. Sign five from **Transfers & Contracts** before the first match and lead them on match day.
- [ ] New manager, **Looking for a job**: **My Career** lists free jobs and also lets you start a club.
- [ ] As a player: **My Profile → Life after playing → Retire and become a manager**. It asks first, and
      refuses while a match is booked. The career continues as a manager with a link to your playing career,
      and is now listed under **Manager Career**.
- [ ] Leave your own club from **My Career**: somebody else takes it over.

### Manual test checklist (Milestone 11 — recorded statistics)

- [ ] Play a career fixture. Take several shots, land hits and complete the match. Return to
      **Career Hub → Statistics** and check K-D-A, ADR, KAST, accuracy and the recent-match score.
- [ ] Check the weapon breakdown and the performance rating on your player profile. Find an
      AI opponent in the Players browser and verify their profile also shows the recorded match.
- [ ] Reopen the career and confirm the recorded match remains visible. A practice match from
      Teams leaves the statistics unchanged.

### Manual test checklist (Milestone 12 — career development)

- [ ] From **Career Hub → Player Profile**, pick a focus and choose **Train today**. Check that
      the selected perceived attribute increases and training is marked complete for the day.
- [ ] From **Players**, select an AI professional and choose **Scout player**. Verify that the
      report updates confidence and the perceived attributes, and persists after reopening. A
      tier-1 regular is read closely; a player who has barely played is read loosely, and the
      estimate can even move the wrong way.
- [ ] Complete an amateur fixture. Check the ELO change on Home and the recorded rating in
      Statistics. Verify that training and scouting are available on the new career day.

### Manual test checklist (Milestone 13 — league schedules)

- [ ] In a career created from the shipped database, open **Career Hub → Competitions**.
      Check that **Northstar Pro Series** opens on 1 February, shows 16 entrants and has 15 rounds.
- [ ] Switch rounds and check that dates and pairings update. Reopen the career and verify the
      same schedule.
- [ ] **Calendar → Continue** a few times: the date and time in the top bar move on, "Recent
      results" fills with BO3 scores, and the Competitions standings change to match.
- [ ] Over a few weeks, stronger organisations should mostly beat weaker ones, with some upsets.
- [ ] Schedule an amateur match on Home, then press Continue twice: it goes to the match and waits there until it
      is played.
- [ ] Choose **Europe West Challenger League**, then **Oceania Challenger League**. Check that
      the first has an eight-team table and the second shows its eligible field.
- [ ] Select an authored cup and check that its competition details and scheduling status appear.

### Manual test checklist (Milestone 14 — the living world)

- [ ] Start a new career, open **Calendar** and press **Continue**. It runs to the next
      morning at most and says why it stopped (a new day, a headline, or your match).
- [ ] **News** fills with signings, releases, extensions and season openings. The filter
      buttons narrow it to notable stories and headlines (★).
- [ ] **Teams**: an organisation's Form changes after its series, and its Reputation moves
      with results (upsets move it most).
- [ ] Keep pressing Continue past 1 January. It stops on the new-year headline. News lists
      retirements and the rookie class. **Players** → free agents now include 16–18 year olds.
- [ ] Over several months, a young AI player's perceived ratings tend to rise. A veteran's
      (31+) tend to fall.
- [ ] Queue on Home, then press Continue twice: it waits at the match until you play it.
- [ ] Most transfers ("X joins Org from Other Org for $…") come in January and July. A few
      appear mid-season, mostly from teams whose Form on Teams is Poor or Shaky. Those teams also
      sign better free agents ("… sign free agent X, and Y loses their place"). The buying organisation's Teams page lists the new player
      in its five and the displaced starter on the bench (or released).

### Manual test checklist (Milestone 14 — path to pro)

- [ ] Start a **Hyped prospect** career. Home shows an **Offers** card with your visibility.
      Play at least three amateur matches, then press **Continue** on the Calendar until an organisation
      invites you to a trial (a headline stops Continue).
- [ ] On Home, **Accept trial**. "Your next match" shows the trial alongside four of that
      organisation's starters. Play it on the map it names.
- [ ] Play well (or win): a contract offer arrives. Play badly: the organisation passes and a
      headline says so. **Sign** the offer. Home says you are under contract, and the Teams page
      lists you in the organisation's starting five.
- [ ] Press **Continue**: it stops on league match day. Play map 1 of the BO3. Map 2 is booked
      straight away on the same day. Once one side has two maps, the series appears in
      Competitions and the Calendar's recent results, and the clock has moved on.
- [ ] On a contract offer, press **Ask for more** once. Either the salary rises and is marked
      "(final)", or they refuse and the offer stays. Sign it. On the first of the next month
      your Home **Balance** grows by your salary.
- [ ] **Teams** shows each organisation's balance, monthly income and wages. Transfer stories in
      News name the fee ("… for $85k"). The buyer's balance falls by it and the seller's rises.
- [ ] Start a **Long amateur grind** career: there are no invitations until amateur results build
      your visibility.

### Manual test checklist (People)

- [ ] Start a **new** career. Open any AI player: **The person** shows descriptors (e.g.
      "Driven · Loyal"), background, drive, career goal, mood with a reason and how they speak.
- [ ] After a few months of Continue, players have **Relationships** (friends and rivals) and a
      team's Squad tab shows a **Dressing room** and a Mood column.
- [ ] News shows people stories: friendships, tension, unsettled players, streams, burnout,
      mentoring, goals achieved. A player's News tab lists their **Interviews**, and different
      players sound different.
- [ ] Over a season, some unsettled players leave at contract end ("turns down a new deal"), and
      some loyal players turn down moves.

### Manual test checklist (Training ground)

- [ ] Sidebar headings (CAREER, ME, WORLD, DATA) collapse and expand when clicked.
- [ ] Training → Start flick range: a 3-second countdown, then one target at a time; each kill
      moves it. After 60 s the result screen shows a score, kills, accuracy and headshots, and
      says it was saved. "Go again" restarts; "Leave training" returns to the hub.
- [ ] Reaction test: shooting before the target appears counts a false start; the HUD shows
      each rep's time.
- [ ] Tracking lane: the strafing target drops and stands up again; damage and accuracy count.
- [ ] Movement course: the clock starts when you leave START, checkpoints count in order, a
      fall puts you back on the last checkpoint, FINISH ends the run. Every jump is makeable.
- [ ] Scrim: pick an organisation, play the MR8 match; the result appears under Recent sessions.
- [ ] Recent sessions lists every run. A "World's view" change follows how the run went: a run
      near your record moves it more than a fluke, and a repeat the same day moves it less.
- [ ] Scrim with your own team: the result line can say "closer to …" or "friction with …".
      A big win warms people up, a heavy loss upsets volatile teammates, and outplaying an
      ego-driven teammate can annoy them.

### Manual test checklist (Your room and outside)

- [ ] Open a career: you stand in your room as your everyday character. Walk with WASD, hurry with Shift, look with the
      mouse; the wheel goes from over the shoulder to your own eyes.
- [ ] Go to the desk and press E: the view moves to the screen and the career menu opens. **Your room** at the bottom left
      of the menu brings you back to the desk.
- [ ] Wardrobe, shelf, and calendar: each opens its page. The bed lets time pass right there and the top of the screen says why it stopped;
      Escape → **Let time pass** does the same anywhere.
- [ ] Late in the day it is dark outside. After joining a club its colours are on the wall, and cups you win are on the shelf.
- [ ] Settings → Graphics → **A career opens in your room** off: careers open straight in the menu.
- [ ] The door in your room leads to the living room, its front door to the map. Travel to each place and go through every
      door in it; signs say what there is to do. **Walk on** in the menu leads back to where you were.
- [ ] Escape → **Travel** opens the map anywhere. Late at night the gym, shopping centre and arena are closed.
- [ ] The map names people you know; go there and they are in one of the rooms.
- [ ] Gym, with a club: work out with a teammate (once an evening), also on the Teammates page.
- [ ] With a club its house is open. Go in the morning or early afternoon of a day with practice: the squad is at the
      computers. Press E near somebody to hear them, and again to see their page. Late at night nobody is there.
- [ ] On the day of a match the corner of the screen and the map say where it is. From two hours before kick-off the team is in the
      arena's team room; on the stage behind it the match can be waited for and played (managers: led). The board next to the
      arena's way out lists the day's matches. A matchmaking game is started at the gaming centre.
- [ ] New manager career, **Looking for a job**: up to three clubs are looking on the first day and Home names them.
- [ ] A manager without a club hears of free jobs on Mondays, and one whose club is short of five players is reminded to sign some.
- [ ] Does walking feel right (speed, turning, camera near walls)?

### Manual test checklist (Aim trainer)

- [ ] Main menu → **Aim Trainer**: play Grid. The score, its grade and the line of scores are there when you come back.
- [ ] Play each of the other new drills once: Small corrections, Target switching, Spray control, Peekers, Stop and shoot,
      Pressure. Does each make sense at once, and does the score feel fair for how you played?
- [ ] Your own mouse settings, crosshair and weapon feel are the same as in a match.
- [ ] In a Player Career → Training: **Your measured level** changes after a few runs, more than what the world believes.

### Manual test checklist (Hub layout and navigation)

- [ ] Start or continue a career. The top bar shows Back / Forward, the page title, the date and time,
      **Holiday** and **Continue ▸** at the top right; the sidebar groups pages under CAREER,
      ME, WORLD and DATA.
- [ ] Continue passes time and the line under the top bar says why it stopped.
- [ ] Holiday → "Until the next inbox message" stops on a headline; "1 month" runs 30 days
      unless your match is due; "Until the end of the year" lands on 31 December.
- [ ] Teams → click a team → Squad → click a player → Stats, Maps, Career, News tabs →
      Compare… → search a second player → the side-by-side table. Back walks all the way back.
- [ ] A team's Matches tab → click a result → the match report (map scores, MVP, moments,
      player lines). Player names there open their pages.
- [ ] Names in Competitions standings, brackets, top performers, the Calendar and News are links.
- [ ] Inbox lists your match, open offers, stories about you and the headlines. My Team shows
      your organisation once signed, or a free-agent notice.

### Manual test checklist (Round-by-round simulation)

- [ ] Start a **new** career and Continue through a few league weeks. Calendar → Recent results
      shows every map's score (sometimes overtime, e.g. 12–10) and the series MVP.
- [ ] Results vary: favourites usually win, but News reports upsets, star performances,
      aces and 1v4 clutches.
- [ ] Players → a pro: **Simulated form · last 90 days** shows maps, rating, K–D, openings,
      clutches and morale. A player on a hot run is rated higher by the world a month later.
- [ ] Competitions → a running league: **Top performers** lists the best average ratings.
- [ ] A month of Continue takes a moment longer than before (every map is played round by
      round), with no errors in the console.

### Manual test checklist (Community content)

- [ ] Main menu → **Community Content**: your maps, tactics and worlds are listed. Tick a tactic, name the pack,
      Save the pack…: the message says 2 items (the tactic and its map).
- [ ] Give the file to a friend (or use another Windows account): Open a pack… shows what is in it, Install what
      is ticked, and the map is under FPS Sandbox → Your maps.
- [ ] Build and save a map with both spawns and two bombsites, then Database Editor → your database → Maps matches are
      played on: tick it. Publish, start a career in that world, and series are played on it.
- [ ] Take out: says what is deleted and what stays, and then does that.

### Manual test checklist (Watching a match in 3D)

- [ ] Manager Career, on a match day: Home → Match Day → Start the map → **Watch in 3D**. The map loads and the
      round plays: names over heads, health at the sides, kill feed, clock and bomb.
- [ ] Buttons and keys: Pause (Space), Speed, Camera (C: action, player, above, free), Next player (Tab), Skip round.
- [ ] Time-out, then wait for the round to end: you are at the bench, can talk and change the style, and Back to
      the game returns to 3D. Half-time does the same.
- [ ] Back to the bench (Esc): the score, kills and endings are what you saw.

### Manual test checklist (Talks with players)

Start a new Manager Career (older saves lack this).

- [ ] Bench someone ambitious and let the weeks run: the calendar stops, and Home shows that they want to talk, what they say and
      what you can answer. A promise or a rise appears only when you decide line-ups or contracts.
- [ ] Your news says how they took it; their page remembers it. Leave a talk unanswered for a week: it is remembered too.
- [ ] Home shows what the dressing room thinks of you, and the owner's deadline after a warning.
- [ ] News → a club in trouble warns its manager, and weeks later keeps or dismisses them.

### Manual test checklist (Stories to follow)

- [ ] After a few months, News and Home show **Stories to follow**. Follow one for some weeks: it changes and ends when the thing itself does.
- [ ] On the first of a month, News names the player and the team of the month.

### Manual test checklist (Life stories)

Start a new career (older saves lack this) and take a holiday of a few months.

- [ ] A player page → Overview shows "Their story": places won and lost, titles, being let go, goals reached or given up.
- [ ] The career goal changes over time, and some name a club or a player.
- [ ] News about a transfer or a refusal says why.
- [ ] As a manager: bench or release someone, then look at their story and mood, and later try to sign them back.

### Manual test checklist (Rivalries and interviews)

- [ ] Play or Continue until a big upset, a series against a rival or a title of your club: Home shows **The
      press want a word** with four answers and No comment. Answer: News quotes you, and your news says who
      liked it.
- [ ] Two days before a rival or an event at a venue, Continue stops: the press want a word.
- [ ] Talk big, then play the next series: your reputation follows the result, and News says so.
- [ ] After some months, Teams → a top club → Overview lists its **Rivals** with the record between them.

### Manual test checklist (Competition formats and the Universal Ladder)

- [ ] Competitions → **F2F Universal Ladder** (from 3 February): every organisation is in it. After each
      round the table shows records, ratings and places gained. In October the best eight play its finals.
- [ ] Competitions → the **Masters** (June): a Swiss stage of best-of-1s, with best-of-3s when a team can
      go through or out; three wins go through, three defeats go home.
- [ ] Competitions → the **Invitational** (July): an upper and a lower bracket and one grand final.
- [ ] Database Editor → Competitions: choose how a cup is played, set its series lengths and 12 rounds in
      a half, publish and start a career from it. Its matches are won at 13.

### Manual test checklist (Cups, promotion and life under contract)

- [ ] Start two new careers from the same database. Teams shows different tiers for a few
      organisations, and News on day one differs.
- [ ] Competitions → the **Cup** (from 17 February): a bracket with every organisation. Continue: each
      round fills in, then **Final placings** with prizes, and News names the winner and the
      beaten finalist.
- [ ] Competitions → a regional **Open** in June: a short field gives the top seeds byes. A tier 4
      winner is promoted to tier 3 (News).
- [ ] After a Challenger League or the Northstar Pro Series ends, News reports promotions and
      relegations. Next season's league includes the promoted sides.
- [ ] Signed to a tier 3 or 4 organisation with high visibility, wait for a **transfer offer**
      on Home (fee shown). Accept it: you join the new organisation and the fee goes to the
      old one.
- [ ] 60 days before your contract ends: a renewal offer on Home, or a headline that you will
      be released.
- [ ] Lose your place (see "Manager, agent and loans"): your organisation's series are then simulated without you.

### Manual test checklist (Season endings and spending)

- [ ] Use Continue (and Simulate match if you are signed) until a league's last round has
      been played. News reports the champions. Your own organisation's finish is a headline.
- [ ] Competitions → that league shows **Final standings** with a Prize column and a **Season
      records** table with champion, runner-up and third. Pick a champion's player on Players:
      their profile lists the honour.
- [ ] Win an amateur match: Profile → **Your money** rises by $150.
- [ ] Hire a **Personal coach**: the first month is charged, and each drill now says more about
      you (a bigger "World's view" change for the same run). Hire a **PR agent**: on the 1st both fees are charged. Your
      reputation moves with the month you had: a busy, strong month sells best, a quiet one
      barely moves it, and a reputation far above your level can drop.
- [ ] Book a **Bootcamp**: nothing changes by itself. The button shows when the next one is
      available, and the Training Ground shows a Bootcamp card (0 of 5, days left).
- [ ] Play each drill and a scrim within the week: each first session says "bootcamp session
      N of 5". The last says "bootcamp complete" with a verdict on the week (strong, in line or
      rough; steady or erratic) and a confidence change, and a news item appears. A camp left
      unfinished shows "ended with N of 5".
- [ ] Let your balance run out: on the 1st the services end with a headline.

### Manual test checklist (Simulate match — development option)

- [ ] With a match pending (amateur, trial or league), Home → "Your next match" and the Calendar
      show **Simulate match (testing)**. Pressing it reports the score(s) and moves the clock on.
- [ ] For a league series, one press simulates every map and the series score appears in
      Competitions. Your reputation on Home can change with the result.
- [ ] Simulating an amateur match changes your ELO on Home (up for a win, down for a loss).
      Statistics records nothing for it.
- [ ] A simulated trial counts a win as a pass (a contract offer follows) and a loss as a fail.
- [ ] Press Continue → Simulate → Continue repeatedly to move through weeks quickly.

### Manual test checklist (Milestone 16 — map creator tools and Kilnmarket)

Automated tests cover every operation below headlessly; these checks are for feel and visuals.

Editor (Creation Studio, start from **Open → Sandbox Arena** or a blank map):

- [ ] Click a piece, Shift+click more, and drag a box over empty space. Selected pieces are outlined.
- [ ] Drag a multi-selection, press **R**, **Ctrl+D** and **Del**; one **Ctrl+Z** undoes each.
- [ ] **Ctrl+C**, open another map, **Ctrl+V**: the pieces arrive under the cursor.
- [ ] Place a stock prefab (palette → PREFABS). It selects as one unit; Alt+click picks one piece.
      Save a selection as a prefab, save the map, reopen: the prefab is still listed.
- [ ] **G / T / X** gizmos: drag the axis handles and the rotate ring. Change **Grid** and
      **Angle** and confirm drags and **R** follow them.
- [ ] Hover near a grid corner. The cross marks the same snapped point used when you place or
      start drawing. Place a floor from the palette and draw a floor beside it. Both walking
      surfaces should meet the grid height. With **Snap to surface** on, both can match a
      raised surface; turn it off to use the build grid.
- [ ] With **Snap to surface** on, place a crate on a block. With **Snap to edge** on, drag a
      wall near another and watch it close the gap.
- [ ] In **Top view**, use **Draw floor (3)** and **Draw block (5)** to drag rectangular
      footprints. Use **Draw wall (4)** to drag between two endpoints, including a diagonal.
      Change thickness or height in the palette. Check that each drag previews its dimensions
      and takes one undo. Press **Esc** mid-drag to cancel.
- [ ] Use **Tools → Surface (6)** to click the corners of an irregular floor. Raise or lower the
      build grid with **PgUp / PgDn** and hold **Alt** when clicking to use that height. Press
      **Enter** to finish, **Backspace** to remove a corner, or **Esc** to cancel. Walk up the
      slope in playtest and verify that its cutouts stay open.
- [ ] **Shape (7)**: click any outline, press **Enter**; it rises to the height set. In the
      Inspector press **Add a step on top** twice for a stepped ruin; a negative inset makes a lip.
- [ ] **Path (8)**: click along a line, using **PgUp / PgDn** and **Alt** for height, then **Enter**.
      Walk its bends and slopes in playtest. **Round (9)**: drag from the middle outwards.
- [ ] **Cut (0)** with nothing selected: outline a pit in a floor, press **Enter**. Select one wall
      and cut a doorway: only that wall changes. One **Ctrl+Z** undoes each cut.
- [ ] Select some floors, press **Fill round these floors**, then **Grow plants along the walls**
      and **Plant trees on top**. The floors, ramps and stairs stay open.
- [ ] Click empty space and set the **Sun colour** and **Ambient colour** in the Inspector.
- [ ] Open **Tools → Brush** to enter a mesh in map coordinates. Select the brush and use
      **Edit brush geometry** in the Inspector to change it. Save, reopen, and check that its
      rendering and collision match in playtest.
- [ ] Place double doors and change **Left leaf swing** and **Right leaf swing** independently in
      the Inspector. Check the opening from both sides in playtest.
- [ ] Select one piece and type exact position, rotation and size in the inspector. Select
      several and use the group position and **Apply rotation** fields.
- [ ] **M**, click two points: the line shows distance, height and run time. **Tab** toggles the
      top view; right-drag pans and the wheel zooms.
- [ ] Place pieces from every palette group. Walk into doorways, arches, vehicles and stalls in
      a playtest and check that what you see is what blocks you and your shots.
- [ ] Place a **Floor** and a **Wall** from the geometry palette. Select a piece and choose
      a finish under **Texture** in the Inspector. Select both, apply a different finish,
      and undo. Reopen a saved map with the original textured floor or wall types to check
      that they still render.
- [ ] Place the lidded jar, hooped barrel, braced crate, workbench, shelf and trough from
      **Props**. Apply **Fired clay**, **Weathered timber** or **Cut limestone** with the texture
      picker. Check the surface detail near a light and verify the shelf gaps in playtest.
- [ ] With nothing selected, change the sun direction and height, and place a lamp in a roofed area.
- [ ] Add a layer, move pieces to it, hide it and lock it. Hidden pieces still exist in a playtest.
- [ ] Edit without saving, wait a minute, close the game from the task manager, relaunch and
      open the studio: it offers to recover the work.
- [ ] Choose **Defence** and **Spawn 3**, then **Playtest**: you start there. Return to the editor.
- [ ] Tick **Navmesh**. Draw a wall through an open route, then undo and redo it. The overlay
      should update after each edit. Green is where bots can go from a spawn.
- [ ] Build a platform with no stairs and **Validate**. It is reported as bot-unpathable or
      unreachable. **Timings** lists routes based on the latest layout.
- [ ] Tick **Bots** next to **Playtest**. Pick a team and spawn, then play an unsaved draft
      against bots. Check that they route around drawn geometry and defenders use a placed
      hold point. Restart the match, then choose **Return to Creation Studio** and check
      that the draft and navmesh overlay return. Undo and redo the wall again.
- [ ] Place callout areas, tactical anchors and AI hints. In a playtest the HUD (bottom left)
      names the area you stand in.
- [ ] In **Tactics**, click near an anchor: the waypoint snaps to it and the list shows the area
      and anchor. Save the tactic, return, delete that anchor, save the map: a dialog names the
      tactic and step. Reopen the tactic in Tactics: it opens with the same warning.

Kilnmarket (official map):

- [ ] **Main menu → FPS Sandbox** opens the map select screen. Pick **Kilnmarket** and walk it;
      go back and pick the Sandbox Arena and one of your saved maps.

- [ ] **Creation Studio → Open → Kilnmarket**. Fly through it and use the top view. Check the
      layout reads as three lanes and that nothing floats, overlaps oddly or z-fights badly.
- [ ] Playtest from an attacker spawn. Run the Salt Road to the Kiln Gate, Potter's Passage up
      the steps into the Kiln Yard, Spice Row to the Dogleg, and Tanners' Lane through the
      Culvert into the Cistern. Compare your times with the roadmap table.
- [ ] Playtest as a defender. Reach both sites, climb to the Overlook, and rotate through the
      Weighhouse and Dyers' Cut. Check the defender spawn cannot see down the middle.
- [ ] Judge the sightlines: the Salt Road duel lane, the Culvert exit under the Overlook, and
      the cover for planting and retaking on both sites. Note anything too open or too closed.
- [ ] Check the lighting: the Culvert and Weighhouse are dim but readable.
- [ ] From the FPS Sandbox pause menu choose **Practice on: Kilnmarket** and start a practice
      match. Bots should reach both sites, plant, hold and retake.
- [ ] **Career Hub → Home**: schedule an amateur match with Kilnmarket selected and play it.

Afterhours and Whiteout (official maps, redesigned):

- [ ] **FPS Sandbox → Afterhours.** Walk the canal from the Old Moorings to the Canal Mouth and leave it by each of
      its five steps. Reach A by the Boat Door, the Stage Door, the Red Carpet and the Green Room, and look down on it
      from the Balcony. Cross the middle on the train, and drop through its doors.
- [ ] **FPS Sandbox → Whiteout.** Go down from the summit without using a piste: jump every ledge, ending in the cable
      station from the Ski Run. Then climb back up as a defender through the hotel. Cross the Crevasse by both bridges
      and underneath.
- [ ] On both: can you get stuck, or out of the map? Does either still feel like lanes? Is anything hard to see
      against the neon or the snow? Then play a practice match with bots from both sides.

Jadewell (official map) and the maps in play:

- [ ] **FPS Sandbox → Jadewell.** Cross the Well by all three trunks and drop in from its rim. Reach B by the Moss
      Steps, the Garden Steps and the Priest's Stair, and A by the Sun Stairs, the aqueduct from the palace loft and
      the Rim Stair. Does it still feel like lanes anywhere? Can you get stuck or out of the map? Look for the volcano (north-west) and the rainbow (north-east).
- [ ] Brush past ferns, grass and vines: they never stop you or a bullet.
- [ ] Practise a match with bots on it from both sides. Is anything hard to see against the green?
- [ ] In a **new** career, **Team Week → Maps** names the map that is resting and the day it changes. On 1 July
      and at New Year the news says which map came back, which one rests and why.

Switchyard and Kestrel Keep (official maps):

- [ ] **FPS Sandbox → map select** lists Kilnmarket, Switchyard and Kestrel Keep.
- [ ] Switchyard: enter the Machine Hall (A) by the Loading Gate, the Breach, the Coal Door,
      the Pump Door and the North Door; climb to the Control Deck by the inside stair, the West
      Stair, the Deck Ramp and the angled Service Stair. Reach the Turbine Vault (B) by each
      door: the Freight Ramp to the Junction (Main and East Doors), the Coal Stair and the Coal
      Chute to the Coal Tunnel (West Door), the Cable Gallery loop, the East Culvert, the North
      Stair, the West Stairwell and the Vent drop. Climb the vault gantry. Judge the map's size
      and whether the attackers' 11 s to the first doors feels right.
- [ ] Kestrel Keep: run the West Gate road, the Breach, the Undercroft tunnel and the Orchard
      Walk. Walk under both raised portcullises. Climb to the Gatehouse gallery and the
      Tiltyard rampart and judge their sightlines over the market and site A.
- [ ] Cluts: enter the Dispatch Yard (A) by the Hoist Gate, Dispatch Bend and the Yard Door
      (along the Ramp Yard beside the Dispatch ramp). Reach the Darkroom (B) by the West Shaft
      stair and Cable Passage, the Dispatch ramp, the North Stair and the Pump Stair in the east
      lane. Check the lettered signs read correctly and judge the defenders' 7.7 s to B.
- [ ] Cluts (revision 12): walk round the Plate Receiving House (curved wall, roof, stair door
      and Packing Room), drop down the Tide Well into the Gauge Chamber and walk back through
      the plate works, climb the Exchange Terrace and the A loading dock, and judge whether the
      streets now read as a real place (wall heights, rooflines, windows).
- [ ] Cluts (revision 13): check the yard walls (piers, plinth, coping) read as walls, not
      buildings, and that you cannot see over them when jumping. Check the perimeter buildings'
      windows and doors face the streets.
- [ ] **Creation Studio**: place a Window, a Door and a Wall pier. Change the window's panes and
      shutters and the door's panels and fanlight in the inspector; walk over a door step.
- [ ] Cluts (revision 14): walk from Lens Delivery straight into the Tide Office yard; judge the
      brick, granite and paving relief up close and at a distance, and the uneven coping.
- [ ] **Creation Studio**: set Surface relief on a brick wall to 0, 1 and 3 and compare; place
      Coping stones and change their stone length and seed.
- [ ] Cluts (revision 15, 17): check the dirt, gravel and flagstones meet the road level, with no
      raised edges; walk the sett roads, the gravel lanes and the dirt yards; run and jump
      over the mounds in the Tide Office and Weighbridge yards and check nothing snags; judge the
      new lighting indoors (Receiving House, plate works) and outdoors, and the frame rate.
- [ ] **Creation Studio**: place Uneven ground (mounds) on a floor and change its height,
      distance between mounds, flat border, seed and oval option; try the five new ground
      textures; change Distance haze in the map's lighting.
- [ ] Cluts (revision 16): walk the Dispatch Lane, the Ramp Yard and the Goods Ramp house down to
      B; play A in its new place in the middle of the Dispatch Yard (attack through the Lane
      Mouth and Yard Door, defend from the Hoist Gate) and judge whether it is fair.
- [ ] Cluts (revision 18): check the dirt and gravel patches have no straight or square edges;
      walk the map for props that block a doorway or snag movement; play A in the Harbour Office
      yard (attack from North Lane, the Stair Head and the Harbour Gate, defend from the Dispatch
      Yard) and judge whether the defenders' 6.5 s lead at A is too generous.
- [ ] All maps (lamps and street life): walk each map and judge whether any spot still looks too
      dark, whether lit lanterns in daylight look right, and whether any new prop blocks a
      doorway, snags movement or gives a cheap angle. On Cluts, check the Exchange Terrace and
      loading-dock doors open at deck height and that no yard wall still carries a door.
- [ ] **Creation Studio**: place each lamp fixture (Wall lantern, Street lamp, Hanging lamp, Caged
      bulkhead lamp, Brazier) and change its brightness, range and colour; place the new props
      (pallet, sacks, planter, park bench, notice board, bollard, washing line).
- [ ] Practice matches on both maps: bots reach both sites, plant, hold and retake.
- [ ] **Creation Studio**: place each new piece from the palette (battlement wall, round tower,
      gate with portcullis, railing, catwalk, pipe run, storage tank, shipping container, tree,
      banner). Change the merlon height, portcullis clearance and catwalk railings in the
      inspector.
- [ ] Place a stair steeper than 24°: Validate warns and says how long it should be.

### Manual test checklist (Controls and noclip)

- [ ] **Main menu → Settings → Controls**. Click an empty slot next to an action and press a key: both
      keys now work in game. Fill all four slots for one action.
- [ ] Bind a key another action uses: the message says which action lost it.
- [ ] While a slot says "press…", Esc cancels and Backspace clears it. **Default** resets a row,
      **Reset controls to defaults** resets everything.
- [ ] Quit and relaunch: your bindings are still there.
- [ ] In the FPS Sandbox press Esc → **Settings**, change a key, go back and use it without
      leaving the map.
- [ ] In the FPS Sandbox press **V**: fly through walls with WASD, Space up, Ctrl down, Shift
      faster. Press V again to drop. In a practice match V does nothing.

### Manual test checklist (Weapons, Coats and Magnets)

- [ ] **Main menu → Armoury**. Step through all ten weapons: each shows its factory finish.
      Drag to turn the weapon and use the wheel to zoom.
- [ ] Pick a slot, click a Magnet, and check it sits on the weapon where the ring is. Fill all
      five slots with different Magnets, remove one, then **Save customisation**.
- [ ] Quit, relaunch, open the Armoury: the Magnets are still there.
- [ ] The Coat list shows only **Factory finish**. Export a PNG from a simplified kit at its
      original size and use **Import a Coat PNG made with the kit…**: it appears in the list
      and on the weapon, with the Magnets still on top.
- [ ] **FPS Sandbox → Esc**: choose a primary and a secondary from the two weapon lists. Keys
      1 and 2 switch between them. Check each of the ten in first person.
- [ ] Press **F** to inspect: the weapon turns to show both sides with your Magnets.
- [ ] Fire, reload and switch weapons with each one. In a practice match, buy them (B).
- [ ] Judge the first-person position of each weapon and the Magnet slot positions and sizes;
      note any weapon whose slots should move.

## Project layout

```
addons/godot-sqlite  SQLite GDExtension (Windows + Linux x86_64 binaries only)
src/core      App autoload (scene routing), input actions
src/ui        Theme builder, UI helpers
src/career    Career database: SQLite layer (db/), repository, records, catalogues, traits,
              world generation (generation/), saves, human career, match setups
src/world     Shared 3D building blocks
src/maps      Map document format, builder, validator, storage, edit controller
src/combat    Weapons, spread/recoil, damage, health, armour, hitboxes, hitscan, shooting tally
src/rules     Competitive rules: MatchRules (format/economy data), ShopCatalog, MatchState
src/statistics  Round-event reduction, career counters and the F2F performance formula
src/ai        Bot AI: navmesh baking, skills, aim model, BotController (individual combat)
src/tactics   Versioned, map-bound tactic documents, save/open and navigation preview
src/orchestration  MatchSetup / MatchResult contracts
src/net       career_sync (career host) and match (in-match netcode), kept separate
scenes/       main_menu, career_select, career_hub (+pages), fps_sandbox, creation_studio, database_editor
tests/        Headless test runner
tools/        Validation script
docs/         Vision, architecture, roadmap
```

## Legal

All rights reserved. This is a proprietary commercial project; no open-source licence is granted.
All game content is original. Frag to Fame is not affiliated with Valve, Counter-Strike or LIGA.

Third-party components (must be credited in the shipped game):

| Component | Licence | Location |
|---|---|---|
| Godot Engine 4.7.2 | MIT | engine |
| godot-sqlite 4.9 (Piet Bronders & Jeroen De Geeter) | MIT | `addons/godot-sqlite/LICENSE.md` |
| SQLite 3.51 | Public domain | bundled in godot-sqlite |
