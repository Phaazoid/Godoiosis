# The camp's Assignments card (#1731), built alone on the real scene over a run held in memory. Clicks
# are REAL (Input.parse_input_event into the window, test_hub_card's way), so GUI picking through
# GameView's stretch is what is under test: a chip then a slot places, a placed unit frees, a Recovery
# pick cycles, and every unbuilt kind explains itself.
extends GdUnitTestSuite

const H := preload("res://tests/support/squad_fixtures.gd")
const MAIN_SCENE := "res://Scenes/Main.tscn"
const ARM := UnitInstance.LimbSlot.ARM_R

var _main: Node
var game: Node2D
var _run: CampaignRun
var _card: AssignmentsCard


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
	get_tree().root.notification(Node.NOTIFICATION_VP_MOUSE_ENTER)
	await await_idle_frame()


func after_test() -> void:
	for node: Node in get_tree().get_nodes_in_group(ModalLock.GROUP):
		node.free()
	await await_idle_frame()
	await DialogFixtures.end_all_dialog(self)
	get_tree().root.remove_child(_main)
	_main.free()
	await await_idle_frame()


static func _entry(name: String, lost: Array[UnitInstance.LimbSlot]) -> ScenarioUnitEntry:
	var entry := ScenarioUnitEntry.new()
	entry.unit_data = H.make_unit_data({}, Team.Faction.PLAYER)
	entry.unit_data.display_name = name
	entry.state_saved = true
	for slot: UnitInstance.LimbSlot in UnitInstance.LIMB_SHORT:
		entry.limb_states[slot] = UnitInstance.LimbState.NATURAL
	for slot: UnitInstance.LimbSlot in lost:
		entry.limb_states[slot] = UnitInstance.LimbState.EMPTY
	return entry


static func _arm() -> WeaponInstance:
	var template := WeaponData.new()
	template.weapon_type = WeaponData.WeaponType.PROSTHETIC
	template.main_attack = WeaponAttackData.new()
	var item := WeaponInstance.make(template)
	item.limb_kind = WeaponData.LimbKind.ARM
	item.display_name = "Brass Arm"
	return item


func _open() -> void:
	var campaign := Campaign.new()
	campaign.steps = [CampaignStep.of("user://__card_1731_a.tres", true), CampaignStep.of("user://__card_1731_b.tres")]
	_run = CampaignRun.new(campaign)
	_run.index = 1
	for entry: ScenarioUnitEntry in [_entry("Aster", [ARM]), _entry("Bram", [])]:
		_run.carried[entry.unit_data.display_name] = entry
	_run.stash.append(_arm())
	_run.owns_stash = true
	_card = AssignmentsCard.new()
	game.card_layer.add_child(_card)
	_card._build(game, _run)
	await _pump()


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
	var container := _main.get_node("GameContainer") as Control
	return container.get_global_rect().position + in_view


func _click(control: Control) -> void:
	var at := _screen_point(control)
	var motion := InputEventMouseMotion.new()
	motion.position = at
	motion.global_position = at
	Input.parse_input_event(motion)
	for pressed: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.position = at
		event.global_position = at
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = pressed
		event.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed else 0
		Input.parse_input_event(event)
	await _pump()


func _first_empty(kind: Assignment.Kind) -> Button:
	var empties: Array = _card.empty_slots[kind]
	return empties[0]


func test_a_chip_then_a_slot_places_the_unit() -> void:
	await _open()
	await _click(_card.free_chips["Aster"])
	await _click(_first_empty(Assignment.Kind.RECOVERY))
	assert_int(_run.placements.get("Aster", -1)).override_failure_message("a chip then a slot placed nobody") \
		.is_equal(Assignment.Kind.RECOVERY)
	assert_bool(_card.placed_chips.has("Aster")).is_true()
	assert_bool(_card.free_chips.has("Aster")).override_failure_message("a placed unit stayed in the strip") \
		.is_false()


func test_a_click_on_a_placed_unit_frees_it() -> void:
	await _open()
	_run.place("Aster", Assignment.Kind.RECOVERY)
	_card._redraw()
	await _pump()
	await _click(_card.placed_chips["Aster"])
	assert_bool(_run.placements.has("Aster")).override_failure_message("the click did not free the unit") \
		.is_false()
	assert_bool(_card.free_chips.has("Aster")).is_true()


func test_the_recovery_pick_cycles_on_a_click() -> void:
	await _open()
	_run.place("Aster", Assignment.Kind.RECOVERY)
	_card._redraw()
	await _pump()
	assert_str(_card.pick_buttons["Aster"].text).starts_with("Regrow right arm")
	await _click(_card.pick_buttons["Aster"])
	assert_str(_card.pick_buttons["Aster"].text).is_equal("Fit Brass Arm")
	assert_that(_run.recovery_picks["Aster"]).is_equal(Vector2i(ARM, 0))


func test_a_refusal_shows_in_the_status_line() -> void:
	await _open()
	await _click(_card.free_chips["Bram"])
	await _click(_first_empty(Assignment.Kind.RECOVERY))
	assert_bool(_run.placements.has("Bram")).is_false()
	assert_str(_card.status_label.text).is_equal("Bram has no lost limb to recover.")


func test_every_unbuilt_kind_explains_itself() -> void:
	await _open()
	for kind: Assignment.Kind in Assignment.NAMES:
		var reason := Assignment.block_reason(kind)
		var panel: Control = _card.kind_panels[kind]
		if reason == "":
			assert_float(panel.modulate.a).is_equal(1.0)
			continue
		assert_float(panel.modulate.a).override_failure_message("%s is not dimmed" % Assignment.NAMES[kind]) \
			.is_less(1.0)
		assert_str(panel.tooltip_text.strip_edges()).is_not_empty()
		for slot: Button in _card.empty_slots[kind]:
			assert_bool(slot.disabled).is_true()
			assert_str(slot.tooltip_text.strip_edges()).override_failure_message(
				"a %s slot is greyed with no reason" % Assignment.NAMES[kind]).is_not_empty()


func test_the_cards_buttons_catch_their_clicks() -> void:
	await _open()
	_run.place("Aster", Assignment.Kind.RECOVERY)
	_card._redraw()
	await _pump()
	var buttons := _card.find_children("*", "Button", true, false)
	assert_int(buttons.size()).is_greater(0)
	for node: Node in buttons:
		var button := node as Button
		var catches := false
		var at: Node = button
		while at != null and at != _card.get_parent():
			if at is Control and (at as Control).mouse_filter == Control.MOUSE_FILTER_STOP:
				catches = true
				break
			at = at.get_parent()
		assert_bool(catches).override_failure_message("'%s' lets its click through to the board" % button.text) \
			.is_true()


func test_done_and_esc_close_the_card() -> void:
	await _open()
	var closed: Array[int] = []
	_card.done.connect(func(): closed.append(1))
	await _click(_card.done_button)
	assert_int(closed.size()).override_failure_message("Done did not close the card").is_equal(1)
	for pressed: bool in [true, false]:
		var event := InputEventKey.new()
		event.keycode = KEY_ESCAPE
		event.physical_keycode = KEY_ESCAPE
		event.pressed = pressed
		Input.parse_input_event(event)
		await _pump()
	assert_int(closed.size()).override_failure_message("Esc did not close the card").is_equal(2)
