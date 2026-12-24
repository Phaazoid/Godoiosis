# The camp's Roster screen (#1730) and taking a prosthetic off at it (#1733), opened from the real HubCard
# on the real scene. What the state does is tests/flow/test_camp_roster.gd's; this is the screen.
#
# Clicks, drags and keys are REAL (Input.parse_input_event into the window), so GUI picking, Godot's drag
# threshold and the stacking over the hub are under test. What it cannot see: what draws over what, beyond
# which control a click reaches.
extends GdUnitTestSuite

const H := preload("res://tests/support/squad_fixtures.gd")
const MAIN_SCENE := "res://Scenes/Main.tscn"
const FIRST := "res://Scenarios/missions/__camp_screen_1730_a.tres"
const SECOND := "res://Scenarios/missions/__camp_screen_1730_b.tres"
const ARM := UnitInstance.LimbSlot.ARM_R

var _main: Node
var game: Node2D
var _hub: HubCard
var _run: CampaignRun


func before_test() -> void:
	get_tree().root.size = Vector2i(1280, 720)
	_main = (load(MAIN_SCENE) as PackedScene).instantiate()
	_main.name = "Main"
	get_tree().root.add_child(_main)
	await await_idle_frame()
	game = _main.get_node("GameContainer/GameView/Game")
	await await_idle_frame()   # game._ready defers the title screen by a frame
	game.mission_controller._close_mission_select()
	game.scenario_manager.clear_board()
	game.scenario_director.disarm()
	game.game_state = game.GameState.IDLE
	var campaign := Campaign.new()
	campaign.steps = [CampaignStep.of(FIRST, true), CampaignStep.of(SECOND)]
	_run = CampaignRun.new(campaign)
	_run.index = 1   # as close_mission leaves it after the first step
	_run.owns_stash = true
	get_tree().root.notification(Node.NOTIFICATION_VP_MOUSE_ENTER)
	await await_idle_frame()


func after_test() -> void:
	for node: Node in get_tree().get_nodes_in_group(ModalLock.GROUP):
		node.free()
	await await_idle_frame()
	await DialogFixtures.end_all_dialog(self)
	game.scenario_manager.clear_board()
	await await_idle_frame()
	get_tree().root.remove_child(_main)
	_main.free()
	await await_idle_frame()


# --- fixtures ----------------------------------------------------------------------------------------

static func _weapon(name: String, kind := WeaponData.WeaponType.CARBINE) -> WeaponInstance:
	var template := WeaponData.new()
	template.weapon_type = kind
	template.main_attack = WeaponAttackData.new()
	var weapon := WeaponInstance.make(template)
	weapon.display_name = name
	return weapon


func _carry(name: String, dress := Callable()) -> void:
	var data := H.make_unit_data({}, Team.Faction.PLAYER)
	data.display_name = name
	var unit: Unit = game.spawn_reserve_unit(data)
	if dress.is_valid():
		dress.call(unit)
	var entry := ScenarioUnitEntry.new()
	entry.unit_data = data
	entry.capture_unit_state(unit)
	entry.forget_battle()
	_run.carried[name] = entry
	unit.get_parent().remove_child(unit)
	unit.free()


# Isaac wears a brass right arm and Marco carries nothing; a gun lies in the stash.
func _company() -> void:
	_carry("Isaac", func(unit: Unit) -> void:
		var arm := _weapon("Brass Arm", WeaponData.WeaponType.PROSTHETIC)
		unit.unit_instance.sever_next_limb()
		unit.add_item(arm)
		assert_bool(unit.unit_instance.install_prosthetic(ARM, arm)).override_failure_message(
			"fixture: the arm did not install").is_true())
	_carry("Marco")
	_run.stash.append(_weapon("Loose Gun"))


# The camp with its Roster row really pressed.
func _open() -> CampRosterScreen:
	_hub = HubCard.new()
	game.card_layer.add_child(_hub)
	_hub._build(game, _run)
	await _pump()
	await _click(_hub.roster_button)
	return _screen()


func _on_layer(type) -> Node:
	for child: Node in game.card_layer.get_children():
		if is_instance_of(child, type) and not child.is_queued_for_deletion():
			return child
	return null


func _screen() -> CampRosterScreen:
	return _on_layer(CampRosterScreen)


func _card(name: String) -> PreMissionCard:
	for card: PreMissionCard in _screen()._cards:
		if card.unit.get_unit_name() == name:
			return card
	return null


func _row(parent: Node, name: String) -> GearRow:
	for node: Node in parent.find_children("*", "PanelContainer", true, false):
		var row := node as GearRow
		if row != null and row.item != null and row.item.shown_name() == name:
			return row
	return null


func _empty_row(card: PreMissionCard) -> GearRow:
	for node: Node in card._items_column.get_children():
		if (node as GearRow).item == null:
			return node
	return null


static func _names(items: Array) -> Array[String]:
	var out: Array[String] = []
	for item: Item in items:
		if item != null:
			out.append(item.shown_name())
	return out


# --- the window ----------------------------------------------------------------------------------------

func _pump() -> void:
	Input.flush_buffered_events()
	await await_idle_frame()
	Input.flush_buffered_events()
	await await_idle_frame()
	await await_idle_frame()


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


func _click(control: Control) -> void:
	var at := _screen_point(control)
	await _point(at)
	await _button(at, true)
	await _button(at, false)
	await _pump()


# Press on `from`, travel past Godot's threshold, and let go over `to`.
func _drag(from: Control, to: Control) -> void:
	var start := _screen_point(from)
	var end := _screen_point(to)
	await _point(start)
	await _button(start, true)
	var step := (end - start) / 4.0
	for i in range(1, 5):
		await _point(start + step * i, step)
	await _button(end, false)
	await _pump()


func _esc() -> void:
	for pressed: bool in [true, false]:
		var event := InputEventKey.new()
		event.keycode = KEY_ESCAPE
		event.physical_keycode = KEY_ESCAPE
		event.pressed = pressed
		Input.parse_input_event(event)
		await _pump()


func _answer(yes: bool) -> void:
	var card: ConfirmCard = _on_layer(ConfirmCard)
	assert_object(card).override_failure_message("taking a fitted limb off did not ask").is_not_null()
	var wanted: Button = card.find_children("*", "Button", true, false)[0 if yes else 1]
	await _click(wanted)


# --- cases ---------------------------------------------------------------------------------------------

func test_the_row_opens_the_company_and_back_returns_to_the_camp() -> void:
	_company()
	var screen := await _open()
	assert_object(screen).override_failure_message("a real click on Roster opened nothing").is_not_null()
	assert_array(screen._cards.map(func(c: PreMissionCard) -> String: return c.unit.get_unit_name())) \
		.is_equal(["Isaac", "Marco"])
	for card: PreMissionCard in screen._cards:
		assert_object(card._deploy_button).override_failure_message("the camp drew a Deploy toggle").is_null()
	await _click(screen.back_button)
	assert_object(_screen()).override_failure_message("Back to Camp did not close the screen").is_null()
	assert_bool(is_instance_valid(_hub) and _hub.is_inside_tree()).is_true()


func test_the_row_is_greyed_with_a_reason_when_nobody_is_carried() -> void:
	var hub := HubCard.new()
	game.card_layer.add_child(hub)
	hub._build(game, _run)
	assert_bool(hub.roster_button.disabled).is_true()
	assert_bool(hub.waiting_rows.has(hub.roster_button)).is_true()
	assert_str(hub.roster_button.tooltip_text).is_not_empty()


func test_a_drag_hands_stash_gear_to_a_unit_for_good() -> void:
	_company()
	var screen := await _open()
	await _drag(_row(screen._stash_box, "Loose Gun"), _empty_row(_card("Marco")))
	assert_array(_names(_card("Marco").unit.inventory)).override_failure_message("the drag moved nothing") \
		.is_equal(["Loose Gun"])
	await _click(screen.back_button)
	assert_array(_names(_run.carried["Marco"].inventory)).is_equal(["Loose Gun"])
	assert_array(_run.stash).is_empty()


func test_dropping_a_fitted_limb_on_the_stash_asks_and_no_changes_nothing() -> void:
	_company()
	var screen := await _open()
	var isaac := _card("Isaac").unit
	await _drag(_row(_card("Isaac"), "Brass Arm"), _row(screen._stash_box, "Loose Gun"))
	assert_bool(isaac.unit_instance.has_missing_arm()).override_failure_message("the arm came off before the answer") \
		.is_false()
	await _answer(false)
	assert_object(_on_layer(ConfirmCard)).is_null()
	assert_array(_names(isaac.inventory)).is_equal(["Brass Arm"])
	assert_bool(isaac.unit_instance.has_missing_arm()).is_false()
	assert_array(_names(screen._loadout().stash)).is_equal(["Loose Gun"])

	await _drag(_row(_card("Isaac"), "Brass Arm"), _row(screen._stash_box, "Loose Gun"))
	await _answer(true)
	assert_array(_names(isaac.inventory)).is_empty()
	assert_bool(isaac.unit_instance.has_missing_arm()).is_true()
	assert_array(_names(screen._loadout().stash)).is_equal(["Loose Gun", "Brass Arm"])


func test_a_fitted_limb_clicked_onto_another_unit_asks_too() -> void:
	_company()
	var screen := await _open()
	await _click(_row(_card("Isaac"), "Brass Arm"))
	assert_object(screen._selected_item).override_failure_message("the camp did not lift the fitted arm").is_not_null()
	await _click(_empty_row(_card("Marco")))
	await _answer(true)
	assert_array(_names(_card("Marco").unit.inventory)).is_equal(["Brass Arm"])
	assert_bool(_card("Marco").unit.unit_instance.is_installed_prosthetic(
		_card("Marco").unit.inventory[0] as WeaponInstance)).override_failure_message(
		"handing an arm over fitted it").is_false()
	assert_object(screen._selected_item).is_null()


# Loose gear never asks, so the question means something.
func test_loose_gear_moves_without_a_question() -> void:
	_company()
	var screen := await _open()
	await _click(_row(screen._stash_box, "Loose Gun"))
	await _click(_empty_row(_card("Isaac")))
	assert_object(_on_layer(ConfirmCard)).is_null()
	assert_array(_names(_card("Isaac").unit.inventory)).contains(["Loose Gun"])


func test_esc_drops_what_is_in_hand_then_leaves() -> void:
	_company()
	var screen := await _open()
	await _click(_row(screen._stash_box, "Loose Gun"))
	assert_object(screen._selected_item).is_not_null()
	await _esc()
	assert_object(_screen()).override_failure_message("Esc left with something in hand").is_not_null()
	assert_object(screen._selected_item).is_null()
	await _esc()
	assert_object(_screen()).override_failure_message("Esc did not leave").is_null()
	assert_bool(is_instance_valid(_hub) and _hub.is_inside_tree()).override_failure_message("Esc closed the camp too") \
		.is_true()


# Esc on the question is its No, and only that: the screen underneath keeps the limb in hand.
func test_esc_on_the_question_answers_only_the_question() -> void:
	_company()
	var screen := await _open()
	await _click(_row(_card("Isaac"), "Brass Arm"))
	await _click(screen._stash_zone)
	assert_object(_on_layer(ConfirmCard)).is_not_null()
	await _esc()
	assert_object(_on_layer(ConfirmCard)).is_null()
	assert_object(_screen()).is_not_null()
	assert_object(screen._selected_item).is_not_null()
	assert_array(_names(_card("Isaac").unit.inventory)).is_equal(["Brass Arm"])


# #977's bug on this screen: a third row clipped by a few pixels reads as drawn wrong. Every unit holds a
# job and a full pack, which is as tall as a card gets here.
func test_nine_units_fit_three_whole_rows() -> void:
	var jobs := JobCatalog.get_jobs().keys()
	for i in 9:
		_carry("Unit %d" % i, func(unit: Unit) -> void:
			if not jobs.is_empty():
				unit.set_sole_job(String(jobs[i % jobs.size()]))
			while unit.add_block_reason(null) == "":
				unit.add_item(_weapon("Gun")))
	var screen := await _open()
	assert_int(screen._cards.size()).is_equal(9)
	var window: Rect2 = (screen._grid.get_parent() as ScrollContainer).get_global_rect()
	for card: PreMissionCard in screen._cards:
		var rect := card.get_global_rect()
		assert_float(rect.end.y).override_failure_message("%s ends at %.1f, past the view's %.1f"
			% [card.unit.get_unit_name(), rect.end.y, window.end.y]).is_less_equal(window.end.y)
		assert_float(rect.position.y).is_greater_equal(window.position.y)
	print("CAMP ROWS: view %.1f..%.1f, last card ends %.1f, card height %.1f" % [window.position.y, window.end.y,
		screen._cards[8].get_global_rect().end.y, screen._cards[8].size.y])
