extends GridContainer

# The unit face of the info card (HoverInfoPanelControl): portrait, name with its state icons, and
# HP, shown while that unit's ring is up (#1105). It sits on the card's dark frame in both palettes,
# so its inks are QueueStyle's frame roles.

const SEVERED_ARM := preload("res://Art/Icons/StateIcons/SeveredArm.png")
const SEVERED_LEG := preload("res://Art/Icons/StateIcons/SeveredLeg.png")
const STATUS_ICON_SIZE := Vector2i(16, 16)
const CRISIS_ICON := preload("res://Art/Icons/ActionIcons/CrisisIcon.png")

var unit: Unit
# The board the unit stands on, for a state held only while standing there (#1319).
var board: BoardContext
@onready var portrait_texture = $PortraitTexture
@onready var name_label = $NameRow/NameLabel
@onready var states_row = $NameRow/StatesRow
@onready var hp_label = $HPLabel

func restyle() -> void:
	name_label.add_theme_color_override("font_color", QueueStyle.ink(QueueStyle.Role.TITLE_TEXT))
	hp_label.add_theme_color_override("font_color", QueueStyle.ink(QueueStyle.Role.FRAME_TEXT))

func set_unit(target: Unit, on_board: BoardContext = null):
	if unit:
		unit.unit_instance.hp_changed.disconnect(_on_hp_changed)
		unit.unit_instance.died.disconnect(_on_unit_died)
		unit.stats_changed.disconnect(_on_stats_changed)
		unit.downed_countdown_changed.disconnect(_on_countdown_changed)
	unit = target
	board = on_board

	if unit == null:
		name_label.text = ""
		hp_label.text = ""
		portrait_texture.texture = null
		StateIcons.populate(states_row, [])
		return

	if unit.unit_data.portrait == null:
		portrait_texture.texture = load("res://Art/Units/Portraits/faceless_one.png")
	else:
		portrait_texture.texture = unit.unit_data.portrait

	unit.unit_instance.died.connect(_on_unit_died)
	unit.unit_instance.hp_changed.connect(_on_hp_changed)
	unit.stats_changed.connect(_on_stats_changed)
	unit.downed_countdown_changed.connect(_on_countdown_changed)

	_refresh()

func _on_unit_died():
	hp_label.text = "DED X_X"

func _refresh():
	if unit == null:
		name_label.text = "ERROR"
		hp_label.text = "ERROR"
		return
	name_label.text = unit.unit_data.display_name
	_refresh_hp()
	_refresh_status_icons()

func _refresh_hp():
	if unit == null:
		return
	hp_label.text = "%d/%d" % [unit.get_current_hp(), unit.get_max_hp()]

# The card re-reading its unit's states after a pass played (#1319).
func refresh_states() -> void:
	_refresh_status_icons()

# Element states first (this CLEARS the row), then lifecycle/maim status icons appended after.
func _refresh_status_icons():
	if unit == null:
		return
	StateIcons.populate(states_row, GasRules.states_of(unit, board))
	# The glyph says it is a body, the count says how long it has — two claims since #1002, because a
	# heal stops the clock without standing anyone up.
	if unit.awaits_rescue():
		# A drowning body wears the downed glyph until it has its own look (#1657).
		_add_status_icon(StateIcons.DOWNED)
		if unit.downed_turns_remaining > 0:
			_add_status_count(unit.downed_turns_remaining)
	elif unit.wears_wounded():
		# Standing again after a down (#1174); a body's DOWN glyph already says it.
		_add_status_icon(StateIcons.WOUNDED)
	if unit.unit_instance.is_maimed():
		_add_status_icon(_maim_icon())
	if unit.in_crisis:
		_add_status_icon(CRISIS_ICON)

func _maim_icon() -> Texture2D:
	if unit.unit_instance.empty_leg_count() > 0:
		return SEVERED_LEG
	return SEVERED_ARM

func _add_status_icon(tex: Texture2D):
	var rect := TextureRect.new()
	rect.texture = tex
	rect.custom_minimum_size = STATUS_ICON_SIZE
	rect.expand_mode = TextureRect.EXPAND_KEEP_SIZE
	rect.stretch_mode = TextureRect.STRETCH_KEEP
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	states_row.add_child(rect)

func _add_status_count(n: int):
	var lbl := Label.new()
	lbl.text = str(n)
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	states_row.add_child(lbl)

func _on_hp_changed(_current, _max):
	_refresh_hp()

# A lost limb settles through Unit._settle_stat_change, which emits this (#1174) -- the one repaint a
# STANDING maim gets, since no lifecycle signal fires for it.
func _on_stats_changed():
	_refresh_hp()
	_refresh_status_icons()

func _on_countdown_changed(_turns: int):
	_refresh_status_icons()
