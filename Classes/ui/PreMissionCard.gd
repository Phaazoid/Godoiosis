extends PanelContainer
class_name PreMissionCard

# One roster member, on a RosterScreen's card grid: the pre-mission screen's (#740) and the camp's (#1730).
# A NULL CONTROLLER MEANS NO MISSION, the camp's case: no Deploy toggle, no VIP marks, no air lines.
#
# Self-contained by design -- there is no drill-down, so everything the player weighs when choosing a
# force is on the face of it: who they are, what shape they are in, what they carry, and whether they
# are going.
#
# EVERY NUMBER IS READ, NEVER RE-DERIVED. Effective stats come off Unit.get_effective_stat (the full
# base -> limb -> jobs -> effects -> gear chain), DEF off get_effective_def, weight off get_weight,
# abilities off get_live_abilities -- the same answers the inspect panel gives, because #731 ruling 7
# spawns the whole roster as real Units precisely so an undeployed one can be asked. A second
# implementation reading UnitInstance directly is the duplicate seam that ruling exists to prevent.
#
# LAYOUT, from his sketch and three mockup rounds: the unit fills the left, what it CARRIES fills
# the right, and the strip along the bottom is derived numbers plus the deploy toggle. The card is
# deliberately roomier than its content needs -- room to add later is the point (dev, 2026-09-05).
#
# THE JOB PICKER IS THE ONE THING ON THIS CARD THAT WRITES (#742), and it writes through the screen,
# not from here -- the card judges nothing and owns no state, exactly as it does not judge a gear move.
#
# WHY THE ITEM LIST IS THE STASH'S OWN ROW, and why the block reason lives HERE: EquippableData
# .can_equip takes a WIELDER, so the stash -- which has no unit selected -- structurally cannot say
# whether a thing is usable. That reading belongs to the card and nowhere else (dev, 2026-09-05).
#
# NOTHING IN HERE MAY DEMAND WIDTH FROM ITS CONTENT. The grid divides its row three ways and an
# HFlowContainer's minimum width is its widest child, so one long ability name would walk the whole
# column out of the region -- the #685 failure, one surface over. Every content-bearing label is
# clip_text with the full string on hover, so the card's minimum size is a constant.
#
# WHICH IS A CEILING, NOT A FIXED WIDTH (#989). A clip_text Label declares a minimum width of 1, and a
# container hands a child exactly its minimum -- so a chip pinned at CHIP_MIN_W was pinned at 30px
# whatever was written in it, and the law above was being kept by refusing to draw rather than by
# bounding. A chip asks for its own text up to CHIP_MAX_W, the same constant the job picker demands of
# that column, so the constant this file's minimum size rests on has not moved.
#
# THE JOB ROW MAY BE ABSENT (#964). A mission names which jobs it offers, and one that offers none to a
# unit holding none draws no picker -- so this column's minimum can fall BELOW that constant, which is
# a bound the law does not care about, and nothing else in here reads the picker's existence except
# _refresh_job's early-out.
#
# A ROSTER VIP WEARS FOUR MARKS (#1456, the dev's "ship all of it"): a gold frame, a star seal on the
# portrait, a "VIP" pill on the name line, and a toggle that reads Required and cannot be pressed. All
# four ask one question, the phase's is_forced, which is also what refuses the Undeploy.

signal deploy_toggled(unit: Unit)
# A row was clicked -- the item under the cursor, or null for an empty slot. The screen holds the
# selection, because a selection that outlives a redraw cannot live on a row the redraw frees (#107).
signal gear_clicked(item: Item, owner_unit: Unit)
# The cursor entered or left one of the item rows (#745). The SCREEN decides what a hover means,
# because only it knows whether something is already in hand.
signal gear_hovered(item: Item, card: PreMissionCard)
signal gear_unhovered(card: PreMissionCard)
# A job was chosen from this card's picker (#742). The SCREEN performs it, for the same reason it owns
# every gear move: the card judges nothing and writes nothing.
signal job_picked(target: Unit, job_id: String)
# The detail chip on a gear row was pressed (#732, widened at #1019). The SCREEN opens the card, for
# the same reason it performs every gear move: this card judges nothing and owns no state.
#
# ONE SIGNAL FOR EVERY KIND, and it is Law #4 rather than tidiness: a weapon's chip and a rune's chip
# ask the identical question -- open this item's detail card -- and the screen is already the only
# thing that opens one. A second signal beside it would be a second answer whose only difference is
# which card the handler reaches for, which is a fact the ITEM already carries.
signal detail_requested(item: Item, owner: Unit)

# The inspect panel owns the ability tooltip wording and its builders are static for exactly this
# reason -- one sentence, two surfaces. Preloaded because that file is a scene script with no
# class_name; tests/ui/test_info_panel_text.gd reaches it the same way.
const InfoPanel := preload("res://Classes/ui/panels/info_panel.gd")

const CARD_HEIGHT := 208
const ITEM_COLUMN := 128
const SPRITE := 52
const CHIP_MIN_W := 30
const JOB_PICKER_MIN_W := 84
# What a chip may grow to. NOT a taste value: it is the SAME constant the job picker demands of this
# column, so a chip can never be the widest thing in it and this file's header law is satisfied by
# arithmetic rather than by a promise (#989). Stated as a ceiling rather than as "the picker already
# demands it", because since #964 the picker may not be built at all -- and a column with no picker is
# narrower than one with it, never wider, so the bound holds either way.
const CHIP_MAX_W := JOB_PICKER_MIN_W
const NO_JOB_LABEL := "— none —"

# The VIP marks' geometry (#1456), as drawn in the mocks the dev picked from.
const VIP_SEAL := 17            # the portrait seal's disc
const VIP_SEAL_OVERHANG := 2.5  # how far it sits out past the portrait's corner
const VIP_PILL_STAR := 10
const VIP_PILL_GAP := 8         # between the name and its pill
const VIP_TEXT_OUTLINE := 2     # the gold words' outline on parchment (transparent on slate)
const VIP_TOGGLE_OUTLINE := 3   # ...one heavier on the toggle, whose word is a size larger
const VIP_TEXT := "VIP"         # PLACEHOLDER, like every line a player reads
const REQUIRED_TEXT := "✓ Required"

# The ghost of the piece in hand (#962), from the mock the dev approved.
const GHOST_PREFIX := "+ "
const GHOST_ALPHA := 0.85

# Every stat, in Stats.Stat declaration order, in two columns. Read off the enum rather than listed
# here, so a new stat appears without an edit -- #120's BLD did, as the ninth.
const STAT_COLUMNS := 2

var unit: Unit
# Set by the screen, which owns the Loadout and therefore the only judgement about a move (#741).
# The card wires them into every row it draws rather than judging anything itself.
var judge_move: Callable = Callable()
var perform_move: Callable = Callable()
var may_lift: Callable = Callable()
# What the screen currently has in hand, so a picked-up row reads as picked up on this side too.
# Told rather than asked: the card has no business knowing the screen exists.
var selected_item: Item
# ...and what it has in hand when it is NOT this unit's (#962), told the same way: the piece is
# ghosted into the slot a click here would fill, with what it would do in this unit's hands.
var in_hand: Item

var _deploy_button: Button   # null with no mission
var _loadout: Loadout
var _controller: MissionController
var _aura_ring: AuraRing
var _limbs_row: HFlowContainer
var _job_picker: OptionButton
var _abilities_row: HFlowContainer
var _stats_grid: GridContainer
var _items_column: VBoxContainer
# The stat value labels, by stat, so a preview can rewrite them IN PLACE (#745). Re-captured on every
# _refresh_stats, which is the only thing that builds them.
var _stat_values: Dictionary[Stats.Stat, Label] = {}
var _previewing := false
var _derived_label: Label
# The VIP marks (#1456), built on every card and shown on a roster VIP's, since the flag can be ticked
# in the dev tools while the screen is up.
var _name_label: Label
var _vip_seal: VipStar
var _vip_pill: PanelContainer
var _deploy_required := false


# The move callables are arguments rather than fields set afterwards, and that is not style: _build
# draws the item rows, so a card built first and wired second renders its whole inventory with dead
# Callables and only recovers on the next refresh.
static func build(target: Unit, loadout: Loadout, controller: MissionController = null,
		judge := Callable(), perform := Callable(), lift := Callable()) -> PreMissionCard:
	var card := PreMissionCard.new()
	card.unit = target
	card._loadout = loadout
	card._controller = controller
	card.judge_move = judge
	card.perform_move = perform
	card.may_lift = lift
	card._build()
	return card


func _build() -> void:
	custom_minimum_size = Vector2(0, CARD_HEIGHT)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	clip_contents = true
	add_theme_stylebox_override("panel", QueueStyle.section_box())

	var pad := MarginContainer.new()
	pad.add_theme_constant_override("margin_left", 6)
	pad.add_theme_constant_override("margin_right", 6)
	pad.add_theme_constant_override("margin_top", 6)
	pad.add_theme_constant_override("margin_bottom", 6)
	add_child(pad)

	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 6)
	pad.add_child(column)

	var body := HBoxContainer.new()
	body.add_theme_constant_override("separation", 6)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(body)
	body.add_child(_build_unit_half())
	body.add_child(_build_carried_half())

	column.add_child(_build_foot())
	refresh()


# --- the unit half -------------------------------------------------------------------------------

func _build_unit_half() -> Control:
	var left := VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.add_theme_constant_override("separation", 5)

	var who := HBoxContainer.new()
	who.add_theme_constant_override("separation", 7)
	left.add_child(who)

	# The sprite's own column, SPRITE wide, which is what leaves `meta` the rest of the row. The NAME
	# used to live in here too -- see below for why it cannot.
	var identity := VBoxContainer.new()
	identity.custom_minimum_size.x = SPRITE
	identity.add_theme_constant_override("separation", 2)
	who.add_child(identity)

	# The portrait is DRAWN BY THE AURA RING rather than sitting beside it (#930) -- one canvas, so the
	# ring can frame the character's own ink and the hover readout can land on top of the sprite
	# instead of underneath it. The ring rides the portrait precisely so the card's BODY stays empty:
	# that room is spoken for by a weapon-proficiency readout the day proficiency does something
	# (dev, 2026-09-12), and this is the one placement of the five drawn that does not spend it.
	_aura_ring = AuraRing.for_portrait(unit, unit.unit_data.map_sprite, SPRITE)
	identity.add_child(_aura_ring)
	# The VIP seal rides the portrait's top-left corner (#1456), on a disc of the card's own paper so
	# it reads over the sprite and the aura ticks alike.
	var paper := QueueStyle.ink(QueueStyle.Role.SECTION_BG)
	paper.a = 1.0
	_vip_seal = VipStar.make(QueueStyle.ink(QueueStyle.Role.VIP_INK),
			QueueStyle.ink(QueueStyle.Role.VIP_OUTLINE), VIP_SEAL, paper)
	_vip_seal.position = Vector2(-VIP_SEAL_OVERHANG, -VIP_SEAL_OVERHANG)
	_vip_seal.size = Vector2(VIP_SEAL, VIP_SEAL)
	_aura_ring.add_child(_vip_seal)

	# Beside the sprite: what shape they are in, what they do, and what that grants them.
	var meta := VBoxContainer.new()
	meta.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	meta.add_theme_constant_override("separation", 4)
	who.add_child(meta)

	_limbs_row = HFlowContainer.new()
	_limbs_row.add_theme_constant_override("h_separation", 3)
	_limbs_row.add_theme_constant_override("v_separation", 2)
	meta.add_child(_limbs_row)

	# A mission that offers no job draws no row at all (#964), so this is the one meta child that may
	# be absent.
	var picker := _build_job_picker()
	if picker != null:
		meta.add_child(picker)

	_abilities_row = HFlowContainer.new()
	_abilities_row.add_theme_constant_override("h_separation", 3)
	_abilities_row.add_theme_constant_override("v_separation", 2)
	meta.add_child(_abilities_row)

	# THE NAME SPANS THE WHOLE COLUMN, and that is the fix rather than a widening (#944). It used to
	# sit inside `identity`, where a VBox child is exactly its container's width -- so a name was
	# clipped to the 52-px PORTRAIT column, and because it draws CENTRED it lost its first letter and
	# its last at once: "Noemie" rendered as a mangled word rather than as a truncated one. The clip
	# STAYS -- it is this file's header law, and what keeps the card's minimum size a constant -- but
	# the box it clips against is now the unit half, which is five times the room and holds every
	# name the game ships. Left-aligned so it grows rightwards into that room (dev, 2026-09-13:
	# "cut off instead of continuing to the right"), and it still sits under the sprite, `who` being
	# one row and this the next.
	var name_label := Label.new()
	name_label.text = unit.get_unit_name()
	name_label.clip_text = true
	name_label.tooltip_text = unit.get_unit_name()
	name_label.mouse_filter = Control.MOUSE_FILTER_STOP
	# NAME_TEXT, not TITLE_TEXT: this card's ground is section_box(), which is PAPER under parchment,
	# and TITLE_TEXT is the role that stays light for the dark frame -- the same cream, exactly (#814).
	name_label.add_theme_color_override("font_color", QueueStyle.ink(QueueStyle.Role.NAME_TEXT))
	left.add_child(name_label)
	_name_label = name_label

	# The VIP pill rides the NAME LINE (#1456): on a row of its own it grew a card with a job picker
	# 11px, past BAND_HEIGHT's two whole rows. A CHILD of the name rather than a sibling, because a
	# sibling would need the name's width and clip_text exists to deny it: the pill is seated just past
	# the text (_seat_vip_pill) and the name clips short of the pill.
	_vip_pill = _build_vip_pill()
	name_label.add_child(_vip_pill)
	name_label.resized.connect(_seat_vip_pill)

	# Pushed to the bottom of the column, so the card's spare room sits between the kit readout and
	# the numbers rather than under everything.
	_stats_grid = GridContainer.new()
	_stats_grid.columns = STAT_COLUMNS
	_stats_grid.size_flags_vertical = Control.SIZE_EXPAND_FILL | Control.SIZE_SHRINK_END
	_stats_grid.add_theme_constant_override("h_separation", 12)
	_stats_grid.add_theme_constant_override("v_separation", 0)
	left.add_child(_stats_grid)
	return left


# --- the job picker (#742) ------------------------------------------------------------------------

# BUILT ONCE AND NEVER REBUILT. _refresh_job below only moves the selection, because the refresh that
# follows a pick would otherwise replace the very control the pick came out of.
#
# NULL WHEN THERE IS NOTHING TO OFFER (#964) — a dropdown holding only "— none —" is a control that
# cannot do anything, and an absent row reads as a mission that has no jobs rather than as a card that
# failed to draw. Every later reader guards on _job_picker being null.
#
# fit_to_longest_item is the knob that matters here, not clip_text: it defaults TRUE, which makes an
# OptionButton's minimum width its widest ITEM — one long job name and the card's column walks out of
# the region, which is the law in this file's header and the #685 failure one surface over.
#
# What it lists is Loadout.offered_jobs_for: the mission's offer plus what this unit holds (#964).
func _build_job_picker() -> Control:
	var ids := _loadout.offered_jobs_for(unit)
	if ids.is_empty():
		return null

	_job_picker = OptionButton.new()
	_job_picker.flat = true            # it is the job ROW with a caret, not a widget dropped on the card
	_job_picker.clip_text = true
	_job_picker.fit_to_longest_item = false
	_job_picker.custom_minimum_size.x = JOB_PICKER_MIN_W
	_job_picker.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_job_picker.focus_mode = Control.FOCUS_NONE   # Tab belongs to the board swap (#774)
	_job_picker.add_theme_font_size_override("font_size", 11)
	# ALL the states, because a Button falls back to the THEME's hover/pressed/focus inks
	# independently — a normal-state-only override comes undone the moment the cursor lands on it,
	# which is the parchment bug #774 had to fix on the board's own buttons. Disabled keeps the dimmer
	# ink deliberately: greyed has to READ as greyed in both palettes.
	for state: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		_job_picker.add_theme_color_override(state, QueueStyle.ink(QueueStyle.Role.NAME_TEXT))
	_job_picker.add_theme_color_override("font_disabled_color",
		QueueStyle.ink(QueueStyle.Role.HEADER_TEXT))

	# Sorted by display name: the roster's own list is authored in tick order and get_jobs() is a
	# filesystem scan, so an unsorted list would order itself differently on a different machine.
	# "None" leads, and it is a real choice — every roster character today authors no starting job, so
	# it is the state the control opens in.
	_job_picker.add_item(NO_JOB_LABEL)
	_job_picker.set_item_metadata(0, "")
	ids.sort_custom(func(a: String, b: String) -> bool:
		return _job_name(a).naturalnocasecmp_to(_job_name(b)) < 0)
	for id: String in ids:
		_job_picker.add_item(_job_name(id))
		_job_picker.set_item_metadata(_job_picker.item_count - 1, id)

	_job_picker.item_selected.connect(_on_job_item_selected)
	# The POPUP owns about_to_popup, not the OptionButton — it is a Window of its own.
	_job_picker.get_popup().about_to_popup.connect(_refresh_job_options)
	return _job_picker


func _job_name(id: String) -> String:
	var job: JobData = JobCatalog.get_job(id)
	return job.display_name if job != null and job.display_name != "" else id


func _on_job_item_selected(index: int) -> void:
	job_picked.emit(unit, String(_job_picker.get_item_metadata(index)))


# What picking each option would DO, refreshed every time the list opens because the unit's gear and
# stats move underneath it.
#
# A TOOLTIP rather than #745's in-place annotation on the stat grid, and the reason is physical: the
# popup is its own window and it opens OVER that grid, so an annotation under the list is one the
# player cannot see while choosing.
func _refresh_job_options() -> void:
	var popup: PopupMenu = _job_picker.get_popup()
	for i in _job_picker.item_count:
		popup.set_item_tooltip(i, UiText.wrap(job_option_text(String(_job_picker.get_item_metadata(i)))))


# Every number here is DERIVED at read time from the same walk the change itself makes, never authored
# (the Glossary's rule) — so retuning a nudge rewords this for free. The gear line is the one that
# earns the tooltip: a pick can take armour off, and picking the old job back does not put it on.
func job_option_text(job_id: String) -> String:
	var held: Array[String] = unit.unit_instance.jobs
	if held.size() == 1 and held[0] == job_id:
		return "%s — held now." % _job_name(job_id)
	if held.is_empty() and job_id == "":
		return "No job — held now."

	var ids: Array[String] = []
	if job_id != "":
		ids.append(job_id)

	var lines: Array[String] = []
	var deltas: Array[String] = []
	for stat: Stats.Stat in Stats.STAT_DEFAULTS:
		var now := unit.get_effective_stat(stat)
		var then := unit.previewed_stat_for_jobs(stat, ids)
		if now != then:
			deltas.append("%s %d → %d" % [String(Stats.Stat.keys()[stat]), now, then])
	var def_now := unit.get_effective_def()
	var def_then := unit.previewed_def_for_jobs(ids)
	if def_now != def_then:
		deltas.append("DEF %d → %d" % [def_now, def_then])
	var mov_now := unit.get_mov()
	var mov_then := unit.previewed_mov_for_jobs(ids)
	if mov_now != mov_then:
		deltas.append("MOV %d → %d" % [mov_now, mov_then])
	lines.append(", ".join(deltas) if not deltas.is_empty() else "No change to the numbers.")

	for piece: EquippableData in unit.gear_lost_under_jobs(ids):
		var armor := piece as ArmorData
		var demand := armor.requirement_text() if armor != null else ""
		lines.append("%s comes off%s, and picking the old job back does not put it on." % [
			piece.display_name, "" if demand == "" else " (needs %s)" % demand])

	lines.append_array(_ability_deltas(ids))
	return "\n".join(lines)


# Gained and lost, by ability ID — the same key AbilityData.add_live dedupes on, so a job and a worn
# piece granting the same thing reads as no change rather than as both.
func _ability_deltas(ids: Array[String]) -> Array[String]:
	var now_live: Array[AbilityData] = unit.get_live_abilities()
	var then_live: Array[AbilityData] = unit.previewed_abilities_for_jobs(ids)
	var now_ids: Dictionary[Abilities.Id, bool] = {}
	for ability: AbilityData in now_live:
		now_ids[ability.id] = true
	var then_ids: Dictionary[Abilities.Id, bool] = {}
	for ability: AbilityData in then_live:
		then_ids[ability.id] = true

	var lines: Array[String] = []
	var gained: Array[String] = []
	for ability: AbilityData in then_live:
		if not now_ids.has(ability.id):
			gained.append(ability.display_name)
	if not gained.is_empty():
		lines.append("Gains %s." % ", ".join(gained))
	var lost: Array[String] = []
	for ability: AbilityData in now_live:
		if not then_ids.has(ability.id):
			lost.append(ability.display_name)
	if not lost.is_empty():
		lines.append("Loses %s." % ", ".join(lost))
	return lines


# --- what they carry -----------------------------------------------------------------------------

func _build_carried_half() -> Control:
	_items_column = VBoxContainer.new()
	_items_column.custom_minimum_size.x = ITEM_COLUMN
	_items_column.size_flags_horizontal = Control.SIZE_SHRINK_END
	_items_column.add_theme_constant_override("separation", 3)
	return _items_column


# --- the derived strip ---------------------------------------------------------------------------

func _build_foot() -> Control:
	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 6)

	_derived_label = Label.new()
	_derived_label.add_theme_font_size_override("font_size", 11)
	_derived_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_derived_label.clip_text = true
	_derived_label.mouse_filter = Control.MOUSE_FILTER_STOP
	_derived_label.add_theme_color_override("font_color", QueueStyle.ink(QueueStyle.Role.BODY_TEXT))
	foot.add_child(_derived_label)
	if _controller == null:
		return foot

	_deploy_button = Button.new()
	_deploy_button.add_theme_font_size_override("font_size", 11)
	_deploy_button.pressed.connect(func() -> void: deploy_toggled.emit(unit))
	# The Required state's gold band is the box's own border; its parchment outline is drawn over it.
	_deploy_button.draw.connect(func() -> void:
		if _deploy_required:
			VipStar.draw_band_outline(_deploy_button, Rect2(Vector2.ZERO, _deploy_button.size),
					QueueStyle.VIP_TOGGLE_BAND, 4))
	foot.add_child(_deploy_button)
	return foot



# Everything that can change while the screen is open. Called on build and whenever the screen
# refreshes -- deploying somebody changes another card's toggle (the cap), and coming back from the
# board can have changed anyone's.
func refresh() -> void:
	if not is_instance_valid(unit):
		return
	_refresh_frame()
	_refresh_vip()
	_aura_ring.refresh()   # refresh(), not set_unit(): the unit never changes, and a hover must survive
	_refresh_limbs()
	_refresh_job()
	_refresh_abilities()
	_refresh_stats()
	_refresh_items()
	_refresh_foot()


func _refresh_limbs() -> void:
	_clear(_limbs_row)
	for chip: Label in limb_chips(unit.unit_instance):
		_limbs_row.add_child(chip)


# The limb chips, one per limb that is not natural, or "whole". Static: the between-missions card
# draws the same row (#1724).
static func limb_chips(inst: UnitInstance) -> Array[Label]:
	var states: Dictionary[UnitInstance.LimbSlot, UnitInstance.LimbState] = {}
	for slot: UnitInstance.LimbSlot in inst.limbs:
		states[slot] = inst.limbs[slot].state
	return limb_chips_of(states)


# The same chips from a slot -> state map, for a surface drawn from saved entries (AssignmentsCard, #1731).
static func limb_chips_of(states: Dictionary[UnitInstance.LimbSlot, UnitInstance.LimbState]) -> Array[Label]:
	var chips: Array[Label] = []
	var hurt := false
	for slot: UnitInstance.LimbSlot in UnitInstance.LIMB_SHORT:
		var state: UnitInstance.LimbState = states.get(slot, UnitInstance.LimbState.NATURAL)
		if state == UnitInstance.LimbState.NATURAL:
			continue
		hurt = true
		var maimed := state == UnitInstance.LimbState.EMPTY
		# The prosthetic blue is adapted rather than authored twice: pale enough to GLOW on slate is
		# pale enough to vanish on paper, and only its weight may move (#814).
		chips.append(_chip(UnitInstance.LIMB_SHORT[slot],
			QueueStyle.ink(QueueStyle.Role.ROW_REFUSED_BORDER) if maimed
				else QueueStyle.adapted_ink(Color(0.62, 0.82, 1.0)),
			"%s: %s" % [UnitInstance.LIMB_FULL[slot], "maimed" if maimed else "prosthetic"]))
	# A whole body is worth saying out loud -- an empty row reads as a card that failed to draw.
	if not hurt:
		chips.append(_chip("whole", QueueStyle.ink(QueueStyle.Role.HEADER_TEXT),
			"Every limb natural"))
	return chips


# MOVES THE SELECTION, BUILDS NOTHING. See _build_job_picker.
func _refresh_job() -> void:
	if _job_picker == null:
		return   # this mission offers no job and this unit holds none -- there is no row (#964)
	var jobs: Array[String] = unit.unit_instance.jobs
	var refusal := unit.job_change_block_reason("")
	_job_picker.disabled = refusal != ""
	if refusal != "":
		# More than one job held. One-job-at-a-time binds at the ROSTER (#731 ruling 10), so a picker
		# that replaced here would perform the exact silent truncation that ruling rejected: it names
		# all of them and declines instead. RosterLint files the authoring mistake behind it.
		# select(-1) comes FIRST — it clears the text this line then writes.
		_job_picker.select(-1)
		var names: Array[String] = []
		for id: String in jobs:
			names.append(_job_name(id))
		_job_picker.text = ", ".join(names)
		_job_picker.tooltip_text = UiText.wrap(refusal)
		return

	var held := jobs[0] if not jobs.is_empty() else ""
	var matched := false
	for i in _job_picker.item_count:
		if String(_job_picker.get_item_metadata(i)) == held:
			_job_picker.select(i)
			matched = true
			break
	if not matched:
		# A BACKSTOP since #964, no longer the ordinary path: a held job is in the list by construction
		# now (Loadout.offered_jobs_for unions it in), including one no catalogue file answers, which
		# lists under its raw id. This survives for a job assigned after the picker was built --
		# nothing does that today -- and says the raw id rather than claiming "none".
		_job_picker.select(-1)
		_job_picker.text = held
	_job_picker.tooltip_text = UiText.wrap(
		"The job this unit fights under. One at a time — picking another replaces it.")


func _refresh_abilities() -> void:
	_clear(_abilities_row)
	var live: Array[AbilityData] = unit.get_live_abilities()
	if live.is_empty():
		var none := Label.new()
		none.text = "no abilities"
		none.add_theme_font_size_override("font_size", 10)
		none.add_theme_color_override("font_color", QueueStyle.ink(QueueStyle.Role.HEADER_TEXT))
		_abilities_row.add_child(none)
		return
	# Text chips rather than 16x16 badges: AbilityData has no icon field, and the real cost of one
	# is authoring an icon per ability rather than adding the property (#740's own note, confirmed).
	for ability: AbilityData in live:
		var kind := String(AbilityData.AbilityKind.keys()[ability.kind]).capitalize()
		_abilities_row.add_child(_chip(ability.display_name,
			QueueStyle.adapted_ink(Color(0.78, 0.74, 0.94)),
			InfoPanel.ability_tooltip(ability.display_name, kind, ability.description)))


# With a weapon in hand, the KEYS of the stats its blend reads are lit (#962), so a row of cards says
# why one unit hits harder with it than another. In the damage badge's ink, so the keys and the number
# they make read as one. Keys only: #745's preview rewrites the VALUES in place, and would put a tint
# on them back to rest.
func _refresh_stats() -> void:
	_clear(_stats_grid)
	_stat_values.clear()
	var lit := _lit_stats()
	for stat: Stats.Stat in Stats.STAT_DEFAULTS:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 6)
		var key := Label.new()
		key.text = String(Stats.Stat.keys()[stat])
		key.add_theme_font_size_override("font_size", 11)
		key.add_theme_color_override("font_color", QueueStyle.ink(
			QueueStyle.Role.EMPHASIS_TEXT if lit.has(stat) else QueueStyle.Role.HEADER_TEXT))
		key.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(key)
		var value := Label.new()
		value.text = str(unit.get_effective_stat(stat))
		value.add_theme_font_size_override("font_size", 11)
		_rest_ink(value)
		row.add_child(value)
		_stat_values[stat] = value
		_stats_grid.add_child(row)


func _refresh_items() -> void:
	_clear(_items_column)
	# Where the piece in hand would land: add_item's own gate, then its own slot (the first empty one).
	var landing := -1
	if in_hand != null and unit.add_block_reason(in_hand) == "":
		landing = unit.inventory.find(null)
	for i in range(Unit.MAX_INVENTORY_SIZE):
		var item: Item = unit.inventory[i] if i < unit.inventory.size() else null
		var row := _item_row(item)
		if i == landing:
			_ghost(row)
		_items_column.add_child(row)


func _refresh_foot() -> void:
	# Weight is the body (BLD) plus what is carried (#120), and its band costs MOV (#1176) -- so MOV
	# leads the row: picking gear changes how far the unit walks, and this is the one place that says so
	# before the battle. One row fits the narrowest card with ~12px spare (measured 2026-10-01).
	_derived_label.text = "MOV %d  ·  WT %d  ·  DEF %d" % [
		unit.get_mov(), unit.get_weight(), unit.get_effective_def()]
	_derived_label.tooltip_text = UiText.wrap(
		"MOV is how many tiles the unit can move, after its weight. "
		+ "WT is a total of a unit's BLD and the weight of what they are carrying. "
		+ "DEF is the effective value, armour included.")
	if _controller == null:
		return

	var deployed: bool = _controller.game.is_deployed(unit)   # game is untyped: no inference
	# A deployed roster VIP is REQUIRED (#1456): the phase refuses to send them back, in the words
	# the ring's greyed row uses. One in reserve -- a replay with no room -- is an ordinary Deploy.
	var required := _controller.undeploy_block_reason(unit) if deployed else ""
	_deploy_required = required != ""
	if _deploy_required:
		_deploy_button.text = REQUIRED_TEXT
	else:
		_deploy_button.text = "✓ Deployed" if deployed else "Deploy"
	var blocked := required if _deploy_required else (_deploy_block_reason() if not deployed else "")
	_deploy_button.disabled = blocked != ""
	_deploy_button.tooltip_text = UiText.wrap(blocked if blocked != "" else Glossary.short(
		Glossary.Term.UNDEPLOY if deployed else Glossary.Term.DEPLOY))
	_refresh_deploy_chrome(deployed, blocked != "")


# The toggle wears its state on its OUTLINE (#978). It was a bare Button, and the engine default's
# dark box is invisible against this card's dark ground -- the one control on the card read as a
# caption. The BORDER carries it, never a fill: _refresh_frame's argument one node down.
#
# EVERY SLOT OR NONE. Overriding `normal` alone leaves the engine's boxes under hover/pressed/focus,
# so the outline would vanish the moment the pointer touched it. font_hover_color is not optional
# either: unset it falls through to a near-white that parchment's cream card cannot carry, which is
# #814's own bug -- and test_pre_mission_contrast reads that slot for exactly this reason.
#
# GODOT DRAWS font_disabled_color, NEVER font_color, ON A DISABLED BUTTON -- so a disabled state's ink
# has to land there or it is invisible. Two states are disabled since #1456, grey BLOCKED and gold
# REQUIRED, so it is said every refresh rather than once at build.
func _refresh_deploy_chrome(deployed: bool, blocked: bool) -> void:
	var state: QueueStyle.Deployment = QueueStyle.Deployment.BENCHED
	if _deploy_required:
		state = QueueStyle.Deployment.REQUIRED
	elif blocked:
		state = QueueStyle.Deployment.BLOCKED
	elif deployed:
		state = QueueStyle.Deployment.PLACED
	for slot: String in ["normal", "pressed", "disabled", "focus"]:
		_deploy_button.add_theme_stylebox_override(slot, QueueStyle.deploy_box(state, false))
	_deploy_button.add_theme_stylebox_override("hover", QueueStyle.deploy_box(state, true))
	var tint := QueueStyle.deploy_ink(state)
	for slot: String in ["font_color", "font_hover_color", "font_pressed_color"]:
		_deploy_button.add_theme_color_override(slot, tint)
	_deploy_button.add_theme_color_override("font_disabled_color", tint if _deploy_required
			else QueueStyle.deploy_ink(QueueStyle.Deployment.BLOCKED))
	# The gold word wears the VIP outline, transparent on slate (QueueStyle.VIP_OUTLINE).
	_deploy_button.add_theme_constant_override("outline_size", VIP_TOGGLE_OUTLINE if _deploy_required else 0)
	_deploy_button.add_theme_color_override("font_outline_color",
			QueueStyle.ink(QueueStyle.Role.VIP_OUTLINE))
	_deploy_button.queue_redraw()


# Why this unit cannot be placed right now -- "" when it can. Both halves are real and neither
# implies the other: a full cap with room on the zone, and a full zone under an unreached cap.
# A unit that is COMING WITH YOU wears the friendly ink around its whole card, which is how the grid
# reads at a glance rather than by checking six toggles. The same question the toggle's own label
# asks, through the same door -- a second spelling here is a card that could disagree with its own
# button.
#
# A roster VIP's card is framed in gold instead (#1456), deployed or not: what it says is that this
# unit is not the player's to leave behind, which outranks whether it is placed yet.
func _refresh_frame() -> void:
	var deployed: bool = _controller != null and _controller.game.is_deployed(unit)
	add_theme_stylebox_override("panel", QueueStyle.vip_section_box() if _is_vip()
			else QueueStyle.section_box(deployed))
	queue_redraw()


# The gold band's parchment outline, over the box and under the card's contents. The outside is the
# dark frame, and clipped besides, so only the inner line is drawn.
func _draw() -> void:
	if _is_vip():
		VipStar.draw_band_outline(self, Rect2(Vector2.ZERO, size), QueueStyle.VIP_FRAME_BAND, 6, false)


# The VIP marks' one question (#1456), the phase's own: the grid order and the toggle ask it too.
func _is_vip() -> bool:
	return _controller != null and _controller.is_forced(unit)


func _refresh_vip() -> void:
	var vip := _is_vip()
	_vip_seal.visible = vip
	_vip_pill.visible = vip
	# The name clips short of the pill, so a long name never runs under it.
	var room := StyleBoxEmpty.new()
	room.content_margin_right = _vip_pill.get_combined_minimum_size().x + VIP_PILL_GAP if vip else 0.0
	_name_label.add_theme_stylebox_override("normal", room)
	_seat_vip_pill.call_deferred()


# Just past the name's own text, or against the right edge when the name is long enough to clip.
func _seat_vip_pill() -> void:
	if not _vip_pill.visible:
		return
	_vip_pill.reset_size()
	var font := _name_label.get_theme_font("font")
	var text_w := font.get_string_size(_name_label.text, HORIZONTAL_ALIGNMENT_LEFT, -1,
			_name_label.get_theme_font_size("font_size")).x
	var x := minf(text_w + VIP_PILL_GAP, _name_label.size.x - _vip_pill.size.x)
	_vip_pill.position = Vector2(maxf(x, 0.0), (_name_label.size.y - _vip_pill.size.y) * 0.5)


func _build_vip_pill() -> PanelContainer:
	var pill := PanelContainer.new()
	pill.add_theme_stylebox_override("panel", QueueStyle.vip_pill_box())
	pill.tooltip_text = UiText.wrap(Glossary.short(Glossary.Term.VIP))
	pill.mouse_filter = Control.MOUSE_FILTER_STOP
	pill.draw.connect(func() -> void:
		VipStar.draw_band_outline(pill, Rect2(Vector2.ZERO, pill.size), 1, 4))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 3)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pill.add_child(row)
	var star := VipStar.make(QueueStyle.ink(QueueStyle.Role.VIP_INK),
			QueueStyle.ink(QueueStyle.Role.VIP_OUTLINE), VIP_PILL_STAR)
	star.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(star)
	var words := Label.new()
	words.text = VIP_TEXT
	words.add_theme_font_size_override("font_size", 10)
	words.add_theme_color_override("font_color", QueueStyle.ink(QueueStyle.Role.VIP_INK))
	words.add_theme_constant_override("outline_size", VIP_TEXT_OUTLINE)
	words.add_theme_color_override("font_outline_color", QueueStyle.ink(QueueStyle.Role.VIP_OUTLINE))
	row.add_child(words)
	return pill


func _deploy_block_reason() -> String:
	return _controller.deploy_block_reason()   # the phase's sentence, shared with the Play API (#46)


# --- small builders ------------------------------------------------------------------------------

# THE ONE SPELLING OF "this stat is at its resting colour" (#814). The preview below says it twice
# more, and it used to say it by REMOVING the override -- which was right only while the resting
# colour was the theme's, i.e. only while the card's ground was dark in both palettes.
func _rest_ink(label: Label) -> void:
	label.add_theme_color_override("font_color", QueueStyle.ink(QueueStyle.Role.BODY_TEXT))


# A bounded chip, sized to its own text between two constants (#989).
#
# THE MINIMUM IS THE WIDTH IN HERE, and that is what the old bare CHIP_MIN_W got wrong: both rows are
# HFlowContainers, a container lays a child out at its combined minimum, and a clip_text Label declares
# a minimum width of 1 -- so every chip drew at 30px whatever was in it and none of them ever spent the
# room the meta column has. "Iron Will" read as cut off beside an empty row, and the 30 was only ever
# right for the caller it was sized at, the two-letter limb codes. The deployed strip met the same
# mechanism at 46px in #944.
#
# The clip and the tooltip STAY -- the header law is that nothing may demand width from its content --
# and the CAP is what keeps the card's minimum a constant instead.
#
# The MEASURING is UiText.fit_width since #1024, where the same mechanism bit a card that could not
# reach this function. The two constants stay here: what this column can spare is this card's own
# fact, and a shared helper's constant is a fact about whichever caller it was measured at.
static func _chip(text: String, tint: Color, tip: String) -> Label:
	var chip := Label.new()
	chip.text = text
	chip.clip_text = true
	chip.add_theme_font_size_override("font_size", 10)
	UiText.fit_width(chip, CHIP_MIN_W, CHIP_MAX_W)
	chip.add_theme_color_override("font_color", tint)
	chip.tooltip_text = UiText.wrap(tip)
	chip.mouse_filter = Control.MOUSE_FILTER_STOP
	return chip


# The stash's own row shape, so an item reads the same wherever it is (dev, 2026-09-05). An empty
# slot is drawn rather than skipped: it is the drop target #741 will need, and six of them is what
# MAX_INVENTORY_SIZE means.
func _item_row(item: Item) -> Control:
	var row := GearRow.new()
	row.custom_minimum_size.y = 20
	row.wire(unit, judge_move, perform_move)
	row.may_lift = may_lift
	# The zone's holder is Object-typed since #732; on a card row it is always this unit, and the cast
	# is what keeps that promise readable at the one place it is made.
	row.clicked.connect(func(gear: Item, holder: Object) -> void:
		gear_clicked.emit(gear, holder as Unit))
	row.mouse_entered.connect(func() -> void: gear_hovered.emit(row.item, self))
	row.mouse_exited.connect(func() -> void: gear_unhovered.emit(self))
	if item == null:
		row.add_theme_stylebox_override("panel", QueueStyle.section_box())
		row.modulate = Color(1, 1, 1, 0.45)
		var empty := Label.new()
		empty.text = ""
		row.add_child(empty)
		return row

	# The row CARRIES the item whatever kind it is (#697): a vial is carried, never slotted, and a
	# row that dropped it would leave it unmovable in this screen. Only the block reason narrows --
	# equip_block_reason answers "" for anything with no equip gate to fail.
	var reason := equip_block_reason(item)
	row.carry(item)
	row.add_theme_stylebox_override("panel",
		QueueStyle.row_box(reason != "", item == selected_item))

	# The row's line, then under a rune what this board's air does to each carving it moves (#1319).
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 0)
	row.add_child(body)
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 4)
	body.add_child(line)
	for air_text: String in _air_lines(item):
		body.add_child(_air_label(air_text))

	var name_label := Label.new()
	# shown_name(), never the field (#945): a DERIVED generic (#835) carries no name of its own and
	# reads its family's through, so the field is empty for every unmodified weapon a unit starts with.
	name_label.text = item.shown_name()
	name_label.clip_text = true
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_label.add_theme_font_size_override("font_size", 10)
	name_label.add_theme_color_override("font_color", QueueStyle.ink(QueueStyle.Role.BODY_TEXT))
	line.add_child(name_label)

	# What it hits for in this unit's hands, at rest (#962); what it scales off is the tooltip's.
	var badge := _damage_badge(item)
	if badge != null:
		line.add_child(badge)

	var chip := ItemDetail.chip_for(item)
	if chip != null:
		chip.pressed.connect(func() -> void: detail_requested.emit(item, unit))
		line.add_child(chip)

	if reason != "":
		line.add_child(_warn_mark())

	# What the piece SAYS is ItemText's (#137); the refusal stays here, because only a card has a
	# wielder for a gate to be failed by.
	var tip := ItemText.hover(item, unit, _air())
	if reason != "":
		tip += "\n%s" % reason
	row.tooltip_text = UiText.wrap(tip)
	row.mouse_filter = Control.MOUSE_FILTER_STOP
	return row


# The board's air as CONDITIONS shows it (#1319): the authored reading moved by the drawn weather.
func _air() -> Dictionary:
	if _controller == null:
		return {}
	var reading: Dictionary = _controller.game.scenario_manager.air_reading()   # game is untyped
	return reading


# "Fireball +2 here" for each carving on a rune that this board's air moves; nothing for other gear.
func _air_lines(item: Item) -> Array[String]:
	var lines: Array[String] = []
	var rune := item as RuneData
	if rune == null:
		return lines
	var reading := _air()
	for carving: TransmutationData in rune.inscriptions:
		var text := carving.air_line(reading)
		if text != "":
			lines.append(text)
	return lines


# IGNORE, so a hover or a drag landing on it reaches the row; the row's own tooltip says why.
func _air_label(text: String) -> Label:
	var label := Label.new()
	label.text = "  %s" % text
	label.clip_text = true
	label.add_theme_font_size_override("font_size", 9)
	label.add_theme_color_override("font_color", QueueStyle.ink(QueueStyle.Role.HEADER_TEXT))
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label


# The piece in hand, ghosted into the slot a click here would fill (#962): its name, what it would hit
# for in this unit's hands, and the card's own refusal mark where this unit could not use it. The ROW
# stays empty -- it carries nothing, so a click on it is the empty slot's own put-down -- and it wears
# the carried row's popup, which is where what the piece scales off is read (dev, 2026-10-28).
func _ghost(row: GearRow) -> void:
	var reason := equip_block_reason(in_hand)
	_clear(row)
	row.modulate = Color(1, 1, 1, GHOST_ALPHA)
	row.add_theme_stylebox_override("panel", QueueStyle.row_box(reason != "", false))

	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 4)
	row.add_child(line)
	var name_label := Label.new()
	name_label.text = GHOST_PREFIX + in_hand.shown_name()
	name_label.clip_text = true
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_label.add_theme_font_size_override("font_size", 10)
	name_label.add_theme_color_override("font_color", QueueStyle.ink(QueueStyle.Role.HEADER_TEXT))
	line.add_child(name_label)
	var badge := _damage_badge(in_hand)
	if badge != null:
		line.add_child(badge)
	if reason != "":
		line.add_child(_warn_mark())

	var tip := ItemText.hover(in_hand, unit, _air())
	if reason != "":
		tip += "\n%s" % reason
	row.tooltip_text = UiText.wrap(tip)
	row.mouse_filter = Control.MOUSE_FILTER_STOP


# A weapon's main hit in THIS unit's hands, as a badge, or null for any other kind (#962). HELD, so a
# carried weapon nobody is swinging, and one still in the stash, read what swinging it would land
# (WeaponInstance.held_damage) -- the same number the row's popup prints.
func _damage_badge(item: Item) -> Label:
	var weapon := item as WeaponInstance
	if weapon == null:
		return null
	var main := weapon.default_attack(unit.state) as WeaponAttackData
	if main == null:
		return null
	var badge := Label.new()
	badge.text = main.hit_badge(weapon.held_damage(unit.state, main))
	badge.add_theme_font_size_override("font_size", 10)
	badge.add_theme_color_override("font_color", QueueStyle.ink(QueueStyle.Role.EMPHASIS_TEXT))
	return badge


# The card's refusal mark, on a carried row and on a ghost alike.
static func _warn_mark() -> Label:
	var warn := Label.new()
	warn.text = "!"
	warn.add_theme_font_size_override("font_size", 11)
	warn.add_theme_color_override("font_color", QueueStyle.ink(QueueStyle.Role.ROW_REFUSED_BORDER))
	return warn


# The stats the weapon in hand scales off, for this unit (#962); empty for anything else in hand.
func _lit_stats() -> Array[Stats.Stat]:
	var lit: Array[Stats.Stat] = []
	var weapon := in_hand as WeaponInstance
	if weapon == null:
		return lit
	var main := weapon.default_attack(unit.state) as WeaponAttackData
	if main == null or main.deals_no_damage:
		return lit
	var blend := weapon.scaling_of(unit.state, main)
	for stat: Stats.Stat in blend:
		if blend[stat] > 0:
			lit.append(stat)
	return lit


# THE one place the card asks "can this unit use this", and since #744 it is a pass-through: the gate
# itself owns the sentence, so every tooltip and warning above improved without an edit here. That is
# also where the dev's ruling landed -- an invalid readout needs a unit to be validated against, so
# it lives on the card and never in the stash.
#
# PUBLIC and Item-typed since #697, because the screen's hover preview was asking the same question
# with its own copy of the null rule. It takes an Item so the narrowing cast lives HERE and nowhere
# else: a carried thing with no equip slot (a vial) has no gate to fail, so it answers "".
func equip_block_reason(item: Item) -> String:
	var equippable := item as EquippableData
	if equippable == null:
		return ""
	return equippable.can_equip_reason(unit.state)


static func _clear(container: Node) -> void:
	for child in container.get_children():
		container.remove_child(child)
		child.free()


# --- preview-at-decision (#745) -------------------------------------------------------------------

# "STR 6 -> 4" written over the numbers the player is already reading, rather than in a second
# readout somewhere else: the value they compare against has to be the one in front of them.
#
# IT REBUILDS NOTHING. A hover that went through refresh() would free the very row the cursor is on,
# and mouse_exited never fires on a freed node -- so the preview would stick for ever, one frame
# after it appeared. Labels are rewritten in place and put back the same way (#741's law, arriving
# from the other direction).
func show_preview(candidate: Item, incoming: bool) -> void:
	if candidate == null:
		clear_preview()
		return
	_previewing = true
	for stat: Stats.Stat in _stat_values:
		var now := unit.get_effective_stat(stat)
		var then := unit.previewed_stat(stat, candidate)
		var label: Label = _stat_values[stat]
		if now == then:
			label.text = str(now)
			_rest_ink(label)
			continue
		label.text = "%d → %d" % [now, then]
		label.add_theme_color_override("font_color", QueueStyle.ink(
			QueueStyle.Role.READOUT_ALLY if then > now else QueueStyle.Role.READOUT_ENEMY))
	_derived_label.text = "MOV %d → %d  ·  WT %d → %d  ·  DEF %d → %d" % [
		unit.get_mov(), unit.previewed_mov(candidate, incoming),
		unit.get_weight(), unit.previewed_weight(candidate, incoming),
		unit.get_effective_def(), unit.previewed_def(candidate)]


# Back to the live numbers. Called on every mouse_exited, and cheap enough to call unconditionally --
# a clear with nothing to clear must be silent, because the exit and the enter of two adjacent rows
# arrive in an order no surface should have to reason about.
func clear_preview() -> void:
	if not _previewing:
		return
	_previewing = false
	for stat: Stats.Stat in _stat_values:
		var label: Label = _stat_values[stat]
		label.text = str(unit.get_effective_stat(stat))
		_rest_ink(label)
	_refresh_foot()
