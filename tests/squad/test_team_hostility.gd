# Team.is_enemy, the one answer to who fights whom: the whole table, both ways round (#1710).
extends GdUnitTestSuite

const F := Team.Faction


# The pairs that fight, each named once; every other pair of sides does not.
func _fights() -> Array:
	return [
		[F.PLAYER, F.ENEMY], [F.ALLY, F.ENEMY],
		[F.OTHER, F.PLAYER], [F.OTHER, F.ENEMY], [F.OTHER, F.ALLY],
	]


func _listed(a: Team.Faction, b: Team.Faction) -> bool:
	for pair: Array in _fights():
		if (pair[0] == a and pair[1] == b) or (pair[0] == b and pair[1] == a):
			return true
	return false


func test_every_pair_of_sides_fights_exactly_as_the_table_says() -> void:
	for a: Team.Faction in Team.all_factions():
		for b: Team.Faction in Team.all_factions():
			assert_bool(Team.is_enemy(a, b)).override_failure_message("%s vs %s" % [
					Team.faction_name(a), Team.faction_name(b)]).is_equal(_listed(a, b))


func test_hostility_is_symmetric() -> void:
	for a: Team.Faction in Team.all_factions():
		for b: Team.Faction in Team.all_factions():
			assert_bool(Team.is_enemy(a, b)).override_failure_message("%s and %s disagree" % [
					Team.faction_name(a), Team.faction_name(b)]).is_equal(Team.is_enemy(b, a))


func test_no_side_fights_itself_and_neutral_fights_nobody() -> void:
	for a: Team.Faction in Team.all_factions():
		assert_bool(Team.is_enemy(a, a)).override_failure_message(Team.faction_name(a)).is_false()
		assert_bool(Team.is_enemy(a, F.NEUTRAL)).override_failure_message(Team.faction_name(a)).is_false()
