# Project > Campaigns (#1724): authoring a campaign's ordered mission list on the dev page.
#
# The cases drive the page's own rows and handlers on a real DevOverlay. Saves go to a user://
# scratch folder through the page's one writer (_write), as test_roster_tool.gd does, so nothing
# lands in Resources/Campaigns/. The shipped missions are a precondition (the razor): the cases read
# whatever paths the picker offers and never name one.
extends GdUnitTestSuite

const OVERLAY := "res://Scenes/DevOverlay.tscn"
const SCRATCH_DIR := "user://__campaign_tool_1724/"
const NOWHERE := "res://Scenarios/missions/__no_such_mission_1724.tres"

var _overlay: Window
var _scenarios: ScenarioManager
var tool_page: CampaignTool


func before_test() -> void:
	_overlay = (load(OVERLAY) as PackedScene).instantiate()
	get_tree().root.add_child(_overlay)
	await await_idle_frame()
	tool_page = _overlay.get_node("%Campaigns")
	_scenarios = ScenarioManager.new()
	tool_page.init(_scenarios)


func after_test() -> void:
	get_tree().root.remove_child(_overlay)
	_overlay.free()
	_scenarios.free()
	await await_idle_frame()
	if DirAccess.dir_exists_absolute(SCRATCH_DIR):
		for file in DirAccess.get_files_at(SCRATCH_DIR):
			DirAccess.remove_absolute(SCRATCH_DIR + file)


func _add(picker_index: int) -> void:
	tool_page.mission_picker.select(picker_index)
	tool_page.add_button.pressed.emit()
	await await_idle_frame()


func _picked(picker_index: int) -> String:
	return String(tool_page.mission_picker.get_item_metadata(picker_index))


# The row's button with this caption, as a click would reach it.
func _row_button(row: int, caption: String) -> Button:
	for child in tool_page.mission_rows.get_child(row).get_children():
		if child is Button and child.text == caption:
			return child
	return null


func _row_text(row: int) -> String:
	return (tool_page.mission_rows.get_child(row).get_child(0) as Label).text


func test_the_saved_order_is_the_order_on_screen() -> void:
	if tool_page.mission_picker.item_count < 2:
		push_warning("fewer than two missions are shipped, so an order cannot be exercised")
		return
	tool_page._on_new_pressed()
	await await_idle_frame()
	var first := _picked(0)
	var second := _picked(1)
	await _add(0)
	await _add(1)
	await _add(0)   # a campaign may revisit a board
	assert_array(tool_page.current.missions).is_equal([first, second, first])

	_row_button(1, "^").pressed.emit()   # the second row up
	await await_idle_frame()
	_row_button(2, "✕").pressed.emit()
	await await_idle_frame()
	assert_array(tool_page.current.missions).is_equal([second, first])
	assert_bool(_row_button(0, "^").disabled).override_failure_message("the first row offers ^").is_true()
	assert_bool(_row_button(1, "v").disabled).override_failure_message("the last row offers v").is_true()

	DirAccess.make_dir_recursive_absolute(SCRATCH_DIR)
	var path := SCRATCH_DIR + "order.tres"
	tool_page._write(path, "order")
	var saved := ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_IGNORE) as Campaign
	assert_object(saved).override_failure_message("the save wrote no Campaign").is_not_null()
	assert_array(saved.missions).override_failure_message("the file's order is not the screen's").is_equal(
			[second, first])
	for row in tool_page.mission_rows.get_child_count():
		assert_str(_row_text(row)).contains(ScenarioManager.display_name(saved.missions[row]))


func test_update_asks_first_and_is_refused_with_nothing_loaded() -> void:
	tool_page._on_new_pressed()
	await await_idle_frame()
	tool_page.load_dropdown.add_item("__scratch")
	tool_page.load_dropdown.select(tool_page.load_dropdown.item_count - 1)
	tool_page._refresh_buttons()
	assert_bool(tool_page.update_button.disabled).override_failure_message(
		"Update was offered with nothing loaded").is_true()
	tool_page._on_update_pressed()
	assert_int(_dialogs()).override_failure_message("a refused Update still asked").is_equal(0)

	tool_page._loaded_name = "__scratch"   # as a Load of that name leaves it
	tool_page._refresh_buttons()
	assert_bool(tool_page.update_button.disabled).is_false()
	tool_page._on_update_pressed()
	assert_int(_dialogs()).override_failure_message("Update overwrote without asking").is_equal(1)
	assert_bool(FileAccess.file_exists(Campaign.campaign_path("__scratch"))).override_failure_message(
		"Update wrote before the answer").is_false()


func _dialogs() -> int:
	return tool_page.get_children().filter(func(child: Node) -> bool: return child is ConfirmationDialog).size()


func test_a_missing_mission_is_drawn_missing_and_the_status_says_why() -> void:
	tool_page._on_new_pressed()
	await await_idle_frame()
	assert_str(tool_page.status_label.text).is_equal(tool_page.current.start_block_reason())
	assert_str(tool_page.status_label.text).override_failure_message(
		"an empty campaign read as startable").is_not_empty()

	tool_page.current.missions = [NOWHERE]
	tool_page._rebuild()
	var label := tool_page.mission_rows.get_child(0).get_child(0) as Label
	assert_str(label.text).contains("missing: ")
	assert_bool(label.has_theme_color_override("font_color")).override_failure_message(
		"a missing mission is not drawn in its ink").is_true()
	assert_str(tool_page.status_label.text).is_equal(tool_page.current.start_block_reason())
	assert_str(tool_page.status_label.text).contains(ScenarioManager.display_name(NOWHERE))


# RosterTool's bug class: mark_unsaved decorates the base it is handed, so feeding it the live caption
# grows one star per edit. Two edits at least, or the case cannot see it.
func test_the_unsaved_marker_never_doubles() -> void:
	tool_page._on_new_pressed()
	await await_idle_frame()
	for _i in 4:
		tool_page._mark_dirty()
	assert_int(tool_page.update_button.text.count("*")).override_failure_message(
		"the marker grew one star per edit: %s" % tool_page.update_button.text).is_equal(1)
