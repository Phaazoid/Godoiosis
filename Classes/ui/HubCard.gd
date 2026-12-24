extends ModalCard
class_name HubCard

# The between-missions hub (#1730): the card a campaign opens after a step marked hub_after, between
# the results card and the next mission. MissionController.continue_campaign is its one opener and acts
# on the choice. Next, Assignments (#1731), Roster (CampRosterScreen), Save Game (#186) and Return to Title
# are live; every other row is greyed with its reason.

enum Choice { NEXT, TITLE }

const RETURN_QUESTION := "Return to the title? The run ends here; anything since your last save is lost."
const NOBODY_YET := "No one has been carried over yet: the company gathers once a mission's roster has fought."
const WAITING := {
	"Shop": "Not built yet: the shop opens once the company has money to spend.",
	"Rune Workshop": "Not built yet: carving runes between missions comes after the shop.",
}

signal chosen(choice: Choice)

var next_button: Button
var assignments_button: Button
var roster_button: Button
var save_button: Button
var title_button: Button
# Every greyed row, for the test that each explains itself.
var waiting_rows: Array[Button] = []
var _game: Node
var _run: CampaignRun


func _init() -> void:
	title_font_size = 40
	button_size = Vector2(260, 44)


static func show_card(game_node: Node, run: CampaignRun) -> Choice:
	var card := HubCard.new()
	game_node.card_layer.add_child(card)
	card._build(game_node, run)
	var choice: Choice = await card.chosen
	card.queue_free()
	return choice


func _build(game_node: Node, run: CampaignRun) -> void:
	_game = game_node
	_run = run
	var content := _build_chrome(game_node)
	_build_title(content, "CAMP")
	var sub := _build_body(content, "Mission %d of %d cleared" % [run.index, run.campaign.steps.size()])
	sub.add_theme_font_size_override("font_size", 14)
	sub.add_theme_color_override("font_color", QueueStyle.ink(QueueStyle.Role.HEADER_TEXT))

	var row := _build_button_row(content, true, content_separation)
	var next := ScenarioManager.display_name(run.mission_path()).trim_prefix("missions/")
	next_button = _add_button(row, "Next mission: %s" % next, func(): chosen.emit(Choice.NEXT))
	assignments_button = _add_button(row, "", _open_assignments)
	_label_assignments()
	if run.workers().is_empty():
		roster_button = _greyed(row, "Roster", NOBODY_YET)
		waiting_rows.append(roster_button)
	else:
		roster_button = _add_button(row, "Roster", func(): CampRosterScreen.show_screen(_game, _run))
	for label: String in WAITING:
		waiting_rows.append(_greyed(row, label, WAITING[label]))
	# The camp stays up under the save screen and after it.
	save_button = _add_button(row, "Save Game", func(): SaveLoadScreen.show_screen(_game, SaveLoadScreen.Mode.SAVE))
	title_button = _add_button(row, "Return to Title", _ask_title, Color(0.85, 0.6, 0.6))


# The camp stays up under the card; its row then counts what was placed.
func _open_assignments() -> void:
	await AssignmentsCard.show_card(_game, _run)
	_label_assignments()


func _label_assignments() -> void:
	var placed := _run.placements.size()
	assignments_button.text = "Assignments (%d placed)" % placed if placed > 0 else "Assignments"


func _greyed(row: Container, label: String, reason: String) -> Button:
	var button := _add_button(row, label, func(): pass)
	button.disabled = true
	button.tooltip_text = UiText.wrap(reason)
	return button


func _ask_title() -> void:
	if await ConfirmCard.ask(_game, RETURN_QUESTION):
		chosen.emit(Choice.TITLE)
