extends RosterScreen
class_name PreMissionScreen

# The pre-mission screen (#740 + #743) -- the menu the player stands in while the phase #739 opened
# is running. Five regions: from his sketch, the roster's cards top-left, the stash down the right
# side, and along the bottom the force they have placed with the mission's contract cut into it; and
# above the stash the board's conditions, its weather and the air's reading (#1324).
#
# A ModalCard that is NOT a card, the way MissionSelectScreen is not: unframed, opaque, and it does
# NOT claim ModalLock -- the board underneath has to keep running, because Tab swaps to it.
#
# IT LOCKS THE BOARD BY JOINING game.menu_is_up(), NOT BY EATING CLICKS. battle3d's click door and
# game's _unhandled_input both gate on _board_locked_for_player, and so does the camera rig, whose
# WASD poll no Control can catch -- so one predicate covers them all. See game.menu_is_up.
#
# THE BACKDROP IS OPAQUE AND THAT IS LOAD-BEARING: nothing is frozen behind it, so CameraController's
# WASD poll and HoverPresenter._process are still running. Translucent, the player would watch the
# board pan under their menu. MissionSelectScreen carries the same rule for a different reason.
#
# HIDDEN, NEVER FREED, for the board preview -- the scroll position and anything open survive the
# look. MissionController owns the lifecycle and closes it at every exit: commit, reset (F2, a board
# swap, Load Game) and abandon, which needs its own because it never reaches clear_board.
#
# EVERY REGION THAT CAN GROW BOUNDS ITS OWN BODY (#418's law): the card grid, the stash, the contract
# list and the deployed force each scroll inside a fixed region rather than pushing the layout. The
# contract's is the one he asked for by name -- a board may author any number of conditions.
#
# THE GRID ORDERS ITSELF (#1089): deployed first, opening A-Z. A toggle moves a card only as far as the
# line between the two groups, so the deployed line keeps deploy order -- a stable partition of the
# order already on screen, never a re-sort. The order is the screen's alone: the controller's roster
# stays in entry order, which the restart buffer indexes by.

# THE BAND'S HEIGHT IS WHAT THE ROSTER DOES NOT GET, and that makes it the roster's row budget as
# much as the band's own (#977). What is left after the screen's margins, this, and the region chrome
# is the card grid's VIEWPORT, and a viewport that lands mid-card clips a row -- which at 210 cost
# exactly the 2 px of a deployed card's outline, so the second row read as drawn wrong rather than as
# scrolled past. The window is the gap between rows: the viewport has to seat two whole rows and stop
# before the third starts, i.e. land in [2*pitch - sep, 3*pitch - sep) where a pitch is a card plus
# the grid's v_separation. 202 put it in the middle of that window rather than flush against an
# edge, because CARD_HEIGHT is a MINIMUM the card's own content has already grown past once; 194
# since #1089, whose Reset order button makes the roster header 8 px taller (dev: the band pays it).
# tests/ui/test_pre_mission_screen.gd is where that constraint is a law rather than this comment.
const BAND_HEIGHT := 194
const CONTRACT_WIDTH := 296

# The deployed-force ring hugs the CHARACTER, not its canvas -- the ink runs in the lower half of
# every 32x32 map sprite, so a ring sized to the canvas frames padding. The MEASUREMENT moved to
# MapSpriteInk when #930's aura ring became its second consumer at a different size; window_offset()
# reproduces the (-4, -11) that used to be spelled out here, and test_aura_ring pins that it still does.
const RING := 28
const RING_WINDOW := 24
const RING_STAR := 12   # a VIP's star on the ring's shoulder, with its disc (#1456)

# A squad block's heading label, found by NODE rather than by its wording. The strip test has to
# find the title to check it draws in full, and it used to find it by matching the word the title
# said -- so renaming "unsquadded" to "solo" reported a MISSING title rather than a renamed one.
# The words on this screen are the dev's to change; this identity is not.
const SQUAD_TITLE_NODE := "SquadTitle"

# How long a card glides to its new slot when the grid reorders (#1089). A GameKnobs row (Mission
# tab); zero snaps.
static var CARD_SLIDE_SECONDS := 0.2

var _controller: MissionController
var _reset_order_button: Button
# Where each card stood before the last reorder, held until the grid lays the new order out.
var _slide_origin: Dictionary[PreMissionCard, Vector2] = {}
var _slide: Tween
var _weather_value: Label
var _weather_row: HBoxContainer   # carries the draw's tooltip (#1509)
var _weather_symbol: HBoxContainer   # holds the weather's WeatherSymbol (#1690)
var _weather_does: VBoxContainer   # what the weather does to units and the ground (#1660), rebuilt per weather
var _wind_value: Label
var _wind_does: VBoxContainer   # what the wind does to gas and a shove (#1660), rebuilt per wind
# The air's reading (#1324): its rows' box, which carries the glossary tooltip, and per substance id
# its [name, percent, steps] labels. Built once, since Atmosphere.SUBSTANCES is a const.
var _air_box: VBoxContainer
var _air_rows: Dictionary[String, Array] = {}
var _squads_row: HFlowContainer
var _objectives_box: VBoxContainer
var _begin_button: Button
var _force_count: Label
var _force_strip_count: Label


func _init() -> void:
	claims_modal_lock = false
	framed = false
	backdrop_color = Color(0.06, 0.06, 0.09)   # opaque -- see the header
	card_z_index = UiLayers.MENU_SCREEN


static func open(game_node: Node, controller: MissionController) -> PreMissionScreen:
	var screen := PreMissionScreen.new()
	screen._controller = controller
	screen._game = game_node
	game_node.card_layer.add_child(screen)
	screen._build(game_node)
	return screen


func _build(game_node: Node) -> void:
	var content := _build_chrome(game_node)

	var columns := HBoxContainer.new()
	columns.add_theme_constant_override("separation", REGION_GAP)
	columns.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.add_child(columns)

	var left := VBoxContainer.new()
	left.add_theme_constant_override("separation", REGION_GAP)
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	columns.add_child(left)
	left.add_child(_build_roster()[0])
	left.add_child(_build_band())

	# The right column: the conditions take what they need and the stash scrolls in the rest, so the
	# left column's band and roster budget never see them.
	var right := VBoxContainer.new()
	right.add_theme_constant_override("separation", REGION_GAP)
	right.size_flags_vertical = Control.SIZE_EXPAND_FILL
	columns.add_child(right)
	right.add_child(_build_conditions())
	right.add_child(_build_stash())
	refresh()


# --- what the shared half asks --------------------------------------------------------------------

func _loadout() -> Loadout:
	return _controller.loadout()


func _units() -> Array[Unit]:
	return _controller.roster_units()


func _air() -> Dictionary:
	return _controller.game.scenario_manager.air_reading()


func _note_edit() -> void:
	_controller.game.scenario_manager.note_play()   # the dev header counts a loadout edit (#1182)


func _make_card(unit: Unit) -> PreMissionCard:
	var card := PreMissionCard.build(unit, _loadout(), _controller, _judge_move, _perform_move, _may_lift)
	card.deploy_toggled.connect(_on_deploy_toggled)
	return card


# --- regions -------------------------------------------------------------------------------------

func _build_roster() -> Array:
	var parts := super()
	_force_count = parts[2]
	_reset_order_button = Button.new()
	_reset_order_button.text = "Reset order"
	_reset_order_button.tooltip_text = UiText.wrap(
		"Put the cards back in alphabetical order, deployed first.")
	_reset_order_button.add_theme_font_size_override("font_size", 11)
	_reset_order_button.pressed.connect(_on_reset_order)
	(parts[3] as HBoxContainer).add_child(_reset_order_button)
	return parts


# What the board is fought under (#1324): its weather, and the air's reading in Atmosphere's two
# groups, so the player can see before the battle what a carving will draw from. The air's rows are
# fixed, since the substances are a const; under the weather sit what it does to units and the ground
# (#1660), a few lines bounded by the reactions its element fires, so this region does not scroll.
# The wind follows (#1660), with at most two lines: its drift and its lean on a shove.
func _build_conditions() -> Control:
	var parts := _region("CONDITIONS", STASH_WIDTH)
	var column: VBoxContainer = parts[1]

	var weather := _condition_row("Weather")
	_weather_value = weather[1]
	_weather_row = weather[0]
	_weather_symbol = HBoxContainer.new()
	_weather_symbol.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_weather_row.add_child(_weather_symbol)
	_weather_row.move_child(_weather_symbol, _weather_value.get_index())
	column.add_child(weather[0])

	_weather_does = VBoxContainer.new()
	_weather_does.add_theme_constant_override("separation", 0)
	column.add_child(_weather_does)

	var wind := _condition_row("Wind")
	_wind_value = wind[1]
	column.add_child(wind[0])

	_wind_does = VBoxContainer.new()
	_wind_does.add_theme_constant_override("separation", 0)
	column.add_child(_wind_does)

	_air_box = VBoxContainer.new()
	_air_box.add_theme_constant_override("separation", 2)
	_air_box.tooltip_text = UiText.wrap(Glossary.short(Glossary.Term.ATMOSPHERE))
	column.add_child(_air_box)
	for group: String in Atmosphere.GROUPS:
		var heading := Label.new()
		heading.text = group
		heading.add_theme_font_size_override("font_size", 10)
		heading.add_theme_color_override("font_color", QueueStyle.ink(QueueStyle.Role.FRAME_TEXT))
		_air_box.add_child(heading)
		for id: String in Atmosphere.GROUPS[group]:
			var row := _condition_row(SubstanceCatalog.name_of(id))
			var steps := _value_label()
			(row[0] as HBoxContainer).add_child(steps)
			# The weather that moved this substance, blank when none did (#1324).
			var cause := _value_label()
			cause.add_theme_color_override("font_color", QueueStyle.ink(QueueStyle.Role.FRAME_TEXT))
			(row[0] as HBoxContainer).add_child(cause)
			_air_rows[id] = [row[2], row[1], steps, cause]
			_air_box.add_child(row[0])
	return parts[0]


# A name on the left and its value beside it, the stash rows' shape: the name clips and expands, so a
# long one can never widen the region. [line, value, name].
func _condition_row(title: String) -> Array:
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 6)
	var name_label := Label.new()
	name_label.text = title
	name_label.clip_text = true
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_label.add_theme_font_size_override("font_size", 11)
	name_label.add_theme_color_override("font_color", QueueStyle.ink(QueueStyle.Role.FRAME_TEXT))
	line.add_child(name_label)
	var value := _value_label()
	line.add_child(value)
	return [line, value, name_label]


func _value_label() -> Label:
	var label := Label.new()
	label.add_theme_font_size_override("font_size", 11)
	label.add_theme_color_override("font_color", QueueStyle.ink(QueueStyle.Role.TITLE_TEXT))
	return label


func _build_band() -> Control:
	var band := HBoxContainer.new()
	band.add_theme_constant_override("separation", REGION_GAP)
	band.custom_minimum_size.y = BAND_HEIGHT

	var force := _region("DEPLOYED FORCE")
	_squads_row = HFlowContainer.new()
	_squads_row.add_theme_constant_override("h_separation", 14)
	_squads_row.add_theme_constant_override("v_separation", 10)
	_scroller(force[1], _squads_row)
	_force_strip_count = force[2]
	band.add_child(force[0])

	band.add_child(_build_contract())
	return band


func _build_contract() -> Control:
	var parts := _region("CONTRACT", CONTRACT_WIDTH)

	_objectives_box = VBoxContainer.new()
	_scroller(parts[1], _objectives_box)

	var exits := VBoxContainer.new()
	exits.add_theme_constant_override("separation", 5)
	parts[1].add_child(exits)

	_begin_button = _primary_button("Begin Mission", _on_begin)
	exits.add_child(_begin_button)

	var pair := HBoxContainer.new()
	pair.add_theme_constant_override("separation", 5)
	exits.add_child(pair)
	pair.add_child(_exit_button("Board", "Look at the board you are about to fight over (Tab).",
		_controller.toggle_deployment_menu))
	pair.add_child(_exit_button("Leave", "Abandon this mission and go back to Mission Select.",
		_controller.abandon_mission))
	return parts[0]


func _exit_button(text: String, tip: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.tooltip_text = UiText.wrap(tip)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.add_theme_font_size_override("font_size", 11)
	button.pressed.connect(action)
	return button


# --- state ---------------------------------------------------------------------------------------

# The board preview (#731 ruling 6). set_process_input goes with the visibility, because ModalCard's
# _input has no visibility guard of its own -- a hidden card still receives ui_cancel, which is
# harmless only while this screen declines to take it, and would silently break the moment it did.
func set_shown(shown: bool) -> void:
	visible = shown
	set_process_input(shown)
	if shown:
		refresh()


# Everything the screen draws, re-read. Called on show rather than wired to signals: the menu and the
# board are never on screen together, so there is no window in which a stale card is visible.
func refresh() -> void:
	super()
	_refresh_conditions()
	_refresh_squads()
	_refresh_contract()
	_refresh_counts()


# Deployed first, each group keeping the order it already has. That one partition IS the toggle's
# rule: a deploy lands at the end of the deployed line and an undeploy at the head of the reserve,
# so a card moves only as far as the line between them -- and a toggle made on the board settles
# the same way when the screen comes back.
#
# The cards MOVE, never rebuild, so each keeps its own state through the shuffle.
#
# A roster VIP comes before either group (#1456): locked to the first slots, as the dev ruled, and
# kept there through every toggle and Reset order.
func _settle_order(slide: bool) -> void:
	var vips: Array[PreMissionCard] = []
	var placed: Array[PreMissionCard] = []
	var waiting: Array[PreMissionCard] = []
	for card in _cards:
		if _controller.is_forced(card.unit):
			vips.append(card)
		elif _controller.game.is_deployed(card.unit):
			placed.append(card)
		else:
			waiting.append(card)
	_cards = vips
	_cards.append_array(placed)
	_cards.append_array(waiting)

	var moved := false
	for i in _cards.size():
		if _cards[i].get_index() != i:
			moved = true
			break
	if not moved:
		return
	if slide and CARD_SLIDE_SECONDS > 0.0:
		var first := _slide_origin.is_empty()
		for card in _cards:
			if not _slide_origin.has(card):
				_slide_origin[card] = card.position   # mid-flight, if a slide is still running
		if first:
			_grid.sort_children.connect(_slide_in, CONNECT_ONE_SHOT)
	if _slide != null:
		_slide.kill()
		_slide = null
	for i in _cards.size():
		_grid.move_child(_cards[i], i)


# Run by the grid's own sort, so every card already stands on the slot the container gave it: take
# each back to where it was and glide it home. The container stays the one answer to where a slot is.
func _slide_in() -> void:
	var origin := _slide_origin
	_slide_origin = {}
	for key in origin:   # untyped: a typed loop variable dies on a freed card before any check runs
		if not is_instance_valid(key):
			continue
		var card := key as PreMissionCard
		var home := card.position
		if home.is_equal_approx(origin[card]):
			continue
		if _slide == null:
			_slide = create_tween().set_parallel(true)
		card.position = origin[card]
		_slide.tween_property(card, "position", home, CARD_SLIDE_SECONDS) \
				.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	if _slide != null:
		# A re-sort mid-slide leaves a card on a stale target; one more sort at the end puts it right.
		_slide.finished.connect(_grid.queue_sort)


# Read off ScenarioManager.air_reading() rather than a BoardContext: it is what game._board() hands the
# resolver, so the reading shown is the reading every carving will be resolved against -- the weather's
# nudge included, with the weather named on each row it moved and its lines atop the box's tooltip.
func _refresh_conditions() -> void:
	var sm: ScenarioManager = _controller.game.scenario_manager
	var weather: Weather.Kind = sm.current_weather
	var reading := sm.air_reading()
	_weather_value.text = Weather.display_name(weather)
	for old: Node in _weather_symbol.get_children():
		_weather_symbol.remove_child(old)
		old.queue_free()
	var symbol := WeatherSymbol.make(weather)
	symbol.mouse_filter = Control.MOUSE_FILTER_IGNORE   # the row's own tooltip names the draw
	_weather_symbol.add_child(symbol)
	# A board that draws its weather (#1509) says so, and from what: the draw is shown before the commit,
	# so the player can read it as the circumstance it is. The row's labels let the hover through to it.
	var odds := sm.current_weather_odds
	_weather_row.tooltip_text = UiText.wrap("Drawn when the mission started, from %s." % WeatherDraw.odds_text(odds)) \
			if WeatherDraw.draws(odds) else ""
	_fill_lines(_weather_does, what_the_weather_does(weather))
	_wind_value.text = wind_text(sm.current_wind, sm.current_wind_direction)
	_fill_lines(_wind_does, what_the_wind_does(sm.current_wind, sm.current_wind_direction))
	for id: String in _air_rows:
		var labels: Array = _air_rows[id]
		(labels[1] as Label).text = Atmosphere.percent_text(id, reading)
		(labels[2] as Label).text = Atmosphere.steps_text(id, reading)
		(labels[3] as Label).text = Weather.display_name(weather) if Atmosphere.weather_moves(id, weather) else ""
	var tip := Glossary.short(Glossary.Term.ATMOSPHERE)
	var lines := Atmosphere.weather_lines(weather)
	if not lines.is_empty():
		tip = "\n".join(lines) + "\n\n" + tip
	_air_box.tooltip_text = UiText.wrap(tip)


# What a weather does, for the conditions box (#1660): what the sky is a source of, the soak it gives a
# unit at the end of its turn, then what it strikes the ground with and from when, one line per
# reaction that strike fires.
static func what_the_weather_does(kind: Weather.Kind) -> Array[String]:
	var lines: Array[String] = []
	var source := source_line(kind)
	if source != "":
		lines.append(source)
	var rules := WeatherRules.for_kind(kind)
	if rules == null:
		return lines
	if rules.state != Elemental.State.NONE:
		lines.append("Units end their turn %s." % Elemental.state_display_name(rules.state))
	var strikes := Glossary.strike_lines(WeatherStrike.reactions(rules.ground))
	if not strikes.is_empty():
		var when := "Each round's end"
		if rules.ground_from == 0:
			when = "From the start and each round's end"
		elif rules.ground_from > 1:
			when = "From the end of round %d" % rules.ground_from
		lines.append("%s, %s hits the ground:" % [when, Elemental.display_name(rules.ground).to_lower()])
		for line in strikes:
			lines.append("   " + line)
	return lines


# What the sky supplies every carving under it (SubstanceMap.weathers, #1660), or "" for a weather
# whose row is empty.
static func source_line(kind: Weather.Kind) -> String:
	var names: Array[String] = []
	for id: String in SubstanceMap.authored().of_weather(kind):
		names.append(SubstanceCatalog.name_of(id).to_lower())
	if names.is_empty():
		return ""
	return "The %s is a source of %s for a carving." % [Weather.display_name(kind).to_lower(), " and ".join(names)]

# A rules line per Label, small and wrapping, in place of whatever the box held.
func _fill_lines(box: VBoxContainer, lines: Array[String]) -> void:
	for child in box.get_children():
		box.remove_child(child)
		child.free()
	for text in lines:
		var label := Label.new()
		label.text = text
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.add_theme_font_size_override("font_size", 10)
		label.add_theme_color_override("font_color", QueueStyle.ink(QueueStyle.Role.FRAME_TEXT))
		box.add_child(label)


# The Wind row's value: "Calm", or the strength and which way it blows ("Gale, toward east").
static func wind_text(kind: Wind.Kind, direction: Wind.Direction) -> String:
	if kind == Wind.Kind.CALM:
		return Wind.display_name(kind)
	return "%s, toward %s" % [Wind.display_name(kind), Wind.direction_name(direction).to_lower()]


const CARDINALS: Dictionary[String, Vector2i] = {
	"north": Vector2i.UP, "east": Vector2i.RIGHT, "south": Vector2i.DOWN, "west": Vector2i.LEFT,
}


# What a wind does, for the conditions box (#1660): how far gas drifts each round, then which shoves it
# lengthens and which it shortens, asked of WindRules.lean per cardinal so the words cannot disagree
# with the resolver. A wind with no rules, or rules of nothing, says nothing.
static func what_the_wind_does(kind: Wind.Kind, direction: Wind.Direction) -> Array[String]:
	var lines: Array[String] = []
	var rules := WindRules.for_kind(kind)
	if rules == null:
		return lines
	if rules.drift > 0:
		lines.append("Gas drifts %s %s each round." % [_tiles(rules.drift), Wind.direction_name(direction).to_lower()])
	var with: Array[String] = []
	var against: Array[String] = []
	for side: String in CARDINALS:
		var tiles := WindRules.lean(kind, direction, CARDINALS[side])
		if tiles > 0:
			with.append(side)
		elif tiles < 0:
			against.append(side)
	if not with.is_empty():
		lines.append("A shove %s goes %s further, a shove %s %d shorter." % [" or ".join(with),
				_tiles(rules.shove), " or ".join(against), rules.shove])
	return lines


static func _tiles(count: int) -> String:
	return "%d tile%s" % [count, "" if count == 1 else "s"]


# A VIP's squad leads the strip (#1456), the card grid's own rule; the rest keep board order.
func _refresh_squads() -> void:
	for child in _squads_row.get_children():
		_squads_row.remove_child(child)
		child.free()
	var leading: Array[Squad] = []
	var seen: Array[Squad] = []
	for unit: Unit in _controller.game.units_root.get_children():
		if unit.get_faction() != Team.Faction.PLAYER or unit.squad == null:
			continue
		if not seen.has(unit.squad):
			seen.append(unit.squad)
		if _controller.is_forced(unit) and not leading.has(unit.squad):
			leading.append(unit.squad)
	for squad: Squad in seen:
		if not leading.has(squad):
			leading.append(squad)
	for squad: Squad in leading:
		_squads_row.add_child(_squad_block(squad))


func _squad_block(squad: Squad) -> Control:
	var block := PanelContainer.new()
	block.add_theme_stylebox_override("panel", QueueStyle.section_box())
	block.size_flags_vertical = Control.SIZE_SHRINK_BEGIN

	var pad := MarginContainer.new()
	for side: String in ["left", "right", "top", "bottom"]:
		pad.add_theme_constant_override("margin_" + side, 6)
	block.add_child(pad)

	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 4)
	pad.add_child(column)

	var members: Array[Unit] = squad.get_members()
	var title := Label.new()
	title.name = SQUAD_TITLE_NODE
	title.text = ("%s leads" % squad.leader.get_unit_name()) if members.size() > 1 else "solo"
	title.add_theme_font_size_override("font_size", 10)
	title.add_theme_color_override("font_color", QueueStyle.ink(QueueStyle.Role.HEADER_TEXT))
	column.add_child(title)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	column.add_child(row)
	for member: Unit in members:
		row.add_child(_ring(member, squad))
	return block


# A member, in its squad's own colour -- the same hue the map draws its ring in, so the strip and the
# board name the same squad the same way.
#
# NEITHER NAME ON THIS STRIP CLIPS, and that is the opposite answer to PreMissionCard's on purpose
# (#944). There, clipping is load-bearing: the card grid divides a fixed row three ways, so a label
# that demanded width would walk a column out of the region. HERE the strip is an HFlowContainer
# inside a scroller -- it WRAPS what does not fit and scrolls what still does not -- so a block wide
# enough to spell its own contents costs nothing, and the 46-px slot below is a minimum rather than
# a lid. The squad title was the visible half (a solo squad made its block 46 px wide, so
# "unsquadded" drew as "unsquadd"); the member name is the same trap one name longer than the
# roster currently ships.
func _ring(member: Unit, squad: Squad) -> Control:
	var slot := VBoxContainer.new()
	slot.add_theme_constant_override("separation", 2)
	slot.custom_minimum_size.x = 46

	var hue: Color = squad.ring_hue if squad.ring_hue != Color.WHITE else Color(0.35, 0.38, 0.41)
	var ring := PanelContainer.new()
	ring.custom_minimum_size = Vector2(RING, RING)
	ring.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var box := QueueStyle.tint_box(hue)
	box.corner_radius_top_left = RING
	box.corner_radius_top_right = RING
	box.corner_radius_bottom_left = RING
	box.corner_radius_bottom_right = RING
	# A roster VIP's ring is gold rather than its squad's hue (#1456), outlined on parchment.
	var vip := _controller.is_forced(member)
	if vip:
		box.border_color = QueueStyle.ink(QueueStyle.Role.VIP_INK)
		box.set_border_width_all(QueueStyle.VIP_RING_BAND)
		ring.draw.connect(func() -> void:
			VipStar.draw_band_outline(ring, Rect2(Vector2.ZERO, ring.size), QueueStyle.VIP_RING_BAND, RING))
	ring.add_theme_stylebox_override("panel", box)
	slot.add_child(ring)

	var window := Control.new()
	window.custom_minimum_size = Vector2(RING_WINDOW, RING_WINDOW)
	window.clip_contents = true
	ring.add_child(window)
	if vip:
		ring.add_child(_ring_star())

	var sprite := TextureRect.new()
	sprite.texture = member.unit_data.map_sprite
	sprite.position = MapSpriteInk.window_offset(RING_WINDOW)
	sprite.size = Vector2(MapSpriteInk.SHEET, MapSpriteInk.SHEET)
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	window.add_child(sprite)

	var name_label := Label.new()
	name_label.text = member.get_unit_name()
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_label.add_theme_font_size_override("font_size", 9)
	name_label.add_theme_color_override("font_color", QueueStyle.ink(
			QueueStyle.Role.VIP_INK if vip else QueueStyle.Role.HEADER_TEXT))
	if vip:
		name_label.add_theme_constant_override("outline_size", PreMissionCard.VIP_TEXT_OUTLINE)
		name_label.add_theme_color_override("font_outline_color", QueueStyle.ink(QueueStyle.Role.VIP_OUTLINE))
	slot.add_child(name_label)
	return slot


# The VIP star on a force portrait's top-right shoulder, on a disc of the strip's own paper. Held by a
# plain Control the ring lays over its window, since the ring would lay the star out too.
func _ring_star() -> Control:
	var shoulder := Control.new()
	shoulder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var paper := QueueStyle.ink(QueueStyle.Role.SECTION_BG)
	paper.a = 1.0
	var star := VipStar.make(QueueStyle.ink(QueueStyle.Role.VIP_INK),
			QueueStyle.ink(QueueStyle.Role.VIP_OUTLINE), RING_STAR, paper)
	star.size = Vector2(RING_STAR, RING_STAR)
	shoulder.add_child(star)
	shoulder.resized.connect(func() -> void:
		star.position = Vector2(shoulder.size.x - RING_STAR * 0.5 - 1.0, 3.0 - RING_STAR * 0.5))
	return shoulder


# The SAME briefing the corner HUD draws during the battle -- MissionStatusPanel.briefing_rows is the
# one builder, so the contract and the status readout cannot word a condition differently (Law #4).
func _refresh_contract() -> void:
	for child in _objectives_box.get_children():
		_objectives_box.remove_child(child)
		child.free()
	for row: Label in MissionStatusPanel.briefing_rows(_controller.mission, _controller.game._board()):
		_objectives_box.add_child(row)


func _refresh_counts() -> void:
	var placed := _controller.deployed_roster_count()
	var cap: int = _controller.game.scenario_manager.current_deployment_cap
	var of_cap := "%d / %d" % [placed, cap] if cap != PreMission.NO_CAP else str(placed)
	_force_count.text = "%s deployed" % of_cap
	# The count belongs beside the FORCE, not beside the contract, and it says what it counts (dev,
	# 2026-09-05): a bare "3 / 4" names nothing.
	_force_strip_count.text = "%s members" % of_cap

	# Begin carries its own refusal. commit_deployment's banner is a TurnBanner, which is a plain
	# child of Game while this screen sits on a CanvasLayer -- so under the menu that banner cannot
	# be seen at all, and a silent dead button is exactly what #739 refused to ship on the board.
	# The phase's own sentence (#1456), so the button and the commit cannot disagree about why.
	var refusal := _controller.commit_block_reason()
	_begin_button.disabled = refusal != ""
	_begin_button.tooltip_text = UiText.wrap(
		refusal if refusal != "" else "Start the mission with the force you have placed.")


# --- actions -------------------------------------------------------------------------------------

func _on_deploy_toggled(unit: Unit) -> void:
	if _controller.game.is_deployed(unit):
		if _controller.undeploy_block_reason(unit) != "":
			return   # a roster VIP (#1456): the card's Required toggle is disabled; this is the belt
		_controller.game.undeploy_unit(unit)
	else:
		var open_cells: Array[Vector2i] = _controller.open_deployment_cells()
		if open_cells.is_empty() or not _controller.can_deploy_another():
			return   # the card's own button is disabled for both; this is the belt
		_controller.game.deploy_unit(unit, open_cells[0])
	refresh()


func _on_begin() -> void:
	_controller.confirm_and_commit()


func _on_reset_order() -> void:
	_cards = _default_order()
	_settle_order(true)
