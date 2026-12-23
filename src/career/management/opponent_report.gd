class_name OpponentReport
extends RefCounted
## What a manager can know about the next opponent. Maps and ratings are on record for everyone;
## how the team likes to play is only known when the squad has studied it lately
## ([constant TeamSessions.REVIEW]).

## How far back the records are read.
const DAYS: int = 120
const BEST_PLAYERS: int = 3
## Fewer maps than this say nothing about a player.
const LEAST_MAPS: int = 3


## {maps: [{map_id, won, played}], players: [{id, nickname, role, rating, maps}], studied: 0..1,
## style: Dictionary (empty when unknown)}
static func read(repo: CareerRepository, club: String, rival: String, day: int) -> Dictionary:
	var studied := clampf(repo.team.study_of(club, rival, day - TeamWeeks.STUDY_DAYS) / CareerSeriesEngine.FULL_STUDY, 0.0, 1.0)
	return {"maps": repo.manager.map_record(rival, day - DAYS), "studied": studied,
		"players": repo.manager.best_players(rival, day - DAYS, LEAST_MAPS, BEST_PLAYERS),
		"style": TeamStyle.parse(repo.management.approach(rival)) if studied > 0.0 else {}}
