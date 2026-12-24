# Designing the places of the world

The town works without any design: places, rooms, doors, what can be done where, who is there, and the travel map come from
`src/career/town_map.gd`. Rooms nobody has designed yet are simple boxes with signs. A designed scene replaces one room at a
time, without a line of code.

## Replace a room

1. Write a scene to start from (it never overwrites one):
   `godot --headless --path . --script res://tools/make_room_template.gd -- --room=gym`
2. Open `scenes/world/places/<room id>.tscn` in the editor, throw out the boxes and signs, and build the room.
3. Keep the markers and put them where they belong. The game uses the scene from the next start on; delete it and the
   simple room is back.

## What a scene needs

The root is a `Node3D`. One unit is a metre, the floor is at y = 0, people are 1.75 m tall. `Marker3D`s, anywhere in the tree,
tell the game where things are. **A marker stands on the floor where somebody would stand, and its -Z is the way they look.**

| Marker | Meaning |
|---|---|
| `Spot_<id>` | Where one stands to use a door or a thing, looking at it. Within 1.15 m the prompt appears. |
| `Stand1`, `Stand2`, … | Where people can be. Fewer than needed: some are not shown. |
| `Start` | Where one appears who came through no door (optional). |

- Walls, floors and furniture need collision on layer 1 (`StaticBody3D`), and 0.5 m of free space around every marker.
- A `MeshInstance3D` named `Screen` is the computer's picture in `home`: its +Z faces the player.
- A `WorldEnvironment` in the scene replaces the light of the air and the sky in that room.
- A script on the root may have `func show_facts(facts: Dictionary) -> void`. It gets `club`, `colour`, `minute`, `manager`,
  `people`, `match` (the human's match today: `title`, `competition`, `minute`, `due`; empty without one); at the arena also `board`
  (today's matches as lines of text); at home also `cups`, `medals`, `comfort` (0–2), `date`; in the club house `cups`, `plan`, `practice`, `level`.
- What a marker says and opens is not set in the scene; it comes from `TownMap.THINGS`.

`tests/suites/town_suite.gd` checks every scene in that folder: all markers there, room to stand at each of them.

## Rooms

| Place | Room id | Doors (`Spot_…`) | Things (`Spot_…`) | People |
|---|---|---|---|---|
| Home | `home` (Your room) | `home_living` | `computer`, `bed`, `wardrobe`, `shelf`, `calendar` | 0 |
| Home | `home_living` (Living room) | `exit`, `home` | `tv`, `friends` | 0 |
| Club house | `club` (Practice room) | `exit`, `club_lounge`, `club_office` | `practice`, `tactics`, `plan`, `cups` | 10 |
| Club house | `club_lounge` (Lounge) | `club` | `mates`, `feed` | 5 |
| Club house | `club_office` (Office) | `club` | `office`, `contracts`, `staff` | 1 |
| Gaming centre | `gaming` (Gaming centre) | `exit`, `gaming_booths` | `matchmaking`, `amateurs`, `match` | 6 |
| Gaming centre | `gaming_booths` (Training booths) | `gaming` | `training`, `statistics` | 2 |
| Gym | `gym` (Gym) | `exit`, `gym_changing` | `workout`, `fitness` | 6 |
| Gym | `gym_changing` (Changing room) | `gym` | `wardrobe` | 0 |
| Shopping centre | `mall` (Shopping centre) | `exit`, `mall_clothes`, `mall_gear` | `kiosk`, `sponsors` | 6 |
| Shopping centre | `mall_clothes` (Clothes shop) | `mall` | `clothes`, `wardrobe` | 1 |
| Shopping centre | `mall_gear` (Gear shop) | `mall` | `armoury`, `crates`, `locker` | 1 |
| Arena | `arena` (Arena) | `exit`, `arena_hall`, `arena_team` | `competitions`, `rankings`, `nations` | 6 |
| Arena | `arena_hall` (Hall of fame) | `arena` | `fame`, `shelf` | 2 |
| Arena | `arena_team` (Team room) | `arena`, `arena_stage` | `lineup` | 10 |
| Arena | `arena_stage` (Stage) | `arena_team` | `match` | 0 |
| High street | `street` (High street) | `exit`, `home_living`, `mall_clothes`, `gaming`, `club`, `arena` | `kiosk` | 4 |

`exit` is the way out to the travel map. A manager does not get into the shopping centre and does not see things that are only a
player's; leave their markers in all the same. `match` can only be used on the day of a match played there. `home`, `club` and `street` have built rooms of their own instead of the
simple one (`HomeRoom`, `ClubHouse`, `TownStreet`) and can be replaced in the same way.

## A new place, room or thing

Add it to `PLACES`, `ROOMS` or `THINGS` in `src/career/town_map.gd`. Doors have to lead both ways, a place needs one room with
`exit`, and a thing opens a page of the career's interface, which must be possible without walking too.
