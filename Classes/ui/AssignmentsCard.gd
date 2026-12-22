extends ModalCard
class_name AssignmentsCard

# The camp's Assignments (#1731), opened from HubCard's row and stacked over it: one card per
# Assignment kind with its slots, and the unplaced units in a FREE strip below (the dev's mock B). Pick a
# unit, then a slot; click a placed unit to free it. A Recovery slot's second button cycles what it does
# (#1733). Every rule is CampaignRun's; this only asks and draws.
#
# Drawn from the run's carried ENTRIES, never live Units: after a camp save loads there is no board.

const PANEL_SIZE := Vector2(190, 210)
const PORTRAIT := 30
const UNBUILT_FADE := 0.45

signal done

var status_label: Label
var done_button: Button
# What the tests click, rebuilt on every redraw.
var free_chips: Dictionary[String, Button] = {}
var placed_chips: Dictionary[String, Button] = {}
var pick_buttons: Dictionary[String, Button] = {}
var empty_slots: Dictionary[Assignment.Kind, Array] = {}
var kind_panels: Dictionary[Assignment.Kind, Control] = {}

var _game: Node
var _run: CampaignRun
var _picked := ""   # the free unit waiting for a slot
var _board: HBoxContainer
var _strip: HFlowContainer


static func show_card(game_node: Node, run: CampaignRun) -> void:
	var card := AssignmentsCard.new()
	game_node.card_layer.add_child(card)
	card._build(game_node, run)
	await card.done
	card.queue_free()


func _init() -> void:
	button_size = Vector2(200, 40)
	content_separation = 12


func _on_cancel() -> bool:
	done.emit()
	return true


func _build(game_node: Node, run: CampaignRun) -> void:
	_game = game_node
	_run = run
	var content := _build_chrome(game_node)
	_build_title(content, "ASSIGNMENTS")
	var sub := _build_body(content,
		"Pick a unit, then the slot to place it in. Each unit takes one assignment until the next mission.")
	sub.add_theme_font_size_override("font_size", 13)
	sub.add_theme_color_override("font_color", QueueStyle.ink(QueueStyle.Role.HEADER_TEXT))

	_board = HBoxContainer.new()
	_board.add_theme_constant_override("separation", 10)
	_board.alignment = BoxContainer.ALIGNMENT_CENTER
	content.add_child(_board)

	var head := Label.new()
	head.text = "FREE"
	head.add_theme_font_size_override("font_size", 12)
	head.add_theme_color_override("font_color", QueueStyle.ink(QueueStyle.Role.HEADER_TEXT))
	content.add_child(head)
	_strip = HFlowContainer.new()
	_strip.add_theme_constant_override("h_separation", 8)
	_strip.add_theme_constant_override("v_separation", 6)
	_strip.alignment = FlowContainer.ALIGNMENT_CENTER
	content.add_child(_strip)

	status_label = Label.new()
	status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	status_label.add_theme_font_size_override("font_size", 12)
	status_label.add_theme_color_override("font_color", QueueStyle.ink(QueueStyle.Role.ROW_REFUSED_BORDER))
	content.add_child(status_label)

	done_button = make_button("Done", button_size, func(): done.emit())
	done_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	content.add_child(done_button)
	_redraw()


# Deferred from every click: a rebuild inside a child's own signal frees the emitter.
func _redraw() -> void:
	for parent: Node in [_board, _strip]:
		for child: Node in parent.get_children():
			parent.remove_child(child)
			child.queue_free()
	free_chips.clear()
	placed_chips.clear()
	pick_buttons.clear()
	empty_slots.clear()
	kind_panels.clear()
	for kind: Assignment.Kind in Assignment.NAMES:
		_board.add_child(_kind_panel(kind))
	for key: String in _run.workers():
		if not _run.placements.has(key):
			_strip.add_child(_free_chip(key))
	if _run.workers().all(func(key: String) -> bool: return _run.placements.has(key)):
		var none := Label.new()
		none.text = "Everyone is placed."
		none.add_theme_font_size_override("font_size", 12)
		none.add_theme_color_override("font_color", QueueStyle.ink(QueueStyle.Role.HEADER_TEXT))
		_strip.add_child(none)


func _kind_panel(kind: Assignment.Kind) -> Control:
	var refused := Assignment.block_reason(kind)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", QueueStyle.section_box())
	panel.custom_minimum_size = PANEL_SIZE
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	kind_panels[kind] = panel
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	panel.add_child(box)
	var title := _label(Assignment.NAMES[kind], 16, Color.WHITE)
	box.add_child(title)
	var blurb := _label(Assignment.BLURBS[kind] + ("\nNot built yet." if refused != "" else ""), 11,
			QueueStyle.ink(QueueStyle.Role.HEADER_TEXT))
	blurb.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(blurb)

	var seated := _run.placed_in(kind)
	var empties: Array[Button] = []
	for i in Assignment.SLOTS[kind]:
		if i < seated.size():
			box.add_child(_placed_slot(seated[i], kind))
		else:
			var slot := _slot_button()
			slot.text = "+"
			slot.disabled = refused != ""
			slot.pressed.connect(func(): _on_slot(kind))
			box.add_child(slot)
			empties.append(slot)
	empty_slots[kind] = empties

	if refused != "":
		panel.modulate = Color(1, 1, 1, UNBUILT_FADE)
		for control: Control in [panel, title, blurb] + empties:
			control.tooltip_text = UiText.wrap(refused)
			if control is Label:
				control.mouse_filter = Control.MOUSE_FILTER_STOP
	return panel


func _placed_slot(key: String, kind: Assignment.Kind) -> Control:
	var entry: ScenarioUnitEntry = _run.carried[key]
	var stack := VBoxContainer.new()
	stack.add_theme_constant_override("separation", 2)
	var unit := _slot_button()
	_fill(unit, entry, false)
	unit.tooltip_text = "Click to free %s." % entry.unit_data.display_name
	unit.pressed.connect(func(): _on_placed(key))
	stack.add_child(unit)
	placed_chips[key] = unit
	if kind == Assignment.Kind.RECOVERY:
		var pick := Button.new()
		pick.text = _pick_text(key)
		pick.add_theme_font_size_override("font_size", 11)
		pick.tooltip_text = "Click for the next choice: regrow the limb, or fit a prosthetic from the stash."
		pick.pressed.connect(func(): _on_pick(key))
		stack.add_child(pick)
		pick_buttons[key] = pick
	return stack


# "Regrow right arm (1/2)" or "Fit <prosthetic>": what this Recovery placement will do at the camp's Next.
func _pick_text(key: String) -> String:
	var pick: Vector2i = _run.recovery_picks.get(key, Vector2i(-1, -1))
	if pick.x < 0:
		return "Nothing to recover"
	var slot := pick.x as UnitInstance.LimbSlot
	var limb: String = UnitInstance.LIMB_FULL[slot].to_lower()
	if pick.y >= 0:
		return "Fit %s" % _run.stash[pick.y].shown_name()
	return "Regrow %s (%d/%d)" % [limb, _run.regrowth(key, slot), Assignment.REGROW_CAMPS]


func _free_chip(key: String) -> Button:
	var entry: ScenarioUnitEntry = _run.carried[key]
	var chip := Button.new()
	chip.toggle_mode = true
	chip.button_pressed = key == _picked
	chip.custom_minimum_size = Vector2(0, 44)
	_fill(chip, entry, true)
	chip.pressed.connect(func(): _on_free(key))
	free_chips[key] = chip
	return chip


# A portrait, the name and (in the strip) the limb chips, laid inside a button that still takes the click.
func _fill(button: Button, entry: ScenarioUnitEntry, with_limbs: bool) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	row.offset_left = 6
	row.offset_right = -6
	button.add_child(row)
	if entry.unit_data.map_sprite != null:
		var portrait := BetweenMissionsCard.bare_portrait(entry.unit_data.map_sprite, PORTRAIT)
		portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
		portrait.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(portrait)
	var meta := VBoxContainer.new()
	meta.mouse_filter = Control.MOUSE_FILTER_IGNORE
	meta.alignment = BoxContainer.ALIGNMENT_CENTER
	meta.add_theme_constant_override("separation", 0)
	row.add_child(meta)
	var name := _label(entry.unit_data.display_name, 12, QueueStyle.ink(QueueStyle.Role.NAME_TEXT))
	name.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	meta.add_child(name)
	var width := 6 + (PORTRAIT + 6 if entry.unit_data.map_sprite != null else 0) + name.get_minimum_size().x + 10
	if with_limbs:
		var chips := HBoxContainer.new()
		chips.mouse_filter = Control.MOUSE_FILTER_IGNORE
		chips.add_theme_constant_override("separation", 3)
		for chip: Label in PreMissionCard.limb_chips_of(entry.limb_states):
			chip.mouse_filter = Control.MOUSE_FILTER_PASS   # the tooltip, and the click goes on to the button
			chips.add_child(chip)
		meta.add_child(chips)
		width = maxf(width, 6 + PORTRAIT + 6 + chips.get_combined_minimum_size().x + 10)
	button.custom_minimum_size.x = maxf(button.custom_minimum_size.x, width)


# A slot is a framed well (mock B), brighter under the pointer.
func _slot_button() -> Button:
	var slot := Button.new()
	slot.custom_minimum_size = Vector2(0, 40)
	slot.add_theme_color_override("font_color", Color(1, 1, 1, 0.35))
	for state: String in ["normal", "disabled", "focus"]:
		slot.add_theme_stylebox_override(state, _well(0.04, 0.25))
	for state: String in ["hover", "pressed"]:
		slot.add_theme_stylebox_override(state, _well(0.10, 0.45))
	return slot


static func _well(fill: float, border: float) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = Color(1, 1, 1, fill)
	box.border_color = Color(1, 1, 1, border)
	box.set_border_width_all(1)
	box.set_corner_radius_all(4)
	return box


func _label(text: String, size: int, ink: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", ink)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label


func _on_free(key: String) -> void:
	_picked = "" if _picked == key else key
	status_label.text = ""
	_redraw.call_deferred()


func _on_slot(kind: Assignment.Kind) -> void:
	if _picked == "":
		status_label.text = "Pick a unit from the strip first."
		return
	var refused := _run.place(_picked, kind)
	status_label.text = refused
	if refused == "":
		_picked = ""
	_redraw.call_deferred()


func _on_placed(key: String) -> void:
	_run.unplace(key)
	status_label.text = ""
	_redraw.call_deferred()


func _on_pick(key: String) -> void:
	_run.cycle_recovery(key)
	_redraw.call_deferred()
