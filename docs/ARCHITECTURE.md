# Frag to Fame — Architecture

> Living document. Update it whenever a module boundary, data format or ownership rule changes.
> Sections marked **(planned)** describe intended design that is not implemented yet.

## 1. The big picture

F2F is three applications sharing one executable, plus a persistent world that belongs to none of
them:

```
                         ┌────────────────────────────┐
                         │      Career World (data)   │  authoritative on the CAREER HOST
                         │  players, orgs, fixtures,  │  (SQLite, planned)
                         │  stats, calendar, history  │
                         └─────────────┬──────────────┘
                     repository API    │   (no Godot scene types cross this line)
          ┌────────────────────────────┼─────────────────────────────┐
          │                            │                             │
┌─────────▼─────────┐      ┌───────────▼────────────┐     ┌──────────▼───────────┐
│    Career Hub     │      │  Match Orchestration   │     │   Creation Studio    │
│  2D menus / pages │      │ MatchSetup ─► runtime  │     │ map editor, tactics  │
│  reads view-models│      │ MatchResult ◄─ runtime │     │ editor (local only)  │
└───────────────────┘      └───────────┬────────────┘     └──────────┬───────────┘
                                       │                             │
                           ┌───────────▼────────────┐     map/tactic files (versioned)
                           │      FPS Runtime       │◄────────────────┘
                           │ 3D match, bots, rules, │  hosted by a participating player's PC
                           │ event stream           │  (Godot high-level multiplayer, planned)
                           └────────────────────────┘
```

Key rules:

1. **The career world never references scenes or nodes.** It is plain data plus pure logic.
2. **The FPS runtime never touches the career database.** It receives a `MatchSetup` and emits a
   stream of match events and a final `MatchResult`. Orchestration translates between the two.
3. **The Career Hub reads data through a repository/view-model layer**, never by poking at the
   database directly from UI code.
4. **Creation Studio output is a file** (map/tactic document with a stable ID and version), consumed
   by the runtime exactly as community content would be. Official maps use the same path.
5. **Two separate networks**: career sync (career host ↔ clients, low-frequency, transactional)
   and match netcode (match host ↔ match clients, real-time). They share no state or code paths.

## 2. Current implementation (Milestones 1–6, 8–12)

```
project.godot                 Forward+, typed-GDScript warnings, App autoload
icon.svg
assets/weapons/, assets/magnets/   Runtime weapon models, Coat zone masks and Magnet artwork
authoring/coat_kits/           Coat kits and templates for artists (.gdignore: never imported or exported)
data/weapons/, data/coats/     Magnet slot data; official Coat records
src/
  cosmetics/                  WeaponModels, WeaponVisual, CoatLibrary, MagnetCatalog, CosmeticProfile
  core/app.gd                 Autoload "App": scene routing, app-wide setup (theme, input)
src/core/input_actions.gd       InputActions: action names + default bindings, registered at boot
  core/ids.gd                 Ids: stable "<prefix>_<time><random>" string IDs
  ui/f2f_theme.gd             F2FTheme: builds the dark esports Theme in code (palette + variations)
  ui/ui_factory.gd            UIFactory: small helpers for cards, tables, stat tiles
  orchestration/              MatchSetup / MatchResult contracts
  net/career_sync/            CAREER SYNC (co-op): CareerProtocol, CareerSyncHost, CareerSyncClient,
                              CoopIdentity, career_sync_service.gd (autoload "CareerSync")
  net/match/                  IN-MATCH NETCODE: SharedMatch (a competitive match with friends), MatchPuppet;
                              MatchSession (free-roam listen server), RemotePlayerAvatar
  world/block_builder.gd      BlockBuilder: textured static box geometry helper
  maps/                       MAPS: PieceCatalog, PieceShapes, MapMaterials, MapDocument (f2f.map v2),
                              MapBuilder, MapValidator, MapStorage, MapAutosave, MapTemplates,
                              MapEditController, MapSnapping, MapClipboard, MapPrefabs, MapLighting, MapSkies,
                              MapZones, MapTactical, OfficialMaps
  ai/map_analysis.gd          MapAnalysis: navmesh reachability, islands, route timings
  ai/map_space.gd             MapSpace: how tight a map plays (lane widths, open ground, sightlines)
  tactics/                    TacticDocument (f2f.tactic v2), TacticStorage, TacticPreview,
                              TacticCompatibility
data/maps/official/           Official maps: ordinary saved map documents
  combat/                     COMBAT: WeaponDefinition/Catalog, WeaponState, ShooterMotion,
                              DamageModel, DamageInfo, Health, Hitbox, Hitscan,
                              WeaponController, CombatTally
  rules/                      COMPETITIVE RULES: MatchRules, ShopCatalog, MatchState (pure)
scenes/
  main_menu/                  Main menu (Career Hub / FPS Sandbox / Creation Studio / Quit)
  career_hub/career_hub.*     Sidebar + page host
  career_hub/pages/*.gd       One CareerPage subclass per section
  fps_sandbox/                Map-driven level, first-person controller (crouch, health, weapons),
                              target dummies, weapon effects/viewmodel, HUD + pause overlay,
                              MatchDirector + MatchHud + BombDevice (competitive matches),
                              MatchScoreboard (hold Tab), MatchSpectator (teammates after dying)
  database_editor/            World databases: drafts, organisations, players, competitions, publishing
  creation_studio/            Map editor: scene controller, MapEditorView, StudioUI, fly camera, grid
tests/run_tests.gd            Headless test runner (SceneTree script) over tests/suites/*
tests/test_suite.gd           TestSuite base: check(), wait_until(), scene helpers
tools/validate.ps1            Import, then every suite in its own process side by side (own user:// each)
tools/capture_screens.gd      Non-headless screenshot capture of key screens (developer aid)
tools/measure_performance.gd  Frame rate, slowest frames and weapon-swap cost on every map (needs a window)
```

### The world outside matches (Milestone 24)

- `HomeLife` (`src/career/`) reads what the human's room shows of the career into a plain dictionary (club, colour, cups,
  medals, date, minute, comfort 0–2) and their everyday look (`CareerCloset.LIFE`). `AroundTown` does the same for the club house and the street:
  who is there at this hour, the plan of the day, and what each of them says. Both only read.
- `WorldPlace` (`src/world/`) is a place built from such a dictionary alone: `HomeRoom`, `TownStreet` and `ClubHouse` make
  their things from boxes, with light by the minute, `spots` (what can be used), `stands` (where people can be) and `air()`.
  `WorldPerson` is somebody else in it, standing or walking by.
- `WorldWalker` is the body for life outside matches: walking pace, camera on a spring arm (wheel: over the shoulder to own
  eyes), a `CharacterAvatar` with `at_ease`. No weapons, health or match movement.
- `TownMap` (`src/career/`) is the town as data: places (map position, opening hours, for whom), rooms and their doors, and the
  things in them with the page of the interface each opens. `AroundTown.room(session, id)` gives a room its facts,
  `destinations` the travel map its entries; everybody is in one room at a time.
- `MatchNight` says what the town knows of a match day: the human's match (`own`: matchmaking at the gaming centre, the rest at the
  arena), whether the club is together there (`gathers`, two hours before kick-off; then nobody is at the club house) and the
  arena's `board`. The thing `match` starts it like Home does, or lets time pass until it.
- Time passes where one is: `WorldScene.pass_time` plays a `CalendarRun` on `CareerCalendarOverlay` and builds the room anew. With
  friends in the career the hub does it, because everybody has to be ready.
- How a room looks is separate: `WorldScene.make_room` takes `scenes/world/places/<id>.tscn` when it exists (`DesignedRoom`,
  markers say where things are), the built `HomeRoom`, `ClubHouse` or `TownStreet`, or else a `PlainRoom`. `RoomTemplate`
  and `tools/make_room_template.gd` write a scene to start from. For designers: `docs/WORLD_PLACES.md`.
- `scenes/world/` joins them and moves between places without a scene change: prompts, talking to people, subtitles, the monitor's picture (a `SubViewport`), and `App.open_hub_at(page)`; the hub opens at
  that page once, or lets time pass (`HUB_CONTINUE`). `App.enter_career()` begins at home or in the hub
  (`PlaySettings.ROOM`). `App.world_place` and `world_spot` remember the way back from the hub.
  Everything out there is also in the hub; a friend's match call sends a player there.

### Scene routing

`App.go_to(scene_id)` is the only sanctioned way to change top-level scenes. Scene IDs are
`StringName` constants in `app.gd`, mapped to paths in `SCENE_PATHS`. Routing always resets the
mouse mode to visible so a scene can never leave the cursor captured for the next one.

### UI construction

Top-level UI is built in code from small `.tscn` roots. Reasons: hand-authored scenes stay
diff-friendly, theme usage is consistent, and pages are trivially data-driven. The theme is built
once by `F2FTheme.build()`, assigned to the root `Window` and merged into the default theme
(`ThemeDB.get_default_theme()`), because Controls under a `CanvasLayer` do not inherit the Window
theme.
Named type variations (`TitleLabel`, `CardPanel`, `SidebarButton`, …) are the styling vocabulary;
avoid per-node colour overrides.

### Career Hub pages

`career_hub.gd` holds a `PAGES` registry (id, label, sidebar group, script). Each page is a
`CareerPage` (`VBoxContainer`) that builds itself in `build_page()`. Adding a section = add a
script + a registry entry. The career pages get their world data through `App.career.repo`.
Sidebar icons live in `UIFactory.PATHS`. The sidebar scrolls independently and keeps Main Menu
accessible. The Inbox badge counts `CareerInboxPage.actions()` on navigation and when player
fixtures or offers change on Home. It counts decisions, independent of headline readership.
Pages render a "no career open" card when no career is loaded.

- **Routes:** a page is opened by route, `{page id, args}` (for example
  `{"team", {"org_id": …, "tab": "squad"}}`). The hub keeps a history (Back/Forward, 60 entries)
  and rebuilds the current route on `refresh()` after the date moves.
- Entries with an empty group are reached through links only: `team`, `player`, `compare` and
  `series`. Each must render with no args.
- **Links:** `CareerPage.link`/`link_table`/`story_table` make clickable names (`NavLink`
  `LinkButton`s) that call `go(page, args)`. The page finds the hub through the
  `career_hub` group. Tabs (`add_tabs`) re-open the same page with `tab` merged into its args.
- **Continue and Holiday** live in the top bar. Holiday is `CareerCalendar.holiday` via
  `App.begin_holiday`; like Continue it never plays the human's match. Both are a
  `CalendarRun` (career layer, no Nodes): `step()` runs one event (or one simulated match of the
  human's on a development holiday) and holds the stop rules; `run_all()` is what the
  synchronous calls use. The hub's buttons take a run from `App.begin_continue` /
  `App.begin_holiday`, play it on `CareerCalendarOverlay` (a CanvasLayer over the hub: a
  clock that runs through the hours, a tear-off page that flips to each new day, the month, the day's top
  story, Stop sets `stop_requested`), then hand it to `App.finish_calendar_run`, which announces the new
  date. What has happened is committed wherever a run stops.
- **The clock.** A career has a time of day (`CareerRepository.now()` = (day, minute), save meta `clock`; a new career
  starts at midday, `CalendarDay.MIDDAY`). Continue passes time, not days: it stops at the minute something reaches a human
  (`CalendarRun._whats_new`: a headline, a talk, a press question) or an appointment comes (`_appointment`: their
  own match, their team's kick-off, the end of the run), and the next run goes on from there. A player's Continue
  ends at 9:00 the next morning at the latest (`NEW_DAY_AT`), a manager's after `CONTINUE_LIMIT` days.
  Mondays `HumanManager.weekly` tells a manager without a club of free jobs within reach (a career
  that starts with looking for one begins with up to `FIRST_JOBS` clubs between managers), and one without a five to sign players.
  Offers and answers to bids come in the afternoon or evening at another time each day
  (`WorldSimulation.later_phases`); `world_news.minute` keeps when.
- **Matches take time.** `CareerFixtures.record_result` and `LiveMatch.save` move the clock to the end of the match
  (`MatchTimes.end_of`: warm-up and minutes per round) with everything that happens elsewhere meanwhile
  (`CareerCalendar.advance_until`), so a player can queue several times a day, from 9:00 to 23:00, as long as there is time
  before their next booked match (`CareerFixtures.queue_problem`). Several matches can be booked
  (`pending_fixtures`); one can start from 15 minutes before its kick-off (`can_start`). Trials are booked for later that
  day or the next afternoon (`CareerOffers.trial_time`). A whole series counts for the day it began. With friends in
  the career a match does not move the shared clock; `free_from` keeps one person's matches after each other.
- **Time of day.** Day 0 is a Monday (`GameDate.weekday`, `format_long`, `clock`, `format_at`).
  Every series and career match has a `kick_off` (minutes after midnight; save schema v18, older
  rows play at 18:00). `MatchTimes.spread` shares a round's series over up to three days at
  afternoon and evening kick-offs; `round_robin` and the cups use it, and leagues opening in the
  same month start on different days of the week (`MatchTimes.league_offset`). Time passing is
  a `CalendarDay`, the stretch from now to the next midday: team training, messages and the series in kick-off order,
  then the new day's morning as `WorldSimulation.day_phases` (finances,
  competitions, monthly review, contracts, transfer market, squads, match bookings). It can `pause` at any
  minute; date and clock alone say what has happened, so events never share a minute with a stop halfway. Its transaction opens in
  `CalendarDay.start` and spans frames (`CareerDatabase.begin_transaction` /
  `end_transaction`, which `transaction()` now wraps); it commits when it pauses or after the
  last event. `CalendarRun.step` runs one event and reports it through `now()`; the overlay shows
  the clock, the event and each series' score, and finishes a run synchronously if it leaves the
  tree mid-day so no transaction is left open.

### Networking

Two networks that share nothing but the ENet library:

| | Career sync | In-match netcode |
|---|---|---|
| Purpose | One shared career: the world, decisions, led matches, the calendar | Real-time player state in one match |
| Owner | Career host (`CareerSyncHost`, owns the one save) | Match host — any participating player's PC (`MatchSession`) |
| Transport | Raw `ENetMultiplayerPeer`, polled manually, no RPC | `SceneMultiplayer` on its **own scene-tree branch** (`SceneTree.set_multiplayer(api, path)`), RPCs |
| Messages | Versioned dictionaries (`CareerProtocol`, `var_to_bytes`, never objects), all reliable | RPCs: unreliable-ordered state, reliable welcome and character looks |
| Default port | 24560 | 24570 |
| Lifetime | Autoload `CareerSync`, survives scene changes | Lives inside the FPS scene, ends with it |
| Version check | Protocol version and save schema, both ways → `REJECT` | `_rpc_welcome(protocol)` → client leaves on mismatch |

**Co-op careers (M15, `src/net/career_sync/`, protocol v7).** One save, on the career host's computer.
Friends are professionals or managers in the same world.
- **The world.** A friend has an exact copy of the save file, so every career page reads it like any
  other career. `SavePages` compares the file as SQLite sees it (after `CareerDatabase.settle`) page by page; only changed pages travel, compressed, in parts of
  `PART_BYTES`, with a revision and a SHA-256 of the whole. A copy that does not match asks for
  everything again (`RESYNC`). The copy lives under `user://coop/`, is opened with
  `refuse_writes()` and is replaced under the same `CareerRepository`. The host looks for changes
  every `WATCH_SECONDS` through SQLite's change counter, so nothing has to announce itself.
- **Decisions.** Everything a human decides goes through `CareerSession.act(action, args)`, always
  awaited. At home it runs `HumanActions.run`; for a friend it travels as `ACT` and the host runs the
  same function for the human of that connection, which checks that the club or talk is theirs
  (`PlayerActions` is the professional's half). The
  changed world is sent before the `ANSWER`, so the page that asked reads the result.
- **Led matches.** `LiveMatch` depends only on the world, its dice and the steps taken. The real one runs in a
  `LedMatch` on the career host's computer; a friend who comes to it (`LEAD`) gets the seed and the steps so far, plays
  them again and follows every further step (`MATCH`) with their own copy. Managers ask (`WISH`), the host decides the
  order. When two friends' clubs meet both may lead: play starts and goes on when both are ready, rounds
  follow each other on their own, and talks, time-outs and changes only reach one's own team. Whoever is
  missing is announced (`waits_for`) and led by their staff until they come. A match without other humans uses
  the same `LedMatch`, inside the page.
- **Friends who play.** They play their matches, drills and scrims on their own computer against bots; the
  `MatchResult` with its events, or the `TrainingResult`, is handed in as a decision and checked like
  a local one. A result that could not be handed in is kept until the friend is back in the career. One
  human plays a series; another human in it is played by the computer from their perceived abilities.
  A match of a friend who is away is simulated late that evening (`CalendarDay.MISSED`).
- **Friends deal with each other** (`FriendDeals`). A bid between clubs that friends manage is one
  `player_deal` record, the buyer's; the seller answers the same one (`DealStore.asked_of`), and either
  may name another fee until it is agreed, broken off or runs out. If the seller leaves transfers to their
  staff, the world answers as usual. A friend who plays gets a manager's offer as a `career_offer`: they sign, decline or ask
  for more, which only tells the manager. Where a human manages, the automatic renewals, benching and sales
  of friends stop: the club's manager decides, and the player always has the last word on a move.
- **Matches together.** When a player starts a match with others in its line-ups who are here,
  `CareerMatches.let_in` gives them their own part back, the FPS runtime opens a `SharedMatch` on the
  career port + 1 (a friend's game: + 2), and the others are called (`KICK_OFF`: address, port, one-time
  code, title). Whoever starts it runs it: a friend's game asks the career host to pass the call on
  (`CALL`), which only reaches people of that friend's booked match and only names the address the friend's
  own connection comes from. The two systems
  meet only in `App`. Amateur matches take free friends along (`CareerFixtures._free_friends`), and
  count for every human in them; a series is booked for the save's own player first.
- **Time.** It passes when everyone here is ready (`READY`, `PEOPLE`). The host runs the calendar
  (`CalendarRun.friends` also stops it for what friends need), refuses decisions meanwhile
  (`MOVING`) and sends the world once at the end. Friends who are away are not waited for; their
  staff do their matches.
- **Who is who.** A game keeps a random secret (`CoopIdentity`) and shows each world its own key made
  from it; `coop_friend` ties the key to a player or a manager; the
  save belongs to the human without a key (`own_player_id`, `ManagerStore.human_id`). The career's code, new each time it is opened,
  lets people in. `world_news.human_id` marks news for one human (`CareerRepository.reader`).
- **Limits.** The connection is not encrypted and the copy holds the whole save, hidden abilities
  included: it is for friends. Friends who play without the career host must reach each other directly (one
  network, or the match port open where the match runs); otherwise a bot plays for whoever cannot come.
- **Patience.** Loading a map keeps a game silent for seconds, so both connections count a peer as gone
  only after `PATIENCE_MSEC` (45 s) without an answer; leaving properly is noticed at once.

**A match played together (M15, `SharedMatch`, protocol v1).** `MatchFriends` puts it into `MatchDirector`.
- **Host.** Runs the whole match: `MatchState`, economy, bots, health and bomb. Each friend is a
  `MatchPuppet`, a combatant body moved by their states, that bots see, hear and shoot like anyone.
- **Friend.** The same director with opponents `followed`: everyone else is a puppet, `MatchState.follow`
  takes over the host's `mirror()`, and what happened there (`happened`) is re-emitted as the state's
  own signals, so HUD, sounds and banners are the same code. Bots, navigation and rules do not run.
- **Authority.** A friend's own movement and aim are theirs, and a hit counts where the shooter saw it (no
  lag compensation needed among friends). The host checks weapon, distance, team and life and
  works out the damage itself; `Health.decided_elsewhere` makes damage on a friend's side a report only.
  Buys, plants, defuses, pick-ups, team calls and flashes are decided by the host. Grenades fly in
  every game from the same throw; only the host's hurt or blind (`UtilityField.shows_only`).
- **Traffic.** Positions are unreliable, 30 Hz up and 20 Hz down, five players per packet, tagged with their
  round so none leaks into the next. Everything else is reliable and in order. The map travels with
  the welcome, true abilities do not.
- **Joining and leaving.** The host waits up to 90 s for friends to load; a bot plays for whoever is missing or
  leaves, on the spot and with the same health and gear. There is no way back into a running match. If
  the host leaves, the match is over and nothing is recorded.

**Free-roam session (Milestone 2 proof).** Clients are authoritative for their own position; the host
relays snapshots at 20 Hz (clients send at 30 Hz). Server-authoritative movement, hit registration
and lag compensation are deliberately deferred to the FPS milestones.

**Players' looks (match protocol v3).** A player's state includes position, yaw, crouch, aim pitch,
held weapon model and a cosmetic action with normalised progress. Draw, inspection and reload
use the same model data on both views. An action cannot change gameplay timers or ammunition.
Both ends must run v3. Each player's character look (`CharacterAppearance` from their cosmetic
profile) is sent once, reliably:
1. The client sends its look to the host after the welcome.
2. The host keeps everyone's looks, including its own as peer 1, and sends the full set to every
   player.

`RemotePlayerAvatar` shows a `CharacterAvatar` for a wearable look and the capsule otherwise.
Looks received are untrusted: anything over 8 KB is refused, and each look is sanitised against
the receiver's catalog, so a look from a build with other packs still shows.

**Not yet:** persistence of the career world, calendar advancement blocked on unresolved
fixtures, the career host choosing a match host, spectating, NAT traversal / Steam networking.

### Maps and the Creation Studio (Milestone 3)

```
 MapDocument (data, JSON) ──► MapBuilder.build(doc, EDITOR)  ──► MapEditorView (studio)
          ▲                └► MapBuilder.build(doc, RUNTIME) ──► SandboxLevel (FPS runtime)
          │
 MapEditController (UndoRedo, selection, dirty) ◄── creation_studio.gd ◄── StudioUI signals
          │
 MapStorage (user://maps/*.f2fmap.json, atomic + .bak)    MapValidator (errors / warnings)
```

- **Document.** `MapDocument` is plain data (`RefCounted`): metadata plus an ordered list of piece
  dictionaries `{id, type, position, rotation, size, props}`. Positions are the piece's
  *bottom-centre*; rotation is yaw in 90° steps. Piece IDs are `pc_N` from a counter that is saved
  and never reused, so deleting and re-adding cannot collide. Format `f2f.map`, version 1.
- **Catalog.** `PieceCatalog.TYPES` is the single list of piece types (kind, default size, colour,
  resizable, palette group). Kinds: block, ramp, stairs, marker, zone.
- **Builder.** `MapBuilder` turns a document into nodes. EDITOR mode shows markers and zones;
  RUNTIME mode hides them (bombsites keep a floor tint). Stairs are visual steps over an invisible
  slope collider, because `CharacterBody3D` does not step up ledges.
- **Editing.** All edits go through `MapEditController`, which records before/after piece states in
  Godot's `UndoRedo`. Drags preview without history and commit as one step. The controller emits
  per-piece signals; `MapEditorView` rebuilds only the affected piece.
- **Save As.** `save_as(name)` (Ctrl+Shift+S) gives the open document a new map ID and name,
  resets its revision and content hash and saves it as a new file; the file it was opened from keeps
  its last saved state and the editor carries on with the copy. A failed save restores the old ID.
- **Draw tools.** The first point establishes a height and the second fixes the snapped footprint
  or wall direction. The ghost uses the same dimensions committed to the document. A stroke adds
  one ordinary floor, wall or block to the active layer, so the existing builder handles collision
  and the file format needs no new geometry. The navmesh overlay invalidates on piece edits,
  including undo and redo, and rebakes once the active drag or a burst of edits ends.
  The snap marker uses the same intersection as placement and follows the locked plane mid-drag.
  Drawn floors and palette floor slabs align their walking surface to the anchor, with their
  thickness stored below it. Other structural pieces place by their base.
- **Drawn surfaces.** Creation Studio can author a simple polygon with a different elevation at each
  corner. The document stores its outline relative to its bounds so the normal placement, sizing
  and material tools still work. The builder uses one triangulated surface for rendering,
  collision and navigation baking.
- **Mesh brushes.** Numeric vertex and face editing covers irregular walls, ceilings and terrain
  when the procedural pieces cannot express the shape. Brush coordinates are stored relative to
  the bounds and use the same editor transforms, history, materials and navigation bake as other
  solid pieces.
- **Shapes.** `ShapeTools` (pure data) builds with outlines: upright solids of any footprint, lanes
  along a line, steps and lips on top of a shape, one shape cut out of others, uneven rock round
  floors, and plants along walls. The Studio's Shape, Path, Round and Cut tools and the inspector's
  shape buttons call it, and `tools/map_author_base.gd` uses the same functions, so an authoring
  session has no geometry a person lacks. A cut replaces pieces in one undo step
  (`MapEditController.replace_pieces`); cut floors stay walkable surfaces, other solids become mesh
  brushes. Only structural blocks, flat surfaces and upright solids can be cut. Results are ordinary
  pieces: the file format is unchanged.
- **Placement previews.** The palette groups collapse independently and render thumbnails from the
  same mesh geometry as the 3D placement highlight. Preview nodes contain meshes only and never
  enter the document or physics queries.
- **Textures.** The palette offers geometry; the Inspector applies materials to placed solid
  pieces. Former material variants remain valid in saved maps and prefabs. Compound pieces keep
  their fixed trim materials while the selected texture changes their main surfaces.
- **Playtest.** The studio validates, then calls `App.start_playtest(doc, session)`. The FPS scene
  builds `App.playtest_map` instead of the default arena. Enabling **Bots** starts a standard
  practice match on that snapshot with the selected starting side and spawn. Restarts reuse
  the snapshot. `App.end_playtest()` restores the editor controller with its undo history, plus
  the map path, active layer, overlay setting and camera.
  The runtime receives the map document and match options through App.

### Map creator tools, AI support and official maps (Milestone 16)

```
 StudioUI ── intent signals ──► creation_studio.gd ──► MapEditController (multi-piece undo steps)
 EditorGizmo ── handle values ─┘        │                     │ signals
 MapSnapping / MapClipboard / MapPrefabs┘                     ▼
                                                        MapEditorView (nodes, outlines, overlay)
 MapDocument ──► MapAnalysis.analyse(doc, host) ──► issues + timings + overlay mesh
                   └ NavigationBuilder.bake_mesh (same settings as bots)
 TacticStorage ──► TacticCompatibility.check/scan(tactic, map, analysis) ──► named warnings
```

- **Format `f2f.map` v2.** Pieces gain `material`, `layer` and `group`, and yaw is any angle.
  The document gains `lighting`, editor-only `layers`, saved `prefabs`, and `content_version` +
  `content_hash`. v1 files migrate on load (default layer, no material, no group, empty
  lighting/prefabs, content version 0). Zones and picking use each piece's oriented box.
- **Content version.** `MapDocument.content_fingerprint()` hashes only what changes play: solid
  geometry and gameplay pieces with their props. `MapStorage.save` raises `content_version` only
  when that hash changes, so renames, materials, lights and layers never flag tactics.
- **Catalogue.** `block`, `ramp`, `stairs` and `compound` pieces are solid.
  `PieceShapes.parts()` describes compound pieces as boxes, cylinders and tapered sections.
  `MapBuilder` pairs each mesh with matching collision. A tapered section uses its convex mesh
  silhouette. Stairs are visual steps over a solid wedge. `walkable` marks floor-like types.
- **Materials and lighting.** `MapMaterials` generates original 256 px albedo, normal and
  occlusion maps with mipmaps. `MapBuilder` first has `prepare` paint every surface the map needs on the
  worker threads; `SurfaceCache` keeps them in `user://cache/surfaces`, keyed by the painter's code, so
  a surface is painted once per computer and repainted when the painter changes. World-space mapping keeps repeats aligned across neighbouring pieces.
  The Inspector uses 32 px swatches. A piece's material falls back to its type default, then to the dev
  checker. The Tree piece has a `form` (conifer, broadleaf, poplar), built from turned sections.
  `MapLighting` applies a map's sun and ambient settings in the editor and the runtime;
  empty settings leave the scene defaults. `MapLighting.apply_atmosphere` sets the shared look
  (sky, shadows, SSAO, SDFGI, haze, glow, tonemap) in both, so the editor shows what the game draws.
  **Skies.** A map's lighting may name a painted sky (`sky`; empty keeps the plain procedural sky
  tinted by the sun and ambient). `MapSkies` lists them (label, panorama file, brightness, sun or
  moon disc, halo) and builds a `ShaderMaterial` on `map_sky.gdshader`, which samples the
  equirectangular panorama and draws the disc at the sun's direction, so moving the sun moves the
  disc. Unknown IDs fall back to the plain sky. The panoramas (`assets/skies/*.webp`, 4096 × 2048,
  imported lossless without mipmaps) are original, painted in code by `tools/generate_skies.py`
  (numpy and Pillow; developer-only, the game only loads the images). `light_lamp` and `light_spot` pieces emit in both.
  **Lamp fixtures** (`lamp_wall`, `lamp_post`, `lamp_hanging`, `lamp_bulkhead`, `brazier`) are
  ordinary `compound` pieces whose catalogue entry also has `light` (default energy, range,
  colour) and `light_at` (light position as a fraction of the piece size). `MapBuilder` adds one
  shadowless `OmniLight3D` there, so the fixture's own glass never darkens it. Placement previews
  carry meshes only, never lights. Fixture props are gameplay content (they are solid); bare
  lights stay cosmetic. Palette entries with `emission` (lamp glass, embers) glow on their own.
- **Editing.** Every edit is a list of piece before/after states recorded as one undo step:
  group move/rotate/duplicate/delete, paste, prefab placement, grouping, material and layer
  changes. Lighting, layers and prefabs are document state recorded the same way. Gizmo and
  mouse drags preview without history and commit once. `MapClipboard` is app-wide, so a copy
  survives opening another map. A placed prefab shares a group ID and selects as one unit.
- **Snapping.** `MapSnapping` holds the pure rules: grid, angle, surface height, edge offset,
  group transforms and the measuring readout. `MapEditorView` checks the upward face under the
  cursor and confirms the snapped point is supported. Sloped faces and stair treads follow
  their local height, and snapping into a hole falls back to the build plane.
- **Autosave.** `MapAutosave` writes one recovery file per map ID while there are unsaved
  changes (every 45 s). Saving or discarding removes it; opening the studio offers the newest.
- **Layers.** Stored in the map but editor-only: hidden layers are not drawn or pickable in the
  editor, locked layers are not pickable, and the runtime builds every piece regardless.
- **Picking.** `MapEditorView` uses the piece bounds to find candidates, then tests the visible
  triangles for drawn surfaces, compound pieces, ramps and stairs. Open doors and windows allow
  selection through the opening.
- **Structural vs navigation validation.** `MapValidator` stays pure data in `src/maps`.
  `MapAnalysis` lives in `src/ai` because it bakes with `NavigationBuilder`: it builds the map
  under a host node for the duration of the call, bakes, and queries a private navigation map.
  It reports spawns off the navmesh, objectives a team cannot reach, unreachable islands of
  playable floor, and floor that people reach by jump or crouch but bots cannot (found by baking
  a second navmesh for a crouched agent with a 1.1 m climb). All are warnings. Pockets of navmesh
  sealed inside boxes, the solid wedges used by ramps and stairs, and compound geometry are
  ignored. Tops of non-walkable pieces are also ignored.
- **Route timings.** From the same analysis: shortest path from each team's spawns to every
  callout area with a timing role (`mid`, `entrance_a`, `entrance_b`) and to each site, site-to-site
  rotations and entrance-to-entrance crossings, at 6.35 m/s and at the rifle's 0.86 mobility.
- **Tactical pieces.** Callout areas, tactical anchors (plant, default, utility) and AI hints
  (cover, hold, angle) are pieces, so their piece ID is their stable ID. `MapTactical` is the
  query API. Readers: the editor, the Tactical Play Creator (areas, anchors as snap targets), the
  FPS HUD (current area), `MapAnalysis` (timing targets), `TacticCompatibility`, and `BotSquad`
  (defenders stand on `ai_hold` points for their site and watch along the hint's facing).
  `ai_cover` and `ai_angle` are stored and queryable; nothing consumes them until M7.
- **Format `f2f.tactic` v2.** Adds `map_content_version` and, per start and waypoint, the callout
  area ID and anchor ID. v1 files migrate with no references and content version 0. A tactic for
  a changed map now opens with warnings instead of being refused; only a different map is refused.
- **Tactic compatibility.** `TacticCompatibility` names the tactic, player and step for a missing
  or left area, a missing or moved anchor and an unreachable step. The editor runs it after a
  save that raised the content version and in Validate; the Tactical Play Creator runs it when
  opening a tactic. Tactic files are written only by `TacticStorage.save`, when the author saves.
- **Bot slopes.** `MapAnalysis.bot_slope_limit()` is the steepest stair or ramp the bot navmesh
  can follow: atan(climb / cell size), less a margin for rasterisation. Steeper pieces get a
  `steep_slope` warning that gives the length needed.
- **Tightness.** `MapSpace` stands on every metre of bot-walkable floor and casts rays at eye height:
  the narrowest clear span through a spot is its width, the furthest visible floor its sightline.
  Official maps are held to a median width of 7.5 m, a quarter of the floor wider than 10 m, 45 m
  sightlines from nine spots in ten and 62 m at most (`official_map_suite`). `tools/measure_maps.gd`
  prints each map's numbers and its longest lines.
- **Authoring sessions.** `tools/map_author_base.gd` holds the shared steps for official map
  scripts (`tools/author_*.gd`): open the studio, place and edit pieces, validate, save, then
  publish. `slab_with_holes` lays a floor as several slabs around rectangular openings (shafts,
  ramps and drops between levels) and `floor_shape` does the same for any outline with the Draw
  Surface tool; `wall_line`/`walls_around` place angled walls with gaps, and `prism` draws an
  upright brush of any footprint. `_revision()` sets the revision a republished map ships as.
  `tools/map_plan_base.gd` builds on it for maps drawn as a plan (Afterhours, Whiteout): a script lists the
  open ground with its levels and slopes, `fill` turns what is left between into blocks, and `faces` and
  `ledges` give every wall and drop that players see, to dress; `check_clear` reports buildings standing in stairs or on bridges. It uses `ShapeTools`, as the
  Studio's tools do.
  `dress_facades`/`dress_outline` do what a person does along every street: walk each wall face
  that looks onto walkable ground (skipping faces hidden by other solids or standing on lintels)
  and place a plinth, cornice, windows per storey, doors, lamps and a map-specific `extra` from a
  style dictionary; doors and windows stay inside their run and clear of blocking solids, and
  `min_ground`/`max_ground` dress one level at a time. `bunting` strings pennants as brushes.
  Barnwell's session traces a drawing instead: its coordinates are pixels on the owner's drawing,
  the walkable network is drawn as strips and areas, and fences are placed along the network's
  combined outline (every edge clipped by the other areas), so gardens close themselves. Floors
  that are not roads are cut by the roads before they are drawn, houses keep clear of the fence
  line (a house facing the network leaves its front open, with side fences), and street furniture is placed by walking the road lines and kept only where its footprint
  lies wholly on a road.
  The shipped map files are the source of truth: the first seven were edited after their sessions, so
  publishing refuses to replace a newer shipped version.
- **Floor support.** When the analysis asks what a navmesh region stands on, a drawn surface counts
  only inside its drawn outline (`PolygonSurface.footprint_has_point`), not its bounding box, so the
  ground beside an angled road is not reported as unreachable floor.
- **Sealed pockets.** The face-based bake leaves navmesh inside closed solids. The island check
  skips points inside blocks, wedges, compound parts and closed brushes (an upward ray crossing
  the brush's faces an odd number of times).
  `tools/capture_map.gd` saves screenshots of any map (it needs a window).
- **Official maps.** `OfficialMaps` lists files in `res://data/maps/official` (Kilnmarket,
  Switchyard, Cluts, Kestrel Keep, Barnwell, Saffra, Rooftops, Jadewell, Whiteout, Afterhours). They load through
  `MapDocument.from_dict` like any saved map. Opening one in the studio allows playtest and
  tactics as shipped; saving creates the player's copy under a new ID. `App.map_by_id` resolves
  official maps, the dev arena and saved maps for practice and career fixtures.
- **Undergrowth.** Catalogue pieces marked `soft` (fern, tuft of grass, hanging vines) are drawn without
  colliders in play: they never snag a player, stop a bullet or shape the navmesh, and do not count as
  solid for validation. They stay low or flat against a wall, where nobody can hide in them. Every other
  visible part keeps a collider of its own shape. The editor keeps their colliders so they can be picked.
- **Maps in play.** A career's maps (`CareerMaps`, fixed when it starts) are not all played at once:
  `MapRotation` keeps seven in play (`CareerRepository.map_pool()`) and the rest rest (`career_maps()` is
  all of them). On New Year's Day and 1 July the one that rested longest comes back and the one banned in
  the largest share of series vetoes since the last change goes out, with a headline; a map that just came
  back is safe for one change. Who rests is kept in the career's `meta` (`maps_resting`).
- **Map select.** The main menu's FPS Sandbox entry opens `scenes/map_select` (official maps, the
  dev arena, saved maps). `App.start_sandbox(doc)` hands the choice to the runtime once.

### Tactical Play Creator (Milestone 8)

Tactical mode lives inside Creation Studio. It uses the existing camera and `MapEditorView`
geometry for input raycasts and navigation. The saved map stays read-only while in this mode.
The editor draws colour-coded start/waypoint markers and route lines and keeps selection and
unfinished edits in memory.

`TacticDocument` serialises `f2f.tactic` version 1 as JSON. It stores a tactic ID and name, map ID,
map revision, a SHA-256 fingerprint of the canonical map data and exactly five ordered player
slots. Each slot has an explicit number, start XYZ and an ordered waypoint array. A missing map,
a mismatched revision or changed fingerprint prevents opening the tactic. `TacticStorage`
publishes verified staged files in `user://tactics` and retains the previous file as `.bak`.

The preview bakes the current map colliders with `NavigationBuilder` and assigns subsequent
goals to `BotController` instances as each waypoint is reached. Each bot uses world collision,
with combat and inter-player collision excluded from preview. Progress and unreachable points are
reported per slot. The same route data can be consumed by future M7 play execution.

### Combat (Milestone 4)

```
 owner input (player keys / later bot AI)
        │ trigger, slot, reload, ShooterMotion
        ▼
 WeaponController ──► WeaponState.update(dt, trigger, motion, rng) ──► aim offsets (deg)
        │                                (pure: cadence, ammo, reload, spread, recoil)
        ▼
 Hitscan.trace (world + hitbox layers) ──► Hitbox.zone ──► DamageModel ──► Health.apply_damage
        │
        └─ signals: shot_fired, target_hit, reload_*, weapon_switched ──► HUD, WeaponEffects, CombatTally
```

- **Frame cost.** Nothing may stop a frame during play. `WeaponVisual` keeps every loaded model and
  finish for the session (`preload_models()` starts loading at launch, `warm_up()` builds each one
  while a match loads): an unreferenced model is read from disk again and its shader compiled again
  at every switch. `UtilityModels` and `UtilityVisuals` warm up the same way. `MapBatcher` joins a
  runtime map's opaque meshes by material and 24 m area, giving every surface an index list first (the editor keeps one mesh per piece).
  `SandboxLevel.gameplay` holds only the map's markers, zones, hints and anchors for the rules and
  bots to search. `BotController.plan_throw` spreads a line-up search over ticks at a fixed number of
  trial flights per second of game time, so results do not depend on the computer. Characters are
  posed every frame only in view and nearby (`CharacterAvatar.pose_interval`). The Graphics menu has
  Low / Medium / High, render resolution, shadow quality and a frame limit; graphics built into the
  processor start on Low. Check with `tools/measure_performance.gd`; `frame_cost_suite` holds the rules.
- **Data vs state.** `WeaponDefinition` (from `WeaponCatalog.DATA`) is immutable stats; each
  carried weapon has a `WeaponState`. All randomness comes from a caller-supplied
  `RandomNumberGenerator`, so a seeded run is reproducible (needed later for server checks).
- **Spread and recoil.** Spread = base + bloom + run spread × (speed ratio)² (+ air), × crouch
  multiplier. Recoil is a fixed per-weapon pattern accumulated into an offset that bullets follow in
  full; the camera shows a fraction (`view_punch`). Bloom and recoil hold during sustained fire and
  recover after `recovery_delay`.
- **Physics layers.** 1 world, 2 character bodies (movement only), 3 hitboxes (shots only). Shots
  ignore bodies, so hitboxes alone decide what was hit; the shooter's own RIDs are excluded.
- **Input-agnostic shooting.** `WeaponController` reads no input. The player controller feeds it
  from the keyboard; bots will feed it from AI. Presentation listens to signals and never changes
  outcomes.
- **Runtime entities from map markers.** `SandboxLevel` spawns `TargetDummy` nodes from
  `target_dummy` pieces; the maps module stays unaware of combat.
- **Not yet:** armour, penetration, networked/authoritative damage, player hitboxes. (Audio:
  see "Sound", Milestone 22.)

### Utility and the knife (2026-11-20)

```
 WeaponController (knife / utility in hand)
   knife: trigger = slash, secondary = stab ─► short Hitscan fan ─► Health (backstab from facing)
   utility: hold to ready, release to throw ─► UtilityField.throw(id, origin, velocity, thrower)
                                                        │
 UtilityField (one per SandboxLevel, group "utility_field")
   ThrownGrenade + GrenadeFlight (fixed 1/64 s steps: gravity, bounces, rolling, rest)
   detonate ─► frag: blast to every Health in the open within range (walls block)
            ─► flash: CombatantMovementBody.apply_flash(seconds) by distance, facing and cover
            ─► smoke: ellipsoid cloud; blocks_sight() for bots, smoke_cover() for the screen
            ─► fire:  floor patches on a grid (same height, no wall between); damage ticks
   signals: utility_thrown, detonated, combatant_flashed ─► MatchState (record_throw/_flash)
```

- **Equipment as weapons.** `EquipmentCatalog` holds the knife (`wpn_knife`) and the four kinds
  of utility (`utl_flash`, `utl_smoke`, `utl_frag`, `utl_fire`) as data. `WeaponCatalog.get_definition`
  serves them too, so loadouts, the kill feed and statistics name them like any weapon, while
  `WeaponCatalog.ids()` stays the firearm list. `WeaponDefinition` gained the melee and utility
  categories (`is_firearm()`, `is_melee()`, `is_utility()`) and an `equipment` parameter block.
  A kind of utility is one carried entry whose ammo is how many are held.
- **Deterministic flight.** `GrenadeFlight` always advances in whole 1/64 s steps whatever the
  frame rate, so a throw from the same spot always lands in the same place. `predict()` returns
  the path for lineups, a trajectory preview and (later) bots and the Tactical Play Creator.
- **Effects stay in the FPS runtime.** Damage goes through `Health.apply_damage` with
  `DamageInfo.CAUSE_UTILITY`; `MatchState.record_damage` marks it so statistics count it as
  damage and towards assists but never as a bullet hit. Every `Health` joins the
  `combatant_health` group so area effects can find targets without knowing what owns them.
- **Sight, not bullets.** Smoke blocks bot line of sight (`BotController.has_line_of_sight` asks
  the field) and fills the player's view with overlapping soft puffs plus a screen tint inside
  it; bullets still pass through. A flashed bot (`blind_amount()` ≥ 0.35) perceives nothing and
  searches the last known position afterwards.
- **Rules.** `PlayerState.utility` lists unused utility (survivors keep it, death strips it);
  carry limits are 2 flashbangs, 1 of each other kind, 4 in all. Kill rewards come from
  `ShopCatalog.kill_reward(weapon)` (knife $1,500). New events: `utility_thrown`, `flashed`, and
  `utility: true` on utility damage. New counters (stored in the existing `counts_json`, no
  schema change): `utility_thrown`, `utility_damage`, `enemies_flashed`, `flash_assists`
  (a flash assist also gives KAST credit).
- **Presentation.** `UtilityModels` (original procedural models) and `UtilityVisuals` (smoke
  cloud, flames, bursts) are presentation only; the field takes a model factory from the
  runtime, so `src/combat` does not depend on `src/cosmetics`.
- **Inspections as data.** `InspectLibrary` holds each item's inspection as a short list of
  eased pose keys (offset, rotation, optional pivot as a share of the item's size, e.g. a knife's
  finger ring, and optional angles for moving parts). Motion that leaves the hand or moves a part
  (throws, spins, the magazine, optic and suppressor) and the hands that follow it live in
  `weapon_motion.gd`, shared by the viewmodel and the full character. `WeaponEffects` plays it on the item's own
  root, so recoil, draw and swing poses on the viewmodel are untouched. Entries are keyed by the
  model in hand (each grenade, each knife look). Guns without an entry use the rifle default
  (the barrel swung across the view to show the left side, then canted over to show the right,
  turning about the firing grip with both hands on) or the pistol default (the support hand lets
  go; the pistol shown side-on, then turned over in the firing hand). Keys may also move the
  firing hand's fingers (`fingers`: each finger's share of its usual grip), so knife tricks open,
  flick and clench the fingers and move the thumb out of the way or over the handle; the
  retargeter curls single fingers by their own amount (`CharacterRetargeter.finger_curls`). The
  thumb closes too: each thumb bone bends toward the palm's face and across toward the little
  finger, so it wraps a grip by default (70% as far as the fingers) whatever way the rig built it.
  The karambit spins about the middle of its ring, measured from its side render. Optional entry fields
  say how the hands take part: `grip_pivot` (turn about the firing grip), `support` (false lets
  the support hand go) and `toss` (the span when the item is in the air). A knife's turns are in
  its fist's own axes (forearm twist, wrist bend toward thumb or little finger, wrist bend up or
  down), so the choreography says what the hand does rather than which way the screen turns.
- **Not yet:** networked utility. (Bots buy and throw utility since Milestone 7; utility sounds
  since Milestone 22.)

### Simulation maps (Milestone 21, stage A)

- `SimGraphBuilder` (`src/ai`, needs the navmesh) bakes a map into pure data: places (each
  bombsite `site_A`/`site_B`, each callout area, each spawn) with a measuring point on floor
  reachable from a spawn, neighbours (places walked straight between, at most 6 m of unnamed
  floor apart; longer crossings only where needed to keep everything connected), walking
  distance for every pair, and the walked route from every spawn and site to every place.
- `tools/bake_sim_maps.gd` (`--only=<map_id>` for one map) writes `data/maps/sim/<map_id>.json` (`f2f.sim_map` v1, with the
  map's content hash) for every official map; `-- --map=<path>` bakes a local map into
  `user://maps/sim/` instead, never into the project.
- The Creation Studio bakes too, so a map made in the editor is complete without the tool: saving
  re-bakes the graph whenever the saved content changed (maps with both spawns and a bombsite),
  and the **Bake sim graph** toolbar button bakes the saved map on demand, reporting places and
  connections (or what is missing) like its other checks. Both the Studio and the tool call
  `SimGraphBuilder.bake_to(doc, host, dir)`; `SimGraphBuilder.output_dir` picks the folder
  (official maps → `res://data/maps/sim`, others → `sim/` beside the saved maps, i.e.
  `user://maps/sim`). Unsaved edits are refused: the graph records the saved content hash.
- `SimMap` (`src/career/sim`, pure) loads a graph and answers sites, spawns, neighbours,
  distances, walking seconds, routes, a site's cluster (areas on it) and its entrances. The match
  engine (stage B onward) plays on it. Its answers are worked out once and shared as read-only
  arrays: duplicate one before changing it. A test fails when a baked graph no longer matches its map.
- `RoundPlanner` (`src/career/sim`, pure, one per team per map) is the in-game leader: it
  weighs attack kinds (default, execute, split, rush, fake) and sites, and defence setups
  (standard, stack, aggressive) from the players (leader's tactics, utility, coordination,
  aggression, roles, traits), the buy, the score and its memory of the match (what won, where
  they attacked, defenders found per site, rotations); a sharper leader picks the best option
  more consistently. It gives each player a job and a place (`RoundPlan`) and makes the
  mid-round calls: where a default hits, who rotates, retake or save. `MatchEngine` uses it
  when it has a `sim_map` and logs both plans with each round.
- `RoundSim` (`src/career/sim`, pure) plays a planned round in one-second steps: players walk
  their routes, wait for the hit, rotate, retake or save; opponents in the same place, a player
  walking into a held place, or players on two areas of one site meet and fight. Who fires first
  comes from reaction, crosshair placement, positioning and game sense against the peeker's
  movement and advantage; bursts hit on aim, spray control, distance and movement, headshots on
  aim and crosshair placement; damage and armour carry over; teammates there add crossfire, and
  kills on a fresh killer are trades. The bomb is carried, dropped, picked up, planted and defused.
  Day form, momentum, tilt and clutch traits come from `MatchEngine.form_points`. Without a map
  graph the engine keeps its older duel chain.
- `SimEconomy` (`src/career/sim`, pure) gives every player their own money and kit under
  `MatchRules` and `ShopCatalog`: the leader's call (pistol, eco, force, full) from what the
  team holds, buys by role (sniper rifle, entry flashes, support smokes and fire, kits), drops
  from team players, kill rewards by weapon, win/loss/plant money; survivors keep their kit and
  winners pick up rifles. In `RoundSim` weapons shoot with `WeaponCatalog` numbers through
  `DamageModel`, and grenades are thrown on each player's utility skill: flashes blind named
  players (flash assists), smokes block sight, fire burns and holds pushes, frags damage.
  Personal saves: a last defender against three or more may hide to keep their rifle.
- **People over a match.** `MatchEngine.form_points` (used by `RoundSim` and the duel chain)
  takes off tilt (rounds in a row dying without a kill, scaled by temperament and composure),
  nerves (match point, overtime and a deciding map against composure, less with experience) and
  fatigue (rounds played across the series, less with consistency), and adds the team's map
  familiarity and the player's map comfort. `CareerSeriesEngine.apply_history` takes
  familiarity from the line-up's knowledge of the map (`TeamStore.readiness`), and comfort and
  experience from `sim_player_map` before each map (`player_map_history`;
  lines record their `map_id` since save schema v16); `CareerMatchSimulator` does the same and
  carries each player's rounds across the maps of a series.
- **One event stream, one reducer.** A simulated map logs the FPS runtime's event stream
  (`MatchEngine.events`, the `MatchState` format: match_started with the lineup, round_started,
  every bullet as a shot, damage after armour with the weapon and headshot flag, utility_thrown,
  flashed with its seconds, kill, bomb_planted, bomb_defused, round_ended, match_ended). Neither
  `RoundSim` nor the duel chain keeps counters: `MatchEngine` reduces the stream with
  `MatchStatistics` at the end of the map, the reducer a played match goes through, so openings,
  trades, assists, flash assists, clutches, KAST and first-shot accuracy follow one set of rules
  for both. The duel chain logs each kill with the damage behind it (an occasional softening
  assist, the victim's return fire and the finishing damage). The career does not store
  simulated streams.
- **Balance harness.** `MatchBalance.run(maps, count, seed)` plays maps between sample teams
  (five match roles, abilities around a drawn level, a drawn level gap) and reports the metrics
  in `MatchBalance.TARGETS` plus each map's attack share and round endings and per-role stats;
  `misses()` lists what is off target. `tools/balance_harness.gd` runs thousands (exit 1 when
  off target); the test suite runs a small sample for shape and repeatability only. Tuning
  constants it informed live in `RoundSim` (`HOLD_ADVANTAGE`, `FLASH_DODGE`, fire burning once).
- **Match view.** `MatchTimeline.build` (pure, `format_version` 1) turns the stream and the
  round log into the map's story: teams, players by index, scoreboard, and per round the plans,
  buys, kill feed (time, killer, victim, weapon, headshot, flasher), bomb events and each
  player's money, weapon, armour and grenades (planned maps only). `play_map` returns it and the
  career stores it as JSON in `sim_timeline` (save schema v17), keyed `L<fixture>:<map>` for world
  series (`CareerSeriesEngine`, pruned monthly after `TIMELINE_DAYS`) and `C<fixture>` for the
  human's simulated matches (`CareerMatchSimulator`, kept). The hub page `match_view`
  (`CareerMatchViewPage`, args `{key}`) reads it through `CareerRepository.sim_timeline`.

### Community content packs (Milestone 17)

- **`ContentPack`** (`src/community`): the `.f2fpack` file. Magic, manifest (JSON, `format_version` 1), then each
  item's bytes, each compressed on its own. Not a zip on purpose: the manifest states every item's unpacked size and
  SHA-256, and `PackedByteArray.decompress` never gives more than the size asked for, so a hostile file cannot
  unpack to more than the limits. Data only, nothing in a pack can run.
- **`ContentLibrary`**: lists what the player can share, makes packs (`make`), says what a pack would do
  (`inspect`), installs (`install`) and takes out (`remove`). Content goes to where the game keeps it anyway
  (`MapStorage`, `TacticStorage`, `WorldDatabases`), so nothing else knows about packs. `user://community/packs.json`
  remembers installed packs with each file's hash (how it knows what the player changed) and packs made here.
- A world brings the community maps it is played on into its pack. `prepare_maps` bakes the simulation graphs of
  installed maps, so careers can use them at once.
- The screen is `scenes/community/community_content.gd` (`App.SCENE_COMMUNITY`).

### Watching a simulated match (Milestone 20)

The 3D match viewer is a replay, never a second simulation: the round is over before it is shown, so what is
seen, what the match report says and what counts are the same thing.

- **`RoundReplay`** (`src/orchestration`, a contract like `MatchSetup`): one round second by second (place, way,
  health, flags per player) and its events. `RoundSim` writes it when `MatchEngine.keeps_replays` is on, which only
  `LiveMatch` does. Writing it draws no dice; a test plays the same map with and without. Nothing is saved.
- **`RoundChoreographer`** (`src/spectate`, no nodes) makes movement of it, ten samples a second: walks on the
  navmesh at a human pace, a spot of their own for everyone in a place, and before a fight the one on the move
  stops where they first see the other. The map answers through three callables, so tests use a made-up one.
  On the first seven official maps 90–99% of gun kills happen in sight of each other.
- **`MatchViewer`** (`scenes/match_viewer`) is a layer with a world of its own (`SandboxLevel`, `CharacterAvatar`,
  `UtilityField.show_effect`, the bomb and the sounds of a played match). Cameras: action (it knows what comes and is
  there in time), one player, from above, free. It knows nothing of the career: `CareerMatchDayPage` hands it one
  round at a time and plays the next when it has been seen. Not offered while two friends lead, because rounds
  then follow the clock of both.

### Competitive rules (Milestone 5)

```
 App.start_match(MatchSetup, MatchRules, MapDocument) ──► FPS runtime (fps_sandbox.tscn)
                                                            │
                                MatchDirector (scene) ◄─────┘   reports kills, plants, defuses,
                                 │   ▲                          pickups, purchases; places players
                       tick/events│   │signals                  and combatants each round
                                 ▼   │
                         MatchState (pure rules) ──► MatchResult ──► App.last_match_result
                                 │
                                 └─► events[] (round-stamped log → career statistics)
```

- **Pure rules.** `MatchState` has no nodes. The runtime tells it what happened; it decides round
  winners, money, sides and the result. The same class will run on the match host for networked
  matches and drive bot matches.
- **Win conditions.** Defence wins on attacker elimination before a plant, time running out
  without a plant, or a defuse. Attack wins on defender elimination (even after planting) or
  detonation. After a plant, eliminating the attackers does not end the round.
- **Economy.** Win rewards per reason, a loss-bonus ladder (winners' streak drops by one), kill
  rewards per weapon, a plant bonus for the whole attacking team, money cap. Survivors keep
  weapons/armour; the dead respawn with the default pistol. Money and gear reset at half time and
  at each overtime half.
- **Overtime.** Starts on the sides regulation ended on; sides switch every overtime-MR rounds; a
  block is won with overtime-MR + 1 rounds, otherwise another block starts.
- **Runtime contract.** The FPS runtime still never touches career data: it consumes a
  `MatchSetup` and produces a `MatchResult`. Practice matches are local and are not submitted.
- **Zones.** `MapZones` answers "inside which bombsite / buy zone?" from the map document, so the
  editor's zones are the single source of truth.

### Career database (Milestone 9)

```
 career_select / Career Hub pages ──► App.career (CareerSession) ──► CareerRepository
                                                                        │ typed records, queries
 CareerSaves (folders, backups, restore) ─┐                             ▼
 WorldGenerator / HumanCareer ────────────┴──────────────────────► CareerDatabase ──► godot-sqlite
                                                                   (only SQLite user)     │
 CareerMatches.practice_setup ──► MatchSetup (lineups + AI abilities) ──► FPS runtime     ▼
                                                                         user://careers/<save>/career.db
```

- **One file per career** (`user://careers/<save_id>/career.db`), WAL journalling, foreign keys
  on. Multi-row changes run in `CareerDatabase.transaction` (nested calls join the outer one; any
  failed statement rolls everything back).
- **Schema versioning.** `CareerSchema.MIGRATIONS[n]` upgrades n → n+1; the version is SQLite's
  `user_version`. Opening an older save snapshots it first; a newer save is refused.
- **Stat layers are separate tables:** `player_ability` (true, AI only — the repository refuses
  humans), `player_perceived` (+ confidence), `player_reputation`; schema v4 adds separate
  tables for raw events, derived counters and calculated match ratings.
- **Editing world databases.** `WorldDbDraft` (`src/career/world_db_draft.gd`) edits a private copy under
  `user://database_drafts/`; it never touches shipped files, the library or a career. Every operation
  is one transaction and is refused with a reason when it would leave nonsense. `problems()` says what
  is still missing before a career can start; `publish()` puts a sound draft into `WorldDatabases`'
  library under its own ID. Releasing changed content (publishing or saving a copy) raises `version`. `scenes/database_editor/` shows it: `RecordsPage` (list, form, pending
  edits) with a page each for organisations, players and competitions. What the editor does not ask
  for (clubs' homes, staff, amateurs) is made up by `WorldFoundation` when a career starts, for each
  organisation that lacks it.
- **Content vs save data.** Catalogue IDs live in code. The shipped `data/databases/default.f2fdb`
  and imported standalone world databases are templates. `CareerStart` copies their stable
  identities, rosters and competition definitions into each new save. Template imports verify
  schema, allowed IDs, SQLite integrity and foreign keys. Replacement requires confirmation and
  keeps the previous template. Existing careers retain their own copies.
- **The world around the players (save schema v20, world schema v2).** `FoundationStore` owns the
  tables shared by saves and world databases: `city`, `venue`, `competition_venue`, `club` (home,
  owner, ambition, patience, youth focus, facility levels, supporters), `staff`, `staff_ability`
  (true value and what the world believes), `staff_contract`, `past_club` (careers before the save
  began) and `amateur`. `WorldFoundation` drafts them into the shipped world, and completes any
  world file or save that lacks them (`ensure`, when a career is created, opened or advanced).
  `StaffCatalog` is the vocabulary: jobs, abilities, the jobs each tier fills and pay. True staff
  abilities, amateur levels and ceilings are never shown.
- **Safety.** Verified `VACUUM INTO` snapshots are kept after creation, before migrations and on
  demand (eight per save). Failed pre-migration snapshots stop the upgrade. Restore stages and
  checks a standalone snapshot before archiving the live database and journal files together.
  An unsuccessful installation attempts to put the original files back and reports any retained
  archive path. Restore requires the career to be closed.
- **Match boundary.** `CareerMatches` turns career data into a `MatchSetup` (lineups with AI
  abilities). The FPS runtime maps abilities to bot mechanics (`BotSkill.from_abilities`) and
  never opens the database. Human entries carry no abilities.
- **Career creation.** The selected database supplies the starting world. Careers copy its
  identities, rosters and competitions into independent saves, with initial AI values sampled
  from the database's authored ranges.

### Playable career fixtures (Milestone 10)

Career Home schedules one pending amateur fixture for the local career player. `CareerFixtures`
selects a lowest-tier eligible organisation and snapshots both lineups in a versioned
`MatchSetup`. The career starts the current development arena through `App`. `MatchDirector`
registers the human's career ID with the rules and weapons, then emits the same `MatchResult`
used by other FPS modes. The runtime receives no SQLite connection or career repository.

Schema v3 stores the fixture ID, player, scheduled day, setup and optional outcome. The
repository enforces one pending fixture per player and unique submission IDs. Result handling
checks the player, map and MR score, then saves the score and advances the career day in the
same transaction. Identical results can be resubmitted without advancing again. An interrupted
match can be started again from the original fixture. A failed database write leaves it pending
and the in-memory result can be retried from Career Home.

These fixtures use local 5v5 play and the existing individual bots. Career sync, world
simulation and competition scheduling will build on later milestones. M7 remains deferred
until representative maps and gameplay-relevant player traits are ready.

### Recorded match statistics (Milestone 11)

The match state records weapon attempts before hit resolution and actual enemy health damage
before any lethal hit triggers a round end. Events include the participant IDs and team
assignments, completed rounds, and objective actions. The FPS runtime sends the local event
stream with its completion result. The existing score-only network packet remains compatible
with older hosts.

`MatchStatistics` derives per-player counts from live rounds. A damage assist credits the
teammate who dealt the most damage above a 40 HP threshold. A trade credits a kill of the player
who killed a teammate within five seconds. KAST includes kills, assists, survival and traded
deaths. ADR uses applied HP after armour and overkill; a grenade's damage still counts after its
thrower has died (fire burning on), a bullet's needs a live shooter. First-shot accuracy measures
each player's first shot of a round. A clutch attempt starts when a side is down to one player.
The same reducer builds simulated matches' statistics from their event streams (Milestone 21).

The repository stores one versioned raw event stream per fixture, per-player counts, and
per-player ratings calculated with an independently versioned formula. F2F rating v2 combines
kills and damage per round with KAST and survival, each against what an average player does, so 1.00
is average (v1 averaged 0.95 while morale, trust and growth took 1.00 as neutral). Career totals combine counts across recorded
matches before computing rates. Older score-only fixtures remain in Calendar.

### Career development and scouting (Milestone 12)

`CareerDevelopment` updates amateur ELO and the human player's reputation when a recorded
amateur fixture completes. Nothing moves by a fixed amount:
- `amateur_reputation` (pure) weighs the surprise of the result against the ELO win chance,
  the margin and your rating, and counts for less the better known you are. Simulated results
  without match statistics use a neutral performance contribution.
- `amateur_confidence_gain` grows with rounds played and shrinks as the world becomes sure of
  you.
- Perceived aim, crosshair placement and composure move toward what the match showed by a share
  that grows with the sample (shots, first shots, clutches).

Progression writes are in the same transaction as the score,
statistics and calendar advancement, so retries cannot award progression twice. Existing
careers use their difficulty's starting amateur ELO until their first recorded result.

Schema v5 also stores one scouting report per career day. (Its abstract "train one attribute
today" action was replaced in v13 by real training, below.) Scouting moves reported AI estimates
towards actual ability by an amount that depends on the evidence and increases the report's
confidence. Scouting does not disclose potential or change underlying simulated ability. Recorded match counts,
versioned performance ratings, career opinions and reputation remain separate.

### People (`src/career/people/`)

- `CareerPeople` gives every active AI professional a `person` row: six personality values
  (1–20), a drive, a background, a goal, happiness and whether they want a move. Rows are made at
  career start and lazily for rookies and older saves. Humans never get one: the person is the
  one playing.
- **Monthly** (from `WorldSimulation`): relationships between teammates (`relationship`, a < b,
  -100..100) move with compatibility and results. Moods move toward a target built from named
  reasons, and goals and life events are checked. Stories use `NEWS_PEOPLE`; interviews use
  `NEWS_INTERVIEW` with text from `PersonVoice` (all original lines).
- **`Rivalries`** (pure rules plus reads): the heat between two clubs (0–100) is worked out from their stored
  series of three years and the humans' harsh answers, never stored itself, so there is nothing to keep in
  step. `SeriesRun` hands it to `MatchEngine.rivalry` (nerves), and transfers ask `refusal`.
- **`PressRoom`**: after every series (`WorldSimulation.apply_series`) and title (`WorldSeasons`), and two days
  before a big match (`before_matches`, daily), it may ask a human a question. Continue stops for it. The answer is the action `interview` of `HumanActions` and `PlayerActions`, so it works in a
  friend's career too. It moves relationships (professionals) or moods (a manager's players), and a boast
  moves reputation at the next series. It never touches abilities or confidence. `PressStore` (`repo.press`)
  holds the questions and answers (save schema v32).
- **`SeriesBatch`** plays the series of a day side by side on worker threads (`CalendarDay._play_ahead`, up to the first
  series whose team is already playing). A `SeriesRun` reads everything first (`prepare`), plays without the database
  (`play_out`) and is written on the calling thread (`conclude`). Every series has dice of its own and every lane its own
  `SimMap` copies, so nothing is shared; code the match engine calls must keep no static state that changes.
- **`Memories`** (`LifeStore`, `repo.life`, save schema v33): what happens to an AI professional is stored once as a
  `memory` row with how strongly it was felt (kind × the quality that makes it matter). `faded` works out what is left
  today from the person's loyalty or temperament, so nothing has to be updated. Whoever makes something happen calls
  `Memories.remember`; it skips humans and finds the team's leader itself. At New Year `marks` turns the year into small
  changes of personality.
- **`Ambitions`** (pure rules plus `review`, monthly): the current goal lives on `person` (`goal`, `goal_target`,
  `goal_set_day`), earlier ones in `past_goal` with their outcome.
- **`CareerChoice`** is the only place where someone decides about a club. `weigh` (a transfer), `takes` (a free agent),
  `staying` (a renewal) and `ManagerDeals.interest` share `personal`: memories of the club and of its leader, and the
  bonds there. It returns the strongest reason in words, which the news uses.
- **`PlayerTalks`** (`TalkStore`, `repo.talks`, save schema v34): on Mondays some unhappy players speak to whoever leads
  their team. `taken` (pure) says how an answer is received, `options` what may be answered, `decide` what an AI leader
  says; a human's players wait on Home until answered (`HumanActions` `&"talk"`) or are ignored. Talks leave memories tied
  to the person, so `CareerChoice` and `WorldMarket` (`Memories.followers`) see them at any club, and
  `dressing_room` feeds `JobSecurity`.
- **`JobSecurity`** warns first (`team_approach.warned_day`), then keeps or dismisses the manager when the time is up.
- **`Storylines`** (`StoryStore`, `repo.stories`, no tables of its own) works out what is going on right now from the career
  whenever a page asks, so a story can never disagree with the world. Only its endings are written, as news
  (`after_series`, `monthly`).
- **Feedback:**
  - `WorldMarket` adds `CareerChoice.staying` and `sell_modifier`, and asks `CareerChoice.weigh` before a
    transfer.
  - `CareerSeriesEngine` turns a line-up's average relationship into `SimTeam.chemistry`, which
    adds to coordination.
- Personality is shown as words (descriptors, mood, relationship labels), not raw numbers.

### Real training (owner, 2026-11-18)

The human professional has no hidden stats: the person at the keyboard is the player, so
training is played, not simulated.

- **Drills** (`src/training/`, pure): `TrainingDrills` defines the flick range, reaction test,
  tracking lane and movement course, and turns measured numbers into a 1–100 score.
  `TrainingSession` is the drill's rules without nodes (countdown, targets, reps, course clock
  and checkpoints). `TrainingResult` (`format_version`) is what a run measured.
- **Runtime:** `App.start_training` opens the FPS runtime with a training map
  (`MapTemplates.training_range` / `training_course`, built only from catalog pieces, including
  the new `course_start` / `course_checkpoint` / `course_finish` zones, so they are editable in
  the Creation Studio). `TrainingDirector` moves one target dummy, feeds shots and hits, watches
  the course pads and shows the result. It emits the result and never writes the career.
- **Scrims:** `App.start_scrim` plays an MR8 5v5 practice match against an organisation (your
  own team's players as bot teammates when signed). The score is kept as a training session,
  never as a fixture.
- **Career:** `CareerTraining.record` stores every completed session (`training_session`,
  schema v13). Every completed session is evidence; `CareerTraining.assess` (pure) decides how
  much. The perceived attribute moves toward the score by a share of the gap, scaled by:
  - how unsure the world is (its confidence);
  - how consistent the run is with your last five (a fluke says little, and a first run with no
    record says less);
  - how many times you ran the drill today;
  - whether a coach or bootcamp reviewed it.
  Confidence rises when a run confirms the view and falls when it contradicts it. Nothing
  changes FPS mechanics.
- **Scrim bonds:** `App` records each teammate's line (`MatchStatistics`) in the scrim's
  metrics. `CareerPeople.scrim_reaction` moves each teammate's relationship with you by the
  result and margin, your rating against theirs, and their temperament, ego, sociability,
  professionalism, mood and current bond.
- **Aim trainer (2026-12-24):** `AimSession` (extends `TrainingSession`, no nodes) keeps a list of targets with place, speed,
  size, hits and life, and has the rules of seven drills (grid, small corrections, target switching, spray control, peekers,
  stop and shoot, pressure). `AimDirector` shows the list as hittable balls in `MapTemplates.aim_room` and reports shots
  before their hits, so that the session knows which bullet of a burst hit. `TrainingDrills` scores and grades them like
  the other drills. `AimScores` keeps every finished run of the person at the computer in `user://training_scores.json`
  (`format_version`), inside a career or not; `scenes/aim_trainer/` shows best, form, course, rating and advice.
- **Measured level (`OwnSkill`, 2026-12-24):** per ability, drills, scrims (with the opponents' level in the metrics) and
  matches the human played, weighed by age (half after 30 days, 120 days at most) against the world's opinion as a start.
  Computed from the records on demand, never stored. `CareerSeriesEngine.sim_player`, `CareerMatchSimulator` and
  `CareerMatches.play_for` take a human's skills from it. Perceived values still decide scouting, offers and reputation.
- **Bootcamp:** booking it (`CareerSpending.buy_bootcamp`) only opens a programme
  (`BOOTCAMP_PROGRAMME`: every drill and a scrim, within `BOOTCAMP_DAYS`).
  `CareerSpending.bootcamp_state` derives progress from sessions marked `bootcamp = 1` (schema
  v15) since the booking day. `CareerTraining.record` marks the first session of each item as
  reviewed. Completing the programme judges the week (`_finish_bootcamp`):
  - confidence follows how steady the sessions were against the world's view;
  - the verdict follows how they compare with your reputation;
  - each teammate reacts by their professionalism and the quality of the week;
  - a news item reports the verdict.

### League seasons (Milestone 13)

The world database defines competitions: region or area (`CareerCatalog.AREAS`), tier, field size,
start date, format, days between rounds, series lengths (before the knockout, in it, and the final),
rounds in a half and in a half of overtime, whether they are played at a venue, prize pool, and the places
they give in other competitions (`competition_place`). The generator's set is
`WorldGenerator.CIRCUIT`; nothing about a competition is hard-coded elsewhere. A save stores each
season's entrants, seeds and fixtures.

- **`CareerCompetitions`** runs the calendar every morning (`daily`): the Monday ranking, then the
  next round or the end of every season with nothing left to play (`advance`), then what is due to be
  published (`publish_due`). Leagues are published 31 days ahead, cups drawn 14 days ahead, or later
  when a competition leading into them is still being played (3 days ahead at the latest).
- **Who plays.** A league takes its tier and above, then lower tiers, without teams already in a
  league at that time. A cup takes the teams that earned a place, then the world ranking. An area
  qualifier leaves out teams that will be invited to its event anyway.
- **`CompetitionStages`** (pure) works out from the field and the results where a season stands:
  tables, groups, the knockout's field and bracket, and the final placings. `CareerCups` holds the
  bracket rules. Small leagues meet several times so all splits last about as long. `state()["next"]` is
  the round to book, so a stage can be drawn as it goes:
  - `SwissStage`: teams with the same record meet, never twice while avoidable; half the field goes
    through. Series that send a team through or home are as long as knockout ones.
  - `DoubleElimination`: both brackets move on a step at a time to one grand final; also the rules of
    groups of four (`double_groups`).
  - `LadderStage`: the F2F Universal Ladder. Every active organisation enters level, rating moves
    between the two sides of a series, neighbours meet, and the best play a knockout. The rating is worked out from
    the results each time and is separate from the world ranking, reputation and amateur ELO.
  - A short field loses its last seeds to fit a Swiss stage or double elimination groups.
- **Match rules.** `CompetitionStore.map_rules` gives a series its rounds per half and per overtime half.
  `SeriesRun` hands them to `MatchEngine`, `CareerLeagueMatches` to `MatchSetup` (`max_rounds`,
  `overtime_rounds`, setup format v5), from which `MatchState` takes them.
- A round is spread over its first days (a ladder round over all of them); cup series avoid days either side already plays on.
- **`WorldRankings`** (pure rules plus `ensure`): the best twelve wins by opponent and event, prize
  money and results against opponents of a level, fading over a year; reputation stands in until there
  are enough results. Kept in `world_ranking` and `ranking_history`, never mixed with reputation.
- **`MapVeto`** chooses a series' maps from what both line-ups know and how they have done on each map
  (`series_veto`). The maps are the world's own: `CareerMaps` (`src/career`) keeps a list in the world database's
  metadata (`map_pool`, ID and name, 3 to 12; none stored = the official maps), `CareerStart` copies it into the
  career first of all, and everything asks `CareerRepository.map_pool()`. A community map counts once its simulation
  graph is baked (saving it in the Studio or installing its pack does that). A career does not start without the
  world's maps and names the missing ones; a map deleted later drops out of the pool. In co-op a
  friend who joins a match gets the map with the invitation; for matches of their own they need it installed, and
  Home says which are missing.
- **`TeamTravel`:** two days before a team's first series at a venue the journey adds tiredness by
  distance and is paid for by the club.
- `CompetitionStore` (`repo.circuit`) holds the tables of save schema v22 and world schema v3; formats and rules
  of their own came with save schema v31 and world schema v5.

The Hub derives tables from stored series scores. The local career result writer checks the due date,
the score and conflicting submissions.

**Managers (`src/career/management/`).** `ManagementStore` (`repo.management`, save schema v23) keeps
each team's approach: who decided it, the style, how well it suits the squad and the owner's trust.

- **`TeamStyle`** (pure): pace, daring and structure, 0-100. A manager's idea (`staff.pace`, `daring`,
  `structure`, 1-20; world schema v4) is bent towards the squad's nature by their tactics ability.
  `RoundPlanner` weighs plans by it and `SimEconomy` forces and saves by it. `MatchSetup` v4 carries
  both styles so that bots in played matches follow the same plan; it never touches a human's mechanics.
- **`ManagerDecisions`**: Mondays, who is in charge (manager, else coach) and how the team plays; a new
  style costs part of what the squad knew of the old one. Monthly line-ups, and the view of a player
  behind them: perceived rating, recent form, and the manager's taste in age. On market days a
  club relies on its own reports ([ClubKnowledge], below).
- **`JobSecurity`**: Mondays, each series result minus the expected one moves the owner's trust;
  ambition raises expectations and patience sets the limit. A club that cannot pay the severance keeps
  its manager. `WorldStaff.find_managers` finds the next one.

**Money and boards (`src/career/club/`).** `BoardroomStore` (`repo.board`, save schema v24) keeps
sponsor deals, owners' plans, building work and academy places.

- **`Sponsors`**: a main sponsor and two partners per club. A deal's worth is fixed when signed, from
  reputation and following, so money trails results. When it ends the world ranking is set against the
  sponsor's hopes: a bonus and often a new deal, or a farewell.
- **`ClubBoard`**: `outlook` is a club's ordinary month. Budgets in January and July come from income
  and savings, scaled by the owner's ambition; `WorldMarket.transfers` stays within them. Owners also
  start building work (`FACILITIES`; always when money is plentiful), take dividends unless the club is its supporters', and set a target place every January that moves
  the trust in the manager in December. Clubs in debt may be helped or taken over.
- **`Academies`**: youth facilities decide how many amateurs train with a club and how much more they
  learn (`worths`, used by `WorldAmateurs.monthly`). Ready ones sign there; New Year's rookies are taken
  from the rest.
- **`ClubLife`**: on 22 December, clubs in long debt close if no series still needs them. A small
  club's owner may want out when the team keeps falling short of the target or into debt (`weariness`,
  sooner for the impatient); a buyer takes a club with a name, otherwise it closes. A human at a club in
  debt is told every month. `active` is 0 and their history stays. The best of each lower tier moves up and a new
  organisation starts in tier 4, so tiers keep their sizes.
- The world is kept near `PLAYERS_PER_CLUB` professionals: rookies fill gaps, and those unwanted for
  `UNWANTED_DAYS` give up while there are too many.

**Scouting and transfers (`src/career/market/`).** `MarketStore` (`repo.market`, save schema v25) keeps
club reports, loans, agents and promises.

- **Three views of a player.** The hidden level; what the world believes (`player_perceived`), which drifts
  towards the truth plus `WorldDevelopment.company_bias` (players are judged by the level of their team,
  less so the better known they are); and what one club has found out (`club_report`).
- **`ClubKnowledge`**: Mondays, everyone whose job includes it looks at the players who could help the team
  most. A look adds an estimate as blurred as the judge is poor and raises confidence. Opponents of the
  past week count for less. Reports fade monthly. `view` blends reputation and report by confidence;
  `WorldMarket` buys, signs prospects and finds loan hosts by it. Only members of a club see its reports.
- **`Loans`**: in the windows, a bench player of up to `OLDEST` who hardly plays may join a lower-tier club that
  would start them. It is a contract of its own with the host; the `loan` row holds the terms at home.
  `settle` runs before contracts each day and brings players home at the end or when the host lets go.
- **`Agents`**: move salaries by negotiation, take a cut from the club, and give clubs a flattering first
  impression of clients who want to leave.
- **Human professionals (save schema v38 to v43, `StandingStore`, `repo.standing`):**
  - **Prizes and records (save schema v41, `AwardStore`).** `SeasonAwards` runs on the last evening of the year (`WorldSimulation.GALA`):
    player, newcomer, team, club and manager of the year, and the best of tiers 2 to 4. A year is worth the rating in
    matches for a club, the level those were played at, titles, and being there; humans are judged by the same lines
    (`club_map_line`). `WorldSeasons.close` names every event's most valuable player from its two best teams. Prizes
    bring reputation and a memory. The Hall of Fame page shows them, the race for this year's, and all-time
    records; a player's Career tab tells their years, computed from the maps rather than stored.
  - **Away from the server (save schema v42, `SocialStore`, `repo.social`).** One evening a day (`OwnEvenings`, `own_evening`): out with a
    teammate, practice, a listening ear, advice, clearing the air, or a stream. `felt` is pure: how a teammate takes it follows from
    their personality, the bond, their mood, a match tomorrow and how often it was lately. `DressingRoom` looks every evening for
    what is really going on in the squad (a feud, someone who wants out, a newcomer, a youngster, somebody dropped, a night out
    before a match) and brings one to the human at most every nine days (`own_moment`), with answers whose outcome depends on who hears
    them. Bonds count in `CareerSeriesEngine.chemistry` whenever a match is simulated, the human's own included, and in `MatchLobby`.
    `OwnFame` counts fans on Mondays (`own_fans`: reputation, the club's following, maps, prizes, loud interviews, streams) and runs
    personal sponsors on the first of a month (`own_deal`: up to two, each with a demand; missed twice, it ends).
    Nothing here touches the FPS.
  - **The record (`OwnStatistics`).** Reads every map of a player, played (`career_match_stat`) or simulated (`sim_player_map`), and slices it by
    kind, period, map and month. `MatchStatistics` also counts situations for played maps (attack, defence, pistol, save, post-plant,
    retake) into `counts.situations`; simulated maps name no attacking team id, so they skip that work.
  - **Achievements (save schema v43, `Achievements`, `own_achievement`).** A list each for players and managers; `facts` counts what the
    database already records, `daily` notes what was reached. They give nothing: the few notable ones become news.
  - **Speed over years (save schema v51).** What every map and every day asks of `sim_player_map` is answered by covering indexes
    (by player, by day, by a human's own match), so a long career does not slow the calendar.
  - **Buy-out clauses (save schema v50, `contract_buyout`).** `Buyouts`: a sum in a contract for which any club may talk to the player. In
    the world it depends on their ambition and loyalty, how well known they are next to the club, and both bargainers; clubs pay it when
    it is close to what they would bid. A manager can offer one for less salary; a professional can ask for one instead of money or a
    promise. It belongs to one contract: a renewal ends it.
  - **Following (save schema v49, `follow`).** `Following` keeps the players and clubs a human has an eye on, with a note and their level
    when it began. Private: the world does not know, and it is not the club's scouting list (`watchlist`).
  - **Goals for a year (save schema v48, `year_goal`).** `YearGoals` offers each human goals a step beyond their last year or where they
    stand; they choose up to three on Year in Review. Checked on Mondays, and on 31 December for averages and places. Nothing in the
    world depends on them.
  - **Plans for single players (save schema v47, `development_plan`).** `DevelopmentPlans` lets a human manager give a player something to
    work on, a new role to learn or a mentor. A focus only moves the weights in `PlayerGrowth.develop` (their sum stays the same), so
    it is no advantage over clubs of the world. A role is learnt over months of playing it (`role_step`) and then becomes the player's
    preferred one. A mentor's lesson depends on both characters and their relationship: a professional one leaves a `mentored` memory,
    a careless one can cost the pupil some of theirs.
  - **The boardroom and the scouts (save schema v46, `BoardroomStore`).** `Boardroom` is a human manager's monthly meeting with the owner:
    transfer money, wages, a facility or another goal. The answer comes from the club's money (`ClubBoard.outlook`), the owner's ambition
    and patience and their trust in the manager (`team_approach.trust`). Budgets can be shifted at a year of wages for the same transfer
    money. A human who owns the club sets the budgets and builds; `ClubBoard.plan` leaves both alone for them. `ScoutBrief` narrows whom
    `ClubKnowledge` watches for a human's club, and names the best find on Mondays: three names in ninety days, then only better ones.
    `StoryStore.club_records` is a club's book of records.
  - **Voices and legends (save schema v45).** `WorldFeed` writes the Feed from the results, moves and the human's own maps of the last
    week; it is computed on opening, seeded by the event, and never stored. `OwnVoice` is the human professional's post of the day
    (`own_post`): its effect on fans (`own_fans`) and on teammates' relationships comes from the last three days' maps, who follows and
    each teammate's character. `Legends` takes retired players into the Hall of Fame (`legend`) at the 31 December gala, after
    `SeasonAwards`: one of the 20 best careers ever (`AwardStore.best_careers`), a title, and 300 maps for clubs.
  - **Interface size and keys.** `PlaySettings.SIZE` sets `Window.content_scale_factor` (80 to 120%); the hub's page scrolls sideways
    when it is wider than the window. Space continues, Alt+arrows and the mouse's side buttons go back and forward.
  - **National teams (save schema v44, `NationStore` as `repo.nations`, `src/career/nations/`).** `NationTeams` picks squads and coaches,
    `NationsCup` runs the year by day of year inside the fortnights `CareerCalendar` leaves without club matches. A side in a `MatchSetup`
    is `nat_<nation>`; it is not an organisation. Simulated maps go through `CareerMatchSimulator.engine_map`, a human's through a normal
    `CareerFixture` (`NationsCup.book`, `record_map`), and `nation_map.match_key` is what the players' lines are kept under in both cases.
    The view `club_map_line` holds maps for a club only, so neither matches for a country nor simulated matchmaking count there.
  - **Finding and looking back (nothing stored).** `CareerSearch` ranks names for the hub's top-bar search (`StoryStore.named_like`, about
    1 ms a keystroke); `search_players` takes the Players page's filters and a sort from `PLAYER_SORTS`; `WeekBest` names the five of the week every
    Monday with the measure of `SeasonAwards`; `YearReview` puts a year together from the tables that already hold it.
  - **The guide (`CareerGuide`, `guide_page.gd`).** Topics in plain words, each naming the pages it is about; the "?" in the hub's top bar opens
    the topic of the page in front. A new page needs a topic.
  - **Reports of played matches (`PlayedTimeline`).** Turns the recorded events of a match played in the FPS into the form
    `MatchTimeline` gives simulated maps, when somebody asks for it; nothing extra is stored. `match_view` takes `{fixture_id}` or `{key}`.
  - `OwnManager` (`src/career/people/`): `picture` is what the leader of the club makes of the human, built from
    the same `ManagerDecisions.view` as for everybody else, plus the team sessions they played and the bond between
    the two (`player_standing`, halves every 150 days, starts again with a new leader). Every evening `daily` greets, settles
    goals and, on Mondays, compares places: only the weakest of the five is at risk, and never without a goal and a day
    first. `ask` answers for a place, pay, a role, a loan or a move. Talks are `player_talk` rows. Clubs led by a human
    are left out.
  - `OwnAgent` (`src/career/market/`): the same `agent` people. `bar` is the visibility they ask for; `share` is kept from the
    salary each month; `reach` adds to what clubs see; `salary` and `talk_chance` move contract talks. Looking for a club
    in secret (`agent_talk.looking`) brings bids and can leak to the manager.
  - `club_map_line` (`StoryStore.VIEWS`) is every map anyone played for a club, simulated or by a human: promises, loans and
    awards count from it.
  - Loans are offers of kind `loan` that `Loans.accept` turns into the same loan as anyone's; the club at home tops the
    pay up. Whoever is on loan gets no renewal or transfer offers.
  - `CareerOffers.ask_promise` is the alternative to asking for more money; `SquadPromises.settle` hands a human's promise
    to `OwnManager.promise_due`: a broken one lets them leave.
- **`SquadPromises`**: made to win over a doubtful signing, an unhappy player at renewal or an ambitious
  prospect; weigh on line-ups by the manager's loyalty; judged by the share of maps played.

**Manager Career (`HumanManager`, `ManagerStore`).** `CareerSession` has a human player or a human
manager; `club_id()` is their organisation either way. The manager is a row in `staff` with a contract
like any other, marked by `human_manager` (save schema v26), so sessions, negotiation, `JobSecurity`,
contracts and approaches by other clubs need no second set of rules.

- **Looking after saves:** `career_select` renames a save, goes back to its latest backup or moves it to the recycle bin
  (`CareerSaves.rename`, `restore_latest_backup`, `delete`), always after asking. `Credits` (`src/core/credits.gd`) feeds the credits screen; a test holds it to `CREDITS.md`.
- **Two careers, one hub:** `App.career_kind` picks what `career_select` shows; `CareerHub.PAGES` entries marked with a
  career belong to that one only. `CareerRoad` (pure reads) is each career's list of goals, shown on Home.
- **Own club** (`OwnClub`, `human_manager.owns`, save schema v35): `ClubLife.open` writes the club, `take_charge` puts the
  founder in charge for no salary. While `repo.manager.owner_of(org_id)` is set, `JobSecurity` never dismisses, the yearly
  closing for weariness and the owner's rescue skip the club. `ClubBoard.take_over` clears it; leaving the club calls it.
- **From player to manager** (`SecondCareer`, `CareerSaves.become_manager`): the player is retired, a `staff` row with their
  `player_id` takes over, and the session changes from `human_player_id` to `human_manager_id`. `human_players` and
  `own_player_id` count active players only, so the save opens as a Manager Career. A backup is made first.
- **Duties** (`manager_duty`: tactics, lineup, training, transfers, contracts, staff). Every system that decides one of these for a club
  asks `repo.manager.runs(org_id, duty)` first and leaves it alone when the human does it. A duty handed
  back is done by the staff as at any club. Signings the club makes join the bench of a human-picked team.
- **Orders** (`training_orders`) steer `TeamPlanner` from the next Monday; single sessions of the current
  week are changed directly.
- **Deals** (`ManagerDeals`, `DealStore`, save schema v27): the world's market settles a move in one step; a
  human's goes through `player_deal` (bid, counter, terms, offered, done, failed). Prices, interest and
  demands are computed from the inputs `WorldMarket` uses (contract length, importance, mood, agents,
  negotiation). Where the market would buy from a human's club, `receive_bid` leaves the choice to them.
  `ClubBoard` budgets bind; pay for a squad of `NEEDED_SQUAD` is always allowed, since AI clubs also refill
  their five regardless. `watchlist` sends the club's own scouts first to whom the manager named.
- **Match day** (`SeriesRun`, `LiveMatch`, `TeamTalk`): `MatchEngine` plays a map in steps (`begin_map`,
  `step_round`, `finish_map`; `play_map` runs them through). `SeriesRun` is one series for everyone;
  `LiveMatch` wraps the human's, holds everything in memory and writes it in one transaction at the end, so
  no transaction stays open while someone watches. Talks move `SimPlayer.day_form` by what the player is
  like and how they are doing; playing outside the drilled system lowers `SimTeam.drilled`. Both managers
  talk in a led match, neither in one left to the staff. `map_plan` (save schema v28) holds plans per map.
  A page in the middle of something implements `CareerPage.leaving()`, which the hub calls before the
  calendar moves.
- **Opponent report** (`OpponentReport`, `CareerPage.opponent_rows`): recorded maps and ratings are public; an
  opponent's style shows only with a recent `review` session on them.
- **Jobs**: where `WorldStaff.find_managers` picks the human, it makes a `manager_offer` and the club waits.
  Applying counts in the club's choice and lets the human leave a job for a smaller club.
- The hub shows pages by career type (`"career"` in `PAGES`). `CalendarRun` stops at the kick-off of the
  team's match and, if the staff lead it, again with the result.

**Calendar and simulated series.** `CareerCalendar` and `CalendarDay` are the only code that moves a career's date and clock.
`advance_until(day, minute)` runs in one transaction: everything due on the way happens, then the time is set. A failure
rolls back the time as well. `advance_to(day)` goes to midday of a day. Saving a played fixture result moves the clock
past the match. Continue refuses while the player has an unplayed fixture due (a calendar conflict). `SeriesSimulator` is pure: each map is won with a logistic chance from the
gap between the two starting fives' mean true ability (scale 6 points, 5–95% clamp), until one side
reaches the best-of target. Series of an organisation with a human under contract are never
simulated; playable league series follow once humans can sign for organisations (M14).
Cup brackets, promotion and relegation, and the F2F Universal Ladder remain planned.

### Living world (Milestone 14)

`advance_to` walks the days one at a time (`CalendarDay`). The whole jump is still one transaction. Pure rules
sit beside small appliers, so the maths is tested without a database:

- **Results (`WorldSimulation.apply_series`):** form (`organisation_form`, −100..100: old × 0.6 +
  40 × map margin) and Elo-style reputation (scale 25, K by competition tier, AI starters get half,
  stochastic rounding).
- **Daily (`WorldMarket`):** expiring contracts are renewed or released. Every 7th day of the year
  (`is_market_day`) organisations may try to upgrade their weakest AI starter. The weekly
  chance comes from `buy_chance(in_window, form)`: high in the January and July windows, low
  outside them, and raised for poor form. If no transfer happens, a clearly better free agent
  is signed instead and the starter is benched or released (`_make_room`). The buyer goes by tier, then reputation. The target must be 4+
  perceived points better and want the move (`wants_move`), and the seller must agree
  (`sell_chance`). Fees and finances do not exist yet. Then organisations short of five starters
  promote a substitute or sign a free agent, 35% chance per day. Decisions use
  perceived values (what the world believes), never the hidden truth. A human's contract just
  expires, as a headline.
- **Staff careers (`WorldStaff`):** monthly, contracts run out and are renewed unless someone clearly
  better is available, the person has outgrown the club or its tier no longer has the job; empty
  jobs go to the best believed candidate who would come and can be afforded. At New Year old staff
  stop, and retiring players who read the game and lead may start a second career
  (`staff.player_id`). Staff wages are paid. Managers plan the week and staff lead its
  sessions; how managers decide tactics, line-ups and signings is under **Managers** below.
- **The team week (`src/career/training/`, save schema v21, `TeamStore` as `repo.team`):** each Monday
  `TeamWeeks.ensure` plans every organisation's week. `TeamPlanner` (pure) picks the kind of week
  (match, training, light, bootcamp) and its sessions from the matches ahead, the squad's
  tiredness, confidence, youth, and knowledge of its system and the maps, as the manager sees them.
  Scrims are paired between teams that want one at the same time. Each day `CalendarDay` runs
  `TeamWeeks.run_day` before that day's series: `TeamSessions` (pure) says what a session is worth
  from who leads it, the facilities, the squad's professionalism and bonds, and each player's
  freshness; there is no fixed gain. It leaves `player_practice` (read and cleared by the monthly
  review), `player_map`, and `player_condition`: tiredness, confidence, understanding of the
  team's system, and injuries (`PlayerCondition`, pure; risk grows with tiredness).
  Confidence comes only from playing regularly and from prepared sessions, never from one good match.
- **Condition on match day:** `CareerRepository.lineup` puts a substitute in for a starter who is out
  (a benched human included) and gives each member a `condition` in ability points. `MatchEngine`
  adds it, the line-up's map knowledge, its drilled system and its study of the opponent. In played
  matches it shifts the AI players' abilities (`BotSkill.on_the_day`); it never touches the human.
- **The human's week:** a scrim against the arranged partner, or a drill on a day of individual
  practice, becomes the team's session (`TeamWeeks.join_session`). Humans have no tiredness or
  injuries and gain no hidden abilities.
- **The amateur scene (`WorldAmateurs`):** 500 young players who learn by `PlayerGrowth`'s rules
  without a team. At New Year the most promising for their age become the rookies (`WorldRookies`),
  the oldest give up and new teenagers start.
- **Prospects and places (`WorldMarket`):** weekly, organisations with room on the bench may sign a
  young free agent (`sign_prospects`, judged on perceived level and age, never the hidden ceiling).
  Monthly, a substitute who has outgrown the weakest AI starter takes the place (`review_lineups`).
- **Monthly (`PlayerGrowth`, applied by `WorldDevelopment`):** no one improves just for being an age.
  `gather_months` collects each AI player's month as a `PlayerGrowth.Month`: maps, rating, the
  opposition's level and what they did (simulated lines and the human's played matches), their
  sessions they took part in, the best teammate at each ability, and their own personality, mood and
  morale. The pure rules turn that into learning, the abilities it shows in, rust, and how much of
  ageing is felt. Age sets only how easily things sink in, and decline from 30 (experience from 33).
  The hidden ceiling moves: up for young players who shine against real opposition, down when talent
  sits unused. `player_ability_history` keeps the overall and `player_month` (schema v19) the public
  reasons, shown on the player page's Development card. Perceived values
  drift towards the truth, scaled by `exposure` (maps watched that month, from
  `sim_player_map`). `confidence_after` closes part of the room to the tier's visibility cap
  per map watched and lets an unseen player's read go stale. Reputation drifts towards the tier
  range.
- **Scouting and PR follow evidence:** `CareerDevelopment.scout_report` (pure) weighs the
  subject's maps in the last 90 days and tier visibility. Thin evidence can stall an estimate's
  progress towards actual ability. `CareerSpending.pr_effect` (pure) sells the human's month
  (`form_since`: maps, rating, wins) against the gap between reputation and perceived level.
- **Money (`WorldFinance`):** balances live in `organisation_finance` and `player_finance`. Every
  movement is a `finance_ledger` row, so a balance always equals its ledger sum. `ensure` gives
  organisations without finances an opening balance, which covers older saves. Monthly: income
  Sponsors and supporters in, wages and upkeep out, and humans paid (see **Money and boards**). A series win pays
  `SERIES_PRIZE` by tier. Transfer fee = `(rating − 40)² × 60 × age factor × contract share`.
  Every signing uses `affordable_salary`. Pay has no ceiling: past the top of a tier's range every rating point adds
  `WorldMarket.STAR_PAY`, so a club's wage budget decides how many stars it can have.
- **Being tempted away.** At the same level a player listens to a club that is no bigger when it pays `TEMPTING_RAISE` of what they
  earn; `CareerChoice.for_pay` weighs the money against everything else, more for those who play for it.
- **Season endings (`WorldSeasons.close`):** a season whose last series or final is decided is
  closed once from its final placings:
  - the final table is stored (`league_record`);
  - prizes are paid through the ledger, and `SQUAD_BONUS_SHARE` of them goes on to the players;
  - podium and last-place reputation changes apply;
  - podium squads gain `player_honour` rows and reputation;
  - humans in a paid squad get their part of that share as a `bonus`;
  - a human's finish is a headline.
- **Match engine (`src/career/sim/`):**
  - `MatchEngine` is pure. It takes two `SimTeam`s of `SimPlayer`s and plays a map round by
    round, returning the score, every player's counts (reduced from its event stream by
    `MatchStatistics`) and rating, the MVP, a round log, highlights and the event stream.
  - `CareerSeriesEngine` builds teams from the career (AI players' true abilities, humans'
    perceived values, traits, morale). It plays the series and writes `sim_map`,
    `sim_player_map` and `player_morale`, plus reputation and news. Monthly it fades morale
    and moves AI perceived duel skills towards recent form.
  - Simulated lines never enter the recorded statistics tables.
  - The engine lives on the career layer and never touches the FPS runtime, so career
    attributes still never affect real aim, recoil or movement.
- **Promotion and relegation:** organisation tiers change only by swaps at season or cup end,
  recorded in `organisation_move`. A team only takes the place of one it did not meet when it stands
  higher in the world ranking. Tier drives income, scouting caps, salaries and reputation
  drift, so a promoted organisation grows into its new level over the following months.
- **Contracted humans (`CareerHumanContracts`):**
  - transfer and renewal offers are `career_offer` kinds; the table was rebuilt in v11 to add
    them and a `fee` column;
  - benching is a contract flag, set by the manager (`OwnManager`), never by a roll;
  - v40 rebuilt the offers once more for loans and for the promise a contract comes with;
  - `organisation_has_human_starter` decides whether an organisation's series are the
    human's to play.
- **Per-save start (`CareerStart.vary_world`):** runs once at career creation, after the
  database is copied. It only uses balanced tier swaps, form, contract dates and potential
  rolls inside authored ranges.
- **Human spending (`CareerSpending`):** `human_service` holds monthly services, charged in
  `WorldFinance.monthly` and ended when unaffordable. `human_purchase` holds one-offs with
  cooldowns. Effects touch perceived values, confidence and reputation only, never FPS
  mechanics.
- **Yearly:** retirements by age and level, then an original rookie class (`WorldRookies`, name
  pools shared with the generator) of at least 10, enough to replace the retired. 
- **News (`world_news`):** one row per story with importance 1–3. `continue_until_event` stops on
  the player's match day, any headline, or after 7 days.

**Simulate match (development option).** `CareerMatchSimulator`, shown in debug builds only,
resolves the pending career match with the world's series model:
- Strength is the lineup's mean ability (AI true abilities, human perceived rating) plus form.
- `map_win_chance` picks the winner; the loser's rounds are closer when the sides are even.
- The result is saved through the normal `record_result` with `allow_simulated`, carrying
  `SOURCE_SIMULATION` and no telemetry. No statistics or performance rating are recorded and no
  opinions move. The result still counts (owner, 2026-11-17): amateur ELO and reputation
  change from the win or loss, and league series move the human's reputation.
- League series simulate every remaining map in one press.

Whether this becomes a player-facing feature is the owner's call.

Humans are never developed, retired or re-rated by the world. Their skill is the person, and their
reputation and ELO move only through played matches (`CareerDevelopment`, and their own league
series via `apply_series(..., played = true)`).

**Path to pro.** `CareerOffers.daily` runs inside the world day:
- Lapsed offers expire.
- An unsigned human with at least 3 amateur matches in the last 30 days may be invited to a trial
  by the best tier that can see them. The daily chance (`invitation_chance`) grows with matches
  played and with how far they stand out for that tier, and falls with each recent failed trial.
  Visibility is
  half their reputation, plus (ELO − 800) / 20, plus recent form; their perceived level must be
  within 12 of the tier's norm.

Offers live in `career_offer`. The status flow is pending → accepted (trial booked) → passed /
failed, or declined / expired / withdrawn. A partial unique index allows one open approach per
organisation.

**Matchmaking.** `CareerFixtures.schedule` takes a party (up to four). `AmateurMatches.fill` finds the others near the
party's average level, a human's being what their ELO says ((ELO − 600) / 8), from the amateur scene and unsigned
professionals, and splits them into two even mixes. Amateurs have no `player` row, so `career_match_stat` skips them; their part is
in the match's raw events only. A signed human also meets professionals of other clubs without
a match that day. `_against_club` is only for worlds with too few people.
`MatchLobby` says who can be invited: humans in the career now, friends and teammates. Whether somebody is online is
drawn once a day from their id and the day, so that the career host and a friend's game agree; matches, injuries,
tiredness and dislike rule them out. `remember` runs with each result: it moves `lobby_contact.liking` (`LobbyStore`, save
schema v36) and, for professionals on the same side, their `relationship`. `liking`, the gap in level and how sociable
they are decide whether they accept as a friend. The career host fills in who is here; a friend's game cannot claim it.

**Testing help.** `App.can_skip_matches()` allows "Simulate match (testing)" in the editor and in
builds with the `playtest` export feature (the owner's local build), never in a public one.

A trial is an ordinary `CareerFixture`, against a random club of the nearest tier on a random map
of the pool. A simulated trial is judged on the simulated rating. `CareerFixtures.record_result` finds it through
`career_offer.fixture_id`, and `apply_trial_result` decides the contract offer. Signing benches
the weakest AI starter.

`CareerLeagueMatches.schedule_due` books the first map of the oldest due series for a contracted
human. Each saved map is linked through `league_series_map`. `record_map` either books the next
map without advancing the day, or publishes the series with `record_league_result` and
`apply_series`.

The FPS runtime always plays the human at home, so `human_home` maps the score back to the
league's sides. The maps come from the series' veto (`MapVeto`), the length of halves and overtime from
the competition.

### Bot AI (Milestone 6)

```
 map document ─► MapBuilder ─► world colliders ─► NavigationBuilder.bake ─► NavigationRegion3D
                                                                                  │
 BotSkill (data) ─► AimModel (pure)                                              ▼
                        │            BotController (CharacterBody3D, src/ai/)
                        └──────────►  perceive → engage / move / search
                                       │ trigger, view          ▲ goals, watch points, interact
                                       ▼                         │
                               WeaponController (shared)    BotSquad (scenes/fps_sandbox/)
                                                              ▲ buy, spawn, objectives
                                                              │
                                                     MatchDirector ◄─► MatchState
```

- **Individual layer (`src/ai/`).** `BotController` only knows enemies (a Health list), a goal, a
  watch point and an interact flag. It shoots through the same `WeaponController` and hitboxes as
  the player, so bots obey every weapon rule (spread, recoil, armour, falloff).
- **Shared movement.** The player and bots inherit `CombatantMovementBody` and use the same
  `PlayerMovement` tuning. They share acceleration, friction, weapon and stance speed limits,
  jumps, landings, stamina, capsule clearance and the speed passed to weapon spread. Bot
  navigation and combat supply movement intent.
- **Sandbox free-for-all (`SandboxBots`, `RoamPlanner`).** Sandbox bots each get their own team,
  so they fight the human and each other. They share one combatant list; team checks skip
  themselves. They spawn at the clear spot farthest from every living combatant, using both
  teams' spawns and the roam points. With no team plan, `RoamPlanner` (pure) scores interest
  points built from the map (bombsites, callout areas, anchors, AI hints, spawns and random
  navmesh corners):
  - interest weight, plus a bell around a 22 m trip;
  - a penalty for the last 4 destinations;
  - a pull towards gunfire heard within 45 m during the last 6 s, which becomes a push when the
    bot is at 40% health or below.
  On arrival a bot lingers for 1.2–3.5 s, watching the latest gunfire or the farthest visible
  point of interest. It walks within 14 m of recent gunfire. Fighting and searching stay the
  bot's own (`BotController`). This is sandbox behaviour only; matches use `BotSquad`, and team AI
  is M7.
- **Moving like a player (M7 A).** In a fight a bot strafes between bursts and counter-strafes:
  it only fires once its speed is at most 34% of a full run (`ACCURATE_SHARE`), unless the enemy
  is within 5 m. How often it strafes is `BotSkill.strafe`. Side steps are checked against the
  navmesh. On the move it pre-aims the nearest place in sight (ahead or to the side) that its
  team has not cleared, and looking at a place clears it for every teammate. When it loses sight
  of an enemy it holds that angle for 1.2 s, then follows up aimed at it. Holding a watch point,
  it jiggle-peeks (`BotSkill.peek`), more readily when the enemy was just seen near what it
  watches. It walks quietly where a teammate saw an enemy in the last 4 s.
- **Team knowledge (`TeamKnowledge`, pure).** One per team in a match, built from the map's
  simulation graph places (`SimMap`, map data rather than the career database; spawns are left
  out). It records which places were checked (forgotten after 8 s) and where teammates saw
  enemies (forgotten after 10 s). It holds only what a teammate saw. `BotSquad` resets it each
  round and advances it each physics frame. On a map without a graph, bots get none and look
  along their paths.
- **Utility (M7 B).** `UtilityLineup` (src/ai) solves a throw: the view angles and one of the
  player's three throw speeds that make a grenade go off within a tolerance of a target. It runs
  `GrenadeFlight` from the same origin `WeaponController.throw_current` uses, and the same
  detonation rule as a live grenade (`ThrownGrenade.goes_off`), so a solved throw lands where it
  says and the geometry rules out impossible ones. The search is coarse (speeds × pitches × small
  yaw banks, straight throws first, stopping early on a good answer) and then fine. It takes
  about 30 ms when a throw exists and longer when none does, so at most one solve runs per squad
  decision. `BotController.throw_utility` takes the grenade out, stands still, turns onto the
  line-up and throws it through `WeaponController`, which records it like a player's throw. It
  then goes back to a gun, and an enemy in sight cancels the throw. A thrown flash goes into
  `TeamKnowledge.flashes`, and teammates within 26 m turn their backs until it pops.
  `SiteExecute` (pure) plans a site take from the map's own data:
  - the place before the entrance on the walked route is the staging point;
  - the "ai_hold" hint nearest the entrance gets a smoke, and so does the site's other entrance
    nearest the defence spawn;
  - the next hold within 18 m gets fire;
  - the flash pops 2.4 m up and 5 m past the entrance.
- **Attack styles (`AttackPlay`, M7 C part 1).** Each round `BotSquad` builds the attackers' play.
  `AttackPlay.choose_style` weighs the style from players and utility carried: a split needs four
  players and a second way in, and executes need utility. A play is one lane (a `SiteExecute`)
  or two for a split; a second lane's way in must not be reached through the site.
  - Each lane runs approach or gather, then utility, then go. `order_for(bot)` gives each bot a
    goal or a hold; `{}` means push the site as before.
  - Throws are handed out in parallel, one line-up solve per squad decision, to carriers that
    are free. A throw with no line-up from the gathering spot is retried from the doorway.
  - Each style decides who is let go when. Execute waits for the flash to leave the hand. Execute
    together releases non-throwers at once and throwers as their grenade leaves. Supported entry
    lets the entry pair go off the first flash while supports throw the rest.
  - The two bots nearest the entrance (the bomb carrier only if nobody else) form the entry
    pair. The trader is ordered to the entry's shoulder until the entrance, a double peek.
  - Contact, a drop or plant, or under 30 s left sends everyone in.
  - The utility window scales with the slowest thrower's line-up time.
  - Each style throws at its own hurry (`AttackPlay.HURRY`). `BotSkill.throw_timing` turns a
    hurry into this throw's settle time and spread: the pace varies around `lineup_time`, about
    7% of throws (more when hurried) are snapped off at once, and spread grows as the throw gets
    quicker, up to 3.2× for a snap.
  - `lineup_time` follows the raw Utility ability on a curve: about 6 s at Utility 5, 1.5 s at
    55 and 0.5 s at 90+.
- **The leader (`BotTactics`, M7 C part 2).** Each bot team's calls come from the career sim's
  own `RoundPlanner`, fed with `SimPlayer`s built from the bots' lineup (role and abilities; the
  sandbox fills every ability from the skill preset). It is pure career-sim logic and never
  touches the database. `BotSquad` turns the `RoundPlan` into orders:
  - the plan's kind gives the `AttackPlay` style; an execute picks execute, execute together or
    supported entry by the team's coordination, aggression and utility;
  - lurkers and map-control jobs hold their place; a fake throws at the other site, then goes;
  - a default calls its hit with `call_hit` on the sightings in `TeamKnowledge`;
  - defenders take their planned spots (on a hold hint within 14 m, one bot per hint), rotate with
    `rotation_for`, and after a plant `retake_or_save` sends them in as an `AttackPlay` from
    their own side, or saves;
  - attackers cover the site's entrances while the carrier plants and after the plant;
  - at round end the leader learns (`learn_attack` / `learn_defence`).
- **Mid-round calls (`TeamCall`, M7 D).** A call is pure data: kind (execute, hold, rotate,
  save, regroup), site, caller. `BotSquad.issue_call(team, call)` is the only way in, for the
  AI leader and for a human (`MatchDirector.make_call`, from the HUD's call menu), so bots obey
  a human IGL exactly as their own leader.
  - Attack: an execute builds a new `AttackPlay` from the place nearest the team (falling back
    to the usual way in). A regroup rebuilds the play from the usual way in, so the team falls
    back to its gathering spot; for 6 s, contact does not send them straight back in. Hold
    pins each bot to where it stood; save sends them towards their spawn.
  - Defence: a rotate sets every defender's rotation (after a plant, onto the bomb's site: a
    forced retake); hold stops rotations; a regroup gathers them at the staging point of the
    site's way in from the defence spawn; save is the same as after a plant.
  - `BotTactics.adapt_attack` / `adapt_defence` are pure reads of the round, from numbers,
    clock, distances, sightings and losses in the push. They are tested without a scene and
    make each kind of call at most once a round. A human's call stops the AI calls for that
    team that round.
- **Team economy (M7 E).** At round start `BotSquad._team_buy` hands each leader what its bots
  carry. `BotTactics.team_buy` copies that onto the leader's `SimPlayer`s and runs
  `SimEconomy.call_buy` and `SimEconomy.buy`, exactly as in a simulated match. The purchases
  that come out (`SimEconomy.receipts`: buyer, receiver, item) are made in the match's own shop,
  `MatchState.buy`, or `buy_for` for a drop. Simulated and played rounds therefore buy the same
  way. A map without a simulation graph keeps the simple per-bot buy.
- **Everything from stats.** Every number that makes one bot play better than another lives in
  `BotSkill`. In a career match it is derived from that AI player's abilities
  (`BotSkill.from_abilities`); the sandbox uses the easy/normal/hard presets. Nothing a bot does
  is instant:
  | Behaviour | `BotSkill` field | From abilities |
  | --- | --- | --- |
  | reaction before firing | `reaction_time` | reaction |
  | turning | `turn_speed` | movement, reaction |
  | aim settle | `aim_gain`, `error_decay` | aim |
  | first-shot error | `initial_error` | crosshair placement, aim |
  | headshot choice | `headshot_bias` | crosshair placement, aim |
  | recoil pull | `recoil_control` | spray control |
  | fire threshold | `fire_tolerance` | composure, consistency |
  | spotting | `view_angle`, `view_distance` | game sense |
  | close awareness | `awareness_radius` | game sense |
  | bursts | `burst_distance` | composure, consistency |
  | strafing | `strafe` | movement, spray control |
  | peeking | `peek` | game sense, movement |
  | counter-strafe discipline (how slow before shooting) | `accurate_share` | movement, composure |
  | angle checking | `clearing` | game sense, positioning |
  | holding a lost angle | `search_hold` | game sense, positioning |
  | turning from a team flash | `flash_lead` | teamwork, communication |
  | throw spread | `utility_error` | utility |
  | time lining up | `lineup_time` | utility, composure |
  | hearing (share of a sound's distance picked up) | `hearing` | game sense |
  Human players are never affected by any of these.
- **Fair by construction.** Perception uses a view cone, view distance, awareness radius and
  world-only line of sight; aiming has a reaction delay, a capped turn rate and an acquisition
  error that decays. Skill presets change these numbers, never the rules.
- **Objective layer (`BotSquad`).** Buys, places bots and turns the leader's calls
  (`BotTactics`) and the attack play (`AttackPlay`) into goals; the carrier plants and a defender
  defuses, carries out mid-round calls (`TeamCall`) and buys on the leader's call. `BotController`'s
  API stays.
- **Navigation.** Baked at runtime from static colliders on the world layer, so any editor map
  works. Paths are re-requested when a query came back empty (e.g. before the map synced).
- **No career coupling.** Bots receive a `BotSkill`; later the career will map professionals'
  simulated abilities to skills when building a `MatchSetup` — the FPS runtime never reads them.

### Sound (Milestone 22)

`src/audio/` is presentation only. It listens to signals and never changes an outcome.

- **Slots and recipes.** `SoundCatalog` names every sound by a stable slot ID (`shot_ak47`,
  `step_wood_2`, `bomb_beep`, ...) and gives its recipe. `SoundSynth` (pure) renders a recipe:
  layers of filtered noise and pitched tones, each with a delay, attack and exponential decay,
  mixed and normalised. Rendering is deterministic from a fixed per-slot seed.
- **Files.** `tools/generate_sounds.gd` writes every slot to `assets/audio/<slot>.wav`.
  `SoundLibrary.stream(slot)` plays, in order:
  1. `assets/audio/supplied/<slot>.ogg|wav|mp3` (a supplied replacement);
  2. the generated file;
  3. the recipe rendered on the spot.
  A slot is never silent.
- **Music.** `MusicScore` (pure, deterministic) composes and renders two quiet loops, one for the menus and one for the
  career; `tools/generate_music.gd` writes them to `assets/audio/music_menu.wav` and `music_career.wav`. `MusicPlayer` (a child
  of `App`, never made when headless) fades between them on `scene_changed` and is silent in matches and in the map editor. A
  supplied `assets/audio/supplied/music_menu.ogg` (or `music_career`) plays instead.
- **Buses and settings.** `AudioSettings` creates Master, Music, Effects, UI and Voice and applies the
  saved volumes (`user://profile/audio_settings.json`, `f2f.audio_settings` v1). `App` applies
  them at start-up, and the Settings screen has the sliders.
- **Playing.** `SoundPlayer.play_at` makes a self-freeing `AudioStreamPlayer3D` whose range comes
  from its kind (`SoundCatalog.RANGE`: shots 90 m, snipers 140 m, footsteps 26 m, ...). When a
  ray from the camera to the sound hits world geometry, it plays 9 dB quieter and muffled
  (1.4 kHz cut-off). `play_flat` plays unspatialised: the player's own sounds and the interface.
- **Sources.**
  - `CombatantSounds` is attached to the player and every bot. It plays weapon signals (shot by
    weapon, reload, draw, knife, throw), damage (hit, headshot) and the movement body's `stepped`
    and `landed` signals. Footstep surface: a ray down finds the map piece, whose holder
    carries `material_id` meta from `MapBuilder`, and `SoundCatalog.surface_of` maps it to
    stone, sand, wood or metal.
  - `CombatantMovementBody` emits `stepped` every 2.1 m only while running (over 60% of run
    speed, not walking or crouched), so walking is silent by construction.
  - `UtilitySounds` plays `UtilityField.grenade_bounced` and `detonated`.
  - The bomb beeps as it blinks.
  - `MatchDirector` plays plant, defuse, explosion, round start and end, and buy or denied.
  - `UIFactory.button` clicks.

- **Hearing (stage B).** Hearing is gameplay, so it does not depend on audio playing (it works
  headless and muted). `BotSquad` connects every combatant's `stepped`, `landed`, `shot_fired`
  and `reload_started`, and the utility field's bounces and frags, to `make_noise`. Each decision
  tick `_hear` gives every living enemy bot each recent noise once. A noise counts when it is
  within `HEARING_RANGE[kind] × BotSkill.hearing`, or within 55% of that when a wall is in
  between. The bot then calls `BotController.hear`, which makes it pre-aim the spot for 1.8 s
  after its reaction time unless it is fighting, and the team's `TeamKnowledge.report_enemy`
  records it. Teammates' noises are ignored.

### Weapons, Coats and Magnets

Terminology used everywhere, including the UI: a **Coat** is a weapon finish (camo/skin); a
**Magnet** is a weapon sticker.

```
 assets/weapons/<id>/model.glb ─► WeaponVisual ─► first-person viewmodel (WeaponEffects)
 WeaponModels (orientation, size,      │        ─► inspection (F) and the Armoury preview
   Coat layout, zones, slot layout)    ├─ apply_coat(texture)   replaces albedo on painted surfaces
 data/weapons/magnet_slots.json ───────┴─ set_magnet(slot, id)  one Decal per slot, on top
 CoatLibrary   official res://data/coats/coats.json + player user://coats/*.coat.json
 MagnetCatalog res://assets/magnets/<id>.png (26)
 CosmeticProfile  user://profile/cosmetics.json  ◄── Armoury (draft, Save)
```

- **Two layers per weapon.** `WeaponCatalog` keeps gameplay numbers; `WeaponModels` keeps
  presentation (model, how to turn and scale it into weapon space, Coat texture size, kit,
  zones, slot layout, credit). Nothing in `src/cosmetics` affects how a weapon shoots. The sandbox
  starts with an AK-47 and G17. Matches start with a G17; bots buy an AK-47 or SKS.
  Career statistics resolve retired weapon IDs to their original labels.
- **Weapon space.** Barrel along −Z, up +Y, left side −X, centred, true length in metres.
  `WeaponVisual` computes the fit once per weapon; skinned models are measured through their
  skeleton. Parts a source file lays out beside the gun can be hidden or aligned (`hide`, `align`).
- **Factory finish.** Each model keeps its own materials and textures. A Coat duplicates the
  factory material and swaps only its albedo texture; removing the Coat restores the factory
  material object. An empty Coat ID always means factory.
- **Coats are data.** A Coat is a PNG in the weapon's Coat layout plus a record
  (`f2f.coats` v1: id, name, weapon, rarity, texture, source, unlock). Official records live in
  `res://data/coats/coats.json` (empty today), player Coats in `user://coats`. Adding one needs
  no code. A Coat only fits the weapon it names, and its texture must match the layout size.
- **Kit conversion.** The simplified kits export a full-size PNG in the layout of the model
  shipped in `assets/weapons` (the model each kit's `Which_Model.txt` names), so an export is
  used as-is by `CoatLibrary.import_png`. The kits' zone masks ship in
  `assets/weapons/<id>/zones`; `CoatLibrary.compose` paints zones (flat colour or artwork) over
  a base image through those masks, which is the basis for in-game painting later.
- **Magnets.** Five slots per weapon. The layout (side, position along and up the weapon, size)
  is authored in `WeaponModels`; `tools/build_magnet_slots.gd` projects each onto the mesh and
  stores the surface point and the Coat UV under it. At runtime each slot is a `Decal` that
  projects in from its side, so a Magnet follows the surface, sits on top of any Coat and is
  never baked into one. Decals and weapon meshes share a render layer so Magnets never mark the
  world. A fixed matt, non-metallic ORM keeps Magnets readable on bare metal.
- **Customisation.** `CosmeticProfile` (`f2f.cosmetics` v1) stores, per weapon, the Coat ID and
  five Magnet IDs. It belongs to the player, not to a career, so the career database is not
  involved. Stale entries load as factory finish / empty slot. The Armoury edits a draft and
  writes on Save.
- **Authoring vs runtime.** `authoring/coat_kits` holds the kits and templates (with a
  `.gdignore`, so Godot neither imports nor exports them). `tools/import_weapon_assets.py`
  copies everything from the source folders and can be re-run.
- **Knife looks (2026-11-21).** Everyone carries the same knife (`wpn_knife`: one set of
  gameplay numbers). What it looks like is a cosmetic choice: seven knife models
  (`WeaponModels.KNIVES`, IDs `knf_*`, entries with `"knife": true`, no Magnet slots) and
  `CosmeticProfile.knife`, saved as an optional `"knife"` field in `f2f.cosmetics` v1 (older
  files load with the default knife). `CosmeticProfile.model_for(weapon_id)` maps the carried
  knife to its look; the viewmodel, inspection and Armoury use the look's ID, so Coats, zone
  masks and inspections are per knife look. `WeaponModels.ids()` stays the ten guns;
  `all_ids()` adds the knives (Armoury). The FPS Sandbox shop (`MatchHud` with
  `practice_shop_only`) adds a knife column that sets and saves the same choice.
- **Moving parts.** A model entry may list `"parts"` (node name -> turn axis). Each part node
  sits on its pivot, and `WeaponVisual.set_part_angle` turns it from rest; inspections drive the
  butterfly knife's two handles this way.
- **Knife assets.** `tools/import_knife_assets.py` builds everything from the knife pack (one
  GLB, checked by SHA-256): a GLB per knife with its textures (butterfly split into blade and two
  handles on their pins), paint-zone masks generated from the mesh (connected parts plus the
  pack's metallic map, one small rule per knife; zones never share a pixel and grow a few pixels
  into empty texture space) and a Coat kit per knife in `authoring/coat_kits` (factory finish,
  zone guide, legend, masks, notes). It is a developer tool and needs numpy and Pillow.
  `tools/capture_knives.gd` photographs every knife for checking.
- **Not yet:** shipped Coats, in-game painting, unlocks, drops, rarity effects, inventory, knife
  looks on other players. The records already carry rarity and unlock fields, and
  `is_unlocked` is the single gate.

### Character models and the Character Creator (2026-11-21)

Player Career separates everyday Wardrobe, Shopping, FPS Locker, Armoury and Crates.
The Universal male and female rigs wear the fitted range. `FittedKit` builds clothing from
the skinned body surface in bind space and caches it by body and style. `fitted_fabric.gdshader`
uses undeformed coordinates for clean cuffs and seams. Add styles in `FittedKit.STYLES`.
The other two rigs are for FPS looks. The locally licensed Creative body and its items are
only available on machines with the pack installed.

`CareerCloset` stores version 2 JSON under `closet/<player_id>` in career metadata. The
previous save's incompatible looks are archived and compatible legacy purchases carried over.
`PlayerActions` derives the buyer from the human session. The host checks the body, pool
and serial, selects the reward, and commits inventory and ledger expense together.
The reel only presents that result. App supplies the equipped FPS appearance and weapon
loadouts. The main-menu sandbox profile remains separate.

`DropCatalog.PACKS` defines title, price, description, colour and an optional array of reward
IDs. See Championship for a mixed collection. Use a character ID or prefix a weapon cosmetic
ID with `magnet/`, `knife/` or `coat/`. Collections share ownership. Coats appear when
official art exists. Eligible tier weights are normalized over unowned, compatible items.
Each item within a tier is equally likely. The remaining odds appear before purchase.
The eight weights total 10,000 when all tiers are present, including one for Mythical.

The developer Character Creator includes a timeline and Skeleton switch. Scrubbing pauses the
clip and turntable. A playback speed resumes animation. `CharacterRig.sample_clip` takes seconds.
`CharacterRig.socket` returns the same named attachment on repeated calls until the base body
changes. Reacquire sockets on a body change. The head, chest, hips, paired hands and paired feet
use Godot humanoid names across the packs. The overlay uses the retargeter's effective parents
for detached IK chains. Run `python tools/audit_rigs.py` with NumPy to inspect runtime GLBs.
The character suite samples all clips on every installed body and checks socket transforms.

- **Assets.** `tools/import_character_assets.py` reads the downloaded packs straight from their
  zips. It copies the originals to `authoring/characters/source/` (`.gdignore`, git-ignored)
  and splits each pack into one GLB per item with `tools/gltf_pack.py`. The script skips
  duplicates by mesh digest, keeps textures as external PNGs and writes each model's `.import`
  file. Output goes to `assets/characters/<pack>/` (lowercase, as the project uses snake_case):
  - Quaternius *Ultimate Modular Males* (CC0): 11 outfits × head/body/legs/feet plus a
    backpack, and `animations.glb` with the pack's 24 clips.
  - Quaternius *Universal Base Characters* (CC0): 2 bodies, hair, beard and eyebrows.
  - ithappy *Creative Characters FREE*: 30 items. It is royalty-free but grants no
    redistribution, so it is git-ignored and exists only on machines that ran the importer.
- **No shared skeleton.** The three packs use three different rigs:
  - the modular rig: 62 bones, IK feet under the root
  - Unreal-style: 65 bones, T-pose
  - Mixamo-style: 44 bones, A-pose

  Each pack has a `BoneMap` (`assets/characters/rigs/`) that renames its bones to
  `SkeletonProfileHumanoid` names at import. Retargeting is done at runtime by
  `CharacterRetargeter`, a `SkeletonModifier3D`, because `RetargetModifier3D` mangled the limbs
  across these rest poses. It copies each bone's model-space rotation from the animation rig
  with the two rest poses aligned along the bone. Bone directions come from the profile's
  parent links, walking past bones a rig lacks. It scales hip motion by hip height and places
  detached bones, such as the modular IK feet, from their profile parent. One clip set
  therefore drives every body.
- **Catalog.** `data/characters/character_catalog.json` (`f2f.character_catalog` v1) is the
  source of truth, read by `CharacterCatalog`:
  - Packs carry licence and redistribution flags.
  - 16 slots, from head and hair through headwear, face, clothing, hands and footwear to
    accessory.
  - 4 bodies, each with its slots, required slots, defaults, skin rules and head box.
  - 85 items: slot, model, fitting bodies, colour channels (one per material, optional team
    role), covered slots, unlock metadata and `hides_hair`.

  Items are skinned to their own pack's skeleton, so they fit only that pack's bodies (`fits`).
  A few head items are listed under `adapt`, where they are carried by the target's Head bone
  and fitted from their own body's head box to the target's. The fit starts from the Head
  bone's bind pose in the body's own skin, not its rest pose: on the modular rig the two differ,
  and using the rest pose left hats floating and tilted. Each was checked by eye; rejected
  pairs are simply not listed. A model missing from the build is "not installed" and its
  reason names the pack and licence.

  Modular Male's hard hat, straw hat and crown were modelled into the worker, farmer and king
  heads. The importer splits them off by material into their own headwear items, still skinned
  to the modular skeleton. Hats modelled for a bald head carry `hides_hair`: while one is worn,
  the rig swaps the surfaces named in the body's `hair_materials` (or the hair-slot item) for an
  invisible material, and restores them when the hat comes off.
- **Rules.** All of these are pure data:
  - `CharacterAppearance` (`f2f.character_appearance` v1): body, item per slot, colour per item
    channel, skin tone and texture.
  - `CharacterWardrobe`: equip (covers both ways), unequip (required slots stay filled),
    sanitise, randomise and team colours.
  - `CharacterUnlocks`: starter, career, event and team kinds; developer mode shows everything.
  - `CharacterPresets`: `user://characters/presets`, `f2f.character_preset` v1.

  Every place that shows a look sanitises it first, so stale or foreign data never breaks a
  scene.
- **Rig.** `CharacterRig` builds a look:
  - the body's skeleton and meshes
  - each worn item's meshes, bound by named skins or held on the head
  - per-surface material copies (flat colours replace the factory colour, textured materials
    are multiplied)
  - skin in replace or multiply mode
  - the shared clips

  Changing an item rebuilds only that item. `CharacterAvatar` wraps the rig for moving bodies:
  it picks idle, walk or run (with direction) from local velocity, plays death on death and
  revives on respawn.
- **Player and bots.** `CosmeticProfile` gains optional `appearance` and
  `owned_character_items` fields in `f2f.cosmetics` v1; older files load without them.
  `DevOptions` (`user://profile/dev_options.json`, `f2f.dev_options` v2) has one switch
  (re-read with `DevOptions.reread()`; tests point `DevOptions.file_path` at a scratch file),
  *bots wear character models*, on by default (v2: a v1 file's "off" is ignored, because the
  models replaced the box bodies at the owner's request). Every bot is set up through
  `BotController.setup`, which calls `CharacterAvatar.bot_look`:
  - one of the player's saved Character Creator presets, chosen by the bot's player ID, so a
    career player keeps the same look in every match
  - a seeded random look when there are no presets

  Team-colour channels are repainted in the team's colour; the preset's other colours stay. The
  box meshes are hidden. A player with no look of their own is shown to others in their newest
  preset (`CharacterAvatar.player_look`). Hitboxes, collision, movement and aim are unchanged, and
  models never affect gameplay.
- **Crouching.** The clip set has no crouch, so `CharacterRetargeter.crouch_drop` lays one over
  any clip:
  - the hips drop by the given amount
  - thighs swing forward and shins back by the same angle, solved from leg length so the feet
    stay where the clip puts them
  - only the spine leans forward; arms and head keep the clip's directions, so the aim stays level

  `CharacterAvatar` drives it from the combatant's crouch amount. A full crouch drops the hips
  0.46 m, which brings the head down onto the crouched head hitbox (1.8 m to 1.2 m tall).
- **Held weapons.** `CharacterAvatar` holds the combatant's current weapon model (a
  `WeaponVisual`, the default knife look for the knife, nothing for utility). The retargeter
  lays three things over the clip:
  - **Upper-body layer.** The gun-holding clip drives the spine, head and arms, relative to the
    hips (`CharacterRig.set_upper_clip`), so a gun stays raised whatever the legs play. Every
    character shares one animation rig per layer clip, created once under the tree's root;
    instancing the library per character on every weapon switch, death and respawn froze the
    game for most of a second when a round started. A knife has no layer; the free arm swings
    with the legs.
  - **Placement.** Inside the retargeter (`before_reach`), the weapon is placed from the posed
    right shoulder and pointed along the aim: a long gun's butt in the shoulder, a pistol out in
    front, a knife low in the fist (the fist is placed and the knife fitted into it, see
    below). For long guns the shoulders turn (`upper_twist`, neck turned
    back) so the support hand reaches the handguard.
  - **Reach.** A two-bone solve brings each hand's grip, the middle of its closed fist, to its
    grip point; the elbow bends toward a hint. The grip is measured from each rig's own hand
    bones, so the Modular Male's oversized hands close around a grip as well as smaller ones do.
    The hand is turned to a grip frame (wrist-to-knuckles and palm directions; handedness gives
    each hand's palm side), and the fingers close from their rest by a curl amount.
    Rigs disagree on where fingers start: the Modular Male's Proximal finger bones are palm bones
    sitting together beside the wrist, so a finger's knuckle is taken as its first joint at least
    35% of the way out to its tip, and only the joints from there outward curl.

  Grips live in `WeaponModels`: grip points per gun, measured from side-on renders of the
  models (the middle of the forend or grip at that point), with a two-handed pistol grip and a
  one-handed knife grip. Each knife has its own grip (`WeaponModels.KNIFE_GRIPS`, measured from
  side-on renders): where the middle of the fist sits on its handle and how the hand is turned.
  The straight knives sit in a hammer grip, the handle slanting across the palm and the blade out
  by the thumb; the karambit has the index finger through its ring and the blade out below the
  little finger; the T-handle dagger is a push dagger, crossbar across the palm and blade out from
  the knuckles. The hand closes a little toward the palm from each grip (`KNIFE_SEAT`), so the
  handle sits in the fingers rather than on their tips. Knives are then placed from the fist (`WeaponModels.knife_in_fist`): first person
  and third person each set one fist pose and every knife sits in it its own way. The support hand's knuckles run along the barrel, so its fingers wrap
  the forend; on a pistol its palm presses the grip's left side and its fingers wrap the firing hand. No support grip is more than about
  29 cm in front of the firing grip (the AK's spacing), because an arm reaches no further in
  first person; long rifles are held further back along the forend. In first person, pistols
  sit further out and nearer the middle than long guns (`WeaponEffects.PISTOL_HOLD`), so both
  hands reach a two-handed grip and look their real size. The weapon is shown on
  `skeleton_updated`, because animation-modifier results are invisible to ordinary `_process`
  code.
- **First-person arms.** `FirstPersonArms` puts the player's own look (their profile look, else
  their newest preset) on a rig carried by the camera. The head, neck and legs are collapsed to
  nothing, and shadows are off. `WeaponEffects` hands it whatever the viewmodel shows, and the
  same reach pulls the hands onto it every frame. Inspections, knife swings, throws, reloads and
  draws all move the hands with the item. During an inspection the hands hold a stand-in
  (`WeaponEffects._hand_root`) that follows the item more gently:
  - The firing hand stays on the item's grip.
  - A gun (an entry with `grip_pivot`) is turned by the hands, never spun in the fingers, so the
    hands turn exactly with it.
  - Otherwise each turn is wrapped and folded back past a wrist's range (pitch and yaw 50 degrees, forearm
    roll 90), so a held pose is followed exactly while a spin or flip turns on in the fingers.
  - During a `toss` span the hand follows only 6 cm, so a tossed knife or frag flies on and is
    caught.
  - A knife's hand turns about the wrist (a fixed offset from the middle of the fist), up to
    90 degrees of forearm twist and 25 or 50 degrees of wrist bend; the fingers turn the knife the
    rest of the way about the choreography's pivot (the karambit's ring, the bayonet's guard). So
    the forearm stays put instead of swinging across the view.

  Without a look there are no arms, only the floating viewmodel as before.
- **Team uniforms.** `MatchSetup` v3 carries `home_colour` / `away_colour`; v2 setups still load
  and use the runtime's colours. `CareerKits` (career layer) fills them from each organisation's
  `colour`. Neutral grey is used for amateur mixes. A clashing away kit changes to a contrasting
  colour. The FPS runtime dresses each team's bots in its colour: box bodies, or the
  team-colour channels of character models.
- **Other players.** See *Players' looks* under Networking: players in a networked match see
  each other's own character looks, animated, crouching and armed.
- **Career unlocks.** Four existing modular outfits are career rewards; their 16 parts carry
  `unlock.career` rules (`{stat, at_least}`):
  - suit: first contract
  - SWAT: 10 career matches
  - spacesuit: 100 career kills
  - king: a title

  `CareerUnlockProgress` (career layer, plain data) counts recorded matches, kills, contracts,
  podiums and titles. `CharacterUnlocks.grant_earned` adds earned items to the player's owned
  list. The career hub runs this on opening, after every match, and announces new items.
  Grants come only from careers in the player's own save folder, never from test careers. Items
  stay owned across careers, like the rest of the cosmetic profile. Bots and developer mode
  ignore unlocks.
- **Not yet:** event rewards and team-only items (the `event` and `team` kinds exist but
  nothing grants them); networked team play, so remote players are not yet dressed in a team
  colour; dedicated crouch-walk clips.

### Input

`InputActions.DEFINITIONS` lists every action with its label, Settings-screen group, context
and default bindings. `register_defaults()` adds missing actions at boot, then
`InputBindings.load_file()` applies the player's saved bindings from
`user://input_bindings.json` (`f2f.input_bindings` v1). Everything else reads input by action
name, so rebinding needs no changes in gameplay code. Movement defaults use **physical**
keycodes so WASD works on non-QWERTY layouts.

- **Bindings.** A binding is `key:<physical keycode>` or `mouse:<button>`. An action holds up to
  four. Assigning an input removes it from other actions of the same context (`game` or
  `editor`; the two are never active together, so E can be Interact and editor Up). The pause
  key is locked to Esc and Esc cannot be bound elsewhere.
- **Settings screen.** `scenes/settings/settings_screen` is a top-level scene from the main menu
  and an overlay in the FPS pause menu, with tabs for mouse, view and crosshair, controls, sound and
  graphics. Changes apply and save at once.
- **Play settings.** `PlaySettings` keeps the player's sensitivity, inverted look, field of view, crosshair and
  window mode (`user://profile/play_settings.json`, `f2f.play_settings` v1). The view turns by mouse
  counts (`InputEventMouseMotion.screen_relative`), so window size and stretch make no difference; a sensitivity of 1 is
  0.022° a count. `Crosshair` draws itself from the settings, in a match and in the preview.
- **Graphics options.** `VideoSettings` owns the options, their defaults and `user://fps_video.cfg`; `GraphicsOptions` is the
  list that changes them, on the Settings screen and in the pause menu; `fps_graphics.gd` applies them to a match.
- **Not remappable yet.** The Creation Studio's editing shortcuts (Ctrl+Z, G/T/X, Tab and so on)
  are fixed keys handled in `creation_studio.gd`; only its camera actions are remappable.
- **Noclip.** `FirstPersonController.set_noclip` disables the body's collision and flies along
  the view (jump up, crouch down, walk key faster). The runtime sets `noclip_allowed` only in
  free roam (sandbox and editor playtest); matches never allow it.

## 3. Planned modules

| Module | Responsibility | Notes |
|---|---|---|
| Career world repository **(M9–11)** | Typed access to players, orgs, contracts, fixtures and recorded performance | SQLite via `godot-sqlite` behind `CareerRepository`. |
| World progression & calendar **(partial, M10)** | Career fixture list and day advancement on a saved local result | World simulation and shared calendar coordination are planned. |
| Identity & traits **(planned)** | Stable IDs, trait library, trait-conflict rules | Traits are data (resources/JSON) with effect hooks consumed by decision systems. |
| Competitions **(partial, M13)** | Persistent round-robin seasons, standings and series results | Brackets, the Universal Ladder and authored series rules are planned. |
| Match simulation **(planned)** | Resolve AI-only fixtures without 3D | Must emit the **same event schema** as the FPS runtime. |
| Match orchestration **(local fixtures, M10)** | `MatchSetup` → FPS runtime → `MatchResult`, idempotent submission by fixture ID | |
| FPS runtime **(partial: movement, weapons, health, match rules, bots)** | Rounds, economy, weapons, utility, bombsite | `src/combat/`, `src/rules/` + `scenes/fps_sandbox/`. Server-authoritative on match host later. |
| Training **(drills and scrims)** | Played drills with measured results | `src/training/` (pure) + `TrainingDirector` in the FPS runtime; `CareerTraining` records results. |
| Bot AI **(individual, M6)** / Tactical AI / IGL **(planned)** | Individual combat + team plans + calls | `src/ai/` + `BotSquad`; one team-tactics layer shared by AI and human IGLs in M7. |
| Statistics **(M11)** | Versioned events, derived per-player counts and calculated ratings | Perceived/scouted values and reputation remain separate. |
| Map editor **(M3, M16)** | Modular pieces, group editing, prefabs, snapping, materials, lighting, navigation validation, playtest | `src/maps/` + Creation Studio; see the M16 section. Sharing is M17. |
| Tactical Play Creator **(M8)** | Five starts, ordered routes, editing, persistence and preview | Tactic documents are bound to saved map revisions. Roles, utility, triggers and playbooks are later work. |
| Content loader **(planned)** | Official vs custom content, IDs, versions, dependencies | Saves record content manifest. |
| Co-op career **(friends as players and managers, M15)** | Career host authority, exact copies, decisions, led matches, shared calendar | See Networking above. Friends share the career host's matches (`SharedMatch`). |
| Match netcode **(proof)** | Listen server on a player's PC, player state sync | `MatchSession`; position + facing only. |
| Persistence & backup **(career: M9)** | Staged file replacement, rotating backups, migrations | Career: SQLite transactions, verified snapshots, migrations and recovery. Maps and templates retain the previous file during publication. |

## 4. Data and identity rules

- Every persistent entity has a stable string ID, never a node path or array index.
  Proposed format: `<kind>_<ulid>` (e.g. `ply_01J…`, `org_01J…`, `fix_01J…`).
- Every file format carries `format` and `format_version` fields.
- Four stat layers stay separate: recorded events/stats, calculated ratings, perceived/scouted
  opinions, reputation/standing.
- Human career attributes are **perceived** values only; they never feed into FPS mechanics.

## 5. Decisions log

| Date | Decision | Why |
|---|---|---|
| 2026-11-15 | Build UI in code from minimal `.tscn` roots | Diff-friendly, consistent theming, data-driven pages |
| 2026-11-15 | Theme generated in code (`F2FTheme`) rather than a `.tres` | Single source of truth for palette; easy to review |
| 2026-11-15 | Input actions registered at runtime with physical keycodes | Readable, layout-independent, rebinding-friendly |
| 2026-11-15 | Sandbox level built from `BlockBuilder` boxes | Same primitive vocabulary the map editor will use |
| 2026-11-15 | Defer SQLite until the career database milestone | Avoid a GDExtension dependency before it pays for itself (superseded below: SQLite from M9) |
| 2026-11-15 | Career sync = raw ENet peer + versioned dictionary messages, no RPC | Transactional, testable, version-checkable; cannot become entangled with scene-tree RPCs |
| 2026-11-15 | Match netcode = SceneMultiplayer on its own tree branch | Native RPCs for real-time play; branch isolation lets host and client (and tests) coexist in one process |
| 2026-11-15 | Career host connects to itself as a client | One code path for every human, fewer host-only bugs |
| 2026-11-15 | Dedupe by submission ID or identical scoreline; differing score = CONFLICT | Safe resends/recovery; several participants may report the same fixture |
| 2026-11-15 | Clients own their position in the M2 proof | Smallest proof of the two-network split; authority model revisited in M4/M5 |
| 2026-11-15 | One `MapBuilder` for editor and runtime | What you edit is exactly what you play; no export step |
| 2026-11-15 | The sandbox arena is a map document (template) | Proves official content can be authored with the shipped editor |
| 2026-11-15 | Bottom-centre origin, 90° rotations, axis-aligned pieces | Simple snapping, exact AABB picking and stacking; free rotation later |
| 2026-11-15 | UndoRedo targets a weak-referencing `_Applier` | `UndoRedo` holds strong refs to RefCounted targets; targeting the controller leaked a cycle |
| 2026-11-15 | Merge `F2FTheme` into the default theme | CanvasLayer UIs (HUD, studio) otherwise render with Godot's default styling |
| 2026-11-15 | Stairs = visual steps + hidden slope collider | `CharacterBody3D` has no step-up; a slope is smooth and predictable |
| 2026-11-15 | Weapons as data (`WeaponCatalog`) + pure `WeaponState` | Balancing without code changes; unit-testable; bots and a future server reuse it |
| 2026-11-15 | Fixed recoil patterns, bullets follow full offset, camera shows a fraction | Learnable, skill-based spray control; matches the vision of mechanics belonging to the player |
| 2026-11-15 | Separate hitbox physics layer, shots ignore movement bodies | Precise zone damage; capsules stay simple for movement |
| 2026-11-15 | `WeaponController` is input-agnostic | One shooting path for humans and bots |
| 2026-11-15 | Competitive rules as a pure `MatchState` driven by reported events | Testable without scenes; reusable by the match host, bots and simulation |
| 2026-11-15 | `MatchSetup` MR value overrides the rule preset | The fixture contract decides the format; rules supply timings/economy |
| 2026-11-15 | Practice match runs inside the existing FPS runtime via `MatchDirector` | One runtime for sandbox, playtest and matches; no duplicate player/HUD code |
| 2026-11-15 | Passive combatants until M6, labelled on screen | Exercises the full rules loop honestly without pretending AI exists |
| 2026-11-15 | Runtime navmesh baking with native `NavigationServer3D` (no plugin) | Every editor map is bot-ready with no authoring step; no dependency |
| 2026-11-15 | One `HumanoidRig` hitbox layout for player, dummies and bots | Identical damage rules for everyone; bots can hit the player |
| 2026-11-15 | Bot aim = pure `AimModel` + `BotSkill` data | Testable; difficulty through human-like limits, never perfect aim |
| 2026-11-15 | Navmesh max climb = one cell | Bodies have no step-up; routing over ledges stranded bots |
| 2026-11-15 | Objective play in a thin `BotSquad`, replaced in M7 | Bot matches are playable now without pre-empting the team-tactics design |
| 2026-11-15 | Practice defaults to bots; passive targets stay as an option | Rules tests remain deterministic; players get real opponents |
| 2026-11-15 | One SQLite file per career, WAL, schema version in `user_version` | Simple copy/backup unit; crash-safe; migrations need no extra bookkeeping table |
| 2026-11-15 | Only `CareerDatabase` touches SQLite; everything else uses `CareerRepository` | The add-on stays replaceable and SQL stays reviewable in one place |
| 2026-11-15 | Trait/ability/role catalogues in code, saves store IDs | Content can grow or be rebalanced without migrating every save |
| 2026-11-15 | Lineups with AI abilities travel in `MatchSetup` (v2) | The runtime gets what bots need without ever reading the career database |
| 2026-11-15 | Sniper role instead of a weapon-specific role name | Keeps role names original; the vision's "AWPer" maps to `sniper` |
| 2026-11-15 | Save list opens databases normally, not read-only | godot-sqlite's read-only mode ignores data still in the WAL file |
| 2026-11-15 | `validate.ps1` fails on any `SCRIPT ERROR` in the test log | A runtime error aborts a test function without failing a check |
| 2026-11-16 | Sandbox bots play free-for-all and roam by scored interest points and heard gunfire instead of homing on the human | They no longer know where the player is through walls. Gunplay testing gets varied, fair fights. The planner is pure and testable, and reusable when M7 adds team intent |
| 2026-12-23 | Time passes by the minute, not by the day; the save stores only the date and the clock, not which events ran (owner) | Something can come in during the day and be answered the same day, and a day has room for several matches. Each event has its minute, so the clock is enough to resume |
| 2026-11-17 | Simulated (dev) matches count for ELO and reputation (owner) | Quick testing should exercise the same career progression as played matches; without telemetry they still record no statistics or opinion changes |
| 2026-11-17 | The transfer market is open all year; windows only raise the odds (owner) | Struggling teams can react mid-season, which makes the world feel alive, while windows keep most movement predictable |
| 2026-11-17 | Trials and league series maps are ordinary career fixtures linked by side tables (`career_offer.fixture_id`, `league_series_map`) | One fixture pipeline (validation, telemetry, statistics, calendar conflicts) serves every playable match. The FPS runtime still only sees a `MatchSetup` |
| 2026-11-17 | Cup series reuse `league_fixture`; tiers move only by swaps; each save varies its start | One series pipeline for leagues and cups (simulation, playable series, prizes). Swaps keep every tier the same size, so finances and competitions stay balanced while the world changes. Starting variation stays within authored ranges |
| 2026-11-17 | Simulated series are played round by round by a pure engine on the career layer; simulated player lines are stored apart from recorded statistics | Results come from people and moments (form, morale, traits, economy, clutches), not one strength roll, so the world feels alive and less predetermined. Recorded stats stay a record of played matches only. A simulated year takes a few seconds |
| 2026-11-17 | The Career Hub navigates by routes with a history; pages link to each other | Manager games are browsed by clicking through teams, squads, players and matches. Routes keep pages independent (each builds from its args), Back works everywhere, and new pages only add a registry entry |
| 2026-11-18 | Training is played in the FPS (drills and scrims); results are measured evidence for the human's perceived attributes | The human has no hidden stats to raise, so "train aim today" was fiction. Real drills train the person at the keyboard; the career only records what they measured, and the runtime still never writes the career |
| 2026-11-18 | AI professionals are people (personality, mood, relationships) whose feelings change world decisions and match chemistry | A living world needs individuals, not ratings: who renews, who leaves, who refuses a move and how well a five plays together now depend on the people involved. Moods are explained by named reasons so the hub can say why |
| 2026-11-18 | The bootcamp is a programme of real sessions, not a purchase that raises attributes | Consistent with real training: money buys structure (a week's plan, reviewed evidence), but only sessions you play move the world's view of you |
| 2026-11-18 | No fixed rates in training (owner) | Changes to the world's view, confidence and relationships are derived from what happened in the session and from the people involved, so the same action can help, do nothing or backfire. Constants are weights and limits, never the outcome |
| 2026-11-16 | The living world runs day by day inside the calendar's transaction; AI decisions use perceived values; Continue stops on headlines | One writer keeps days atomic and replayable in tests. Judging by opinion keeps the hidden-truth layer hidden. News importance gives one simple stop rule that offers and invites can join later |
| 2026-11-15 | One calendar writer (`CareerCalendar`); unplayed series are simulated from true lineup ability as the day passes | Results can never be skipped or double-counted, and off-screen outcomes follow real squad strength rather than reputation |
| 2026-11-15 | One movement model (`PlayerMovement`) for humans and bots via `CombatantMovementBody`; values fitted to recorded reference runs and tagged measured/estimate | Bots can never move better or worse than a person; competitive feel comes from data, and estimates stay visible for later tuning |
| 2026-11-15 | Run speed comes from the held weapon's `mobility`; weapon spread sees speed rescaled so a full run is always the reference speed | Retuning movement never silently changes weapon balance |
| 2026-11-15 | Navigation validation lives in `src/ai` (`MapAnalysis`), structural validation stays in `src/maps` | The checks must bake with the exact bot settings; `src/maps` stays free of AI and navigation code |
| 2026-11-15 | Reachability findings are warnings, not errors | A half-built map must stay playtestable; official maps are held to "no warnings" by their test |
| 2026-11-15 | "Playable floor" = navmesh resting on a `walkable` catalogue type | Roofs, crate tops and wall tops always form islands; only floors matter |
| 2026-11-15 | Jump/crouch routes found by a second bake for a crouched, climbing agent | One mechanism covers both cases without modelling jumps |
| 2026-11-15 | Areas, anchors and hints are pieces; piece ID = stable ID | One ID scheme, one undo path, one file; no parallel registry to keep in sync |
| 2026-11-15 | Tactics bind to a map content version and warn, instead of refusing any changed map | Any edit used to orphan every tactic without saying what broke |
| 2026-11-15 | Content fingerprint excludes names, materials, lights, layers, groups and prefabs | Cosmetic work must not flag tactics |
| 2026-11-15 | Compound pieces are lists of boxes and cylinders with identical colliders | Collision matches visuals by construction; no imported meshes |
| 2026-11-15 | Stairs collide as a solid wedge, not a thin slope sheet | Nothing can pass under a stair run |
| 2026-11-15 | Palette textures generated in code | Original content, no asset pipeline, reviewable in a diff |
| 2026-11-15 | Official maps are saved map files in `res://data/maps/official`; saving one makes a copy | Official content uses the community path and cannot be shadowed by a player file |
| 2026-11-15 | Kilnmarket authored by a session script that drives the Creation Studio scene (`tools/author_kilnmarket.gd`) | A headless agent cannot click; this uses only editor operations and leaves a rebuildable record. To be replaced by hand edits in the editor as the map is iterated |
| 2026-11-19 | Bot slope limit derived from the navmesh settings, not the agent's max slope | The 46° agent slope never applies to stairs: a 0.1 m climb over a 0.2 m cell splits any slope above about 26°, so validation warns at 24° |
| 2026-11-19 | Official maps share `tools/map_author_base.gd` | Each map script holds only its own layout; validate, save and publish behave the same for every map |
| 2026-12-24 | Maps in play change for what teams did (bans), not on a fixed list | A pool that turns over keeps team preparation alive; bans already record what teams dislike |
| 2026-12-24 | Shape operations live in `ShapeTools`, shared by the Studio and the authoring sessions | Jadewell's rock was cut by its script, which no button could do; `map_shapes_suite` now audits official maps for pieces the Studio cannot make |
| 2026-12-24 | The simulation graph is baked against a copy of the map with only its callouts and sites | Every step of every walk asked all 4,000 pieces of a big map which place it was in: saving took two minutes |
| 2026-12-24 | Undergrowth has no colliders | Ferns and vines at every wall would snag movement and stop bullets nobody saw |
| 2026-11-22 | Skies are painted panoramas generated offline by a script, drawn by a small sky shader | Original, reviewable content with no asset pipeline; one image per map instead of a procedural sky that cannot show a skyline. The script needs numpy and Pillow on a developer machine only |
| 2026-11-15 | User bindings stored as strings per action and applied to `InputMap`; conflicts scoped by context | Gameplay code keeps using action names; game and editor can reuse keys |
| 2026-11-15 | Esc is locked to the pause menu | A player can never bind themselves out of the menus |
| 2026-11-16 | Third-party weapon models (CC BY 4.0) and real weapon names, at the owner's direction | Supersedes "all content original" for weapons only; attribution in CREDITS.md. Two models have no recorded licence (open item) |
| 2026-11-16 | Magnets are decals on fixed slots, not texture edits | Independent of Coats, work on any future Coat, cheap to add and remove |
| 2026-11-16 | A Coat swaps albedo only and must match the kit's layout size | Kits export exactly what the game loads; factory normal/roughness maps stay |
| 2026-11-16 | Cosmetics saved in a player profile file, not the career database | A look follows the player across careers and modes; no schema change |
| 2026-11-20 | Knife and utility are `WeaponDefinition`s served by `WeaponCatalog.get_definition`; one `UtilityField` per level owns grenades, smoke and fire | One loadout, kill-feed and statistics path for every weapon; one place bots and the HUD ask about smoke and fire |
| 2026-11-20 | Grenade flight in fixed 1/64 s steps with ray-cast bounces (no `RigidBody3D`) | Same throw, same landing spot at any frame rate: lineups, trajectory preview and AI throws depend on it |
| 2026-11-21 | The career match simulation reads the FPS game's static data (`ShopCatalog`, `MatchRules`, `WeaponCatalog`, `EquipmentCatalog`, `DamageModel`) | One source of truth: simulated matches use the same prices, rewards, weapons, grenades and armour rules as played ones, and change with them. Read-only static data, no nodes; the FPS runtime still never reads the career world |
| 2026-11-21 | The career match engine plays on a baked graph of each map (`SimMap`, `data/maps/sim`), made from the navmesh by `SimGraphBuilder` | The career layer stays free of nodes and the navmesh; the same graph serves the world simulation and, later, the team AI's plans. Neighbours are places stepped between directly; walked routes are stored so holes in callout coverage cannot bend a route |
| 2026-11-22 | The Creation Studio bakes a map's simulation graph on save and with a button, through the same `SimGraphBuilder.bake_to` as `tools/bake_sim_maps.gd` | Official content must be creatable with the shipped editors; a map without its graph could not be played by the career engine. One code path keeps the Studio's and the tool's graphs identical |
| 2026-11-22 | Match bots read the map's places from its simulation graph (`SimMap`) through a pure per-team `TeamKnowledge` | The graph is map data already baked for every official and editor map; the FPS runtime still never touches the career database, and bots share only what a teammate saw |
| 2026-11-22 | Bots hear through `BotSquad` noises raised from movement and weapon signals, not from the audio players | Hearing must work headless, muted and at any volume, and the same signals drive both, so what bots hear always matches what the player could hear |
| 2026-12-21 | Match image defaults to MSAA 4× without screen-space smoothing, −0.4 mipmap bias and one-pixel ink on the nearer face only; the window returns to its earlier mode on leaving the match (settings version 3; the fullscreen default it first had was dropped the same day, version 4: a match must not take over the screen). Replaces the 2026-12-20 defaults | Owner: still blurry. A 1600×900 window is scaled on most screens, and SMAA and thick ink at every depth step still softened distant detail |
| 2026-12-20 | Match image defaults to MSAA 4× + SMAA, no texture mipmap bias, 16× anisotropic filtering, no glow bloom and no aerial perspective; FXAA and TAA stay as "soft" options and older saved settings are reset once (settings version 2) | Owner: everything looked blurred and hard to see. FXAA, a positive mipmap bias, full-frame bloom and aerial perspective each softened the whole image; side-by-side captures showed SMAA keeps the ink outlines smooth without smearing texture detail |
| 2026-11-22 | Sound effects are synthesised by a project tool from code recipes, committed as WAVs and replaceable per slot by supplied files | Owner: original effects, replaceable later. No paid or third-party audio; deterministic, so regenerating changes nothing unless a recipe does; a missing file falls back to rendering the recipe |
| 2026-11-22 | Match bots buy through the sim's own `SimEconomy`, carried out by `MatchState.buy` / `buy_for` | One economy brain for simulated and played matches; the match shop still enforces prices, sides and carry limits. A drop is a purchase for a teammate (no weapon dropping in the FPS yet) |
| 2026-11-22 | Mid-round calls go through one `BotSquad.issue_call` for the AI leader and a human IGL | Owner's design: AI teammates respond to a human IGL. One entry point means a human's call and the AI's own are carried out identically and tested once |
| 2026-11-22 | Match bots are led by the career sim's own `RoundPlanner` (`BotTactics`) | One tactical brain for simulated and played matches: a team calls the same rounds whichever way its match is resolved, and tuning one tunes both. Only pure sim classes cross over; the FPS runtime still never reads the career database |
| 2026-11-22 | Bot line-ups are solved at runtime against the map's geometry, not authored | Every editor map gets bot utility with no extra authoring, and a line-up is proven by the same flight code as a real throw; authored line-ups (Tactical Play Creator) can be added on top later |
| 2026-11-21 | Knife models are cosmetic looks of the one knife, stored in `WeaponModels` and chosen in `CosmeticProfile` | Every player's knife plays the same; the look reuses the gun customisation path (Coats, kits, Armoury, inspection) without new gameplay IDs |
| 2026-11-21 | Knife Coat zones generated by a Python tool (numpy, Pillow) from the pack's geometry and metallic map | No Blender here; the rules are small, re-runnable and reviewed through the generated kit previews. Developer-only dependency, never shipped |
| 2026-11-21 | Character packs retargeted at runtime by a custom `SkeletonModifier3D` onto humanoid-profile bone names; items stay on their own pack's skeleton | The packs share neither skeleton, rest pose nor proportions, and `RetargetModifier3D` mangled limbs across them. One clip set drives every body; clothing is never stretched onto a body it was not made for (only checked head items are adapted) |
| 2026-11-21 | The ithappy character pack stays local (git-ignored); the catalog lists it as "not installed" when absent | Its licence allows use in a game but grants no redistribution of the source files; the Quaternius packs are CC0 and are committed |
| 2026-11-21 | Character models are a developer preview (creator + optional bot models) before replacing any box body | The owner asked not to replace existing characters until the new models are tested in play |
| 2026-11-21 | Crouch laid over any clip in the retargeter (two-angle leg solve, spine-only lean) | The packs have no crouch clips; solving from leg length keeps feet planted on every rig, and the crouched head lands on the crouched head hitbox so what players see is what they can hit |
| 2026-11-21 | Team colours travel in `MatchSetup` v3, filled by the career from organisation colours | The FPS runtime still never reads the career database; uniforms follow the world's teams and a clash rule keeps sides readable |
| 2026-11-21 | Match protocol v2 exchanges character looks once, reliably, via the host; receivers sanitise | Looks are small and rarely change, so they stay out of the 20 Hz snapshots; sanitising makes a remote look safe and wearable whatever packs the receiver has |
| 2026-11-21 | Career unlock rules live in the character catalog and are granted from career progress into the player's profile, only from real saves | Items are earned by what the player did (no fixed timers); rules are data the owner can change; tests can never leak unlocks into a real profile |
| 2026-11-21 | Character models replace bots' box bodies by default; bots wear the player's saved creator presets | The owner tested the models and wants them in play; presets let the owner author the cast in the shipped creator, and team channels keep the sides readable |
| 2026-11-21 | Held weapons use an upper-body clip layer plus two-bone hand reach to per-gun grip points, in the retargeter; first-person arms reuse it on the viewmodel | The packs have no armed run clips; placing the gun from the shoulder and reaching the hands to measured grips fits every body and every gun, and one mechanism makes the first-person hands follow every inspection with no per-inspection animation |
| 2026-11-21 | Hats built into modular heads are split off by material at import; hats over hair hide the hair surfaces instead of reshaping meshes | Gives real extra hats from the pack without inventing items; the pack's hats were modelled for bald heads, so hiding the hair is the only clean fit without editing meshes |
| 2026-11-16 | The ten modelled weapons replace the development roster | Sandbox, match shop and bots use the modelled roster; names of retired weapon IDs stay readable in career history |
| 2026-11-15 | **Career database = SQLite from day one** (owner's decision; supersedes "defer SQLite") via `godot-sqlite` v4.9 (MIT, built for Godot 4.7.1, Windows supported) | The career world is a third of the game: thousands of players, years of history and match events need indexed queries, partial loading and crash-safe transactions. Building on JSON first would mean a rewrite. SQLite itself is public domain; both licences allow a closed commercial release (MIT notice to be shipped in credits). Access stays behind a typed repository so the add-on is isolated |
| 2026-12-21 | Official maps are held to measured limits on lane width, open ground and sightlines (`MapSpace`) | The owner found the maps too wide and open next to Counter-Strike's. The limits come from general knowledge of competitive map proportions, not from measuring another game's files |
| 2026-12-21 | Weapon and character textures are compressed for the graphics card (BC7) and weapon models stay in memory for the session | Uncompressed they took four times the video memory, which weaker cards lack; keeping them is what makes a weapon switch free |
| 2026-12-22 | Map surfaces are kept on disk after painting (`SurfaceCache`), not shipped as image files | Painting them was most of a match's loading time; keeping the generator as the only source means no baked files to fall out of date |
| 2026-12-22 | `validate.ps1` runs each suite in its own process with its own `user://`, several at a time | Half the time, and a test can no longer pass because of what the owner has saved on this computer |
| 2026-12-23 | Friends in a co-op career read an exact copy of the host's save, sent as changed file pages | Every page and query works unchanged and cannot drift; sending rows or events would need a second description of ~60 tables. The cost is that friends hold the full save |
| 2026-12-23 | In a shared match the host decides health and rules, each player their own movement and hits | Private co-op needs no anti-cheat (GAME_VISION), and shots feel local at any ping. A fully authoritative server with prediction and rewinding would cost far more for no gain here |
| 2026-12-23 | A match led by a friend is replayed by the host from its seed and steps | The host never has to believe a result, and the friend gets no network delay between rounds |
| 2026-12-24 | A human's simulated matches go by a measured level (`OwnSkill`) instead of the world's opinion | Owner: practice should count when a match is only simulated. Keeping it apart from the perceived values means a hidden gem still has to be noticed, and FPS mechanics stay untouched |

### Surface relief (2026-11-20)

Every solid piece may carry `props.relief` (0–3, default 1). `MapMaterials.material(id, relief)`
returns a cached variant of the palette material that shares its albedo, normal and occlusion
textures and only changes `normal_scale` and `ao_light_affect`, so relief costs no texture
generation. Height (parallax) mapping is deliberately not used: Godot does not support it with
the world-space triplanar mapping every map surface relies on.

### Ground and atmosphere (2026-11-20)

- **Uneven ground** (`ground_mounds`, `GroundMounds`) is a `surface`-kind piece: a height grid
  (0.5 m cells, at most 96 per side) from seeded simplex noise, eased to the edges, drawn as one
  sheet that is also its trimesh collider. Edges and hollows sit 2 cm below the base
  (`EDGE_SINK`) so the floor hides the join. Slopes are measured per drawn triangle and the whole
  patch is scaled down if any exceeds 21°, under the navmesh's walkable limit, so bots never
  find an unwalkable mound. The navmesh bakes it like any static collider.
- **Atmosphere** is code, not scene settings: `MapLighting.apply_atmosphere` configures the
  `Environment` and sun in the FPS scene and the Creation Studio. Global illumination uses SDFGI
  (real time, no baking), because maps are user-made in the shipped editor and LightmapGI can only
  bake in the Godot editor. SDFGI and soft shadows cost GPU time; a graphics quality setting that
  can lower or disable them is still to be added.
