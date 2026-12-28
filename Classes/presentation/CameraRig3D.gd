extends Node3D
class_name CameraRig3D

# The diorama camera rig (#203, camera pass #176 stage 4d): the camera contract made
# drivable, and shared verbatim by Battle3D and the look-dev scene.
#
# It was `Scenes/LookDev/look_dev_camera.gd` until #393 -- shipping code wearing the scratch
# scene's name, in the scratch scene's folder, with no class_name, while Battle3D.tscn loaded
# this exact script. Same move LookKnobs made out of dev/, for the same reason: where a thing
# was first prototyped is not where it belongs once the game runs it. It sits beside CameraPose,
# which exists only to feed pose() below.
#
# Yaw ORBITS FREELY (drag orbit_button) and rests wherever you leave it; Q/E step to
# the next 90-degree detent, i.e. one press realigns from any angle. That repeals the
# original snap-only contract (dev ruling 2026-08-14): the sprite-facing seam already
# judges against the LIVE camera basis, so nothing structural depended on a quantized
# resting yaw -- what the detents buy is the crisp axis-aligned pose on demand.
#
# orbit_button is a knob because the choice is a feel call: MIDDLE leaves right-click
# free to mean cancel on PRESS (its meaning everywhere else), while RIGHT matches the
# 3D-app instinct at the cost of deferring cancel to release. The rig tracks how far
# a gesture travelled so its host can tell a click from a drag either way. Rebinding it --
# or losing manual input -- mid-drag RELEASES the orbit, because the matching release event
# would otherwise never arrive and a stranded gesture kills pointing permanently (#231).
# pan_button (#1037) is the grab-the-world pan, read after orbit and released the same ways.
#
# frame() is the framing authority: only this node knows fov/aspect/pitch, so callers
# pass the volume they want seen and this solves the distance (Law #4 -- pass, don't
# look up). rebound() is its BOARD half, split out for #231 -- how far you may zoom out
# and pan, with the camera left exactly where it is. Painting a tile grows the board and
# must move the limits without moving the view, which is what the 2D twin
# (CameraController.refresh_bounds) has always done; frame() calls it for that half, so
# the two can never disagree. It also derives max_distance from that fit, so the fit can never be eaten
# by its own clamp -- which is exactly what shipped before it: a board span in CELLS
# was handed to set_zoom, which wants a camera DISTANCE, and clamped to 24 on boards
# needing 82. Its second volume is the SHOT/BOUNDS split (dev feel-check 2026-08-14:
# fitting the whole board opened the game unplayably far out): the first box is what
# to look at now, the second the box the view may never leave, which is what sets the
# zoom ceiling and the pan limit. One box means both, i.e. the original behaviour.
# pose() is frame()'s AUTHORED twin (#234) -- same bounds half, but the shot is given as a pose
# instead of solved from a volume, which is the only way an authored yaw can be expressed.
#
# align_to_detent() exists for the AI turn: an enemy phase plays out square-on however
# the player left the camera. It is the only realign the rig does not owe to a keypress.
#
# WHERE IT LOOKS is two channels summed, and `position` is DERIVED from them every frame (#520):
# _aim is the point on the board the rig sits over, _lift how far the torn-out diorama has risen
# under it (#521). Kept apart because they ease on different clocks -- board tracking under playback
# is HELD, since the 2D camera it mirrors already tweens its own travel and easing on top of an ease
# is lag, while the lift is the map-to-battle transition and is the one thing that pans. Nothing may
# write `position` directly; hold_at (the snap) and glide_to (the pan) are the doors, and a stray
# assignment is simply overwritten on the next frame rather than half-honoured.
#
# A THIRD addend joins them (#520 diff 2b): the FLOURISH, the impact shake plus the resting sway.
# It is summed last and is not one of the two above precisely because it is not where the camera
# LOOKS -- it is a displacement laid over that, so it sits outside pan_limit's clamp (a blow at the
# board's edge jolts as hard as one in the middle) and outside stash_view (the view handed back is
# the one the player left, never one caught mid-shake). It lives only while the view is BORROWED.
#
# glide_to exists because the dev's rule is that the camera never teleports (scratchpad, 2026-08-26:
# "the camera still has a few cases where it teleports - this should never happen, it should always
# be a pan"). Its scope is the BOARD -- his own narrowing, 2026-08-27: "that only applies while we're
# on the map", with the map-to-battle transition a declared exception that starts as a pan.
#
# DoF focus TRACKS the zoom (dev note, 2026-08-12: static distances made the blur
# swallow the board at close zoom): every frame the near/far focus distances are
# re-derived as offsets around the camera's live distance to the rig, so the focus
# band stays glued to the diorama. The band widths are the exports below; blur
# AMOUNT stays a hand-tuned knob on the camera's CameraAttributes.
#
# Past hold_look_from the look HOLDS (#1766): the band widens and the fog thins as the camera pulls
# back, so a mood tuned close up still reads zoomed out. _apply_distance_look is the one place both
# are worked out, and at that distance or closer it answers the mood's own numbers exactly.

# Feel knobs, every one (the tuning rule -- these were consts until 4d).
@export var yaw_step := 90.0
# There is NO zoom-in floor (dev, 2026-08-23, asked twice: "please remove it entirely"). It was
# min_distance, 6.0, and it was the whole of "I can't zoom in far enough to see what I'm brushing" --
# Ctrl+wheel had always handed notches back (battle3d's _handle_brush_zoom), they just hit this the
# instant they arrived. Lowering it to 1.0 first was not what he asked for and did not satisfy him.
#
# set_zoom still bounds from above only. What changed (#1280, dev 2026-10-09: "the camera control
# speeds should be uniform at all zoom levels") is the WHEEL: a notch closes a SHARE of the distance,
# so it gets as close as you like and never carries you through the ground. A caller handing set_zoom
# a distance directly still can. Pinned by test_zooming_in_has_no_floor_while_the_ceiling_still_holds.
@export var max_distance := 24.0   # frame() overwrites this from the board it fits
# What one wheel notch moves, as a SHARE of the distance (#1280): out multiplies by 1 + share, in
# divides by it. 0.107 is the old 1.5-unit step at the default zoom of 14.
@export var zoom_step_share := 0.107
# How fast WASD slides the view, in SCREENS per second -- never world units, which raced across the
# board up close and crawled zoomed out (#1280; #879's screens-not-cells law). 0.6 is the old 8 units
# a second at the default zoom of 14 on a 16:9 screen.
@export var pan_speed_screens := 0.6
@export var smoothing := 8.0
# How fast a GLIDE closes, in the same units as `smoothing` above -- which stays the YAW and ZOOM
# rate. Its own number because the two answer different questions: that one is how snappy the camera
# feels under your hand, this is how a shot TRAVELS when playback moves it. Shared by every pan (the
# view return, both recentres, R) AND by the tear-out lift, so the map-to-battle transition paces
# with them; the day the transition wants its own rate, this is the line that forks.
@export var glide_smoothing := 6.0
@export var orbit_button: MouseButton = MOUSE_BUTTON_RIGHT: set = _set_orbit_button
# Orbit is read first, so a button both name orbits -- which is how the tile brush borrows MIDDLE.
@export var pan_button: MouseButton = MOUSE_BUTTON_MIDDLE: set = _set_pan_button
# Stood down by a host that needs the wheel for something else (#285: the elevation brush paints
# at the wheel's level). Declarative, exactly like orbit_button above -- and it has to be a knob
# rather than the host consuming the event, because this rig is a CHILD of the host and therefore
# sees _unhandled_input FIRST: a set_input_as_handled() up there lands after the zoom (measured).
@export var wheel_zoom_enabled := true
@export var orbit_sensitivity := 0.25        # degrees of yaw AND pitch per pixel dragged
@export var orbit_click_slop_px := 4.0       # travel under this still counts as a click

# --- What the PLAYER scales these by (#394) -----------------------------------------------------
#
# The dev authors the numbers above; the player picks a STEP that multiplies them. Two different
# axes, so nothing here moves out of GameKnobs and Save-to-source is untouched -- a knob dragged on
# the Game tab still reaches the board, just scaled by whatever the player chose. That is the whole
# reason this is a multiplier rather than a move: no slider is ever inert.
#
# NORMAL IS ABSENT ON PURPOSE and falls through to 1.0 -- AIM_PALETTES' DEFAULT rule (#422). Writing
# it down as a factor would be a second answer to what "unchanged" means.
#
# PER SETTING, not one shared triple, and seeded identically so splitting them costs one number.
# `blend = 1 - exp(-smoothing * delta)` is nonlinear, so the step that feels right on smoothing is
# not the one that feels right on pan speed -- these are the dev's to tune apart in play.
#
# GLIDE_SMOOTHING IS DELIBERATELY NOT HERE. Its own declaration says why: it answers how a shot
# TRAVELS when playback moves the camera, which is direction rather than comfort, and welding it to
# the input-response row would hand the player a dial on the end of every Execute.
const SCALE_FACTORS := {
	PlayerSettings.Setting.CAMERA_PAN_SPEED: {
		PlayerSettings.Scale.SLOWER: 0.6,
		PlayerSettings.Scale.FASTER: 1.6,
	},
	PlayerSettings.Setting.MOUSE_SENSITIVITY: {
		PlayerSettings.Scale.SLOWER: 0.6,
		PlayerSettings.Scale.FASTER: 1.6,
	},
	PlayerSettings.Setting.CAMERA_SMOOTHING: {
		PlayerSettings.Scale.SLOWER: 0.6,
		PlayerSettings.Scale.FASTER: 1.6,
	},
}


# The authored value as the player has scaled it. One accessor per knob rather than a scale applied
# at each read: a read site that forgot to scale is invisible, and a missing accessor is a parse
# error. MOUSE SENSITIVITY drives TWO of them -- the drag and the wheel are one hand.
func effective_pan_speed() -> float:
	return pan_speed_screens * scale_of(PlayerSettings.Setting.CAMERA_PAN_SPEED)


func effective_orbit_sensitivity() -> float:
	return orbit_sensitivity * scale_of(PlayerSettings.Setting.MOUSE_SENSITIVITY)


func effective_zoom_step() -> float:
	return zoom_step_share * scale_of(PlayerSettings.Setting.MOUSE_SENSITIVITY)


func effective_smoothing() -> float:
	return smoothing * scale_of(PlayerSettings.Setting.CAMERA_SMOOTHING)


# Public so a test can state a ratio without naming a factor, and so the dev panel can say what a
# knob is being multiplied by. A table that has fallen behind its enum scales by 1.0 and says so:
# the camera answering the hand at its authored rate is legible, a camera that stopped is not.
static func scale_of(setting: PlayerSettings.Setting) -> float:
	var picked := PlayerSettings.choice_of(setting)
	if picked == PlayerSettings.Scale.NORMAL:
		return 1.0
	var row: Dictionary = SCALE_FACTORS.get(setting, {})
	if not row.has(picked):
		push_error("CameraRig3D: no scale factor for %s step %d -- using the authored value"
				% [PlayerSettings.Setting.keys()[setting], picked])
		return 1.0
	var factor: float = row[picked]
	return factor

# How far the player's own drag may tilt, in degrees below the horizon (#586). Handling rather than
# mood, so they are GameKnobs rows and not a Look preset's business -- the board authors where the
# camera STARTS (board_pitch_degrees below), these say how far a hand may take it from there.
#
# The steep end is where the HD-2D conceit gives out: a billboard seen from overhead is being looked
# at from the one angle its art is not drawn for. The shallow end is where you start seeing along the
# board rather than at it. Both are feel values -- tune them, do not reason about them.
@export var min_pitch_degrees := -80.0
@export var max_pitch_degrees := -20.0
# HOW FAR PAST THE BOARD PANNING MAY STRAY, IN SCREENS -- never in cells, and that unit IS the fix
# (dev, 2026-09-09: "the pan limit should be nowhere near that close to the board... the panning
# boundaries should never block the camera near or around the stage, at any close zoom").
#
# It was `pan_margin_cells := 4.0`, a wall five cells out once fit_margin_cells was added under it,
# and he hit it in play at a close zoom. A cell count is generous when you are zoomed out and
# useless when you are zoomed in, because what a player needs is headroom measured in SCREENFULS.
# Raising the number would only have moved where it is wrong.
#
# ONE SCREEN AT THE ZOOM CEILING. Measured there rather than at the live distance for two reasons,
# and the second is a hazard rather than a preference: the ceiling is the WIDEST screen a player can
# ever have, so a stray of one screen there is at least one screen at every closer zoom and more
# screens the further in you go -- which is exactly his "at any close zoom"; and the limit clamps the
# aim every frame, so a stray that tracked the LIVE zoom would shrink as you zoomed in and YANK the
# aim out from under you.
#
# It, fit_margin_cells and zoom_out_slack are read only by rebound(), so each re-runs it on the bounds
# it last fitted: without that, a drag moved no limit until the board next changed size (#1373).
@export var pan_stray_screens := 1.0: set = _set_pan_stray_screens

@export var fit_margin_cells := 1.0: set = _set_fit_margin_cells          # breathing room around a framed board
@export var zoom_out_slack := 1.0: set = _set_zoom_out_slack            # 1.0 = may not zoom out past the whole board

# Focus band offsets: in-focus from (distance - near) to (distance + far).
# Defaults reproduce the originally authored look at the default zoom of 14.
@export var focus_band_near := 5.0
@export var focus_band_far := 4.0

# The mood's fog (#1766), authored here for board_pitch_degrees' reason: the environment's own density
# is DERIVED from it every frame, so a knob naming that one would read, and save, a rescaled number.
@export var fog_density := 0.015

# How the look holds as the camera pulls back (#1766). One answer for every mood, so GameKnobs rows.
@export var hold_look_from := 14.0   # nothing changes at this distance or closer
@export var blur_fade := 0.5         # cells of sharp band gained per cell past it; 0 = the band never widens

# The fog's home, the host's to hand over (GasMirror's shape); null on a bare rig, which draws no fog.
var environment: Environment = null

# False while something else owns the camera -- an AI turn, a menu. Deliberately NOT
# set_process(false): the host still drives position, and the smoothing and DoF
# tracking in _process have to keep running under it.
@export var manual_input_enabled := true: set = _set_manual_input_enabled

# The zoom wheel has its own switch (#520), but since #602 round 4 battle3d writes it from
# manual_input_enabled (dev, 2026-08-29: "we control the camera, fully"): whoever owns where the
# camera looks owns how far out it sits, so playback and a menu both take the wheel.
@export var zoom_input_enabled := true

# Where playback frames from: the director's base distance, which battle3d._apply_shot re-applies
# on every STAGE, SPAN and WIDE shot (#602 round 4). Without it you watch a whole enemy turn at
# whatever zoom you happened to leave the last one at. The wheel is off under playback, so nothing
# zooms away from it until the camera is handed back.
@export var playback_distance := 11.0

# The board's AUTHORED pitch (#586) -- what a mood carries and what R returns to. It moved OFF the
# Pitch node's own `rotation_degrees:x`, which the Look knob used to address directly, because that
# property is now DERIVED: _process eases it every frame, and a knob naming a property the game
# writes back per frame is the slider that moves and silently reverts -- the one failure
# tests/dev/test_moods_tool.gd exists to refuse.
#
# So the split is the same one #520 drew for position (`_aim + _lift`): the BASELINE is authored and
# owned here, the live angle is derived from it plus whatever the player's hand has done. The setter
# re-seeds that live angle, which is what keeps the Moods slider honest -- drag it and the camera
# moves, rather than the value landing somewhere nothing reads.
@export var board_pitch_degrees := -40.0: set = _set_board_pitch_degrees

@onready var _pitch: Node3D = $Pitch
@onready var _camera: Camera3D = $Pitch/Camera
@onready var _attributes: CameraAttributesPractical = _camera.attributes as CameraAttributesPractical

var _target_yaw_degrees := 0.0
var _target_distance := 14.0
# The live pitch the player's drag writes and _process eases the Pitch node onto (#586). Seeded from
# board_pitch_degrees and put back there by R -- so a tilt is a DEVIATION from what the board
# authored, never a replacement for it. Third eased channel, beside the yaw and the distance.
var _target_pitch_degrees := -40.0
# The LIVE angle, and the rig's OWN -- never read back off the Pitch node, which is a pure output.
# See _process for why that read is what stopped this channel settling.
var _pitch_degrees := -40.0
# The position channels (see the header): where the rig looks NOW and where it is heading, the same
# pair for the diorama's rise, and since #602 the same pair again for a fall. `position` is their
# sum -- with the flourish below -- and nothing else.
var _aim := Vector3.ZERO
var _target_aim := Vector3.ZERO
var _lift := Vector3.ZERO
var _target_lift := Vector3.ZERO
# ...and the DROP, how far below the board plane the shot has gone to ride a falling body down
# (#602). A fourth channel rather than a second use of the lift above, because that one is per-CELL
# staging -- a GridMap's node transform -- and a falling unit is not a cell and does not live in
# that lattice. Sharing one addend would have the tear-out and a fall fighting over it in exactly
# the case this exists for: somebody shoved into a void during a staged fight.
#
# A scalar, not a Vector3, and the sign is DOWN: a fall has one axis and naming it in world Y here
# means no caller can express a sideways one by accident.
var _drop := 0.0
var _target_drop := 0.0
var _home_position := Vector3.ZERO
var _home_yaw_degrees := 0.0
var _scene_yaw_degrees := 0.0   # as the scene authored it; what face_scene_yaw goes back to
var _home_distance := 14.0

# The view playback BORROWED, put back when it gives the camera up (dev, 2026-08-26: "the camera
# should return home after a pass, and after the enemy turn"). NOT _home_* above, which is the
# OPENING SHOT and what R restores -- two different questions: home is where the BOARD starts,
# this is where the PLAYER was standing. Declared side by side per Law #4.
var _borrowed_position := Vector3.ZERO
var _borrowed_yaw_degrees := 0.0
var _borrowed_distance := 0.0
var _borrowed_pitch_degrees := 0.0
var _view_borrowed := false

# What a DIRECTED shot is measured from (#520): the detent align_to_detent squared playback up to.
# A third yaw beside the two above, and a third question -- _home_ is where the BOARD starts,
# _borrowed_ where the PLAYER was standing, and this is where THIS PASS started.
var _squared_up_yaw := 0.0

# The FLOURISH: a third position addend beside _aim and _lift (#520 diff 2b), and the same law --
# `position` is the sum and nothing writes it directly. Kept apart from the other two because these
# are not WHERE THE CAMERA LOOKS but a displacement laid over it, which has two consequences worth
# stating: they are summed AFTER pan_limit's clamp, so a blow at the board's edge jolts exactly as
# hard as one in the middle, and they are never stashed, so the view the player gets back is the one
# they left rather than one caught mid-shake.
var _shake_amplitude := 0.0
var _shake_elapsed := 0.0
var _sway_elapsed := 0.0
# How far the director has pushed the camera IN for the beat now playing (#520 diff 2c), in world
# units of distance. The flourish's shape on the ZOOM axis, and an ADDEND so it never assigns over
# the base distance: _apply_shot's under playback (#602 round 4), the player's again once the view
# is handed back. Re-solved from the published emphasis every frame, so the mirror's poll is
# idempotent and there is nothing to unwind when the beat ends.
var _dolly := 0.0
# WHICH PACING PROFILE the beat now playing runs under (#647), mirrored from
# CameraController.beat_profile by the same per-frame poll that feeds the aim, the angle and the
# weight. Every flourish channel scales through it -- the sway, the push-in and the directed yaw's
# strength -- which is how COMBAT_ONLY reaches a rig that has no beat in hand.
#
# MIRRORED, never authored (Law #2): playback decides, this only spends the answer. BOARD is the
# resting value, so the look-dev scene -- which no pass ever drives -- flourishes at whatever the
# BOARD knobs say, i.e. nothing until they are dialled up.
var beat_profile: Pacing.Profile = Pacing.Profile.BOARD
# Empty = unbounded (the look-dev scene never frames, so it keeps free roam).
var pan_limit := Rect2()

# How far along a ray the GROUND is: (origin: Vector3, direction: Vector3) -> float, INF on a miss.
# The host's to supply (#1280), because only the host can see the board; empty means the pivot is
# never re-seated, which is the look-dev scene and every case that does not set one.
var ground_probe := Callable()

var _orbiting := false
var _orbit_travel_px := 0.0
# This gesture's press reached the rig and its release has not. Separate from _orbiting, which
# release_orbit() clears while the physical press is still down.
var _press_held := false
# A pan_button press reached the rig and its release has not.
var _drag_panning := false
# A WASD key was held last frame -- so the pivot re-seats once when a hold STARTS, not every frame of
# it, or the speed would jump each time the centre of the screen crossed a tower (#1280).
var _key_panning := false

# The camera's black box (#669), dumped into report.md beside the View line. It lives HERE rather
# than on the host because the rig is the one place every channel is readable at once -- so a trace
# entry can never disagree with another about what the camera was doing. battle3d writes its own
# named moments through note_event() below, against this same snapshot.
var trace := CameraTrace.new()


func _ready() -> void:
	_target_yaw_degrees = rotation_degrees.y
	_target_distance = _camera.position.z
	# The EXPORT is the owner now (#586), not the Pitch node's own rotation -- so the node is written
	# from it here rather than read into it. The two agree in every shipped scene; if they ever
	# disagree, the one a mood can address is the one that should win.
	_target_pitch_degrees = board_pitch_degrees
	_pitch_degrees = board_pitch_degrees
	_pitch.rotation_degrees.x = board_pitch_degrees
	# Whatever the scene authored is where the rig already IS, so both channels start there rather
	# than gliding in from the origin on the first frame.
	_aim = position
	_target_aim = position
	_home_position = position
	_home_yaw_degrees = _target_yaw_degrees
	_scene_yaw_degrees = _target_yaw_degrees
	_home_distance = _target_distance


func _unhandled_input(event: InputEvent) -> void:
	# ABOVE the manual gate, on its own switch, zoom_input_enabled (#520) -- though battle3d drives
	# both from one predicate since #602 round 4, so playback takes the wheel too. wheel_zoom_enabled
	# stays the separate question of whether the WHEEL is this rig's to read at all (#285 hands it away).
	var notch := event as InputEventMouseButton
	if notch != null and notch.pressed and zoom_input_enabled and wheel_zoom_enabled:
		if notch.button_index == MOUSE_BUTTON_WHEEL_UP:
			zoom_by(-1)
			return
		elif notch.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			zoom_by(1)
			return

	if not manual_input_enabled:
		return

	var button := event as InputEventMouseButton
	if button != null and button.button_index == orbit_button:
		_orbiting = button.pressed
		if button.pressed:
			_orbit_travel_px = 0.0
			# So the drag turns and tilts around what is at the centre of the screen (#1280).
			_reseat_pivot()
		elif not _press_held:
			# A release whose press never reached us (#1081): a UI surface ate the press and freed
			# itself on it -- the action ring backing out of its last level -- so nothing was left
			# to eat the release. That gesture was not ours, so it is never a click.
			_orbit_travel_px = INF
		_press_held = button.pressed
		return

	if _orbiting:
		var drag := event as InputEventMouseMotion
		if drag != null:
			_orbit_travel_px += drag.relative.length()
			# ONE read for BOTH axes (#394). Turning and tilting are two halves of one drag, so a
			# player's sensitivity has to reach them by the same number as well as be authored as
			# one -- scaling only one of them is precisely the diagonal-drag curve the declaration
			# above warns about, and it is invisible in a straight drag.
			var sensitivity := effective_orbit_sensitivity()
			_target_yaw_degrees -= drag.relative.x * sensitivity
			# The same drag's OTHER axis, which this branch used to throw away (#586, dev: "I don't
			# see the harm in letting the player drag up/down too"). Grab-the-world in both, so
			# dragging DOWN pulls the far edge down and the camera looks further down with it.
			#
			# Clamped on the TARGET rather than after easing: a target parked past the limit would
			# drag the angle back out to it on every frame it eased in -- the same reasoning the
			# pan_limit clamp states for the aim.
			_target_pitch_degrees = clampf(_target_pitch_degrees - drag.relative.y * sensitivity,
					min_pitch_degrees, max_pitch_degrees)
			return

	# Below the orbit branch on purpose: when both knobs name one button, that button orbits.
	if button != null and button.button_index == pan_button:
		_drag_panning = button.pressed
		if button.pressed:
			_reseat_pivot()   # the grab is sized off the distance, so it must be the ground's
		return

	if _drag_panning:
		var slide := event as InputEventMouseMotion
		if slide != null:
			# From the live aim, not a glide's destination: the grab holds what is on screen.
			hold_at(_aim + _grab_offset(slide.relative))
			return

	var key := event as InputEventKey
	if key != null and key.pressed and not key.echo:
		match key.physical_keycode:
			KEY_Q:
				_reseat_pivot()
				_target_yaw_degrees = _next_detent(1)
			KEY_E:
				_reseat_pivot()
				_target_yaw_degrees = _next_detent(-1)
			KEY_R:
				# A PAN since #520, like the other three that used to cut. Yaw and distance were
				# already eased, so this is what makes all three axes of "back to the opening
				# shot" one movement instead of a jump with a lerp bolted to it.
				glide_to(_home_position)
				_target_yaw_degrees = _home_yaw_degrees
				_target_distance = _home_distance
				# ...and the tilt, to the BOARD's angle rather than a _home_ of its own (#586): pitch
				# is authored by the mood, so the board already says what "the opening shot" means
				# here and a second copy would only drift from it. R is the ONLY leveller -- Q/E
				# stays a yaw realign, so a tilt survives turning the board to look at the other
				# side of what you tilted for (dev, 2026-08-27).
				_target_pitch_degrees = board_pitch_degrees


# One notch of zoom. Public so a host that has taken the wheel away can still hand a MODIFIED
# notch back (#285's Ctrl+wheel) without reaching into _target_distance or re-spelling the step.
#
# A notch scales the distance to the ground at the centre of the screen (#1280), so it is the same
# share of the view at every zoom and never carries the camera through what it is looking at. A
# distance already at or past the pivot (one that could not be re-seated) steps instead, scaled by
# the rate distance, so it still moves the way the wheel turned.
func zoom_by(notches: int) -> void:
	_reseat_pivot()
	var factor := pow(1.0 + effective_zoom_step(), notches)
	if _target_distance > 0.0:
		set_zoom(_target_distance * factor)
	else:
		set_zoom(_target_distance + _rate_distance(_target_distance) * (factor - 1.0))


# The distance every hand rate scales by (#1280): how far the camera sits from its pivot, which a
# re-seat has made the distance to the ground. The floor is NOT a zoom floor -- it only stops a rate
# collapsing to nothing at a distance of zero, which only a pivot that could not be re-seated meets.
const MIN_RATE_DISTANCE := 0.1

static func _rate_distance(distance: float) -> float:
	return maxf(absf(distance), MIN_RATE_DISTANCE)


# Slide the pivot along the view line onto the ground at the centre of the screen, leaving the camera
# exactly where it is (#1280). The camera turns around and zooms toward its pivot, and the opening
# shot seats that at the top of the board's tallest column -- so on a tall board, zoomed in, the pivot
# sat behind the camera and an orbit swung it sideways on a boom. Only the player's hand calls this.
#
# Skipped, leaving the pivot where it was, wherever the move would show: no ground on the line, ground
# behind the lens, a distance past the zoom ceiling (the next notch out would clamp and lurch in), or
# an aim off the pan limit (the clamp would yank it).
const RESEAT_EPSILON := 0.01

func _reseat_pivot() -> void:
	if not ground_probe.is_valid():
		return
	var lens := _camera.global_transform
	var forward := -lens.basis.z.normalized()
	var depth: float = ground_probe.call(lens.origin, forward)
	if not is_finite(depth) or depth <= 0.0:
		return
	var shift := depth - _camera.position.z
	if absf(shift) < RESEAT_EPSILON or _target_distance + shift > max_distance:
		return
	var aim := _aim + forward * shift
	var target := _target_aim + forward * shift
	if pan_limit.has_area() and not (pan_limit.has_point(Vector2(aim.x, aim.z))
			and pan_limit.has_point(Vector2(target.x, target.z))):
		return
	_aim = aim
	_target_aim = target
	_camera.position.z += shift
	_target_distance += shift
	_apply_position()
	note_event("pivot -> ground %+.1f" % shift)


# The aim's move for one frame of a WASD hold, `direction` in screen axes (x = right, y = toward the
# camera): pan_speed_screens screenfuls a second of whatever the camera is looking at (#1280).
func _key_pan(direction: Vector2, delta: float) -> Vector3:
	var step := effective_pan_speed() * screen_span(_rate_distance(_camera.position.z)) * delta
	return _on_ground(direction.normalized() * step)


# The next detent in `direction`. From an exact detent this is the old `+= yaw_step`
# bit-for-bit; from anywhere else it realigns, which is the whole point of Q/E now.
func _next_detent(direction: int) -> float:
	var steps := _target_yaw_degrees / yaw_step
	if direction > 0:
		return (floorf(steps) + 1.0) * yaw_step
	return (ceilf(steps) - 1.0) * yaw_step


# The aim's move for a pan drag of `relative` pixels, sized so the ground under the pointer follows
# the hand -- 1:1 by construction, so the player's CAMERA_PAN_SPEED step deliberately does not apply.
func _grab_offset(relative: Vector2) -> Vector3:
	var height := _camera.get_viewport().get_visible_rect().size.y
	var proj := _camera.get_camera_projection()
	if height <= 0.0 or proj.y.y <= 0.0:
		return Vector3.ZERO
	# The rate distance, not the raw one: past the pivot the raw distance is negative and ran the drag
	# backwards (#1280). The press re-seated the pivot, so this is the distance to the ground.
	var per_pixel := 2.0 * _rate_distance(_camera.position.z) / (proj.y.y * height)
	# A pitched camera sees ground recede as well as rise, so a forward drag spans 1/sin(pitch) more.
	var along := per_pixel / maxf(absf(sin(deg_to_rad(_pitch_degrees))), 0.05)
	return _on_ground(Vector2(-relative.x * per_pixel, -relative.y * along))


# A screen-plane pan (x = right, y = toward the camera) as a ground offset under the rig's yaw.
# Both pans ask this, so they cannot disagree about which way is "right".
func _on_ground(pan: Vector2) -> Vector3:
	return Vector3(pan.x, 0.0, pan.y).rotated(Vector3.UP, deg_to_rad(rotation_degrees.y))


func is_orbiting() -> bool:
	return _orbiting


# Did the gesture that just ended stay inside the click slop? Only meaningful to a
# host that shares orbit_button with a click verb (Battle3D's right-click cancel). A
# release the rig never saw pressed answers false.
func last_gesture_was_click() -> bool:
	return _orbit_travel_px <= orbit_click_slop_px


# End an orbit gesture that will never get its own release event. _orbit_travel_px
# deliberately SURVIVES: the physical release is still coming, last_gesture_was_click()
# reads this on it, and zeroing here would report an abandoned drag as a click — firing a
# spurious cancel at whatever the pointer had wandered onto.
func release_orbit() -> void:
	_orbiting = false


# Rebinding mid-drag strands _orbiting TRUE for ever: the release arrives on the OLD button
# and never matches, so every later motion becomes yaw and is_orbiting() refuses pointing
# permanently. #231 makes this a live path rather than a hypothesis — the tile brush takes
# RIGHT while armed and hands orbit to MIDDLE, on a knob the host rewrites as the brush arms
# and disarms. Guarding at the property rather than that one caller also catches the
# inspector, which is where a feel call on this knob actually gets made.
func _set_orbit_button(value: MouseButton) -> void:
	if value == orbit_button:
		return
	orbit_button = value
	release_orbit()
	# ...and a live pan on that button, whose release the orbit branch would now eat.
	if value == pan_button:
		_drag_panning = false


# The pan's twin of the strand above: its release would arrive on the old button.
func _set_pan_button(value: MouseButton) -> void:
	if value == pan_button:
		return
	pan_button = value
	_drag_panning = false


# Same strand, second trigger: something else taking the camera (an AI turn, a menu, a modal
# freeze) while the player is mid-drag. MUST early-out on an unchanged write — battle3d._process assigns
# this EVERY frame, and an unguarded release would cancel a live orbit sixty times a second.
func _set_manual_input_enabled(value: bool) -> void:
	if value == manual_input_enabled:
		return
	manual_input_enabled = value
	if not value:
		release_orbit()
		_drag_panning = false


# Re-seeds the live tilt, which is the whole reason this is a setter (#586). A mood applying its
# authored pitch, or the Moods slider moving under a dev's hand, has to MOVE THE CAMERA -- a baseline
# that only took effect on the next R would be a knob writing somewhere nothing reads, which is the
# no-placebo law's failure with the revert running slowly instead of instantly.
#
# It therefore also discards a player's tilt, and that is right at both call sites: applying a look is
# a board arriving, and a dev dragging the slider is asking to see THIS angle.
func _set_board_pitch_degrees(value: float) -> void:
	board_pitch_degrees = value
	_target_pitch_degrees = value
	_pitch_degrees = value
	# SNAPPED, not eased -- frame()'s "hold_at, not glide_to" reasoning, and for its exact reason:
	# pitch is part of the camera's basis, so a rig still lerping toward a newly applied mood
	# unprojects at one angle and picks at another, and every screen-space read taken on the way in
	# desyncs. A mood arriving is a board arriving. The player's own drag still eases, in _process.
	#
	# Guarded because an @export setter can fire while the scene is still being built, before
	# @onready has resolved anything; _ready writes the node itself for that first pass.
	if _pitch != null:
		_pitch.rotation_degrees.x = value


func set_zoom(distance: float) -> void:
	var before := _target_distance
	_target_distance = minf(distance, max_distance)
	# The ONE distance door -- widen_to_fit, frame, pose, restore_view and the wheel all arrive
	# here -- so tracing it catches every zoom whatever asked for it (#669). Only a zoom that
	# actually MOVES the target is a moment: battle3d re-asserts the playback distance on several
	# edges, and a row saying "11.0 -> 11.0" is noise standing where a cause should be.
	if not is_equal_approx(before, _target_distance):
		note_event("zoom -> %.1f" % _target_distance)


# Widen the DISTANCE alone until `volume` fits, leaving the aim, the yaw and the opening shot exactly
# where they are (#520). frame() cannot serve this: it re-aims, adopts _home_* and drops the borrowed
# view -- all three wrong inside a pass, the last of them fatal, which is the same reason a directed
# shot is aim_along rather than pose().
#
# WIDENS ONLY, never narrows. The ask is "show both their start and end position in the initial shot"
# (dev, scratchpad 2026-08-26), and a short hop already has both ends in frame at the playback
# distance -- pulling IN to fit one would answer a question nobody asked. set_zoom is the door, so the
# board's own ceiling still clamps it and a span too big to fit simply frames as much as it can,
# which is the ticket's own "should be doable unless super zoomed in".
func widen_to_fit(volume: AABB) -> void:
	var distance := _fit_distance(volume.grow(fit_margin_cells))
	if distance <= 0.0:
		return   # no valid projection yet -- the caller keeps what it has, as everywhere else here
	set_zoom(maxf(_target_distance, distance))


# --- Where the rig looks (#520) ---------------------------------------------------------------

# Move the aim OUTRIGHT: the snap. Every writer that already has the camera where it wants it comes
# through here -- WASD (a held key is already continuous, so easing it would only put lag between the
# press and the board moving), frame()/pose() (a rig still lerping unprojects at one distance and
# picks at another, desyncing every screen-space read on the way in), the playback mirror, whose
# 2D twin is already tweening the travel it reports, and the grab pan (#1037), which an ease would
# slip out from under the hand.
func hold_at(aim: Vector3) -> void:
	_target_aim = aim
	_aim = aim
	_apply_position()


# ...and the PAN: the target moves and _process closes the gap. The four places the camera used to
# teleport are its whole caller list -- the pass-end view return, both recentres (SPACE and the game's
# view_focus_requested, #471), and R.
func glide_to(aim: Vector3) -> void:
	_target_aim = aim


# How far the ground under the rig has been torn out of the board (#521). POLLED rather than latched,
# with the staging's own offset, so the camera rides the diorama up and settles back down with it and
# a tear-out that clears mid-pass needs nobody to remember to undo this.
func lift_to(lift: Vector3) -> void:
	_target_lift = lift


# ...and the CUT: land the lift channel on its target now (#602 round 7). Called by the mirror
# only while a transition declares its drive a cut -- the flash is at full white for exactly this
# frame, and the ease would still be smearing a 40-unit teleport across the fade that reveals it.
func cut_lift() -> void:
	# Only a cut that actually LANDS something is a moment (#669): the mirror calls this every
	# frame the transition declares a cut, and its own header says it is idempotent past the first
	# -- so an unguarded note would write the flood the heartbeat's rate limit exists to prevent,
	# and it would write it under a name that claims a teleport happened sixty times.
	var moved := not _lift.is_equal_approx(_target_lift)
	_lift = _target_lift
	_apply_position()
	if moved:
		note_event("lift CUT to %.1f" % _target_lift.y)


# ...and how far the body the shot is following has fallen below the board (#602). POLLED like the
# lift above and for the same reason: the fall ends by publishing zero, so a unit that dies at the
# bottom of a plummet -- taking the fact with it -- leaves nothing to remember to undo.
func drop_to(depth: float) -> void:
	_target_drop = depth


# ...and how far down it actually IS, which is a different question from how far it was told to go:
# the climb back is eased, so this is still positive for a second or two after the fall published
# zero. Playback waits on it before dropping the tiles home (#602 round 2) -- the LIVE value, since
# a target-based answer would say "home" while the shot was still deep in a pit.
func drop_depth() -> float:
	return _drop


# The ONE place the node's position is written. All four channels, summed -- see the header.
func _apply_position() -> void:
	position = _aim + _lift + Vector3(0.0, -_drop, 0.0) + flourish()


# The shake and the sway, summed, and ZERO unless playback has BORROWED the view. That flag is the
# gate because it already answers exactly this question for all three claimants -- a player pass, an
# AI turn and the burn phase each stash on the way in and restore on the way out -- and because the
# look-dev scene never stashes, so it never flourishes. A sway under the player's own hand is motion
# sickness rather than mood, and a jolt surviving the release would ride into the view just handed
# back.
func flourish() -> Vector3:
	if not _view_borrowed:
		return Vector3.ZERO
	var lift := shake_offset(_shake_amplitude, _shake_elapsed) \
			+ sway_offset(Pacing.sway_of(beat_profile), _sway_elapsed)
	return Vector3(0.0, lift, 0.0)


# A damped oscillation, and PURE -- deterministic in its two arguments, so one blow reads the same
# every time it is replayed (Law #1: a curve over time, never a noise roll) and a case can pin the
# shape with no scene at all. WORLD Y only, no camera basis: a vertical jolt is the GBA-era hit this
# is being mocked against, it cannot fight pan_limit (which bounds X and Z), and it needs no
# re-derivation when the yaw turns under it.
static func shake_offset(amplitude: float, elapsed: float) -> float:
	if amplitude <= 0.0:
		return 0.0
	return amplitude * exp(-Pacing.SHAKE_DECAY * elapsed) * sin(Pacing.SHAKE_FREQUENCY * elapsed)


# ...and the resting drift, pure the same way. TWO sines at an irrational ratio, so the bob never
# repeats itself into a metronome -- still a curve over time, still no roll.
static func sway_offset(strength: float, elapsed: float) -> float:
	if strength <= 0.0:
		return 0.0
	var bob := sin(Pacing.SWAY_SPEED * elapsed) + 0.5 * sin(Pacing.SWAY_SPEED * 1.618 * elapsed)
	return Pacing.SWAY_AMPLITUDE * strength * bob / 1.5


# How far below the AIM a world point can fall before it leaves the bottom of the frame (#602
# round 6), in world units. Pure, because the projection is three numbers and a test should not
# need a viewport. The screen edge subtends fov/2 around the view axis; a vertical drop of d below
# the aim presents d*cos(pitch) perpendicular to that axis AND recedes d*sin(pitch) along it, so
# the edge is where d*cos(p) / (D + d*sin(p)) = tan(fov/2), i.e. d = D*tan(h) / (cos p - sin p *
# tan h). THE RECESSION TERM IS NOT OPTIONAL: round 5 shipped d = D*tan(h)/cos(p) -- ~30% shallow
# at this game's numbers -- and the death bar assembled just inside the frame it was meant to be
# under. At pitch + fov/2 >= 90 a plumb line never exits the frame bottom; the denominator floor
# keeps the answer finite there rather than meaningless.
static func frame_drop(distance: float, fov_degrees: float, pitch_degrees: float) -> float:
	var half := deg_to_rad(fov_degrees * 0.5)
	var pitch := absf(deg_to_rad(pitch_degrees))
	var denom := cos(pitch) - sin(pitch) * tan(half)
	if denom < 0.05:
		denom = 0.05
	return distance * tan(half) / denom


# WHEN a frame query is asked about (#670). The rig's channels ease, so "where is the frame's
# edge" has two honest answers and the difference between them is the whole of #602 round 8:
#
#   LIVE    -- where the edge is this instant, off the current channel values.
#   SETTLED -- where it will be once every ease ARRIVES, off the targets. This is the DEEPEST the
#              frame's bottom can reach from here: the lift and the drop only approach their
#              targets and the dolly only moves the camera CLOSER, i.e. shallower. An anchor
#              measured off LIVE can therefore be descended onto by a channel still settling --
#              a body can die mid-ease, which is exactly what round 8 shipped wrong.
#
# An axis, not two functions. It was two until #670, and they were the same composition written
# twice; a second edge (top, left, right) would have doubled again.
enum When { LIVE, SETTLED }


# The world y of the frame's bottom edge (#602 round 6, given its WHEN axis by #670).
#
# ONE composition, with `when` choosing the TERMS rather than picking between two copies of the
# arithmetic -- which is the point of the collapse, since the recession term below is the part
# nobody re-derives correctly (round 5 shipped it missing and ran ~30% shallow).
#
# The aim is shared by both answers deliberately: it is HELD under playback, so it has no target
# to differ from. The live distance is the camera's own z, which _process eases toward
# _dollied_distance(), so the dolly is already IN it and needs no term of its own. The flourish is
# excluded from both -- a shake is transient and bounded well inside any margin a caller sets, and
# excluding it on one side only would make the pair disagree for a reason that is not settling.
#
# NOT the answer to "is this point on camera" in general: for the LIVE pose the engine already has
# that exactly (`Camera3D.is_position_in_frustum`), and what it structurally cannot answer is the
# SETTLED one, since it can only see where the camera IS. See the #670 note in visual-clarity.md
# before building a general query here -- and note `_fit_distance` is a different question again
# (it RE-AIMS, answering how far back to sit to contain a box).
func frame_floor(when: When) -> float:
	var settled := when == When.SETTLED
	var lift: float = _target_lift.y if settled else _lift.y
	var drop: float = _target_drop if settled else _drop
	var distance: float = _target_distance if settled else _camera.position.z
	return _aim.y + lift - drop - frame_drop(distance, _camera.fov, _pitch_degrees)


# --- The camera trace (#669) -------------------------------------------------------------------

# Every channel at once, and the ONE composer of that snapshot: the rig's own doors, the heartbeat
# in _process and battle3d's named moments all record through here, so no two entries in a trace
# can disagree about what the camera was doing (Law #4).
#
# The three EASED channels carry live AND target, because the gap between them is the whole of what
# rounds 7 and 8 were about. Everything else is a single value. Engine.time_scale rides along
# because a frozen clock presents as a stuck camera and cost a round-6 session to tell apart.
func _trace_channels() -> Dictionary:
	return {
		"aim": Vector2(_target_aim.x, _target_aim.z),
		"lift": _lift.y, "lift_target": _target_lift.y,
		"drop": _drop, "drop_target": _target_drop,
		"dist": _camera.position.z, "dist_target": _target_distance,
		"dolly": _dolly,
		"yaw": _target_yaw_degrees,
		"pitch": _pitch_degrees,
		"borrowed": _view_borrowed,
		"tscale": Engine.time_scale,
	}


# A named moment. The doors below call it for their own causes; battle3d calls it for the holds it
# alone can see (the playback lock, the death show, which unit the shot is trained on).
func note_event(event: String) -> void:
	trace.note(event, _trace_channels(), Time.get_ticks_msec())


# How the drop channel closes on its target, and pure the same way -- ASYMMETRIC, which is the whole
# of the cliff follow (#602).
#
# DOWN LANDS IMMEDIATELY: the camera is chasing a body in free fall at eight cells a second, and any
# easing at all is lag, which drops it out of the bottom of the frame -- the exact thing the ticket
# exists to stop. UP is eased, because the climb back is nobody's animation but the camera's own and
# wants to be a shot; it is also what leaves the camera still deep in the pit while the death jolt
# and the down-beat's linger play out over it.
#
# The channel runs NEGATIVE since round 4 -- a followed body standing ABOVE the shot's base aims
# the camera up at it -- and the whole negative range is EASED both ways: the snap exists to glue
# the shot to a body in free FALL, and below zero there is no fall, only a re-frame, which wants to
# be a glide. The one kink this buys is a ride that crosses zero mid-fall switching from ease to
# snap as it does; declared rather than smoothed, because a second rate would be a second answer.
#
# `blend` rather than a delta so the caller owns the headless escape, exactly as the aim's does.
static func recovered(current: float, target: float, blend: float) -> float:
	if target >= current and current >= 0.0:
		return target
	return lerpf(current, target, blend)


# The impact door. STRONGEST WINS, measured against what is LEFT of a jolt in flight rather than
# against what it started at -- the holds' own rule ("the loudest single one wins, by value"),
# applied to an impulse. Summing would make a three-victim volley hit three times as hard as a duel,
# which is the opposite of "one blast is one moment".
func shake(amplitude: float) -> void:
	if amplitude <= _live_shake_amplitude():
		return
	_shake_amplitude = amplitude
	_shake_elapsed = 0.0
	# Below the strongest-wins early-out, so a traced shake is a jolt that actually LANDED rather
	# than one a bigger jolt swallowed (#669).
	note_event("shake %.2f" % amplitude)


# The director's push-in for the beat now playing (#520 diff 2c), taking the published 0..1 weight.
# Re-solves rather than accumulating, so the mirror's per-frame poll lands on the same distance every
# time and a beat ending simply publishes 0 -- nothing to unwind, the same shape aim_along has.
func dolly_to(emphasis: float) -> void:
	_dolly = maxf(0.0, emphasis) * Pacing.DOLLY_IN * Pacing.direction_of(beat_profile)


# Where the zoom actually eases to: the player's distance, less whatever the director is leaning in.
#
# THE FLOOR IS ON THE DOLLY'S OWN CONTRIBUTION, NEVER ON THE TOTAL, and that is the whole care here.
# This rig has no zoom-in floor on the WHEEL by dev ruling (asked twice) -- scrolling in past the
# aim point takes the camera through its target to look back, which is his call for HIS hand, and
# that ruling keeps its scope: outside playback. The dolly only runs under a borrowed view, where
# the base distance is the DIRECTOR's own since #602 round 4 ("we control the camera, fully"), and
# the floor still caps the dolly's CONTRIBUTION, never the total: a base already closer than the
# floor -- a trained distance tuned tight -- gets no push-in rather than being pulled back OUT,
# which would be the push-in doing the opposite of its name. The 2026-08-26 comment justified this
# arm as protecting the player's wheel; the wheel is gone from playback and the arithmetic stands
# on its own reason.
func _dollied_distance() -> float:
	if _dolly <= 0.0 or not _view_borrowed:
		return _target_distance
	return maxf(_target_distance - _dolly, minf(_target_distance, Pacing.DOLLY_FLOOR))


# The envelope, not the offset: the offset crosses zero twice a cycle, so comparing against it would
# let any scratch win at a zero crossing.
func _live_shake_amplitude() -> float:
	return _shake_amplitude * exp(-Pacing.SHAKE_DECAY * _shake_elapsed)


# Frame `volume` (in cells/world units): aim at it, sit far enough back that all of it
# is inside THIS camera's frustum, adopt that as home, and bound panning. Callers supply
# the volume; the trigonometry is the rig's because only it knows fov, aspect and pitch.
#
# `bounds` is the larger box the view may never leave -- the whole board -- and it alone
# sets the zoom ceiling and the pan limit. That split is what lets the opening shot sit
# close on the player's own squad while zooming out still reaches the far corner. Omit it
# and `volume` serves as both, which is the original single-box behaviour.
func frame(volume: AABB, bounds := AABB()) -> void:
	var limits := bounds if bounds.size != Vector3.ZERO else volume
	var box := volume.grow(fit_margin_cells)
	if not rebound(limits):
		return   # no valid projection yet (a viewport with no size); keep the current framing

	# Past the guard, so a trace never claims a framing that did not happen (#669).
	note_event("framed volume")

	# Snap, never ease -- hold_at, not glide_to: a camera still lerping toward the fit unprojects at
	# one distance and picks at another, which desyncs every screen-space read taken on the way.
	hold_at(_aim_at(box))
	set_zoom(_fit_distance(box))
	_camera.position.z = _target_distance
	_apply_distance_look()   # now, not next frame: a picture may be taken of this one

	# R means "back to the opening shot". Position and distance are board facts and come
	# from the fit; yaw is a scene fact, and a host opening a new board calls face_scene_yaw first.
	#
	# The AIM rather than `position`, which also carries the tear-out lift: home is a place on the
	# board, and flying back to one taken mid-diorama would put the opening shot in the sky.
	_home_position = _aim
	_home_distance = _target_distance
	drop_stashed_view()


# The AUTHORED twin of frame()'s SHOT half (#234): a pose someone flew to, rather than a volume
# solved into one. frame() cannot express this -- it DERIVES position and distance from a box and
# deliberately never touches yaw ("yaw is a scene fact", below) -- so the shot half needs its own
# door. The bounds half is the same rebound() call, which is what keeps an authored start replacing
# the shot and nothing else: zoom ceiling and pan limit stay derived from the board.
#
# Nothing here validates the pose. An aim off the board is CLAMPED, silently, by the pan_limit
# clamp _process already runs on every frame, and the distance by set_zoom -- the same doors every
# other writer goes through (dev call 2026-08-15). There is deliberately no second answer to
# "where may the camera be".
func pose(aim: Vector3, yaw_degrees: float, distance: float, bounds: AABB) -> void:
	# YAW FIRST, and snapped, because rebound() solves the ceiling and the pan limit through the
	# CAMERA'S OWN BASIS (_fit_distance projects the box corners onto it) -- so a bounds fit taken
	# at the previous yaw is a fit for an orientation this shot will never be seen at. frame() never
	# meets this: it does not author yaw, so its rebound is always already at the viewing angle.
	var previous_yaw := rotation_degrees.y
	var previous_target_yaw := _target_yaw_degrees
	# Snapping is also frame()'s own rule, applied to the axis it never had to: a rig still lerping
	# unprojects at one basis and picks at another, desyncing every screen-space read on the way in.
	_target_yaw_degrees = yaw_degrees
	rotation_degrees.y = yaw_degrees

	if not rebound(bounds):
		# No valid projection yet; leave the current framing exactly as frame() does -- which means
		# putting back the yaw this function had already moved.
		rotation_degrees.y = previous_yaw
		_target_yaw_degrees = previous_target_yaw
		return

	note_event("posed (authored start)")
	hold_at(aim)
	set_zoom(distance)
	_camera.position.z = _target_distance
	_apply_distance_look()

	# R means "back to the opening shot", and an authored opening shot INCLUDES its yaw -- so unlike
	# frame(), which leaves yaw to the scene, this adopts all three.
	_home_position = _aim
	_home_yaw_degrees = _target_yaw_degrees
	_home_distance = _target_distance
	drop_stashed_view()


# Back to the angle the SCENE authored, and R with it (#1766): a board with no start of its own must not
# open at the last board's. Snapped, and called BEFORE frame(), for pose()'s reason: the bounds fit
# reads the camera's own basis. Not folded into frame(), whose other caller (the gallery's
# whole-board picture) means to keep the board's authored angle.
func face_scene_yaw() -> void:
	_target_yaw_degrees = _scene_yaw_degrees
	rotation_degrees.y = _scene_yaw_degrees
	_home_yaw_degrees = _scene_yaw_degrees


# Which way this LEVEL is meant to be looked at: the opening shot's yaw, authored (pose) or the
# scene's own (_ready). What R returns to, and what a held-in-place readout faces (#562).
func home_yaw_degrees() -> float:
	return _home_yaw_degrees


# The half of frame() that is about the BOARD rather than the shot: how far out you may
# zoom and how far you may pan. Split out for #231, where painting a tile grows the board
# and the limits must follow WITHOUT the camera moving — the 2D twin
# (CameraController.refresh_bounds) has always updated limits and never re-aimed.
# False = no valid projection yet; the caller keeps what it has.
func rebound(bounds: AABB) -> bool:
	var limit_box := bounds.grow(fit_margin_cells)
	var ceiling := _fit_distance(limit_box)
	if ceiling <= 0.0:
		return false
	# Derived from the BOUNDS, not from any one shot: a ceiling solved off a close opening
	# volume would clamp the player out of ever seeing the rest of the board.
	max_distance = ceiling * zoom_out_slack
	set_zoom(_target_distance)   # re-clamp: a shrunken board can leave you outside the new ceiling
	pan_limit = Rect2(limit_box.position.x, limit_box.position.z,
		limit_box.size.x, limit_box.size.z).grow(pan_stray(max_distance))
	_fitted_bounds = bounds
	_has_fitted_bounds = true
	return true


# What rebound() last fitted, so a limit knob can fit it again without re-aiming.
var _fitted_bounds := AABB()
var _has_fitted_bounds := false


func _set_pan_stray_screens(value: float) -> void:
	pan_stray_screens = value
	if _has_fitted_bounds:
		rebound(_fitted_bounds)


func _set_zoom_out_slack(value: float) -> void:
	zoom_out_slack = value
	if _has_fitted_bounds:
		rebound(_fitted_bounds)


func _set_fit_margin_cells(value: float) -> void:
	fit_margin_cells = value
	if _has_fitted_bounds:
		rebound(_fitted_bounds)


# How far past the board's edge the aim may stray, in WORLD units, for a camera whose zoom-out
# ceiling is `ceiling`. Public because the law over every shipped mission asks it directly.
#
# The floor is a NO-REGRESSION clause, not a feel value: it is what the game did before this changed
# (fit_margin_cells 1 + the old pan_margin_cells 4), so a board small enough that one screenful is
# under five cells cannot come out TIGHTER than it already was.
const MIN_PAN_STRAY_CELLS := 5.0

func pan_stray(ceiling: float) -> float:
	return maxf(pan_stray_screens * screen_span(ceiling), MIN_PAN_STRAY_CELLS)


# The full world width one screenful covers at `distance`. Read off the live projection, so aspect
# and fov are honoured rather than assumed; the WIDER of the two axes, since a stray that only
# cleared the narrow one would still wall you on the other.
func screen_span(distance: float) -> float:
	var proj := _camera.get_camera_projection()
	var tan_h := 1.0 / proj.x.x if proj.x.x > 0.0 else 0.0
	var tan_v := 1.0 / proj.y.y if proj.y.y > 0.0 else 0.0
	if not is_finite(tan_h) or not is_finite(tan_v):
		return 0.0
	return 2.0 * distance * maxf(tan_h, tan_v)


# Where the rig sits to look at `box`: its centre, lifted to the top of the box so the
# pitch looks down at the surface rather than through it.
func _aim_at(box: AABB) -> Vector3:
	var center := box.get_center()
	return Vector3(center.x, box.end.y, center.z)


# How far back this camera must sit for every corner of `box` to be inside its frustum.
# Returns 0 when there is no valid projection yet, which is the caller's abort signal.
func _fit_distance(box: AABB) -> float:
	var proj := _camera.get_camera_projection()
	var tan_h := 1.0 / proj.x.x if proj.x.x > 0.0 else 0.0
	var tan_v := 1.0 / proj.y.y if proj.y.y > 0.0 else 0.0
	if not is_finite(tan_h) or not is_finite(tan_v) or tan_h <= 0.0 or tan_v <= 0.0:
		return 0.0

	# Solve per corner. With the camera at aim - d*forward, a corner's horizontal and
	# vertical offsets are independent of d while its depth is (q . forward) + d, so
	# each corner sets a lower bound on d directly.
	var aim := _aim_at(box)
	var basis := _camera.global_transform.basis
	var right := basis.x
	var up := basis.y
	var forward := -basis.z
	var distance := 0.0   # the fit only ever grows this; there is no floor to seed from
	for i in 8:
		var q := box.get_endpoint(i) - aim
		var depth := q.dot(forward)
		distance = maxf(distance, absf(q.dot(right)) / tan_h - depth)
		distance = maxf(distance, absf(q.dot(up)) / tan_v - depth)
	return distance


# Snap the yaw to the NEAREST detent, unlike Q/E which always travel one. The AI turn is
# its caller: an enemy phase reads square-on however the player left the camera.
func align_to_detent() -> void:
	var before := _target_yaw_degrees
	_target_yaw_degrees = roundf(_target_yaw_degrees / yaw_step) * yaw_step
	# A realign that was already square is not a moment (#669) -- and it is the common case, since
	# every AI turn calls this whether the player moved the camera or not.
	if not is_equal_approx(before, _target_yaw_degrees):
		note_event("squared up -> %.0f deg" % _target_yaw_degrees)
	# ...and THAT is what a directed shot is measured from (#520). Captured here rather than read
	# live at aim_along below, because a live read would compound: beat two would lerp from where
	# beat one landed, so a partial strength would give the fifth beat more angle than the first.
	_squared_up_yaw = _target_yaw_degrees
	# THE TILT IS DELIBERATELY NOT SQUARED UP HERE, and it was for one run of this suite (#520 diff
	# 2b). It looked like the third of the same three squarings -- the yaw detent, the playback zoom
	# reset -- and the argument for it was that a player parked at max_pitch_degrees leaves a stoop
	# nowhere to go. Both halves are wrong. aim_along writes an ABSOLUTE target off
	# board_pitch_degrees and never reads the live angle, so wherever the player left the tilt the
	# stoop lands in the same place; and #586's rule is that a tilt survives everything but R, which
	# test_a_realign_keeps_the_tilt pins over this very function. A beat with no aim line therefore
	# keeps whatever tilt it found, which is already aim_along's stated idiom for the yaw.


# The camera DIRECTOR's door, and deliberately not pose() (#520): pose() snaps the yaw, adopts the
# result as the OPENING SHOT, and drops the borrowed view -- all three wrong for a shot inside a
# pass, the last of them fatal, since it is what the camera return is holding.
#
# So this writes the one thing a directed shot is: a yaw TARGET, eased by _process exactly as free
# orbit and Q/E are eased. It re-solves rather than latching, so the per-frame mirror poll may call
# it every frame with the same line and land on the same angle.
#
# An EMPTY line leaves the yaw alone rather than returning to square-on -- absence means "the camera
# does not move", which is already the schedule's idiom for a beat with nobody to frame.
#
# `turn` is the shot clearance's (#1132): degrees added to the directed yaw when the side the line
# picks has something standing between the lens and the action. Zero is today's shot exactly.
func aim_along(line: Array[Vector2i], turn := 0.0) -> void:
	var yaw := directed_yaw(line, turn)
	if is_nan(yaw):
		return
	var strength := Pacing.direction_of(beat_profile)
	_target_yaw_degrees = yaw
	# ...and the same published line drives the PITCH (#520 diff 2b). DERIVED here rather than
	# published as a second field: a directed beat IS the shot that earns both, so one fact answers
	# for two channels and there is nothing to keep in step.
	#
	# Measured from board_pitch_degrees -- the board's own AUTHORED angle, a value nothing in a pass
	# moves -- so re-solving every frame lands in the same place however the player had tilted.
	# Measuring from the LIVE pitch instead would creep to full over a few frames and the strength
	# would stop meaning anything, which is the idempotence failure the yaw's own mutant proved.
	# It is also why the claim edge does NOT square the tilt up: see align_to_detent.
	_target_pitch_degrees = clampf(board_pitch_degrees + Pacing.PITCH_DIVE * strength,
			min_pitch_degrees, max_pitch_degrees)


# The yaw aim_along writes for this line and turn, or NAN when the line has no direction. The ONE
# spelling of that sum (#1132): the clearance search asks it of every candidate turn before the
# camera commits to one, and a second copy of the arithmetic is how the two would come to disagree.
func directed_yaw(line: Array[Vector2i], turn := 0.0) -> float:
	if line.size() != 2:
		return NAN
	var side_on := BoardSpace.side_on_yaw(line[0], line[1], _squared_up_yaw)
	if is_nan(side_on):
		return NAN
	var strength := Pacing.direction_of(beat_profile)
	return _squared_up_yaw + rad_to_deg(
			angle_difference(deg_to_rad(_squared_up_yaw), deg_to_rad(side_on))) * strength + turn


# Where the LENS would be at this yaw, every other channel LIVE or SETTLED (#1132) -- #670's axis,
# asked of the camera's position rather than of its frame edge. The clearance search asks it of a
# yaw the camera has not turned to yet, so it is composed from the channels, never read off the node.
# The flourish is left out on both sides, as frame_floor leaves it out: a shake is transient and is
# not a place the camera is going.
#
# `aim` asks about an aim the rig has not been handed yet -- where a pan LANDS, while the tween is
# still carrying the camera there (#1132 follow-up). Its drop is the caller's to apply, since only the
# caller knows whose body the shot will train on; the lift, pitch and distance stay the rig's.
func lens_at(yaw_degrees: float, when: When, aim := Vector3.INF) -> Vector3:
	var settled := when == When.SETTLED
	var lift: Vector3 = _target_lift if settled else _lift
	var pitch: float = _target_pitch_degrees if settled else _pitch_degrees
	var distance: float = _dollied_distance() if settled else _camera.position.z
	if not aim.is_finite():
		var drop: float = _target_drop if settled else _drop
		aim = (_target_aim if settled else _aim) + Vector3(0.0, -drop, 0.0)
	var turn := Basis(Vector3.UP, deg_to_rad(yaw_degrees)) * Basis(Vector3.RIGHT, deg_to_rad(pitch))
	var local := aim + lift + turn * Vector3(0.0, 0.0, distance)
	var parent := get_parent_node_3d()
	return parent.global_transform * local if parent != null else local


# The yaw the camera is HEADED for -- the clearance search's answer for a beat with no line to turn.
func target_yaw() -> float:
	return _target_yaw_degrees


# How close an eased channel must be to its target for the camera to count as ARRIVED (#1132
# follow-up). A stillness threshold rather than a feel value: an exponential ease never lands, and
# the residue left inside these drifts too slowly to see. Consts on that reason, the way Pacing's
# arrival cap is one. They were 1 degree and 0.05 until the round-3 probe showed a camera "arrived"
# at 1 degree is still turning at 8 degrees a second -- the ease's speed is its rate times what is
# left, so the threshold has to be small enough that what is left is not visibly MOVING.
const ARRIVED_DEGREES := 0.1
const ARRIVED_UNITS := 0.01

# Whether the camera is still travelling to the shot it was given: any eased channel short of its
# target. Playback waits on this before a battle-zoom beat's hold, so the blow is watched from a
# camera that has stopped (dev, 2026-10-07). The sway and the shake are not channels -- they are
# addends with no target -- so neither keeps this true.
func is_arriving() -> bool:
	var yaw_left := absf(rad_to_deg(angle_difference(deg_to_rad(rotation_degrees.y),
			deg_to_rad(_target_yaw_degrees))))
	return yaw_left > ARRIVED_DEGREES \
			or absf(_pitch_degrees - _target_pitch_degrees) > ARRIVED_DEGREES \
			or absf(_camera.position.z - _dollied_distance()) > ARRIVED_UNITS \
			or absf(_drop - _target_drop) > ARRIVED_UNITS \
			or _lift.distance_to(_target_lift) > ARRIVED_UNITS \
			or _aim.distance_to(_target_aim) > ARRIVED_UNITS


# --- the view playback borrows (#520 follow-up) ------------------------------------------------
#
# Called on the EDGE into playback, BEFORE the detent/zoom reset -- after it would stash the reset
# rather than the player's own framing.
#
# The AIM rather than `position`, and the TARGET rather than the live value: what is being put back
# is where the player was heading on the board, so a claim landing while a previous pass's lift is
# still settling must not bake that lift into the view it hands back.
func stash_view() -> void:
	_borrowed_position = _target_aim
	_borrowed_yaw_degrees = _target_yaw_degrees
	_borrowed_distance = _target_distance
	_borrowed_pitch_degrees = _target_pitch_degrees
	_view_borrowed = true
	# A pass opens STILL. The flourish gate below already zeroes the offset while nothing is
	# borrowed, so this is belt-and-braces only in the frame sense -- what it actually buys is that a
	# claim landing moments after a big hit does not inherit the tail of that hit's jolt.
	_shake_amplitude = 0.0
	_shake_elapsed = 0.0
	# ...and it opens ON THE BOARD (#602). The drop is polled below the playback gate, so a pass that
	# ended while the camera was still climbing out of a pit would hand the next one a rig hanging in
	# mid-air with nobody publishing a reason. Both channels are zeroed here rather than gated inside
	# _apply_position the way the flourish is, because a release must be a CLIMB and not a cut.
	_drop = 0.0
	_target_drop = 0.0
	note_event("view BORROWED")


# ...and on the edge back out. A no-op unless something is actually borrowed, so a release with no
# claim behind it (a board clear, a fixture poking the flag) moves nothing.
#
# Restores exactly the way R does, and since #520 that means all three axes are TARGETS the smoothing
# closes: this is the most visible of the four pans, firing at the end of every Execute and every
# enemy turn. Distance goes through set_zoom rather than a raw assign so it lands in the same clamp
# every other writer uses -- the board may have been repainted while playback held the camera.
func restore_view() -> void:
	if not _view_borrowed:
		return
	# BEFORE the writes, so the row carries the channels the release fired AT -- which is the half
	# round 8 needed and the half a post-restore reading destroys (#669). set_zoom's own note lands
	# next with where it went.
	note_event("view RESTORED")
	_view_borrowed = false
	glide_to(_borrowed_position)
	_target_yaw_degrees = _borrowed_yaw_degrees
	set_zoom(_borrowed_distance)
	# The tilt comes back with the rest (#586). A player who tilted to read a pit and then pressed
	# Execute is standing where they were standing; the pitch is part of that, exactly as the yaw is.
	_target_pitch_degrees = _borrowed_pitch_degrees
	# ...and the camera climbs out of whatever pit the last beat left it in (#602), on the drop's own
	# rate rather than with the pan. The TARGET only: the view return is the most visible pan in the
	# game, and cutting the height back at the same instant would make it start from a place the
	# player never saw.
	_target_drop = 0.0


# Anything that redefines the OPENING SHOT is a new board, and a view borrowed from the old one
# must never be flown back to -- ScenarioManager.clear_board releases the playback lock, which
# would otherwise fire the restore above on a board that no longer exists.
func drop_stashed_view() -> void:
	# Only when there was actually a view to throw away (#669). frame() and pose() both end here
	# unconditionally, so an unguarded note would stamp "view DROPPED" on every opening shot in the
	# game and say nothing.
	if _view_borrowed:
		note_event("view DROPPED (board swap)")
	_view_borrowed = false
	# ...and the fall goes with it, LIVE VALUE AND ALL (#602). This is the one door where the drop is
	# cut rather than climbed out of: restore_view hands a view back to a player who was watching, so
	# it eases, while a board swap means the pit the camera is in does not exist any more.
	#
	# It has to be here rather than left to the poll, because the poll is below the playback gate and
	# a swap releases the lock -- so a pass interrupted mid-plummet (F2, Mission Select, a scenario
	# load from the dev tab) had nothing left publishing a depth and nothing left to zero it, and the
	# rig stayed under the new board for ever. Found by the shared-board fixture, not by reasoning.
	_drop = 0.0
	_target_drop = 0.0


# --- the dev pause's hold on the director's frame (#705) ---------------------------------------
#
# Every channel exactly as it stands, live values AND targets, so handing the camera back to the
# director is a CUT to the frame he had rather than an ease toward it -- nothing may move while
# anything plays (#1132 round 3), and the pass resumes the instant the pause lifts. Deliberately not
# stash_view: that slot holds the PLAYER's view, which playback flies back to when the pass ends.
func snapshot_view() -> Dictionary:
	return {
		"aim": _aim, "target_aim": _target_aim,
		"lift": _lift, "target_lift": _target_lift,
		"drop": _drop, "target_drop": _target_drop,
		"yaw": rotation_degrees.y, "target_yaw": _target_yaw_degrees,
		"pitch": _pitch_degrees, "target_pitch": _target_pitch_degrees,
		"distance": _camera.position.z, "target_distance": _target_distance,
		"dolly": _dolly,
	}


func return_to_snapshot(view: Dictionary) -> void:
	if view.is_empty():
		return
	_aim = view["aim"]
	_target_aim = view["target_aim"]
	_lift = view["lift"]
	_target_lift = view["target_lift"]
	_drop = view["drop"]
	_target_drop = view["target_drop"]
	rotation_degrees.y = view["yaw"]
	_target_yaw_degrees = view["target_yaw"]
	_pitch_degrees = view["pitch"]
	_target_pitch_degrees = view["target_pitch"]
	_pitch.rotation_degrees.x = _pitch_degrees
	_camera.position.z = view["distance"]
	_target_distance = view["target_distance"]
	_dolly = view["dolly"]
	_apply_position()


# The camera's own clock: the frame's scaled delta, or under a dev pause the wall clock -- capped,
# so a rig that sat disabled behind a card does not take one enormous step when it wakes. Read
# every frame, paused or not, so the first paused frame steps by one frame (PlaybackControl's idiom).
var _last_usec := -1

func _camera_delta(scaled_delta: float) -> float:
	var now := Time.get_ticks_usec()
	var real := 0.0 if _last_usec < 0 else minf((now - _last_usec) / 1_000_000.0, 0.1)
	_last_usec = now
	return real if Pacing.dev_paused() else scaled_delta


func _process(scaled_delta: float):
	# The camera's own clock (#705): game time, except under a dev pause, where the pass is frozen at
	# time scale 0 and the camera the dev is framing with must still move. The flourish clocks below
	# keep `scaled_delta` on purpose, so nothing sways or shakes while he frames.
	var delta := _camera_delta(scaled_delta)
	var blend := 1.0 - exp(-effective_smoothing() * delta)
	rotation_degrees.y = _lerp_angle_degrees(rotation_degrees.y, _target_yaw_degrees, blend)
	# ...toward the DOLLIED distance (#520 diff 2c), which is _target_distance untouched unless the
	# director is leaning in. The target itself is never written by the dolly, so a beat ending
	# publishes 0 and the shot eases back to its state's own base -- and the stashed view handed
	# back at the release is still the distance the player chose.
	_camera.position.z = lerpf(_camera.position.z, _dollied_distance(), blend)
	# The third eased channel (#586), on the SAME rate as the yaw: they are two axes of one drag, and
	# a pitch that settled at a different speed would make a diagonal drag curve. Plain lerpf rather
	# than the angle helper -- pitch is a bounded band, never a circle, so there is no short way round.
	#
	# THE LIVE ANGLE IS THIS FLOAT AND THE NODE IS A PURE OUTPUT -- `position`'s shape (#520), and here
	# it is load-bearing rather than tidy.
	#
	# MEASURED, and the reason this is not the obvious `_pitch.rotation_degrees.x = lerpf(...)`:
	# reading the angle back off the node reds `tests/presentation/test_unit_health_bar.gd` (3 cases)
	# and `test_health_block_debris.gd`, on a branch that touches nothing but the camera -- one of them
	# reporting a wrong CUBE COUNT. Own-float, green; read-back, red; verified both ways.
	#
	# The MECHANISM is unconfirmed. What is known: the read-back round-trips through the basis, which
	# returns -39.999992 for an authored -40 (the number every LookPreset records), so the ease chases
	# a target it cannot express. The obvious story from there is `battle3d._poll_pointer`, which skips
	# its work only while `_camera.global_transform` compares EQUAL -- but two cases written to pin
	# that (a settling transform, and a synthetic pointer surviving) BOTH PASSED against the mutant,
	# so do not repeat it as fact. The suites above are the real guard; if this line is ever touched,
	# run them. Yaw survives the identical code only because the scenes author it at 0.
	var next_pitch := lerpf(_pitch_degrees, _target_pitch_degrees, blend)
	if not is_equal_approx(next_pitch, _pitch_degrees):
		_pitch_degrees = next_pitch
		_pitch.rotation_degrees.x = next_pitch
	_apply_distance_look()

	var pan := Vector2.ZERO
	if manual_input_enabled:
		if Input.is_physical_key_pressed(KEY_W):
			pan.y -= 1.0
		if Input.is_physical_key_pressed(KEY_S):
			pan.y += 1.0
		if Input.is_physical_key_pressed(KEY_A):
			pan.x -= 1.0
		if Input.is_physical_key_pressed(KEY_D):
			pan.x += 1.0
	if pan != Vector2.ZERO:
		if not _key_panning:
			_reseat_pivot()
		hold_at(_target_aim + _key_pan(pan, delta))
	_key_panning = pan != Vector2.ZERO

	# The two eased channels (#520). Headless, land now: nobody is watching, the asymptotic lerp
	# never settles, and a suite sampling the rig must read the DECISION rather than frame timing.
	# Fourth member of the escape Pacing.beat, CameraController.pan_to and CameraController._process
	# already keep, and kept for the same reason.
	var glide := 1.0 if Pacing.unwatched() else 1.0 - exp(-glide_smoothing * delta)
	_aim = _aim.lerp(_target_aim, glide)
	_lift = _lift.lerp(_target_lift, glide)
	# ...and the drop, on its OWN rate (#602) rather than the glide above: this one is asymmetric, and
	# the climb back out of a pit is a slower, more deliberate move than a pan across the board. Same
	# headless escape, so a case sampling the rig reads the decision instead of frame timing; one that
	# wants to watch the curve supplies the blend and calls recovered() directly.
	var recover := 1.0 if Pacing.unwatched() \
			else 1.0 - exp(-Pacing.CLIFF_RECOVER * delta)
	_drop = recovered(_drop, _target_drop, recover)

	# The flourish clocks (#520 diff 2b). The headless escape is HERE, on the clock, rather than on
	# the offsets -- both curves are naturally zero at t = 0 (a sine of nothing), so a headless run
	# leaves `position` bit-identical to what it was before this channel existed, and no case that
	# asserts a coordinate can be moved by a jolt it was never meant to see. Headless refuses to
	# SPEND time, exactly as Pacing.beat does; a case that wants to watch a curve supplies the
	# elapsed time itself and reads flourish().
	if not Pacing.unwatched():
		_shake_elapsed += scaled_delta
		_sway_elapsed += scaled_delta

	# Clamped unconditionally, not inside the pan branch: a host driving the aim (the Battle3D camera
	# mirror) writes it earlier in the same frame and must be bounded too. On the AIM rather than on
	# the node, because `position` is derived below and a clamp written there would be undone on the
	# next frame -- and on the TARGET as well as the live value, or an aim parked off the board would
	# drag the camera back out to it every frame it eased in.
	if pan_limit.has_area():
		_target_aim.x = clampf(_target_aim.x, pan_limit.position.x, pan_limit.end.x)
		_target_aim.z = clampf(_target_aim.z, pan_limit.position.y, pan_limit.end.y)
		_aim.x = clampf(_aim.x, pan_limit.position.x, pan_limit.end.x)
		_aim.z = clampf(_aim.z, pan_limit.position.y, pan_limit.end.y)

	_apply_position()

	# THE TRACE'S HEARTBEAT (#669), and it is deliberately LAST: every channel this frame touched --
	# the eases above, the pan clamp two lines up, whatever a host wrote earlier in the frame -- has
	# landed by here, so the row is what the camera actually was rather than what it was partway to.
	#
	# A heartbeat rather than hooks on the mutators, and the difference is not stylistic. hold_at,
	# drop_to and lift_to are re-driven EVERY FRAME by the playback mirror, so door hooks would
	# write sixty rows a second and evict the named moments the trace exists for; and stash_view,
	# restore_view and drop_stashed_view write _target_drop and _target_yaw_degrees DIRECTLY, past
	# every door there is. Reading the channels where they ended up catches both.
	#
	# CameraTrace owns the "has anything moved, and has long enough passed" decision -- one rule in
	# one place instead of a guard at each writer.
	trace.sample(_trace_channels(), Time.get_ticks_msec())


# Everything in the look that depends on how far back the camera sits, off its LIVE distance.
#
# FOG is per cell of air, so it is thinned to put the same amount of it in front of the board at any
# zoom past the hold. The BLUR's sharp band is a fixed depth, so it is widened until the board is
# inside it. Neither writes a value a mood authors.
func _apply_distance_look() -> void:
	var distance := _camera.position.z
	var widened := maxf(0.0, distance - hold_look_from) * blur_fade
	_attributes.dof_blur_near_distance = maxf(0.5, distance - (focus_band_near + widened))
	_attributes.dof_blur_far_distance = distance + focus_band_far + widened
	if environment != null:
		environment.volumetric_fog_density = \
				fog_density if distance <= hold_look_from else fog_density * hold_look_from / distance


func _lerp_angle_degrees(from_degrees: float, to_degrees: float, weight: float) -> float:
	return rad_to_deg(lerp_angle(deg_to_rad(from_degrees), deg_to_rad(to_degrees), weight))
