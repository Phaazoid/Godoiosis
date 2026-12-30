# The PARITY LEDGER (#1236): every member of every feature list the game has, and how the headless
# Play API and the AI each answer it. tests/law/test_play_parity.gd and test_ai_parity.gd read it,
# and red on a member with no row, which is the tripwire: add a ring verb, a tile state or a
# ResolvedOutcome field and CI names it, and the file to declare it in, until somebody does.
#
# PRELOADED, not class_name'd (squad_fixtures.gd's convention):
#   const Ledger := preload("res://tests/support/parity_ledger.gd")
#
# A row states a stance per COLUMN, "play" and "ai":
#   covered(file, token)  handled, and `file` contains `token` -- the law reads the file and checks.
#   never(reason)         not wanted, by design.
#   gap(issue, note)      owed. Keeps CI green on purpose: the AI is permanently behind the feature
#                         set (#117), so red-until-built would hold every feature on AI work. The flag
#                         is that the feature's own diff has to WRITE this row.
#   action_type(t)        a ring verb that queues ActionType t: its answer is that type's row (Play)
#                         or AIArchetype's tables (AI), never a second one here.
# A column that already handles a whole list for free is declared ONCE on the axis (`play_all` /
# `ai_all`), and a row may then not restate it -- a new member trips nothing, because nothing needs
# updating.
#
# `covered` proves the code MENTIONS the member, not that it handles it well: the per-mechanic suites
# stay the behaviour check. Where a claim can be asked of the code directly it is (tile-state hazards,
# gas rules, lose-condition wording, the AI's builder arms), in the law suites.
extends RefCounted

enum Stance { COVERED, NEVER, GAP, ACTION_TYPE }

const BRIDGE := "res://play/play_bridge.gd"
const SESSION := "res://play/play_session.gd"
const VIEW := "res://play/board_view.gd"
const BUILDER := "res://play/board_builder.gd"
const TACTICS := "res://Classes/ai/AITactics.gd"
const CONTROLLER := "res://Classes/ai/AIController.gd"
const ARCHETYPE := "res://Classes/ai/AIArchetype.gd"
const RUSHDOWN := "res://Classes/ai/RushdownArchetype.gd"
const SENTRY := "res://Classes/ai/SentryArchetype.gd"
const RULES := "res://Classes/board/RulesService.gd"

const NOT_SCORED := "not a score term: the score prices the mission, removals, splits, saves, limbs and damage (ai-tactics.md)"
const IN_DAMAGE := "priced through the damage and states it produces"
const ANIMATION := "animation plumbing: no rule reads it and no readout shows it"
const HOVER := "a hover, which a text view has no equivalent of"
const UI_ONLY := "a UI page with nothing to play"
const KIT_AUTHORED := "an enemy fights with the kit it was authored with"
const NO_HUD := "the AI acts through queue_action, never through the HUD"


# ---- stances ----------------------------------------------------------------------------------

static func covered(file: String, token: String) -> Dictionary:
	return {"stance": Stance.COVERED, "file": file, "token": token}

# A bridge command: covered when the bridge has an arm spelled exactly this way.
static func cmd(name: String) -> Dictionary:
	return covered(BRIDGE, '"%s"' % name)

static func never(reason: String) -> Dictionary:
	return {"stance": Stance.NEVER, "reason": reason}

static func gap(issue: String, note: String) -> Dictionary:
	return {"stance": Stance.GAP, "issue": issue, "note": note}

static func action_type(type: BaseAction.ActionType) -> Dictionary:
	return {"stance": Stance.ACTION_TYPE, "type": type}

# Tile-state AI stances, checked against RulesService.occupant_damage_for -- what _is_hazard reads, through _hurts_to_stand.
static func hazard() -> Dictionary:
	var s := covered(TACTICS, "occupant_damage_for")
	s["harms"] = true
	return s

static func harmless(reason: String) -> Dictionary:
	var s := never(reason)
	s["harms"] = false
	return s

# A gas whose end-of-turn damage the AI avoids ending in (#1331), checked against
# RulesService.gas_damage_for -- the rule _is_hazard reads (in _hurts_to_stand) through gas_damage_at.
static func gas_hazard() -> Dictionary:
	var s := covered(TACTICS, "gas_damage_at")
	s["harms"] = true
	return s

# A gas with no rules at all: checked against GasRules.for_kind, so the day it gains some this reds.
static func inert() -> Dictionary:
	var s := never("no rules: a look only")
	s["inert"] = true
	return s


# ---- the axes ---------------------------------------------------------------------------------
# Each is {name, members: Array, label: Callable(member) -> String, rows: Dictionary} plus the
# optional `play_all` / `ai_all` axis-level stances.

static func axes() -> Array[Dictionary]:
	return [
		ring_verbs(), action_types(), gear_verbs(), hud_doors(), board_keys(),
		outcome_fields(), plan_lists(),
		tile_states(), paces(), gases(), weathers(), winds(), zone_kinds(), objectives(), lose_conditions(), lethality_rungs(),
		ground_kinds(), element_states(), turn_starts(), board_stores(), empowered_form_fields(),
		factions(),
	]

static func _enum_label(keys: Array) -> Callable:
	return func(member: Variant) -> String: return String(keys[int(member)])

static func _string_label() -> Callable:
	return func(member: Variant) -> String: return String(member)


# The action ring's verbs, MainActionMenu.ACTION_DATA (the pre-mission ring offers a subset).
static func ring_verbs() -> Dictionary:
	var names := {}
	var consts: Dictionary = (MainActionMenu as Script).get_script_constant_map()
	for key: StringName in consts:
		if MainActionMenu.ACTION_DATA.has(consts[key]):
			names[consts[key]] = String(key)
	var T := BaseAction.ActionType
	return {
		"name": "ring verbs (MainActionMenu.ACTION_DATA)",
		"members": MainActionMenu.ACTION_DATA.keys(),
		"label": func(member: Variant) -> String: return String(names.get(member, str(member))),
		"rows": {
			MainActionMenu.MOVE: {"play": cmd("move"), "ai": covered(TACTICS, "queue_group_move")},
			MainActionMenu.GROUP_MOVE: {"play": cmd("group_move"), "ai": covered(TACTICS, "queue_group_move")},
			MainActionMenu.ATTACK: {"play": action_type(T.ATTACK), "ai": action_type(T.ATTACK)},
			# Its secondaries fire by name through `attack`; its weapon verbs are action-type rows.
			MainActionMenu.WEAPON_ACTION: {"play": action_type(T.ATTACK), "ai": action_type(T.ATTACK)},
			MainActionMenu.TRANSMUTATION: {"play": action_type(T.ATTACK), "ai": action_type(T.ATTACK)},
			MainActionMenu.GUARD: {"play": action_type(T.GUARD), "ai": action_type(T.GUARD)},
			MainActionMenu.RESCUE: {"play": action_type(T.RESCUE), "ai": action_type(T.RESCUE)},
			MainActionMenu.CAPTURE: {"play": action_type(T.CAPTURE), "ai": action_type(T.CAPTURE)},
			MainActionMenu.WAIT: {"play": cmd("wait"),
					"ai": never("a squad with nothing worth doing simply holds")},
			MainActionMenu.HOLD: {"play": never("queues nothing: a unit given no action already holds"),
					"ai": never("queues nothing: a unit given no action already holds")},
			MainActionMenu.SQUADUP: {"play": cmd("join"), "ai": covered(CONTROLLER, "squads_up")},
			MainActionMenu.JOINSQUAD: {"play": cmd("join"), "ai": covered(CONTROLLER, "func regroup")},
			MainActionMenu.LEAVESQUAD: {"play": cmd("leave"),
					"ai": never("it regroups by joining (#1230); it never breaks a squad on purpose")},
			MainActionMenu.DISBAND_SQUAD: {"play": cmd("disband"),
					"ai": never("it regroups by joining (#1230); it never breaks a squad on purpose")},
			MainActionMenu.REPOSITION: {"play": cmd("reposition"),
					"ai": never("the pre-mission phase is the player's; the mission places the enemy")},
			MainActionMenu.UNDEPLOY: {"play": cmd("undeploy"),
					"ai": never("the pre-mission phase is the player's; the mission places the enemy")},
			MainActionMenu.INSPECT: {"play": cmd("focus"), "ai": never("a read; the AI reads the board directly")},
		},
	}


# Every order a unit queues: a move and the main actions. A weapon's signature verb lands here, not
# on the ring (it is a branch in MainActionMenu._weapon_children). DERIVED types (counters, tile
# hits, sinks) are nobody's order and are not members.
static func action_types() -> Dictionary:
	var members: Array = [BaseAction.ActionType.MOVE]
	members.append_array(BaseAction.MAIN_ACTION_TYPES)
	var T := BaseAction.ActionType
	return {
		"name": "queueable action types (MOVE + BaseAction.MAIN_ACTION_TYPES)",
		"members": members,
		"label": _enum_label(T.keys()),
		# Pinned already, per archetype, by test_ai_action_coverage.gd; test_ai_parity adds the
		# builder-arm check on top.
		"ai_all": covered(ARCHETYPE, "MAIN_ACTION_PRIORITY"),
		"rows": {
			T.MOVE: {"play": cmd("move")},
			T.ATTACK: {"play": cmd("attack")},
			T.RESCUE: {"play": cmd("rescue")},
			T.RELOAD: {"play": cmd("reload")},
			T.REV: {"play": cmd("rev")},
			T.BURROW: {"play": cmd("burrow")},
			T.CAPTURE: {"play": cmd("capture")},
			T.GUARD: {"play": cmd("guard")},
			T.OVERWATCH: {"play": cmd("overwatch")},
		},
	}


# The inspect dock's verbs.
static func gear_verbs() -> Dictionary:
	var V := GearVerbs.Verb
	return {
		"name": "gear verbs (GearVerbs.Verb)",
		"members": V.values(),
		"label": _enum_label(V.keys()),
		"play_all": covered(BRIDGE, "GearVerbs.from_name"),
		"rows": {
			V.EQUIP: {"ai": never(KIT_AUTHORED)},
			V.UNEQUIP: {"ai": never(KIT_AUTHORED)},
			V.WEAR: {"ai": never(KIT_AUTHORED)},
			V.REMOVE_ARMOR: {"ai": never(KIT_AUTHORED)},
			V.USE: {"ai": gap("#117", "an enemy never uses a vial; inert while none carries one")},
			V.TOSS: {"ai": never(KIT_AUTHORED)},
		},
	}


# The HUD's doors: what a player presses that is not a unit's verb -- every signal the four surfaces
# raise, and every choice the two menus offer.
static func hud_doors() -> Dictionary:
	var members: Array = []
	var scripts: Array[Script] = [SquadActionQueueControl, EndTurnButton, PreMissionCard, MissionSelectScreen]
	for script: Script in scripts:
		for sig: Dictionary in script.get_script_signal_list():
			members.append("%s.%s" % [script.get_global_name(), sig["name"]])
	for choice: Variant in PauseMenu.Choice.keys():
		members.append("PauseMenu.%s" % choice)
	for choice: Variant in MissionEndBanner.Choice.keys():
		members.append("MissionEndBanner.%s" % choice)
	return {
		"name": "HUD doors (queue panel, End Turn, pre-mission card, title screen, pause menu, mission banner)",
		"members": members,
		"label": _string_label(),
		"ai_all": never(NO_HUD),
		"rows": {
			"SquadActionQueueControl.execute_requested": {"play": cmd("execute")},
			"SquadActionQueueControl.cancel_requested": {"play": gap("#46",
					"the row's X drops ONE order; headless `cancel` drops all of a unit's")},
			"SquadActionQueueControl.reorder_requested": {"play": gap("#46",
					"queue order is the pass clock; headless orders only by the order they were queued")},
			"SquadActionQueueControl.row_clicked": {"play": never("re-plans that row: cancel, then order again")},
			"SquadActionQueueControl.row_hover_changed": {"play": never(HOVER)},
			"EndTurnButton.end_turn_requested": {"play": cmd("endturn")},
			"PreMissionCard.deploy_toggled": {"play": cmd("deploy")},
			"PreMissionCard.gear_clicked": {"play": cmd("give")},
			"PreMissionCard.gear_hovered": {"play": never(HOVER)},
			"PreMissionCard.gear_unhovered": {"play": never(HOVER)},
			"PreMissionCard.job_picked": {"play": cmd("job")},
			"PreMissionCard.detail_requested": {"play": cmd("kit")},
			"MissionSelectScreen.mission_chosen": {"play": cmd("load")},
			"MissionSelectScreen.load_game_chosen": {"play": cmd("load")},
			"MissionSelectScreen.sandbox_chosen": {"play": cmd("new")},
			"MissionSelectScreen.glossary_chosen": {"play": never(UI_ONLY)},
			"MissionSelectScreen.settings_chosen": {"play": never(UI_ONLY)},
			"MissionSelectScreen.credits_chosen": {"play": never(UI_ONLY)},
			"MissionSelectScreen.feedback_chosen": {"play": never("a report is the player's channel to the dev")},
			"MissionSelectScreen.quit_chosen": {"play": cmd("quit")},
			"MissionSelectScreen.campaign_chosen": {"play": gap("#46", "a campaign run has no headless verb yet (#1724)")},
			"PauseMenu.RESUME": {"play": never("nothing is ever paused headlessly")},
			"PauseMenu.RESTART": {"play": cmd("restart")},
			"PauseMenu.TITLE": {"play": never("a headless run has no title screen; `load` replaces the board")},
			"PauseMenu.GLOSSARY": {"play": never(UI_ONLY)},
			"PauseMenu.REPORT": {"play": never("a report is the player's channel to the dev")},
			"PauseMenu.QUIT": {"play": cmd("quit")},
			"PauseMenu.SAVE_GAME": {"play": never("a headless run's record is its log; save slots are the player's")},
			"PauseMenu.LOAD_GAME": {"play": cmd("load")},
			"PauseMenu.SETTINGS": {"play": never(UI_ONLY)},
			"MissionEndBanner.RETRY": {"play": cmd("restart")},
			"MissionEndBanner.MISSION_SELECT": {"play": cmd("load")},
			"MissionEndBanner.STAY": {"play": never("nothing to do: the board just stays")},
		},
	}


# The board's hotkeys (Controls.ENTRIES, Context.BOARD). Camera keys have nothing to play.
static func board_keys() -> Dictionary:
	var members: Array = []
	for entry: Dictionary in Controls.ENTRIES:
		if entry["context"] == Controls.Context.BOARD:
			members.append(_key_label(entry))
	return {
		"name": "board hotkeys (Controls.ENTRIES, Context.BOARD)",
		"members": members,
		"label": _string_label(),
		"ai_all": never(NO_HUD),
		"rows": {
			"Left-click": {"play": never("opens the ring or picks a cell; what it picks are their own rows")},
			"Right-click": {"play": gap("#46", "undoes the last gesture; headless `cancel` drops a unit's whole plan")},
			"Escape": {"play": never("opens the pause menu; its choices are their own rows")},
			"V": {"play": cmd("ranges")},
			# #1038: which unit's ring is up; headless names the unit in every verb and has no selection.
			"F": {"play": never("selects the next squadmate; headless names units directly")},
			"Shift+F": {"play": never("selects the previous squadmate; headless names units directly")},
			"Alt (hold)": {"play": cmd("terrain")},
			"F3": {"play": never("a report is the player's channel to the dev")},
			"Shift+click | On an enemy": {"play": cmd("ranges")},
			"Right-click | After a move order": {"play": never("re-plans the move: cancel, then move again")},
			# #929: which attack the aim shows; headless names the attack, and equips through its gear verb.
			"F | Aiming": {"play": never("cycles the attack being aimed; headless names the attack directly")},
			"Shift+F | Aiming": {"play": never("cycles the attack being aimed; headless names the attack directly")},
			# #1324: a page of the tile card; headless prints a tile's facts through its views, all at once.
			"T | Tile card up": {"play": never("turns the tile card's page; headless views print every section at once")},
			"Tab | Deploying": {"play": never("swaps the loadout screen and the board; headless reads both")},
			"Enter | Deploying": {"play": cmd("begin")},
			"Left-click | Deploying": {"play": cmd("deploy")},
			# #545: playback speed, nothing a rule reads. Headless resolves a pass with no playback at all.
			"Shift (hold) | During playback": {"play": never("speeds up playback, which headless does not have")},
			"Space | During playback": {"play": never("skips playback, which headless does not have")},
			"Click / Space / Enter | In dialog": {"play": never("dialog never plays headlessly")},
		},
	}

static func _key_label(entry: Dictionary) -> String:
	var when: String = entry["when"]
	return String(entry["key"]) if when == "" else "%s | %s" % [entry["key"], when]


# Every consequence the resolver predicts for one hit: does the Play API print it, does the AI's
# score price it. A new mechanic almost always arrives as a field here.
static func outcome_fields() -> Dictionary:
	return {
		"name": "ResolvedOutcome fields",
		"members": script_vars(ResolvedOutcome.new()),
		"label": _string_label(),
		"rows": {
			"base_damage": {"play": never("the row prints the damage dealt"), "ai": never(NOT_SCORED)},
			"damage": {"play": covered(SESSION, "r.damage"), "ai": covered(TACTICS, ".damage")},
			"heal_amount": {"play": covered(SESSION, "hp_restored"),
					"ai": never("a heal is priced off hp_before and target_hp_after")},
			"states_added": {"play": covered(SESSION, ".states_added"), "ai": covered(TACTICS, ".states_added")},
			"states_removed": {"play": covered(SESSION, ".states_removed"), "ai": never(NOT_SCORED)},
			"state_turns": {"play": never("the game's row shows the state, not its clock"), "ai": never(NOT_SCORED)},
			"state_amounts": {"play": covered(SESSION, ".state_amounts"), "ai": never(NOT_SCORED)},
			"kind_immune": {"play": covered(SESSION, ".kind_immune"), "ai": never(IN_DAMAGE)},
			"popups": {"play": never("each popup has its own event line (insulated, holds, falls, drowns, void)"),
					"ai": never(ANIMATION)},
			"fired_reactions": {"play": covered(SESSION, ".fired_reactions"), "ai": never(IN_DAMAGE)},
			"elements": {"play": gap("#46", "the queue row's element rail is not printed"), "ai": never(IN_DAMAGE)},
			"target_hp_after": {"play": covered(SESSION, ".target_hp_after"), "ai": covered(TACTICS, ".target_hp_after")},
			"knockback_applied": {"play": covered(SESSION, ".knockback_applied"),
					"ai": never("a shove is priced by what it does: the counter it denies, the fall, the drowning")},
			"knockback_from": {"play": never(ANIMATION), "ai": never(ANIMATION)},
			"knockback_to": {"play": covered(SESSION, ".knockback_to"),
					"ai": never("a shove is priced by what it does: the counter it denies, the fall, the drowning")},
			"knockback_path": {"play": never(ANIMATION), "ai": never(ANIMATION)},
			"knockback_landing_index": {"play": never(ANIMATION), "ai": never(ANIMATION)},
			"knockback_held": {"play": covered(SESSION, ".knockback_held"), "ai": never(NOT_SCORED)},
			"knockback_wind": {"play": covered(SESSION, ".knockback_wind"), "ai": never(NOT_SCORED)},
			"burned_vial": {"play": covered(SESSION, ".burned_vial"), "ai": never(NOT_SCORED)},
			"air_steps": {"play": covered(SESSION, ".air_steps"), "ai": never(IN_DAMAGE)},
			"empowered_by": {"play": covered(SESSION, ".empowered_by"), "ai": never(IN_DAMAGE)},
			"charge_spent": {"play": covered(SESSION, ".charge_spent"), "ai": never(NOT_SCORED)},
			"cancels_watch": {"play": never("the game shows it as the watch going away, which the unit line mirrors"),
					"ai": never(NOT_SCORED)},
			"brace_bonus": {"play": never("no live game surface shows it: get_outcome_summary has no caller"),
					"ai": never(IN_DAMAGE)},
			"kind": {"play": gap("#46", "the queue row's damage-kind line is not printed"), "ai": never(IN_DAMAGE)},
			"mitigation": {"play": gap("#46", "the queue row's 'DEF n subtracted' line is not printed"),
					"ai": never(IN_DAMAGE)},
			"worn_armor": {"play": gap("#46", "the queue row's armour line is not printed"), "ai": never(IN_DAMAGE)},
			"fall_damage": {"play": never("folded into the damage; the fall prints as 'falls N'"), "ai": never(IN_DAMAGE)},
			"fall_levels": {"play": covered(SESSION, ".fall_levels"), "ai": never(IN_DAMAGE)},
			"insulated": {"play": covered(SESSION, ".insulated"), "ai": never(IN_DAMAGE)},
			"drowned": {"play": covered(SESSION, ".drowned"), "ai": never("priced through the lifecycle change it threads")},
			"ashore": {"play": covered(SESSION, ".ashore"), "ai": covered(TACTICS, ".ashore")},
			"removed": {"play": covered(SESSION, ".removed"), "ai": never("a void removal reads as KILLED through lethality")},
			"splits": {"play": covered(SESSION, ".splits"), "ai": covered(TACTICS, ".splits")},
			"relinks": {"play": never("the tether animation; the split it follows prints"), "ai": never(ANIMATION)},
			"lethality": {"play": covered(SESSION, ".lethality"), "ai": covered(TACTICS, ".lethality")},
			"severed_limb": {"play": covered(SESSION, ".severed_limb"), "ai": covered(TACTICS, ".severed_limb")},
			"gear_lost": {"play": covered(SESSION, ".gear_lost"), "ai": never(NOT_SCORED)},
			"gear_lost_reasons": {"play": covered(SESSION, ".gear_lost_line("), "ai": never(NOT_SCORED)},
			"skipped": {"play": covered(SESSION, ".skipped"), "ai": covered(CONTROLLER, ".skipped")},
			"fizzled": {"play": covered(SESSION, ".fizzled"),
					"ai": covered(TACTICS, "CellSubstances.fizzle_reason")},
			"fizzle_reason": {"play": covered(SESSION, ".fizzle_reason"),
					"ai": covered(TACTICS, "CellSubstances.fizzle_reason")},
			"whiffed": {"play": covered(SESSION, ".whiffed"), "ai": covered(CONTROLLER, ".whiffed")},
			"iron_will_held": {"play": never("a presentation beat; the HP it leaves prints"), "ai": never(IN_DAMAGE)},
			"hp_before": {"play": covered(SESSION, ".hp_before"), "ai": covered(TACTICS, ".hp_before")},
			"reads_hp": {"play": covered(SESSION, ".reads_hp"), "ai": never("a display flag")},
			"elevation_delta": {"play": never("no live game surface shows it: get_outcome_summary has no caller"),
					"ai": never("no rule reads it yet")},
		},
	}


# The plan's lists: the resolver's whole answer for a pass.
static func plan_lists() -> Dictionary:
	return {
		"name": "ResolvedPlan lists",
		"members": script_vars(ResolvedPlan.new()),
		"label": _string_label(),
		"rows": {
			"attacks": {"play": covered(SESSION, ".attacks"), "ai": covered(TACTICS, ".attacks")},
			"counters": {"play": covered(SESSION, ".counters"), "ai": covered(TACTICS, ".counters")},
			"cell_effects": {"play": covered(SESSION, ".play_landing("),
					"ai": gap("#117", "lingering deposits are not priced: ground left burning or soaked, a fire wall an attack lays (#894), a smoke cloud a carving lays (#1421; so the AI never casts one), steam blown onto anyone, or a cloud blown for a later turn; a blow is aimed only to smoke an enemy leader (#1514)")},
			"tile_hits": {"play": covered(SESSION, ".tile_hits"),
					"ai": gap("#117", "the end-of-turn burn, steam's scald and its soak are not scored (ending on burning ground or in scalding steam is avoided through _is_hazard, and a posted Sentry steps off it, #1656)")},
			# Who those rows speak for (#1428): the board's health bars read it, through TurnBoundary.forecast.
			"end_of_turn_subjects": {"play": never("who tile_hits speaks for, not a consequence: the rows are the answer"),
					"ai": never("who tile_hits speaks for, not a consequence: the rows are the answer")},
			"sinks": {"play": covered(SESSION, ".sinks"), "ai": covered(TACTICS, ".sinks")},
			# A ward's substitution prints on the row it redirects.
			"guards": {"play": covered(SESSION, "blocked_for"), "ai": never("a ward's substitution is already in the outcomes the score reads")},
			"watches": {"play": gap("#46", "a queued watch's footprint is drawn by the game, not by the preview"),
					"ai": never("a watch's shots are in watch_shots, which the score reads")},
			# The preview's rows nest each watch shot under the order that sets it off.
			"watch_shots": {"play": covered(SESSION, "ActionQueueDisplayEntry.build_for"), "ai": covered(TACTICS, ".watch_shots")},
			"hypo": {"play": never("the resolver's working state, not a consequence"), "ai": covered(TACTICS, ".hypo")},
			# The pass's tiles as its cell_effects leave them, landed per cell (#1498).
			"tiles": {"play": never("cell_effects landed per cell, not a consequence of its own: that row is the answer"),
					"ai": gap("#117", "where the pass leaves the ground is not priced: _map_pays judges one deposit alone, never the plan's tiles")},
			# The ground a candidate order is judged on (#1498 stage 3b): an aim's, a watch's, a rescue's.
			"prefix_tiles": {"play": covered(SESSION, "candidate_board("), "ai": covered(TACTICS, ".prefix_tiles")},
			# ...and the bodies a candidate carving is judged with at that moment (#1529).
			"prefix_hypo": {"play": covered(SESSION, "candidate_bodies("),
					"ai": gap("#117", "a carving's pre-filters read a neighbour's live states, not the bodies the queued attacks leave")},
			"tail_tiles": {"play": covered(SESSION, "rescue_board("), "ai": covered(TACTICS, "rescue_board(")},
			# Which rescue stands each body up (#1567): one claim per body, met through the rescue offer.
			"rescued_by": {"play": covered(SESSION, "adjacent_downed_allies("), "ai": covered(TACTICS, "adjacent_downed_allies(")},
		},
	}


# A tile's standing state. NONE is the sentinel and a RETIRED state never appears on a board.
static func tile_states() -> Dictionary:
	var members: Array = []
	for state: int in Terrain.TileState.values():
		if state != Terrain.TileState.NONE and not Terrain.RETIRED_STATES.has(state):
			members.append(state)
	var S := Terrain.TileState
	return {
		"name": "tile states (Terrain.TileState)",
		"members": members,
		"label": _enum_label(S.keys()),
		"rows": {
			S.BURNING: {"play": covered(VIEW, "is_burning"), "ai": hazard()},
			S.FROZEN: {"play": covered(VIEW, "TileState.FROZEN"), "ai": harmless("ice is ground: movement reads it through can_traverse")},
			S.COVER: {"play": covered(VIEW, "TileState.COVER"), "ai": harmless("its DEF is in the outcomes the score reads")},
			S.SCORCHED: {"play": covered(VIEW, "TileState.SCORCHED"), "ai": harmless("spent fuel: nothing left to burn")},
			# #1635: the AI does not seek these out (#117); a slaked burst's steam is a gas row's hazard.
			S.QUICKLIME: {"play": covered(VIEW, "TileState.QUICKLIME"), "ai": harmless("standing on it costs nothing; its slaking steam is GasRules' hazard")},
			S.BRICK: {"play": covered(VIEW, "TileState.BRICK"), "ai": harmless("baked ground: nothing happens to whoever stands on it")},
			S.THUNDERSTONE: {"play": covered(VIEW, "TileState.THUNDERSTONE"), "ai": harmless("fused ground: it only feeds a carving's Extract")},
			S.GYPSUM: {"play": covered(VIEW, "TileState.GYPSUM"), "ai": harmless("corroded ground: nothing happens to whoever stands on it")},
			S.QUICKSILVER: {"play": covered(VIEW, "TileState.QUICKSILVER"), "ai": harmless("roasted ground: it only feeds a carving's quicksilver")},
		},
	}


# The time marks a Still or Quicken lays on a cell (#1311). NORMAL is no mark.
static func paces() -> Dictionary:
	var members: Array = []
	for kind: int in Pace.Kind.values():
		if kind != Pace.Kind.NORMAL:
			members.append(kind)
	return {
		"name": "time marks (Pace.Kind)",
		"members": members,
		"label": _enum_label(Pace.Kind.keys()),
		"play_all": covered(SESSION, "Pace.kind_of"),   # marks_at and the preview's deposits
		"ai_all": gap("#117", "a mark reaches the AI only through the gas forecast it changes: no score term prices holding or hurrying a fire, so it never casts Still or Quicken (nobody it plays carries them)"),
		"rows": {},
	}


static func gases() -> Dictionary:
	var K := Gas.Kind
	# A gas whose only rule moves the air where it lies (#1324): the AI prices it through the resolve,
	# which reads BoardContext.air_at at the caster's cell, and its seek groups origins by that air.
	var air := covered(TACTICS, "air_at")
	return {
		"name": "gases (Gas.Kind)",
		"members": K.values(),
		"label": _enum_label(K.keys()),
		"play_all": covered(SESSION, "Gas.kinds_in"),
		"rows": {
			# The scald is avoided like a burn (#1331); the soak alone is still unpriced (#117).
			K.STEAM: {"ai": gas_hazard()},
			# The leash it shortens (#1335): a leader keeps out of the round's drift, a walk asks only cells
			# its squad can follow it to, and a Gust blows it onto an enemy leader (#1514).
			K.SMOKE: {"ai": covered(TACTICS, "SquadCohesion.reach_in")},
			K.POISON: {"ai": inert()},
			K.FROST: {"ai": air},
			K.OZONE: {"ai": air},
			K.SULFUR: {"ai": inert()},
			K.ESSENCE: {"ai": air},
			K.HEAT_HAZE: {"ai": air},
		},
	}


# The winds a board may name (#1286). CALM is left out the way CLEAR is: it blows nothing. A rule since
# #1660 (WindRules): gas drifts downwind and a shove goes further with it, shorter against it. Both live
# in shared answers -- the round's gas (GasField.next_round) and the resolver's shove -- so the Play API
# plays them and the AI reads them with no wind of its own.
static func winds() -> Dictionary:
	var members: Array = []
	for kind: int in Wind.Kind.values():
		if kind != Wind.Kind.CALM:
			members.append(kind)
	var K := Wind.Kind
	var reads := covered(TACTICS, "_round_gas")   # the drift through next round's gas; a shove through the resolve
	return {
		"name": "winds (Wind.Kind)",
		"members": members,
		"label": _enum_label(K.keys()),
		"play_all": covered(SESSION, "BoardBuilder.wind_of"),   # the built board's store, beside the weather's
		"rows": {
			K.BREEZE: {"ai": reads},
			K.STRONG_WIND: {"ai": reads},
			K.GALE: {"ai": reads},
		},
	}


# The weathers a board may name (#1260). CLEAR is left out the way a NONE is: it does nothing.
static func weathers() -> Dictionary:
	var members: Array = []
	for kind: int in Weather.Kind.values():
		if kind != Weather.Kind.CLEAR:
			members.append(kind)
	var K := Weather.Kind
	var blind := gap("#117", "the AI is blind to rain's soak, as it is to the soak half of steam's row (terrain.md); the vapor it adds is priced through the damage it moves")
	# A weather that strikes the ground at the round's end (#1660): the AI reads the gas it leaves
	# through next round's (GasField.next_round folds the strike) and nothing else of it.
	var struck := gap("#117", "the AI is blind to rain's soak and to the fire its strike puts out at the round's end (#1660); the steam it releases is read through next round's gas (GasField.next_round), and the vapor it adds is priced through the damage it moves")
	# A snow lies from before turn one (#1701, TurnBoundary.opening_strike, both hosts' fresh starts), so
	# the ice it lays then is the board the AI reads; what it cannot foresee is the refreeze.
	var snows := gap("#117", "the AI reads the ice snow lays before turn one (#1701) off the board, but does not foresee the water it refreezes at the round's end (#1660); the air it moves is priced through the damage it moves")
	var blizzard := gap("#117", "the AI reads the ice a blizzard lays before turn one (#1701) off the board, but does not foresee the water it refreezes at the round's end (#1660) nor price its chill, as it is blind to rain's soak; the air it moves is priced through the damage it moves")
	# A weather whose only rule is the air it moves (#1324): the AI reads that through the resolve.
	var air := never("its only rule moves the air, which the AI prices through the damage it moves (Atmosphere.effective)")
	# A sky that is a source (#1660, SubstanceMap.weathers): the AI's candidates ask the one fizzle
	# predicate, which reads the board's weather, so a carving the sky feeds is a candidate anywhere. The
	# rains and snows above are sources too; their rows say what the AI is still blind to.
	var source := covered(TACTICS, "CellSubstances.fizzle_reason")
	return {
		"name": "weathers (Weather.Kind)",
		"members": members,
		"label": _enum_label(K.keys()),
		"play_all": covered(SESSION, "BoardBuilder.weather_of"),   # the built board's store (#1509); its opening strike, start_weather (#1701)
		"rows": {
			K.LIGHT_RAIN: {"ai": blind},
			K.RAIN: {"ai": struck},
			K.HEAVY_RAIN: {"ai": struck},
			K.THUNDERSTORM: {"ai": struck},
			K.LIGHT_SNOW: {"ai": snows},
			K.SNOW: {"ai": snows},
			K.BLIZZARD: {"ai": blizzard},
			K.MIST: {"ai": air},
			K.FOG: {"ai": air},
			K.THICK_FOG: {"ai": air},
			K.FAINT_AURORA: {"ai": air},
			K.AURORA: {"ai": air},
			K.AETHERIC_STORM: {"ai": air},
			K.DUST: {"ai": inert()},
			K.SANDSTORM: {"ai": inert()},
			K.DUST_WALL: {"ai": inert()},
			K.LIGHT_ASHFALL: {"ai": source},
			K.ASHFALL: {"ai": source},
			K.ASH_STORM: {"ai": source},
		},
	}


static func zone_kinds() -> Dictionary:
	var K := ZoneManager.Kind
	return {
		"name": "zone kinds (ZoneManager.Kind)",
		"members": K.values(),
		"label": _enum_label(K.keys()),
		"rows": {
			K.PATROL: {"play": never("drawn only while authoring, or on hovering a sentry"),
					"ai": covered(SENTRY, "_zone_set")},
			K.CAPTURE: {"play": covered(VIEW, "Kind.CAPTURE"),
					"ai": never("ruling 6 (#117, 2026-10-04): capture points are the player's goals")},
			K.EXTRACTION: {"play": covered(VIEW, "Kind.EXTRACTION"), "ai": never("the player's goal, as ruling 6 rules a capture point")},
			K.DEPLOYMENT: {"play": covered(VIEW, "Kind.DEPLOYMENT"), "ai": never("the player's placement, before the battle")},
			K.DEFEND: {"play": covered(VIEW, "Kind.DEFEND"), "ai": covered(RUSHDOWN, "Kind.DEFEND")},
		},
	}


static func objectives() -> Dictionary:
	var O := MissionRules.Objective
	return {
		"name": "objectives (MissionRules.Objective)",
		"members": O.values(),
		"label": _enum_label(O.keys()),
		"rows": {
			O.ROUT: {"play": covered(VIEW, "Objective.ROUT"), "ai": never("the player's goal; the AI fights whatever the objective")},
			O.CAPTURE: {"play": covered(VIEW, "Objective.CAPTURE"),
					"ai": never("ruling 6 (#117, 2026-10-04): capture points are the player's goals")},
			O.EXTRACT: {"play": covered(VIEW, "Objective.EXTRACT"), "ai": never("the player's goal, as ruling 6 rules a capture point")},
		},
	}


# Play's column is asked of the code in the law: every member has defeat_reason wording, which is
# what the board view's FAIL IF lines print.
static func lose_conditions() -> Dictionary:
	var L := MissionRules.LoseCondition
	var members: Array = L.values()
	members.erase(L.NONE)
	return {
		"name": "lose conditions (MissionRules.LoseCondition)",
		"members": members,
		"label": _enum_label(L.keys()),
		"play_all": covered(VIEW, "MissionRules.defeat_reason"),
		"rows": {
			L.SQUAD_LOST: {"ai": covered(TACTICS, "func _plan_removes")},
			L.ROUND_LIMIT: {"ai": never("the clock is the player's pressure; the predictability law keeps the AI from stalling for it")},
			L.POINT_LOST: {"ai": covered(RUSHDOWN, "Kind.DEFEND")},
			L.PROTECTED_UNIT_LOST: {"ai": covered(TACTICS, "PROTECTED_UNIT_LOST")},
		},
	}


static func lethality_rungs() -> Dictionary:
	var L := ResolvedOutcome.Lethality
	var members: Array = L.values()
	members.erase(L.NONE)
	return {
		"name": "lethality rungs (ResolvedOutcome.Lethality)",
		"members": members,
		"label": _enum_label(L.keys()),
		"rows": {
			L.DOWNED: {"play": covered(SESSION, "Lethality.DOWNED"), "ai": covered(TACTICS, "func _plan_removes")},
			L.KILLED: {"play": covered(SESSION, "Lethality.KILLED"), "ai": covered(TACTICS, "func _plan_removes")},
			L.CRISIS: {"play": covered(SESSION, "Lethality.CRISIS"), "ai": covered(TACTICS, "Lethality.CRISIS")},
		},
	}


# What a cell's ground IS. Water draws as shallow or deep by walkability.
static func ground_kinds() -> Dictionary:
	var K := Terrain.Kind
	return {
		"name": "ground kinds (Terrain.Kind)",
		"members": K.values(),
		"label": _enum_label(K.keys()),
		"ai_all": covered(RULES, "static func movement_cost"),
		"rows": {
			K.NONE: {"play": covered(VIEW, '"none":')},
			K.GRASS: {"play": covered(VIEW, '"grass":')},
			K.MUD: {"play": covered(VIEW, '"mud":')},
			K.ROCK: {"play": covered(VIEW, '"rock":')},
			K.TREE: {"play": covered(VIEW, '"tree":')},
			K.WATER: {"play": covered(VIEW, '"shallow":')},
			K.DIRT: {"play": covered(VIEW, '"dirt":')},
			K.VOID: {"play": covered(VIEW, '"void":')},
			K.TALL_GRASS: {"play": covered(VIEW, '"tall_grass":')},
		},
	}


static func element_states() -> Dictionary:
	var S := Elemental.State
	var members: Array = S.values()
	members.erase(S.NONE)
	return {
		"name": "element states (Elemental.State)",
		"members": members,
		"label": _enum_label(S.keys()),
		"play_all": covered(VIEW, "GasRules.states_of"),
		"ai_all": covered(TACTICS, ".states_added"),
		"rows": {},
	}


# What a hand-off decides (#1365): both hosts ask TurnBoundary.start_turn, and each verdict is one the
# headless handler acts on. A new verdict has to say what the Play API does with it.
static func turn_starts() -> Dictionary:
	var S := TurnBoundary.Start
	return {
		"name": "turn-start verdicts (TurnBoundary.Start)",
		"members": S.values(),
		"label": _enum_label(S.keys()),
		"ai_all": never("the host asks the verdict before any AI turn starts; the AI plays only a PLAY"),
		"rows": {
			S.PLAY: {"play": covered(SESSION, "TurnBoundary.start_turn")},
			S.SKIP: {"play": covered(SESSION, "Start.SKIP")},
			S.OVER: {"play": covered(SESSION, 'while mission_tag() == "" and _is_ai_faction')},
		},
	}


# The board's stores, BoardSnapshot's fields (#1365): the headless loader restores them through the
# game's own door, so a new store is restored there for free -- and a hand copy beside it would show.
static func board_stores() -> Dictionary:
	return {
		"name": "board stores (BoardSnapshot fields)",
		"members": script_vars(BoardSnapshot.new()),
		"label": _string_label(),
		"play_all": covered(BUILDER, "BoardSnapshot.from_scenario(scenario).restore_into"),
		"ai_all": never("the AI reads the board the host restored, never a store of its own"),
		"rows": {},
	}


# A carving's empowered form (#695): every field reaches both columns through the one chooser, which
# answers the derived carving the delta lays over the base.
static func empowered_form_fields() -> Dictionary:
	return {
		"name": "empowered form fields (EmpoweredForm)",
		"members": script_vars(EmpoweredForm.new()),
		"label": _string_label(),
		"play_all": covered(SESSION, "Materia.fires"),
		"ai_all": covered(TACTICS, "Materia.fires"),
		"rows": {},
	}


# The sides (#1710): who fights whom is Team.is_enemy alone, so a side reaches both columns through it
# -- the Play API's handles and its threat reads, the AI's targets and its friends -- and a new side
# (or OTHER turning hostile) needs no row.
static func factions() -> Dictionary:
	var F := Team.Faction
	return {
		"name": "factions (Team.Faction)",
		"members": F.values(),
		"label": _enum_label(F.keys()),
		"play_all": covered(SESSION, "Team.is_enemy(Team.Faction.PLAYER, unit.get_faction())"),
		"ai_all": covered(TACTICS, "Team.is_enemy(leader.get_faction(), enemy.get_faction())"),
		"rows": {},
	}


# ---- the checks the two law suites share ------------------------------------------------------
# Each takes an optional axis list, so a suite can hand one a made-up axis and watch it fire. Empty
# means the real ledger.

static func _or_all(list: Array[Dictionary]) -> Array[Dictionary]:
	return axes() if list.is_empty() else list

# The text of one function in a source file: from its signature to the next top-level func.
static func function_body(path: String, signature: String) -> String:
	var text := FileAccess.get_file_as_string(path)
	var start := text.find(signature)
	if start < 0:
		return ""
	var stop := text.find("\nstatic func ", start + signature.length())
	var stop_inst := text.find("\nfunc ", start + signature.length())
	if stop < 0 or (stop_inst >= 0 and stop_inst < stop):
		stop = stop_inst
	return text.substr(start, stop - start) if stop >= 0 else text.substr(start)

# The script's own vars, by reflection -- what a new field on the resolver's records arrives as.
static func script_vars(object: Object) -> Array:
	var names: Array = []
	for prop: Dictionary in object.get_property_list():
		if int(prop["usage"]) & PROPERTY_USAGE_SCRIPT_VARIABLE:
			names.append(prop["name"])
	return names

# Every member with no stance for this column, named with where to declare it. The tripwire.
static func undeclared(column: String, list: Array[Dictionary] = []) -> Array[String]:
	var out: Array[String] = []
	for axis: Dictionary in _or_all(list):
		if axis.has(column + "_all"):
			continue
		var rows: Dictionary = axis["rows"]
		var label: Callable = axis["label"]
		for member: Variant in axis["members"]:
			var row: Dictionary = rows.get(member, {})
			if not row.has(column):
				out.append("%s: %s" % [axis["name"], label.call(member)])
	return out

# Rows naming a member the game no longer has, and rows restating a column the axis declares whole.
static func stale_rows(column: String, list: Array[Dictionary] = []) -> Array[String]:
	var out: Array[String] = []
	for axis: Dictionary in _or_all(list):
		var members: Array = axis["members"]
		var label: Callable = axis["label"]
		for member: Variant in axis["rows"]:
			var row: Dictionary = axis["rows"][member]
			if not members.has(member):
				out.append("%s: a row for '%s', which is no longer a member" % [axis["name"], label.call(member)])
			elif axis.has(column + "_all") and row.has(column):
				out.append("%s: %s restates the %s stance the axis declares for every member"
						% [axis["name"], label.call(member), column])
	return out

# Every stance this column states, axis-level ones included, as [where, stance] pairs.
static func stances(column: String, list: Array[Dictionary] = []) -> Array:
	var out: Array = []
	for axis: Dictionary in _or_all(list):
		if axis.has(column + "_all"):
			out.append(["%s (every member)" % axis["name"], axis[column + "_all"]])
		var label: Callable = axis["label"]
		for member: Variant in axis["rows"]:
			var row: Dictionary = axis["rows"][member]
			if row.has(column):
				out.append(["%s: %s" % [axis["name"], label.call(member)], row[column]])
	return out

# A claim that does not hold: a covered file missing its token, a gap with no issue, a never with no
# reason.
static func false_claims(column: String, list: Array[Dictionary] = []) -> Array[String]:
	var texts := {}
	var out: Array[String] = []
	for pair: Array in stances(column, list):
		var where: String = pair[0]
		var s: Dictionary = pair[1]
		match s["stance"]:
			Stance.COVERED:
				var file: String = s["file"]
				if not texts.has(file):
					texts[file] = FileAccess.get_file_as_string(file)
				var text: String = texts[file]
				if text.is_empty():
					out.append("%s: names %s, which could not be read" % [where, file])
				elif not text.contains(s["token"]):
					out.append("%s: claims %s handles it, and %s no longer contains %s"
							% [where, file.get_file(), file.get_file(), s["token"]])
			Stance.NEVER:
				if String(s["reason"]).strip_edges().is_empty():
					out.append("%s: a never with no reason" % where)
			Stance.GAP:
				if not RegEx.create_from_string("^#\\d+$").search(String(s["issue"])):
					out.append("%s: a gap must name the issue that owes it (#N), not '%s'" % [where, s["issue"]])
				if String(s["note"]).strip_edges().is_empty():
					out.append("%s: a gap with no note" % where)
	return out

# Axes that state no stance at all for this column, whole or per row: a rotted member source or a
# rows table nothing reads would leave every check above passing over nothing.
static func axes_stating_nothing(column: String) -> Array[String]:
	var out: Array[String] = []
	for axis: Dictionary in axes():
		if (axis["members"] as Array).is_empty():
			out.append("%s enumerates no members" % axis["name"])
		var one: Array[Dictionary] = [axis]
		if not (axis["members"] as Array).is_empty() and not axis.has(column + "_all") \
				and stances(column, one).is_empty():
			out.append("%s states no %s stance" % [axis["name"], column])
	return out

# Every gap this column declares, for a reader who wants the to-do list.
static func gaps(column: String, list: Array[Dictionary] = []) -> Array[String]:
	var out: Array[String] = []
	for pair: Array in stances(column, list):
		var s: Dictionary = pair[1]
		if s["stance"] == Stance.GAP:
			out.append("%s  %s: %s" % [s["issue"], pair[0], s["note"]])
	return out
