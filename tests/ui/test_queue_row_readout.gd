# What an action-queue ROW says, on the real game scene (#685).
#
# The redesign's whole premise is that four facts had been stacked into three 32px squares through
# `show_behind_parent` -- the state icons under the verb, the hp readout over it, the fired
# reaction's art under the target -- so every elemental consequence was drawn and invisible. These
# cases pin what replaced that, and each one is a rule rather than a look: nothing shares a slot,
# a channel that can go quiet can still speak, and the two colour channels stay on their own
# meanings.
#
# NO CASE ASSERTS WHAT A COLOUR IS. ElementPalette's seven are GameKnobs rows the dev drags, so a
# case pinning a hex would turn the suite red the first time he tuned one (the tuning razor,
# tests/README.md #8). Every colour assertion here compares against the palette's own answer.
#
# Fixture is tests/ui/test_queue_row_drag.gd's -- see tests/README.md -> Testing the game scene.
extends GdUnitTestSuite

const MAIN_SCENE := "res://Scenes/Main.tscn"
const H := preload("res://tests/support/squad_fixtures.gd")
const GRASS_SOURCE := 0
const GRASS_ATLAS := Vector2i(5, 0)

var _main: Node
var game: Node2D
var _wind_cache: Dictionary


func before_test() -> void:
	_wind_cache = WindRules._rules_by_kind.duplicate()
	_main = (load(MAIN_SCENE) as PackedScene).instantiate()
	_main.name = "Main"
	get_tree().root.add_child(_main)
	await await_idle_frame()
	game = _main.get_node("GameContainer/GameView/Game")
	game.scenario_manager.clear_board()
	game.game_state = game.GameState.IDLE
	for x in range(8):
		for y in range(4):
			game.grid.set_cell(Vector2i(x, y), GRASS_SOURCE, GRASS_ATLAS)
	await await_idle_frame()


func after_test() -> void:
	WindRules._rules_by_kind = _wind_cache
	get_tree().root.remove_child(_main)
	_main.free()
	await await_idle_frame()   # #93/#114: let the freed subtree settle before the orphan sample


# --- fixture -------------------------------------------------------------------------------------

func _spawn(faction: Team.Faction, cell: Vector2i) -> Unit:
	var unit: Unit = game.spawn_unit(H.make_unit_data({}, faction), cell)
	assert_object(unit).is_not_null()
	return unit


# An attacker whose main attack carries `element`, and a victim beside it. Queued through the real
# door (SquadManager.queue_action) so the panel is fed by the same resolve the game feeds it.
func _queue_elemental_attack(element: Elemental.Element, victim_states: Array[Elemental.State]) -> Unit:
	var attacker := _spawn(Team.Faction.PLAYER, Vector2i(1, 1))
	var victim := _spawn(Team.Faction.ENEMY, Vector2i(2, 1))
	for state in victim_states:
		victim.add_element_state(state)

	var weapon := H.make_weapon(4)
	(weapon.template.main_attack as WeaponAttackData).elemental_damage_type = element
	attacker.equipped_weapon = weapon

	game.squad_manager.active_squad = attacker.squad
	game.squad_manager.queue_action(attacker.squad, H.stamped_attack(attacker, victim))
	game.refresh_action_queue(attacker.squad)
	await await_idle_frame()
	return attacker


# Every ActionQueueRow the panel is showing, walked by TYPE -- the panel's nesting is not what
# these cases are about, and #592's lesson is that a path-based reach can read a hidden node.
func _rows() -> Array[ActionQueueRow]:
	var out: Array[ActionQueueRow] = []
	_collect(game.squad_action_queue_control, out)
	return out


func _collect(node: Node, out: Array[ActionQueueRow]) -> void:
	if node is ActionQueueRow:
		out.append(node as ActionQueueRow)
		return
	for child in node.get_children():
		_collect(child, out)


func _attack_row() -> ActionQueueRow:
	for row in _rows():
		if row.action is AttackAction:
			return row
	return null


# The pills on a row's consequence line, as (text, font colour) pairs.
func _consequence_entries(row: ActionQueueRow) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for pill in row.consequence.get_children():
		var label := _first_label(pill)
		if label != null:
			out.append({"text": label.text, "color": label.get_theme_color("font_color"),
					"tip": label.tooltip_text})
	return out


func _first_label(node: Node) -> Label:
	if node is Label:
		return node as Label
	for child in node.get_children():
		var hit := _first_label(child)
		if hit != null:
			return hit
	return null


func _texts(entries: Array[Dictionary]) -> Array[String]:
	var out: Array[String] = []
	for e in entries:
		out.append(String(e["text"]))
	return out


# ------------------------------------------------------------------------------------------------
#  1. Nothing shares a slot
# ------------------------------------------------------------------------------------------------

# THE defect this ticket exists to remove. The two slots that used to carry foreign passengers must
# now be empty, and the line's own children must not overlap on screen.
#
# The ACTOR slot is the one declared exception: the leader's crown rides behind the sprite, and the
# two together answer ONE question ("what is this unit") rather than two facts sharing a square --
# so this case asks about the icon and the target, which carried the hp readout and the reaction art.
func test_no_row_element_is_drawn_on_top_of_another() -> void:
	await _queue_elemental_attack(Elemental.Element.WATER, [])
	var row := _attack_row()
	assert_object(row).is_not_null()

	assert_int(row.action_icon.get_child_count()) \
		.override_failure_message("the action icon is carrying a passenger again — that slot held the hp readout AND the state icons before #685") \
		.is_equal(0)
	assert_int(row.target_texture.get_child_count()) \
		.override_failure_message("the target sprite is carrying a passenger again — that slot held the fired reaction's art before #685") \
		.is_equal(0)

	var line: Array[Control] = []
	for child in row.actor_texture.get_parent().get_children():
		var control := child as Control
		if control != null and control.visible:
			line.append(control)
	for i in line.size():
		for j in range(i + 1, line.size()):
			var a := line[i].get_global_rect()
			var b := line[j].get_global_rect()
			assert_bool(a.intersects(b)) \
				.override_failure_message("%s and %s overlap on the row's line (%s vs %s)"
					% [line[i].name, line[j].name, a, b]) \
				.is_false()


# ------------------------------------------------------------------------------------------------
#  2. The chip can speak
# ------------------------------------------------------------------------------------------------

# A channel whose failure mode is SILENCE needs a case proving it can talk: a chip that never
# renders and a chip whose tooltip is empty look identical in a screenshot.
func test_a_state_the_hit_applies_becomes_a_chip_that_explains_itself() -> void:
	await _queue_elemental_attack(Elemental.Element.WATER, [])
	var row := _attack_row()
	assert_object(row).is_not_null()
	assert_bool(row.consequence.visible) \
		.override_failure_message("a hit that applies WET drew no consequence line at all") \
		.is_true()

	var entries := _consequence_entries(row)
	assert_array(_texts(entries)) \
		.override_failure_message("expected a WET chip, got %s" % [_texts(entries)]) \
		.contains([Elemental.state_display_name(Elemental.State.WET)])

	for e in entries:
		if String(e["text"]) == Elemental.state_display_name(Elemental.State.WET):
			assert_str(String(e["tip"])) \
				.override_failure_message("the WET chip has no hover readout — the tooltip doctrine is what keeps the elemental table off the player's memory") \
				.is_not_empty()
			assert_that(e["color"]).is_equal(
					QueueStyle.state_ink(Elemental.State.WET))


# A status lands on the unit RECEIVING it, so its chip sits AFTER the target sprite and before the
# damage — in the gap the line already had. Round 2 put it on a second line under the target, which
# the dev then read as wasted height; either way the rule is the same one, and it is not a layout
# preference: a chip beside the ATTACKER is a lie about who is wet.
func test_a_status_chip_sits_between_the_target_and_the_damage() -> void:
	await _queue_elemental_attack(Elemental.Element.WATER, [])
	var row := _attack_row()
	assert_object(row).is_not_null()
	assert_int(row.consequence.get_child_count()) \
		.override_failure_message("the hit applied WET and no chip was built").is_greater(0)

	var chip: Control = row.consequence.get_child(0)
	var chip_left := chip.get_global_rect().position.x
	var target_right := row.target_texture.get_global_rect().end.x
	var readout_left := row.readout_card.get_global_rect().position.x
	assert_float(chip_left) \
		.override_failure_message("the status chip starts at %.0f, before the target sprite ends at %.0f — it reads as the ATTACKER's status, not the receiver's"
			% [chip_left, target_right]) \
		.is_greater_equal(target_right)
	assert_float(chip.get_global_rect().end.x) \
		.override_failure_message("the status chip runs to %.0f, past the damage readout at %.0f"
			% [chip.get_global_rect().end.x, readout_left]) \
		.is_less_equal(readout_left)


# A hit with SEVERAL consequences wraps its chips rather than clipping or pushing the cancel X off
# the panel. The wrap is the graceful half of putting the chips in the line at all: the row buys a
# second line only when it genuinely needs one, and never loses a word.
func test_a_crowded_row_wraps_its_chips_instead_of_overflowing() -> void:
	var states: Array[Elemental.State] = [Elemental.State.WET]
	await _queue_elemental_attack(Elemental.Element.ICE, states)   # deep chill: a state AND a combo
	var row := _attack_row()
	assert_object(row).is_not_null()
	assert_int(row.consequence.get_child_count()) \
		.override_failure_message("this hit produced %d chips, so it is not the crowded case it claims to be"
			% row.consequence.get_child_count()) \
		.is_greater(1)

	# MEASURED AGAINST THE DOCK, not the section -- see test_the_widest_row_still_fits_inside_its_section.
	# This case's own blind spot was separate and worse: an HFlowContainer's minimum width is its
	# WIDEST CHILD, so wrapping only ever happens BETWEEN chips and a crowd of SHORT ones can never
	# trip it. The single over-wide chip is what broke the dock, and tests/ui/test_queue_badge_widths.gd
	# is the law that covers it; this case keeps the crowd half.
	var dock: Control = game.squad_action_queue_control.background_panel
	assert_float(row.get_global_rect().end.x) \
		.override_failure_message("the row reaches %.0f and the dock ends at %.0f -- the chips are pushing the row out of the panel instead of wrapping"
			% [row.get_global_rect().end.x, dock.get_global_rect().end.x]) \
		.is_less_equal(dock.get_global_rect().end.x)


# The chips take the slack the line already had, so a hit with one consequence must NOT cost a
# second visual line -- that is the whole of what round 3 bought back.
func test_one_status_does_not_grow_the_row() -> void:
	var plain := _spawn(Team.Faction.PLAYER, Vector2i(1, 3))
	var move := MoveAction.new()
	move.init(plain, [plain.movement.cell, plain.movement.cell + Vector2i(1, 0)], null)
	plain.squad._queue_action(move)
	game.refresh_action_queue(plain.squad)
	await await_idle_frame()
	var bare_height := _rows()[0].size.y

	await _queue_elemental_attack(Elemental.Element.WATER, [])
	var row := _attack_row()
	assert_object(row).is_not_null()
	assert_int(row.consequence.get_child_count()).is_greater(0)
	assert_float(row.size.y) \
		.override_failure_message("a row with one status is %.0fpx tall against a bare row's %.0f — the chip wrapped to its own line instead of taking the slack"
			% [row.size.y, bare_height]) \
		.is_equal_approx(bare_height, 1.0)


# The row's own header claims the X keeps its slot on every row so content stays aligned, and the
# readout CARD nearly broke that: the card carried the line's horizontal expand, so a MOVE row --
# which has no number and hides it -- packed the X in tight against the target sprite. The Consequence
# container holds the expand now, present whether or not it has chips, and this is what says so.
func test_the_cancel_x_holds_the_right_edge_on_a_row_with_no_number() -> void:
	var attacker := await _queue_elemental_attack(Elemental.Element.WATER, [])
	var walker := _spawn(Team.Faction.PLAYER, Vector2i(1, 3))
	var move := MoveAction.new()
	move.init(walker, [walker.movement.cell, walker.movement.cell + Vector2i(1, 0)], null)
	attacker.squad._queue_action(move)
	game.refresh_action_queue(attacker.squad)
	await await_idle_frame()

	var with_number: ActionQueueRow = null
	var without: ActionQueueRow = null
	for row in _rows():
		if row.readout_card.visible:
			with_number = row
		else:
			without = row
	assert_object(with_number).override_failure_message(
			"no row showed a readout card, so there is nothing to compare against").is_not_null()
	assert_object(without).override_failure_message(
			"every row showed a readout card, so the hidden-card case is untested").is_not_null()

	assert_float(without.cancel_button.get_global_rect().end.x) \
		.override_failure_message("the X on a numberless row sits at %.0f while a numbered row's is at %.0f — hiding the readout card let the line collapse"
			% [without.cancel_button.get_global_rect().end.x, with_number.cancel_button.get_global_rect().end.x]) \
		.is_equal_approx(with_number.cancel_button.get_global_rect().end.x, 1.0)


# The dock is 465px tall and a section used to start scrolling at 160 of it. A queue that fits must
# show no scrollbar at all -- "if there is space available, we shouldn't be using scrollbars".
func test_a_queue_that_fits_the_dock_scrolls_nothing() -> void:
	await _queue_elemental_attack(Elemental.Element.WATER, [])
	var panel = game.squad_action_queue_control
	var outer: ScrollContainer = panel.sections_box.get_parent()
	assert_object(outer).is_not_null()
	# Non-vacuity: with nothing rendered, "no section scrolls" and "the content fits" are both
	# trivially true and the case could never fail.
	assert_int(_rows().size()).override_failure_message(
			"nothing rendered, so this case cannot see what it claims to").is_greater(0)
	assert_float(outer.size.y).override_failure_message(
			"the dock has no measured height, so 'it fits' means nothing").is_greater(0.0)

	var scrolls: Array[ScrollContainer] = []
	_collect_scrolls(panel.sections_box, scrolls)
	assert_int(scrolls.size()) \
		.override_failure_message("a section owns its own ScrollContainer again — a section that scrolls before the dock is full is what #685 round 2 removed") \
		.is_equal(0)

	assert_float(panel.sections_box.get_combined_minimum_size().y) \
		.override_failure_message("this small a queue does not fit the dock (%.0f needed, %.0f available), so the case cannot see what it claims to"
			% [panel.sections_box.get_combined_minimum_size().y, outer.size.y]) \
		.is_less_equal(outer.size.y)


func _collect_scrolls(node: Node, out: Array[ScrollContainer]) -> void:
	for child in node.get_children():
		var scroll := child as ScrollContainer
		if scroll != null:
			out.append(scroll)
		_collect_scrolls(child, out)


# A SPLIT (#367): a blow the forecast says knocks someone out of a squad wears the chip on ITS row,
# in the tether's ink, with the names on hover. The ink is compared against the row's own answer
# rather than a hex -- TETHER_COLOR is a knob the dev drags.
func test_a_forecast_split_wears_the_tether_ink_on_the_row_that_causes_it() -> void:
	var lead := _named(Team.Faction.ENEMY, Vector2i(1, 1), "Lead", {Stats.Stat.LDR: 10})
	var stray := _named(Team.Faction.ENEMY, Vector2i(4, 1), "Stray", {})
	game.squad_manager.join_squad(stray, lead.squad)
	var hero := _spawn(Team.Faction.PLAYER, Vector2i(3, 1))
	var weapon := H.make_weapon(3)
	(weapon.template.main_attack as WeaponAttackData).knockback = 2
	hero.equipped_weapon = weapon
	game.squad_manager.active_squad = hero.squad
	game.squad_manager.queue_action(hero.squad, H.stamped_attack(hero, stray))
	game.refresh_action_queue(hero.squad)
	await await_idle_frame()

	var split := _entry(_attack_row(), ActionQueueRow.BADGE_SPLIT)
	assert_bool(split.is_empty()).override_failure_message(
			"a shove out of range queued and its row says nothing about the Split — got %s"
			% [_texts(_consequence_entries(_attack_row()))]).is_false()
	assert_that(split["color"]).is_equal(ActionQueueRow.split_ink())
	assert_str(String(split["tip"])).contains("Stray")


# Two leave on one blow -- the downed leader and the member its successor cannot reach -- so the
# chip counts, and the hover names both.
func test_one_blow_that_splits_two_says_so() -> void:
	var lead := _named(Team.Faction.ENEMY, Vector2i(4, 1), "Lead", {Stats.Stat.LDR: 10})
	var heir := _named(Team.Faction.ENEMY, Vector2i(6, 1), "Heir", {Stats.Stat.LDR: 4})
	var far := _named(Team.Faction.ENEMY, Vector2i(1, 1), "Far", {})
	game.squad_manager.join_squad(heir, lead.squad)
	game.squad_manager.join_squad(far, lead.squad)
	var hero := _spawn(Team.Faction.PLAYER, Vector2i(4, 2))
	hero.equipped_weapon = H.make_weapon(3)
	game.squad_manager.active_squad = hero.squad
	game.squad_manager.queue_action(hero.squad, H.stamped_attack(hero, lead))
	game.refresh_action_queue(hero.squad)
	await await_idle_frame()
	# Exactly what the blow deals, so it lands a down rather than a kill (test_downed_ejection's reason).
	lead.set_current_hp((_attack_row().action as AttackAction).resolved_outcome().damage)
	game.refresh_action_queue(hero.squad)
	await await_idle_frame()

	var split := _entry(_attack_row(), ActionQueueRow.BADGE_SPLITS % 2)
	assert_bool(split.is_empty()).override_failure_message(
			"a downed leader whose successor strands a member does not say Split 2 — got %s"
			% [_texts(_consequence_entries(_attack_row()))]).is_false()
	assert_str(String(split["tip"])).contains("Lead").contains("Far")


func _named(faction: Team.Faction, cell: Vector2i, display_name: String, stats: Dictionary) -> Unit:
	var data := H.make_unit_data(stats, faction)
	data.display_name = display_name
	var unit: Unit = game.spawn_unit(data, cell)
	assert_object(unit).is_not_null()
	return unit


func _entry(row: ActionQueueRow, text: String) -> Dictionary:
	assert_object(row).override_failure_message("fixture: no attack row is showing").is_not_null()
	for e in _consequence_entries(row):
		if String(e["text"]) == text:
			return e
	return {}


# A consequence the WORLD caused -- "Insulated!" here, and "Fell 2!" / "Drowning!" / "Into the void!"
# on the same path -- must not wear the rail's structural grey. That value is chosen to DISAPPEAR,
# which is exactly wrong for text: the dev read it off the screen as grey on grey (2026-09-03).
#
# Asserts the DEFECT, not a hue: EVENT_TINT is a knob he drags, so a pinned colour would red the
# first time he tuned it. What cannot come back is it being the neutral, or vanishing into the row.
func test_a_world_event_pill_is_readable_against_the_row() -> void:
	var insulated := _spawn_insulated_to(Elemental.Element.SHOCK, Vector2i(2, 1))
	var attacker := _spawn(Team.Faction.PLAYER, Vector2i(1, 1))
	var weapon := H.make_weapon(4)
	(weapon.template.main_attack as WeaponAttackData).elemental_damage_type = Elemental.Element.SHOCK
	attacker.equipped_weapon = weapon
	game.squad_manager.active_squad = attacker.squad
	game.squad_manager.queue_action(attacker.squad, H.stamped_attack(attacker, insulated))
	game.refresh_action_queue(attacker.squad)
	await await_idle_frame()

	var row := _attack_row()
	assert_object(row).is_not_null()
	var entries := _consequence_entries(row)
	# THE BADGE is what the row prints; the dramatic word moved to the tooltip (2026-09-04), because
	# a pill sized for the board's floating text does not fit this line. Both halves are asserted --
	# a badge with no tooltip would have lost the wording rather than relocated it.
	assert_array(_texts(entries)) \
		.override_failure_message("the hit was fully insulated and the row said nothing about it — got %s"
			% [_texts(entries)]) \
		.contains([ActionQueueRow.BADGE_INSULATED])

	for e in entries:
		if String(e["text"]) != ActionQueueRow.BADGE_INSULATED:
			continue
		assert_str(String(e["tip"])) \
			.override_failure_message("the badge shortened the word and dropped it: the dramatic wording has to survive on hover") \
			.contains(PlanResolver.INSULATED_POPUP)
		var tint: Color = e["color"]
		assert_that(tint) \
			.override_failure_message("the world-event pill is wearing the rail's off-state grey again — it is chosen to disappear, and text in it is grey on grey") \
			.is_not_equal(QueueStyle.ink(QueueStyle.Role.RAIL_NEUTRAL))
		# A generous floor: every readable choice clears it by miles, and only a near-row-coloured
		# one trips it, which is the bug itself coming back.
		var contrast: float = absf(_luma(tint) - _luma(QueueStyle.ink(QueueStyle.Role.ROW_BG)))
		assert_float(contrast) \
			.override_failure_message("the world-event pill sits at luma %.2f against a row at %.2f — that is the grey-on-grey the dev reported"
				% [_luma(tint), _luma(QueueStyle.ink(QueueStyle.Role.ROW_BG))]) \
			.is_greater(0.25)


func _luma(c: Color) -> float:
	return 0.2126 * c.r + 0.7152 * c.g + 0.0722 * c.b


# #120: a shove the target's weight holds outright draws no trail, so the row's badge is the queue's
# WHOLE account of it (Law #2) -- a held shove that said nothing would read as a shove that never existed.
func test_a_shove_the_targets_weight_holds_says_so_on_the_row() -> void:
	var heavy := _spawn(Team.Faction.ENEMY, Vector2i(2, 1))
	var ballast := Item.new()
	ballast.weight = Stats.WEIGHT_BAND_2
	assert_bool(heavy.add_item(ballast)).is_true()
	var attacker := _spawn(Team.Faction.PLAYER, Vector2i(1, 1))
	var weapon := H.make_weapon(4)
	(weapon.template.main_attack as WeaponAttackData).knockback = 2
	attacker.equipped_weapon = weapon
	game.squad_manager.active_squad = attacker.squad
	game.squad_manager.queue_action(attacker.squad, H.stamped_attack(attacker, heavy))
	game.refresh_action_queue(attacker.squad)
	await await_idle_frame()

	var badge := ActionQueueRow.BADGE_HELD % 2
	var entry := _entry(_attack_row(), badge)
	assert_bool(entry.is_empty()).override_failure_message(
		"the shove was held and the row said nothing about it -- got %s"
		% [_texts(_consequence_entries(_attack_row()))]).is_false()
	if not entry.is_empty():
		assert_str(String(entry["tip"])).contains(PlanResolver.HELD_POPUP % 2)


# #1779: a shove that brings a body out of the water says so on its row, beside the drown's own mark.
func test_a_shove_out_of_the_water_says_so_on_the_row() -> void:
	var swimmer := _spawn(Team.Faction.ENEMY, Vector2i(2, 1))
	var attacker := _spawn(Team.Faction.PLAYER, Vector2i(1, 1))
	var weapon := H.make_weapon(1)
	(weapon.template.main_attack as WeaponAttackData).knockback = 1
	attacker.equipped_weapon = weapon
	swimmer.go_under()
	game.squad_manager.active_squad = attacker.squad
	game.squad_manager.queue_action(attacker.squad, H.stamped_attack(attacker, swimmer))
	game.refresh_action_queue(attacker.squad)
	await await_idle_frame()

	var entry := _entry(_attack_row(), ActionQueueRow.BADGE_ASHORE)
	assert_bool(entry.is_empty()).override_failure_message(
		"the shove brings the unit ashore and the row says nothing -- got %s"
		% [_texts(_consequence_entries(_attack_row()))]).is_false()
	if not entry.is_empty():
		assert_str(String(entry["tip"])).contains(PlanResolver.ASHORE_POPUP)


# #1186: the BOARD marks a shove held outright too -- the hold icon under the target, from the same
# refresh that badges the row, so the board and the queue cannot disagree about it (Law #2).
func test_a_shove_the_targets_weight_holds_is_marked_under_it_on_the_board() -> void:
	var heavy: Unit = await _held_shove_fixture(Stats.WEIGHT_BAND_2)
	assert_array(_held_mark_cells()).override_failure_message(
		"the held shove left no mark under its target").is_equal([Vector2i(2, 1)])
	assert_bool(heavy.visuals.projected).override_failure_message(
		"a unit that stays put was hidden behind a ghost").is_false()
	assert_bool(_entry(_attack_row(), ActionQueueRow.BADGE_HELD % 2).is_empty()).override_failure_message(
		"the board marked a hold the row does not report").is_false()


# Held in PART, the shove still moves its target, and its shorter trail already says so: no mark.
func test_a_partly_held_shove_draws_its_trail_and_no_mark() -> void:
	await _held_shove_fixture(Stats.WEIGHT_BAND_1)
	assert_bool(game.overlay_manager.knockback_preview_sprites.is_empty()).override_failure_message(
		"the shortened shove drew nothing, so the case measures nothing").is_false()
	assert_array(_held_mark_cells()).is_empty()


# #1660: a shove the wind lengthened says by how much, its sentence on hover.
func test_a_shove_the_wind_carries_says_so_on_the_row() -> void:
	await _wind_shove_fixture(Vector2i(1, 1))
	var entry := _entry(_attack_row(), ActionQueueRow.BADGE_WIND % 1)
	assert_bool(entry.is_empty()).override_failure_message(
		"the wind carried the shove and the row said nothing about it -- got %s"
		% [_texts(_consequence_entries(_attack_row()))]).is_false()
	if not entry.is_empty():
		assert_str(String(entry["tip"])).is_equal(UiText.wrap(OutcomeFacts.wind_line(1)))


# Against the wind the one-tile shove is cut to nothing, so it draws no trail and the chip is the
# row's whole account of why (Law #2).
func test_a_shove_the_wind_cancels_still_says_why() -> void:
	await _wind_shove_fixture(Vector2i(3, 1))
	assert_bool(game.overlay_manager.knockback_preview_sprites.is_empty()).override_failure_message(
		"a shove the wind cut to nothing still drew a trail").is_true()
	var entry := _entry(_attack_row(), ActionQueueRow.BADGE_WIND % -1)
	assert_bool(entry.is_empty()).override_failure_message(
		"the wind cancelled the shove and the row said nothing about it -- got %s"
		% [_texts(_consequence_entries(_attack_row()))]).is_false()
	if not entry.is_empty():
		assert_str(String(entry["tip"])).is_equal(UiText.wrap(OutcomeFacts.wind_line(-1)))


# Across the wind a shove keeps its length, and the row has nothing to say about the wind.
func test_a_shove_across_the_wind_wears_no_wind_chip() -> void:
	await _wind_shove_fixture(Vector2i(2, 0))
	assert_bool(game.overlay_manager.knockback_preview_sprites.is_empty()).override_failure_message(
		"the cross-wind shove drew nothing, so the case measures nothing").is_false()
	for e in _consequence_entries(_attack_row()):
		assert_str(String(e["text"])).override_failure_message(
			"a shove across the wind still wears a wind chip").does_not_start_with("Wind")


# A one-tile shove into an enemy at (2,1) from `from`, under a Gale toward east whose rules lean a shove
# by 1 (written here, never read off its file), queued and refreshed through the real door.
func _wind_shove_fixture(from: Vector2i) -> void:
	var rules := WindRules.new()
	rules.shove = 1
	WindRules._rules_by_kind[Wind.Kind.GALE] = rules
	game.scenario_manager.current_wind = Wind.Kind.GALE
	game.scenario_manager.current_wind_direction = Wind.Direction.EAST
	var victim := _spawn(Team.Faction.ENEMY, Vector2i(2, 1))
	var attacker := _spawn(Team.Faction.PLAYER, from)
	var weapon := H.make_weapon(4)
	(weapon.template.main_attack as WeaponAttackData).knockback = 1
	attacker.equipped_weapon = weapon
	game.squad_manager.active_squad = attacker.squad
	game.squad_manager.queue_action(attacker.squad, H.stamped_attack(attacker, victim))
	game.refresh_action_queue(attacker.squad)
	await await_idle_frame()


# A two-tile shove from (1,1) into an enemy at (2,1) weighed to exactly `weight`, queued and refreshed
# through the real door.
func _held_shove_fixture(weight: int) -> Unit:
	var heavy := _spawn(Team.Faction.ENEMY, Vector2i(2, 1))
	var ballast := Item.new()
	ballast.weight = weight - heavy.get_weight()
	assert_bool(heavy.add_item(ballast)).is_true()
	assert_int(heavy.get_weight()).is_equal(weight)
	var attacker := _spawn(Team.Faction.PLAYER, Vector2i(1, 1))
	var weapon := H.make_weapon(4)
	(weapon.template.main_attack as WeaponAttackData).knockback = 2
	attacker.equipped_weapon = weapon
	game.squad_manager.active_squad = attacker.squad
	game.squad_manager.queue_action(attacker.squad, H.stamped_attack(attacker, heavy))
	game.refresh_action_queue(attacker.squad)
	await await_idle_frame()
	return heavy


func _held_mark_cells() -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	for node: Node2D in game.overlay_manager.knockback_preview_sprites:
		var sprite := node as Sprite2D
		if sprite != null and sprite.texture == OverlayManager.PATH_HELD:
			cells.append(game.grid.local_to_map(game.grid.to_local(sprite.global_position)))
	return cells


# A unit that shrugs off `element` entirely, so the resolver records its INSULATED popup — the one
# world-event pill reachable without a shove, a cliff or deep water.
func _spawn_insulated_to(element: Elemental.Element, cell: Vector2i) -> Unit:
	var data := H.make_unit_data({}, Team.Faction.ENEMY)
	var ability := AbilityData.new()
	ability.id = Abilities.INSULATION[element]
	ability.display_name = "Insulated"
	var abilities: Array[AbilityData] = [ability]
	data.innate_abilities = abilities
	var unit: Unit = game.spawn_unit(data, cell)
	assert_object(unit).is_not_null()
	assert_bool(unit.is_immune_to(element)) \
		.override_failure_message("the fixture unit is not actually insulated, so this case cannot see what it claims to") \
		.is_true()
	return unit


# ------------------------------------------------------------------------------------------------
#  3. A fired combo says its authored word
# ------------------------------------------------------------------------------------------------

# The reaction's `popup` has existed since the elemental system was built and the queue has never
# shown it. Read off the live catalog rather than typed here — the content razor: the dev may
# re-word "Electrocuted!" without turning this red.
func test_a_fired_combo_says_its_own_word_in_its_element_colour() -> void:
	var combo := _first_combo()
	if combo == null:
		# Not a skip in disguise: it says the authored catalog no longer contains a combo at all,
		# which is a content fact worth surfacing rather than passing over.
		assert_object(combo).override_failure_message(
				"no authored reaction requires a state — this case has nothing to exercise").is_not_null()
		return

	var victim_states: Array[Elemental.State] = [combo.required_state]
	await _queue_elemental_attack(combo.incoming_element, victim_states)
	var row := _attack_row()
	assert_object(row).is_not_null()

	var entries := _consequence_entries(row)
	assert_array(_texts(entries)) \
		.override_failure_message("the fired combo never said its word — got %s" % [_texts(entries)]) \
		.contains([combo.badge_name()])

	for e in entries:
		if String(e["text"]) == combo.badge_name():
			assert_that(e["color"]).is_equal(
					QueueStyle.element_ink(combo.incoming_element))
			assert_str(String(e["tip"])) \
				.override_failure_message("the combo's word has no hover explanation") \
				.is_not_empty()


func _first_combo() -> ElementalReaction:
	for reaction in ReactionCatalog.get_all():
		if reaction.is_combo() and reaction.popup != "":
			return reaction
	return null


# ------------------------------------------------------------------------------------------------
#  4. A SETUP is a chip, not a line
# ------------------------------------------------------------------------------------------------

# The split-by-weight ruling, pinned against the obvious future edit of "just show every popup".
# water_sets_wet carries the popup "Wet" AND deposits the WET state; showing both says one fact
# twice, which is the noise the split exists to prevent.
func test_a_setup_reaction_is_said_once_by_its_chip_and_not_again_as_a_line() -> void:
	var setup := _first_setup()
	if setup == null:
		assert_object(setup).override_failure_message(
				"no authored reaction is a pure setup — this case has nothing to exercise").is_not_null()
		return

	var none: Array[Elemental.State] = []
	await _queue_elemental_attack(setup.incoming_element, none)
	var row := _attack_row()
	assert_object(row).is_not_null()

	var occurrences := 0
	for text in _texts(_consequence_entries(row)):
		if text == setup.badge_name():
			occurrences += 1
	assert_int(occurrences) \
		.override_failure_message("the setup's word '%s' was drawn as a line beside the chip that already says it — entries were %s"
			% [setup.badge_name(), _texts(_consequence_entries(row))]) \
		.is_equal(0)


func _first_setup() -> ElementalReaction:
	for reaction in ReactionCatalog.get_all():
		if not reaction.is_combo() and reaction.popup != "" and not reaction.add_states.is_empty():
			return reaction
	return null


# ------------------------------------------------------------------------------------------------
#  5. The rail reads the RESOLVED element
# ------------------------------------------------------------------------------------------------

# Off the recorded outcome, never the authored attack: `ResolvedOutcome.elements` is post-insulation,
# so a hit the target shrugged off must wear no rail. Falsified by deleting the resolver's
# `outcome.elements` assignment, which leaves every rail neutral.
func test_the_rail_wears_the_element_that_reached_the_target() -> void:
	await _queue_elemental_attack(Elemental.Element.FIRE, [])
	var row := _attack_row()
	assert_object(row).is_not_null()

	var outcome := row.action.resolved_outcome()
	assert_object(outcome).is_not_null()
	assert_array(outcome.elements) \
		.override_failure_message("the resolve recorded no surviving elements, so the rail has nothing to read") \
		.is_not_empty()
	assert_that(row.rail.color).is_equal(
			QueueStyle.element_ink(outcome.elements[0]))


# A MOVE carries no element and must not borrow one.
func test_a_row_with_no_element_wears_the_neutral_rail() -> void:
	var walker := _spawn(Team.Faction.PLAYER, Vector2i(1, 2))
	var move := MoveAction.new()
	move.init(walker, [walker.movement.cell, walker.movement.cell + Vector2i(1, 0)], null)
	game.squad_manager.active_squad = walker.squad
	walker.squad._queue_action(move)
	game.refresh_action_queue(walker.squad)
	await await_idle_frame()

	var rows := _rows()
	assert_int(rows.size()).is_greater(0)
	assert_that(rows[0].rail.color).is_equal(QueueStyle.ink(QueueStyle.Role.RAIL_NEUTRAL))


# ------------------------------------------------------------------------------------------------
#  6. Colour coverage
# ------------------------------------------------------------------------------------------------

# A new element or state must not ship as a black chip. Pure statics, no scene needed.
func test_every_element_and_state_resolves_to_a_colour() -> void:
	for element: Elemental.Element in Elemental.Element.values():
		if element == Elemental.Element.NONE:
			continue
		assert_that(ElementPalette.color_for_element(element)) \
			.override_failure_message("%s falls through to the neutral rail — add it to ElementPalette"
				% Elemental.display_name(element)) \
			.is_not_equal(ElementPalette.NEUTRAL)
	for state: Elemental.State in Elemental.State.values():
		if state == Elemental.State.NONE:
			continue
		assert_that(ElementPalette.color_for_state(state)) \
			.override_failure_message("%s falls through to the neutral chip — add it to ElementPalette"
				% Elemental.state_display_name(state)) \
			.is_not_equal(ElementPalette.NEUTRAL)


# ------------------------------------------------------------------------------------------------
#  7. The row fits the panel it is drawn in
# ------------------------------------------------------------------------------------------------

# THE clipping guard, and the reason it is measured rather than eyeballed: the panel's width was
# chosen by arithmetic over the container chain, and arithmetic is exactly what goes stale when a
# slot is added. Driven with a 3-digit readout and a populated consequence line -- the widest row
# the panel can be asked to draw -- against the width its section actually leaves.
func test_the_widest_row_still_fits_inside_its_section() -> void:
	# Built imperatively, not with a ternary: a Variant ternary yields an untyped Array and the
	# typed assignment fails at RUNTIME (feedback_gdscript_ternary_inference).
	var combo := _first_combo()
	var states: Array[Elemental.State] = []
	var element := Elemental.Element.WATER
	if combo != null:
		states.append(combo.required_state)
		element = combo.incoming_element
	var attacker := await _queue_elemental_attack(element, states)
	# Push the readout to three digits on both sides, the widest form it has.
	var row := _attack_row()
	assert_object(row).is_not_null()
	row.readout.text = "100->128"
	await await_idle_frame()

	# MEASURED AGAINST THE DOCK, not the section. BackgroundPanel is anchored in the .tscn and is the
	# one width here that does not move; a section GROWS to whatever its row demands, so the earlier
	# form of this assertion could not fail (reported 2026-09-04).
	var dock: Control = game.squad_action_queue_control.background_panel
	assert_float(row.get_global_rect().end.x) \
		.override_failure_message("the widest row reaches %.0f and the dock ends at %.0f -- the panel's width no longer covers its slots"
			% [row.get_global_rect().end.x, dock.get_global_rect().end.x]) \
		.is_less_equal(dock.get_global_rect().end.x)
	assert_object(attacker).is_not_null()


# --- the damage number explains itself (#424) ---
#
# The kind the hit delivered and what the target's DEF did with it, on the number's own hover.
# Read off the LABEL the player hovers, not off damage_tip() alone: a tip that is composed and never
# assigned is the transparent-surface failure (#506), and the label's default mouse filter would make
# it dead text even when assigned.

func test_the_damage_number_says_what_kind_it_delivered() -> void:
	var no_states: Array[Elemental.State] = []
	await _queue_elemental_attack(Elemental.Element.NONE, no_states)
	var row := _attack_row()
	assert_object(row).is_not_null()

	assert_str(row.readout.tooltip_text).contains("Blunt damage")   # the fixture main's kind is the zero
	assert_int(row.readout.mouse_filter).is_not_equal(Control.MOUSE_FILTER_IGNORE)


func test_the_damage_number_says_when_armor_does_not_cover_the_kind() -> void:
	var attacker := _spawn(Team.Faction.PLAYER, Vector2i(1, 1))
	var victim := _spawn(Team.Faction.ENEMY, Vector2i(2, 1))
	var plate := ArmorData.new()
	plate.display_name = "Fencing Jacket"
	plate.flat_def = 3
	plate.covered_kinds = [AttackData.Kind.SLASH]   # the swing below is BLUNT
	victim.worn_armor = plate
	attacker.equipped_weapon = H.make_weapon(4)
	game.squad_manager.active_squad = attacker.squad
	game.squad_manager.queue_action(attacker.squad, H.stamped_attack(attacker, victim))
	game.refresh_action_queue(attacker.squad)
	await await_idle_frame()

	var row := _attack_row()
	assert_object(row).is_not_null()
	assert_str(row.readout.tooltip_text).contains("Fencing Jacket does not cover blunt")


func test_the_damage_number_names_the_def_it_subtracted() -> void:
	var attacker := _spawn(Team.Faction.PLAYER, Vector2i(1, 1))
	var victim := _spawn(Team.Faction.ENEMY, Vector2i(2, 1))
	var plate := ArmorData.new()
	plate.flat_def = 3
	victim.worn_armor = plate
	attacker.equipped_weapon = H.make_weapon(4)
	game.squad_manager.active_squad = attacker.squad
	game.squad_manager.queue_action(attacker.squad, H.stamped_attack(attacker, victim))
	game.refresh_action_queue(attacker.squad)
	await await_idle_frame()

	var row := _attack_row()
	var outcome := (row.action as AttackAction).resolved
	assert_int(outcome.mitigation).is_greater(0)   # premise: the jacket paid out
	assert_str(row.readout.tooltip_text).contains("DEF %d subtracted" % outcome.mitigation)


# --- ...and names what the board's air added (#1324) ---
#
# Through the real wire: the live store, game._board(), the resolve, the row. The recipe is a literal
# string, never an authored carving (tests/README.md #9), and the substance it draws is asked of the
# recipe rather than typed, so a change to what a Break needs never reds this.

func _air_carving(recipe: String) -> TransmutationData:
	var carving := TransmutationData.new()
	carving.display_name = "Air Test"
	carving.power = 5
	carving.targets = EquippableData.TargetMode.BOTH
	carving.recipe = recipe
	return carving


# Queue `carving` at a foe and redraw the panel; the attack's row.
func _queue_carving(carving: TransmutationData) -> ActionQueueRow:
	var attacker := _spawn(Team.Faction.PLAYER, Vector2i(1, 1))
	var victim := _spawn(Team.Faction.ENEMY, Vector2i(2, 1))
	var aura: Dictionary[Elemental.Element, int] = {}
	var affinity: Array[Elemental.Element] = []
	for e: Elemental.Element in carving.distinct_elements():
		aura[e] = 6
		affinity.append(e)
	attacker.unit_instance.aura = aura
	attacker.unit_instance.affinity = affinity
	var rune := RuneData.new()
	rune.size = RuneData.Size.LARGE
	assert_bool(rune.inscribe(carving)).override_failure_message("fixture carving failed to inscribe").is_true()
	attacker.equipped_weapon = rune
	game.squad_manager.active_squad = attacker.squad
	game.squad_manager.queue_action(attacker.squad, H.stamped_attack(attacker, victim))
	game.refresh_action_queue(attacker.squad)
	await await_idle_frame()
	var row := _attack_row()
	assert_object(row).override_failure_message("the carving was not queued").is_not_null()
	return row


# The weather moves the air too (#1324), through the same wire and nothing of its own: a Normal board
# under a weather whose rules move a substance the carving draws. Which weather moves what is authored,
# so the pairing is found off the files among literal recipes, never typed.
func test_the_damage_number_names_what_the_weather_added_to_the_air() -> void:
	var recipes: Array[String] = ["Break(F, A) + Push(F2)", "Break(A, W) + Bind(Q, W)", "Push(F)", "Bind(Q, Q)"]
	var sky := Weather.Kind.CLEAR
	var recipe := ""
	var id := ""
	for kind: Weather.Kind in Weather.Kind.values():
		for candidate: String in recipes:
			for drawn: String in _air_carving(candidate).parsed().drawn_from(Atmosphere.SUBSTANCES):
				if recipe == "" and Atmosphere.weather_moves(drawn, kind):
					sky = kind
					recipe = candidate
					id = drawn
	assert_str(recipe).override_failure_message(
		"fixture: no weather moves anything these recipes draw from the air").is_not_empty()
	if recipe == "":
		return
	game.scenario_manager.current_weather = sky
	var steps := Atmosphere.steps_of(id, game.scenario_manager.air_reading())
	assert_int(steps).override_failure_message("fixture: %s moves %s by less than a step"
			% [Weather.name_of(sky), id]).is_not_equal(0)

	var row: ActionQueueRow = await _queue_carving(_air_carving(recipe))
	if row == null:
		return
	assert_str(row.readout.tooltip_text).contains("%s %s: %+d" % ["Rich" if steps > 0 else "Thin",
			SubstanceCatalog.name_of(id).to_lower(), steps])


func test_the_damage_number_names_what_the_air_added() -> void:
	var carving := _air_carving("Break(F, A) + Push(F2)")
	var drawn: Array[String] = carving.parsed().drawn_from(Atmosphere.SUBSTANCES)
	assert_array(drawn).override_failure_message(
		"the fixture recipe draws nothing from the air, so the air cannot move it").is_not_empty()
	var id: String = drawn[0]

	var reading: Dictionary[String, int] = {}
	reading[id] = Atmosphere.normal_of(id) + 2 * Atmosphere.step_of(id)
	game.scenario_manager.current_atmosphere = reading
	var row: ActionQueueRow = await _queue_carving(carving)
	if row == null:
		return
	assert_str(row.readout.tooltip_text).contains(
		"Rich %s: +2" % SubstanceCatalog.name_of(id).to_lower())


# A heal has no damage kind, and it draws on the air too, so its number names the air and nothing else.
func test_a_hit_with_no_kind_still_names_the_air() -> void:
	var outcome := ResolvedOutcome.new()
	var id: String = Atmosphere.SUBSTANCES[0]
	outcome.air_steps[id] = -1
	var tip := ActionQueueRow.damage_tip(outcome)
	assert_str(tip).contains("Thin %s: -1" % SubstanceCatalog.name_of(id).to_lower())
	assert_str(tip).not_contains("damage")
	outcome.air_steps.clear()
	assert_str(ActionQueueRow.damage_tip(outcome)).override_failure_message(
		"a hit with no kind and no air should say nothing").is_empty()


# ------------------------------------------------------------------------------------------------
#  8. A unit fills its slot (#1082)
# ------------------------------------------------------------------------------------------------

# The #937 law in the queue: a unit's sheet is 64px holding a ~23x20 character, so fitting the whole
# CELL into the 32px slot drew everyone at a third of it. Then the dev asked for the sprites to FILL
# the slot: what a slot is handed is the square around that sprite's OWN ink, its longest side edge to
# edge, feet on the floor. The ink is read off the sheet here by the same rule the code declares, so
# re-cutting the art moves the expectation with it and no per-character number appears.
func test_a_unit_in_a_row_fills_its_slot_with_its_own_ink() -> void:
	await _queue_elemental_attack(Elemental.Element.WATER, [])
	var row := _attack_row()
	assert_object(row).is_not_null()
	_assert_fills_slot(row.actor_texture, row.action.get_actor_texture(), "actor")
	_assert_fills_slot(row.target_texture, row.action.get_target_texture(), "target")


# The fill happens in the TextureRect, not the texture: portrait hands over a square SMALLER than the
# slot and the slot stretches it. A headless run draws nothing, so the setting that does the stretching
# is the one wire a green suite could otherwise miss -- a slot drawing its texture at native size would
# pass every case above and show the player a small sprite in a big box.
func test_both_sprite_slots_stretch_what_they_are_handed() -> void:
	await _queue_elemental_attack(Elemental.Element.WATER, [])
	var row := _attack_row()
	assert_object(row).is_not_null()
	for pair: Array in [[row.actor_texture, "actor"], [row.target_texture, "target"]]:
		var slot: TextureRect = pair[0]
		assert_bool(slot.stretch_mode in [TextureRect.STRETCH_KEEP_ASPECT, TextureRect.STRETCH_KEEP_ASPECT_CENTERED]) \
			.override_failure_message("the %s slot does not scale its texture to fit, so a portrait draws at native size"
				% pair[1]) \
			.is_true()
		assert_int(slot.expand_mode).is_not_equal(TextureRect.EXPAND_KEEP_SIZE)


# The volley header draws its lead's sprite through its own setup, so it gets its own case -- without
# one, a header squeezing the sheet again would pass every case above.
func test_a_volley_header_frames_its_lead_the_same_way() -> void:
	await _queue_elemental_attack(Elemental.Element.WATER, [])
	var lead := _attack_row().action as AttackAction
	var header: ActionQueueRow = (load("res://Scenes/ActionQueueRow.tscn") as PackedScene).instantiate()
	_main.add_child(header)   # freed with _main in after_test
	header.setup_volley_summary(lead, 2, false)
	_assert_fills_slot(header.actor_texture, lead.get_actor_texture(), "volley header")


# The target slot also shows a move's destination tile -- a 16px icon, not a unit. Only a map sheet
# is cropped; anything else must come back as the very same texture.
func test_a_terrain_icon_passes_through_the_portrait_whole() -> void:
	var icon: Texture2D = MoveAction.GENERIC_TILE
	assert_that(Vector2i(icon.get_size())) \
		.override_failure_message("the tile icon is sheet-sized now, so this case no longer tells the two apart") \
		.is_not_equal(Vector2i(MapSpriteInk.SHEET, MapSpriteInk.SHEET))
	assert_object(MapSpriteInk.portrait(icon)).is_same(icon)


func _assert_fills_slot(slot: TextureRect, sheet: Texture2D, which: String) -> void:
	var sheet_px := Vector2i(MapSpriteInk.SHEET, MapSpriteInk.SHEET)
	assert_object(sheet).override_failure_message("the %s has no sprite to frame" % which).is_not_null()
	if sheet == null:
		return
	assert_that(Vector2i(sheet.get_size())) \
		.override_failure_message("the %s's sprite is not a map sheet, so this case would pass vacuously" % which) \
		.is_equal(sheet_px)

	var shown := slot.texture as AtlasTexture
	assert_object(shown) \
		.override_failure_message("the %s slot is handed the whole %dpx sheet to squeeze -- the #1082 bug"
			% [which, MapSpriteInk.SHEET]) \
		.is_not_null()
	if shown == null:
		return
	assert_object(shown.atlas).is_same(sheet)

	var image := sheet.get_image()
	if image.is_compressed():
		image = image.duplicate()
		image.decompress()
	var ink := Rect2(BoardMirror.opaque_bounds(image, Rect2i(Vector2i.ZERO, image.get_size())))
	# Non-vacuity: were this sprite's ink the median box, the shared answer and the per-sprite one
	# would coincide and the "fills" check below could not tell them apart.
	assert_bool(Rect2i(ink) == MapSpriteInk.INK_RECT) \
		.override_failure_message("the %s's ink IS the median box, so this case cannot tell a per-sprite fit from the shared one"
			% which) \
		.is_false()

	var region := shown.region
	assert_float(region.size.x).override_failure_message("the %s window %s is not square" % [which, region]) \
		.is_equal(region.size.y)
	assert_bool(Rect2(Vector2.ZERO, Vector2(sheet_px)).encloses(region)) \
		.override_failure_message("the %s window %s runs off the %dpx sheet" % [which, region, MapSpriteInk.SHEET]) \
		.is_true()
	assert_bool(region.encloses(ink)) \
		.override_failure_message("the %s window %s cuts into the character's ink %s" % [which, region, ink]) \
		.is_true()
	assert_float(region.size.x) \
		.override_failure_message("the %s window %s is wider than the ink's longest side %s, so the sprite does not fill its slot"
			% [which, region, ink.size]) \
		.is_equal(maxf(ink.size.x, ink.size.y))
	assert_float(region.end.y) \
		.override_failure_message("the %s window %s does not stand the feet (row %d) on its floor" % [which, region, ink.end.y]) \
		.is_equal(ink.end.y)


# --- an empowered form and the vial it leans on (#695 slice 2) ---
#
# Built, never authored content: a formed carving whose form is reached only through the attacker's
# fire vial, so the one queued aim both fires the form and burns the vial. Every expected word is the
# fixture's own or OutcomeFacts' answer, so a rewording moves nothing here.

func _queue_vial_formed() -> ActionQueueRow:
	var carving := TransmutationData.new()
	carving.display_name = "Form Test"
	carving.power = 4
	carving.targets = EquippableData.TargetMode.UNIT
	carving.recipe = "Break(F, A) + Push(F2)"
	carving.empowered = EmpoweredForm.new()
	carving.empowered.display_name = "Form Test Burst"
	var attacker := _spawn(Team.Faction.PLAYER, Vector2i(1, 1))
	var victim := _spawn(Team.Faction.ENEMY, Vector2i(2, 1))
	var aura: Dictionary[Elemental.Element, int] = {Elemental.Element.FIRE: 6, Elemental.Element.AIR: 6}
	attacker.unit_instance.aura = aura
	var affinity: Array[Elemental.Element] = [Elemental.Element.FIRE, Elemental.Element.AIR]
	attacker.unit_instance.affinity = affinity
	var rune := RuneData.new()
	rune.size = RuneData.Size.LARGE
	assert_bool(rune.inscribe(carving)).override_failure_message("fixture carving failed to inscribe").is_true()
	attacker.equipped_weapon = rune
	var vial := VialData.new()
	vial.element = Elemental.Element.FIRE
	vial.display_name = "Test Vial"
	assert_bool(attacker.add_item(vial)).override_failure_message("fixture: the vial did not fit").is_true()
	assert_str(attacker.use_vial(attacker.inventory.find(vial))).is_equal("")
	game.squad_manager.active_squad = attacker.squad
	game.squad_manager.queue_action(attacker.squad, H.stamped_attack(attacker, victim))
	game.refresh_action_queue(attacker.squad)
	await await_idle_frame()
	var row := _attack_row()
	assert_object(row).override_failure_message("the carving was not queued").is_not_null()
	var fired := (row.action as AttackAction).fired_attack as TransmutationData
	assert_bool(fired != null and fired.form_of == carving).override_failure_message(
		"fixture: the vial did not make the form fire, so this case proves nothing").is_true()
	return row


func test_a_hit_that_fired_a_form_wears_the_forms_name() -> void:
	var row := await _queue_vial_formed()
	var fired := (row.action as AttackAction).fired_attack as TransmutationData
	var entries := _consequence_entries(row)

	assert_array(_texts(entries)).override_failure_message(
		"the row never says the hit fired the empowered form: %s" % [_texts(entries)]).contains([fired.display_name])
	var tip := String(_entry(row, fired.display_name)["tip"])
	assert_str(tip).contains("Empowered by %s" % fired.form_of.form_requires_text())
	assert_str(tip).contains("fires as %s" % fired.display_name)


# A collapsed volley says what the AIM did, off its lead: the form and the vial, which every member
# wears and which used to hide behind the fold.
func test_a_volley_header_says_the_form_and_the_vial_its_aim_spent() -> void:
	var row := await _queue_vial_formed()
	var lead := row.action as AttackAction
	assert_object(lead.resolved.burned_vial).override_failure_message(
		"fixture: the vial-borne form burned no vial").is_not_null()
	var header: ActionQueueRow = (load("res://Scenes/ActionQueueRow.tscn") as PackedScene).instantiate()
	_main.add_child(header)   # freed with _main in after_test
	header.setup_volley_summary(lead, 2, false)

	var expected: Array[String] = []
	for fact in OutcomeFacts.of_aim(lead.resolved, lead.fired_attack):
		expected.append(fact.badge)
	assert_array(expected).contains([lead.fired_attack.display_name, ActionQueueRow.BADGE_VIAL])
	assert_array(_texts(_consequence_entries(header))).override_failure_message(
		"the folded header hides what its aim fired as or spent").is_equal(expected)


func test_a_formless_volley_header_draws_no_chips() -> void:
	await _queue_elemental_attack(Elemental.Element.WATER, [])
	var lead := _attack_row().action as AttackAction
	var header: ActionQueueRow = (load("res://Scenes/ActionQueueRow.tscn") as PackedScene).instantiate()
	_main.add_child(header)
	header.setup_volley_summary(lead, 2, false)

	assert_int(header.consequence.get_child_count()).override_failure_message(
		"a header whose aim fired no form and spent no vial drew a chip").is_equal(0)


# A fizzle's chip says WHY on hover (#1319 slice 4): the outcome's own sentence, the ring's words. The
# card's word stays the one-word popup.
func test_a_fizzle_chip_says_why_on_hover() -> void:
	var outcome := ResolvedOutcome.new()
	outcome.skipped = true
	outcome.fizzle_reason = "Fizzles: needs a test substance %s" % Materia.reach_text()
	var fizzle: OutcomeFacts.Fact = null
	for fact: OutcomeFacts.Fact in OutcomeFacts.of(outcome):
		if fact.badge == ActionQueueRow.BADGE_FIZZLED:
			fizzle = fact
	assert_object(fizzle).override_failure_message("a fizzled outcome drew no Fizzle chip").is_not_null()
	if fizzle == null:
		return
	assert_str(fizzle.tip.replace("\n", " ")).contains("needs a test substance")
	assert_str(fizzle.word).is_equal(PlanResolver.FIZZLED_POPUP)


# ------------------------------------------------------------------------------------------------
#  Conditions (#113)
# ------------------------------------------------------------------------------------------------

# A given condition says the strength this cast gave, one lost says how it went, and a blow its target is
# immune to says so. A cleared Wet stays unsaid: the reaction that cleared it is the row's account.
func test_a_condition_given_lost_or_met_is_a_fact_of_the_hit() -> void:
	var outcome := ResolvedOutcome.new()
	outcome.states_added = [Elemental.State.STONE_ARMOR] as Array[Elemental.State]
	outcome.state_amounts = {Elemental.State.STONE_ARMOR: 7} as Dictionary[Elemental.State, int]
	var given := OutcomeFacts.of(outcome)
	assert_int(given.size()).is_equal(1)
	assert_str(given[0].word).is_equal(Elemental.state_display_name(Elemental.State.STONE_ARMOR))
	assert_str(given[0].tip).contains("+7 Defence")

	outcome = ResolvedOutcome.new()
	outcome.states_removed = [Elemental.State.STONE_ARMOR, Elemental.State.WIND_WALKER, Elemental.State.ROOTED,
			Elemental.State.WET, Elemental.State.CHILLED] as Array[Elemental.State]
	var badges: Array[String] = []
	for fact in OutcomeFacts.of(outcome):
		badges.append(fact.badge)
	assert_array(badges).is_equal([ActionQueueRow.BADGE_STATE_BROKEN, ActionQueueRow.BADGE_STATE_SPENT,
			ActionQueueRow.BADGE_STATE_FREED])

	outcome = ResolvedOutcome.new()
	outcome.kind = AttackData.Kind.SLASH
	outcome.kind_immune = true
	assert_int(OutcomeFacts.of(outcome).size()).is_equal(1)
	assert_str(ActionQueueRow.damage_tip(outcome)).contains("Immune to slash")
