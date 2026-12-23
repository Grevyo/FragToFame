class_name TeamTravel
extends RefCounted
## Journeys to events played at a venue. Teams arrive two days ahead; the further they come, the more
## it takes out of them and out of the club's budget. Playing near home is an advantage because
## nobody had to cross an ocean first.

const ARRIVE_DAYS: int = 2
## Tiredness per 1,000 km, up to [constant MOST_LOAD]; even a short trip costs [constant LEAST_LOAD].
const LOAD_PER_1000_KM: float = 1.3
const LEAST_LOAD: float = 1.0
const MOST_LOAD: float = 16.0
## Cost per person: hotel and food for the event, and per km.
const STAY_COST: float = 450.0
const KM_COST: float = 0.1
const STAFF_ALONG: int = 2
const EARTH_KM: float = 6371.0


## Kilometres between two nations' main cities (0 within one).
static func distance(from_nation: String, to_nation: String) -> float:
	if from_nation == to_nation or not PlacePools.POSITIONS.has(from_nation) or not PlacePools.POSITIONS.has(to_nation):
		return 0.0
	var a := PlacePools.POSITIONS[from_nation]
	var b := PlacePools.POSITIONS[to_nation]
	var lat_a := deg_to_rad(a.x)
	var lat_b := deg_to_rad(b.x)
	var half := pow(sin((lat_b - lat_a) / 2.0), 2.0) + cos(lat_a) * cos(lat_b) * pow(sin(deg_to_rad(b.y - a.y) / 2.0), 2.0)
	return 2.0 * EARTH_KM * asin(sqrt(clampf(half, 0.0, 1.0)))


static func load_points(km: float) -> float:
	return clampf(km / 1000.0 * LOAD_PER_1000_KM, LEAST_LOAD, MOST_LOAD)


static func cost(km: float, people: int) -> int:
	return roundi((STAY_COST + km * KM_COST) * people / 10.0) * 10


## Everyone who sets off on [param day]: {org_id: tiredness points}. Charges the clubs.
static func set_off(repo: CareerRepository, squads: Dictionary[String, Array], day: int, tiring: Dictionary[String, float]) -> bool:
	for trip: Dictionary in repo.circuit.arrivals(day + ARRIVE_DAYS):
		var org_id := str(trip["organisation_id"])
		var km := distance(str(trip["home_nation"]), str(trip["venue_nation"]))
		tiring[org_id] = load_points(km)
		var people := (squads.get(org_id, []) as Array).size() + STAFF_ALONG
		if not repo.add_organisation_money(org_id, -cost(km, people), day, "expense", "Travel to %s · %s" % [trip["city_name"], trip["competition_name"]]):
			return false
	return true
