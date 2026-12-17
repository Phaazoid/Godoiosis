extends ModalCard
class_name BetweenMissionsCard

# The card between two missions of a campaign run (#1724): who carried on, what each lost or gained
# since the battle began, who fell, and since #1729 the results: a mission line and a tally per unit,
# read from MissionSummary.results. Built from CampaignRun.report while the cleared board still stands.
# Its one button goes on: to the next mission, or after the last one back to Mission Select.
#
# Usage:  await BetweenMissionsCard.show_card(game_node, run.report, run.results, title, subtitle, button_text)

signal done

# The one ink for gear gained. QueueStyle has no "gained" role yet; a palette that needs one adds it.
const GAINED_INK := Color(0.55, 0.85, 0.55)
const COLUMNS := 3
const ROW_WIDTH := 250
const PORTRAIT := 40
# What the unit list may take of the 720 design height, the title, the subtitle and the button aside.
const MAX_LIST_HEIGHT := 420

var rows: Array[Control] = []
var tallies: Array[Label] = []
var mission_line: Label
var _fielded: Array = []


func _init() -> void:
	title_color = Color(1, 0.85, 0.3)   # the victory banner's gold: this card follows a win
	button_size = Vector2(240, 44)


static func show_card(game_node: Node, report: Array[Dictionary], results: Dictionary, title: String,
		subtitle: String, button_text: String) -> void:
	var card := BetweenMissionsCard.new()
	game_node.card_layer.add_child(card)
	card._build(game_node, report, results, title, subtitle, button_text)
	await card.done
	card.queue_free()


func _build(game_node: Node, report: Array[Dictionary], results: Dictionary, title: String,
		subtitle: String, button_text: String) -> void:
	_fielded = results.get("fielded", [])
	var content := _build_chrome(game_node)
	_build_title(content, title)
	var sub := _build_body(content, subtitle)
	sub.add_theme_color_override("font_color", QueueStyle.ink(QueueStyle.Role.HEADER_TEXT))

	var carried := report.filter(func(line: Dictionary) -> bool: return not line["fallen"])
	var fallen := report.filter(func(line: Dictionary) -> bool: return line["fallen"])

	mission_line = _build_body(content, mission_text(results, fallen.size()))
	mission_line.add_theme_font_size_override("font_size", 13)
	mission_line.add_theme_color_override("font_color", QueueStyle.ink(QueueStyle.Role.BODY_TEXT))

	# The list scrolls past MAX_LIST_HEIGHT, so a large roster never pushes the button off the card.
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	content.add_child(scroll)
	var list := VBoxContainer.new()
	list.add_theme_constant_override("separation", 8)
	scroll.add_child(list)
	list.add_child(_heading("CARRIED ON  (%d)" % carried.size()))
	list.add_child(_grid(carried))
	if not fallen.is_empty():
		list.add_child(_heading("FALLEN"))
		list.add_child(_grid(fallen))
	_bound_list.call_deferred(scroll, list)

	var buttons := _build_button_row(content, false, 24)
	_add_button(buttons, button_text, func(): done.emit())


# After the first layout, when the rows' minimums are real: measured at build they come out short.
func _bound_list(scroll: ScrollContainer, list: Control) -> void:
	var wanted := list.get_combined_minimum_size()
	scroll.custom_minimum_size = Vector2(wanted.x, minf(wanted.y, MAX_LIST_HEIGHT))


# "Won in 7 rounds · 9 enemies felled · 2 of yours downed · 1 fallen": the last two only when non-zero.
static func mission_text(results: Dictionary, fallen: int) -> String:
	var rounds := int(results.get("rounds", 0))
	var parts: Array[String] = ["Won in %d round%s" % [rounds, "" if rounds == 1 else "s"],
		"%d %s felled" % [int(results.get("enemies_felled", 0)),
			"enemy" if int(results.get("enemies_felled", 0)) == 1 else "enemies"]]
	var downed := int(results.get("downed", 0))
	if downed > 0:
		parts.append("%d of yours downed" % downed)
	if fallen > 0:
		parts.append("%d fallen" % fallen)
	return "   ·   ".join(parts)


# "34 dealt · 2 felled · 9 taken": dealt, felled and healed only when non-zero, taken always.
static func tally_text(tally: Dictionary) -> String:
	var parts: Array[String] = []
	for key: String in ["dealt", "felled", "healed"]:
		if int(tally.get(key, 0)) > 0:
			parts.append("%d %s" % [int(tally[key]), key])
	parts.append("%d taken" % int(tally.get("taken", 0)))
	return "  ·  ".join(parts)


func _heading(text: String) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", 14)
	label.modulate = Color(0.6, 0.6, 0.68)   # MissionSelectScreen._add_section's ink
	return label


func _grid(lines: Array) -> GridContainer:
	var grid := GridContainer.new()
	grid.columns = COLUMNS
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 6)
	for line: Dictionary in lines:
		var row := _row(line)
		rows.append(row)
		grid.add_child(row)
	return grid


# One unit: portrait, name, the pre-mission card's limb chips (FALLEN instead for the dead), then what
# changed. A fallen unit's node is freed, so its row draws the bare sprite and no aura ring.
func _row(line: Dictionary) -> Control:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", QueueStyle.section_box())
	panel.custom_minimum_size = Vector2(ROW_WIDTH, 0)
	var pad := MarginContainer.new()
	for side: String in ["left", "right", "top", "bottom"]:
		pad.add_theme_constant_override("margin_" + side, 5)
	panel.add_child(pad)
	var body := HBoxContainer.new()
	body.add_theme_constant_override("separation", 7)
	pad.add_child(body)

	var unit: Unit = line["unit"]
	if is_instance_valid(unit) and not line["fallen"]:
		body.add_child(AuraRing.for_portrait(unit, line["sprite"], PORTRAIT))
	else:
		body.add_child(bare_portrait(line["sprite"], PORTRAIT))

	var meta := VBoxContainer.new()
	meta.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	meta.add_theme_constant_override("separation", 3)
	body.add_child(meta)
	var name := Label.new()
	name.text = line["name"]
	name.add_theme_font_size_override("font_size", 13)
	name.add_theme_color_override("font_color", QueueStyle.ink(QueueStyle.Role.NAME_TEXT))
	meta.add_child(name)

	var tally := Label.new()
	tally.text = tally_text(line["tally"]) if _fielded.has(line["id"]) else "In reserve"
	tally.add_theme_font_size_override("font_size", 10)
	tally.add_theme_color_override("font_color", QueueStyle.ink(QueueStyle.Role.HEADER_TEXT))
	meta.add_child(tally)
	tallies.append(tally)

	var chips := HFlowContainer.new()
	chips.add_theme_constant_override("h_separation", 3)
	meta.add_child(chips)
	if line["fallen"]:
		chips.add_child(PreMissionCard._chip("FALLEN", QueueStyle.ink(QueueStyle.Role.ROW_REFUSED_BORDER),
				"Killed. Gone for the rest of the run."))
		panel.modulate = Color(1, 1, 1, 0.55)
		return panel
	for chip: Label in PreMissionCard.limb_chips(unit.unit_instance):
		chips.add_child(chip)

	var changes := HFlowContainer.new()
	changes.add_theme_constant_override("h_separation", 6)
	meta.add_child(changes)
	for slot: int in line["lost_limbs"]:
		var limb: String = UnitInstance.LIMB_FULL[slot]
		changes.add_child(_change("Lost: " + limb, QueueStyle.ink(QueueStyle.Role.ROW_REFUSED_BORDER),
				"%s lost this mission. It stays lost." % limb))
	for item: Item in line["gained"]:
		changes.add_child(_change("+ " + item.shown_name(), GAINED_INK, ItemText.hover(item, unit)))
	for item: Item in line["lost"]:
		changes.add_child(_change("− " + item.shown_name(), QueueStyle.ink(QueueStyle.Role.ROW_REFUSED_BORDER),
				ItemText.hover(item, unit)))
	if line["downed"]:
		var note := "Downed — back on their feet, full HP"
		changes.add_child(_change(note, QueueStyle.ink(QueueStyle.Role.HEADER_TEXT), note))
	return panel


# A map sprite cropped to the character, with no aura ring: for a unit with no live node (the fallen
# here, every carried entry on AssignmentsCard).
static func bare_portrait(sheet: Texture2D, px: float) -> TextureRect:
	var sprite := TextureRect.new()
	var ink := AtlasTexture.new()   # the character, not the sheet's padding (MapSpriteInk)
	ink.atlas = sheet
	var side := maxi(MapSpriteInk.INK_RECT.size.x, MapSpriteInk.INK_RECT.size.y) + 4
	ink.region = Rect2(MapSpriteInk.ink_centre(MapSpriteInk.SHEET) - Vector2(side, side) * 0.5, Vector2(side, side))
	sprite.texture = ink
	sprite.custom_minimum_size = Vector2(px, px)
	sprite.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	sprite.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	return sprite


func _change(text: String, ink: Color, tip: String) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", 10)
	label.add_theme_color_override("font_color", ink)
	label.tooltip_text = UiText.wrap(tip)
	label.mouse_filter = Control.MOUSE_FILTER_STOP
	return label
