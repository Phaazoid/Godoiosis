extends Node
class_name MainActionMenu

# The player's action-menu system: menu item ids/display data, which options a unit can take
# right now, opening the menus, and dispatch when one is picked. Holds a back-ref to the Game
# coordinator (mirrors DevController/AIController/HoverPresenter) for everything it reads from
# or calls back into.
#
# Menu CONSTRUCTION moved here from game.gd 2026-07-26 to sit next to the gating and dispatch it
# belongs with; the coordinator only says "open the menu for this unit at this point".
#
# SINCE #467 the menu is a RADIAL of CATEGORIES, and this file's job is the TREE behind it:
# build_tree() answers "what can this unit do, arranged how the ring draws it" in one pass, at
# open. One pass is not an optimisation -- a hovered category is GHOSTED before it is opened, so
# its contents must exist before the click, and a preview that re-queried could disagree with what
# commits. The game is modal while the ring is up, so nothing can change underneath the snapshot.
#
#   MOVE    -- Move, Group Move
#   ATTACK  -- the equipped KIT's verbs, each by ITS OWN NAME: a weapon's main and other attacks
#              plus its self-verbs (Reload/Rev/Burrow) and its Overwatch row (#413), or a rune's
#              carvings. One label whatever is equipped -- see CATEGORIES.
#   ACT     -- the main actions that are not kit use (Guard, Rescue, Capture) plus
#              Wait, which spends the squad's turn the same way.
#              Labelled "Action".
#   SQUAD   -- Squad Up, Join, Leave, Disband
#   INSPECT -- itself, and therefore a top-level slice; see Group below
#   HOLD    -- itself, likewise: this unit does nothing more (#421). Never beside Wait
#   PLACEMENT -- the pre-mission phase's two, Reposition and Undeploy
#
# THREE VERBS LEFT THE RING in round 2 because each already had a better door: Execute Orders (the
# queue panel's button, with three readiness states), Cancel Actions (that panel's per-row X, plus
# right-click's LIFO undo) and End Turn (the corner button, permanently on screen since this row
# went). The unit's menu is what the UNIT does; the turn is the HUD's business.
#
# #88 HELD WEAPON ACTION AND TRANSMUTATION APART and this file said so as settled law: "runes are
# equippables and a carving is not ability use". That was a HOLDING POSITION pending a menu rework,
# not a principle -- the dev overturned it on #467 ("I was going to get around to grouping attack
# and transmutation option in the old menu anyways"), so both now live under ATTACK. The grouping
# is still purely a menu-layer fact: the queued ActionType is unchanged, and resolver, queue panel
# and AI see nothing.
#
# A category is drawn only when it has children, which is the ring's compaction rule one level up.
# populate() still answers the flat "what can this unit do" and the grouping is applied on top of
# it; the only thing round 2 took out of it is the three verbs above, whose clauses went with their
# rows. The kit's three expanders open on different questions there: ATTACK on the kit HAVING a main
# at all (a dry, sprung or wield-locked one lists greyed, #1409), WEAPON_ACTION and TRANSMUTATION on
# having something actionable (has_weapon_actions / has_transmutations), so an uncharged Blowback
# alone does not open the slice.
#
# Adding a general verb touches ACTION_DATA (name, term, group); a weapon-specific one touches only
# _weapon_children -- see CLAUDE.md's new-action checklist.

var game   # the Game coordinator (Node2D); set by game._ready()

# Explicit values, so removing a verb never renumbers the ones beside it. Three left the ring in
# #467 round 2 and their ids went with them: EXECUTE_ORDERS and CANCEL both have richer HUD doors
# (the queue panel's Execute button and its per-row X, plus right-click's LIFO undo), and END TURN
# has the corner button, which is now permanently on screen precisely because this row is gone.
# Rally (13) and the Ability Action expander (15) left with Will (#1174).
const MOVE := 0
const ATTACK := 1
const OTHER := 2
const WAIT := 4
const SQUADUP := 6
const JOINSQUAD := 7
const LEAVESQUAD := 8
const DISBAND_SQUAD := 9
const INSPECT := 10
const RESCUE := 12
const GROUP_MOVE := 14
const WEAPON_ACTION := 16
const CAPTURE := 17
const TRANSMUTATION := 18
const GUARD := 19
const UNDEPLOY := 20   # the pre-mission phase only (#739)
const REPOSITION := 21  # ...and its sibling (#772)
const HOLD := 22

# The ring's categories, and their order IS the inner ring's clockwise order.
#
# INSPECT_GROUP is a category of ONE, holding the verb of the same name, which means the collapse
# rule in build_tree hands it up as a plain terminal slice -- "Inspect is top level" (dev, #467
# round 2) costs no new mechanism, just a group nobody else joins. HOLD_GROUP is the other one.
#
enum Group { MOVE_GROUP, ATTACK_GROUP, ACT_GROUP, SQUAD_GROUP, INSPECT_GROUP, DEPLOY_GROUP, HOLD_GROUP }

# A category is a row the player hovers, so it owes a readout like any other (#135's law reaches
# it, pinned by tests/law/test_glossary_coverage.gd). Move / Attack / Inspect reuse the verb terms
# of the same name; ACT and SQUAD_ACTIONS were authored for the ring.
#
# THE KIT SLICE IS "Attack" WHATEVER IS EQUIPPED (dev, 2026-12-28, #1044). It read "Weapon" or "Rune"
# from #467 round 3, since Reload, Burrow and most carvings are not attacks; a new player holding a
# rune did not read "Rune" as the way to attack. The readout names the rest of what the slice holds.
#
# This table is the ONE answer to what a slice is called: a test that types the label itself goes
# stale the next time it is tuned.
const CATEGORIES := {
	Group.MOVE_GROUP: {"name": "Move", "term": Glossary.Term.MOVE},
	Group.ATTACK_GROUP: {"name": "Attack", "term": Glossary.Term.ATTACK},
	Group.ACT_GROUP: {"name": "Action", "term": Glossary.Term.ACTION},
	Group.SQUAD_GROUP: {"name": "Squad", "term": Glossary.Term.SQUAD_ACTIONS},
	Group.INSPECT_GROUP: {"name": "Inspect", "term": Glossary.Term.INSPECT},
	Group.HOLD_GROUP: {"name": "Hold", "term": Glossary.Term.HOLD},
	# TWO verbs since #772, so this no longer collapses the way Move and Inspect do -- and the name
	# had to stop being one of its own children's. "Placement" is what the pair answers together:
	# where the unit stands, and whether it stands at all.
	Group.DEPLOY_GROUP: {"name": "Placement", "term": Glossary.Term.PLACEMENT},
}

# Display data AND print order: declaration order here IS the order within a category (Godot
# dicts iterate in insertion order). One entry per item — nothing else to keep in sync.
# `term` names the row's Glossary entry (#135): its short text is the row's hover tooltip.
# `group` is which ring category the verb sits under (#467).
# `expands` marks the ids that were only ever category headers: they contribute their CHILDREN to
# their group rather than a row of their own, so their own `name` is never DRAWN -- it documents
# the expander, and the slice above it is labelled by CATEGORIES instead.
const ACTION_DATA := {
	MOVE: {"name": "Move", "term": Glossary.Term.MOVE, "group": Group.MOVE_GROUP},
	GROUP_MOVE: {"name": "Group Move", "term": Glossary.Term.GROUP_MOVE, "group": Group.MOVE_GROUP},
	ATTACK: {"name": "Attack", "term": Glossary.Term.ATTACK, "group": Group.ATTACK_GROUP, "expands": true},
	WEAPON_ACTION: {"name": "Weapon Action", "term": Glossary.Term.ATTACK, "group": Group.ATTACK_GROUP, "expands": true},
	TRANSMUTATION: {"name": "Transmutation", "term": Glossary.Term.TRANSMUTATION, "group": Group.ATTACK_GROUP, "expands": true},
	GUARD: {"name": "Guard", "term": Glossary.Term.GUARD, "group": Group.ACT_GROUP},
	RESCUE: {"name": "Rescue", "term": Glossary.Term.RESCUE, "group": Group.ACT_GROUP},
	CAPTURE: {"name": "Capture Point", "term": Glossary.Term.CAPTURE, "group": Group.ACT_GROUP},
	WAIT: {"name": "Wait", "term": Glossary.Term.WAIT, "group": Group.ACT_GROUP},
	SQUADUP: {"name": "Squad Up", "term": Glossary.Term.SQUAD_UP, "group": Group.SQUAD_GROUP},
	JOINSQUAD: {"name": "Join Squad", "term": Glossary.Term.JOIN_SQUAD, "group": Group.SQUAD_GROUP},
	LEAVESQUAD: {"name": "Leave Squad", "term": Glossary.Term.LEAVE_SQUAD, "group": Group.SQUAD_GROUP},
	DISBAND_SQUAD: {"name": "Disband Squad", "term": Glossary.Term.DISBAND_SQUAD, "group": Group.SQUAD_GROUP},
	REPOSITION: {"name": "Reposition", "term": Glossary.Term.REPOSITION, "group": Group.DEPLOY_GROUP},
	UNDEPLOY: {"name": "Undeploy", "term": Glossary.Term.UNDEPLOY, "group": Group.DEPLOY_GROUP},
	INSPECT: {"name": "Inspect", "term": Glossary.Term.INSPECT, "group": Group.INSPECT_GROUP},
	HOLD: {"name": "Hold", "term": Glossary.Term.HOLD, "group": Group.HOLD_GROUP},
}

# A child that is not an ACTION_DATA verb (a carving, a weapon's secondary, an ability verb) needs
# an id the controller can hand back. They are allocated NEGATIVE, per open, so they can never
# collide with a verb id and a stale one from a previous open is unmistakable. Cleared by
# build_tree, which is the same moment the tree is snapshotted.
var _pick_by_id: Dictionary = {}
var _next_synthetic_id := -1

# The ring that is up, if one is (#1034). Nothing but the ring itself ever called dismiss(), so a ring
# frozen under a card outlived the board it was built on -- held here so a door that can change the
# board closes it first. A pick and a dismiss both free the controller, so a stale ref reads invalid.
var _open_ring: ActionMenuController = null

# ==============================================================================
#  Opening menus
# ==============================================================================

# Close the ring if one is up, through dismiss() so _on_menu_cancelled still takes its unit card
# down. Called by the doors that can change the board under it: Esc's pause menu, and the end of the
# pre-mission phase.
func close_ring() -> void:
	if is_instance_valid(_open_ring) and not _open_ring.is_queued_for_deletion():
		_open_ring.dismiss()
	_open_ring = null

# The one door: build the whole tree, hand it to one controller, place it at the cursor. The
# controller owns every level from here -- there is no second open for a submenu, which is what
# lets the ring survive a category pick.
func show_main_menu(unit: Unit, pos: Vector2i) -> void:
	var controller := ActionMenuController.new()
	game.add_child(controller)
	controller.setup(unit)
	_open_ring = controller

	controller.action_selected.connect(on_pressed)
	controller.cancelled.connect(_on_menu_cancelled)

	controller.open(build_tree(unit), Vector2(pos))
	game.show_unit_card(unit)   # up exactly as long as the ring (#1105); _on_menu_cancelled takes it down


# THE snapshot (#467): every ring the player can reach this open, built now. Categories in
# CATEGORIES order, verbs within one in ACTION_DATA order, and a category with no live children is
# simply absent -- the ring's compaction rule, applied one level up.
func build_tree(unit: Unit) -> Array:
	_pick_by_id = {}
	_next_synthetic_id = -1

	var by_group := {}
	for id: int in populate(unit):
		var entry: Dictionary = ACTION_DATA[id]
		var group: int = entry["group"]
		if not by_group.has(group):
			by_group[group] = []
		var bucket: Array = by_group[group]
		if bool(entry.get("expands", false)):
			for child: Dictionary in _expanded_children(unit, id):
				_append_unique(bucket, child)
		else:
			_append_unique(bucket, _verb_node(id, _verb_block_reason(unit, id)))

	var ring: Array = []
	for group: int in CATEGORIES:
		var children: Array = by_group.get(group, [])
		if children.is_empty():
			continue
		var category: Dictionary = CATEGORIES[group]
		# A category whose ONE child is its own verb is the same question asked twice -- Move
		# holding nothing but Move (dev, #467 round 2: "there is no reason to put Move under
		# Move"). Hand the child up as a terminal slice. Deliberately NOT "collapse whenever
		# there is one child": Squad holding only Squad Up names something the category does not,
		# so it keeps its ring -- drawn small, which is what MAX_WEDGE_DEGREES is for.
		if children.size() == 1 and String(children[0].get("name", "")) == String(category["name"]):
			ring.append(children[0])
			continue
		var node := _entry(category["name"], "", Glossary.short(category["term"]))
		node["children"] = children
		ring.append(node)
	return ring


# Two slices with one name is a bug however it arose -- and it arises HERE by construction, twice: a
# rune's default attack is also one of its carvings, so the ATTACK and TRANSMUTATION expanders
# both offer it; and a watch main is also one of the weapon's watches (#1440), so ATTACK and
# WEAPON_ACTION both offer it. First listing wins, so ACTION_DATA's order decides which.
func _append_unique(bucket: Array, node: Dictionary) -> void:
	var node_name := String(node.get("name", ""))
	for existing: Dictionary in bucket:
		if String(existing.get("name", "")) == node_name:
			return
	bucket.append(node)


# An ACTION_DATA verb as a leaf. Its id IS the ACTION_DATA id, so on_pressed's match is reached
# exactly as it was from the dropdown.
func _verb_node(id: int, blocked_reason := "") -> Dictionary:
	var entry: Dictionary = ACTION_DATA[id]
	var node := _entry(entry["name"], blocked_reason, Glossary.short(entry["term"]))
	node["id"] = id
	return node


# Why a plain verb is listed GREYED, or "". populate() leaves out a verb that does not apply; this is
# for one that applies and is refused, which the row must explain (#1456: Undeploy on a roster VIP).
func _verb_block_reason(unit: Unit, id: int) -> String:
	match id:
		UNDEPLOY:
			return game.mission_controller.undeploy_block_reason(unit)
		MOVE, GROUP_MOVE:   # the leader's own: a member who can't walk is left where it stands (#113)
			return unit.state.walk_block_reason()
	return ""


# A leaf that is not a verb: it gets a negative id and its own Callable, both dropped at the next
# build_tree. Keeping ONE signal out of the controller is why these route through ids at all.
func _synthetic_leaf(node: Dictionary, pick: Callable) -> Dictionary:
	node["id"] = _next_synthetic_id
	_pick_by_id[_next_synthetic_id] = pick
	_next_synthetic_id -= 1
	return node


func _expanded_children(unit: Unit, id: int) -> Array:
	match id:
		ATTACK:
			return _default_attack_children(unit)
		WEAPON_ACTION:
			return _weapon_children(unit)
		TRANSMUTATION:
			return _transmutation_children(unit)
	push_error("MainActionMenu: no children builder for expander %s" % id)
	return []


# Every attack is a leaf that routes to targeting. Law #2 still holds here and this is now the
# surface it holds ON: an unfireable pick (a sprung weapon #73, a dry magazine #84, an
# unchannelable carving #166) stays LISTED and greyed with its reason. The ring COMPACTS at the
# category level and must never compact here.
func _attack_leaf(unit: Unit, attack: AttackData) -> Dictionary:
	return _synthetic_leaf(_attack_entry(unit, attack),
		func(picking_unit: Unit) -> void: _pick_attack(picking_unit, attack))


# The weapon's MAIN attack, under its own name. There is no generic "Attack" row any more (dev,
# #467 round 2): the ring already lists every alternative by name, so a row saying "Attack" was a
# second door to one of them, and its only virtue -- saving a click -- was spent the moment the
# ring made you navigate anyway. Note what this makes newly visible: a weapon family whose main
# attack is unnamed now says so on screen. A main that is a watch, by any route, stands its watch
# (#1440, dev: "If that attack is an overwatch, it should function how an overwatch functions").
func _default_attack_children(unit: Unit) -> Array:
	var atk := unit.get_default_attack()
	if atk == null:
		return []
	if unit.attack_can_overwatch(atk):
		return [_watch_leaf(unit, atk)]
	return [_attack_leaf(unit, atk)]


# The equipped weapon's non-main attacks, its Overwatch row, and its self-verbs. Reload's LABEL is
# per-family (a Springspear says "Spring Load", a Carbine says "Reload") while the order is one type.
func _weapon_children(unit: Unit) -> Array:
	var children: Array = []
	for atk: AttackData in unit.get_weapon_secondary_attacks():
		children.append(_attack_leaf(unit, atk))
	children.append_array(_overwatch_rows(unit))
	# Reload LISTS AND GREYS with its reason (#97), the same rule this file already applies to an
	# unfireable attack -- a hidden verb cannot tell "the tank is full" from "you carry no matching
	# vial", and the second is precisely when the player wants the hint. Rev and Burrow below stay
	# hidden-when-unavailable: their refusals are self-evident from the weapon's own status line.
	if unit.has_reload_verb():
		children.append(_self_verb_leaf(unit.reload_label(), BaseAction.ActionType.RELOAD,
			unit.reload_block_reason()))
	if unit.can_rev_weapon():
		children.append(_self_verb_leaf("Rev", BaseAction.ActionType.REV))
	if unit.can_burrow_weapon():
		children.append(_self_verb_leaf("Burrow", BaseAction.ActionType.BURROW))
	return children


func _self_verb_leaf(label: String, type: BaseAction.ActionType, blocked_reason: String = "") -> Dictionary:
	return _synthetic_leaf(_entry(label, blocked_reason),
		func(picking_unit: Unit) -> void: game.queue_simple_action(picking_unit, type))


# A rune has NO authored main attack, so its carvings are interchangeable equals and all of them
# list; the ATTACK verb beside them fires whichever is default (the first channelable).
func _transmutation_children(unit: Unit) -> Array:
	var children: Array = []
	for atk: AttackData in unit.get_transmutation_choices():
		children.append(_attack_leaf(unit, atk))
	return children


# Every watchable attack is its OWN ROW in the kit slice, never a submenu (dev, 2026-08-26: "The
# Carbine will get 1 Overwatch action as a special weapon action. That's it. There will be no sub
# menu.") -- clicking one picks that attack. Each arrives under its own name, which since #590 is
# the ATTACK's name with nothing synthesised: a watch attack is watch-only, so it has no firing row
# to collide with and the carbine's own watch is a .tres literally called "Overwatch". The label
# used to fork on "is this the default attack" and hand a granted watch its attack's display_name
# -- which is exactly the name its own fire row already wore, so build_tree's duplicate guard ate
# the watch row and the ONLY reachable overwatch was the weapon main's.
# The row greys with its attack's own reason, so a dry carbine says why it cannot stand watch --
# #166's law, reached through the same door every attack row uses -- and so does a watch carving that
# would fizzle where the unit will stand (_use_reason).
func _overwatch_rows(unit: Unit) -> Array:
	var rows: Array = []
	for atk: AttackData in unit.overwatch_attacks():
		rows.append(_watch_leaf(unit, atk))
	return rows


# One watch row: _attack_leaf's twin, routed to watch aiming. The Overwatch rows and a watch main
# (_default_attack_children) both build here.
func _watch_leaf(unit: Unit, attack: AttackData) -> Dictionary:
	var row := _entry(attack.display_name, _use_reason(unit, attack),
		_with_ally_line(Glossary.short(Glossary.Term.OVERWATCH), unit, attack))
	return _synthetic_leaf(_with_gauge(row, unit, attack),
		func(picking_unit: Unit) -> void: _pick_watch(picking_unit, attack))


func _pick_watch(unit: Unit, attack: AttackData) -> void:
	unit.active_attack = attack
	game.enter_overwatch_mode(unit)
	game.hover_presenter.refresh()   # see _pick_attack


# ONE menu row, and the catalogue law in one place (#166): an option the unit OWNS is listed
# whether or not it can be used right now, and a greyed row always says why. A non-empty
# `blocked_reason` disables the row AND explains it; `detail` is the hover readout for what the row
# does. Every menu builder here goes through this — the reasons themselves belong to the data layer
# (EquippableData.attack_block_reason), never to this file.
func _entry(name: String, blocked_reason: String = "", detail: String = "") -> Dictionary:
	var entry := {"name": name}
	var lines: Array[String] = []
	if detail != "":
		lines.append(ActionMenuController.wrap_readout(detail))
	if blocked_reason != "":
		entry["disabled"] = true
		# Which of the tooltip's lines are the REASON (#1319): the readout draws them in the refusal
		# red behind a caution mark, which is room its text does not get.
		entry["refused_from"] = lines[0].split("\n").size() if detail != "" else 0
		lines.append(ActionMenuController.wrap_readout(blocked_reason, true))
	if not lines.is_empty():
		# Wrapped HERE, not at draw time: the stored string is what the player reads, so wrapping
		# it later would leave the row holding one form and showing another. Godot's own tooltips
		# never autowrapped either, which is why this call has always had to exist somewhere.
		entry["tooltip"] = "\n".join(lines)
	return entry

# One attack's menu row. Law #2: an unfireable pick (a sprung weapon, #73; a dry magazine, #84; an
# unchannelable carving, #166) stays LISTED but disabled — the menu shows it, it never hides it.
func _attack_entry(unit: Unit, attack: AttackData) -> Dictionary:
	return _with_gauge(_entry(attack.display_name, _use_reason(unit, attack),
		_with_ally_line(unit.attack_detail(attack), unit, attack)), unit, attack)

# Why this attack's row is greyed, or "" -- for a fire row and a watch row alike. It starts from the
# queue gate's own question, AttackAction.fire_block_reason (the two-handed wield lock, then the
# source's readiness or channel reason), so a greyed row and a refused order are one answer (#1409).
# A carving that would FIZZLE greys too (Deep Alchemy Phase 2), judged from where the unit will STAND
# after its queued moves (get_projected_destination is Unit.projected_cell over its own squad's
# queue, the origin the queue gate reads) and asked of the same CellSubstances.fizzle_reason, on the
# gate's own ground (SquadManager.candidate_board, #1498 stage 3b) with its bodies (candidate_bodies,
# #1529). Asked only of an otherwise usable attack.
func _use_reason(unit: Unit, attack: AttackData) -> String:
	var reason := AttackAction.fire_block_reason(unit, attack)
	if reason == "":
		var bodies: Dictionary = game.squad_manager.candidate_bodies(unit.squad)
		reason = CellSubstances.fizzle_reason(attack, unit.get_projected_destination(),
				game.squad_manager.candidate_board(unit.squad), PlanResolver.state_of(unit, bodies), bodies)
	return reason

# Whether the attack hits allies, under the row's own detail (#1083). The ONE channel line the ring
# carries (dev, 2026-09-28: the readout stays succinct; the full list is the item's card). COMPOSED
# through the unit, the answer RulesService.is_attack_victim gives, so a fitted OFF mod reads here as
# it plays. Both attack-row builders come through here, the watch's included: a watch is an attack.
static func _with_ally_line(detail: String, unit: Unit, attack: AttackData) -> String:
	var allies := AttackChannelText.ally_line(attack, unit.attack_hits_allies(attack))
	if allies == "":
		return detail
	return allies if detail == "" else "%s\n%s" % [detail, allies]

# The weapon's live count beside the attack's name (#1045) -- carried BESIDE `name`, never folded into
# it, so the name stays the row's identity (_append_unique, the readout title). Both attack-row
# builders come through here; the ring decides how it looks.
func _with_gauge(entry: Dictionary, unit: Unit, attack: AttackData) -> Dictionary:
	var gauge := unit.attack_gauge(attack)
	if gauge != null:
		entry["gauge"] = gauge
	return entry

# ActionMenuController emits `cancelled` before `action_selected` even on a PICK, which is what
# pins the clear-then-act order (see its header). Both effects the old game.gd wired as two
# separate connections happen here, in that same order. The ring's unit card goes with it; a tile
# card is left alone, since the deploy menu closes through here too and a ring never opened one.
func _on_menu_cancelled(_controller) -> void:
	game.clear_selection()
	game.hover_presenter.refresh()
	if game.hover_info_panel.is_showing_unit_card():
		game.hover_info_panel.clear()

# ==============================================================================
#  Which options a unit has right now
# ==============================================================================

# Shared gate for every main-action menu entry: one main action per unit per turn, squad
# not spent, no other squad mid-activation. Per-action requirements chain onto this. Public because a
# queued move asks it too, before opening this ring by itself (game._open_ring_after_move, #421).
func can_take_main_action(unit: Unit) -> bool:
	return not unit.has_main_action_queued() and not unit.squad.has_acted and not game.squad_manager.is_another_squad_active(unit.squad)

# Shared gate for BOTH movement entries. Same three clauses, and the main-action one carries the
# rule from the other side: move-before-main, so a unit that locked its main cannot move after it
# (MoveAction.actor_block_reason is what the chokepoint enforces). Group Move used to carry its
# own hand-copy of this, which had drifted -- missing the main-action clause, so the menu offered a
# formation queue_group_move would then refuse the leader half of (#443). One gate now, so the next
# clause added here reaches both rows.
#
# An ALREADY-QUEUED move is deliberately NOT a clause here (#417/#461): both rows re-enter planning
# over their own queued order. Move stays a PER-UNIT question -- it must never start reading
# squadmates, which is why #461's member clause sits on _can_group_move rather than here.
func _can_move(unit: Unit) -> bool:
	return can_take_main_action(unit)

# Group Move asks _can_move of the whole SQUAD, not just of the leader (#461). The batch authors a
# move for every member, and queue_action refuses a member who has locked a main -- which fires
# queue_group_move's all-or-nothing rollback and cancels everyone's moves. #443 closed exactly this
# hole for the leader and stopped there, because _can_move only ever sees the unit whose menu is
# open. The menu is one door: the AI and the Play API reach queue_group_move directly, so the
# rollback stays their backstop rather than being replaced by this.
func _can_group_move(unit: Unit) -> bool:
	if not (_can_move(unit) and unit.is_leader() and unit.has_squad()):
		return false
	for member in unit.squad.get_members():
		if not _can_move(member):
			return false
	return true

func populate(unit: Unit) -> Array:
	var options = []

	# The pre-mission phase has its own vocabulary (#739): what a unit DOES this turn is not a
	# question yet, because there is no turn. An early return like can_control's just below, and for
	# a sharper version of the same reason -- every gate past this point reads `unit.squad`, and a
	# unit the phase has just undeployed does not have one.
	if game.mission_controller.is_deploying():
		return _pre_mission_options(unit)

	if not game.can_control(unit):
		options.append(INSPECT)
		return options

	if _can_move(unit):
		options.append(MOVE)

	if _can_group_move(unit):
		options.append(GROUP_MOVE)

	# Opens on the kit HAVING a main, never on being able to fire it (#1409): a dry, sprung or
	# wield-locked main lists greyed with its reason (_attack_entry). A weapon with no main attack
	# (the #80 data-rot shape) and a rune with nothing channelable have none, so nothing lists. The
	# DEFAULT, never get_fired_attack(), which is an aiming cursor left over from a previous aim (#102).
	if can_take_main_action(unit) and unit.get_default_attack() != null:
		options.append(ATTACK)

	# A basic main action everyone has (#414) — no ability gate, no verb lock; what kit grants is the
	# brace bonus, not the verb. Listed only when there is somebody in range to stand in front of.
	if can_take_main_action(unit) and not RulesService.guard_candidates(unit, game._board()).is_empty():
		options.append(GUARD)

	if can_take_main_action(unit) and not RulesService.adjacent_downed_allies(unit, game.squad_manager.rescue_board(unit.squad), game.squad_manager.resolved_plan_for(unit.squad)).is_empty() and unit.can_rescue_carry():
		options.append(RESCUE)

	if can_take_main_action(unit) and unit.has_transmutations():
		options.append(TRANSMUTATION)

	if can_take_main_action(unit) and game.mission_controller.capturable_zone_at(unit.get_projected_destination()) != "":
		options.append(CAPTURE)

	if can_take_main_action(unit) and unit.has_weapon_actions():
		options.append(WEAPON_ACTION)

		#Once Squad is active, squad state cannot change through actions
	if not unit.squad.has_any_queued_actions() and not unit.squad.has_acted and not game.squad_manager.any_squad_active():
		if game.squad_manager.can_create_any_squad(unit):
			options.append(SQUADUP)
		if game.squad_manager.can_join_any_squad(unit):
			options.append(JOINSQUAD)
		if unit.has_squad():
			options.append(LEAVESQUAD)
			if unit.squad.get_leader() == unit:
				options.append(DISBAND_SQUAD)

	if unit != null:
		options.append(INSPECT)

	# Wait is a choice a squad makes ONCE; an acted squad has nothing left to end (#190).
	if game.squad_manager.active_squad == null and not unit.squad.has_acted:
		options.append(WAIT)

	# Hold is Wait's other half (#421): THIS unit does nothing more, offered only once its squad has orders
	# open, which is exactly when Wait is not. "Wait" stays the squad's whole turn (dev, 2026-12-28: in
	# Fire Emblem it ends the unit's turn).
	if game.squad_manager.active_squad == unit.squad and can_take_main_action(unit):
		options.append(HOLD)

	var ordered := []
	for id in ACTION_DATA:
		if options.has(id):
			ordered.append(id)
	return ordered

# ==============================================================================
#  Dispatch
# ==============================================================================

# What the ring offers DURING the phase (#739): the squad verbs, taking a unit back off the board,
# and Inspect. Deliberately no turn verb -- no Move, no attack, no Wait -- and that absence is the
# testable form of "a click on a deployed unit must not open the action menu": the ring is the same
# widget, and what changes is that it can no longer say anything about a turn.
#
# The squad verbs come through their OWN gates, unchanged. Their outer condition in populate() --
# no queued orders, squad not acted, no squad active -- is trivially true on a board where nothing
# has moved, which is exactly why #731 never had to split formation_block_reason.
#
# UNDEPLOY is gated on drawn_from_roster: an authored unit belongs to the board, and enemies are
# units_root children too, so an ungated arm would lift either of them off it.
func _pre_mission_options(unit: Unit) -> Array:
	var options := []
	if unit.drawn_from_roster:
		# Offered only when there is somewhere to go -- a one-cell zone, or a unit already on the only
		# cell it could stand on, would otherwise open a pick with nothing lit.
		if not game.mission_controller.reposition_cells(unit).is_empty():
			options.append(REPOSITION)
		options.append(UNDEPLOY)
	if game.squad_manager.can_create_any_squad(unit):
		options.append(SQUADUP)
	if game.squad_manager.can_join_any_squad(unit):
		options.append(JOINSQUAD)
	if unit.has_squad():
		options.append(LEAVESQUAD)
		if unit.squad.get_leader() == unit:
			options.append(DISBAND_SQUAD)
	options.append(INSPECT)

	var ordered := []
	for id in ACTION_DATA:
		if options.has(id):
			ordered.append(id)
	return ordered


# The empty-cell door onto deploy_unit (#739), from the dev's own description: "click a blank spot
# and click add, and get a dropdown of all deployable units to bring one in."
#
# The ring is the dropdown -- ActionMenuController already takes an arbitrary tree and already
# routes non-verb leaves through synthetic negative ids, so this needs no widget of its own. It
# opens with a NULL unit, which the controller supports (it simply draws no portrait at the centre).
func show_deploy_menu(cell: Vector2i, pos: Vector2i) -> void:
	var waiting: Array = game.reserve_root.get_children()
	if waiting.is_empty():
		return
	_pick_by_id = {}
	_next_synthetic_id = -1

	var children: Array = []
	for unit: Unit in waiting:
		var node := _entry(unit.get_unit_name(), "", Glossary.short(Glossary.Term.DEPLOY))
		children.append(_synthetic_leaf(node, func(_ignored: Unit): game.deploy_unit(unit, cell)))

	var controller := ActionMenuController.new()
	game.add_child(controller)
	controller.setup(null)
	_open_ring = controller
	controller.action_selected.connect(on_pressed)
	controller.cancelled.connect(_on_menu_cancelled)
	controller.open(children, Vector2(pos))


func on_pressed(action_id: int, unit: Unit) -> void:
	_dispatch(action_id, unit)
	# The ring leaves the board unlocked, so the camera can be anywhere the player panned it while
	# choosing. A committed order is about THIS unit, so the view comes back to it (#471) — AFTER
	# the dispatch, because a verb can respend the plan and move where "this unit" is (#417).
	# Hung off action_selected, which ONLY a terminal pick emits: `cancelled` fires on commits too,
	# so _on_menu_cancelled cannot tell a pick from a back-out.
	game.focus_view_on(unit)

# Every terminal row's arm. Split from on_pressed purely so the camera return above cannot be
# skipped by one of the early returns in here.
func _dispatch(action_id: int, unit: Unit) -> void:
	# A NEGATIVE id is one of this open's synthetic leaves (a carving, a weapon secondary, an
	# ability verb). One signal out of the controller, two kinds of leaf behind it.
	if action_id < 0:
		var pick: Callable = _pick_by_id.get(action_id, Callable())
		if pick.is_valid():
			pick.call(unit)
		else:
			push_error("MainActionMenu: no pick for synthetic id %s" % action_id)
		return

	match action_id:
		REPOSITION:
			# The generic CELL pick (#116's form), not the dev tools' armed move: it takes the legal
			# cells up front and MARKS them, so "deployment tiles only" is both enforced and visible
			# rather than a silent refusal on a bad click.
			game.enter_cell_pick_mode(game.mission_controller.reposition_cells(unit),
				func(cell: Vector2i) -> void: game.mission_controller.reposition(unit, cell), true, true)
		UNDEPLOY:
			# #738's board-exit door, reached for the first time by something that is not a test.
			# The ring only offers it for a drawn unit, so the gate is at _pre_mission_options. A
			# roster VIP's row is greyed (#1456); this refusal is the belt.
			if game.mission_controller.undeploy_block_reason(unit) != "":
				return
			game.undeploy_unit(unit)
		MOVE:
			# The gesture, not the bare mode: re-planning spends the queued move (#417). One
			# answer, because right-click reaches the same gesture from the other side.
			game.begin_move_planning(unit)
		WAIT:
			game.squad_manager.set_has_acted(unit.squad, true)
			game.scenario_manager.note_play()   # has_acted is saved (#1182)
			game.refresh_end_turn_button()
			game.clear_selection()
		HOLD:
			# Nothing to do, on purpose (#421). A unit with no main action already does nothing in the pass,
			# so the queue says so without an order of its own; the ring closed and cleared on the way here.
			pass
		SQUADUP:
			game.create_squad(unit)
		JOINSQUAD:
			game.join_squad_mode(unit)
		DISBAND_SQUAD:
			# Recorded HERE rather than in SquadManager (#53): leave_squad has automatic callers
			# there, and an ejection is a consequence a replay re-derives, not a decision.
			game.mission_log.record_squad_verb("disband", unit)
			game.squad_manager.disband_squad(unit.squad)
			game.scenario_manager.note_play()   # squads are saved (#1182)
		LEAVESQUAD:
			game.mission_log.record_squad_verb("leave", unit)
			game.squad_manager.leave_squad(unit)
			game.scenario_manager.note_play()
		INSPECT:
			game.inspect_unit(unit)
		RESCUE:
			# Same query as the populate gate above, plan included -- a predicted-down squadmate
			# (#124) must be pickable exactly where the row said it would be. Picking the BODY no longer
			# queues anything -- step two chooses where it comes out (#116).
			var on_body := func(body: Unit) -> void:
				_pick_rescue_landing(unit, body)
			game.enter_target_pick_mode(RulesService.adjacent_downed_allies(unit, game.squad_manager.rescue_board(unit.squad), game.squad_manager.resolved_plan_for(unit.squad)), on_body)
		GUARD:
			# Same query as the populate gate above — the pick layer must agree with the rule layer
			# (the #126 lesson pinned by tests/ui/test_target_pick_projection.gd).
			game.enter_target_pick_mode(RulesService.guard_candidates(unit, game._board()), func(target: Unit): game.queue_guard(unit, target))
		CAPTURE:
			game.queue_capture(unit)
		GROUP_MOVE:
			# The gesture, not the bare mode: re-planning spends the queued formation (#461).
			game.begin_group_move_planning(unit)

func _pick_attack(unit: Unit, attack: AttackData) -> void:
	unit.active_attack = attack
	game.enter_attack_mode(unit)
	# _on_menu_cancelled's refresh ran before the aim existed (cancelled precedes action_selected), so
	# the board still shows the idle hover's readout; repaint the aim's own for where the pointer is (#1256).
	game.hover_presenter.refresh()

# STEP TWO of a rescue (#116, dev 2026-08-26): *"once rescue is chosen, I would like all of the valid
# tiles to flash, and the user to select the tile to rescue to, and only once chosen does the rescue
# action queue."* So picking the BODY queues nothing -- this opens the tile pick, and the click on a
# bank is what commits the order.
#
# A body on ordinary ground skips it and queues straight away: its only landing is its own cell, so
# there is nothing to choose. The fork is rescue_needs_a_pick, NOT "more than one landing" -- the dev
# chose to ask even with a single bank, because a step that appears and disappears reads as a bug and
# a one-wide jetty is exactly where it would vanish.
#
# The banks are the ones the tail leaves (SquadManager.rescue_board, #1498 stage 3b): ice an earlier
# order freezes is one, ice it melts is not, and the gate judges the click on that same ground.
func _pick_rescue_landing(rescuer: Unit, body: Unit) -> void:
	var board: BoardContext = game.squad_manager.rescue_board(rescuer.squad)
	if not RulesService.rescue_needs_a_pick(body, board):
		game.queue_rescue(rescuer, body, body.get_projected_destination())
		return
	var on_cell := func(cell: Vector2i) -> void:
		game.queue_rescue(rescuer, body, cell)
	# flash = true is the whole of what he asked to SEE; the mark is the same overlay every pick uses.
	game.enter_cell_pick_mode(RulesService.rescue_landings(rescuer, body, board), on_cell, true, true)
