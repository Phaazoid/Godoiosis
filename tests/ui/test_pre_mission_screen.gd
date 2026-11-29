# The pre-mission screen (#740 + #743): the menu the player stands in over the phase #739 opened.
#
# WHAT THIS SUITE PINS AND WHAT IT DELIBERATELY DOES NOT. The screen locks the board by joining
# game.menu_is_up() rather than by eating clicks, because battle3d picks cells itself and calls
# game._on_left_click directly -- so a full-rect Control is transparent to the shipped view. That
# DOOR'S refusal is already pinned, by tests/presentation/test_input_bridge.gd's
# test_the_board_lock_refuses_bridge_clicks_natively, so what is missing and what these cases add is
# the PREDICATE: up means locked, hidden means not. Standing up a Battle3D fixture here would be a
# second copy of a test that exists.
extends GdUnitTestSuite

const MAIN_SCENE := "res://Scenes/Main.tscn"
const H := preload("res://tests/support/squad_fixtures.gd")
const FIT := preload("res://tests/support/label_fit.gd")
const SCRATCH := "user://__pre_mission_740.tres"

const GRASS_SOURCE := 0
const GRASS_ATLAS := Vector2i(5, 0)
const ROW_WIDTH := 10
const ZONE_CELLS := 6
# A visible vertical scrollbar eats width off the content it scrolls; anything wider than this is a
# region that expanded, anything narrower has collapsed to a minimum.
const SCROLLBAR_ALLOWANCE := 24.0

var _main: Node
var game: Node2D
var sm: ScenarioManager
var mc: MissionController
var _slide_seconds: float
var _wind_cache: Dictionary


func before_test() -> void:
	_slide_seconds = PreMissionScreen.CARD_SLIDE_SECONDS
	_wind_cache = WindRules._rules_by_kind.duplicate()
	_main = (load(MAIN_SCENE) as PackedScene).instantiate()
	_main.name = "Main"
	get_tree().root.add_child(_main)
	await await_idle_frame()
	game = _main.get_node("GameContainer/GameView/Game")
	mc = game.mission_controller
	sm = game.scenario_manager
	mc._close_mission_select()
	sm.clear_board()
	game.game_state = game.GameState.IDLE
	await await_idle_frame()


func after_test() -> void:
	await DialogFixtures.end_all_dialog(self)
	sm.clear_board()
	await await_idle_frame()
	get_tree().root.remove_child(_main)
	_main.free()
	PreMissionScreen.CARD_SLIDE_SECONDS = _slide_seconds
	WindRules._rules_by_kind = _wind_cache
	if FileAccess.file_exists(SCRATCH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SCRATCH))


func _a_roster() -> String:
	var names: Array[String] = RosterCatalog.saved_rosters()
	if names.is_empty():
		push_warning("no rosters are shipped, so the screen cannot be exercised")
		return ""
	return names[0]


func _roster_size(name: String) -> int:
	var roster: Roster = RosterCatalog.resolve(name)
	return 0 if roster == null else roster.entries.size()


# `air` and `weather` are authored into the saved board, so a case reads them back through the real
# load (#1324). Their defaults are a Normal, clear board.
func _author(roster: String, cap: int, air: Dictionary[String, int] = {},
		weather := Weather.Kind.CLEAR) -> String:
	for x in range(ROW_WIDTH):
		game.grid.paint(Vector2i(x, 0), GRASS_SOURCE, GRASS_ATLAS)
	for x in range(ZONE_CELLS):
		game.zone_manager.paint_cell("landing", ZoneManager.Kind.DEPLOYMENT, Vector2i(x, 0))
	sm.current_roster = roster
	sm.current_deployment_cap = cap
	sm.current_atmosphere = air.duplicate()
	sm.current_weather = weather
	var objectives: Array[MissionRules.Objective] = [MissionRules.Objective.ROUT]
	mc.set_objectives(objectives)
	var scenario := sm.capture_scenario("pre_mission_740", true)
	assert_int(ResourceSaver.save(scenario, SCRATCH)).is_equal(OK)
	return SCRATCH


func _enter_phase(cap := 2, air: Dictionary[String, int] = {}, weather := Weather.Kind.CLEAR) -> bool:
	var roster := _a_roster()
	if roster == "" or _roster_size(roster) <= cap:
		push_warning("the shipped roster is not larger than the cap, so the screen has no reserve")
		return false
	mc.begin_mission(_author(roster, cap, air, weather))
	await await_idle_frame()
	return true


func _screen() -> PreMissionScreen:
	for child in game.card_layer.get_children():
		if child is PreMissionScreen:
			return child
	return null


func _cards() -> Array[PreMissionCard]:
	var found: Array[PreMissionCard] = []
	var screen := _screen()
	if screen == null:
		return found
	for node in _walk(screen):
		if node is PreMissionCard:
			found.append(node)
	return found


# The grid's own order, which is what the player sees (#1089). _cards() walks the tree and would
# agree, but naming the grid says which order is being asked about.
func _grid_cards() -> Array[PreMissionCard]:
	var found: Array[PreMissionCard] = []
	var screen := _screen()
	if screen == null:
		return found
	for child in screen._grid.get_children():
		found.append(child as PreMissionCard)
	return found


# The order the grid OPENS in, derived from the units' own names rather than any authored order:
# a roster VIP first (#1456), then deployed, each group A-Z, roster order breaking a tie.
func _open_order() -> Array[Unit]:
	var roster: Array[Unit] = mc.roster_units()
	var by_name: Array[Unit] = []
	by_name.assign(roster)
	by_name.sort_custom(func(a: Unit, b: Unit) -> bool:
		var c: int = a.get_unit_name().naturalnocasecmp_to(b.get_unit_name())
		return c < 0 if c != 0 else roster.find(a) < roster.find(b))
	var vips: Array[Unit] = []
	var placed: Array[Unit] = []
	var waiting: Array[Unit] = []
	for unit: Unit in by_name:
		if mc.is_forced(unit):
			vips.append(unit)
		elif game.is_deployed(unit):
			placed.append(unit)
		else:
			waiting.append(unit)
	vips.append_array(placed)
	vips.append_array(waiting)
	return vips


static func _units_of(cards: Array[PreMissionCard]) -> Array[Unit]:
	var units: Array[Unit] = []
	for card in cards:
		units.append(card.unit)
	return units


# The toggle's real Button, so the wire from the press to the reorder is what gets exercised.
func _press_deploy(card: PreMissionCard) -> void:
	card._deploy_button.pressed.emit()
	await await_idle_frame()


static func _walk(root: Node) -> Array[Node]:
	var out: Array[Node] = []
	for child in root.get_children():
		out.append(child)
		out.append_array(_walk(child))
	return out


# --- the screen opens with the phase, and locks the board with it ---

func test_the_phase_opens_the_screen_and_the_board_behind_it_is_out_of_reach() -> void:
	if not await _enter_phase():
		return

	assert_object(_screen()).override_failure_message(
		"the phase opened with no screen").is_not_null()
	assert_bool(mc.deployment_menu_is_up()).is_true()
	assert_bool(game.menu_is_up()).override_failure_message(
		"the screen is up and the board is still the player's to click").is_true()
	assert_bool(game._board_locked_for_player()).override_failure_message(
		"THE predicate both click doors read -- battle3d's direct dispatch and _unhandled_input"
	).is_true()


# The board preview, and the case the whole design hangs on: hiding the menu has to hand the board
# back, or Tab shows you a board you cannot touch.
func test_swapping_to_the_board_hands_it_back_and_swapping_away_takes_it_again() -> void:
	if not await _enter_phase():
		return

	mc.toggle_deployment_menu()
	assert_bool(_screen().visible).is_false()
	assert_bool(game.menu_is_up()).override_failure_message(
		"the menu was swapped away and the board is still locked -- the preview is unusable").is_false()
	assert_bool(game._board_locked_for_player()).is_false()
	assert_int(game.game_state).override_failure_message(
		"the phase itself ended when the menu hid").is_equal(game.GameState.PRE_MISSION)

	mc.toggle_deployment_menu()
	assert_bool(_screen().visible).is_true()
	assert_bool(game.menu_is_up()).is_true()


# ModalCard._input has no visibility guard of its own, so a hidden card still receives ui_cancel.
# Harmless only while this screen declines to take that key -- set_process_input is what keeps it so.
func test_a_hidden_screen_stops_listening_for_input() -> void:
	if not await _enter_phase():
		return
	var screen := _screen()
	assert_bool(screen.is_processing_input()).is_true()

	mc.toggle_deployment_menu()
	assert_bool(screen.is_processing_input()).override_failure_message(
		"a hidden card still eats keys, which breaks the moment it overrides _on_cancel").is_false()


# --- the three ways the phase ends, all of which must take the screen with them ---

func test_beginning_the_mission_from_the_screen_closes_it() -> void:
	if not await _enter_phase():
		return

	_screen()._on_begin()
	await await_idle_frame()
	# #774 put a confirm in front of the commit, on all three of its doors.
	for child in game.card_layer.get_children():
		if child is ConfirmCard:
			child.answered.emit(true)
	await await_idle_frame()

	assert_object(_screen()).override_failure_message(
		"the screen outlived the mission it started").is_null()
	assert_bool(game.menu_is_up()).is_false()
	assert_bool(mc.is_deploying()).is_false()


# Abandon never reaches clear_board -- the board is left standing behind Mission Select -- so nothing
# else would ever take this screen down, and it would hold units the next load frees.
func test_abandoning_closes_the_screen() -> void:
	if not await _enter_phase():
		return

	mc.abandon_mission()
	await await_idle_frame()

	assert_object(_screen()).override_failure_message(
		"the screen survived Abandon, holding units the next mission will free").is_null()
	# #774's bar rides the same teardown, and this is the exit with no clear_board behind it: a
	# survivor here would sit over Mission Select offering to begin a mission nobody is in.
	for child in game.ui_layer.get_children():
		assert_bool(child is PreMissionBar).override_failure_message(
			"the board-side bar survived Abandon").is_false()


func test_a_board_swap_closes_the_screen() -> void:
	if not await _enter_phase():
		return

	sm.clear_board()   # F2, Load Game and the next mission all route through here
	await await_idle_frame()

	assert_object(_screen()).is_null()
	assert_bool(mc.deployment_menu_is_up()).is_false()


# --- the card grid ---

func test_the_grid_opens_one_card_per_roster_member_deployed_first_each_group_a_to_z() -> void:
	if not await _enter_phase():
		return
	var roster: Array[Unit] = mc.roster_units()
	assert_array(roster).is_not_empty()

	var cards := _grid_cards()
	assert_int(cards.size()).override_failure_message(
		"the grid and the roster disagree about who exists").is_equal(roster.size())
	assert_array(_units_of(cards)).override_failure_message(
		"the grid did not open deployed first, each group in alphabetical order").is_equal(_open_order())


# THE case the entry-order store exists for, and the one an obvious version of it cannot see.
#
# Asserting the order at phase start is VACUOUS: the draw places the first N entries and leaves the
# rest in the reserve, both in entry order, so node order and entry order agree exactly at the only
# moment such a case looks. They diverge only once the player CHANGES THEIR MIND -- undeploying
# somebody reparents them to the end of the reserve -- which is what this drives before asking.
#
# (The grid stopped reading this ORDER at #1089 -- it orders itself, A-Z with deployed first -- so
# the contract this guards is the restart buffer's, whose rows are indexed by it.)
func test_the_roster_keeps_its_entry_order_after_the_player_changes_their_mind() -> void:
	if not await _enter_phase(2):
		return
	var before: Array[Unit] = mc.roster_units().duplicate()
	assert_int(before.size()).is_greater(2)

	var placed: Unit = null
	var waiting: Unit = null
	for unit: Unit in before:
		if placed == null and unit.get_parent() == game.units_root:
			placed = unit
		elif waiting == null and unit.get_parent() == game.reserve_root:
			waiting = unit
	assert_object(placed).is_not_null()
	assert_object(waiting).is_not_null()

	game.undeploy_unit(placed)                                    # -> the end of the reserve
	game.deploy_unit(waiting, mc.open_deployment_cells()[0])      # -> the end of units_root
	await await_idle_frame()

	assert_array(mc.roster_units()).override_failure_message(
		"the roster reordered when a unit was swapped -- a grid drawn off this would reshuffle "
		+ "under the player mid-decision").is_equal(before)


func test_a_deploy_toggle_puts_its_unit_on_the_board_and_takes_it_off_again() -> void:
	if not await _enter_phase(2):
		return
	var waiting: PreMissionCard = null
	for card in _cards():
		if card.unit.get_parent() == game.reserve_root:
			waiting = card
	assert_object(waiting).override_failure_message(
		"precondition: the cap left nobody in reserve").is_not_null()

	# Make room, then send the waiting one in -- through the card's own signal, which is the wire.
	var placed: PreMissionCard = _cards()[0]
	placed.deploy_toggled.emit(placed.unit)
	await await_idle_frame()
	assert_object(placed.unit.get_parent()).override_failure_message(
		"the toggle did not take a placed unit off the board").is_same(game.reserve_root)

	waiting.deploy_toggled.emit(waiting.unit)
	await await_idle_frame()
	assert_object(waiting.unit.get_parent()).override_failure_message(
		"the toggle did not bring a waiting unit in").is_same(game.units_root)
	assert_bool(mc.open_deployment_cells().has(waiting.unit.movement.cell)).override_failure_message(
		"the unit landed somewhere it should not have").is_false()


# --- the grid's order (#1089) ---
#
# One rule under all of these: a toggle moves a card only as far as the line between the deployed
# and the waiting, so the deployed line keeps DEPLOY order and nothing snaps back to its A-Z slot.

func test_deploying_sends_the_same_card_to_the_end_of_the_deployed_line() -> void:
	if not await _enter_phase(3):
		return
	await _press_deploy(_grid_cards()[0])   # make room under the cap
	var cards := _grid_cards()
	var placed: Array[PreMissionCard] = []
	for card in cards:
		if game.is_deployed(card.unit):
			placed.append(card)
	var far: PreMissionCard = cards[cards.size() - 1]
	assert_bool(game.is_deployed(far.unit)).override_failure_message(
		"precondition: the last card should be waiting").is_false()

	await _press_deploy(far)

	var after := _grid_cards()
	assert_int(after.size()).is_equal(cards.size())
	assert_object(after[placed.size()]).override_failure_message(
		"a deployed card did not join the END of the deployed line -- or it was rebuilt rather "
		+ "than moved, which throws away whatever the card was holding").is_same(far)
	assert_array(after.slice(0, placed.size())).override_failure_message(
		"deploying someone moved the cards already deployed").is_equal(placed)


func test_undeploying_moves_a_card_only_as_far_as_the_line_between_the_groups() -> void:
	if not await _enter_phase(3):
		return
	var before := _grid_cards()
	var first: PreMissionCard = before[0]
	var middle: PreMissionCard = before[1]
	var last: PreMissionCard = before[2]
	assert_bool(game.is_deployed(last.unit) and not game.is_deployed(before[3].unit)) \
			.override_failure_message("precondition: the first three cards should be the deployed").is_true()

	await _press_deploy(middle)
	var after := _grid_cards()
	var expected: Array[PreMissionCard] = [first, last, middle]
	expected.append_array(before.slice(3))
	assert_array(after).override_failure_message(
		"undeploying from the middle of the line should move the card to the first waiting slot "
		+ "and nothing else").is_equal(expected)

	await _press_deploy(last)   # now the END of the deployed line
	assert_array(_grid_cards()).override_failure_message(
		"undeploying the last deployed card should leave it exactly where it is").is_equal(after)


func test_a_redeploy_joins_the_end_of_the_line_rather_than_its_old_slot() -> void:
	if not await _enter_phase(3):
		return
	var before := _grid_cards()
	await _press_deploy(before[0])
	await _press_deploy(before[1])
	await _press_deploy(before[0])

	var after := _grid_cards()
	assert_object(after[0]).is_same(before[2])
	assert_object(after[1]).override_failure_message(
		"a card deployed again went back to its old slot -- the line is meant to keep deploy order")\
			.is_same(before[0])
	assert_object(after[2]).is_same(before[1])


func test_a_change_made_on_the_board_is_settled_when_the_screen_comes_back() -> void:
	if not await _enter_phase(3):
		return
	var before := _grid_cards()
	var leaving: PreMissionCard = before[0]
	var arriving: PreMissionCard = before[before.size() - 1]

	mc.toggle_deployment_menu()   # Tab: the board preview
	await await_idle_frame()
	game.undeploy_unit(leaving.unit)
	game.deploy_unit(arriving.unit, mc.open_deployment_cells()[0])
	mc.toggle_deployment_menu()
	await await_idle_frame()

	var expected: Array[PreMissionCard] = [before[1], before[2], arriving, leaving]
	expected.append_array(before.slice(3, before.size() - 1))
	assert_array(_grid_cards()).override_failure_message(
		"a deploy and an undeploy made on the board were not settled into the grid on the way back")\
			.is_equal(expected)


func test_reset_order_puts_the_grid_back_the_way_it_opens() -> void:
	if not await _enter_phase(3):
		return
	var before := _grid_cards()
	await _press_deploy(before[0])
	await _press_deploy(before[1])
	await _press_deploy(before[0])
	assert_array(_units_of(_grid_cards())).override_failure_message(
		"precondition: the toggles should have left the grid out of its opening order")\
			.is_not_equal(_open_order())

	_screen()._reset_order_button.pressed.emit()
	await await_idle_frame()
	assert_array(_units_of(_grid_cards())).override_failure_message(
		"Reset did not put the grid back in its opening order for the force as it stands")\
			.is_equal(_open_order())


# What the player SEES of a reorder is continuity: the card leaves from where it stood rather than
# appearing at its new slot. Asked the moment the grid has laid the new order out, before a single
# tween step. The duration is a knob and nothing here pins it.
func test_a_moved_card_slides_from_where_it_stood() -> void:
	PreMissionScreen.CARD_SLIDE_SECONDS = 0.25   # restored in after_test; it only has to be non-zero
	if not await _enter_phase(3):
		return
	var screen := _screen()
	var mover: PreMissionCard = _grid_cards()[1]
	var stood := mover.position

	mover._deploy_button.pressed.emit()
	await screen._grid.sort_children
	assert_int(mover.get_index()).override_failure_message(
		"precondition: the card should have changed slot").is_not_equal(1)
	assert_vector(mover.position).override_failure_message(
		"the card jumped to its new slot instead of leaving from where it stood")\
			.is_equal_approx(stood, Vector2.ONE)
	assert_bool(screen._slide != null and screen._slide.is_running()).override_failure_message(
		"nothing is carrying the card to its new slot").is_true()
	if screen._slide == null:
		return

	await screen._slide.finished
	assert_vector(mover.position).override_failure_message(
		"the slide ended where it started").is_not_equal(stood)


func test_a_cards_deploy_button_is_refused_once_the_cap_is_full_and_says_why() -> void:
	if not await _enter_phase(2):
		return
	assert_int(mc.deployed_roster_count()).is_equal(2)

	for card in _cards():
		if card.unit.get_parent() == game.reserve_root:
			assert_bool(card._deploy_button.disabled).override_failure_message(
				"the cap is full and this card still offers to place someone").is_true()
			assert_str(card._deploy_button.tooltip_text).override_failure_message(
				"a dead button with no reason on it").contains("full")
			return
	push_warning("the cap left nobody in reserve, so the refusal was not exercised")


# #1452: a live toggle's tooltip is the glossary's Deploy or Undeploy line, the words the board's own
# rings use, rather than two sentences of the card's own.
func test_a_cards_deploy_toggle_reads_the_glossarys_deploy_and_undeploy_lines() -> void:
	if not await _enter_phase(2):
		return
	var placed: PreMissionCard = null
	for card in _cards():
		if game.is_deployed(card.unit):
			placed = card
	assert_object(placed).override_failure_message("precondition: nobody was deployed").is_not_null()
	assert_str(placed._deploy_button.tooltip_text).is_equal(
		UiText.wrap(Glossary.short(Glossary.Term.UNDEPLOY)))

	await _press_deploy(placed)   # one off, so the cap has room and a waiting card's toggle is live
	var waiting: PreMissionCard = null
	for card in _cards():
		if not game.is_deployed(card.unit):
			waiting = card
	assert_object(waiting).override_failure_message("precondition: nobody was waiting").is_not_null()
	assert_bool(waiting._deploy_button.disabled).override_failure_message(
		"precondition: the cap has room and this toggle is still refused").is_false()
	assert_str(waiting._deploy_button.tooltip_text).is_equal(
		UiText.wrap(Glossary.short(Glossary.Term.DEPLOY)))


# --- the contract, and the count that moved onto the force ---

# commit_deployment's refusal speaks through TurnBanner, which is a plain child of Game while this
# screen sits on a CanvasLayer -- so under the menu that banner cannot be seen at all. Begin has to
# carry its own refusal or it is a silent dead button.
func test_begin_is_refused_with_nobody_placed_and_carries_the_reason_itself() -> void:
	if not await _enter_phase():
		return
	var screen := _screen()
	assert_bool(screen._begin_button.disabled).is_false()

	for card in _cards():
		if card.unit.get_parent() == game.units_root:
			game.undeploy_unit(card.unit)
	screen.refresh()

	assert_bool(screen._begin_button.disabled).override_failure_message(
		"Begin is live with nobody placed, and its refusal is invisible under this screen").is_true()
	# The phase's own refusal (#1456), the sentence commit_deployment would speak, never the button's.
	assert_str(screen._begin_button.tooltip_text).is_equal(UiText.wrap(mc.commit_block_reason()))


# One builder, so the briefing before the battle and the status during it cannot word a condition
# differently -- the contract renders MissionStatusPanel.briefing_rows and nothing of its own.
func test_the_contract_renders_the_same_briefing_the_hud_does() -> void:
	if not await _enter_phase():
		return
	var drawn: Array[String] = []
	for row in _screen()._objectives_box.get_children():
		drawn.append((row as Label).text)
	assert_array(drawn).override_failure_message(
		"the contract drew nothing for a board with a declared objective").is_not_empty()

	var expected: Array[String] = []
	for row: Label in MissionStatusPanel.briefing_rows(mc.mission, game._board()):
		expected.append(row.text)
		row.free()
	assert_array(drawn).override_failure_message(
		"the contract and the corner HUD are wording the same board differently").is_equal(expected)


func test_the_force_count_sits_on_the_deployed_strip_and_says_what_it_counts() -> void:
	if not await _enter_phase(2):
		return
	var screen := _screen()

	assert_str(screen._force_strip_count.text).override_failure_message(
		"a bare '2 / 4' beside the force names nothing").contains("members")
	assert_str(screen._force_strip_count.text).contains("2")
	assert_str(screen._force_count.text).contains("deployed")


# --- the board's conditions (#1324) ---
#
# The weather and the air's reading, authored into the saved board and read back through the real
# load. Every expectation comes off Atmosphere and the catalog rather than a typed number, so a retune
# of a Normal or a step never reds these (tests/README.md #8).

# Two steps rich in one substance, a step thin in another, the rest Normal.
func _a_reading() -> Dictionary[String, int]:
	var reading: Dictionary[String, int] = {}
	var rich: String = Atmosphere.SUBSTANCES[0]
	reading[rich] = Atmosphere.normal_of(rich) + 2 * Atmosphere.step_of(rich)
	for id: String in Atmosphere.SUBSTANCES:
		if id != rich and Atmosphere.normal_of(id) >= Atmosphere.step_of(id):
			reading[id] = Atmosphere.normal_of(id) - Atmosphere.step_of(id)
			break
	assert_int(reading.size()).override_failure_message(
		"no other substance's Normal is a whole step above zero, so the reading has nothing thin in it"
		).is_equal(2)
	return reading


# The weather whose rules move the air and whose name is longest (#1324): which weathers move it is
# authored, and the longest name is the one that tests whether a row can carry it.
func _longest_moving_weather() -> Weather.Kind:
	var longest := Weather.Kind.CLEAR
	for kind: Weather.Kind in Weather.Kind.values():
		if WeatherRules.air_of(kind).is_empty():
			continue
		if longest == Weather.Kind.CLEAR or Weather.display_name(kind).length() > Weather.display_name(longest).length():
			longest = kind
	assert_int(longest).override_failure_message("fixture: no weather's rules move the air").is_not_equal(
			Weather.Kind.CLEAR)
	return longest


# The reading shown is the one carvings resolve against: the authored air moved by the weather, which
# names itself on each row it moved and leads the box's tooltip with what it does (#1324).
func test_the_conditions_show_the_boards_weather_and_its_air() -> void:
	var authored := _a_reading()
	var sky := _longest_moving_weather()
	if not await _enter_phase(2, authored, sky):
		return
	var screen := _screen()
	await await_idle_frame()
	assert_str(screen._weather_value.text).override_failure_message(
		"the conditions name a different weather from the board's").is_equal(Weather.display_name(sky))
	var reading := Atmosphere.effective(authored, sky)

	var off_normal := 0
	var named := 0
	for id: String in Atmosphere.SUBSTANCES:
		assert_bool(screen._air_rows.has(id)).override_failure_message(
			"the reading has no row for %s" % id).is_true()
		if not screen._air_rows.has(id):
			continue
		var labels: Array = screen._air_rows[id]
		var steps := Atmosphere.steps_of(id, reading)
		assert_str((labels[0] as Label).text).is_equal(SubstanceCatalog.name_of(id))
		assert_str((labels[1] as Label).text).override_failure_message(
			"%s shows the wrong percentage" % id).is_equal("%d%%" % Atmosphere.percent_of(id, reading))
		assert_str((labels[2] as Label).text).override_failure_message(
			"%s shows the wrong steps from Normal" % id).is_equal("%+d" % steps if steps != 0 else "")
		var moved := Atmosphere.weather_moves(id, sky)
		assert_str((labels[3] as Label).text).override_failure_message(
			"%s names the wrong weather" % id).is_equal(Weather.display_name(sky) if moved else "")
		if steps != 0:
			off_normal += 1
		if moved:
			named += 1
		for label: Label in labels:
			assert_bool(_draws_in_full(label)).override_failure_message(
				"'%s' in the %s row is drawn narrower than its text" % [label.text, id]).is_true()
	assert_int(off_normal).override_failure_message(
		"the authored reading did not survive the save and load, so rows read Normal").is_equal(
		Atmosphere.off_normal(reading).size())
	assert_int(named).override_failure_message("%s named no row" % Weather.name_of(sky)).is_greater(0)
	assert_str(screen._air_box.tooltip_text).is_equal(UiText.wrap("\n".join(Atmosphere.weather_lines(sky))
			+ "\n\n" + Glossary.short(Glossary.Term.ATMOSPHERE)))


# The first line under the weather is what the sky is a source of (#1660), read off its SubstanceMap
# row. The row here is the case's own, on a copy of the real map, so no authored row is read.
func test_the_conditions_lead_with_what_the_sky_is_a_source_of() -> void:
	var authored := SubstanceMap.authored()
	var map := authored.duplicate(true) as SubstanceMap
	var water := SubstanceMap.of_element(Elemental.Element.WATER)
	map.weathers = { Weather.Kind.FOG: PackedStringArray([water]), Weather.Kind.RAIN: PackedStringArray() }
	SubstanceMap._authored = map
	var line := PreMissionScreen.source_line(Weather.Kind.FOG)
	var does := PreMissionScreen.what_the_weather_does(Weather.Kind.FOG)
	var empty_row := PreMissionScreen.source_line(Weather.Kind.RAIN)
	var no_row := PreMissionScreen.source_line(Weather.Kind.SNOW)
	SubstanceMap._authored = authored

	assert_str(line).contains(SubstanceCatalog.name_of(water).to_lower())
	assert_str(line).contains(Weather.display_name(Weather.Kind.FOG).to_lower())
	assert_array(does).override_failure_message("the source line is not the first thing the weather says").is_not_empty()
	assert_str(does[0]).is_equal(line)
	assert_str(empty_row).override_failure_message("an empty row still claimed a source").is_empty()
	assert_str(no_row).override_failure_message("a weather with no row claimed a source").is_empty()

# Under the weather sits what it does (#1660): its soak, and what it strikes the ground with, one line
# per reaction. Which weather says most is authored, so it is found off the files; the box still ends
# on screen with it, the stash below giving up the height.
func test_the_conditions_say_what_the_weather_does() -> void:
	var sky := Weather.Kind.CLEAR
	for kind: Weather.Kind in Weather.Kind.values():
		if PreMissionScreen.what_the_weather_does(kind).size() > PreMissionScreen.what_the_weather_does(sky).size():
			sky = kind
	assert_int(sky).override_failure_message("fixture: no weather's rules do anything to say").is_not_equal(
			Weather.Kind.CLEAR)
	if not await _enter_phase(2, {}, sky):
		return
	var screen := _screen()
	await await_idle_frame()
	var shown: Array[String] = []
	for child in screen._weather_does.get_children():
		shown.append((child as Label).text)
	assert_array(shown).override_failure_message("the conditions say something else of %s" % Weather.name_of(sky)
			).is_equal(PreMissionScreen.what_the_weather_does(sky))
	var region := screen._weather_does.get_parent() as Control
	while region != null and not region is PanelContainer:
		region = region.get_parent() as Control
	assert_float(region.get_global_rect().end.y).override_failure_message(
			"the conditions run off the bottom of the screen").is_less_equal(screen.get_viewport_rect().size.y)

	game.scenario_manager.current_weather = Weather.Kind.CLEAR
	screen._refresh_conditions()
	assert_int(screen._weather_does.get_child_count()).override_failure_message(
			"a clear sky still says it does something").is_equal(0)


# Rules written here, never read off the files (the content razor): drift 2, shove 1.
func _gale(drift := 2, shove := 1) -> void:
	var rules := WindRules.new()
	rules.drift = drift
	rules.shove = shove
	WindRules._rules_by_kind[Wind.Kind.GALE] = rules


# What a wind does (#1660), worded off its rules: the drift, then which shoves it lengthens, a diagonal
# wind leaning on both of its sides. Rules of nothing, and no rules, say nothing.
func test_the_wind_says_how_far_gas_drifts_and_which_shoves_it_leans_on() -> void:
	_gale()
	assert_str(PreMissionScreen.wind_text(Wind.Kind.GALE, Wind.Direction.EAST)).is_equal("Gale, toward east")
	assert_array(PreMissionScreen.what_the_wind_does(Wind.Kind.GALE, Wind.Direction.EAST)).is_equal([
		"Gas drifts 2 tiles east each round.",
		"A shove east goes 1 tile further, a shove west 1 shorter.",
	])
	assert_array(PreMissionScreen.what_the_wind_does(Wind.Kind.GALE, Wind.Direction.NORTH_EAST)).is_equal([
		"Gas drifts 2 tiles north east each round.",
		"A shove north or east goes 1 tile further, a shove south or west 1 shorter.",
	])
	_gale(0, 0)
	assert_array(PreMissionScreen.what_the_wind_does(Wind.Kind.GALE, Wind.Direction.EAST)).override_failure_message(
			"a wind whose rules do nothing still says something").is_empty()
	WindRules._rules_by_kind[Wind.Kind.CALM] = null
	assert_array(PreMissionScreen.what_the_wind_does(Wind.Kind.CALM, Wind.Direction.EAST)).is_empty()
	assert_str(PreMissionScreen.wind_text(Wind.Kind.CALM, Wind.Direction.EAST)).is_equal("Calm")


# The conditions box shows the board's wind under its weather, and its lines under that; the box still
# ends on screen.
func test_the_conditions_say_what_the_wind_does() -> void:
	if not await _enter_phase():
		return
	_gale()
	game.scenario_manager.current_wind = Wind.Kind.GALE
	game.scenario_manager.current_wind_direction = Wind.Direction.NORTH_EAST
	var screen := _screen()
	screen._refresh_conditions()
	await await_idle_frame()
	assert_str(screen._wind_value.text).is_equal(PreMissionScreen.wind_text(Wind.Kind.GALE, Wind.Direction.NORTH_EAST))
	assert_bool(_draws_in_full(screen._wind_value)).override_failure_message(
			"the wind's value is drawn narrower than its text").is_true()
	var shown: Array[String] = []
	for child in screen._wind_does.get_children():
		shown.append((child as Label).text)
	var expected := PreMissionScreen.what_the_wind_does(Wind.Kind.GALE, Wind.Direction.NORTH_EAST)
	assert_int(expected.size()).override_failure_message("fixture: the gale says nothing").is_equal(2)
	assert_array(shown).is_equal(expected)
	assert_int(screen._wind_does.get_index()).override_failure_message(
			"the wind's lines are not under the weather's").is_greater(screen._weather_does.get_index())
	var region := screen._wind_does.get_parent() as Control
	while region != null and not region is PanelContainer:
		region = region.get_parent() as Control
	assert_float(region.get_global_rect().end.y).override_failure_message(
			"the conditions run off the bottom of the screen").is_less_equal(screen.get_viewport_rect().size.y)

	game.scenario_manager.current_wind = Wind.Kind.CALM
	screen._refresh_conditions()
	assert_str(screen._wind_value.text).is_equal("Calm")
	assert_int(screen._wind_does.get_child_count()).override_failure_message(
			"a calm board still says the wind does something").is_equal(0)


# The two headings are a ruling (Atmosphere.GROUPS), so every row sits under its own, in order.
func test_the_reading_is_shown_under_its_two_headings_and_explains_itself() -> void:
	if not await _enter_phase():
		return
	var screen := _screen()
	var drawn: Array[String] = []
	for child in screen._air_box.get_children():
		var heading := child as Label
		if heading != null:
			drawn.append(heading.text)
			continue
		for id: String in screen._air_rows:
			if (screen._air_rows[id] as Array)[0] in child.get_children():
				drawn.append(id)
	var expected: Array[String] = []
	for group: String in Atmosphere.GROUPS:
		expected.append(group)
		for id: String in Atmosphere.GROUPS[group]:
			expected.append(id)
	assert_array(drawn).is_equal(expected)

	# The tooltip lives on the rows' box, and a hover over any row walks up to it unless something in
	# between stops it.
	assert_str(screen._air_box.tooltip_text).is_equal(
		UiText.wrap(Glossary.short(Glossary.Term.ATMOSPHERE)))
	for id: String in screen._air_rows:
		var walk: Node = (screen._air_rows[id] as Array)[0]
		while walk != screen._air_box:
			assert_int((walk as Control).mouse_filter).override_failure_message(
				"%s on the %s row stops the hover before it reaches the reading's tooltip"
				% [walk.name, id]).is_not_equal(Control.MOUSE_FILTER_STOP)
			walk = walk.get_parent()


# --- the two structural laws ---

# Load-bearing rather than styling: nothing is frozen behind this screen -- it claims no ModalLock --
# so CameraController's WASD poll and HoverPresenter._process are still running underneath.
func test_the_backdrop_is_fully_opaque() -> void:
	if not await _enter_phase():
		return
	var backdrop: ColorRect = null
	for child in _screen().get_children():
		if child is ColorRect:
			backdrop = child
			break
	assert_object(backdrop).is_not_null()
	assert_float(backdrop.color.a).override_failure_message(
		"a translucent backdrop shows the board panning under the menu").is_equal(1.0)


# #418's law: a card whose content can grow must bound its own body. Every one of these lists is
# authored or roster-sized, so any of them can outgrow its region.
func test_every_list_that_can_grow_scrolls_inside_its_own_region() -> void:
	if not await _enter_phase():
		return
	var screen := _screen()
	for named: Array in [
		["the card grid", screen._grid],
		["the stash", screen._stash_box],
		["the contract's conditions", screen._objectives_box],
		["the deployed force", screen._squads_row],
	]:
		var node: Control = named[1]
		var bounded := false
		var walk: Node = node.get_parent()
		while walk != null and walk != screen:
			if walk is ScrollContainer:
				bounded = true
				break
			walk = walk.get_parent()
		assert_bool(bounded).override_failure_message(
			"%s can grow and is not inside a ScrollContainer -- it will push the layout out of the "
			% named[0] + "viewport rather than scroll").is_true()
		if not bounded:
			continue

		# ...AND IT HAS TO HAVE A WIDTH ONCE IT IS IN THERE. The ancestry assertion above is blind to
		# geometry, which is how the stash shipped as rows a pixel or two wide: a ScrollContainer lays
		# its child out at the child's COMBINED MINIMUM unless the child's flags carry SIZE_EXPAND, and
		# every label on this screen is clip_text, so that minimum is zero by design. Structure and
		# geometry are two claims and one cannot cover for the other.
		var scroll: ScrollContainer = walk
		assert_float(node.size.x).override_failure_message(
			"%s is %d px wide inside a %d px scroller -- its content collapsed to its minimum"
			% [named[0], node.size.x, scroll.size.x]).is_greater(scroll.size.x - SCROLLBAR_ALLOWANCE)


# A REGION THAT SCROLLS MAY STILL CUT A ROW, and the case above cannot see it: it asks whether the
# grid is bounded and how wide it came out, never where the clip lands (#977). Reported as "the
# bottom row of character cards has the green underline when selected cutoff" -- the viewport was 2 px
# short of two rows, which is exactly the width of a deployed card's outline, so the only thing lost
# was the one mark that says the unit is coming.
#
# NO PIXEL AND NO CONSTANT IS PINNED HERE. CARD_HEIGHT, BAND_HEIGHT and the grid's separations are the
# tuned numbers, and a case asserting any of them would pin the bug's own arithmetic. The property is
# the CLIP: a card is wholly inside the scroller or wholly past it, never sliced. That is also why a
# partly-visible row further down would fail this -- it would, and deliberately: the dev's answer on
# 2026-09-16 was two clean rows rather than a revealed slice of the third.
#
# THE CUT CHECK ALONE IS BLIND TO THE REPORTED BUG, AND A MUTANT IS WHAT SAID SO. Put BAND_HEIGHT back
# to the value that was reported and this run stays green, because a card here renders at exactly
# CARD_HEIGHT and two rows come out flush against the clip to the pixel -- while the SAME build in the
# report renders each card one px taller and loses its outline. CARD_HEIGHT is a MINIMUM, so a card is
# as tall as its content makes it, and a headless run is not the arbiter of that. What survives the
# difference is the MARGIN: the clip has to land in the far half of the gap the grid leaves between
# rows, not sit on the edge of the row it just cleared. Half a separation is the one non-arbitrary
# point in that interval -- nearer the next row than the last -- and it is read off the grid rather
# than typed, so tuning the separation moves the bar with it.
func test_the_roster_clip_lands_between_card_rows_rather_than_on_one() -> void:
	if not await _enter_phase():
		return
	var screen := _screen()
	var scroll := screen._grid.get_parent() as ScrollContainer
	assert_object(scroll).override_failure_message(
		"the card grid is not parented to a ScrollContainer any more").is_not_null()
	await await_idle_frame()

	# Every offender collected and reported together: a failing case truncates the rest of its own
	# suite file in gdUnit4, so a clip that slices three rows must not take three runs to read.
	var clip := scroll.get_global_rect()
	var cut: Array[String] = []
	var last_whole := clip.position.y
	for card in _cards():
		var box := card.get_global_rect()
		var inside := box.position.y >= clip.position.y - 0.5 and box.end.y <= clip.end.y + 0.5
		var past := box.position.y >= clip.end.y - 0.5 or box.end.y <= clip.position.y + 0.5
		if inside:
			last_whole = maxf(last_whole, box.end.y)
			continue
		if past:
			continue
		cut.append("%s loses %.0f px" % [card.unit.get_unit_name(),
			maxf(clip.position.y - box.position.y, box.end.y - clip.end.y)])
	assert_array(cut).override_failure_message(
		("the roster viewport is %.0f px tall and a card row does not divide into it, so the clip "
		+ "slices a card instead of landing in the gap between two: %s. A deployed card's outline is "
		+ "the outermost 2 px of its box, so this is what eats it.")
		% [clip.size.y, ", ".join(cut)]).is_empty()

	var gap := float(screen._grid.get_theme_constant("v_separation"))
	var margin := clip.end.y - last_whole
	assert_float(margin).override_failure_message(
		("the roster viewport ends %.0f px past the last whole card row, inside a %.0f px gap -- it is "
		+ "resting on that row's own edge. A card renders at least CARD_HEIGHT and the reported build "
		+ "renders it MORE, so there is nothing here for the difference to come out of and the outline "
		+ "goes over the clip.") % [margin, gap]).is_greater_equal(gap * 0.5)


# The outline his mockup had and the build did not: a unit that is coming with you is readable from
# the grid rather than by checking six toggles. Both directions, because a state that cannot be left
# is a state nobody can trust -- and the colour is asserted against QueueStyle rather than a literal,
# so the parchment palette moves it without touching this.
func test_a_deployed_units_card_wears_the_friendly_outline_and_gives_it_back() -> void:
	if not await _enter_phase(1):
		return
	var plain: PreMissionCard = null
	var placed: PreMissionCard = null
	for card in _cards():
		if game.is_deployed(card.unit):
			placed = card
		else:
			plain = card
	assert_object(placed).override_failure_message("the draw placed nobody").is_not_null()
	assert_object(plain).override_failure_message("every card is deployed, so there is nothing to "
		+ "contrast against").is_not_null()

	var ally := QueueStyle.ink(QueueStyle.Role.READOUT_ALLY)
	assert_object(_border_of(placed)).is_equal(ally)
	assert_object(_border_of(plain)).is_not_equal(ally)

	# ...and it follows the toggle, rather than being decided once at build time.
	placed.deploy_toggled.emit(placed.unit)
	await await_idle_frame()
	assert_object(_border_of(placed)).override_failure_message(
		"the card kept its outline after coming off the board").is_not_equal(ally)
	plain.deploy_toggled.emit(plain.unit)
	await await_idle_frame()
	assert_object(_border_of(plain)).override_failure_message(
		"a card deployed after build never took the outline").is_equal(ally)


func _border_of(card: PreMissionCard) -> Color:
	var box := card.get_theme_stylebox("panel") as StyleBoxFlat
	return Color.MAGENTA if box == null else box.border_color


# --- the toggle says which of the three it is, on its outline (#978) ---

# Reported as "the deploy button needs to pop a bit more": it was a bare Button, and the engine
# default's dark box is invisible on this card's dark ground, so the one control on the card read as
# a caption. Three states, and the third is a REFUSAL rather than a choice -- which is why it is the
# button's own `disabled` and therefore covers both of _deploy_block_reason's answers at once, the
# full cap AND a full zone, without anyone asking a second question.
#
# It follows the toggle rather than reading build time, for test_a_deployed_units_card_wears_the
# _friendly_outline_and_gives_it_back's reason one node up: a state that cannot be left is a state
# nobody can trust, and deploying somebody changes ANOTHER card's answer through the cap.
func test_the_deploy_toggle_wears_its_state_on_its_outline() -> void:
	if not await _enter_phase(1):
		return
	var placed: PreMissionCard = null
	var plain: PreMissionCard = null
	for card in _cards():
		if game.is_deployed(card.unit):
			placed = card
		else:
			plain = card
	assert_object(placed).override_failure_message("the draw placed nobody").is_not_null()
	assert_object(plain).override_failure_message("nobody was left in reserve").is_not_null()

	# Cap 1, and the draw filled it -- so the reserve card is refused, not merely unplaced.
	assert_bool(plain._deploy_button.disabled).is_true()
	assert_object(_toggle_border(placed)).is_equal(
		QueueStyle.deploy_border(QueueStyle.Deployment.PLACED))
	assert_object(_toggle_border(plain)).override_failure_message(
		"a button nobody can press is wearing a colour that invites a press").is_equal(
		QueueStyle.deploy_border(QueueStyle.Deployment.BLOCKED))

	# Take the placed one off: the cap opens, and BOTH cards become a live offer.
	placed.deploy_toggled.emit(placed.unit)
	await await_idle_frame()
	var benched := QueueStyle.deploy_border(QueueStyle.Deployment.BENCHED)
	assert_object(_toggle_border(placed)).override_failure_message(
		"a card kept its deployed outline after coming off the board").is_equal(benched)
	assert_object(_toggle_border(plain)).override_failure_message(
		"a reserve card stayed refused after the cap opened -- the cap is another card's business, "
		+ "so this is the half a build-time read cannot get right").is_equal(benched)

	# ...and putting the other one in flips both again, the opposite way.
	plain.deploy_toggled.emit(plain.unit)
	await await_idle_frame()
	assert_object(_toggle_border(plain)).is_equal(
		QueueStyle.deploy_border(QueueStyle.Deployment.PLACED))
	assert_object(_toggle_border(placed)).is_equal(
		QueueStyle.deploy_border(QueueStyle.Deployment.BLOCKED))


# EVERY SLOT OR NONE, and the engine's leftovers are what this catches. Overriding `normal` alone
# leaves Godot's own boxes under hover/pressed/disabled/focus, so the outline would vanish the moment
# the pointer touched it -- and no assertion about `normal` can see that. The discriminator is the
# transparent fill: this card's toggle is chrome-only by design and the engine's button box is not.
#
# The INK is checked on font_hover_color as well, because unset it falls through to a near-white that
# parchment's cream card cannot carry. That is #814's exact bug, and test_pre_mission_contrast reads
# that slot for the same reason.
func test_the_deploy_toggle_is_styled_in_every_state_the_engine_would_otherwise_paint() -> void:
	if not await _enter_phase(1):
		return
	var card := _cards()[0]
	var button := card._deploy_button
	for slot: String in ["normal", "hover", "pressed", "disabled", "focus"]:
		var box := button.get_theme_stylebox(slot) as StyleBoxFlat
		assert_object(box).override_failure_message(
			"the toggle's '%s' box is not a StyleBoxFlat -- the engine's is still underneath" % slot
			).is_not_null()
		assert_float(box.bg_color.a).override_failure_message(
			"the toggle's '%s' box paints a fill; the border carries the state, never the fill" % slot
			).is_equal(0.0)

	var resting := (button.get_theme_stylebox("normal") as StyleBoxFlat).border_color
	var hovered := (button.get_theme_stylebox("hover") as StyleBoxFlat).border_color
	assert_float(hovered.get_luminance()).override_failure_message(
		"hover does not brighten the outline, so the button gives no feedback under the pointer"
		).is_greater(resting.get_luminance())

	var lit: Color = button.get_theme_color("font_color")
	assert_object(button.get_theme_color("font_hover_color")).override_failure_message(
		"the hover ink falls through to the engine's, which parchment's cream card cannot carry"
		).is_equal(lit)
	assert_object(button.get_theme_color("font_disabled_color")).override_failure_message(
		"a disabled Button draws font_disabled_color and never font_color, so a blocked toggle with "
		+ "no override here says nothing at all").is_equal(
		QueueStyle.deploy_ink(QueueStyle.Deployment.BLOCKED))


func _toggle_border(card: PreMissionCard) -> Color:
	var box := card._deploy_button.get_theme_stylebox("normal") as StyleBoxFlat
	return Color.MAGENTA if box == null else box.border_color


# --- the aura ring rides the portrait (#930) ---

# THE WIRE, not the two ends: the card's own identity column has to carry a real AuraRing reading this
# card's own unit. A widget that exists and a card that draws one are different facts, and only the
# second is what the player sees.
#
# It also pins the PLACEMENT, which is a dev ruling rather than a detail: the ring rides the portrait
# so the card's BODY stays free for a weapon-proficiency readout the day proficiency does something
# (dev, 2026-09-12). A ring that drifted into the stat region would spend room that is spoken for.
# WHERE THE CHARACTER ENDS UP ON SCREEN, read back out of the rect the ring will draw its sheet into.
# The cell is not the art (#937), so the ink box is what has to be measured -- taking `_portrait_rect`
# for the character would report the padding as well and pass against the bug this is here for.
static func _drawn_ink(ring: AuraRing) -> Rect2:
	var scale: float = ring._portrait_rect.size.x / float(MapSpriteInk.SHEET)
	return Rect2(ring._portrait_rect.position + Vector2(MapSpriteInk.INK_RECT.position) * scale,
		Vector2(MapSpriteInk.INK_RECT.size) * scale)


func test_every_card_wears_its_units_aura_ring_around_the_portrait() -> void:
	if not await _enter_phase():
		return
	var cards := _cards()
	assert_int(cards.size()).is_greater(0)

	for card in cards:
		var rings: Array[Node] = []
		for node in _walk(card):
			if node is AuraRing:
				rings.append(node)
		assert_int(rings.size()).override_failure_message(
			"%s's card draws %d aura rings" % [card.unit.get_unit_name(), rings.size()]).is_equal(1)

		var ring: AuraRing = rings[0]
		assert_object(ring.unit).is_same(card.unit)
		# It draws the portrait itself -- that is what lets the hover readout land on top of the
		# sprite rather than under it, and it is why nothing else in the column holds one.
		assert_object(ring.portrait).is_same(card.unit.unit_data.map_sprite)
		assert_that(ring.ground).is_equal(AuraRing.Ground.SKINNED)

		# IT FRAMES THE CHARACTER, NOT THE CANVAS -- the same rule #930 pinned, restated for the way
		# #990 makes it true. The old assertion was that the ring sits BELOW the box's middle, which was
		# how an ink-centred ring proved itself while the sprite was fitted cell-and-all into the box;
		# the sprite is zoomed into the ring now, so that number is the box's middle exactly and the
		# property has to be read off the two together.
		var ink := _drawn_ink(ring)
		assert_float(ink.get_center().distance_to(ring._centre)).override_failure_message(
			"%s is drawn off the middle of their own ring" % card.unit.get_unit_name()) \
			.is_less_equal(1.0)
		assert_float(ink.size.length() * 0.5).override_failure_message(
			("%s's ink reaches %.1f px inside a ring whose band starts at %.1f -- the sprite is not "
			+ "filling the ring") % [card.unit.get_unit_name(), ink.size.length() * 0.5, ring._inner]) \
			.is_equal_approx(ring._inner - AuraRing.CLEARANCE, 0.5)
		# ...and the player-visible half, in the one unit nothing here has to type: a 52px column must
		# not draw the character SMALLER than the 24px deployed-strip disc does, which crops at 1:1.
		# That is what the canvas fit was doing, and it is the whole of the report.
		assert_float(ink.size.x).override_failure_message(
			("%s is drawn %.1f px wide from a %d px ink box -- the column is spending itself on the "
			+ "cell's padding") % [card.unit.get_unit_name(), ink.size.x,
			MapSpriteInk.INK_RECT.size.x]).is_greater_equal(float(MapSpriteInk.INK_RECT.size.x))

		# THE RESERVATION, as an assertion rather than a comment: the ring ends above the stat grid,
		# so the card's bottom-left region is still empty for the proficiency readout to land in.
		var grid: GridContainer = null
		for node in _walk(card):
			if node is GridContainer:
				grid = node
		assert_object(grid).is_not_null()
		assert_float(ring.global_position.y + ring.size.y).override_failure_message(
			"the aura ring reaches into the card body that #930 reserved").is_less_equal(
			grid.global_position.y)


# --- every name on the screen is drawn whole (#944) ---

const GENERIC_FAMILY := preload("res://Resources/Weapons/MainVarieties/Carbine.tres")


# Wide enough to draw what is written in it. The measurement is tests/support/label_fit.gd since
# #1024, where the same rule bit a fourth surface one card over and could not reach this helper.
static func _draws_in_full(label: Label) -> bool:
	return FIT.draws_in_full(label)


func _label_reading(root: Node, text: String) -> Label:
	for node in _walk(root):
		var label := node as Label
		if label != null and label.text == text:
			return label
	return null


# THE CARD. Two assertions, because either alone is blind: a short roster name might fit the portrait
# column at some font sizes, and a box wider than the column still has to hold what is in it.
func test_every_roster_card_draws_its_units_name_in_full() -> void:
	if not await _enter_phase():
		return
	var cards := _cards()
	assert_int(cards.size()).is_greater(0)

	for card in cards:
		var who := card.unit.get_unit_name()
		var label := _label_reading(card, who)
		assert_object(label).override_failure_message(
			"%s's card draws no label carrying their name" % who).is_not_null()
		# The RULE: the name is not confined to the portrait column. It used to be a child of the
		# identity VBox, where a VBox child is exactly its container's width.
		assert_float(label.size.x).override_failure_message(
			"%s's name is clipped to the %d-px portrait column" % [who, PreMissionCard.SPRITE]) \
			.is_greater(float(PreMissionCard.SPRITE))
		assert_bool(_draws_in_full(label)).override_failure_message(
			"%s's name is drawn in a box narrower than the name" % who).is_true()


# THE CHIPS, the same rule at the third surface and the one a container answers rather than a box
# (#989). A chip's `custom_minimum_size` IS its width inside an HFlowContainer -- a clip_text Label
# declares a minimum of 1, and a container lays a child out at its combined minimum -- so a bare
# CHIP_MIN_W drew every ability name at 30px however wide the column beside it was.
#
# Two assertions again, and the structural one is also the anti-vacuity guard: the roster has to hold
# at least one chip whose own text needs more than the floor, or a run that found nothing to measure
# would pass. Ross's innate Iron Will is that chip, and it is what reddens on main.
func test_every_chip_on_a_card_draws_what_is_written_in_it() -> void:
	if not await _enter_phase():
		return
	var cards := _cards()
	assert_int(cards.size()).is_greater(0)

	var cut: Array[String] = []
	var grew := 0
	for card in cards:
		for row in _walk(card):
			if not (row is HFlowContainer):
				continue
			for node in row.get_children():
				var chip := node as Label
				if chip == null or not chip.clip_text:
					continue
				if not _draws_in_full(chip):
					cut.append("%s's \"%s\"" % [card.unit.get_unit_name(), chip.text])
				if chip.size.x > float(PreMissionCard.CHIP_MIN_W):
					grew += 1

	assert_array(cut).override_failure_message(
		("a chip is drawn in a box narrower than its own text: %s. In a flow container the minimum "
		+ "size IS the width, so a chip has to ASK for its text.") % ", ".join(cut)).is_empty()
	assert_int(grew).override_failure_message(
		("no chip on any card is wider than the %d-px floor, so nothing here was actually measured "
		+ "-- the roster needs a unit whose ability or limb chip needs more than that")
		% PreMissionCard.CHIP_MIN_W).is_greater(0)


# THE DEPLOYED STRIP, the same rule at the surface that answers it the other way round: these labels
# do not clip at all, because the strip WRAPS and SCROLLS where the card grid cannot. The squad title
# is the half that was visibly broken -- a solo squad's block is one 46-px slot wide, and the title
# then read "unsquadded", which drew as "unsquadd".
func test_the_deployed_strip_spells_every_name_and_squad_title_in_full() -> void:
	if not await _enter_phase():
		return
	var screen := _screen()
	assert_object(screen).is_not_null()

	# EVERY TITLE, found by NODE and never by what it says. This case used to recognise a title by
	# matching the word one said, so renaming "unsquadded" to "solo" reported a missing title where the
	# title had merely been reworded -- a test pinned on a word the dev authors. Asked per block rather
	# than counted, which retires that guard entirely: a block drawing no title now fails by name.
	var blocks: Array[Node] = screen._squads_row.get_children()
	assert_int(blocks.size()).override_failure_message(
		"the deployed strip drew no squad blocks at all").is_greater(0)
	for block: Node in blocks:
		var title := block.find_child(PreMissionScreen.SQUAD_TITLE_NODE, true, false) as Label
		assert_object(title).override_failure_message(
			"a squad block on the strip drew no title").is_not_null()
		if title == null:
			continue
		assert_bool(_draws_in_full(title)).override_failure_message(
			"the squad title \"%s\" is clipped on the deployed strip" % title.text).is_true()

	# Then every label the strip draws, titles and member names alike.
	var labels := 0
	for node in _walk(screen._squads_row):
		var label := node as Label
		if label == null or label.text == "":
			continue
		labels += 1
		assert_bool(_draws_in_full(label)).override_failure_message(
			"\"%s\" is clipped on the deployed strip" % label.text).is_true()

	# A strip of bare titles would pass the loop above: each block also names every member under its
	# ring, so a strip that drew a member at all has more labels than it has blocks.
	assert_int(labels).override_failure_message(
		"the strip drew titles but no member names").is_greater(blocks.size())


# --- a generic weapon lists as its family (#945) ---

# An unmodified weapon carries NO display_name of its own -- the field is its optional pet name, and
# a DERIVED generic (#835) never has one. Item.shown_name() is the one door that reads the family's
# through, and every surface that read the raw field drew a blank row instead.
#
# The fixture is built rather than borrowed: a roster that happened to hold an authored VARIANT would
# pass with the bug in place, because there the field and the door agree.
func test_a_weapon_with_no_pet_name_of_its_own_lists_as_its_family() -> void:
	if not await _enter_phase():
		return
	var cards := _cards()
	assert_int(cards.size()).is_greater(0)

	var generic := WeaponInstance.make(GENERIC_FAMILY)
	assert_object(generic).is_not_null()
	# The premise, asserted rather than assumed -- if make() ever started copying the template's
	# wording, this case would be testing nothing.
	assert_str(generic.display_name).override_failure_message(
		"a freshly made instance already carries a name, so this case proves nothing").is_empty()
	assert_str(GENERIC_FAMILY.display_name).is_not_empty()

	var card: PreMissionCard = cards[0]
	card.unit.inventory[Unit.MAX_INVENTORY_SIZE - 1] = generic
	card.refresh()
	await await_idle_frame()

	assert_object(_label_reading(card, GENERIC_FAMILY.display_name)).override_failure_message(
		"the card lists the generic with a blank name instead of \"%s\""
		% GENERIC_FAMILY.display_name).is_not_null()


# #1176: weight costs MOV, so the card's foot names MOV beside WT and previews it -- the one place a
# player picking gear can see that a piece will cost a tile before the battle shows it. Driven through
# the card's real preview door with a plain item sized to tip this unit into its next band, so the
# expectation is derived from the unit in front of it rather than from any authored number.
func test_the_foot_shows_mov_and_previews_the_tile_a_heavy_piece_costs() -> void:
	if not await _enter_phase():
		return
	var cards := _cards()
	assert_int(cards.size()).is_greater(0)
	var card: PreMissionCard = cards[0]
	var unit := card.unit
	var mov := unit.get_mov()
	assert_str(card._derived_label.text).starts_with("MOV %d" % mov)

	var weight := unit.get_weight()
	var next_band := Stats.WEIGHT_BAND_1 if weight < Stats.WEIGHT_BAND_1 else Stats.WEIGHT_BAND_2
	assert_int(weight).override_failure_message(
		"this roster unit is already in the heaviest band, so no piece can cost it a tile") \
		.is_less(Stats.WEIGHT_BAND_2)
	var plate := Item.new()
	plate.display_name = "Ballast"
	plate.weight = next_band - weight

	card.show_preview(plate, true)
	assert_str(card._derived_label.text).starts_with("MOV %d → %d" % [mov, mov - 1])
	card.clear_preview()
	assert_str(card._derived_label.text).starts_with("MOV %d  ·" % mov)
