# The between-missions hub (#1730), built alone on the real scene: which rows are live (Save, #186), what
# its greyed rows explain, that Esc does not close it, and that a real click reaches its buttons through
# GameView's stretch. save_dir is redirected: the save screen reads the slots.
#
# Clicks and keys are REAL (Input.parse_input_event into the window), test_cards_outrank_live_surfaces'
# way, so GUI picking is what is under test. The run's mission paths need not exist: the card only
# names them.
extends GdUnitTestSuite

const MAIN_SCENE := "res://Scenes/Main.tscn"
const FIRST := "res://Scenarios/missions/__hub_1730_a.tres"
const SECOND := "res://Scenarios/missions/__hub_1730_b.tres"
const TEST_SAVE_DIR := "user://__test_saves_1730/"

var _main: Node
var game: Node2D
var _choices: Array[int] = []


func before_test() -> void:
	ScenarioManager.save_dir = TEST_SAVE_DIR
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
	_choices.clear()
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
	ScenarioManager.save_dir = ScenarioManager.DEFAULT_SAVE_DIR


func _open(run: CampaignRun = null) -> HubCard:
	if run == null:
		run = _bare_run()
	var card := HubCard.new()
	game.card_layer.add_child(card)
	card._build(game, run)
	card.chosen.connect(func(choice: HubCard.Choice) -> void: _choices.append(choice))
	await _pump()
	return card


func _bare_run() -> CampaignRun:
	var campaign := Campaign.new()
	campaign.steps = [CampaignStep.of(FIRST, true), CampaignStep.of(SECOND)]
	var run := CampaignRun.new(campaign)
	run.index = 1   # as close_mission leaves it after the first step
	return run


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


func test_every_greyed_row_says_why() -> void:
	var card := await _open()
	assert_int(card.waiting_rows.size()).override_failure_message("the hub greys nothing").is_greater(0)
	for button: Button in card.waiting_rows:
		assert_bool(button.disabled).is_true()
		assert_str(button.tooltip_text.strip_edges()).override_failure_message(
			"'%s' is greyed with no reason" % button.text).is_not_empty()
	assert_bool(card.next_button.disabled).is_false()
	assert_bool(card.title_button.disabled).is_false()
	assert_bool(card.save_button.disabled).override_failure_message("the camp's Save Game is greyed (#186)").is_false()


func test_esc_does_not_close_the_hub() -> void:
	var card := await _open()
	for pressed: bool in [true, false]:
		var event := InputEventKey.new()
		event.keycode = KEY_ESCAPE
		event.physical_keycode = KEY_ESCAPE
		event.pressed = pressed
		Input.parse_input_event(event)
		await _pump()
	assert_bool(is_instance_valid(card) and card.is_inside_tree()).override_failure_message("Esc closed the hub") \
		.is_true()
	assert_array(_choices).override_failure_message("Esc answered the hub").is_empty()


func test_the_hubs_buttons_catch_their_clicks() -> void:
	var card := await _open()
	for node: Node in card.find_children("*", "Button", true, false):
		var button := node as Button
		var catches := false
		var at: Node = button
		while at != null and at != card.get_parent():
			if at is Control and (at as Control).mouse_filter == Control.MOUSE_FILTER_STOP:
				catches = true
				break
			at = at.get_parent()
		assert_bool(catches).override_failure_message("'%s' lets its click through" % button.text).is_true()

	await _click(card.next_button)
	assert_array(_choices).override_failure_message("a real click on Next did not reach it") \
		.is_equal([HubCard.Choice.NEXT])


# #186: Save Game opens the save screen over the camp, and backing out leaves the camp up.
func test_save_game_opens_the_save_screen_over_the_camp() -> void:
	var card := await _open()
	await _click(card.save_button)
	var screen: SaveLoadScreen = null
	for child: Node in game.card_layer.get_children():
		if child is SaveLoadScreen and not child.is_queued_for_deletion():
			screen = child
	assert_object(screen).override_failure_message("Save Game opened no save screen").is_not_null()
	screen.finished.emit(-1)
	await _pump()
	assert_bool(is_instance_valid(card) and card.is_inside_tree()).override_failure_message(
		"backing out of the save screen closed the camp").is_true()
	assert_array(_choices).is_empty()


# The Assignments row is live (#1731): it opens the card over the camp, and once Done it counts the placed.
func test_the_assignments_row_opens_the_card_and_counts_the_placed() -> void:
	var run := _bare_run()
	var entry := ScenarioUnitEntry.new()
	entry.unit_data = UnitData.new()
	entry.unit_data.display_name = "Aster"
	entry.limb_states[UnitInstance.LimbSlot.ARM_R] = UnitInstance.LimbState.EMPTY
	run.carried["Aster"] = entry
	var hub := await _open(run)
	assert_bool(hub.waiting_rows.has(hub.assignments_button)).is_false()
	assert_str(hub.assignments_button.text).is_equal("Assignments")
	await _click(hub.assignments_button)
	var card: AssignmentsCard = null
	for child: Node in game.card_layer.get_children():
		if child is AssignmentsCard:
			card = child
	assert_object(card).override_failure_message("the Assignments row opened no card").is_not_null()
	await _click(card.free_chips["Aster"])
	var recovery: Array = card.empty_slots[Assignment.Kind.RECOVERY]
	await _click(recovery[0])
	await _click(card.done_button)
	await _pump()
	assert_bool(is_instance_valid(hub) and hub.is_inside_tree()).override_failure_message("Done closed the camp too") \
		.is_true()
	assert_str(hub.assignments_button.text).is_equal("Assignments (1 placed)")
