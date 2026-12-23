class_name MatchContractSuite
extends TestSuite
## Pure-logic tests: ids and the MatchResult contract.


func suite_name() -> String:
	return "Match contracts"


func run() -> void:
	_test_ids()
	_test_match_result_contract()


func _test_ids() -> void:
	section("IDs")
	var a := Ids.generate("sub")
	var b := Ids.generate("sub")
	check(Ids.has_prefix(a, "sub"), "generated id carries its prefix")
	check(a != b, "generated ids are unique")


func _test_match_result_contract() -> void:
	section("MatchResult")
	var r := MatchResult.create("fix_x", 11, 7, MatchResult.SOURCE_STUB)
	check(r.validate().is_empty(), "valid result passes validation")
	check(r.winner_side() == "home", "winner side computed")
	var round_trip := MatchResult.from_dict(r.to_dict())
	check(round_trip != null and round_trip.same_outcome_as(r) and round_trip.submission_id == r.submission_id,
		"to_dict/from_dict round-trips")
	var bad_version := r.to_dict()
	bad_version["format_version"] = 99
	check(MatchResult.from_dict(bad_version) == null, "unknown format_version is refused")
	var draw := MatchResult.create("fix_x", 5, 5, MatchResult.SOURCE_STUB)
	check(not draw.validate().is_empty(), "draw is invalid")
	var negative := MatchResult.create("fix_x", -1, 11, MatchResult.SOURCE_STUB)
	check(not negative.validate().is_empty(), "negative score is invalid")
