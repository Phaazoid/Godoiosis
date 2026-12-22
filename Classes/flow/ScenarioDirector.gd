class_name ScenarioDirector
extends Node

# Runs a scenario's authored script (#182): DialogBeats (independent "when X, say Y" moments over
# Dialogic timelines) and TutorialSteps (a sequential lesson whose active step renders as the
# mission HUD's instruction row). Built in game._build_collaborators with a back-ref (the
# DevController pattern).
#
# Seam rules: the board is the only authority on game state -- nothing here mirrors board facts
# into Dialogic's variable store. Triggers arrive as the board's own signals plus
# MissionController's fresh-start call. CONTENT lives on ScenarioManager
# (current_dialog_beats/current_tutorial_steps, the current_look_preset seam) and is read LIVE
# here, never copied (#397) -- so capture_scenario always sees the lesson, and disarming silences
# EXECUTION without destroying what Update needs to save. This node owns only execution state:
# armed, fired, pending, the step cursor, the turn count.
#
# One node runs both beats and steps ON PURPOSE: a step and a beat can answer the same event, so
# the order is pinned here -- step advances (HUD refreshes) then beats fire -- instead of racing
# between two listeners.

# Nothing is talking and nothing is queued to. Emitted on every timeline end that empties the queue,
# so a caller waiting on "the director has finished" needs no count of its own (#882: the pre-mission
# screen waits on it before showing itself). Deliberately not "the beat you asked for ended" -- a
# beat is one of several a trigger may fire, and Dialogic plays them one at a time.
signal went_quiet

var game   # the Game coordinator; set by game._build_collaborators()

var _fired: Dictionary = {}   # DialogBeat -> true; battle-scoped, cleared with the board
var _pending: Array[DialogicTimeline] = []   # triggered while another timeline was playing
var _dialog_active := false   # OUR in-flight latch: Dialogic.current_timeline is set a frame late
                              # (start() defers to the layout's ready), so same-frame beats need this
# The player's turns this armed battle, the opening one included (#1361). No other system owns this
# count; the round clock is not it -- a board can open on another faction's turn or restore rounds.
var _player_turn := 0
var _step_idx := 0      # index of the ACTIVE step; past the end = lesson done

# Content loads INERT and mission_started() arms it: apply_scenario's own spawn loop fires
# squad_created once per unit (spawn_unit's solo-squad invariant), and a loading board must
# never trip a lesson or a beat. A resume or watch-only boot simply never arms (#375).
var _armed := false


func _ready() -> void:
	game.turn_manager.turn_started.connect(_on_turn_started)
	game.squad_manager.squad_created.connect(_on_squad_created)
	game.squad_manager.squad_member_joined.connect(_on_squad_member_joined)
	game.unit_selected.connect(_on_unit_selected)
	Dialogic.timeline_ended.connect(_on_timeline_ended)


# What the HUD's instruction row shows; empty = no row. game.refresh_mission_status() reads
# this on every refresh -- the panel never reads the director directly (#134's contract).
func active_instruction() -> String:
	if not _armed or _step_idx >= _steps().size():
		return ""
	return _steps()[_step_idx].text


# BoardLint's gate for the authored-time checks (#397): true only once an ARMED battle has moved
# past its opening turn. Deliberately false on un-armed boards -- the dev-tools Load path never
# arms, and that is exactly the authoring session the lint exists for.
func past_opening_turn() -> bool:
	return _armed and _player_turn > 1


# Whether a timeline is playing or starting. Both halves: Dialogic sets current_timeline a frame
# late, so a beat started this frame shows only in _dialog_active. The playback skip asks it too
# (#545), since Space advances a dialog and must not also skip.
func is_talking() -> bool:
	return _dialog_active or Dialogic.current_timeline != null


# Fresh mission start (begin_mission / restart_mission -- the #220 door). Not board_loaded:
# that signal also fires on resume and dev rebuilds, which must never replay an intro.
func mission_started() -> void:
	_armed = true
	game.refresh_mission_status()   # the lesson's first instruction is up before anyone talks
	for beat: DialogBeat in _beats():
		if beat.trigger == DialogBeat.Trigger.MISSION_START:
			_fire(beat)
	# The opening turn is counted HERE: turn_started fires only from TurnManager.end_turn, never for
	# the turn a mission opens on (MissionLog.begin's shape). Every caller begins that turn next.
	if game.turn_manager.active_faction() == Team.Faction.PLAYER:
		_player_turn_began()


# The pre-mission phase opened (#882). Fires the briefing beats and answers whether anything will
# actually play, so MissionController knows whether to hold its screen back or show it at once.
#
# It deliberately does NOT arm. Arming belongs to the commit, where the battle begins: the phase
# spawns and squads units, and an armed director answers squad_created by firing SQUAD_FORMED beats
# and advancing the lesson -- the same reason deploy_roster runs before mission_started().
#
# The _pending half of the answer is load-bearing, not belt and braces. end_timeline is async, so a
# restart taken mid-dialog reaches here while the outgoing timeline is still ending and _fire QUEUES
# the briefing rather than starting it; reading _dialog_active alone would report "nothing to say",
# reveal the screen, and then play the briefing over it.
func pre_mission_started() -> bool:
	for beat: DialogBeat in _beats():
		if beat.trigger == DialogBeat.Trigger.PRE_MISSION_START:
			_fire(beat)
	return _dialog_active or not _pending.is_empty()


# The dev-tools preview (#982): play THIS timeline now, over whatever board is up, so an author
# can hear a line without walking a board to its trigger. A THIRD door beside mission_started and
# pre_mission_started, and the narrowest -- it plays one timeline and arms nothing.
#
# REFUSES rather than queues while anything is talking. _pending exists so a trigger's several
# beats play in turn; a preview is a thing the dev asked for NOW, and queueing one plays it after
# a beat they had stopped watching for, over a board that has moved on.
#
# Deliberately OUTSIDE the SHOW_DIALOG gate. That check is _fire's, and it is about a PLAYER who
# turned dialog off -- a dev pressing Play on a timeline has said what they want, and a preview
# that silently did nothing would read as the tool being broken. It never touches _fired either,
# so previewing a beat's timeline does not spend that beat.
func preview(timeline: DialogicTimeline) -> bool:
	if timeline == null or is_talking():
		return false
	_dialog_active = true
	_start(timeline)
	return true


# A campaign's interlude (#1730), between a cleared mission and the next: a FOURTH door, preview's
# sibling, that plays one timeline and arms nothing. Unlike preview it is the PLAYER's, so it honours
# the SHOW_DIALOG switch: false means nothing plays, and the caller must not wait for went_quiet.
# Queues behind anything still talking rather than refusing, since a cutscene skipped is lost.
func interlude(timeline: DialogicTimeline) -> bool:
	if timeline == null or not PlayerSettings.is_on(PlayerSettings.Setting.SHOW_DIALOG):
		return false
	if is_talking():
		_pending.append(timeline)
	else:
		_dialog_active = true
		_start(timeline)
	return true


# A resume (or watch-only boot) is not a fresh start. Silences EXECUTION only: the content stays
# on ScenarioManager, so a later capture_scenario still saves the lesson (#397).
func disarm() -> void:
	_armed = false
	# Pending is queued EXECUTION: a beat surviving here resurrects the moment the current
	# timeline ends (timeline_ended pops the queue) -- disarmed means nothing left to say.
	_pending.clear()
	game.refresh_mission_status()


# Board teardown (clear_board). Ends any running timeline so no dialog outlives its board.
func reset() -> void:
	_armed = false
	_fired.clear()
	_pending.clear()
	_player_turn = 0
	_step_idx = 0
	_dialog_active = false
	if Dialogic.current_timeline != null:
		Dialogic.end_timeline(true)   # un-awaited: nothing downstream depends on completion


# --- board events: the step advances FIRST, then beats fire (see header) ---

func _on_turn_started(faction: Team.Faction) -> void:
	if not _armed or faction != Team.Faction.PLAYER:
		return
	_player_turn_began()


func _player_turn_began() -> void:
	_player_turn += 1
	var step := _active_step()
	if step != null and step.done_when == DialogBeat.Trigger.TURN_START \
			and step.turn == _player_turn:
		_advance_step()
	for beat: DialogBeat in _beats():
		if beat.trigger == DialogBeat.Trigger.TURN_START and beat.turn == _player_turn:
			_fire(beat)


func _on_unit_selected(unit: Unit) -> void:
	if not _armed:
		return
	var step := _active_step()
	if step != null and step.done_when == DialogBeat.Trigger.UNIT_SELECTED \
			and _name_matches(step.unit_name, unit):
		_advance_step()
	for beat: DialogBeat in _beats():
		if beat.trigger == DialogBeat.Trigger.UNIT_SELECTED:
			_fire(beat)


func _on_squad_created(squad: Squad) -> void:
	if not _armed:
		return
	var leader: Unit = squad.get_leader()
	if leader == null or leader.get_faction() != Team.Faction.PLAYER:
		return
	var step := _active_step()
	if step != null and step.done_when == DialogBeat.Trigger.SQUAD_FORMED \
			and _name_matches(step.unit_name, leader):
		_advance_step()
	for beat: DialogBeat in _beats():
		if beat.trigger == DialogBeat.Trigger.SQUAD_FORMED:
			_fire(beat)


func _on_squad_member_joined(squad: Squad, _unit: Unit) -> void:
	if not _armed:
		return
	var leader: Unit = squad.get_leader()
	if leader == null or leader.get_faction() != Team.Faction.PLAYER:
		return
	var step := _active_step()
	if step != null and step.done_when == DialogBeat.Trigger.SQUAD_MEMBER_ADDED \
			and _name_matches(step.unit_name, leader) \
			and squad.get_members().size() >= step.squad_size:
		_advance_step()
	for beat: DialogBeat in _beats():
		if beat.trigger == DialogBeat.Trigger.SQUAD_MEMBER_ADDED:
			_fire(beat)


# --- content: ScenarioManager's stores, read live (#397) ---

func _beats() -> Array[DialogBeat]:
	return game.scenario_manager.current_dialog_beats


func _steps() -> Array[TutorialStep]:
	return game.scenario_manager.current_tutorial_steps


# --- steps ---

func _active_step() -> TutorialStep:
	if _step_idx >= _steps().size():
		return null
	return _steps()[_step_idx]


func _advance_step() -> void:
	_step_idx += 1
	game.refresh_mission_status()   # the write-point pattern (#134), not a signal
	# THEN the payoff voice (the pinned order: HUD first). _step_idx is also how many steps
	# are complete, which is exactly the 1-based index STEP_COMPLETED beats author against.
	for beat: DialogBeat in _beats():
		if beat.trigger == DialogBeat.Trigger.STEP_COMPLETED and beat.step == _step_idx:
			_fire(beat)


func _name_matches(wanted: String, unit: Unit) -> bool:
	if wanted == "":
		return true
	if unit.unit_data == null:
		return false
	return unit.unit_data.display_name == wanted


# --- beats ---

# Once per beat per battle. Dialogic plays one timeline at a time, so a beat landing mid-dialog
# queues -- the squad-payoff can arrive while the intro is still talking.
func _fire(beat: DialogBeat) -> void:
	if _fired.has(beat) or beat.timeline == null:
		return
	_fired[beat] = true
	# The #400 player switch: dialog off CONSUMES the beat without playing it -- a moment that
	# passed silently must not replay if the setting comes back mid-battle. Tutorial INSTRUCTIONS
	# are not dialog and never gate here; the #134 row carries the lesson alone then.
	if not PlayerSettings.is_on(PlayerSettings.Setting.SHOW_DIALOG):
		return
	if is_talking():
		_pending.append(beat.timeline)
	else:
		_dialog_active = true
		_start(beat.timeline)


func _on_timeline_ended() -> void:
	_dialog_active = false
	if not _pending.is_empty():
		_dialog_active = true
		_start(_pending.pop_front())
		return
	went_quiet.emit()


# WHERE the dialog MOUNTS -- handed over per timeline, because Dialogic FREES the layout on every
# end_timeline (end_behaviour 0) and rebuilds it on the next start, so there is no one-time place to
# declare it. Its own default is the TREE ROOT (create_layout falls back to dialogic.get_parent()),
# which is outside GameView and so outside #659's design space: the dialog was the one player-facing
# surface still drawing at design-resolution pixels while every panel around it scaled (#687).
#
# game.get_viewport(), never a path -- in the shipped tree that IS GameView, and in a suite whose
# board sits under the root it IS the root, so no existing dialog fixture changes. A sibling of Game
# rather than a child of it, so the Game freeze cannot reach it -- ModalLock pauses Dialogic instead
# (#1034). Its layer comes from UiLayers, which is where the whole stack is stated: over the HUD,
# under the wheel and every card. Set after load_style, which applies the style's own layer.
func _start(timeline: DialogicTimeline) -> void:
	if not Dialogic.Styles.has_active_layout_node():
		var host: Viewport = game.get_viewport()
		var layout := Dialogic.Styles.load_style("", host) as CanvasLayer
		if layout != null:
			layout.layer = UiLayers.LAYER_DIALOGUE
	Dialogic.start(timeline)
