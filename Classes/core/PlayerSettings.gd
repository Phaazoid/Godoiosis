extends Object
class_name PlayerSettings

## The player's own preferences (#350) — the settings a PERSON chooses and keeps, as opposed to a
## mission's authored look (LookPreset), a dev experiment (Experiments) or a tuning value.
##
## Declare a setting in `Setting`, describe it in `DEFS`, read it anywhere with
## `PlayerSettings.is_on(...)` or `PlayerSettings.choice_of(...)`. SettingsScreen builds its rows
## straight off DEFS, so a new setting is one enum member plus one table entry and no UI work —
## which is the point: #217's photosensitivity switch is the second tenant, shipped, and
## `docs/design/presentation-effects.md` ruled that a settings surface DRIVES that switch rather
## than a second one growing beside it.
##
## FOUR KINDS OF ROW (#418, third kind #136, fourth #1049). A row is a TOGGLE unless it declares
## `options`, in which case it is a CHOICE the player picks a value from, or `step`, in which case it
## is a LEVEL the player slides, or `max_length`, in which case it is TEXT the player types. The kind
## is derived from the table rather than stated in a second field, so there is nothing to keep in
## step. The generic three — value_of / set_value / default_value — are
## what a caller walking DEFS uses; is_on, choice_of, level_of and text_of are typed façades over them
## for the callers that know which kind they are reading, and since #647 each REFUSES the other kinds'
## rows rather than coercing it silently (see the note above them).
##
## A LEVEL's bounds are FLAT keys on the entry (`min`/`max`/`step`), never a nested dictionary: DEFS
## is a const literal and KnobSource's SETTING_DEFAULT rewriter is brace-bounded per entry, so a
## nested `{}` here would break a save it has no way to see coming.
##
## A static class, not an autoload: this project has none, and Stats / Elemental / Experiments are
## all class-level statics for the same reason. Callers poll it; there is no changed signal, because
## the one reader that matters (UnitMirror) is a per-frame reconcile by design.
##
## Unlike Experiments.Flag, these are NOT meant to be culled — a setting is a promise to the player.
## Persistence is keyed by the enum member's NAME, so reordering is safe and a deleted member just
## leaves a dead cfg key behind. A row at its DEFAULT is never stored (#648): absence is what follows
## the default, so only a value that differs from it is kept, and a changed default reaches everyone
## who has not chosen otherwise.

enum Setting {
	HEALTH_BARS,
	ALWAYS_SHOW_SQUAD_RINGS,
	SHOW_DIALOG,
	PHOTOSENSITIVITY,
	BATTLE_ZOOM_MODE,
	PLAYBACK_SPEED,
	AIM_PALETTE,
	QUEUE_PALETTE,
	UNHOVERED_BAR_NUMBERS,
	OPEN_MENU_AFTER_MOVE,
	CAMERA_PAN_SPEED,
	MOUSE_SENSITIVITY,
	CAMERA_SMOOTHING,
	SFX_VOLUME,
	MUSIC_VOLUME,
	PLAYER_NAME,
}

## How far a camera-handling value is scaled from its authored one (#394). ONE enum over three rows,
## deliberately: they are three separate preferences sharing a three-step vocabulary, and stating the
## DECLARED-duplicate rule once is better than three copies of it. Each row supplies its own labels.
##
## NORMAL IS NOT A FACTOR, it is the absence of one -- CameraRig3D.SCALE_FACTORS holds no entry for it
## and the read falls through to the authored value untouched. The AIM_PALETTES rule (#422), for the
## same reason: a factor of 1.0 written down is a second answer to what "unchanged" means, and it goes
## stale the day someone edits it.
##
## NOT called Pace -- `Pacing` is the beat table, and two camera-adjacent names one letter apart is a
## trap for whoever greps next.
enum Scale {
	SLOWER,
	NORMAL,
	FASTER,
}

## When a unit wears its readout (#418). A DECLARED duplicate: these values ARE the indices into the
## HEALTH_BARS row's `options`, and test_player_settings pins the two in step. THE ENUM IS
## AUTHORITATIVE — the list is labels for it, never a second vocabulary.
enum HealthBars {
	HOVERED,   # #229's behaviour, and still what a player who never opens the menu gets
	DAMAGED,   # every unit below full HP, plus any body -- a healed one can sit at full (#1002)
	EVERY,     # #350's behaviour
}

## Which beats the cinematic plays over (#647). Same DECLARED-duplicate rule as HealthBars: these
## values ARE the indices into the row's `options`.
##
## RENAMED from BATTLE_ZOOM, and that is the conversion's safety net rather than tidying: is_on is
## `bool(value_of(...))`, so a caller left behind by the boolean-to-choice change would COMPILE and
## read COMBAT_ONLY as full cinematic. The rename makes every one a parse error instead — #418's own
## trick, for the same reason. The dead cfg key resets a saved "off" once; no shim.
enum BattleZoom {
	OFF,           # the plain board everywhere -- Pacing's BOARD profile, which still paces (#519)
	COMBAT_ONLY,   # volleys and the turnover; moves, side channels and cell effects play plain
	ALWAYS,        # every beat, the shipped default
}

## How fast playback runs when nobody is holding fast-forward (#545). The same DECLARED-duplicate
## rule as BattleZoom: these values ARE the indices into the row's `options`. PLAYBACK_MULTIPLIERS is
## what each one means -- a const rather than a knob, because a knob could make its label lie, and
## test_player_settings pins every label to its multiplier.
enum PlaybackSpeed {
	NORMAL,
	DOUBLE,
	TRIPLE,
}
const PLAYBACK_MULTIPLIERS: Array[float] = [1.0, 2.0, 3.0]

## Which colours an aim wears (#422). The same DECLARED-duplicate rule as HealthBars and BattleZoom:
## these values ARE the indices into the row's `options`, and THE ENUM IS AUTHORITATIVE.
##
## DEFAULT is not merely the first entry, it is a FALL-THROUGH. OverlayManager holds no table row for
## it and reads its own authored statics instead, which is what keeps the dev's colour knobs and the
## shipped default ONE value rather than two that can drift -- see OverlayManager.AIM_PALETTES.
##
## The player picks BETWEEN palettes; the dev tunes what is IN one. Two axes, so this is not the
## one-value-one-store case #647 built -- docs/design/presentation-effects.md carries both.
enum AimPalette {
	DEFAULT,         # the authored colours: red reach, green heal, yellow footprint
	COLOUR_BLIND,    # Okabe-Ito vermillion / sky blue / yellow, for the red-green fork
	HIGH_CONTRAST,   # magenta / cyan / white, for legibility over busy art rather than for CVD
}

## Which colours the action-queue dock wears (#685). The same DECLARED-duplicate rule as HealthBars,
## BattleZoom and AimPalette: these values ARE the indices into the row's `options`, and THE ENUM IS
## AUTHORITATIVE.
##
## DEFAULT is a FALL-THROUGH, exactly as AimPalette's is -- QueueStyle.PALETTES holds no row for it
## and reads its own authored consts instead, which is what keeps the shipped look and the dev's
## knobs ONE value rather than two that can drift. It is labelled "Slate" on the page because that is
## the palette's NAME: the member says what it DOES, the label says what it IS.
##
## The seven ELEMENT colours are deliberately not in that table at all -- they ADAPT. An element's
## HUE is semantic and never moves; only its ink weight is a matter of which ground it sits on. That
## is what makes this the first palette here whose alternative leaves the dev's colour knobs LIVE,
## where AIM_PALETTE's alternatives make theirs inert. See presentation-effects.md.
enum QueuePalette {
	DEFAULT,     # slate, matched to the inspect panel opposite it -- #685's shipped look
	PARCHMENT,   # #685's mockup: dark frame, cream cards, dark ink
}

# Per-setting metadata. Literal-only, so it can be a compile-time const (the Experiments.DEFS shape).
#   title   — the row label
#   desc    — one line under it, in the player's terms rather than the code's
#   default — the value before anyone has ever touched it
#   options — CHOICE ROWS ONLY: the labels, in the value order of the row's own enum. Its PRESENCE
#             is what makes the row a choice.
#   min/max/step — LEVEL ROWS ONLY: the slider's bounds. The PRESENCE of `step` is what makes the
#             row a level, and it is also the write budget -- set_value saves the cfg per change and
#             a slider emits one per step, so 0.05 is 20 small saves across a full drag where 0.01
#             would be 100.
const DEFS := {
	Setting.HEALTH_BARS: {
		"title": "Health bars",
		"desc": "When a unit wears its health bar. The numbers still appear on hover, and a unit your orders are about to change keeps its bar whichever you pick.",
		"options": ["Under the cursor", "Damaged units", "Every unit"],
		"default": HealthBars.HOVERED,
	},
	Setting.ALWAYS_SHOW_SQUAD_RINGS: {
		"title": "Always show squad rings",
		"desc": "Keep every squad's coloured rings under its members -- and its leader's crown -- at all times, not just the squad you're looking at.",
		"default": false,
	},
	Setting.SHOW_DIALOG: {
		"title": "Show mission dialog",
		"desc": "Characters speak during missions. Turn off to skip all dialog -- replays, restarts, or preference. Tutorial instructions stay on either way.",
		"default": true,
	},
	Setting.PHOTOSENSITIVITY: {
		"title": "Photosensitivity toggle",
		"desc": "Hold flickering and strobing effects (like fire) at a steady brightness instead of animating them. For players sensitive to flashing lights.",
		"default": false,
	},
	Setting.BATTLE_ZOOM_MODE: {
		"title": "Battle zoom",
		"desc": "Which moments get the camera treatment -- a killing blow, a Crisis or a last-gasp survival held on and leaned into. Combat only keeps the drama for blows and counters, and lets walking, reloading and rescues play plain. Off paces the whole pass plainly.",
		"options": ["Off", "Combat only", "Every action"],
		"default": BattleZoom.ALWAYS,
	},
	Setting.PLAYBACK_SPEED: {
		"title": "Playback speed",
		"desc": "How fast each turn plays out. Hold Shift to speed it up more, or press Space to skip it.",
		"options": ["1x", "2x", "3x"],
		"default": PlaybackSpeed.NORMAL,
	},
	Setting.AIM_PALETTE: {
		"title": "Aim colours",
		"desc": "Which colours the board paints while you are aiming -- the reach an attack covers, the reach a heal covers, and the cells your pick would actually hit. Colour-blind safe tells an attack from a heal without leaning on red against green.",
		"options": ["Default", "Colour-blind safe", "High contrast"],
		"default": AimPalette.DEFAULT,
	},
	Setting.QUEUE_PALETTE: {
		"title": "Menu colours",
		"desc": "Which colours the order panel and the pre-mission menus wear. Slate is dark and matches the unit panel on the opposite edge; Parchment is warm paper with dark ink. The element colours follow either way -- fire is orange in both.",
		"options": ["Slate", "Parchment"],
		"default": QueuePalette.DEFAULT,
	},
	Setting.UNHOVERED_BAR_NUMBERS: {
		"title": "Numbers on unhovered bars",
		"desc": "Show the HP digits on a bar that is up for some reason other than your cursor -- a queued plan, or the Health bars setting. Pointing at a unit shows its numbers either way, so this is about how crowded the board gets.",
		"default": false,
	},
	Setting.OPEN_MENU_AFTER_MOVE: {
		"title": "Open the action menu after a move",
		"desc": "When you place a unit's move, the camera goes to it and its action menu opens, so you can pick what it does next, or Hold if it should do nothing more. Right-click closes the menu and keeps the move too. Off means you click the unit yourself.",
		"default": true,
	},
	# The camera-handling trio (#394). Each SCALES what the dev authored rather than replacing it, so
	# these three and the Game tab's own sliders are never two answers to one question -- see
	# CameraRig3D.SCALE_FACTORS, and presentation-effects.md for why that is a third shape rather
	# than either of the two the palette work left behind.
	Setting.CAMERA_PAN_SPEED: {
		"title": "Pan speed",
		"desc": "How fast WASD slides the view across the board. Only the 3D view -- the flat board (F4) keeps its own speed.",
		"options": ["Slow", "Normal", "Fast"],
		"default": Scale.NORMAL,
	},
	Setting.MOUSE_SENSITIVITY: {
		"title": "Mouse sensitivity",
		"desc": "How far the view turns per pixel you drag, and how far one notch of the wheel zooms. One setting for both, because they are the same hand doing the same thing.",
		"options": ["Low", "Normal", "High"],
		"default": Scale.NORMAL,
	},
	Setting.CAMERA_SMOOTHING: {
		"title": "Camera smoothing",
		"desc": "How quickly the view catches up to your own turning and zooming. Snappy answers the hand at once; Cinematic glides. This is your input alone -- how a shot travels when playback moves the camera is the game's to direct.",
		"options": ["Cinematic", "Normal", "Snappy"],
		"default": Scale.NORMAL,
	},
	# The first LEVEL row (#136). AudioDirector polls it and moves the SFX bus; all the way down
	# mutes the bus rather than sending it to -inf dB.
	Setting.SFX_VOLUME: {
		"title": "Sound effects",
		"desc": "How loud the game's sounds are -- blows landing, and whatever else comes to have a voice. All the way down is silent.",
		"min": 0.0,
		"max": 1.0,
		"step": 0.05,
		"default": 0.8,
	},
	# Its own row and not a share of the one above (#136 slice 3), because the buses are SIBLINGS:
	# SFX and Music both send to Master, so the row above moves nothing on Music and music without
	# this is music the player cannot turn down. Quieter by default than the effects -- a score is
	# meant to sit under the game rather than in front of it, and a player who wants it forward can
	# say so.
	Setting.MUSIC_VOLUME: {
		"title": "Music",
		"desc": "How loud the score is -- the title theme and whatever is playing during a battle. Separate from sound effects, so you can keep the blows and lose the music. All the way down is silent.",
		"min": 0.0,
		"max": 1.0,
		"step": 0.05,
		"default": 0.6,
	},
	# The first TEXT row (#1049), and the only setting here that is not about how the game looks or
	# sounds: it is what the player wants to be CALLED on anything they send back. Opt-in by
	# construction -- the default is empty, empty means anonymous, and nothing anywhere treats a
	# blank as a problem to solve.
	#
	# `max_length` is the marker AND the cap, spelled once: SettingsScreen puts it straight on the
	# LineEdit and set_text enforces the same number, so the control and the store cannot disagree
	# about what fits. 32 is chosen against the ONE line it has to share -- a Discord message with a
	# stamp, a state, a version and a note already on it.
	#
	# TITLE AND DESC ARE PLACEHOLDERS FOR THE DEV. Player-facing prose is his; these are plain
	# labels standing in so the row renders, not finished copy.
	Setting.PLAYER_NAME: {
		"title": "Name",
		"desc": "The name attached to bug reports and feedback you send. Optional -- leave it blank and what you send stays anonymous. It does not have to be your real name.",
		"max_length": 32,
		"default": "",
	},
}

const CONFIG_SECTION := "settings"

# Where preferences persist. A static var (not const) so tests can redirect it to a temp file.
static var config_path := "user://settings.cfg"
# Tests flip this false to stay fully in-memory (no disk I/O); _static_init clears it headlessly.
static var persistence_enabled := true

# Variant-valued because a row is a bool, an int, a float or a String depending on its kind.
# A row the player has left at its default holds NO entry (#648) -- see set_value.
static var _state: Dictionary[Setting, Variant] = {}
static var _loaded := false

# A headless process has no PLAYER at the keyboard, so it has nobody's preferences to honour: the
# suite and the Play API read the DEFAULTS, never whatever cfg this machine happens to hold. The
# project's existing spelling for "nobody is watching" (Pacing.beat, CameraController.pan_to).
# A suite that wants the real disk path sets persistence_enabled back to true itself (#449).
static func _static_init() -> void:
	if DisplayServer.get_name() == "headless":
		persistence_enabled = false

# --- read / write API, kind-agnostic ---

static func value_of(setting: Setting) -> Variant:
	if not _loaded:
		load_state()
	if _state.has(setting):
		return _state[setting]
	return default_value(setting)

# A value equal to the row's default is NOT STORED: the key is erased (#648, dev ruling 2026-10-09).
# Absence is what follows the default, so storing today's default pins the player to it, and a
# later change to that default never reaches them. Putting a setting back where you found it is
# ordinary (wander across a choice strip and return), so it must un-pin rather than pin.
#
# The read before the write is so a write that happens first does not save a cfg holding this one
# key and drop every other one the player had.
static func set_value(setting: Setting, value: Variant) -> void:
	if not _loaded:
		load_state()
	if _is_default(setting, value):
		_state.erase(setting)
	else:
		_state[setting] = value
	save_state()

static func default_value(setting: Setting) -> Variant:
	return DEFS[setting]["default"]

# A level compares APPROXIMATELY: the slider hands back k * step, and 12 * 0.05 is
# 0.6000000000000001, not the 0.6 a default is written as.
static func _is_default(setting: Setting, value: Variant) -> bool:
	var authored: Variant = default_value(setting)
	if is_level(setting):
		return is_equal_approx(float(value), float(authored))
	return value == authored

# --- typed façades, for callers that know their row's kind ---
#
# EACH ONE REFUSES THE OTHER KIND'S ROW (#647), because the coercions underneath are silent and the
# damage is not. `bool(1)` and `bool(2)` are both true, so a caller left on is_on after a row became
# a choice reads every non-zero option as ON; set_on writes a BOOL into a choice row, which
# choice_of then reads back as `int(true)` = 1 and load_state re-reads the same way, so the wrong
# value survives a relaunch consistently wrong. #418's conversion escaped that only by RENAMING its
# setting, i.e. by remembering to; this makes the next one refuse on its own.
#
# The WRITERS refuse outright rather than degrade -- a bad read is one wrong frame, a bad write is a
# cfg the player carries between sessions.

static func is_on(setting: Setting) -> bool:
	if is_choice(setting):
		push_error("PlayerSettings: %s is a choice row -- read it with choice_of" % _name_of(setting))
		return false
	if is_level(setting):
		push_error("PlayerSettings: %s is a level row -- read it with level_of" % _name_of(setting))
		return false
	# TEXT is refused HERE rather than left to the bool() below, and it is the sharpest of the three:
	# `bool("")` is false and `bool("Dave")` is true, so an unnamed player would read as OFF and a
	# named one as ON, plausibly, forever (#1049).
	if is_text(setting):
		push_error("PlayerSettings: %s is a text row -- read it with text_of" % _name_of(setting))
		return false
	return bool(value_of(setting))

static func set_on(setting: Setting, value: bool) -> void:
	if is_choice(setting):
		push_error("PlayerSettings: %s is a choice row -- write it with set_choice" % _name_of(setting))
		return
	if is_level(setting):
		push_error("PlayerSettings: %s is a level row -- write it with set_level" % _name_of(setting))
		return
	if is_text(setting):
		push_error("PlayerSettings: %s is a text row -- write it with set_text" % _name_of(setting))
		return
	set_value(setting, value)

static func choice_of(setting: Setting) -> int:
	if not is_choice(setting):
		push_error("PlayerSettings: %s is not a choice row -- read it with is_on or level_of" % _name_of(setting))
		return 0
	return int(value_of(setting))

static func set_choice(setting: Setting, value: int) -> void:
	if not is_choice(setting):
		push_error("PlayerSettings: %s is not a choice row -- write it with set_on or set_level" % _name_of(setting))
		return
	set_value(setting, value)

static func level_of(setting: Setting) -> float:
	if not is_level(setting):
		push_error("PlayerSettings: %s is not a level row -- read it with is_on or choice_of" % _name_of(setting))
		return 0.0
	return float(value_of(setting))

static func set_level(setting: Setting, value: float) -> void:
	if not is_level(setting):
		push_error("PlayerSettings: %s is not a level row -- write it with set_on or set_choice" % _name_of(setting))
		return
	set_value(setting, clampf(value, min_of(setting), max_of(setting)))

# CLEANED ON BOTH SIDES (#1049): set_text stores _clean_text's answer, which trims, and this read
# cleans again because a cfg is a text file the player can open, so a 900-character name is reachable
# input rather than a bug. The settings page copes with the trim on write by leaving its text box out
# of the per-frame reconcile while it has focus (SettingsScreen); otherwise typing "John " would put
# "John" back under the caret and a two-word name could never be typed.
static func text_of(setting: Setting) -> String:
	if not is_text(setting):
		push_error("PlayerSettings: %s is not a text row -- read it with is_on, choice_of or level_of" % _name_of(setting))
		return ""
	return _clean_text(str(value_of(setting)), max_length_of(setting))

static func set_text(setting: Setting, value: String) -> void:
	if not is_text(setting):
		push_error("PlayerSettings: %s is not a text row -- write it with set_on, set_choice or set_level" % _name_of(setting))
		return
	set_value(setting, _clean_text(value, max_length_of(setting)))

# What a text row is allowed to hold. Control characters go rather than being escaped: this value
# rides a ONE-LINE Discord message and a JSON field, and a newline in it would break the first into
# a shape nothing downstream expects. Mentions are already disarmed at the transport
# (ReportUploader sends allowed_mentions.parse = []), so markdown in a name is cosmetic only.
static func _clean_text(value: String, limit: int) -> String:
	var out := ""
	for i in value.length():
		var c := value[i]
		# Everything below space, plus DEL. `strip_escapes` would also eat the trailing space a
		# typist is mid-word on, which is the thing the read-side trim is careful to keep.
		if c.unicode_at(0) >= 32 and c.unicode_at(0) != 127:
			out += c
	out = out.strip_edges()
	if out.length() > limit:
		out = out.substr(0, limit).strip_edges()
	return out

# The enum member's own name, for an error a reader can act on. Same spelling the cfg keys use.
static func _name_of(setting: Setting) -> String:
	return Setting.keys()[setting]

# --- registry introspection (used by SettingsScreen) ---

static func title_of(setting: Setting) -> String:
	return str(DEFS[setting]["title"])

static func desc_of(setting: Setting) -> String:
	return str(DEFS[setting]["desc"])

## Which widget this row wants. Asked of the table itself rather than a second `kind` field.
static func is_choice(setting: Setting) -> bool:
	return DEFS[setting].has("options")

## A LEVEL row -- a slider. `step`'s presence is the marker, the way `options`' is for a choice.
static func is_level(setting: Setting) -> bool:
	return DEFS[setting].has("step")

## A TEXT row -- a box the player types into (#1049). `max_length`'s presence is the marker, and it
## is the cap as well, so the widget and the store read ONE number.
static func is_text(setting: Setting) -> bool:
	return DEFS[setting].has("max_length")

static func max_length_of(setting: Setting) -> int:
	return int(DEFS[setting]["max_length"])

static func min_of(setting: Setting) -> float:
	return float(DEFS[setting]["min"])

static func max_of(setting: Setting) -> float:
	return float(DEFS[setting]["max"])

static func step_of(setting: Setting) -> float:
	return float(DEFS[setting]["step"])

## The labels, in the row's own enum order. Read-only — it is the const's own array, and that is
## deliberate: these are canon, not a caller's scratch list.
static func options_of(setting: Setting) -> Array:
	return DEFS[setting]["options"]

# --- persistence (keyed by enum NAME, so the cfg is human-readable and reorder-proof) ---

static func load_state() -> void:
	_loaded = true
	_state.clear()
	if not persistence_enabled:
		return
	var cfg := ConfigFile.new()
	if cfg.load(config_path) != OK:
		return
	for setting: Setting in DEFS:
		var key: String = Setting.keys()[setting]
		if not cfg.has_section_key(CONFIG_SECTION, key):
			continue
		var value: Variant = _read(setting, cfg.get_value(CONFIG_SECTION, key))
		# A stored DEFAULT is dropped, set_value's rule applied to a cfg written before it (#648):
		# the next save writes the file without the key, and the player follows the next default.
		if value != null and not _is_default(setting, value):
			_state[setting] = value

# One saved value, read back as its row's kind, or null where it means nothing.
static func _read(setting: Setting, raw: Variant) -> Variant:
	# A LEVEL is answered FIRST, because the toggle branch below coerces with bool() -- which would
	# read any saved volume back as `true` and lose it silently, consistently, across every relaunch
	# (#647's shape, from the persistence side). CLAMPED rather than defaulted, unlike the choice
	# branch: an index outside the options list means nothing, where a volume outside the range means
	# the nearest end of it.
	if is_level(setting):
		return clampf(float(raw), min_of(setting), max_of(setting))
	# TEXT is answered before the toggle fallback below, for the reason the LEVEL branch states one
	# comment up and more bluntly: `bool("Dave")` is true, so a saved name would come back from disk
	# as `true` and be lost on the first relaunch -- silently, and consistently (#1049). CLEANED
	# rather than trusted, the level branch's clamp in its other form: the cfg is a text file the
	# player can open.
	if is_text(setting):
		return _clean_text(str(raw), max_length_of(setting))
	if not is_choice(setting):
		return bool(raw)
	# The cfg is a text file the player can open, so an index out of the options list is reachable
	# input rather than a bug. Null, so the default shows instead of trusting it.
	var picked := int(raw)
	if picked >= 0 and picked < options_of(setting).size():
		return picked
	return null

static func save_state() -> void:
	if not persistence_enabled:
		return
	var cfg := ConfigFile.new()
	for setting: Setting in _state:
		cfg.set_value(CONFIG_SECTION, Setting.keys()[setting], _state[setting])
	cfg.save(config_path)

# --- test seam ---

## Wipe runtime state and skip disk I/O so suites stay hermetic. Call in before_test().
static func reset_for_test() -> void:
	persistence_enabled = false
	config_path = "user://settings_test.cfg"
	_state.clear()
	_loaded = true
