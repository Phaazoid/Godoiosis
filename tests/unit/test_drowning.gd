# DROWNING (#1657): in water too deep to stand in, alive. Out of action and on a rescue clock like a
# down, but not a down: no health lost, no wound, and never the Crisis gambit. Its countdown is the
# WATER's own (#1779), which runs beside a down's on a body that is both. These cases drive the
# live body's doors (Unit.go_under and the ones it meets); how a pass gets a body into the water, and
# that the plan's twin agrees, is test_falls and test_melt_sinks; that both hosts eject a drowner at
# the pass end is test_execute_two_hosts.
extends GdUnitTestSuite

const H := preload("res://tests/support/squad_fixtures.gd")


func _unit(mhp := 20) -> Unit:
	return H.spawn_unit(self, Team.Faction.PLAYER, Vector2i.ZERO, {Stats.Stat.MHP: mhp}, false)


func _armed(mhp := 20) -> Unit:
	var unit := _unit(mhp)
	unit.unit_instance.jobs.append("berserker")
	assert_bool(unit.has_live_ability(Abilities.Id.CRISIS)).override_failure_message(
			"fixture: the berserker job no longer arms Crisis").is_true()
	return unit


func _downed(unit: Unit) -> void:
	unit.take_damage(unit.get_current_hp())
	assert_bool(unit.is_downed()).override_failure_message("fixture: the unit did not go down").is_true()


func _under(unit: Unit) -> void:
	unit.go_under()
	assert_bool(unit.is_drowning()).override_failure_message("fixture: the unit did not go under").is_true()


# --- going under ---------------------------------------------------------------------------------

func test_going_under_keeps_health_and_starts_the_drowning_clock() -> void:
	var unit := _unit()
	unit.set_current_hp(13)
	var under: Array[Unit] = []
	var downs: Array[Unit] = []
	unit.went_under.connect(func(u: Unit) -> void: under.append(u))
	unit.went_downed.connect(func(u: Unit) -> void: downs.append(u))

	unit.go_under()

	assert_bool(unit.is_drowning()).is_true()
	assert_bool(unit.is_active()).override_failure_message("a drowning unit still counts as standing").is_false()
	assert_bool(unit.awaits_rescue()).is_true()
	assert_int(unit.get_current_hp()).override_failure_message("the water took health").is_equal(13)
	assert_int(unit.water_turns_remaining).is_equal(Unit.DROWNING_TURNS)
	assert_int(unit.downed_turns_remaining).override_failure_message("going under started a down's clock").is_equal(-1)
	assert_int(unit.rescue_turns()).is_equal(Unit.DROWNING_TURNS)
	assert_bool(unit.wounded).override_failure_message("going under wounded the unit, as only a down does").is_false()
	assert_array(under).contains_exactly([unit])
	assert_array(downs).override_failure_message("going under announced a down").is_empty()


# The #1657 report, at the body's own door: the water is never a would-be-down, armed or not.
func test_an_armed_unit_goes_under_without_the_gambit() -> void:
	var unit := _armed()

	unit.go_under()

	assert_bool(unit.is_drowning()).is_true()
	assert_bool(unit.in_crisis).override_failure_message("going under fired Crisis (#1657)").is_false()
	assert_bool(unit.crisis_surge_pending).is_false()
	assert_int(unit.get_current_hp()).is_equal(unit.get_max_hp())


# A downed body that goes into the water stays down, and the water's countdown starts beside its own
# (#1779), which keeps the turns it had left.
func test_a_downed_body_in_the_water_stays_down_on_both_clocks() -> void:
	var unit := _unit()
	_downed(unit)
	unit.tick_downed_countdown()
	var down := unit.downed_turns_remaining
	var under: Array[Unit] = []
	unit.went_under.connect(func(u: Unit) -> void: under.append(u))

	unit.go_under()

	assert_bool(unit.is_downed()).override_failure_message("the water turned a down into a drowning").is_true()
	assert_int(unit.downed_turns_remaining).override_failure_message("the water moved the down's own clock").is_equal(down)
	assert_int(unit.water_turns_remaining).is_equal(Unit.DROWNING_TURNS)
	assert_int(unit.rescue_turns()).is_equal(mini(down, Unit.DROWNING_TURNS))
	assert_array(under).override_failure_message("a body already down announced going under").is_empty()


# A heal stopped the clock on land; the water brings its own, and the stopped one stays stopped.
func test_the_water_starts_its_clock_on_a_body_a_heal_stabilised() -> void:
	var unit := _unit()
	_downed(unit)
	unit.heal(5)
	assert_int(unit.downed_turns_remaining).override_failure_message("fixture: the heal did not stop the clock") \
		.is_equal(-1)

	unit.go_under()

	assert_int(unit.downed_turns_remaining).override_failure_message("the water restarted a clock a heal stopped") \
		.is_equal(-1)
	assert_int(unit.rescue_turns()).is_equal(Unit.DROWNING_TURNS)
	assert_bool(unit.drowns_first()).is_true()


func test_going_under_twice_changes_nothing() -> void:
	var unit := _unit()
	_under(unit)
	unit.tick_downed_countdown()
	var clock := unit.water_turns_remaining
	unit.go_under()
	assert_int(unit.water_turns_remaining).override_failure_message("going under twice reset the clock") \
		.is_equal(clock)


# --- the clock -----------------------------------------------------------------------------------

func test_the_drowning_clock_ticks_down_and_kills() -> void:
	var unit := _unit()
	_under(unit)
	for turn in Unit.DROWNING_TURNS - 1:
		unit.tick_downed_countdown()
		assert_bool(unit.is_drowning()).override_failure_message("drowned early, at tick %d" % (turn + 1)).is_true()
	unit.tick_downed_countdown()
	assert_bool(unit.is_dead()).override_failure_message("the clock ran out and the unit is still treading water") \
		.is_true()


# THE REPORT (#1779): downed, in the water, healed. The heal stops the down's clock and never the
# water's, so the body still drowns on time.
func test_a_body_healed_while_down_in_the_water_still_drowns_on_time() -> void:
	var unit := _unit()
	_downed(unit)
	unit.go_under()

	unit.heal(6)

	assert_int(unit.downed_turns_remaining).override_failure_message("the heal did not stop the down's clock") \
		.is_equal(-1)
	assert_int(unit.water_turns_remaining).override_failure_message("the heal touched the water's clock") \
		.is_equal(Unit.DROWNING_TURNS)
	for turn in Unit.DROWNING_TURNS - 1:
		unit.tick_downed_countdown()
		assert_bool(unit.is_downed()).override_failure_message("drowned early, at tick %d" % (turn + 1)).is_true()
	unit.tick_downed_countdown()
	assert_bool(unit.is_dead()).override_failure_message("a heal saved a body from the lake").is_true()


# Both run, and the first to run out kills: here the down's, with water turns still left.
func test_the_first_clock_to_run_out_kills() -> void:
	var unit := _unit()
	_downed(unit)
	unit.tick_downed_countdown()
	unit.go_under()
	assert_bool(unit.drowns_first()).override_failure_message("fixture: the down's clock is not the shorter one").is_false()
	for turn in Unit.DOWNED_TURNS - 1:
		assert_bool(unit.is_dead()).is_false()
		unit.tick_downed_countdown()
	assert_bool(unit.is_dead()).override_failure_message("the down's clock ran out and the body lives").is_true()
	assert_int(unit.water_turns_remaining).override_failure_message("fixture: the water's clock ran out as well") \
		.is_greater(0)


# Pick 4: a heal restores health, never the clock -- only a rescue gets you out of the lake.
func test_a_heal_mends_a_drowner_but_the_clock_runs() -> void:
	var unit := _unit()
	unit.set_current_hp(5)
	_under(unit)

	unit.heal(6)

	assert_int(unit.get_current_hp()).is_equal(11)
	assert_int(unit.water_turns_remaining).override_failure_message("a heal stopped a drowning clock") \
		.is_equal(Unit.DROWNING_TURNS)
	assert_bool(unit.is_drowning()).is_true()


# --- a blow in the water -------------------------------------------------------------------------

# A blow that would down a drowner downs it, in the water, and buys it no time (#1779): the down's clock
# starts, and the water's stays where it was.
func test_a_blow_that_downs_a_drowner_leaves_the_waters_clock_where_it_was() -> void:
	var unit := _unit()
	_under(unit)
	unit.tick_downed_countdown()
	var water := unit.water_turns_remaining

	unit.take_damage(unit.get_current_hp())

	assert_bool(unit.is_downed()).is_true()
	assert_bool(unit.wounded).is_true()
	assert_int(unit.downed_turns_remaining).is_equal(Unit.DOWNED_TURNS)
	assert_int(unit.water_turns_remaining).override_failure_message("the blow restarted the water's clock").is_equal(water)
	assert_int(unit.rescue_turns()).is_equal(water)


# A BLOW can still fire the gambit; it stands you up, it does not swim you out.
func test_a_blow_that_fires_crisis_in_the_water_leaves_the_unit_drowning() -> void:
	var unit := _armed()
	_under(unit)

	unit.take_damage(unit.get_current_hp())

	assert_bool(unit.in_crisis).override_failure_message("a would-be-down blow on an armed drowner skipped the gambit") \
		.is_true()
	assert_bool(unit.is_drowning()).override_failure_message("the gambit pulled the unit out of the water").is_true()
	assert_int(unit.get_current_hp()).is_equal(Abilities.CRISIS_REVIVE_HP)
	assert_int(unit.water_turns_remaining).override_failure_message("the gambit stopped the drowning clock") \
		.is_equal(Unit.DROWNING_TURNS)


# --- out of it -----------------------------------------------------------------------------------

func test_a_drowner_cannot_be_commanded() -> void:
	var unit := _unit()
	_under(unit)
	assert_str(RulesService.standing_block_reason(unit)).contains("drowning")
	assert_str(RulesService.command_block_reason(unit, Team.Faction.PLAYER)).is_not_empty()


# Pick 3: a rescue brings a drowner back up at its own health, and unwounded.
func test_a_rescued_drowner_stands_at_its_health_unwounded() -> void:
	var unit := _unit()
	unit.set_current_hp(14)
	_under(unit)

	unit.revive()

	assert_bool(unit.is_active()).is_true()
	assert_int(unit.get_current_hp()).is_equal(14)
	assert_bool(unit.wounded).override_failure_message("a rescue from the water left a wound").is_false()
	assert_int(unit.water_turns_remaining).is_equal(-1)
	assert_int(unit.rescue_turns()).is_equal(-1)


func test_a_rescue_ends_both_clocks() -> void:
	var unit := _unit()
	_downed(unit)
	unit.go_under()

	unit.revive()

	assert_bool(unit.is_active()).is_true()
	assert_int(unit.downed_turns_remaining).is_equal(-1)
	assert_int(unit.water_turns_remaining).is_equal(-1)


# Out of the water with nobody's help (#1779): a drowner gets back up at the health it has.
func test_a_drowner_that_leaves_the_water_gets_back_up() -> void:
	var unit := _unit()
	unit.set_current_hp(8)
	_under(unit)
	unit.tick_downed_countdown()

	unit.leave_water()

	assert_bool(unit.is_active()).override_failure_message("a drowner out of the water is still not standing").is_true()
	assert_int(unit.get_current_hp()).is_equal(8)
	assert_int(unit.rescue_turns()).is_equal(-1)
	assert_bool(unit.downed_sprite.visible).override_failure_message("it stands, drawn lying down").is_false()
	unit.go_under()
	assert_int(unit.water_turns_remaining).override_failure_message("a second lake did not start a full clock") \
		.is_equal(Unit.DROWNING_TURNS)


# ...and a downed one stays down, on the clock it already had.
func test_a_downed_body_that_leaves_the_water_stays_down_on_its_own_clock() -> void:
	var unit := _unit()
	_downed(unit)
	unit.go_under()
	unit.tick_downed_countdown()
	var down := unit.downed_turns_remaining

	unit.leave_water()

	assert_bool(unit.is_downed()).override_failure_message("leaving the water stood a downed body up").is_true()
	assert_int(unit.water_turns_remaining).is_equal(-1)
	assert_int(unit.rescue_turns()).is_equal(down)
	assert_bool(unit.downed_sprite.visible).is_true()


func test_leaving_water_it_is_not_in_changes_nothing() -> void:
	var unit := _unit()
	_downed(unit)
	unit.leave_water()
	assert_bool(unit.is_downed()).is_true()
	assert_int(unit.downed_turns_remaining).is_equal(Unit.DOWNED_TURNS)


# --- a save --------------------------------------------------------------------------------------

func test_a_drowner_reloads_drowning_with_its_clock_and_no_event() -> void:
	var unit := _unit()
	unit.set_current_hp(9)
	_under(unit)
	unit.tick_downed_countdown()
	var entry := ScenarioUnitEntry.new()
	entry.capture_unit_state(unit)
	var loaded: Unit = H.spawn_unit(self, Team.Faction.PLAYER, Vector2i(9, 9), {Stats.Stat.MHP: 20}, false)
	var under: Array[Unit] = []
	loaded.went_under.connect(func(u: Unit) -> void: under.append(u))

	entry.apply_unit_state(loaded)

	assert_bool(loaded.is_drowning()).is_true()
	assert_int(loaded.water_turns_remaining).is_equal(Unit.DROWNING_TURNS - 1)
	assert_int(loaded.downed_turns_remaining).is_equal(-1)
	assert_int(loaded.get_current_hp()).is_equal(9)
	assert_bool(loaded.wounded).is_false()
	assert_bool(loaded.downed_sprite.visible).override_failure_message("a reloaded drowner is drawn standing") \
		.is_true()
	assert_array(under).override_failure_message("a restore replayed the event, not the result").is_empty()


func test_a_save_keeps_both_clocks() -> void:
	var unit := _unit()
	_downed(unit)
	unit.tick_downed_countdown()
	unit.go_under()
	var entry := ScenarioUnitEntry.new()
	entry.capture_unit_state(unit)
	var loaded: Unit = H.spawn_unit(self, Team.Faction.PLAYER, Vector2i(9, 9), {Stats.Stat.MHP: 20}, false)

	entry.apply_unit_state(loaded)

	assert_bool(loaded.is_downed()).is_true()
	assert_int(loaded.downed_turns_remaining).is_equal(Unit.DOWNED_TURNS - 1)
	assert_int(loaded.water_turns_remaining).is_equal(Unit.DROWNING_TURNS)


# A save from before #1779 kept a drowner's clock in the down's field and has no water one. It loads on
# the water's full clock, never on none (which would never drown) and never with the stray down's.
func test_an_older_save_with_a_drowner_starts_the_waters_clock_afresh() -> void:
	var entry := ScenarioUnitEntry.new()
	entry.capture_unit_state(_unit())
	entry.lifecycle_state = Unit.LifecycleState.DROWNING
	entry.downed_turns_remaining = 1
	var loaded: Unit = H.spawn_unit(self, Team.Faction.PLAYER, Vector2i(9, 9), {Stats.Stat.MHP: 20}, false)

	entry.apply_unit_state(loaded)

	assert_bool(loaded.is_drowning()).is_true()
	assert_int(loaded.rescue_turns()).is_equal(Unit.DROWNING_TURNS)
	assert_int(loaded.downed_turns_remaining).is_equal(-1)
