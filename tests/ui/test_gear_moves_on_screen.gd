# #741's two input paths on the real screen. Both ask the SAME Loadout judge and act through the same
# move -- a drag that decided for itself would be a second answer to "may this move", the shape #744
# collapsed one layer down -- so what these cases pin is that each path reaches that one rule.
#
# ONLY THE LIFT is driven by a real gesture (_drag_through_window): a press through the window that
# travels past Godot's drag threshold does reach _get_drag_data in a headless run. The DROP half is still
# driven directly, so nothing here proves Godot calls _can_drop_data/_drop_data on a release. The proxy
# for that wire is that every source and target is mouse-reachable at all.
extends GdUnitTestSuite

const SCRATCH := "user://__gear_moves_741.tres"
const GRASS_SOURCE := 0
const GRASS_ATLAS := Vector2i(5, 0)
const ROW_WIDTH := 10
const ZONE_CELLS := 6

var _main: Node
var game: Node2D
var sm: ScenarioManager
var mc: MissionController


func before_test() -> void:
	_main = (load("res://Scenes/Main.tscn") as PackedScene).instantiate()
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
	if FileAccess.file_exists(SCRATCH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SCRATCH))


func _enter_phase() -> bool:
	var names: Array[String] = RosterCatalog.saved_rosters()
	if names.is_empty():
		return false
	for x in range(ROW_WIDTH):
		game.grid.paint(Vector2i(x, 0), GRASS_SOURCE, GRASS_ATLAS)
	for x in range(ZONE_CELLS):
		game.zone_manager.paint_cell("landing", ZoneManager.Kind.DEPLOYMENT, Vector2i(x, 0))
	sm.current_roster = names[0]
	sm.current_deployment_cap = 2
	var objectives: Array[MissionRules.Objective] = [MissionRules.Objective.ROUT]
	mc.set_objectives(objectives)
	assert_int(ResourceSaver.save(sm.capture_scenario("gear_741", true), SCRATCH)).is_equal(OK)
	mc.begin_mission(SCRATCH)
	await await_idle_frame()
	if mc.loadout().stash.is_empty():
		push_warning("the shipped roster carries no stash, so neither input path can be walked")
		return false
	return mc.is_deploying()


func _screen() -> PreMissionScreen:
	for child in game.card_layer.get_children():
		if child is PreMissionScreen:
			return child
	return null


static func _walk(root: Node) -> Array[Node]:
	var out: Array[Node] = []
	for child in root.get_children():
		out.append(child)
		out.append_array(_walk(child))
	return out


func _stash_rows() -> Array[GearRow]:
	var rows: Array[GearRow] = []
	for node: Node in _walk(_screen()):
		var row := node as GearRow
		if row != null and row.holder == null and row.item != null:
			rows.append(row)
	return rows


func _card() -> PreMissionCard:
	for node: Node in _walk(_screen()):
		if node is PreMissionCard:
			return node
	return null


# --- what the cursor carries (#798) -------------------------------------------------------------

# It was BUILT and SIZED and POSITIONED correctly the whole time and drew nothing, so the assertion
# that matters is the one nothing else was making: the preview out-ranks the surface it was lifted
# out of. Godot makes it TOP-LEVEL, which severs the relative-z chain, and this screen is opaque at
# UiLayers.MENU_SCREEN -- so a preview left at the default 0 is painted over by its own menu.
#
# Compared against the LIVE screen rather than the constant: the claim is a relationship between two
# surfaces, and pinning both ends to the same table would pass however that table was rewritten.
func test_the_drag_preview_out_ranks_the_screen_it_was_lifted_out_of() -> void:
	if not await _enter_phase():
		return
	var row := _stash_rows()[0]
	var preview: Control = auto_free(row.build_drag_preview(Vector2.ZERO))
	assert_object(preview).is_not_null()
	assert_int(preview.z_index).override_failure_message(
		"the preview draws under the menu it came from").is_greater(_screen().z_index)
	assert_bool(preview.z_as_relative).override_failure_message(
		"relative z inherits nothing on a top-level node -- it has to be absolute").is_false()


func test_the_preview_is_the_size_of_the_row_and_hangs_from_where_it_was_grabbed() -> void:
	if not await _enter_phase():
		return
	var row := _stash_rows()[0]
	var grab := Vector2(40, 8)
	var preview: Control = auto_free(row.build_drag_preview(grab))
	add_child(preview)
	await await_idle_frame()

	var plate: Control = preview.get_child(0)
	assert_vector(plate.position).override_failure_message(
		"the preview hangs off the cursor instead of sitting under the point it was picked up by"
		).is_equal(-grab)
	assert_float(plate.size.x).override_failure_message(
		"the preview shrink-wrapped its label, so the grab offset points outside it"
		).is_greater_equal(row.size.x)
	assert_bool(preview.modulate.a < 1.0).override_failure_message(
		"a fully opaque preview reads as the row having moved, not as one being carried").is_true()


func test_the_preview_names_the_piece_being_carried() -> void:
	if not await _enter_phase():
		return
	var row := _stash_rows()[0]
	var preview: Control = auto_free(row.build_drag_preview(Vector2.ZERO))
	var found := ""
	for node: Node in _walk(preview):
		var label := node as Label
		if label != null:
			found = label.text
	# shown_name(), never the field -- the same door the plate itself reads, and the same door #945
	# named as THE one answer for a name. This case asked the field, so it was an eighth reading of
	# the kind that ticket went hunting, sitting in a test rather than on a surface. It went red on
	# main the day a bare WeaponData template was authored into the stash: a template answers
	# copy_for_grant with an INSTANCE (#835), and a derived generic carries no display_name of its
	# own, so the plate said "Carbine" while the field said nothing at all.
	assert_str(found).is_equal(row.item.shown_name())


# An EMPTY slot drags nothing, so it must not offer a preview of nothing either.
func test_an_empty_slot_offers_no_drag_at_all() -> void:
	if not await _enter_phase():
		return
	var card := _card()
	var empty: GearRow = null
	for node: Node in _walk(card):
		var row := node as GearRow
		if row != null and row.item == null:
			empty = row
			break
	assert_object(empty).override_failure_message("the card drew no empty slots").is_not_null()
	assert_object(empty._get_drag_data(Vector2.ZERO)).is_null()


# --- press and release are not the same moment (#789) ----------------------------------------------

func _mouse(row: GearRow, at: Vector2, pressed: bool) -> void:
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = pressed
	click.position = at
	row._gui_input(click)


# THE case the drag bug needed and no existing one could have caught. Every case in this file drives
# the three callbacks directly, so all of them stayed green while _get_drag_data was never once
# called in the real build: the row the pointer was holding got freed one idle frame after the press,
# and Godot asks for drag data only after ~10px of travel, which takes several frames.
#
# This is the half of that a headless suite CAN see -- the source surviving its own press -- and it
# fails against the shipped code by the frame it was written to describe.
func test_a_press_leaves_the_row_alive_for_the_drag_to_start_from() -> void:
	if not await _enter_phase():
		return
	var row := _stash_rows()[0]
	_mouse(row, Vector2.ZERO, true)
	await await_idle_frame()
	await await_idle_frame()
	assert_bool(is_instance_valid(row) and row.is_inside_tree()).override_failure_message(
		"the row was freed one frame after the press, so Godot's drag threshold can never be reached "
		+ "and _get_drag_data is never asked").is_true()
	assert_object(_screen()._selected_item).override_failure_message(
		"the press alone picked something up -- the release is what decides").is_null()


func test_a_press_and_release_in_the_same_spot_is_the_click() -> void:
	if not await _enter_phase():
		return
	var row := _stash_rows()[0]
	var item := row.item   # read BEFORE: a successful click redraws, and the redraw frees this row
	_mouse(row, Vector2(4, 4), true)
	_mouse(row, Vector2(5, 6), false)   # a real hand never releases on the exact pixel
	await await_idle_frame()
	assert_object(_screen()._selected_item).override_failure_message(
		"a click no longer picks anything up").is_same(item)


# A gesture that travelled far enough to have BECOME a drag must not also register as a click, or
# every completed drag would be followed by picking the item straight back up.
func test_a_gesture_that_travelled_is_not_also_a_click() -> void:
	if not await _enter_phase():
		return
	var row := _stash_rows()[0]
	_mouse(row, Vector2(4, 4), true)
	_mouse(row, Vector2(4 + GearDropZone.CLICK_SLOP + 1, 4), false)
	await await_idle_frame()
	assert_object(_screen()._selected_item).override_failure_message(
		"a dragged gesture also fired the click path").is_null()


# A release with no press of ours in front of it -- the pointer came in from somewhere else -- is
# nobody's click.
func test_a_release_this_row_never_saw_the_press_for_is_not_a_click() -> void:
	if not await _enter_phase():
		return
	var row := _stash_rows()[0]
	_mouse(row, Vector2(4, 4), false)
	await await_idle_frame()
	assert_object(_screen()._selected_item).is_null()



# Click to pick up, click to put down -- and Esc to let go. The selection is DATA, never a row: every
# successful move redraws both lists and frees every row in them, so a selection holding a node would
# dangle at the exact moment the feature starts working (#107's shape).
func test_the_click_path_carries_gear_from_the_stash_onto_a_card() -> void:
	if not await _enter_phase():
		return
	var screen := _screen()
	var row := _stash_rows()[0]
	var item := row.item
	var card := _card()
	assert_object(card).is_not_null()

	row.clicked.emit(item, null)
	await await_idle_frame()
	assert_object(screen._selected_item).override_failure_message(
		"clicking a stash row picked nothing up").is_same(item)

	# ...and the rows that were on screen when it was picked up are gone now, which is why the
	# selection cannot be one of them.
	card.gear_clicked.emit(null, card.unit)
	await await_idle_frame()
	assert_bool(card.unit.inventory.has(item)).override_failure_message(
		"the click path did not hand the item over").is_true()
	assert_bool(mc.loadout().stash.has(item)).override_failure_message(
		"the stash kept a copy").is_false()
	assert_object(screen._selected_item).override_failure_message(
		"the selection survived the move that spent it").is_null()


# Esc lets go of what is in hand -- and only then. Answering it unconditionally would evict the
# tenant Esc already has under this screen: the board is locked, so game._input routes it to the bug
# report card, which is the stranger's one complaint door (#131).
func test_escape_drops_the_selection_and_otherwise_leaves_the_key_alone() -> void:
	if not await _enter_phase():
		return
	var screen := _screen()
	assert_bool(screen._on_cancel()).override_failure_message(
		"the screen ate Esc with nothing in hand, so the report card is unreachable here").is_false()

	screen._on_gear_clicked(_stash_rows()[0].item, null)
	await await_idle_frame()
	assert_object(screen._selected_item).is_not_null()
	assert_bool(screen._on_cancel()).override_failure_message(
		"Esc did not take the selection").is_true()
	assert_object(screen._selected_item).is_null()


# The drag's three callbacks, driven directly -- see the header for what this cannot see. The refusal
# half is the one that matters: _can_drop_data must read the SAME judge the click path does, or a
# drag becomes a way around a rule the click path enforces.
func test_the_drag_path_offers_judges_and_performs_the_same_move() -> void:
	if not await _enter_phase():
		return
	var row := _stash_rows()[0]
	var card := _card()
	var item := row.item

	# Asked INSIDE a real drag, which is the only state set_drag_preview() will accept a Control in:
	# called cold it refuses, and the preview plus its label are left unparented and unreferenced --
	# two orphan nodes, and gdUnit4 reds a whole run for that (verdict 101). force_drag opens the
	# drag, gui_cancel_drag closes it and takes the preview with it.
	row.force_drag({}, null)
	var payload := row._get_drag_data(Vector2.ZERO) as Dictionary
	get_viewport().gui_cancel_drag()
	await await_idle_frame()
	assert_bool(payload.is_empty()).override_failure_message(
		"a stash row offered nothing to drag").is_false()
	assert_object(payload[GearDropZone.PAYLOAD_ITEM]).is_same(item)
	assert_object(payload[GearDropZone.PAYLOAD_FROM]).override_failure_message(
		"the payload does not say the stash is where it came from").is_null()

	# A slot on the card accepts it...
	var slot: GearRow = null
	for node: Node in _walk(card):
		var candidate := node as GearRow
		if candidate != null and candidate.holder == card.unit:
			slot = candidate
	assert_object(slot).is_not_null()
	assert_bool(slot._can_drop_data(Vector2.ZERO, payload)).override_failure_message(
		"a unit with room refused a legal drop").is_true()

	# ...and a full one refuses it, through the unit's own sentence rather than the drag's opinion.
	for i in range(Unit.MAX_INVENTORY_SIZE):
		if card.unit.inventory[i] == null:
			card.unit.inventory[i] = WeaponInstance.new()
	assert_bool(slot._can_drop_data(Vector2.ZERO, payload)).override_failure_message(
		"the drag path let an item into a full inventory the click path would refuse").is_false()

	# Make room, then drop for real: the same move the click path makes.
	card.unit.remove_item(0)
	slot._drop_data(Vector2.ZERO, payload)
	await await_idle_frame()
	assert_bool(card.unit.inventory.has(item)).override_failure_message(
		"the drop did not move anything").is_true()
	assert_bool(mc.loadout().stash.has(item)).is_false()


# The wire proxy, and the honest limit of it: a source or target left MOUSE_FILTER_IGNORE is
# invisible to Godot's drag machinery, and that is the one half of the wire a headless run can check.
func test_every_row_and_zone_is_reachable_by_the_mouse() -> void:
	if not await _enter_phase():
		return
	var zones := 0
	for node: Node in _walk(_screen()):
		var zone := node as GearDropZone
		if zone == null:
			continue
		zones += 1
		assert_int(zone.mouse_filter).override_failure_message(
			"a gear zone is out of the mouse's reach, so neither clicking nor dragging can find it"
			).is_not_equal(Control.MOUSE_FILTER_IGNORE)
	assert_int(zones).override_failure_message(
		"no gear zones were rendered, so this case pins nothing").is_greater(0)


# --- preview-at-decision (#745) ----------------------------------------------------------------

# THE decision this screen exists for: something in hand, hovering a card, asking "should it go to
# THIS one". The stash cannot answer it alone -- can_equip_reason takes a wielder -- which is why the
# preview hangs off the card's hover rather than the row's.
#
# Nothing here rebuilds: a hover routed through refresh() would free the row the cursor is on, and
# mouse_exited never fires on a freed node, so the preview would stick for ever one frame after it
# appeared (#741's law, arriving from the other direction).
func test_holding_gear_over_a_card_previews_what_it_would_do() -> void:
	if not await _enter_phase():
		return
	var screen := _screen()
	var card := _card()

	# Gear built here rather than picked out of the shipped stash: the case needs a piece that MOVES a
	# number, and "equippable" does not mean that -- a weapon with no stat_modifiers previews as a row
	# of unchanged values and the assertion below would be measuring the fixture. Authored content is
	# not pinnable anyway (the content razor).
	var wearable := ArmorData.new()
	wearable.display_name = "Test Vest"
	wearable.def_power = 3
	wearable.stat_modifiers[Stats.Stat.DEX] = -2
	mc.loadout().stash.append(wearable)
	assert_str(wearable.can_equip_reason(card.unit.state)).override_failure_message(
		"fixture: the vest refuses this unit, so the preview would show a reason instead").is_empty()

	screen._on_gear_clicked(wearable, null)
	await await_idle_frame()

	# Captured AFTER the selection settles, because the claim is about the HOVER. Picking something up
	# redraws both lists on purpose -- the rows have to show what is in hand -- so a snapshot taken
	# before that would red against correct code and say nothing about what it meant to pin.
	#
	# The LABELS, not their text: "annotated in place" is a claim about node identity, and text alone
	# cannot see a rebuild that restores the same values -- which is what a hover routed through
	# refresh() does, while freeing the row the cursor is standing on.
	var before: Array[String] = []
	var nodes: Array[Label] = []
	for stat: Stats.Stat in card._stat_values:
		before.append((card._stat_values[stat] as Label).text)
		nodes.append(card._stat_values[stat])

	screen._on_card_hovered(card)

	var arrows := 0
	for stat: Stats.Stat in card._stat_values:
		if (card._stat_values[stat] as Label).text.contains("→"):
			arrows += 1
	assert_int(arrows).override_failure_message(
		"hovering a card with gear in hand promised the player nothing").is_greater(0)

	screen._on_gear_unhovered(card)
	var after: Array[String] = []
	var i := 0
	for stat: Stats.Stat in card._stat_values:
		after.append((card._stat_values[stat] as Label).text)
		assert_object(card._stat_values[stat]).override_failure_message(
			"the card REBUILT to clear its preview, so the row the cursor is on has been freed and "
			+ "its mouse_exited will never fire").is_same(nodes[i])
		i += 1
	assert_array(after).override_failure_message(
		"the preview outlived the hover that opened it").is_equal(before)


# A preview of a piece the unit cannot use is a LIE, so #744's sentence takes the numbers' place
# rather than the hover going silent -- finding out at the click is the nasty surprise both tickets
# exist to prevent.
func test_a_piece_the_unit_cannot_use_shows_its_reason_instead_of_numbers() -> void:
	if not await _enter_phase():
		return
	var screen := _screen()
	var card := _card()

	# A gate nobody clears, so the case cannot go vacuous on a roster whose stats happen to suit
	# whatever the shipped stash holds.
	var blocked := ArmorData.new()
	blocked.display_name = "Test Slab"
	blocked.def_power = 9
	blocked.stat_minimums[Stats.Stat.CON] = 99
	mc.loadout().stash.append(blocked)
	assert_str(blocked.can_equip_reason(card.unit.state)).override_failure_message(
		"fixture: the slab does not actually refuse anybody").is_not_empty()

	screen._on_gear_clicked(blocked, null)
	await await_idle_frame()
	screen._on_card_hovered(card)

	for stat: Stats.Stat in card._stat_values:
		assert_bool((card._stat_values[stat] as Label).text.contains("→")).override_failure_message(
			"a piece the unit cannot wear still promised it numbers").is_false()
	assert_str(screen._stash_hint.text).override_failure_message(
		"the hover said nothing at all: %s" % screen._stash_hint.text
		).contains(blocked.can_equip_reason(card.unit.state))


# --- gear that cannot leave its owner ---------------------------------------------------------------

# Through the WINDOW, so the viewport's own hit test and drag threshold decide what happens.
func _screen_point(control: Control) -> Vector2:
	var view := control.get_viewport()
	var in_view: Vector2 = (view.get_final_transform() * control.get_global_transform_with_canvas()) \
			* (control.size * 0.5)
	return (_main.get_node("GameContainer") as Control).get_global_rect().position + in_view


# Godot adds up `relative` to decide when a held press becomes a drag.
func _point(at: Vector2, travelled := Vector2.ZERO) -> void:
	var motion := InputEventMouseMotion.new()
	motion.position = at
	motion.global_position = at
	motion.relative = travelled
	motion.button_mask = MOUSE_BUTTON_MASK_LEFT if travelled != Vector2.ZERO else 0
	Input.parse_input_event(motion)
	await await_idle_frame()


func _button(at: Vector2, pressed: bool) -> void:
	var event := InputEventMouseButton.new()
	event.position = at
	event.global_position = at
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = pressed
	event.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed else 0
	Input.parse_input_event(event)
	await await_idle_frame()


func _click_through_window(control: Control) -> void:
	var at := _screen_point(control)
	await _point(at)
	await _button(at, true)
	await _button(at, false)
	await await_idle_frame()


# Press on a row and travel past Godot's own drag threshold; answers whether a drag is under way.
func _drag_through_window(control: Control) -> bool:
	var at := _screen_point(control)
	await _point(at)
	await _button(at, true)
	for step in range(1, 4):
		await _point(at + Vector2(8 * step, 0), Vector2(8, 0))
	var dragging := _screen().get_viewport().gui_is_dragging()
	_screen().get_viewport().gui_cancel_drag()
	await _button(at + Vector2(24, 0), false)
	return dragging


func _row_of(item: Item) -> GearRow:
	for node: Node in _walk(_screen()):
		var row := node as GearRow
		if row != null and row.item == item:
			return row
	return null


# The first card's unit, emptied of what it can part with and fitted with an arm through the real door.
func _fit_an_arm() -> WeaponInstance:
	var unit := _card().unit
	for i in range(Unit.MAX_INVENTORY_SIZE):
		unit.remove_item(i)
	var template := WeaponData.new()
	template.display_name = "Test Arm"
	template.weapon_type = WeaponData.WeaponType.PROSTHETIC
	template.main_attack = WeaponAttackData.new()
	template.built_in_stat = 7
	var arm := WeaponInstance.make(template)
	assert_bool(unit.add_item(arm)).override_failure_message("fixture: no room for the arm").is_true()
	assert_bool(unit.unit_instance.install_prosthetic(UnitInstance.LimbSlot.ARM_L, arm)) \
			.override_failure_message("fixture: the arm did not install").is_true()
	_screen().refresh()
	await await_idle_frame()
	return arm


func test_clicking_a_fitted_limb_picks_nothing_up_and_says_why() -> void:
	if not await _enter_phase():
		return
	var screen := _screen()
	var arm := await _fit_an_arm()
	var unit := _card().unit
	var reason := unit.remove_block_reason(unit.inventory.find(arm))
	assert_str(reason).override_failure_message("fixture: the arm can leave its unit").is_not_empty()

	await _click_through_window(_row_of(arm))

	assert_object(screen._selected_item).override_failure_message(
		"a fitted limb was picked up").is_null()
	for node: Node in _walk(screen):
		var card := node as PreMissionCard
		if card != null:
			assert_object(card.in_hand).override_failure_message(
				"%s's card ghosts a limb that cannot move" % card.unit.get_unit_name()).is_null()
	assert_str(screen._stash_hint.text).is_equal(reason)


# The loose piece is the control: the same gesture must start a drag, or the arm's refusal proves nothing.
func test_dragging_a_fitted_limb_lifts_nothing_and_says_why() -> void:
	if not await _enter_phase():
		return
	assert_bool(await _drag_through_window(_stash_rows()[0])).override_failure_message(
		"control: this gesture does not start a drag on loose gear either").is_true()

	var arm := await _fit_an_arm()
	var unit := _card().unit
	assert_bool(await _drag_through_window(_row_of(arm))).override_failure_message(
		"a fitted limb was lifted by a drag").is_false()
	assert_str(_screen()._stash_hint.text).is_equal(
		unit.remove_block_reason(unit.inventory.find(arm)))


# With something in hand the click is a PUT-DOWN, and a limb's row is as good a place as any on its card.
func test_a_fitted_limbs_row_still_takes_what_is_in_hand() -> void:
	if not await _enter_phase():
		return
	var arm := await _fit_an_arm()
	var unit := _card().unit
	var loose := _stash_rows()[0].item
	await _click_through_window(_stash_rows()[0])
	assert_object(_screen()._selected_item).override_failure_message(
		"fixture: the stash piece was not picked up").is_same(loose)

	await _click_through_window(_row_of(arm))
	assert_bool(unit.inventory.has(loose)).override_failure_message(
		"the held piece was not placed").is_true()
	assert_bool(unit.inventory.has(arm)).is_true()
