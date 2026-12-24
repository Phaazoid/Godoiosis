extends ModalCard
class_name RosterScreen

# The roster screens' shared half (#1730): the units' cards, the stash, and moving gear between them --
# lifting, dropping, hover previews, the hint line, the detail cards, the job picker's write. Two screens
# stand on it: PreMissionScreen (the deployment, over a board) and CampRosterScreen (the camp).
#
# A SUBCLASS ANSWERS FOUR THINGS and lays out its own regions: whose gear this is (_loadout), who is
# shown (_units), the air their carvings meet (_air) and what an edit is worth to it (_note_edit). It
# also builds its cards (_make_card), since only the deployment has a mission to hand one.
#
# IT JUDGES NOTHING. Loadout is the one judge of a move, for the click path and the drag path alike.
#
# EVERY REGION THAT CAN GROW BOUNDS ITS OWN BODY (#418's law): each scrolls inside a fixed region rather
# than pushing the layout.

const STASH_WIDTH := 260
const GRID_COLUMNS := 3
const REGION_GAP := 12

# The Game node: where a stacked card mounts.
var _game: Node
# The DISPLAY order, and the one store of it -- the grid's child order is its render (#1089).
var _cards: Array[PreMissionCard] = []
var _grid: GridContainer
var _stash_box: VBoxContainer
var _stash_zone: GearDropZone
var _stash_hint: Label
# THE SELECTION IS DATA, NEVER A ROW (#741). Every successful move redraws both lists and frees every
# row in them, so a selection holding a node would dangle on the first move that worked -- #107's
# shape, arriving at the exact moment the feature starts functioning. Owner null means the stash.
var _selected_item: Item
var _selected_owner: Unit
var _last_refusal := ""
# What a hover is currently saying, kept apart from _last_refusal so a preview cannot erase the
# reason the last move failed -- and written straight to the label, never through a redraw.
var _hover_note := ""


# --- what a subclass answers ----------------------------------------------------------------------

func _loadout() -> Loadout:
	return null


func _units() -> Array[Unit]:
	return []


# The air a carving's hover is read against, {} for none.
func _air() -> Dictionary:
	return {}


# After every edit that worked: a move, a job.
func _note_edit() -> void:
	pass


func _make_card(unit: Unit) -> PreMissionCard:
	return PreMissionCard.build(unit, _loadout(), null, _judge_move, _perform_move, _may_lift)


# --- regions -------------------------------------------------------------------------------------

# ModalCard's unframed path centres its content, which shrink-wraps -- right for a column of buttons,
# wrong for four regions that fill the viewport. This is what the chrome being overridable STEPS is
# for.
func _build_frame() -> Container:
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side: String in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, REGION_GAP)
	add_child(margin)
	return margin


func _build_content_box(host: Container) -> VBoxContainer:
	var box := VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	host.add_child(box)
	return box


# A region is a panel with a header strip and a body. One builder, so the four cannot drift.
func _region(title: String, width: int = 0) -> Array:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", QueueStyle.panel_box())
	if width > 0:
		panel.custom_minimum_size.x = width
		panel.size_flags_horizontal = Control.SIZE_SHRINK_END
	else:
		panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL

	var pad := MarginContainer.new()
	for side: String in ["left", "right", "top", "bottom"]:
		pad.add_theme_constant_override("margin_" + side, 8)
	panel.add_child(pad)

	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 6)
	pad.add_child(column)

	var header := HBoxContainer.new()
	var name_label := Label.new()
	name_label.text = title
	name_label.add_theme_font_size_override("font_size", 11)
	# FRAME_TEXT: a region's ground is panel_box(), the dark frame in BOTH palettes -- so this header
	# is the one muted text on this screen that must NOT invert. HEADER_TEXT is paper ink and read as
	# brown-on-brown here (#814); the count beside it already had the frame's answer, TITLE_TEXT.
	name_label.add_theme_color_override("font_color", QueueStyle.ink(QueueStyle.Role.FRAME_TEXT))
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(name_label)
	var count := Label.new()
	count.add_theme_font_size_override("font_size", 11)
	count.add_theme_color_override("font_color", QueueStyle.ink(QueueStyle.Role.TITLE_TEXT))
	header.add_child(count)
	column.add_child(header)
	column.add_child(HSeparator.new())
	return [panel, column, count, header]


# A scroll box that fills whatever room its region has left. THE growth law in one place: a list
# that can grow scrolls rather than pushing the layout out of the viewport (#418).
#
# IT TAKES THE CONTENT rather than handing back a parent to add to, and that is the whole fix for a
# bug that shipped: **a ScrollContainer stretches its child to its own width only when that child's
# horizontal flags carry SIZE_EXPAND.** Control's default is SIZE_FILL, which does NOT, and a child
# without it is laid out at its COMBINED MINIMUM instead. Every label on this screen is clip_text --
# minimum width zero, deliberately, so no long name can widen a region -- so "forgot the flag"
# renders as rows a pixel or two wide rather than as anything that reads like a mistake in the code.
# Three of the four regions set it at the call site and the stash did not; now none of them can.
func _scroller(parent: Container, content: Control) -> ScrollContainer:
	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(content)
	parent.add_child(scroll)
	return scroll


# The roster's region, as _region returns it.
func _build_roster() -> Array:
	var parts := _region("ROSTER")
	(parts[0] as Control).size_flags_vertical = Control.SIZE_EXPAND_FILL

	_grid = GridContainer.new()
	_grid.columns = GRID_COLUMNS
	_grid.add_theme_constant_override("h_separation", 10)
	_grid.add_theme_constant_override("v_separation", 10)
	_scroller(parts[1], _grid)
	return parts


func _build_stash() -> Control:
	var parts := _region("STASH", STASH_WIDTH)
	var panel: PanelContainer = parts[0]
	panel.size_flags_vertical = Control.SIZE_EXPAND_FILL

	# The whole list is one drop zone, not just its rows: an empty stash still has to be a place a
	# player can aim at, and dropping into the gap under the last row is the same gesture.
	_stash_zone = GearDropZone.new()
	_stash_zone.add_theme_stylebox_override("panel", QueueStyle.section_box())
	_stash_zone.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_stash_zone.wire(null, _judge_move, _perform_move)   # null owner IS the stash
	_stash_zone.clicked.connect(_on_gear_clicked)
	_scroller(parts[1], _stash_zone)

	_stash_box = VBoxContainer.new()
	_stash_box.add_theme_constant_override("separation", 4)
	_stash_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_stash_zone.add_child(_stash_box)

	_stash_hint = Label.new()
	_stash_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_stash_hint.add_theme_font_size_override("font_size", 10)
	_stash_hint.add_theme_color_override("font_color", QueueStyle.ink(QueueStyle.Role.FRAME_TEXT))
	parts[1].add_child(_stash_hint)
	return panel


# The screen's one loud button: Begin Mission, Back to Camp.
func _primary_button(text: String, on_pressed: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.add_theme_stylebox_override("normal", QueueStyle.execute_box())
	button.add_theme_stylebox_override("hover", QueueStyle.execute_hover_box())
	button.add_theme_color_override("font_color", QueueStyle.ink(QueueStyle.Role.EXECUTE_TEXT))
	button.pressed.connect(on_pressed)
	return button


# --- state ---------------------------------------------------------------------------------------

# Everything the screen draws, re-read.
func refresh() -> void:
	_refresh_cards()
	_refresh_stash()


func _refresh_cards() -> void:
	var roster: Array[Unit] = _units()
	# Rebuilt only when the ROSTER changes, which is once per mission -- otherwise refreshed in
	# place, so a card's scroll position and hover survive a deploy.
	if _cards.size() != roster.size():
		for card in _cards:
			card.queue_free()
		_cards.clear()
		for child in _grid.get_children():
			_grid.remove_child(child)
		for unit: Unit in roster:
			if not is_instance_valid(unit):
				continue
			var card := _make_card(unit)
			card.gear_clicked.connect(_on_gear_clicked)
			card.gear_hovered.connect(_on_gear_hovered)
			card.gear_unhovered.connect(_on_gear_unhovered)
			card.job_picked.connect(_on_job_picked)
			card.detail_requested.connect(_on_detail_requested)
			card.mouse_entered.connect(_on_card_hovered.bind(card))
			card.mouse_exited.connect(_on_gear_unhovered.bind(card))
			card.selected_item = _selected_item if _selected_owner == unit else null
			card.in_hand = _selected_item if _selected_owner != unit else null
			_cards.append(card)
			_grid.add_child(card)
		_cards = _default_order()
		_settle_order(false)   # nothing to slide from: these cards have never been drawn
		return
	for card in _cards:
		card.selected_item = _selected_item if _selected_owner == card.unit else null
		card.in_hand = _selected_item if _selected_owner != card.unit else null   # the ghost (#962)
		card.refresh()
	_settle_order(true)


# A-Z by name, roster order breaking a tie -- sort_custom is not stable, so the order has to be total.
func _default_order() -> Array[PreMissionCard]:
	var roster: Array[Unit] = _units()
	var order: Array[PreMissionCard] = []
	order.assign(_cards)
	order.sort_custom(func(a: PreMissionCard, b: PreMissionCard) -> bool:
		var by_name: int = a.unit.get_unit_name().naturalnocasecmp_to(b.unit.get_unit_name())
		if by_name != 0:
			return by_name < 0
		return roster.find(a.unit) < roster.find(b.unit))
	return order


# Draws _cards' order onto the grid. The cards MOVE, never rebuild, so each keeps its own state.
# `slide` is for a subclass that animates it.
func _settle_order(_slide_cards: bool) -> void:
	for i in _cards.size():
		_grid.move_child(_cards[i], i)


func _refresh_stash() -> void:
	for child in _stash_box.get_children():
		_stash_box.remove_child(child)
		child.free()
	# The LIVE stash, off the Loadout -- never RosterCatalog.resolve(), which hands back the cached
	# authored Roster and would have had the first move out of here deplete it for the session (#741).
	for item: Item in _loadout().stash:
		if item == null:
			continue
		var row := GearRow.new()
		var selected := item == _selected_item and _selected_owner == null
		row.add_theme_stylebox_override("panel", QueueStyle.row_box(false, selected))
		row.custom_minimum_size.y = 22
		row.carry(item)
		row.wire(null, _judge_move, _perform_move)
		row.may_lift = _may_lift
		row.clicked.connect(_on_gear_clicked)
		# NO BLOCK REASON HERE, and that is the design: can_equip_reason takes a wielder and the stash
		# has nobody to validate against, so the marking lives on the unit card (dev, 2026-09-05). What
		# a piece DEMANDS is the other question, and the one a list of loose gear can answer -- so the
		# NULL wielder is the whole argument: ItemText drops every term that needs one and keeps the
		# armor gate, which mechanical_text already words as "Requires:" (#137).
		row.tooltip_text = UiText.wrap(ItemText.hover(item, null, _air()))

		var line := HBoxContainer.new()
		line.add_theme_constant_override("separation", 4)
		row.add_child(line)
		var label := Label.new()
		label.text = item.shown_name()
		label.clip_text = true
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		label.add_theme_font_size_override("font_size", 11)
		label.add_theme_color_override("font_color", QueueStyle.ink(QueueStyle.Role.BODY_TEXT))
		line.add_child(label)
		var blend := _blend_label(item)
		if blend != null:
			line.add_child(blend)
		var recipes := _recipe_bars(item)
		if recipes != null:
			line.add_child(recipes)
		# Stash gear opens its detail card too (#732, widened at #1019) -- the same chip the unit cards
		# carry. Both cards handle a wielder-less piece: the weapon's reads its proficiency as
		# unreduced, the rune's shows the demand with an empty centre and no verdict.
		var chip := ItemDetail.chip_for(item)
		if chip != null:
			chip.pressed.connect(_on_detail_requested.bind(item, null))
			line.add_child(chip)
		_stash_box.add_child(row)
	_refresh_hint()


# What a stash weapon scales off, at rest (#962) -- the one weapon question with nobody to ask that a
# list of loose gear can still answer, for the build (every space counting). Null for any other kind.
static func _blend_label(item: Item) -> Label:
	var weapon := item as WeaponInstance
	if weapon == null:
		return null
	var main := weapon.default_attack(null) as WeaponAttackData
	if main == null or main.deals_no_damage:
		return null
	var label := Label.new()
	label.text = Stats.blend_text(weapon.scaling_of(null, main))
	label.add_theme_font_size_override("font_size", 9)
	label.add_theme_color_override("font_color", QueueStyle.ink(QueueStyle.Role.HEADER_TEXT))
	return label


# ...and a stash rune's carvings, each as its full recipe (#962, the dev's ruling 2026-10-28): the rune
# card's own bars for nobody, so every one is hollow, asked for and unpaid. Null for any other kind and
# for a blank rune.
static func _recipe_bars(item: Item) -> Control:
	var rune := item as RuneData
	if rune == null or rune.inscriptions.is_empty():
		return null
	var carvings := HBoxContainer.new()
	carvings.add_theme_constant_override("separation", 6)
	carvings.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	carvings.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for carving: TransmutationData in rune.inscriptions:
		carvings.add_child(RuneDetailCard.cost_bars(carving, null))
	return carvings


# --- actions -------------------------------------------------------------------------------------

# A detail card (#732, widened to runes at #1019) stacks over this screen and claims the modal lock,
# which is what stops Tab swapping the board in behind it. WHICH card, and whether the screen redraws
# on the way out, are both ItemDetail's -- one fork, in one place, beside the chip that raised it.
func _on_detail_requested(item: Item, owner_unit: Unit) -> void:
	# The mission's own mod pool (#812), off the Loadout rather than the Roster: deploy_roster drops
	# the resolved resource once it has built the phase's gear, so this is the only thing still
	# holding the answer by the time a card opens. Empty offers nothing (#1222), which is every board
	# that names no roster.
	ItemDetail.open(_game, item, owner_unit, _loadout().available_mods, _redraw)


# The card offers the job; the screen performs it, the same division every gear move keeps. Deferred
# like every other mutation here so that one place decides when the screen redraws -- and the redraw
# is real work either way: the ability chips, the stat grid and the derived strip all follow a job.
#
# Through the Loadout, the one door a pick takes on this screen and in the headless Play API (#46).
func _on_job_picked(target: Unit, job_id: String) -> void:
	_last_refusal = _loadout().set_job(target, job_id)
	if _last_refusal == "":
		_note_edit()
	_hover_note = ""
	_redraw()


# --- moving gear (#741) --------------------------------------------------------------------------

# The two callables every row and zone is wired with, click path and drag path alike. They are thin
# on purpose: Loadout owns the rule, and a surface that judged for itself would be a second answer.
# Object-typed since #732 widened the zone's endpoint: on THIS surface every holder is a unit or the
# stash, so the cast names that and Loadout keeps its Unit-typed rule.
func _judge_move(item: Item, from: Object, to: Object) -> String:
	return _loadout().move_block_reason(item, from as Unit, to as Unit)


# Whether a piece can be picked up, asked by a click and a drag alike. A refusal goes on the hint line
# at once: gear that cannot move must not be offered to the other cards first. It redraws nothing, and it
# drops the hover's note, which would otherwise speak over it.
func _may_lift(item: Item, from: Object) -> bool:
	var refusal := _loadout().lift_block_reason(item, from as Unit)
	if refusal == "":
		return true
	_last_refusal = refusal
	_hover_note = ""
	_refresh_hint()
	return false


# A REDRAW NEVER RUNS INSIDE THE CLICK THAT CAUSED IT. Every handler below is reached from a row's
# own signal -- clicked, or _drop_data -- and refresh() frees every row in both lists to rebuild
# them, the emitting one included. Godot refuses that outright ("Attempted to free a locked object"),
# so the first move a player made would have errored rather than happened. Deferring hands the
# emission back first; the rows are freed on the next idle frame, when nobody is standing on them.
func _redraw() -> void:
	refresh.call_deferred()


func _perform_move(item: Item, from: Object, to: Object) -> String:
	var refusal := _loadout().move(item, from as Unit, to as Unit)
	_last_refusal = refusal
	if refusal == "":
		_selected_item = null
		_selected_owner = null
		_note_edit()
	_redraw()
	return refusal


# Click to pick up, click again to put down -- the same gesture the drag makes, for a player who
# would rather not drag one. Clicking the selection itself lets go of it.
func _on_gear_clicked(item: Item, holder: Object) -> void:
	var owner_unit := holder as Unit
	if _selected_item != null:
		if item == _selected_item and owner_unit == _selected_owner:
			_clear_selection()
			return
		_perform_move(_selected_item, _selected_owner, owner_unit)
		return
	if item == null:
		return   # an empty slot with nothing in hand is not a selection
	if not _may_lift(item, owner_unit):
		return
	_last_refusal = ""
	_selected_item = item
	_selected_owner = owner_unit
	_redraw()


func _clear_selection() -> void:
	_selected_item = null
	_selected_owner = null
	_last_refusal = ""
	_redraw()


# The stash's own line: what is in hand, or why the last move did not happen. It sits under the stash
# rather than by the cards because that is the one place on screen both ends of a move can see.
func _refresh_hint() -> void:
	if _stash_hint == null:
		return
	# A hover speaks over the last refusal, and neither redraws anything: this writes one label.
	if _hover_note != "":
		_stash_hint.text = _hover_note
		_stash_hint.add_theme_color_override("font_color",
			QueueStyle.ink(QueueStyle.Role.FRAME_REFUSED_TEXT))
		return
	if _last_refusal != "":
		_stash_hint.text = _last_refusal
		_stash_hint.add_theme_color_override("font_color",
			QueueStyle.ink(QueueStyle.Role.FRAME_REFUSED_TEXT))
		return
	_stash_hint.add_theme_color_override("font_color", QueueStyle.ink(QueueStyle.Role.FRAME_TEXT))
	if _selected_item == null:
		_stash_hint.text = "Click a piece of gear, then click where it should go. Or drag it."
		return
	var holder := "the stash" if _selected_owner == null else _selected_owner.get_unit_name()
	_stash_hint.text = "%s, from %s. Click a unit or the stash to place it." % [
		_selected_item.shown_name(), holder]


# Esc lets go of what is in hand -- and ONLY then. The RULE is unchanged since #740; what it
# protects is not. It used to yield the key to the bug report card, which is where game._input sent
# Esc under any locked board; since #723 that branch is gone and the key falls through to the pause
# menu instead. So this is now the ordinary ModalCard stack -- the innermost thing on screen answers
# first, and the next press reaches the menu -- rather than a deference to another door.
func _on_cancel() -> bool:
	if _selected_item == null:
		return false
	_clear_selection()
	return true


# --- preview-at-decision (#745) --------------------------------------------------------------------

# Hovering a card WITH SOMETHING IN HAND is the decision this screen exists for -- should this go to
# Torv or to Bram -- and it is the one the stash cannot answer on its own, since can_equip_reason
# takes a wielder. The row hover below answers the smaller question, re-arranging what a unit already
# carries.
func _on_card_hovered(card: PreMissionCard) -> void:
	if _selected_item == null or _selected_owner == card.unit:
		return
	_preview(card, _selected_item, true)


# ...and with EMPTY hands, hovering a carried row previews equipping it in place. Deferring to the
# card-level preview while something is held is deliberate: what the player is deciding then is where
# the held thing goes, not what the row under the cursor would do.
func _on_gear_hovered(item: Item, card: PreMissionCard) -> void:
	if _selected_item != null:
		return
	_preview(card, item, false)


func _on_gear_unhovered(card: PreMissionCard) -> void:
	card.clear_preview()
	_hover_note = ""
	_refresh_hint()


# A PREVIEW OF A PIECE THE UNIT CANNOT USE IS A LIE, so #744's gate decides whether there are numbers
# at all -- and the sentence takes their place rather than leaving the hover silent, since finding out
# at the click is exactly the nasty surprise that ticket exists to prevent.
func _preview(card: PreMissionCard, item: Item, incoming: bool) -> void:
	if item == null:
		return
	var refusal := card.equip_block_reason(item)
	if refusal != "":
		card.clear_preview()
		_hover_note = "%s: %s" % [card.unit.get_unit_name(), refusal]
	else:
		card.show_preview(item, incoming)
		_hover_note = ""
	_refresh_hint()
