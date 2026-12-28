extends ModalCard
class_name MissionSelectScreen

# The game's front door (#96 slice 2) -- the first thing that appears, replacing the hardcoded
# TestBoard game._ready used to spawn. NOT a main menu yet: no title art, no options, no save
# slots. It answers one question -- which board are we playing? -- and is the thing a real main
# menu grows out of.
#
# There is ONE board resource, ScenarioData. A "mission" is a scenario saved under
# Scenarios/missions/; a fixture is one saved under Scenarios/fixtures/. The folder is the only
# difference, and objectives (slices 3-4) land on ScenarioData directly rather than in a wrapper
# resource -- a mission and its board are 1:1, so a wrapper would be an extra hop, not a split.
#
# Signal-based rather than awaited (unlike MissionEndBanner): this screen outlives
# any single choice -- MissionController reopens it every time a mission ends.
#
# The ModalCard surface that is NOT a card: a full-screen takeover, so it is UNFRAMED (no panel or
# margin, the content column sits straight in the centre) and it does NOT claim ModalLock -- it is
# not a modal, and a Game left DISABLED behind it would never run the mission picked next
# (pinned by test_return_to_title_lands_on_the_menu_with_the_game_thawed).
#
# IT OVERRIDES THE FRAME STEP so the column FILLS the height instead of shrink-wrapping (#723).
# The base's unframed path returns a bare CenterContainer, which centres its child at the child's
# MINIMUM size -- so a column taller than the viewport overflows BOTH edges with no scrollbar, and
# the rows added last are the ones that fall off. Measured at 778px against a 720px design space
# with no save on disk, 832 with one: "Send Feedback" and "Quit Game" were below the bottom edge,
# which is why the title screen read as having no feedback door at all. #418's bug, one screen over.
#
# This is NOT window-size dependent, and that is why it needed fixing rather than shrugging at:
# GameSurface lays the UI out in a fixed DESIGN space (#659) that is exactly 1280x720 for ANY 16:9
# window, so a maximised 1440p monitor has the same 720px to spend as the dev's editor does.

signal mission_chosen(path: String)
signal campaign_chosen(campaign_name: String)   # #1724
signal load_game_chosen
signal sandbox_chosen
signal glossary_chosen
signal settings_chosen
signal credits_chosen
signal feedback_chosen
signal quit_chosen

const BUTTON_WIDTH := 360
const LIST_ROW_HEIGHT := 40
const QUIT_GAP := 8   # over Quit Game, on top of the column's own separation

# The dev gallery (#1689).
const GALLERY_COLUMNS := 5
const GALLERY_TILE_HEIGHT := 176
const GALLERY_MENU_WIDTH := 200
const GALLERY_MARGIN := 24
const TILE_PATH_META := &"board_path"
const FOE_ICON := preload("res://Art/Icons/BoardIcons/FoeIcon.png")
const FACT_INK := Color(0.72, 0.72, 0.8)

var _game: Node = null
var _campaigns: Array[String] = []
var _gallery_paths: Array[String] = []
var _tiles: Dictionary = {}   # board path -> its tile's {picture, wait, facts, weathers}

func _init() -> void:
	claims_modal_lock = false
	framed = false
	# OPAQUE, and that is LOAD-BEARING rather than styling: MissionController.abandon_mission
	# deliberately leaves the abandoned board standing and relies on this to hide it.
	backdrop_color = Color(0.06, 0.06, 0.09)
	card_z_index = UiLayers.MENU_SCREEN
	content_alignment = BoxContainer.ALIGNMENT_BEGIN
	content_separation = 10
	title_font_size = 36
	button_size = Vector2(BUTTON_WIDTH, 44)

# Takes the Game node rather than a parent, for the reason PauseMenu.show_menu does -- one
# construction convention across every ModalCard, even the one that does not lock.
# `dev_tools` gates only what the SCREEN can gate: the Sandbox row, which is a hardcoded row with
# no list behind it, and the empty-state wording. It deliberately does NOT filter `other_paths` --
# WHICH boards belong in each list is MissionController's one answer (#860), and re-asking it here
# would be a second place to change when that rule moves. This screen renders what it is handed.
# `campaigns` are names (Campaign.saved_campaigns), drawn in the dev gallery only (#1724).
static func open(game_node: Node, mission_paths: Array[String], other_paths: Array[String],
		dev_tools := true, campaigns: Array[String] = []) -> MissionSelectScreen:
	var screen := MissionSelectScreen.new()
	game_node.card_layer.add_child(screen)
	screen._game = game_node
	screen._campaigns = campaigns
	screen._build(mission_paths, other_paths, dev_tools)
	return screen

# Branding sits between the backdrop and the content column -- which is exactly what the base's
# _build_branding step is for; adding it after _build_chrome would draw it over the menu.
func _build_branding() -> void:
	var logo := TextureRect.new()
	logo.texture = preload("res://Art/UI/Logo.png")
	logo.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	logo.position = Vector2(24, 24)
	logo.mouse_filter = Control.MOUSE_FILTER_IGNORE   # never eat a click meant for a button
	add_child(logo)
	# The build stamp (#134) -- the title screen names the build, same one-source read as the HUD.
	var version := Label.new()
	version.text = "v" + Build.version()
	version.add_theme_font_size_override("font_size", 12)
	version.add_theme_color_override("font_color", Color(1, 1, 1, 0.5))
	version.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(version)
	version.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT, Control.PRESET_MODE_MINSIZE, 12)

# Full-rect instead of the base's CenterContainer, so the column has the whole viewport to lay out
# in and the list below can absorb whatever the fixed rows leave. See the header for what the
# shrink-wrapped version did. Horizontal centring moves to the column itself, in _build.
func _build_frame() -> Container:
	var frame := MarginContainer.new()
	frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	frame.add_theme_constant_override("margin_top", margin_v)
	frame.add_theme_constant_override("margin_bottom", margin_v)
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE   # never eat a click meant for a button
	add_child(frame)
	return frame

func _build(mission_paths: Array[String], other_paths: Array[String], dev_tools := true) -> void:
	var column := _build_chrome()
	if dev_tools:
		_build_gallery(column, mission_paths, other_paths)   # #1689: a dev build gets the gallery
		return
	# The centring the CenterContainer used to do, on the axis that still wants it. Vertically the
	# column now FILLS, which is the whole point of the frame override.
	column.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_build_title(column, "SELECT MISSION")

	# The list scrolls: scenarios + fixtures accumulate, and an unbounded column would run off
	# the viewport with no way to reach the bottom entries.
	#
	# ITS HEIGHT IS WHAT THE FIXED ROWS LEAVE, never a number of its own (#723). A fixed 420 here
	# is what pushed the column past the bottom edge, and any row added below -- #724's reorder,
	# a new page -- would have pushed it further with nothing to notice. Expanding instead means
	# the list is the part that gives, which is right: it is the only region that can scroll.
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(BUTTON_WIDTH + 16, 0)
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	column.add_child(scroll)

	var list := VBoxContainer.new()
	list.add_theme_constant_override("separation", 6)
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(list)

	if mission_paths.is_empty():
		var hint := Label.new()
		# TWO empty states since #860, and the old text lies in the new one: a shipped build with
		# nothing ticked has missions on disk, so telling the reader to go save one is wrong.
		if dev_tools:
			hint.text = "No missions yet — save a scenario named  missions/<name>"
		else:
			hint.text = "No missions available in this build."
		hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		hint.modulate = Color(0.7, 0.7, 0.75)
		list.add_child(hint)
	else:
		_add_section(list, "MISSIONS")
		for path in mission_paths:
			_add_board_button(list, path, Color(1, 1, 1))

	# Everything outside missions/ -- root playtest saves and fixtures/. Dimmer, and below the
	# missions, but selectable: during development these ARE the content.
	if not other_paths.is_empty():
		_add_section(list, "SCENARIOS & FIXTURES")
		for path in other_paths:
			_add_board_button(list, path, Color(0.72, 0.72, 0.78))

	column.add_child(HSeparator.new())
	_add_fixed_rows(column, dev_tools)


# The rows under the board list, shared by both layouts so neither can lose one. The rows the pause
# card also has come in its order (#724, PauseMenu._build).
func _add_fixed_rows(column: Container, dev_tools: bool) -> void:
	# The way back into a saved battle (#144). Only offered when a slot is actually filled --
	# unlike the pause menu's greyed row, a stranger on the title screen with no saves has
	# nothing this row could teach.
	if ScenarioManager.any_save_exists():
		_add_button(column, "Load Game", func(): load_game_chosen.emit())

	# Dev scaffolding, deliberately last: TestBoard is no longer the boot path, but it is still
	# the fastest way onto a board with units on it. GATED since #860 -- it had shipped to every
	# exported build, one row under the fixtures its own comment calls development content.
	if dev_tools:
		_add_button(column, "Sandbox (Test Board)", func(): sandbox_chosen.emit(), Color(0.72, 0.72, 0.78))

	column.add_child(HSeparator.new())

	# The options page (#350), beside the reference page and for the same reason -- a preference
	# set before the first mission is one the player never has to pause to find.
	_add_button(column, "Settings", func(): settings_chosen.emit())

	# The reference page (#135): readable before ever starting a mission, so a stranger can meet
	# the vocabulary before the vocabulary meets them.
	_add_button(column, "Glossary", func(): glossary_chosen.emit())

	# Who made what in this build (#139). Two of its rows are licence CONDITIONS rather than
	# courtesies, so this row is what keeps the build inside the terms it was granted under.
	_add_button(column, "Credits", func(): credits_chosen.emit())

	# Someone who bounces off this screen without ever starting a mission still has something to
	# tell us, and it is the one thing a mid-battle pause menu can never collect (#131).
	_add_button(column, "Send Feedback", func(): feedback_chosen.emit())

	# The way out stands apart at the bottom, as it does on the pause card.
	var gap := Control.new()
	gap.custom_minimum_size.y = QUIT_GAP
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(gap)
	_add_button(column, "Quit Game", func(): quit_chosen.emit(), Color(0.85, 0.6, 0.6))

func _add_section(parent: Control, text: String) -> void:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", 14)
	label.modulate = Color(0.6, 0.6, 0.68)
	parent.add_child(label)

# Label = the path the dev typed when saving, minus the Scenarios/ root and the extension --
# so "missions/Camp" reads as "Camp" and "fixtures/SquadJoinLeave" keeps its folder.
func _add_board_button(parent: Container, path: String, tint: Color) -> void:
	var label := path.trim_prefix(ScenarioManager.SCENARIO_DIR).trim_suffix(".tres")
	var button := _add_button(parent, label.trim_prefix("missions/"),
		func(): mission_chosen.emit(path), tint)
	button.custom_minimum_size.y = LIST_ROW_HEIGHT   # list rows sit tighter than the action buttons

# ==============================================================================
#  The dev gallery (#1689)
# ==============================================================================

# Dev builds only: the fixed rows in a left column, and every board as a tile with its picture,
# facts and weathers. The pictures come from BoardShots' cache and fill in behind this screen.
func _build_gallery(column: VBoxContainer, mission_paths: Array[String], other_paths: Array[String]) -> void:
	var margin := MarginContainer.new()
	margin.size_flags_vertical = Control.SIZE_EXPAND_FILL
	margin.add_theme_constant_override("margin_left", GALLERY_MARGIN)
	margin.add_theme_constant_override("margin_right", GALLERY_MARGIN)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(margin)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", GALLERY_MARGIN)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_child(row)

	var menu := VBoxContainer.new()
	menu.custom_minimum_size.x = GALLERY_MENU_WIDTH
	menu.alignment = BoxContainer.ALIGNMENT_END
	menu.add_theme_constant_override("separation", 6)
	menu.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(menu)
	button_size = Vector2(GALLERY_MENU_WIDTH, 28)
	_add_button(menu, "Re-shoot all", _reshoot_all, Color(0.72, 0.72, 0.78))
	menu.add_child(HSeparator.new())
	button_size = Vector2(GALLERY_MENU_WIDTH, 34)
	_add_fixed_rows(menu, true)

	var body := VBoxContainer.new()
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(body)
	_build_title(body, "SELECT MISSION")
	if mission_paths.is_empty():
		var hint := Label.new()
		hint.text = "No missions yet — save a scenario named  missions/<name>"
		hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		hint.modulate = Color(0.7, 0.7, 0.75)
		body.add_child(hint)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	body.add_child(scroll)
	var sections := VBoxContainer.new()
	sections.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sections.add_theme_constant_override("separation", 6)
	scroll.add_child(sections)

	if not _campaigns.is_empty():
		_add_campaigns(sections)
	var keys: Array[String] = []
	if not mission_paths.is_empty():
		var grid := _add_tile_grid(sections, "MISSIONS")
		for path: String in mission_paths:
			keys.append(_add_tile(grid, path, Color(1, 1, 1)))
	if not other_paths.is_empty():
		var grid := _add_tile_grid(sections, "SCENARIOS & FIXTURES")
		for path: String in other_paths:
			keys.append(_add_tile(grid, path, Color(0.78, 0.78, 0.84)))
	_gallery_paths = mission_paths + other_paths
	if keys.is_empty() or not BoardShots.can_shoot():
		return   # a process that cannot shoot never prunes either: a test run must not empty the cache
	BoardShots.prune(keys)
	_fill_gallery()


# One row per campaign (#1724): its name, mission count and the chain in the facts ink. A campaign that
# cannot start is greyed with the reason.
func _add_campaigns(parent: Container) -> void:
	_add_section(parent, "CAMPAIGNS")
	for campaign_name: String in _campaigns:
		var campaign := Campaign.resolve(campaign_name)
		if campaign == null:
			continue
		var button := _add_button(parent, "", func(): campaign_chosen.emit(campaign_name))
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.custom_minimum_size = Vector2(0, LIST_ROW_HEIGHT + 4)
		var refusal := campaign.start_block_reason()
		if refusal != "":
			button.disabled = true
			button.tooltip_text = UiText.wrap(refusal)
		var face := HBoxContainer.new()
		face.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 8)
		face.add_theme_constant_override("separation", 12)
		face.mouse_filter = Control.MOUSE_FILTER_IGNORE
		button.add_child(face)
		var label := Label.new()
		var count := campaign.steps.size()
		label.text = "%s — %d mission%s" % [campaign_name, count, "" if count == 1 else "s"]
		label.add_theme_font_size_override("font_size", 14)
		label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		face.add_child(label)
		var names: Array = campaign.mission_paths().map(
				func(path: String) -> String: return ScenarioManager.display_name(path).trim_prefix("missions/"))
		var chain := _fact(null, "  ·  ".join(names), "The missions, in order")
		chain.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		chain.clip_contents = true
		chain.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		face.add_child(chain)
	parent.add_child(HSeparator.new())


func _add_tile_grid(parent: Container, heading: String) -> GridContainer:
	_add_section(parent, heading)
	var grid := GridContainer.new()
	grid.columns = GALLERY_COLUMNS
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	parent.add_child(grid)
	return grid


# One board: a button whose face is the picture, the name, the facts row and the weather symbols.
# Returns the board file's cache key.
func _add_tile(grid: Container, path: String, tint: Color) -> String:
	var button := _add_button(grid, "", func(): mission_chosen.emit(path), tint)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.custom_minimum_size = Vector2(0, GALLERY_TILE_HEIGHT)
	button.clip_contents = true
	button.set_meta(TILE_PATH_META, path)
	var face := VBoxContainer.new()
	face.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 5)
	face.add_theme_constant_override("separation", 1)
	face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	button.add_child(face)

	var blank := ColorRect.new()
	blank.color = Color(0.12, 0.12, 0.15)
	blank.size_flags_vertical = Control.SIZE_EXPAND_FILL
	blank.mouse_filter = Control.MOUSE_FILTER_IGNORE
	face.add_child(blank)
	var picture := TextureRect.new()
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	picture.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	blank.add_child(picture)
	var wait := Label.new()
	wait.add_theme_font_size_override("font_size", 11)
	wait.modulate = Color(0.6, 0.6, 0.68)
	wait.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	wait.grow_horizontal = Control.GROW_DIRECTION_BOTH
	wait.grow_vertical = Control.GROW_DIRECTION_BOTH
	blank.add_child(wait)

	var label := Label.new()
	label.text = path.trim_prefix(ScenarioManager.SCENARIO_DIR).trim_suffix(".tres").trim_prefix("missions/")
	label.add_theme_font_size_override("font_size", 14)
	label.clip_text = true
	face.add_child(label)
	var facts := _tile_row(8)
	face.add_child(facts)
	var weathers := _tile_row(6)
	face.add_child(weathers)

	_tiles[path] = {"picture": picture, "wait": wait, "facts": facts, "weathers": weathers}
	var key := BoardShots.key_of(path)
	_show_tile(path, BoardShots.entry(key))
	return key


# Fills a tile from its cache entry; an empty entry is the placeholder.
func _show_tile(path: String, shot: Dictionary) -> void:
	var tile: Dictionary = _tiles[path]
	var facts: HBoxContainer = tile["facts"]
	var weathers: HBoxContainer = tile["weathers"]
	for row: HBoxContainer in [facts, weathers]:
		for child: Node in row.get_children():
			row.remove_child(child)
			child.queue_free()
	(tile["picture"] as TextureRect).texture = shot.get("texture")
	(tile["wait"] as Label).text = "" if not shot.is_empty() else (
			"shooting…" if BoardShots.can_shoot() else "no picture")
	if shot.is_empty():
		return
	var size: Vector2i = shot["size"]
	facts.add_child(_fact(null, "%dx%d" % [size.x, size.y], "Board size"))
	for objective: MissionRules.Objective in shot["objectives"]:
		facts.add_child(_fact(_objective_icon(objective), "",
				String(MissionRules.Objective.keys()[objective]).capitalize()))
	var foes: int = shot["foes"]
	facts.add_child(_fact(FOE_ICON, str(foes), "%d foes" % foes))
	var deploy: int = shot["deploy"]
	if deploy != BoardShots.NO_DEPLOY:
		facts.add_child(_fact(ZoneMarks.EMBLEMS[ZoneManager.Kind.DEPLOYMENT], str(deploy), "Deploy %d" % deploy))
	for kind: Weather.Kind in shot["weathers"]:
		weathers.add_child(WeatherSymbol.make(kind))


func _tile_row(separation: int) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.custom_minimum_size.y = 18
	row.add_theme_constant_override("separation", separation)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return row


# A board's objective as the board draws its zone; Rout has no zone, so it wears the attack's icon.
static func _objective_icon(objective: MissionRules.Objective) -> Texture2D:
	var zone := MissionRules.zone_kind_of_objective(objective)
	return AttackAction.ATTACK_ICON if zone == MissionRules.NO_ZONE else ZoneMarks.EMBLEMS[zone]


# One fact: an icon and a number, or text alone. PASS lets its tooltip show and the tile take the click.
func _fact(icon: Texture2D, text: String, tip: String) -> HBoxContainer:
	var fact := HBoxContainer.new()
	fact.add_theme_constant_override("separation", 2)
	fact.tooltip_text = tip
	fact.mouse_filter = Control.MOUSE_FILTER_PASS
	if icon != null:
		var rect := TextureRect.new()
		rect.texture = icon
		rect.custom_minimum_size = Vector2(16, 16)
		rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		fact.add_child(rect)
	if text != "":
		var label := Label.new()
		label.text = text
		label.add_theme_font_size_override("font_size", 11)
		label.modulate = FACT_INK
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		fact.add_child(label)
	return fact


func _fill_gallery() -> void:
	if not BoardShots.can_shoot():
		return
	var shots := BoardShots.live
	if not shots.shot_ready.is_connected(_on_shot_ready):
		shots.shot_ready.connect(_on_shot_ready)
	shots.fill(_game, _gallery_paths, self)


func _on_shot_ready(path: String) -> void:
	if _tiles.has(path):
		_show_tile(path, BoardShots.entry(BoardShots.key_of(path)))


func _reshoot_all() -> void:
	BoardShots.forget_all()
	for path: String in _tiles:
		_show_tile(path, {})
	_fill_gallery()
