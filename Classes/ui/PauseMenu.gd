extends ModalCard
class_name PauseMenu

# The in-play pause card (#132): the only way a demo player can restart a botched mission or
# leave the game. Built on ModalCard, the base shared with every other full-screen surface.

enum Choice { RESUME, RESTART, TITLE, GLOSSARY, REPORT, QUIT, SAVE_GAME, LOAD_GAME, SETTINGS }

const SAVE_REFUSED_OVER := "The mission is over -- there is no battle left to save. " \
		+ "Restart Mission to play it again."

# The rows stand in three groups (#724): tight inside one, a wider gap between two. Together they are
# shorter than the even 16 the flat list had, so the gaps cost the card no height.
const ROW_SEPARATION := 10
const GROUP_GAP := 26

signal chosen(choice: Choice)

func _init() -> void:
	title_font_size = 40
	button_size = Vector2(220, 44)

# Takes the Game node rather than a parent: ModalLock needs it (it is what gets frozen), and
# deriving the parent from it removes any chance of a modal being built outside card_layer.
#
# mid_pass is PASSED rather than asked here, and that is not a style choice: _open_pause_menu writes
# game_state = MENU on its way in, and playback_owns_board() reads game_state -- so by the time this
# card builds, an AI turn has already stopped looking like one. The opener reads it before the write
# (#723). Same one answer, read at the only moment it is still true.
static func show_menu(game_node: Node, can_restart: bool, can_load: bool, mid_pass: bool) -> Choice:
	var menu := PauseMenu.new()
	game_node.card_layer.add_child(menu)
	menu._build(can_restart, can_load, game_node, mid_pass)
	var choice: Choice = await menu.chosen
	menu.queue_free()
	return choice

func _build(can_restart: bool, can_load: bool, game_node: Node, mid_pass: bool) -> void:
	var content := _build_chrome(game_node)
	_build_title(content, "PAUSED")

	# The one card whose choices stack vertically: the rows read as a list, not a button bar.
	#
	# WAYS OUT LAST (#724, dev 2026-12-27): the mission's own rows, then the pages that hand the player
	# straight back here, then the two rows that leave. A new row joins the group it belongs to.
	# MissionSelectScreen._add_fixed_rows keeps the same order for the rows it shares.
	var groups := _build_button_row(content, true, GROUP_GAP)
	var mission := _build_button_row(groups, true, ROW_SEPARATION)
	var pages := _build_button_row(groups, true, ROW_SEPARATION)
	var exits := _build_button_row(groups, true, ROW_SEPARATION)

	# WHAT A RUNNING PASS CANNOT SERVE (#723). Esc reaches this card during an AI turn now, and
	# playback PARKS on it (Pacing.beat) rather than ending -- so the pass is still mid-flight
	# behind the card, holding references into the board. Every row below that tears the board down
	# would free the very Unit nodes the parked coroutine resumes into, which is #107's shape.
	#
	# The park and this gate cover each other's gap and neither is redundant: parking alone still
	# leaves a coroutine to resume into a freed board, and greying alone leaves the battle playing
	# on behind a card that calls itself PAUSED.
	_add_button(mission, "Resume", func(): chosen.emit(Choice.RESUME))

	# Hidden on a board with nothing to reload (the Sandbox), mirroring MissionEndBanner's retry.
	#
	# IT RENAMES ITSELF INSIDE THE PRE-MISSION PHASE (#763), because there it does something else:
	# every other restart returns the player to the phase with what they last committed already
	# standing, while this one is the door that DROPS that and draws the mission's own opening force.
	# "Restart Mission" would be the same words for the opposite act, and the phase is where a player
	# who has just been handed a force back most needs to be told how to put it down (dev, 2026-09-07:
	# "we're kind of hiding this information a bit, maybe we should change the button name").
	# `loadout` is the phase's own word for the whole of itself -- confirm_and_commit says so too.
	if can_restart:
		var restart_text: String = "Reset Loadout" if game_node.mission_controller.is_deploying() \
				else "Restart Mission"
		_refuse_while(_add_button(mission, restart_text, func(): chosen.emit(Choice.RESTART)),
			mid_pass, "Not while orders are playing out -- wait for them to finish.")

	# Save rides Restart's gate (#144): missions only, for now -- a sandbox save would have no
	# origin mission for Restart to return to. Campaign-scope saving is its own future issue.
	#
	# ...and is greyed during the pre-mission phase (#739), with the reason, on the Load row's
	# rule that a menu can only grey what it can explain (#166). The real gate is
	# ScenarioManager.save_to_slot -- this row is only its surface -- and the reason is worth
	# spelling out because the damage is silent: a save mid-phase records the units already placed
	# and nothing else, so resuming it drops the rest of the roster with no way to finish choosing.
	if can_restart:
		var save_button := _add_button(mission, "Save Game", func(): chosen.emit(Choice.SAVE_GAME))
		if game_node.mission_controller.is_deploying():
			save_button.disabled = true
			save_button.tooltip_text = UiText.wrap(
				"Not while you are deploying -- a save would keep only the units already placed. "
				+ "Begin the mission first.")
		# ...and once the mission is over (#1352): Stay leaves the board open to this menu, and a
		# slot taken then would resume a finished mission as one still being fought.
		_refuse_while(save_button, game_node.mission_controller.is_over(), SAVE_REFUSED_OVER)
		_refuse_while(save_button, game_node.mission_controller.in_campaign(),
			ScenarioManager.SAVE_REFUSED_CAMPAIGN)   # #1724; the gate is save_to_slot
		_refuse_while(save_button, mid_pass,
			"Not while orders are playing out -- the save would catch them half-done.")

	# Greyed rather than hidden when there is nothing to load: the row teaches that saving exists,
	# and a menu can only grey what it can explain (#166).
	var load_button := _add_button(mission, "Load Game", func(): chosen.emit(Choice.LOAD_GAME))
	if not can_load:
		load_button.disabled = true
		load_button.tooltip_text = UiText.wrap("No saved games yet")
	_refuse_while(load_button, mid_pass,
		"Not while orders are playing out -- wait for them to finish.")

	# The options page (#350). Beside the reference page and for the same reason that one exists:
	# a setting a player cannot find is a setting they do not have.
	_add_button(pages, "Settings", func(): chosen.emit(Choice.SETTINGS))

	# The reference page (#135) — reachable mid-battle, because mid-battle is when a stranger
	# first meets a term they don't know.
	_add_button(pages, "Glossary", func(): chosen.emit(Choice.GLOSSARY))

	# The demo's report affordance (#131). F3 is correct for the developer and invisible to
	# a stranger, so it needs a row somebody can find without being told it exists.
	_add_button(pages, "Report a Bug / Feedback", func(): chosen.emit(Choice.REPORT))

	# Always offered, unlike Restart: a Sandbox board has no file to reload but the way out of it
	# is the same. Before this the only route back to the title was finishing a mission.
	_refuse_while(_add_button(exits, "Return to Title", func(): chosen.emit(Choice.TITLE)),
		mid_pass, "Not while orders are playing out -- wait for them to finish.")
	_add_button(exits, "Quit Game", func(): chosen.emit(Choice.QUIT), Color(0.85, 0.6, 0.6))


# Grey a row with the reason it cannot be served, on the Load row's rule that a menu can only grey
# what it can explain (#166). A row already refused keeps the reason it has: the specific one is
# always the more useful, and it is the one the player can do something about.
func _refuse_while(button: Button, refused: bool, reason: String) -> void:
	if not refused or button.disabled:
		return
	button.disabled = true
	button.tooltip_text = UiText.wrap(reason)


# Esc RESUMES -- the key that opened the card closes it, which is the one binding a player tries
# without being told. It was dead here for the same reason it was dead on the settings page: this
# card never answered ui_cancel, and game._input stands down while any modal is up.
func _on_cancel() -> bool:
	chosen.emit(Choice.RESUME)
	return true
