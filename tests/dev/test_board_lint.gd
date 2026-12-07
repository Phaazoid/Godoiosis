# The board lint (#390) — "is this board actually playable?", asked of a LIVE board.
#
# Two kinds of case.
#
# The TEETH cases build each fault the way an author reaches it and assert the lint names it. Every
# one of them has a non-vacuous twin (fix the fault, the finding goes) because a lint that reports
# unconditionally passes exactly the same assertions as a lint that reports correctly. The
# placement case is the one worth reading twice: it PAINTS OVER a unit that was legally placed,
# because that is the only route into the state — spawn_unit refuses both halves at placement time.
#
# The LAW cases run the same lint over every shipped mission, and they are what replaces
# test_every_mission_with_enemies_declares_them_ai_controlled in tests/flow/test_scenario_load_integrity.gd.
# One of them is not a lint case at all: `no shipped mission loses a unit on load` asks the FILE-shaped
# half of the placement question, which the lint structurally cannot answer. apply_scenario drops a
# unit whose cell spawn refuses and only push_warnings about it, so by the time a lint sees a
# reloaded board the evidence is gone — the only thing left to compare is how many units came back.
extends GdUnitTestSuite

const MAIN_SCENE := "res://Scenes/Main.tscn"
const H := preload("res://tests/support/squad_fixtures.gd")
const BoardBuilder := preload("res://play/board_builder.gd")

const GRASS_SOURCE := 0
const GRASS_ATLAS := Vector2i(5, 0)
const ROCK_ATLAS := Vector2i(18, 10)   # "rock": declares no `walkable` custom data, so it reads false
const ROW_WIDTH := 12                  # wider than COH (4), so the cohesion case has somewhere to stand

var _main: Node
var game: Node2D
var _vip_roster: Roster


func before_test() -> void:
	_main = (load(MAIN_SCENE) as PackedScene).instantiate()
	_main.name = "Main"
	get_tree().root.add_child(_main)
	await await_idle_frame()
	game = _main.get_node("GameContainer/GameView/Game")
	game.scenario_manager.clear_board()
	game.game_state = game.GameState.IDLE
	# clear_board leaves the TILEMAP alone, so Main.tscn's own terrain is still under us; this row
	# is the known-walkable strip every case below places on.
	for x in range(ROW_WIDTH):
		game.grid.set_cell(Vector2i(x, 0), GRASS_SOURCE, GRASS_ATLAS)
	await await_idle_frame()


func after_test() -> void:
	get_tree().root.remove_child(_main)
	_main.free()
	_vip_roster = null   # the last reference: the cache lets the scratch path go with it


# --- helpers -------------------------------------------------------------------------------------

func _spawn(faction: Team.Faction, x: int) -> Unit:
	var unit: Unit = game.spawn_unit(H.make_unit_data({}, faction), Vector2i(x, 0))
	assert_object(unit).override_failure_message(
		"precondition: could not spawn at x=%d, so nothing below proves anything" % x).is_not_null()
	return unit


func _texts_at(severity: BoardLint.Severity) -> Array[String]:
	var result: Array[String] = []
	for finding: Dictionary in BoardLint.check(game):
		if finding["severity"] == severity:
			result.append(String(finding["text"]))
	return result


func _mentions(severity: BoardLint.Severity, fragment: String) -> bool:
	for text in _texts_at(severity):
		if text.contains(fragment):
			return true
	return false


func _assert_reports(severity: BoardLint.Severity, fragment: String) -> void:
	assert_bool(_mentions(severity, fragment)).override_failure_message(
		"expected a finding mentioning '%s'; got %s" % [fragment, str(_texts_at(severity))]).is_true()


func _assert_silent(severity: BoardLint.Severity, fragment: String) -> void:
	assert_bool(_mentions(severity, fragment)).override_failure_message(
		"the fix did not clear the finding: %s" % str(_texts_at(severity))).is_false()


# --- teeth ---------------------------------------------------------------------------------------

func test_a_clean_board_reports_nothing() -> void:
	# The baseline every case below is measured against. If this ever reds, the fault cases are
	# passing on someone else's finding.
	_spawn(Team.Faction.PLAYER, 0)
	assert_array(BoardLint.check(game)).override_failure_message(
		"a clean board reported %s" % str(BoardLint.check(game))).is_empty()


func test_an_objective_with_no_zone_painted_blocks_play() -> void:
	_spawn(Team.Faction.PLAYER, 0)
	# Written the way the Properties checkbox writes it (append, not set_objectives) — that path
	# deliberately bypasses the load-time shout, and it is the path an author actually takes.
	game.mission_controller.objectives.append(MissionRules.Objective.CAPTURE)
	_assert_reports(BoardLint.Severity.BLOCKS, "CAPTURE")

	# Non-vacuous: paint the zone the objective needs and the finding goes.
	game.zone_manager.paint_cell("Landing", ZoneManager.Kind.CAPTURE, Vector2i(1, 0))
	_assert_silent(BoardLint.Severity.BLOCKS, "CAPTURE")


func test_enemies_the_computer_is_not_playing_warn_without_blocking() -> void:
	# #150's rule, which moved here from the load-integrity suite. The consequence is not a stall
	# on the enemy turn — you play both sides, which is a board the dev deliberately authors
	# (2026-08-26: "controlling both sides is important to testing"). So the finding is a WARNING.
	_spawn(Team.Faction.PLAYER, 0)
	_spawn(Team.Faction.ENEMY, 1)
	var none: Array[Team.Faction] = []   # typed, not a bare [] — `game` is untyped, so a literal is not coerced
	game.ai_controller.set_ai_factions(none)
	_assert_reports(BoardLint.Severity.DEGRADES, "ENEMY")
	# The half that is actually load-bearing, and the reason this case is worth its runtime: BLOCKS
	# is the tier test_every_shipped_mission_is_playable reds the build on, so promoting this rule
	# back into it would refuse to ship an AI-less board. Pinning the FORK, not one side of it —
	# asserting only the DEGRADES line above would keep passing if the finding were filed at BOTH.
	_assert_silent(BoardLint.Severity.BLOCKS, "ENEMY")

	var declared: Array[Team.Faction] = [Team.Faction.ENEMY]
	game.ai_controller.set_ai_factions(declared)
	_assert_silent(BoardLint.Severity.DEGRADES, "ENEMY")


# Every side hostile to you is one the computer may play (#1710): an OTHER side nobody plays is the same
# warning as an enemy, filed per side, and declaring the enemy does not answer for it. An ALLY is never named.
func test_an_other_side_the_computer_is_not_playing_warns_on_its_own() -> void:
	_spawn(Team.Faction.PLAYER, 0)
	_spawn(Team.Faction.ENEMY, 1)
	_spawn(Team.Faction.OTHER, 2)
	_spawn(Team.Faction.ALLY, 3)
	var enemy_only: Array[Team.Faction] = [Team.Faction.ENEMY]
	game.ai_controller.set_ai_factions(enemy_only)
	_assert_reports(BoardLint.Severity.DEGRADES, "OTHER")
	_assert_silent(BoardLint.Severity.BLOCKS, "OTHER")
	_assert_silent(BoardLint.Severity.DEGRADES, "ENEMY")
	_assert_silent(BoardLint.Severity.DEGRADES, "ALLY")

	var both: Array[Team.Faction] = [Team.Faction.ENEMY, Team.Faction.OTHER]
	game.ai_controller.set_ai_factions(both)
	_assert_silent(BoardLint.Severity.DEGRADES, "OTHER")


func test_a_unit_painted_over_stands_where_spawn_would_refuse_it() -> void:
	var unit := _spawn(Team.Faction.PLAYER, 2)
	_assert_silent(BoardLint.Severity.BLOCKS, "DROPPED")   # legal when placed — that is the whole point
	# The only route into the state: paint terrain UNDER a unit that is already standing there.
	game.grid.set_cell(Vector2i(2, 0), GRASS_SOURCE, ROCK_ATLAS)
	_assert_reports(BoardLint.Severity.BLOCKS, "DROPPED")
	_assert_reports(BoardLint.Severity.BLOCKS, unit.get_unit_name())


func test_a_water_walker_on_water_is_not_reported_dropped() -> void:
	# #1597: the lint asks the loader's terrain clause of the unit's own body, so Waterwalk stands where
	# a plain unit beside it, on the same water, is reported.
	var walker := _spawn(Team.Faction.PLAYER, 2)
	_spawn(Team.Faction.PLAYER, 4)
	var granted := AbilityData.new()
	granted.id = Abilities.Id.WATERWALK
	walker.unit_instance.data.innate_abilities = [granted]
	assert_bool(walker.has_live_ability(Abilities.Id.WATERWALK)).override_failure_message(
		"fixture: the walker has no Waterwalk").is_true()
	game.grid.set_cell(Vector2i(2, 0), GRASS_SOURCE, BoardBuilder.WATER_ATLAS)
	game.grid.set_cell(Vector2i(4, 0), GRASS_SOURCE, BoardBuilder.WATER_ATLAS)
	_assert_silent(BoardLint.Severity.BLOCKS, "at (2, 0)")
	_assert_reports(BoardLint.Severity.BLOCKS, "at (4, 0)")


func test_a_unit_on_an_erased_cell_reads_as_off_the_map() -> void:
	# The other half of spawn_unit's answer, and a different sentence: no tile at all, rather than a
	# tile nothing may stand on.
	_spawn(Team.Faction.PLAYER, 3)
	game.grid.erase_cell(Vector2i(3, 0))
	_assert_reports(BoardLint.Severity.BLOCKS, "off the map")


func _dropped(authored: bool) -> bool:
	for finding: Dictionary in BoardLint.check(game, authored):
		if finding["rule"] == BoardLint.Rule.PLACEMENT:
			return true
	return false


# A cast unit (spawned from a character file), downed where nothing may stand. Painted rock rather
# than deep water: the exemption is is_body against is_walkable, whatever the ground is.
func _downed_cast_unit_on_rock(x: int) -> Unit:
	var unit := _spawn(Team.Faction.PLAYER, x)
	unit.unit_data_source = unit.unit_data   # what UnitFactory stamps for a file-backed UnitData (#177)
	unit.force_down()
	game.order_executor._process_downed_pending()
	game.grid.set_cell(Vector2i(x, 0), GRASS_SOURCE, ROCK_ATLAS)
	return unit


func test_a_downed_cast_unit_saved_by_reference_is_dropped_from_ground_nothing_stands_on() -> void:
	# The loader exempts a BODY by its ENTRY (spawns_as_body: state saved AND downed), and an authored
	# save writes a cast unit as a reference with no state -- it reloads standing, and spawn refuses
	# the rock. The lint used to ask unit.is_downed(), which kept the exemption and said nothing (#1432).
	var unit := _downed_cast_unit_on_rock(2)
	assert_bool(unit.is_downed()).override_failure_message("fixture: the unit is not down").is_true()

	assert_bool(_dropped(true)).override_failure_message(
		"an authored save drops this unit on load, and the lint said nothing").is_true()
	assert_bool(_dropped(false)).override_failure_message(
		"a snapshot save keeps the body exemption, and the lint still reported a drop").is_false()
	unit.dev_edited = true   # an edited cast unit is board-local: it snapshots in either mode
	assert_bool(_dropped(true)).override_failure_message(
		"a dev-edited unit saves as a snapshot, and the lint still reported a drop").is_false()


func test_the_check_button_judges_the_save_mode_the_header_will_use() -> void:
	# The save mode is a PASSED fact, so the wire from the header's Authored box is its own question.
	var tool: ScenarioTool = game.dev_overlay.scenario_tool
	var header: ScenarioHeader = game.dev_overlay.scenario_header
	_downed_cast_unit_on_rock(2)

	header.authored_save = false
	_check_button(tool).emit_signal("pressed")
	await await_idle_frame()
	assert_bool(_report_says(tool, "DROPPED")).override_failure_message(
		"Authored unticked, and the report still predicts a reference save").is_false()

	header.authored_save = true
	_check_button(tool).emit_signal("pressed")
	await await_idle_frame()
	assert_bool(_report_says(tool, "DROPPED")).override_failure_message(
		"Authored ticked, and the report missed the drop: %s" % str(_report_lines(tool))).is_true()


func test_a_dropped_leader_names_the_squad_it_takes_with_it() -> void:
	# The leaderless-squad consequence (#390 fork): apply_scenario's "saved without a leader ->
	# leave them as solos" branch is reachable ONLY through a dropped leader, so it is this finding
	# wearing its full cost rather than a check of its own that could never fire on a live board.
	var leader := _spawn(Team.Faction.PLAYER, 2)
	var member := _spawn(Team.Faction.PLAYER, 3)
	game.squad_manager.join_squad(member, leader.squad)
	leader.squad.squad_name = "Blue Squad"

	game.grid.set_cell(Vector2i(2, 0), GRASS_SOURCE, ROCK_ATLAS)
	_assert_reports(BoardLint.Severity.BLOCKS, "Blue Squad")
	_assert_reports(BoardLint.Severity.BLOCKS, "1 member")


func test_a_squadmate_out_of_cohesion_range_degrades_the_board() -> void:
	# Joined while adjacent, then displaced — the authoring order, and the one join_squad allows
	# ungated. The sweep will eject this member the first time the squad acts; the lint says so first.
	var leader := _spawn(Team.Faction.PLAYER, 0)
	var member := _spawn(Team.Faction.PLAYER, 1)
	game.squad_manager.join_squad(member, leader.squad)
	_assert_silent(BoardLint.Severity.DEGRADES, member.get_unit_name())

	member.movement.set_cell(Vector2i(ROW_WIDTH - 1, 0))   # far beyond COH
	_assert_reports(BoardLint.Severity.DEGRADES, member.get_unit_name())
	_assert_reports(BoardLint.Severity.DEGRADES, leader.get_unit_name())


func test_a_look_preset_that_no_longer_exists_degrades_the_board() -> void:
	_spawn(Team.Faction.PLAYER, 0)
	game.scenario_manager.current_look_preset = "NoSuchPresetEverExisted"
	_assert_reports(BoardLint.Severity.DEGRADES, "NoSuchPresetEverExisted")

	# Non-vacuous against a preset that DOES resolve — otherwise this case passes on any non-empty name.
	var real: Array[String] = LookKnobs.saved_presets()
	if real.is_empty():   # content-absent: warn, never fail (tests/README.md rule 9)
		push_warning("no look presets are shipped, so the resolving twin cannot be shown")
		return
	game.scenario_manager.current_look_preset = real[0]
	_assert_silent(BoardLint.Severity.DEGRADES, "no longer exists")


func test_a_roster_that_does_not_exist_blocks_the_board() -> void:
	# BLOCKS where the look preset one case up is DEGRADES, and the tier is the finding: a board
	# with no look wears the default and plays exactly as authored, while a board whose pool cannot
	# be found has no pool to offer. Only BLOCKS reds CI, so filing this at the wrong tier would
	# leave every shipped roster-naming mission unswept.
	_spawn(Team.Faction.PLAYER, 0)
	game.scenario_manager.current_roster = "NoSuchRosterEverExisted"
	_assert_reports(BoardLint.Severity.BLOCKS, "NoSuchRosterEverExisted")

	# Non-vacuous against a roster that DOES resolve -- otherwise this passes on any non-empty name.
	var real: Array[String] = RosterCatalog.saved_rosters()
	if real.is_empty():   # content-absent: warn, never fail (tests/README.md rule 9)
		push_warning("no rosters are shipped, so the resolving twin cannot be shown")
		return
	game.scenario_manager.current_roster = real[0]
	_assert_silent(BoardLint.Severity.BLOCKS, "does not exist")


func test_a_unit_naming_an_ai_profile_that_does_not_exist_blocks_the_board() -> void:
	# The roster's tier, for the roster's reason (#1230): the unit would quietly play Hard, which is
	# a different mission from the one authored.
	var unit := _spawn(Team.Faction.PLAYER, 0)
	unit.ai_profile = "NoSuchProfileEverExisted"
	_assert_reports(BoardLint.Severity.BLOCKS, "NoSuchProfileEverExisted")

	# Non-vacuous against a profile that DOES resolve -- otherwise this passes on any non-empty name.
	var real: Array[String] = AIProfiles.names()
	if real.is_empty():   # content-absent: warn, never fail (tests/README.md rule 9)
		push_warning("no AI profiles are shipped, so the resolving twin cannot be shown")
		return
	unit.ai_profile = real[0]
	_assert_silent(BoardLint.Severity.BLOCKS, "AI profile")


func test_a_board_naming_no_roster_says_nothing_about_rosters() -> void:
	# The ordinary board, and the case that would catch a rule that forgot its empty-name guard --
	# every scenario shipped before #735 names no roster, so a missing early-return would BLOCK
	# every one of them at once.
	_spawn(Team.Faction.PLAYER, 0)
	game.scenario_manager.current_roster = ""
	_assert_silent(BoardLint.Severity.BLOCKS, "roster")


# --- the deployment pair (#736) -------------------------------------------------------------------
#
# Every case here pins the TIER as well as the text, in BOTH directions, because the tier is the
# whole argument -- BLOCKS is the CI gate, "no shipped board may ever be in this state".
#
# The no-zone finding MOVED from DEGRADES to BLOCKS in #737, and asserting the absence is what made
# that a two-surface change rather than a silent half-landing. #736 filed it low because nothing in
# that tree read a roster, so such a board simply played as authored; #737's draw is what makes it
# a board that opens with nothing to command. The cap finding did not move: fewer units deploy than
# the author asked for, and the mission plays.

func _a_real_roster() -> String:
	var real: Array[String] = RosterCatalog.saved_rosters()
	if real.is_empty():   # content-absent: warn, never fail (tests/README.md rule 9)
		push_warning("no rosters are shipped, so the deployment cases cannot name a pool")
		return ""
	return real[0]


func test_a_board_that_offers_a_roster_and_paints_no_deployment_zone_blocks() -> void:
	_spawn(Team.Faction.PLAYER, 0)
	var roster := _a_real_roster()
	if roster == "":
		return
	game.scenario_manager.current_roster = roster
	_assert_reports(BoardLint.Severity.BLOCKS, "paints no Deployment zone")
	_assert_silent(BoardLint.Severity.DEGRADES, "Deployment zone")

	# Non-vacuous: paint one and the finding goes.
	game.zone_manager.paint_cell("landing", ZoneManager.Kind.DEPLOYMENT, Vector2i(0, 0))
	_assert_silent(BoardLint.Severity.BLOCKS, "paints no Deployment zone")


func test_a_board_with_no_roster_is_never_asked_about_deployment() -> void:
	# The guard that matters most: every board shipped today names no roster, so a rule missing its
	# early-return would warn about all of them at once. A cap with no pool caps nothing.
	_spawn(Team.Faction.PLAYER, 0)
	game.scenario_manager.current_roster = ""
	game.scenario_manager.current_deployment_cap = 6
	_assert_silent(BoardLint.Severity.DEGRADES, "Deployment")
	# Both tiers, since the no-zone half became BLOCKS in #737: a rule that lost its roster gate
	# would now RED every board that exists, which is the sharper version of the same mistake.
	_assert_silent(BoardLint.Severity.BLOCKS, "Deployment")


func test_a_cap_larger_than_the_zone_holds_warns() -> void:
	_spawn(Team.Faction.PLAYER, 0)
	var roster := _a_real_roster()
	if roster == "":
		return
	game.scenario_manager.current_roster = roster
	game.zone_manager.paint_cell("landing", ZoneManager.Kind.DEPLOYMENT, Vector2i(0, 0))
	game.zone_manager.paint_cell("landing", ZoneManager.Kind.DEPLOYMENT, Vector2i(1, 0))
	game.scenario_manager.current_deployment_cap = 5

	_assert_reports(BoardLint.Severity.DEGRADES, "only 2 of them can actually stand there")
	_assert_silent(BoardLint.Severity.BLOCKS, "deploy")

	# Non-vacuous twice over: a cap the zone holds is silent, and so is the 0 sentinel.
	game.scenario_manager.current_deployment_cap = 2
	_assert_silent(BoardLint.Severity.DEGRADES, "actually stand there")
	game.scenario_manager.current_deployment_cap = 0
	_assert_silent(BoardLint.Severity.DEGRADES, "actually stand there")


func test_the_cap_is_measured_against_the_deduped_zone_and_not_a_sum() -> void:
	# Two DEPLOYMENT zones sharing a cell: three distinct cells, four paints. A rule summing
	# cells_in() over zone_names_of() answers four and stays silent on a cap of 4.
	_spawn(Team.Faction.PLAYER, 0)
	var roster := _a_real_roster()
	if roster == "":
		return
	game.scenario_manager.current_roster = roster
	game.zone_manager.paint_cell("landing", ZoneManager.Kind.DEPLOYMENT, Vector2i(0, 0))
	game.zone_manager.paint_cell("landing", ZoneManager.Kind.DEPLOYMENT, Vector2i(1, 0))
	game.zone_manager.paint_cell("reserve", ZoneManager.Kind.DEPLOYMENT, Vector2i(1, 0))
	game.zone_manager.paint_cell("reserve", ZoneManager.Kind.DEPLOYMENT, Vector2i(2, 0))
	game.scenario_manager.current_deployment_cap = 4

	_assert_reports(BoardLint.Severity.DEGRADES, "only 3 of them can actually stand there")


# --- a roster VIP (#1456) ---
#
# The roster is authored in memory and claimed into the cache under a scratch name, so the lint
# resolves it through RosterCatalog as it would a file; nothing is written to Roster/.

const VIP_ROSTER := "__vip_roster_lint_1456"


func _name_a_vip_roster(vips: int, others := 1) -> void:
	_vip_roster = Roster.new()
	for i in others + vips:
		var data := H.make_unit_data({}, Team.Faction.PLAYER)
		data.display_name = "Rostered%d" % i
		var entry := ScenarioUnitEntry.new()
		entry.unit_data = data
		entry.state_saved = false
		entry.must_survive = i >= others
		_vip_roster.entries.append(entry)
	_vip_roster.take_over_path(RosterCatalog.roster_path(VIP_ROSTER))
	game.scenario_manager.current_roster = VIP_ROSTER


func _paint_landing(cells: int) -> void:
	for x in range(cells):
		game.zone_manager.paint_cell("landing", ZoneManager.Kind.DEPLOYMENT, Vector2i(x, 0))


func _declare_protect() -> void:
	var conds: Array[MissionRules.LoseCondition] = [MissionRules.LoseCondition.PROTECTED_UNIT_LOST]
	game.mission_controller.set_lose_conditions(conds, 0)


# Check board loads a board WITHOUT the draw, so nobody on it is flagged: the roster's VIP has to count
# as the protect condition's subject, or a good roster-VIP mission blocks and CI's mission sweep reds.
func test_a_roster_vip_is_the_protect_conditions_subject_before_any_draw() -> void:
	_spawn(Team.Faction.PLAYER, 5)
	_name_a_vip_roster(1)
	_paint_landing(3)
	_declare_protect()
	_assert_silent(BoardLint.Severity.BLOCKS, "PROTECTED_UNIT_LOST")

	_vip_roster.entries[1].must_survive = false   # non-vacuous: the same board with no VIP blocks
	_assert_reports(BoardLint.Severity.BLOCKS, "PROTECTED_UNIT_LOST")


# The other way round: a Must survive flag on a board that never declares the condition. It plays, so
# it only DEGRADES, and it names a board unit and a roster VIP alike.
func test_a_vip_on_a_board_that_declares_no_protect_condition_degrades() -> void:
	var placed := _spawn(Team.Faction.PLAYER, 5)
	placed.must_survive = true
	_name_a_vip_roster(1)
	_paint_landing(3)

	_assert_reports(BoardLint.Severity.DEGRADES, "%s is flagged Must survive" % placed.get_unit_name())
	_assert_reports(BoardLint.Severity.DEGRADES, "Rostered1 is flagged Must survive")
	_assert_silent(BoardLint.Severity.BLOCKS, "Must survive")

	_declare_protect()
	_assert_silent(BoardLint.Severity.DEGRADES, "Must survive")


# Every roster VIP must deploy, so more of them than the room is a phase Begin never leaves. The room
# is the cap and the zone together.
func test_more_roster_vips_than_can_deploy_blocks() -> void:
	_spawn(Team.Faction.PLAYER, 5)
	_name_a_vip_roster(3)
	_declare_protect()
	_paint_landing(2)
	_assert_reports(BoardLint.Severity.BLOCKS, "every VIP must")

	_paint_landing(3)   # the zone holds all three...
	_assert_silent(BoardLint.Severity.BLOCKS, "every VIP must")
	game.scenario_manager.current_deployment_cap = 2   # ...but the cap does not
	_assert_reports(BoardLint.Severity.BLOCKS, "every VIP must")


func test_findings_that_block_play_are_listed_first() -> void:
	# The order IS part of what the report says, so it belongs to the rule and not to the panel.
	# Built degrades-first so a lint that merely preserved call order would fail this.
	_spawn(Team.Faction.PLAYER, 0)
	game.scenario_manager.current_look_preset = "NoSuchPresetEverExisted"
	game.mission_controller.objectives.append(MissionRules.Objective.CAPTURE)

	var findings := BoardLint.check(game)
	assert_int(findings.size()).is_greater_equal(2)
	assert_int(findings[0]["severity"]).override_failure_message(
		"the first finding was not a blocking one: %s" % str(findings)).is_equal(BoardLint.Severity.BLOCKS)


# --- the wire ------------------------------------------------------------------------------------

func test_the_check_button_fills_the_report_panel() -> void:
	# A lint with no reader is #103 again: both ends correct, nothing connecting them. Drives the
	# real button off the real page rather than calling check() twice.
	var tool: ScenarioTool = game.dev_overlay.scenario_tool
	var button := _check_button(tool)
	assert_object(button).override_failure_message(
		"no 'Check board' button on the Properties page").is_not_null()

	_spawn(Team.Faction.PLAYER, 0)
	game.mission_controller.objectives.append(MissionRules.Objective.CAPTURE)
	button.emit_signal("pressed")
	await await_idle_frame()

	assert_bool(_report_says(tool, "CAPTURE")).override_failure_message(
		"the report panel does not mention the fault: %s" % str(_report_lines(tool))).is_true()


func test_the_check_tooltip_names_every_rule_in_its_real_tier() -> void:
	# The hand-written tooltip filed the AI-less ENEMY under BLOCKS and denied the dialog checks
	# (#1432). Read off the real button, unwrapped, one tier section at a time.
	var tip := _check_button(game.dev_overlay.scenario_tool).tooltip_text
	var blocks := ""
	var degrades := ""
	for section: String in tip.split("\n\n"):
		var flat := section.replace("\n", " ")
		if flat.begins_with("Blocks play:"):
			blocks = flat
		elif flat.begins_with("Wrong but plays:"):
			degrades = flat
	assert_str(blocks).override_failure_message("no 'Blocks play' section in: %s" % tip).is_not_empty()
	assert_str(degrades).override_failure_message("no 'Wrong but plays' section in: %s" % tip).is_not_empty()

	for rule: BoardLint.Rule in BoardLint.Rule.values():
		assert_bool(BoardLint.RULES.has(rule)).override_failure_message(
			"BoardLint.Rule.%s has no RULES row" % BoardLint.Rule.keys()[rule]).is_true()
		var row: Dictionary = BoardLint.RULES[rule]
		var names: String = row["names"]
		var blocking: bool = row["severity"] == BoardLint.Severity.BLOCKS
		assert_bool(blocks.contains(names)).override_failure_message(
			"'%s' is %s, but the tooltip's Blocks section says otherwise" % [
				names, "BLOCKS" if blocking else "DEGRADES"]).is_equal(blocking)
		assert_bool(degrades.contains(names)).override_failure_message(
			"'%s' is %s, but the tooltip's Wrong-but-plays section says otherwise" % [
				names, "BLOCKS" if blocking else "DEGRADES"]).is_equal(not blocking)


func test_the_report_says_so_when_it_finds_nothing() -> void:
	# "Nothing found" is a RESULT, not an empty panel — an empty panel reads as "the button is broken".
	var tool: ScenarioTool = game.dev_overlay.scenario_tool
	_spawn(Team.Faction.PLAYER, 0)
	_check_button(tool).emit_signal("pressed")
	await await_idle_frame()
	assert_bool(_report_says(tool, "No problems found")).override_failure_message(
		"a clean board left the report saying: %s" % str(_report_lines(tool))).is_true()


func test_loading_a_board_clears_a_report_about_the_old_one() -> void:
	# A report that outlives its board is worse than no report. Update and Save As deliberately do
	# NOT clear it, which is why this rides board_loaded rather than the header's file_changed.
	var tool: ScenarioTool = game.dev_overlay.scenario_tool
	_spawn(Team.Faction.PLAYER, 0)
	game.mission_controller.objectives.append(MissionRules.Objective.CAPTURE)
	_check_button(tool).emit_signal("pressed")
	await await_idle_frame()
	assert_bool(_report_says(tool, "CAPTURE")).override_failure_message(
		"precondition: nothing was reported, so the clear below proves nothing").is_true()

	var missions: Array[String] = game.scenario_manager.get_missions()
	assert_array(missions).is_not_empty()
	game.scenario_manager.load_scenario(missions[0])
	await await_idle_frame()
	assert_array(_report_lines(tool)).override_failure_message(
		"the report survived a board load").is_empty()


func _check_button(tool: ScenarioTool) -> Button:
	for child in tool.scroll_vbox.get_children():
		var button := child as Button
		if button != null and button.text == "Check board":
			return button
	return null


func _report_lines(tool: ScenarioTool) -> Array[String]:
	var lines: Array[String] = []
	for child in tool._report_box.get_children():
		var label := child as Label
		if label != null:
			lines.append(label.text)
	return lines


func _report_says(tool: ScenarioTool, fragment: String) -> bool:
	for line in _report_lines(tool):
		if line.contains(fragment):
			return true
	return false


# --- laws over the shipped missions ---------------------------------------------------------------

func test_scan_finds_shipped_missions() -> void:
	# Guards both laws below against passing vacuously because the mission scan broke — the same
	# shape test_scenario_load_integrity opens with, and for the same reason.
	assert_array(game.scenario_manager.get_missions()).is_not_empty()


func test_every_shipped_mission_is_playable() -> void:
	# What replaces the ai_factions case that left the load-integrity suite, and four checks wider.
	#
	# BLOCKS only, and that tier choice is the whole gate: a look preset falling back is a real
	# finding but not a reason to red the build, and neither is a board that hands the dev both
	# sides — he authors those on purpose (2026-08-26, after this case red-ed main on a fresh
	# Level_2). So this asks "is any shipped board BROKEN", never "is any shipped board unusual".
	# Anything that reds here must be a thing no mission may ever be, because the only way to
	# clear it is to edit CONTENT.
	var problems: Array[String] = []
	for path: String in game.scenario_manager.get_missions():
		game.scenario_manager.load_scenario(path)
		await await_idle_frame()
		for text: String in _texts_at(BoardLint.Severity.BLOCKS):
			problems.append("%s: %s" % [path.get_file(), text])
	assert_array(problems).is_empty()


func test_no_shipped_mission_loses_a_unit_on_load() -> void:
	# The file-shaped half of the placement question, and the one thing the live lint cannot see:
	# a unit whose cell spawn refuses is already gone by the time anything looks at the board, and
	# apply_scenario only push_warnings on its way past. Count the survivors instead.
	var problems: Array[String] = []
	for path: String in game.scenario_manager.get_missions():
		var scenario := load(path) as ScenarioData
		assert_object(scenario).override_failure_message("%s did not load" % path).is_not_null()
		var expected: int = ScenarioManager.valid_entries(scenario).size()
		game.scenario_manager.load_scenario(path)
		await await_idle_frame()
		var actual: int = game.units_root.get_child_count()
		if actual != expected:
			problems.append("%s: %d of %d entries reached the board — the rest were dropped as blocked or off-map"
				% [path.get_file(), actual, expected])
	assert_array(problems).is_empty()


# --- the dialog checks (#397, deferred from #390) --------------------------------------------------

func test_a_beat_with_no_timeline_degrades() -> void:
	var beat := DialogBeat.new()   # timeline left null
	game.scenario_manager.current_dialog_beats.append(beat)
	assert_bool(_mentions(BoardLint.Severity.DEGRADES, "no timeline")).is_true()
	# Non-vacuous twin: give it a timeline and the finding goes.
	beat.timeline = DialogicTimeline.new()
	assert_bool(_mentions(BoardLint.Severity.DEGRADES, "no timeline")).is_false()


# #982 made an empty timeline easy to author: New writes a file the moment you press Save.
func test_a_beat_playing_a_timeline_with_no_lines_degrades() -> void:
	var beat := DialogBeat.new()
	beat.timeline = DialogicTimeline.new()
	game.scenario_manager.current_dialog_beats.append(beat)
	assert_bool(_mentions(BoardLint.Severity.DEGRADES, "no lines in it")).is_true()
	# Non-vacuous twin: give it a line and the finding goes.
	beat.timeline.from_text("torv: Something to say.")
	assert_bool(_mentions(BoardLint.Severity.DEGRADES, "no lines in it")).is_false()


# THE FALSE POSITIVE THIS CHECK NEARLY SHIPPED WITH: read_timeline reports no lines for a
# timeline it merely cannot WRITE BACK, so an ungated emptiness read calls every richly-authored
# timeline in the project silent.
func test_a_richly_authored_timeline_is_not_called_empty() -> void:
	var beat := DialogBeat.new()
	beat.timeline = DialogicTimeline.new()
	beat.timeline.from_text("torv: A line.\nlabel somewhere")
	game.scenario_manager.current_dialog_beats.append(beat)
	assert_bool(_mentions(BoardLint.Severity.DEGRADES, "no lines in it")).is_false()


# A briefing plays when the pre-mission phase opens (#882), so on a board that opens none -- the
# Pre-mission screen box unticked (#46) -- it never plays.
func test_a_briefing_on_a_board_with_no_pre_mission_screen_degrades() -> void:
	var rosters: Array[String] = RosterCatalog.saved_rosters()
	if rosters.is_empty():
		fail("precondition: no roster is shipped, so a board with a phase cannot be authored here")
		return
	var beat := DialogBeat.new()
	beat.trigger = DialogBeat.Trigger.PRE_MISSION_START
	beat.timeline = DialogicTimeline.new()
	beat.timeline.from_text("torv: A line.")
	game.scenario_manager.current_dialog_beats.append(beat)
	game.scenario_manager.current_roster = rosters[0]
	game.scenario_manager.current_offers_pre_mission = false
	_assert_reports(BoardLint.Severity.DEGRADES, "never plays")
	# Non-vacuous twin: tick the box and the finding goes.
	game.scenario_manager.current_offers_pre_mission = true
	_assert_silent(BoardLint.Severity.DEGRADES, "never plays")


func test_a_step_naming_an_absent_unit_blocks() -> void:
	var step := TutorialStep.new()
	step.unit_name = "Torv"
	step.text = "Select Torv."
	game.scenario_manager.current_tutorial_steps.append(step)
	assert_bool(_mentions(BoardLint.Severity.BLOCKS, "Torv")).is_true()
	# Non-vacuous twin: put a Torv on the board and the finding goes.
	var torv_data := H.make_unit_data({}, Team.Faction.PLAYER)
	torv_data.display_name = "Torv"
	assert_object(game.spawn_unit(torv_data, Vector2i(0, 0))).is_not_null()
	assert_bool(_mentions(BoardLint.Severity.BLOCKS, "Torv")).is_false()


func test_an_empty_unit_name_is_never_a_finding() -> void:
	var step := TutorialStep.new()
	step.unit_name = ""   # "any unit" is always satisfiable
	game.scenario_manager.current_tutorial_steps.append(step)
	assert_bool(_texts_at(BoardLint.Severity.BLOCKS).is_empty()).is_true()


func test_the_name_check_stays_quiet_past_the_opening_turn() -> void:
	# Dev call (#397): mid-battle, a named unit may legitimately be gone (dead, extracted), so an
	# ARMED battle past turn 1 stops asking. The un-armed authoring board above always asks.
	var step := TutorialStep.new()
	step.unit_name = "Torv"
	game.scenario_manager.current_tutorial_steps.append(step)
	game.scenario_director.mission_started()   # arms, and opens player turn 1 (#1361): still authored-time
	assert_bool(_mentions(BoardLint.Severity.BLOCKS, "Torv")).is_true()
	game.turn_manager.turn_started.emit(Team.Faction.PLAYER)   # turn 2: battle underway
	assert_bool(_mentions(BoardLint.Severity.BLOCKS, "Torv")).is_false()


# ==============================================================================
#  Content that only loaded because a reference was taken out of it (#608)
# ==============================================================================

# The one finding here that is not about the board's own authoring: it says the board is a DEGRADED
# copy of what was authored, which nothing else on screen would tell you. Driven through the real
# ContentRepair door rather than by poking its record, because the wire is what this pins -- the
# repair and the report were both correct in isolation while nothing connected them.
func test_a_board_holding_repaired_content_says_so() -> void:
	_spawn(Team.Faction.PLAYER, 0)
	var path := "user://__test_lint_degraded.tres"
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string('[gd_resource type="Resource" script_class="WeaponModData" format=3]\n\n'
		+ '[ext_resource type="Script" path="res://Classes/weapons/WeaponModData.gd" id="1_m"]\n'
		+ '[ext_resource type="Script" path="res://Classes/weapons/WeaponAttackData.gd" id="2_w"]\n'
		+ '[ext_resource type="Resource" path="res://Resources/WeaponAttacks/__test_gone.tres" id="3_g"]\n\n'
		+ '[resource]\nscript = ExtResource("1_m")\ndisplay_name = "Degraded"\n'
		+ 'granted_attacks = Array[ExtResource("2_w")]([ExtResource("3_g")])\n')
	f.close()
	assert_object(ContentRepair.load_tolerant(path)).override_failure_message(
		"precondition: the fixture did not load degraded, so the finding below proves nothing"
	).is_not_null()

	_assert_reports(BoardLint.Severity.DEGRADES, "__test_lint_degraded")

	# Non-vacuous twin: with nothing degraded the finding goes, so it is not simply always on.
	ContentRepair.forget(path)
	_assert_silent(BoardLint.Severity.DEGRADES, "__test_lint_degraded")
	DirAccess.remove_absolute(path)
