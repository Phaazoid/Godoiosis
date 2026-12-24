extends RosterScreen
class_name CampRosterScreen

# The camp's roster (#1730), opened from HubCard's Roster row: the deployment screen without its mission
# half. Gear, mods and jobs move by the same Loadout rules, and a fitted prosthetic comes off here and
# nowhere else (#1733), after a question. The state is a CampRoster's, written back to the run on the way
# out.
#
# It stacks over the camp at MODAL_CARD's z, above it by tree order as AssignmentsCard is, so the fitting,
# rune and confirm cards it opens land above it in turn. It claims the modal lock, unlike the deployment:
# there is no board to swap to.

const BACK_HEIGHT := 34
# Three whole rows have to fit: nine cards is a full screen, and a clipped row reads as drawn wrong (#977).
const ROW_GAP := 8

signal done

var back_button: Button
var _camp: CampRoster


func _init() -> void:
	framed = false
	backdrop_color = Color(0.06, 0.06, 0.09)   # opaque: the camp card is still up behind it


static func show_screen(game_node: Node, run: CampaignRun) -> void:
	var screen := CampRosterScreen.new()
	screen._game = game_node
	screen._camp = CampRoster.open(game_node, run)
	game_node.card_layer.add_child(screen)
	screen._build(game_node)
	await screen.done
	screen._camp.close()
	screen.queue_free()


func _build(game_node: Node) -> void:
	var content := _build_chrome(game_node)
	var columns := HBoxContainer.new()
	columns.add_theme_constant_override("separation", REGION_GAP)
	columns.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.add_child(columns)

	var roster := _build_roster()
	_grid.add_theme_constant_override("v_separation", ROW_GAP)
	(roster[2] as Label).text = "%d in the company" % _units().size()
	columns.add_child(roster[0])

	var right := VBoxContainer.new()
	right.add_theme_constant_override("separation", REGION_GAP)
	columns.add_child(right)
	right.add_child(_build_stash())
	back_button = _primary_button("Back to Camp", func() -> void: done.emit())
	back_button.custom_minimum_size.y = BACK_HEIGHT
	right.add_child(back_button)
	refresh()


func _loadout() -> Loadout:
	return _camp.loadout


func _units() -> Array[Unit]:
	return _camp.units


# Esc puts down what is in hand first, then leaves.
func _on_cancel() -> bool:
	if not super():
		done.emit()
	return true


# A fitted limb asks first, by click and by drag alike; nothing has moved until the answer is Yes.
func _perform_move(item: Item, from: Object, to: Object) -> String:
	var wearer := from as Unit
	if from == to or not _loadout().is_fitted_limb(item, wearer) \
			or _loadout().move_block_reason(item, wearer, to as Unit) != "":
		return super(item, from, to)
	_ask_take_off(item as WeaponInstance, wearer, to as Unit)
	return ""


func _ask_take_off(limb: WeaponInstance, wearer: Unit, to: Unit) -> void:
	var slot := wearer.unit_instance.prosthetic_slot(limb) as UnitInstance.LimbSlot
	var question := "Take off %s's %s? It goes to %s, and fitting one again takes a Recovery assignment." % [
			wearer.get_unit_name(), UnitInstance.LIMB_FULL[slot].to_lower(),
			"the stash" if to == null else to.get_unit_name()]
	if await ConfirmCard.ask(_game, question):
		super._perform_move(limb, wearer, to)
