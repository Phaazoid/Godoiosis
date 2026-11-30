# The rune detail card (#1019), on the real screen it opens from.
#
# WHAT A HEADLESS SUITE CANNOT SEE, said out loud: nothing here proves a hollow tick reads as an
# outline on the aura line, that a halo is visible beside its neighbours, or that the cost bars echo the
# line's own marks. Those are the dev's to play, and AuraLine's own suite says the same thing about the
# marks themselves.
#
# WHAT IS PINNED IS THE WIRE -- that picking another carving moves what is DRAWN. That is precisely
# the assertion #1017 found missing one card over, where every case asserted on `card._attack` and so
# proved a variable had changed while saying nothing about whether a pixel had. A second detail card
# built without it would be the same bug waiting on the same kind of near-identical pair.
extends GdUnitTestSuite

const H := preload("res://tests/support/squad_fixtures.gd")
const FIT := preload("res://tests/support/label_fit.gd")

const SCRATCH := "user://__rune_card_1019.tres"
const GRASS_SOURCE := 0
const GRASS_ATLAS := Vector2i(5, 0)
const ROW_WIDTH := 10
const ZONE_CELLS := 6

const FIRE := Elemental.Element.FIRE
const WATER := Elemental.Element.WATER
const EARTH := Elemental.Element.EARTH
const AIR := Elemental.Element.AIR

var _main: Node
var game: Node2D
var sm: ScenarioManager
var mc: MissionController
var _squads: SquadManager


func before_test() -> void:
	_main = (load("res://Scenes/Main.tscn") as PackedScene).instantiate()
	_main.name = "Main"
	get_tree().root.add_child(_main)
	await await_idle_frame()
	game = _main.get_node("GameContainer/GameView/Game")
	mc = game.mission_controller
	sm = game.scenario_manager
	mc._close_mission_select()
	sm.clear_board()
	game.game_state = game.GameState.IDLE
	_squads = H.make_manager(self)
	await await_idle_frame()


func after_test() -> void:
	await DialogFixtures.end_all_dialog(self)
	sm.clear_board()
	await await_idle_frame()
	get_tree().root.remove_child(_main)
	_main.free()
	if FileAccess.file_exists(SCRATCH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SCRATCH))
	# #473's orphan workaround: a frame for queue_free to land, or the runner reports a non-zero
	# verdict with zero failures.
	await await_idle_frame()


# --- fixtures ---------------------------------------------------------------------------------------

func _alchemist(aura: Dictionary[Elemental.Element, int], cell := Vector2i.ZERO) -> Unit:
	var u: Unit = H.spawn_solo(self, _squads, Team.Faction.PLAYER, cell, {}, false)
	u.unit_instance.aura = aura
	var affinity: Array[Elemental.Element] = []
	for element: Elemental.Element in aura:
		affinity.append(element)
	u.unit_instance.affinity = affinity
	return u


func _circle(recipe: String, name: String) -> TransmutationData:
	var carving := TransmutationData.new()
	carving.display_name = name
	carving.power = 4
	carving.recipe = recipe
	return carving


# BUILT, never drawn from shipped content: the pairs below differ in exactly one field, and picking
# two authored carvings would pass against a readout that still could not tell a shove from a splash.
# It is also the content razor -- what Resources/TransmutationData holds is the dev's to edit.
func _rune(carvings: Array[TransmutationData]) -> RuneData:
	var rune := RuneData.new()
	rune.size = RuneData.Size.LARGE
	for c: TransmutationData in carvings:
		assert_bool(rune.inscribe(c)).override_failure_message(
			"fixture carving failed to inscribe").is_true()
	return rune


func _blank_rune() -> RuneData:
	var none: Array[TransmutationData] = []
	return _rune(none)


func _open(rune: RuneData, wielder: Unit) -> RuneDetailCard:
	var card := RuneDetailCard.open(game, rune, wielder)
	await await_idle_frame()
	return card


static func _walk(root: Node) -> Array[Node]:
	var out: Array[Node] = []
	for child in root.get_children():
		out.append(child)
		out.append_array(_walk(child))
	return out


func _screen() -> PreMissionScreen:
	for child in game.card_layer.get_children():
		if child is PreMissionScreen:
			return child
	return null


func _enter_phase() -> bool:
	var names: Array[String] = RosterCatalog.saved_rosters()
	if names.is_empty():
		return false
	for x in range(ROW_WIDTH):
		game.grid.paint(Vector2i(x, 0), GRASS_SOURCE, GRASS_ATLAS)
	for x in range(ZONE_CELLS):
		game.zone_manager.paint_cell("landing", ZoneManager.Kind.DEPLOYMENT, Vector2i(x, 0))
	sm.current_roster = names[0]
	sm.current_deployment_cap = 2
	var objectives: Array[MissionRules.Objective] = [MissionRules.Objective.ROUT]
	mc.set_objectives(objectives)
	assert_int(ResourceSaver.save(sm.capture_scenario("rune_1019", true), SCRATCH)).is_equal(OK)
	mc.begin_mission(SCRATCH)
	await await_idle_frame()
	return mc.is_deploying()


# --- reading what is on screen ----------------------------------------------------------------------

# Every line the readout carries about the picked carving, joined -- the picture a player reads,
# rather than the variable behind it.
static func _readout_text(card: RuneDetailCard) -> String:
	var parts: Array[String] = [card._damage.text, card._range.text, card._aura.text]
	parts.append(_channel_text(card))
	return "\n".join(parts)


static func _channel_text(card: RuneDetailCard) -> String:
	var parts: Array[String] = []
	for child in card._channels.get_children():
		parts.append((child as Label).text)
	return "\n".join(parts)


static func _list_text(card: RuneDetailCard) -> String:
	var parts: Array[String] = []
	for node: Node in _walk(card._list):
		var label := node as Label
		if label != null:
			parts.append(label.text)
	return "\n".join(parts)


static func _list_tooltips(card: RuneDetailCard) -> String:
	var parts: Array[String] = []
	for child in card._list.get_children():
		parts.append((child as Control).tooltip_text)
	return "\n".join(parts)


# The bars beside one row's name. Reached STRUCTURALLY -- row > body > line > its last child --
# rather than by scanning the list for Panels: since #1022 the legend above is made of them and the
# row's own name label shares the line, so a scan would answer with whatever it met first.
static func _bars_of(row: Control) -> HBoxContainer:
	var body := row.get_child(0) as VBoxContainer
	var line := body.get_child(0) as HBoxContainer
	return line.get_child(line.get_child_count() - 1) as HBoxContainer


# How one row's marks split: the recipe's own bars, then the spare ones past the `+`. The Label IS
# the separator, which is what lets a case read the split without the card exposing anything for it.
static func _marks_of(row: Control) -> Dictionary[String, int]:
	var cost := 0
	var spare := 0
	var hollow := 0
	var past_plus := false
	for child: Node in _bars_of(row).get_children():
		if child is Label:
			past_plus = true
			continue
		var bar := child as Panel
		if bar == null:
			continue
		if past_plus:
			spare += 1
			continue
		cost += 1
		var box := bar.get_theme_stylebox("panel") as StyleBoxFlat
		if box != null and box.border_width_left > 0:
			hollow += 1
	return {"cost": cost, "spare": spare, "hollow": hollow}


static func _rows_of(card: RuneDetailCard) -> Array[Control]:
	var out: Array[Control] = []
	for child: Node in card._list.get_children():
		var row := child as PanelContainer
		if row != null:
			out.append(row)
	return out


static func _wanted(card: RuneDetailCard, element: Elemental.Element) -> int:
	for row: AuraRing.Row in AuraRing.rows(card._line.unit, card._line.carving):
		if row.element == element:
			return row.wanted
	return -1


# --- the wire ---------------------------------------------------------------------------------------

# THE ASSERTION #1017 WAS MISSING, made here before this card can grow the same hole. Two carvings on
# one rune, identical in every field the recipe-and-damage line reads and differing only in KNOCKBACK,
# must not render the same picture.
func test_picking_another_carving_moves_what_is_drawn() -> void:
	var shove := _circle("Push(F)", "Shove")
	shove.knockback = 2
	var carvings: Array[TransmutationData] = [_circle("Push(F)", "Tap"), shove]
	var rune := _rune(carvings)
	var card := await _open(rune, _alchemist({FIRE: 3}))

	var seen: Array[String] = []
	for i in range(rune.inscriptions.size()):
		card._on_carving_picked(i)
		seen.append(_readout_text(card))

	assert_str(seen[0]).override_failure_message(
		"two carvings differing only in knockback rendered identically -- #1017, one card over"
		).is_not_equal(seen[1])


# The shared enumeration has to be WIRED here, not merely available: AttackChannelText exists so this
# card and the weapon one cannot drift, and a card that never called it would look exactly like one
# that had, until the first pair of near-identical carvings. The two carvings that differ are SHAPED,
# because a one-cell carving says nothing about allies either way (#1083).
func test_a_carvings_own_channels_reach_the_readout() -> void:
	var splash := _shaped(_circle("Push(F)", "Splash"))
	splash.hits_allies = true
	var carvings: Array[TransmutationData] = [_shaped(_circle("Push(F)", "Plain")), splash]
	var card := await _open(_rune(carvings), _alchemist({FIRE: 3}))

	card._on_carving_picked(0)
	assert_str(_channel_text(card)).not_contains("Splashes allies")
	card._on_carving_picked(1)
	assert_str(_channel_text(card)).contains("Splashes allies")


# The ally line speaks BOTH ways on an area carving and NEITHER way on a one-cell one (#1083, dev
# rulings 2026-09-27 and 2026-09-28). The single-target carving authors hits_allies on purpose: that
# is the state that used to print "Splashes allies" for an attack that can only hit an ally you aim at.
func test_the_ally_line_speaks_for_an_area_carving_and_not_for_a_single_target_one() -> void:
	var zap := _circle("Push(F)", "Zap")
	zap.hits_allies = true
	var carvings: Array[TransmutationData] = [_shaped(_circle("Push(F)", "Sweep")), zap]
	var card := await _open(_rune(carvings), _alchemist({FIRE: 3}))

	card._on_carving_picked(0)
	assert_str(_channel_text(card)).contains("Spares allies")
	card._on_carving_picked(1)
	var single := _channel_text(card)
	assert_str(single).override_failure_message(
		"a single-target carving still speaks about allies:\n%s" % single).not_contains("allies")


# A three-cell row around the aimed cell -- enough footprint for an ally to stand in.
func _shaped(carving: TransmutationData) -> TransmutationData:
	var stamp: Array[Vector2i] = [Vector2i(-1, 0), Vector2i.ZERO, Vector2i(1, 0)]
	var shape := AttackShape.new()
	shape.stamp = stamp
	carving.attack_shape = shape
	return carving


# A payload reaches the card too (#1058, ruling 53), one line per level of the chain -- the deeper
# line is the one a readout that only looked at `payload` would drop.
func test_a_carvings_payload_chain_reaches_the_readout() -> void:
	var blast := _circle("Push(F)", "Blast")
	blast.payload = _circle("Push(F)", "Spring")
	var lob := _circle("Push(F)", "Lob")
	lob.payload = blast
	var carvings: Array[TransmutationData] = [_circle("Push(F)", "Plain"), lob]
	var card := await _open(_rune(carvings), _alchemist({FIRE: 3}))

	card._on_carving_picked(0)
	assert_str(_channel_text(card)).not_contains("where it hits")
	card._on_carving_picked(1)
	var text := _channel_text(card)
	assert_str(text).contains("Drops Blast where it hits")
	assert_str(text).override_failure_message(
		"the chain's second level never reached the card:\n%s" % text).contains("Blast drops Spring where it hits")


# The aura line is the element half of that same wire. Asserted through rows() rather than through
# pixels, which is the model's own division: AuraRing.rows() is the model and AuraLine only draws it.
func test_the_aura_line_follows_the_picked_carving() -> void:
	var carvings: Array[TransmutationData] = [_circle("Push(F)", "Tap"), _circle("Break(F, E)", "Split")]
	var rune := _rune(carvings)
	var card := await _open(rune, _alchemist({FIRE: 3}))

	card._on_carving_picked(1)
	assert_object(card._line.carving).is_same(rune.inscriptions[1])
	assert_int(_wanted(card, EARTH)).is_equal(1)

	card._on_carving_picked(0)
	assert_object(card._line.carving).is_same(rune.inscriptions[0])
	assert_int(_wanted(card, EARTH)).override_failure_message(
		"the line kept the previous carving's demand").is_equal(0)


# THE LINE ABOVE, THE PLATE IN THE RING'S ROOM (#1319; dev, 2026-11-09: "change that to a line, perhaps
# above it, let that whole space be filled out by the range display"). The card wears no ring at all,
# and the plate's cells are read off what it actually laid out rather than off the constant.
func test_the_line_sits_above_a_plate_that_fills_the_rings_room() -> void:
	var carvings: Array[TransmutationData] = [_circle("Push(F)", "Ember")]
	var card := await _open(_rune(carvings), _alchemist({FIRE: 3}))
	await await_idle_frame()

	for node: Node in _walk(card):
		assert_bool(node is AuraRing).override_failure_message(
			"the card still wears an aura ring beside the plate").is_false()

	assert_float(card._line.get_global_rect().end.y).override_failure_message(
		"the aura line is not above the plate").is_less_equal(card._plate.get_global_rect().position.y)

	var grid := card._plate.grid()
	var span := grid.columns
	var cell := (grid.get_child(0) as Control).size.x
	assert_float(cell).override_failure_message("the plate's cells were never laid out").is_greater(0.0)
	var room := float(int((RuneDetailCard.PLATE_PX - (span - 1) * ShapePlate.SEP) / float(span)))
	var beside := float(int((ShapePlate.BOX_PX - (span - 1) * ShapePlate.SEP) / float(span)))
	assert_float(cell).override_failure_message(
		"a %d-span plate drew %.0fpx cells; the ring's room gives %.0f" % [span, cell, room]).is_equal(room)
	assert_float(cell).override_failure_message(
		"the plate drew no bigger than it did beside the ring").is_greater(beside)


# --- the verdict ------------------------------------------------------------------------------------

# The card prints the ladder's OWN WORDS, never a second wording of the same refusal -- which is the
# whole reason aura_text asks the ladder before it builds anything.
func test_a_carving_the_carrier_cannot_channel_says_the_ladders_own_words() -> void:
	var alch := _alchemist({FIRE: 3})
	var carvings: Array[TransmutationData] = [_circle("Push(W2)", "Douse")]
	var rune := _rune(carvings)
	var card := await _open(rune, alch)

	assert_str(card._aura.text).is_equal(
		rune.inscriptions[0].channel_block_reason(alch.state, rune.temper))
	assert_str(card._aura.text).contains("Water")
	# ...and the row in the list below carries that same refusal rather than inventing one.
	assert_str(_list_tooltips(card)).contains("Water")


# The pool is real damage and the card says how much (#1319 D7): the carrier's whole Fire, counted
# once, which is what base_damage adds over the carving's power.
func test_a_channelable_carving_names_the_damage_its_aura_adds() -> void:
	var carvings: Array[TransmutationData] = [_circle("Push(F)", "Ember")]
	var alch := _alchemist({FIRE: 3})
	var card := await _open(_rune(carvings), alch)
	var adds := carvings[0].base_damage(alch.state) - carvings[0].power

	assert_str(card._aura.text).contains("Channels on")
	assert_str(card._aura.text).contains("Your Fire 3 adds %d damage" % adds)


# --- #1319: the effect first, what it needs, and the recipe last ------------------------------------

# The readout leads with what the carving DOES, never its formula, and says what it needs beyond the
# air -- the boardless readout, which wraps rather than clipping now that it carries three lines.
func test_the_readout_leads_with_the_effect_and_says_what_it_needs() -> void:
	var carvings: Array[TransmutationData] = [_circle("Push(F)", "Ember")]
	var alch := _alchemist({FIRE: 3})
	var card := await _open(_rune(carvings), alch)

	assert_str(card._damage.text).is_equal(carvings[0].boardless_text(alch.state))
	assert_str(card._damage.text.get_slice("\n", 0)).is_equal(carvings[0].effect_text(alch.state))
	assert_str(card._damage.text).contains(CellSubstances.needs_text(carvings[0]))
	assert_str(card._damage.text).not_contains(carvings[0].recipe)
	assert_bool(card._damage.clip_text).override_failure_message(
		"the readout clips its own lines").is_false()


# The recipe is the card's last line, dim, with its element letters in their own colours (dev: "whenever
# we present EAFWQ, I think we should color code the letters").
func test_the_recipe_line_colours_its_element_letters() -> void:
	var carvings: Array[TransmutationData] = [_circle("Break(F, A) + Push(F2)", "Ember")]
	var card := await _open(_rune(carvings), _alchemist({FIRE: 3}))

	assert_bool(card._recipe.visible).is_true()
	assert_str(card._recipe.get_parsed_text()).is_equal("Recipe: Break(F, A) + Push(F2)")
	var fire := ElementPalette.color_for_element(FIRE).to_html(false)
	var air := ElementPalette.color_for_element(AIR).to_html(false)
	assert_str(card._recipe.text).contains("[color=#%s]F[/color]" % fire)
	assert_str(card._recipe.text).contains("[color=#%s]A[/color]" % air)
	# A verb's name is no formula, so none of its letters are coloured.
	assert_str(card._recipe.text).contains("Break(")


# "Cost" is rune capacity alone (#1319 D6): the legend says what the marks ask of the aura instead.
func test_the_legend_says_asked_for_not_paid_for() -> void:
	var carvings: Array[TransmutationData] = [_circle("Push(F)", "Ember")]
	var card := await _open(_rune(carvings), _alchemist({FIRE: 3}))
	var words: Array[String] = []
	for node: Node in _walk(card):
		var label := node as Label
		if label != null:
			words.append(label.text)

	assert_array(words).contains(["asked for, not held", "what it asks"])
	assert_array(words).not_contains(["asked for, unpaid", "the cost"])


# --- the two states with nobody in the middle -------------------------------------------------------

# A rune in the stash is held by NOBODY, so the line shows demand with nothing paid and the card gives
# no verdict at all: channeling is a property of the pairing, not of either half.
func test_a_rune_nobody_holds_shows_the_demand_and_gives_no_verdict() -> void:
	var carvings: Array[TransmutationData] = [_circle("Push(F2)", "Ember")]
	var card := await _open(_rune(carvings), null)

	assert_int(_wanted(card, FIRE)).is_equal(2)
	for row: AuraRing.Row in AuraRing.rows(card._line.unit, card._line.carving):
		assert_int(row.depth).override_failure_message(
			"a rune nobody holds reported aura for somebody").is_equal(0)

	assert_bool(card._aura.visible).is_false()
	# No number for nobody: what it needs is the carving's own fact, so that line stays (#1319).
	assert_str(card._damage.text).is_equal(carvings[0].boardless_text(null))
	assert_str(card._damage.text).not_contains("Damage")
	assert_str(card._headline.text).contains("in the stash")


# A formed carving (#695): what it becomes is the carving's own fact, so the stash still says it,
# without the number, which is a wielder's.
func _formed(name: String, form_name: String) -> TransmutationData:
	var carving := _circle("Push(F2)", name)
	carving.empowered = EmpoweredForm.new()
	carving.empowered.display_name = form_name
	carving.empowered.requires.assign([FIRE])
	return carving


func test_a_rune_nobody_holds_still_names_what_its_carving_becomes() -> void:
	var carving := _formed("Ember", "Blaze")
	var carvings: Array[TransmutationData] = [carving]
	var card := await _open(_rune(carvings), null)

	assert_str(card._damage.text).contains(carving.form_text(null))
	assert_str(card._damage.text).contains("becomes Blaze")
	assert_bool(card._damage.visible).is_true()


# Effect, then what it needs, then what it becomes (#1319): the form is the readout's last line.
func test_a_held_rune_names_its_form_under_its_damage() -> void:
	var carving := _formed("Ember", "Blaze")
	var carvings: Array[TransmutationData] = [carving]
	var wielder := _alchemist({FIRE: 3})
	var card := await _open(_rune(carvings), wielder)

	var lines := card._damage.text.split("\n")
	assert_int(lines.size()).is_equal(3)
	assert_str(lines[1]).is_equal(CellSubstances.needs_text(carving))
	assert_str(lines[2]).is_equal(carving.form_text(wielder.state))


# --- the carving / form switch (#1319 slice 7) -------------------------------------------------------

# A formed carving whose form strikes a three-cell row where the carving strikes one cell.
func _wide_form(name: String, form_name: String) -> TransmutationData:
	var carving := _formed(name, form_name)
	var stamp: Array[Vector2i] = [Vector2i(-1, 0), Vector2i.ZERO, Vector2i(1, 0)]
	var shape := AttackShape.new()
	shape.stamp = stamp
	carving.empowered.attack_shape = shape
	return carving


# The cells a plate paints as COVERED, read off what it drew.
static func _covered(plate: ShapePlate) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for node: Node in plate.grid().get_children():
		var cell := node as Control
		var box := cell.get_theme_stylebox("panel") as StyleBoxFlat
		if box != null and box.bg_color == OverlayManager.aim_fill_color():
			var at: Vector2i = cell.get_meta(PathLines.CELL_META)
			out.append(at)
	return out


# The switch is there for a carving with a form and gone for one without, through the picker.
func test_only_a_carving_with_a_form_gets_the_switch() -> void:
	var carvings: Array[TransmutationData] = [_formed("Ember", "Blaze"), _circle("Push(F)", "Tap")]
	var card := await _open(_rune(carvings), _alchemist({FIRE: 3}))

	card._on_carving_picked(0)
	assert_bool(card._switch.visible).override_failure_message(
		"a carving with a form drew no switch").is_true()
	assert_str(card._base_button.text).is_equal("Ember")
	assert_str(card._form_button.text).is_equal("Blaze")
	assert_bool(card._base_button.button_pressed).override_failure_message(
		"the card opened on something other than the carving").is_true()

	card._on_carving_picked(1)
	assert_bool(card._switch.visible).override_failure_message(
		"a carving with no form drew a switch").is_false()


# Pressing the form's button paints the FORM on the one plate, and pressing back paints the carving.
func test_the_switch_swaps_the_plate_between_the_carving_and_its_form() -> void:
	var carving := _wide_form("Ember", "Blaze")
	var carvings: Array[TransmutationData] = [carving]
	var card := await _open(_rune(carvings), _alchemist({FIRE: 3}))
	var base_cells := _covered(card._plate)

	card._form_button.pressed.emit()
	var reference: ShapePlate = auto_free(ShapePlate.new(RuneDetailCard.PLATE_PX))
	reference.show_attack(carving.empowered_carving())
	var form_cells := _covered(card._plate)
	assert_int(form_cells.size()).override_failure_message("the form's view covers nothing").is_greater(0)
	assert_array(form_cells).is_equal(_covered(reference))
	assert_bool(form_cells == base_cells).override_failure_message(
		"the form's view drew the carving's own shape again").is_false()
	assert_bool(card._form_button.button_pressed).is_true()
	assert_int(card._plate.box_px).override_failure_message(
		"the form's view shrank the plate").is_equal(RuneDetailCard.PLATE_PX)

	card._base_button.pressed.emit()
	assert_array(_covered(card._plate)).override_failure_message(
		"the carving's shape never came back").is_equal(base_cells)
	assert_bool(card._base_button.button_pressed).is_true()


# The words swap with the picture: the form's own effect, and when it fires in place of "becomes".
# A form that changes no shape swaps them all the same.
func test_the_switch_swaps_the_effect_lines_for_a_form_with_no_shape() -> void:
	var carving := _formed("Ember", "Blaze")
	carving.empowered.power_bonus = 3
	var carvings: Array[TransmutationData] = [carving]
	var wielder := _alchemist({FIRE: 3})
	var card := await _open(_rune(carvings), wielder)
	var base_text := card._damage.text

	card._form_button.pressed.emit()
	var form := carving.empowered_carving()
	assert_str(card._damage.text).contains(form.effect_text(wielder.state))
	assert_str(card._damage.text).contains("Fires beside a source of %s." % carving.form_requires_text())
	assert_str(card._damage.text).not_contains("becomes")
	assert_bool(form.effect_text(wielder.state) == carving.effect_text(wielder.state)) \
		.override_failure_message("the fixture's form hits no harder, so the swap proves nothing").is_false()

	card._base_button.pressed.emit()
	assert_str(card._damage.text).is_equal(base_text)


# Picking another carving while looking at a form returns to the carving's view, and stays there
# when the first carving is picked again.
func test_picking_another_carving_leaves_the_forms_view() -> void:
	var first := _wide_form("Ember", "Blaze")
	var second := _wide_form("Cinder", "Pyre")
	var carvings: Array[TransmutationData] = [first, second]
	var card := await _open(_rune(carvings), _alchemist({FIRE: 3}))
	var first_cells := _covered(card._plate)

	card._form_button.pressed.emit()
	card._on_carving_picked(1)
	assert_bool(card._base_button.button_pressed).override_failure_message(
		"the next carving opened on its form").is_true()
	assert_str(card._damage.text).override_failure_message(
		"the next carving's words are its form's").contains("becomes Pyre")

	card._on_carving_picked(0)
	assert_array(_covered(card._plate)).override_failure_message(
		"the first carving came back on its form").is_equal(first_cells)


# A blank rune OPENS rather than being a card with nothing on it: what it has room for, and that its
# temper is still unspent, are the two facts a player opens it to learn.
func test_a_blank_rune_opens_and_says_it_is_blank() -> void:
	var card := await _open(_blank_rune(), _alchemist({FIRE: 3}))

	assert_object(card._carving).is_null()
	assert_str(card._hint.text).contains("0 of 6")
	assert_str(card._hint.text).contains("not tempered")
	assert_str(_list_text(card)).contains("Nothing is carved")
	assert_bool(card._line.visible).is_true()


# --- the list ---------------------------------------------------------------------------------------

# The recipe's DEMAND as MARKS, one per atom it asks for, so weight is visible rather than written.
# PHASE 2 SPLIT WHAT THESE USED TO SHARE: a rune's capacity is now paid in VERBS (cost(), #60's
# derived-never-authored rule unchanged), while the bars draw the AURA the recipe asks -- so the bars
# count the demand and the capacity line under them counts the verbs, and the two differ on purpose.
func test_a_carvings_cost_bars_are_one_per_demanded_atom() -> void:
	var carvings: Array[TransmutationData] = [_circle("Break(F, E) + Push(F2)", "Cinder")]   # Fire 2, Earth 1
	var rune := _rune(carvings)
	var card := await _open(rune, _alchemist({FIRE: 3, EARTH: 1}))

	var carving := rune.inscriptions[0]
	var asked := 0
	for element: Elemental.Element in carving.distinct_elements():
		asked += carving.demand_of(element)
	var marks := _marks_of(_rows_of(card)[0])
	assert_int(marks["cost"]).is_equal(asked)
	assert_int(marks["cost"]).is_equal(3)
	# ...and the capacity line counts what the rune pays: two verbs.
	assert_int(carving.cost()).is_equal(2)
	assert_str(card._hint.text).contains("%d of 6" % carving.cost())


# THE BARS CARRY THE RING'S OWN STATES (#1022). Shipped flat at #1019 -- one rectangle per mark in
# the element's colour and nothing else -- which is why they said so little: the shape was right and
# the vocabulary was missing. A carrier who covers half a recipe must see which half.
func test_a_cost_bar_says_whether_that_atom_is_paid() -> void:
	# Fire 1 against a Fire 2 recipe: one paid, one asked-for-and-unpaid.
	var carvings: Array[TransmutationData] = [_circle("Push(F2)", "Ember")]
	var card := await _open(_rune(carvings), _alchemist({FIRE: 1}))

	var marks := _marks_of(_rows_of(card)[0])
	assert_int(marks["cost"]).is_equal(2)
	assert_int(marks["hollow"]).override_failure_message(
		"the unpaid atom drew the same bar as the paid one").is_equal(1)


# The SPARE, past a `+` -- the halo's own number said again in the list, so the line and the row
# cannot disagree about how much aura is going spare.
func test_spare_aura_gets_its_own_marks_after_the_recipe() -> void:
	# Fire 3 against a Fire 1 recipe: one paid, two spare.
	var carvings: Array[TransmutationData] = [_circle("Push(F)", "Ember")]
	var card := await _open(_rune(carvings), _alchemist({FIRE: 3}))

	var marks := _marks_of(_rows_of(card)[0])
	assert_int(marks["cost"]).is_equal(1)
	assert_int(marks["hollow"]).is_equal(0)
	assert_int(marks["spare"]).is_equal(2)

	# ...and a carrier who covers the recipe exactly has none, rather than a zero drawn as nothing.
	var same: Array[TransmutationData] = [_circle("Push(F)", "Ember")]
	var exact := await _open(_rune(same), _alchemist({FIRE: 1}, Vector2i(1, 0)))
	assert_int(_marks_of(_rows_of(exact)[0])["spare"]).is_equal(0)


# A spare mark is DAMAGE, so it is counted only in what the carving DELIVERS -- the halo's own rule.
# This recipe spends Earth to free its fire and delivers a fire atom: the carrier's two spare Earth buy
# nothing and draw nothing, and only the one spare Fire is marked.
func test_spare_marks_count_only_the_elements_the_carving_delivers() -> void:
	var carvings: Array[TransmutationData] = [_circle("Break(F, E) + Push(F2)", "Cinder")]   # Fire 2, Earth 1
	var card := await _open(_rune(carvings), _alchemist({FIRE: 3, EARTH: 3}))

	var marks := _marks_of(_rows_of(card)[0])
	assert_int(marks["hollow"]).is_equal(0)
	assert_int(marks["spare"]).override_failure_message(
		"spare aura in an element the recipe only spends was drawn as surplus").is_equal(1)


# A ROW SAYS HOW COMFORTABLY IT CHANNELS, in three states (dev: "red for pressure spray since the
# unit cannot cast, yellow for zap cannon since it can only be cast with the extra slot, none for
# fireball since it can be comfortably cast"). Asserted through the LADDER's own answer rather than
# through a colour -- the tint is chrome, and which of the three a carving is in is the rule.
func test_a_row_says_how_comfortably_it_channels() -> void:
	var alch := _alchemist({FIRE: 2})
	var comfortable := _circle("Push(F)", "Fireball")
	var leaning := _circle("Break(F, A) + Push(F)", "Zap Cannon")   # Air 0: one wildcard covers it
	var refused := _circle("Push(W2)", "Pressure Spray")              # no Water anywhere: no anchor

	assert_that(comfortable.channel_state(alch.state, FIRE)).override_failure_message(
		"a recipe paid outright read as anything but clear"
		).is_equal(TransmutationData.Channel.CLEAR)
	assert_that(leaning.channel_state(alch.state, FIRE)).override_failure_message(
		"a carving leaning on a wildcard read the same as one paid outright"
		).is_equal(TransmutationData.Channel.WILDCARD)
	assert_that(refused.channel_state(alch.state, FIRE)).is_equal(TransmutationData.Channel.REFUSED)

	# ...and the three do not collapse onto two boxes on the way to the row.
	var boxes := {}
	for state: TransmutationData.Channel in [TransmutationData.Channel.CLEAR,
			TransmutationData.Channel.WILDCARD, TransmutationData.Channel.REFUSED]:
		boxes[QueueStyle.channel_box(RuneDetailCard._box_state(state), false)] = true
	assert_int(boxes.size()).override_failure_message(
		"two of the three channel states share one box").is_equal(3)


# WHAT IT DOES, under the name -- and NOT what it costs, because the bars above are that (dev:
# "perhaps get rid of the cost X though, since we're already visualizing that with the bars").
func test_a_row_prints_what_it_does_and_never_what_it_costs() -> void:
	# A carrier one Air short, so the WILDCARD half of mechanical_text is genuinely present to be
	# left out -- a fixture with no deficit cannot tell the two readouts apart, which is how the
	# first version of this case passed against a mutant printing the whole sentence.
	var carvings: Array[TransmutationData] = [_circle("Break(F, A) + Push(F)", "Zap")]   # Fire 1, Air 1
	var rune := _rune(carvings)
	var alch := _alchemist({FIRE: 2})
	var card := await _open(rune, alch)

	assert_int(rune.inscriptions[0].total_deficit(alch.state)).override_failure_message(
		"the fixture has no shortfall, so the wildcard half is absent either way").is_greater(0)

	var text := _list_text(card)
	assert_str(text).override_failure_message(
		"the row never said what the carving does").contains("Damage")
	# THE RECIPE is the bars' job and THE SHORTFALL is the row tint's, so neither may be printed
	# again underneath -- that is the same fact twice on one row (dev).
	assert_str(text).override_failure_message(
		"the row printed the recipe the bars beside it already draw"
		).not_contains(rune.inscriptions[0].demand_text())
	assert_str(text).override_failure_message(
		"the row printed the wildcard count its own tint already says").not_contains("Wildcards")


# --- the door ---------------------------------------------------------------------------------------

# ONE chip builder for every kind, so a rune reaches an affordance through the SAME call the gear rows
# make -- a second builder beside it is what would leave one surface with rune chips and the other
# without, which is how #732's chip reached only half the surfaces it was meant to.
func test_a_rune_gets_its_chip_from_the_same_fork_a_weapon_does() -> void:
	var carvings: Array[TransmutationData] = [_circle("Push(F)", "Ember")]
	var chip: Button = auto_free(ItemDetail.chip_for(_rune(carvings)))
	assert_object(chip).is_not_null()
	assert_str(chip.text).is_equal("1/6")

	# A BLANK rune gets one too (dev), which is where this parts from the weapon chip -- that one
	# answers null for a weapon with no spaces. "0/6" is how a player learns a rune is blank without
	# equipping it and reading the refusal off the gate.
	var blank: Button = auto_free(ItemDetail.chip_for(_blank_rune()))
	assert_object(blank).is_not_null()
	assert_str(blank.text).is_equal("0/6")

	# ...and a kind with no card still gets none, which is what keeps an armour row clean.
	assert_object(ItemDetail.chip_for(ArmorData.new())).is_null()


# THE SCREEN'S OWN DOOR, not RuneDetailCard.open: one signal carries every kind now, so the half worth
# pinning is that the dispatch behind it sends a rune to the rune card. Both cards are reachable from
# the same handler, and a fork that fell through would open the wrong one in silence.
func test_the_screens_own_door_opens_the_rune_card_and_not_the_weapons() -> void:
	if not await _enter_phase():
		return
	var carvings: Array[TransmutationData] = [_circle("Push(F)", "Ember")]
	_screen()._on_detail_requested(_rune(carvings), null)
	await await_idle_frame()

	var opened: RuneDetailCard = null
	for child in game.card_layer.get_children():
		if child is RuneDetailCard:
			opened = child
		assert_bool(child is ModFittingCard).override_failure_message(
			"a rune reached the weapon fitting card").is_false()
	assert_object(opened).override_failure_message("the screen opened no card").is_not_null()


# --- the two the dev reported by eye -----------------------------------------------------------------

# THE BARS SIT BESIDE THE NAME, not at the far edge (dev: "the bars in the titles are right aligned").
# Asserted against the row's own geometry rather than against a size flag: the flag is how it was
# broken, the POSITION is what was wrong with it, and a case pinned to the flag would go green the
# next time the same mistake arrives wearing a spacer instead.
#
# THE NAME'S OWN WIDTH IS THE HALF THIS CASE WAS MISSING, and leaving it out is how #1024 shipped.
# The two requirements are in TENSION -- the bars sit next to the name, and the name is there -- so a
# case measuring the GAP from the name's right edge is satisfied, MORE cheaply, by deleting the name:
# at one pixel wide the gap is the separator's own 8px and every assertion below passes. Pinning one
# of a tensioned pair is pinning neither.
func test_the_cost_bars_sit_beside_the_name_rather_than_at_the_far_edge() -> void:
	var carvings: Array[TransmutationData] = [_circle("Push(F)", "Ember")]
	var card := await _open(_rune(carvings), _alchemist({FIRE: 2}))
	await await_idle_frame()

	var row := _rows_of(card)[0]
	var line := (row.get_child(0) as VBoxContainer).get_child(0) as HBoxContainer
	var name_label := line.get_child(0) as Label
	var bars := _bars_of(row)

	assert_bool(FIT.draws_in_full(name_label)).override_failure_message(
		("\"%s\" is drawn in %.0fpx and needs %.0f -- a clip_text Label asks for ONE pixel and a "
		+ "container gives a child exactly what it asks for")
		% [name_label.text, name_label.size.x, FIT.ink_width(name_label)]).is_true()

	var slack := line.size.x - (bars.position.x + bars.size.x)
	var gap := bars.position.x - (name_label.position.x + name_label.size.x)
	assert_float(gap).override_failure_message(
		"the bars are %.0fpx from the name -- they are not beside it" % gap).is_less(20.0)
	assert_float(slack).override_failure_message(
		"the row's empty space is before the bars rather than after them, so they read as a second "
		+ "column instead of what the name costs").is_greater(gap)


# --- the rule at the fourth surface (#1024) ------------------------------------------------------

# THE SWEEP test_pre_mission_screen has run over its own three surfaces since #944, asked of this
# card. That it was never asked here is the whole reason #1024 shipped.
#
# TWO ASSERTIONS, because the rule has two halves and only one of them is fixture-free. The
# STRUCTURAL half is the bug itself -- a clipped label in a row-laying container that asks for
# nothing gets the one pixel the flag declares, whatever is written in it -- and it cannot be
# satisfied by picking short fixture names. The CONTENT half is what makes an answer of "1" not
# count as having asked, and it is true here only because these names are short: a name past the cap
# is clipped ON PURPOSE, which is the case below.
func test_every_clipped_label_on_the_card_draws_what_is_written_in_it() -> void:
	# Both recipes anchor on FIRE because the first carving IS the rune's temper. The second leans on
	# a wildcard, so the sweep runs over a caution row and a clear one rather than two alike.
	var carvings: Array[TransmutationData] = [
		_circle("Push(F)", "Ember"), _circle("Break(F, A) + Push(F)", "Pressure Spray")]
	var card := await _open(_rune(carvings), _alchemist({FIRE: 2}))
	await await_idle_frame()

	var unasked: Array[String] = []
	for label: Label in FIT.unasked_labels(card):
		unasked.append("\"%s\"" % label.text)
	assert_array(unasked).override_failure_message(
		("a clipped label sits in a row-laying container with neither SIZE_EXPAND nor a width of "
		+ "its own, so it is drawn one pixel wide: %s") % ", ".join(unasked)).is_empty()

	var cut: Array[String] = []
	var measured := 0
	for label: Label in FIT.clipped_labels(card):
		if label.text == "" or label.get_theme_font("font") == null:
			continue
		measured += 1
		if not FIT.draws_in_full(label):
			cut.append("\"%s\" in %.0fpx of %.0f" % [label.text, label.size.x,
				FIT.ink_width(label)])
	assert_array(cut).override_failure_message(
		("a label on the card is drawn in a box narrower than its own text: %s. A clip_text Label "
		+ "declares a minimum width of ONE, so it has to ASK for its text.") % ", ".join(cut)) \
		.is_empty()
	# Anti-vacuity, and it is not decoration: draws_in_full answers TRUE for a label it cannot
	# measure, so a run that found nothing to measure would pass saying nothing.
	assert_int(measured).override_failure_message(
		"no clipped label on the card carried measurable text, so nothing here was asked").is_greater(0)


# ...AND THE CARD STILL DOES NOT GROW TO FIT ITS CONTENT. The cap is the other half of the fix: the
# clip is what keeps the card's minimum a constant, and a name that asks for its own text without a
# ceiling hands that constant back to whatever the dev types into display_name.
#
# THREE ASSERTIONS AND THE MIDDLE ONE IS THE GUARD, which a mutant is what found: with the ceiling
# taken off, a 47-character name asks for ~260px and the card still fits inside CARD_W, so the case
# passed against the very mutation it exists for. The name is long enough that an UNCAPPED ask would
# be wider than the whole card, and that is stated against CARD_W rather than as a character count,
# so it cannot go stale when the font moves.
#
# The FIRST assertion is what makes it fire on the broken build too -- a long name and a short one
# both asked for one pixel there. Nothing here pins the ceiling's VALUE, which is a feel call.
func test_a_long_carving_name_widens_its_row_without_widening_the_card() -> void:
	var long_name := "Cataclysmic Inundation of the Drowned Cantonment ".repeat(5)
	var carvings: Array[TransmutationData] = [_circle("Push(F)", "Ember"), _circle("Push(F)", long_name)]
	var card := await _open(_rune(carvings), _alchemist({FIRE: 2}))
	await await_idle_frame()

	var rows := _rows_of(card)
	var short_label := _name_label_of(rows[0])
	var long_label := _name_label_of(rows[1])
	var short_ask := short_label.custom_minimum_size.x
	var long_ask := long_label.custom_minimum_size.x
	assert_float(long_ask).override_failure_message(
		("a %d-character name asks for %.0fpx and a 5-character one asks for %.0f -- the label is "
		+ "not asking for its own text at all") % [long_name.length(), long_ask, short_ask]) \
		.is_greater(short_ask)

	assert_float(FIT.ink_width(long_label)).override_failure_message(
		("the fixture name's own text is %.0fpx, which fits inside the card unaided -- nothing here "
		+ "is asking the ceiling anything") % FIT.ink_width(long_label)).is_greater(
		float(RuneDetailCard.CARD_W))

	# Asked of the LIST, never of the card: a ModalCard is a plain Control and aggregates nothing, so
	# get_combined_minimum_size() on it is (0, 0) however wide the row inside has grown. The list is
	# a container and its scroller has horizontal scrolling off, so its minimum is what the card is
	# asked for -- and CARD_W is the bound because the list is INSIDE the card's own margins.
	assert_float(card._list.get_combined_minimum_size().x).override_failure_message(
		"one long carving name grew the list past the whole card's CARD_W").is_less_equal(
		float(RuneDetailCard.CARD_W))


static func _name_label_of(row: Control) -> Label:
	var body := row.get_child(0) as VBoxContainer
	var line := body.get_child(0) as HBoxContainer
	return line.get_child(0) as Label


# THE CHIP PAINTS ITS OWN GROUND (#1022, dev: the buttons "don't really visually read as buttons").
# A bare Button takes the engine's chrome and vanishes on this panel -- the diagnosis EXECUTE_BG
# already carries -- so what is pinned is that it HAS a box and that the box MOVES when the pointer
# lands, which together are the whole of "this is pressable". Which colours those are is the dev's.
func test_the_detail_chip_paints_its_own_chrome_and_answers_the_pointer() -> void:
	var carvings: Array[TransmutationData] = [_circle("Push(F)", "Ember")]
	var chip: Button = auto_free(ItemDetail.chip_for(_rune(carvings)))

	# ASK FOR THE OVERRIDE, NOT FOR A BOX. `get_theme_stylebox` falls back to the THEME's own Button
	# box when nothing is overridden -- which is a real StyleBoxFlat, and is precisely the chrome that
	# disappears on this panel -- so a case asking merely "is there a box" passes against the bug it
	# was written for. A mutant deleting the override went green until this line said `override`.
	assert_bool(chip.has_theme_stylebox_override("normal")).override_failure_message(
		"the chip inherits the engine's button chrome, which is the thing that disappeared"
		).is_true()
	assert_bool(chip.has_theme_stylebox_override("hover")).is_true()

	var resting := chip.get_theme_stylebox("normal") as StyleBoxFlat
	var hovered := chip.get_theme_stylebox("hover") as StyleBoxFlat
	assert_object(resting).is_not_null()
	assert_object(hovered).is_not_null()
	assert_bool(resting.bg_color == QueueStyle.ink(QueueStyle.Role.ROW_BG)).override_failure_message(
		"the chip's fill is the row it sits on, so there is nothing to see").is_false()
	assert_bool(resting.bg_color == hovered.bg_color).override_failure_message(
		"the chip looks identical under the pointer").is_false()
	# ...and it says so before the click, at no cost in width.
	assert_int(chip.mouse_default_cursor_shape).is_equal(Control.CURSOR_POINTING_HAND)


# ONE BUILDER FOR BOTH CARDS, so "make it pop" stays a one-place change. A weapon chip and a rune
# chip differ in what they COUNT and in nothing else.
func test_both_kinds_of_chip_wear_the_same_chrome() -> void:
	var carvings: Array[TransmutationData] = [_circle("Push(F)", "Ember")]
	var rune_chip: Button = auto_free(ItemDetail.chip_for(_rune(carvings)))
	var plain: Button = auto_free(ItemDetail.chip("1/3", "whatever"))

	var a := rune_chip.get_theme_stylebox("normal") as StyleBoxFlat
	var b := plain.get_theme_stylebox("normal") as StyleBoxFlat
	assert_bool(a.bg_color == b.bg_color).is_true()
	assert_bool(a.border_color == b.border_color).is_true()


# --- what this board's air does to the carving shown (#1319 slice 9) -------------------------------

# The card reads the board's air once, at open, and says the roster's own line for the carving shown.
func test_the_card_says_what_this_boards_air_does_to_the_carving() -> void:
	var carving := _circle("Break(F, A) + Push(F2)", "Ember")
	var carvings: Array[TransmutationData] = [carving]
	var rune := _rune(carvings)
	var wielder := _alchemist({FIRE: 3, AIR: 1})

	sm.current_atmosphere = {} as Dictionary[String, int]
	var plain := await _open(rune, wielder)
	assert_str(plain._damage.text).override_failure_message(
		"Normal air put an air line on the card").not_contains(" here")
	plain.queue_free()

	var reading: Dictionary[String, int] = {}
	reading["vital_air"] = Atmosphere.normal_of("vital_air") + 2 * Atmosphere.step_of("vital_air")
	sm.current_atmosphere = reading
	var says := carving.air_line(sm.air_reading())
	assert_str(says).override_failure_message(
		"the fixture's air moves the fixture's carving by nothing, so there is nothing to say").is_not_empty()
	var card := await _open(rune, wielder)
	assert_str(card._damage.text).contains(says)
