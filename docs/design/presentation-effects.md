# Presentation & effects — the HD-2D idea wall

**Status: an idea wall plus two locked decisions.** *(It has outgrown the name: the Decisions section below now holds twenty-six built or ruled sections and most of this file, and the idea wall is the four Tiers after it.)* Solicited by the dev on 2026-08-12, the day Stage 0 (#203) passed its GO gate: *"a full thought experiment, all ideas on the wall."* Nothing below the Decisions section is a commitment — it is the candidate pool for #176's stage 5 and beyond *([#176](https://github.com/Phaazoid/Godoiosis/issues/176) closed 2026-10-08; an idea from the pool is now filed as its own issue when it is taken up, as #551 and #1460 are)*, kept so it can't evaporate from chat. The look-dev scene (`Scenes/LookDev/LookDev.tscn`) is the standing playground where any of it gets prototyped before it's real — and since #212 (2026-08-15) the **Moods tab** in the dev-tools window tunes the *shipping* view live, so a value on this wall can be judged on a real board rather than in the diorama. **It is a playground, not a scratch scene ([#393](https://github.com/Phaazoid/Godoiosis/issues/393), 2026-08-19)** — seven presentation suites *(nine now, plus a law test)* fixture on it, `Battle3D.tscn` loads its MeshLibrary, and `BoardMirror`/`BoardOverlays` read textures out of `Art/LookDev/`, so it is edited with the same care as shipping code. Its four moods stopped being a second copy at the same time: `look_dev.gd` held them as a hardcoded `PRESETS` table, seeded from the same values four of the twelve `LookPreset` files now carry, and it resolves them by NAME through `LookKnobs` instead.

**Canon checked through #1489 (2026-10-24); #1509 (a drawn weather leaves the look preset alone) folded in 2026-10-27; #894 (the ground ghost over the aim fill) folded in 2026-10-30; #1601 (a cancelled first aim takes its ground ghosts) folded in 2026-11-03; #1315 (meshlib item ids are stable by name) folded in 2026-11-05; #1506 (a body the ice holds, drawn frozen into it) folded in 2026-11-07; #1660 (the snows' rules) folded in 2026-11-11; #1660 slice 2 (the wind a rule beside its look) folded in 2026-11-12; #1657 (drowning becomes its own state) folded in 2026-11-12; #1319 slice 8 (Smoked on every list of a unit's states) folded in 2026-11-30; #965 (a Wounded unit bleeds) folded in 2026-12-25; #1094 (a unit in Crisis shows glowing veins) folded in 2026-12-26; #1630 + #584 (frozen tiles get their own ice) folded in 2026-12-25; #1538 and #1460 (ozone and heat haze on crisp tiles) folded in 2026-12-26; #1308 (ball lightning) folded in 2026-12-26; #551 (dust motes) folded in 2026-12-26; #1766 (the look zoomed out, the opening on the deployment zone) folded in 2026-12-27; #1758 (an outline on every unit, and the minimum units are kept at) folded in 2026-12-28; the flat 2D view is a dev tool (#292) folded in 2026-12-29; #227 (path arrow styles, swapped live) folded in 2026-12-29.**

---

## Where a presentation value is authored (#272, #373, #380; two PAGES per row since #902, 2026-09-12)

A tuned value has **five** possible homes, and picking the wrong one is how a value ends up with
nowhere to live. The question to ask is *who is allowed to disagree about this?*

| home | who may differ | surface | stored in |
|---|---|---|---|
| **mission mood** | one board vs another | Moods tab | a `LookPreset` a `ScenarioData` names (#253), or the DEFAULT every board with no named mood wears (#386) |
| **game constant** | nobody, ever | Game tab → *Save to source*, **or** Tiles tab → *Save game-wide defaults* for the seven world-construction rows | the declaration that authors it — an `@export` default, a `static var`, one entry of `BoardOverlays.LAYERS`, or one entry of `PlayerSettings.DEFS` for a knob the player also moves ([#394](https://github.com/Phaazoid/Godoiosis/issues/394)) |
| **per tile** | one tile vs another | Tiles tab → *Save tile fields* | a TileSet custom-data column |
| **per authored attack** | one attack vs another, for an effect the attack PLAYS | Attack Editor → its element's look section | a shared `EffectLook` the attack names ([#900](https://github.com/Phaazoid/Godoiosis/issues/900)) |
| **per weather** | one weather vs another | Project → Weather | its `WeatherLook` file (`Resources/WeatherLooks/`); the page edits its `WeatherRules` file beside it, which is a rule rather than a look ([#1260](https://github.com/Phaazoid/Godoiosis/issues/1260), [#1324](https://github.com/Phaazoid/Godoiosis/issues/1324)) |

The attack row is the first whose owner is a piece of **content** rather than a board,
a mission or a tile type — see *An ATTACK may author what its element looks like* below for what
makes a value eligible for it, which is the line between an effect's RULE and its LOOK. The weather row ([#1260](https://github.com/Phaazoid/Godoiosis/issues/1260), 2026-10-08) is the newest.

The middle row is the one that was missing until #272, and its absence is what both tickets were
actually about: prop geometry and the whole fire block are world construction rather than mood, so a
preset was never the right store for them — they are the same in every mission forever. #373 found
the same hole one shelf along and closed it the same way, for everything that had been excluded from
presets by name: board markup and its colours, the unit readout, camera *handling*, the brush ghost.
Each population left `LookKnobs.KNOBS` entirely rather than being filtered out of presets, which is
what makes "a mission cannot restyle the game" structural instead of a list someone maintains — and
with the last of it gone, `PRESET_EXCLUDED` had nothing left to name and was deleted. The look table
is now scene mood entire, so a knob added to it joins presets automatically and correctly.

The middle row briefly read "Game tab *or* Objects tab" while the Objects tab still held the
world-construction globals; #380 moved those (and the fire block, and the four lamp defaults —
which had NO surface anywhere) into the Game tab, so each row was one tab again. The lamp defaults
also gained the setter-plus-sweep the geometry globals already had, so tuning one re-lights every
standing lamp instead of waiting for a repaint (#264's born-dead slider, closed for lights).

**[#902](https://github.com/Phaazoid/Godoiosis/issues/902) (2026-09-12) sent seven of them back to
the tile's own page, and the distinction that makes that compatible with #380 is STORE versus
PAGE.** The dev's ask was findability — *"the look values for objects on their individual pages, so
that they are easier to find"* — and what moved is the table row, not the answer: a
`ObjectKnobs.GLOBALS` row is the same `node:property` shape `GameKnobs.KNOBS` holds, saved through
the same `KnobSource` into the same `@export` declaration, and `BoardMirror._resolved` is still the
only place a global and a per-tile override meet. #380's real finding — *two stores, declared* —
is untouched; only one of them changed which page draws it. The Objects tab became the **Tiles**
tab in the same ticket, because it lists 36 named tiles rather than 25 props.

**What that costs, stated rather than solved:** a global is now reachable from every tile page that
falls back to it, and it is still one value — *Grass tuft scale* moved on `grass_weed`'s page moves
`tall_grass` too. Three things carry that and none of them is the storage, because there is nothing
per-tile about it to store: the page reads narrowest scope first under section headings that name
what each moves, every row wears `GameKnobs.declaration_tip`'s GAME-WIDE line (one sentence, one
home, both pages), and the Save that writes them is a separate button from the one that writes the
tile.

**A THIRD store joined that page with them, and it is not a presentation value at all**: the burn
clock and spread reach of the ground a tile is made of, which live in an ignition `.tres` and are
scoped per `Terrain.Kind`. See [terrain.md](terrain.md)'s #902 banner note, *the ground's burn rules have a SURFACE*.

### A value the PLAYER also moves sits on both sides of the split ([#586](https://github.com/Phaazoid/Godoiosis/issues/586), 2026-08-27)

Camera pitch is the first one, and it is worth stating because the table above reads as though every
value picks exactly one home. Pitch picks two, and the question *who may disagree about this?* is what
separates them:

- **Where the board is composed** — one mission vs another — is mood: `CameraRig3D.board_pitch_degrees`,
  the Moods tab's *Board pitch*, carried by a preset.
- **How far a hand may take it from there** — nobody, ever — is a game constant: the Game tab's
  *Tilt limit: shallow* / *Tilt limit: steep*, beside orbit sensitivity with the rest of camera
  handling. A mission may not re-teach the controls.

**What makes the pair work is that the live angle is DERIVED and neither knob names it.** The player
tilts, so `_process` eases `CameraRig/Pitch.rotation_degrees.x` every frame — and a knob naming a
property the game writes back per frame is exactly the slider that moves and silently reverts, which
is the one failure a tuning panel cannot survive. So the Look knob was **re-keyed off the node onto
the rig's own export** (13 preset files migrated with it), and the node became the sum the way
`position` became `_aim + _lift` in #520 (a flourish addend joined them in diff 2b, on the same rule).
The baseline is authored, the deviation is the player's, and
R is the one gesture that puts the deviation back — Q/E stays a yaw realign, so tilting to read a hole
and then turning to see its other side keeps the angle (dev, 2026-08-27).

**The generalizable rule: before giving the player a hand on a tuned value, check whether a knob
addresses the property directly — and if it does, split it into an authored baseline and a derived
live value rather than letting two writers share one field.**

### One value, one store, however many surfaces show it ([#422](https://github.com/Phaazoid/Godoiosis/issues/422) core, ruled 2026-08-28)

The section above is a value the player moves *along a different axis* from the dev. This is the
other case: a value they move **the same way**, shown in both a dev control and a player one. The dev's
ruling, in his words: *"if there is a setting in both dev and player controls, I don't want them to
ever disagree. If one knob is changed and the option exists elsewhere, I want that knob changed too."*

**A control that appears on both surfaces does not own its value.** It reads and writes the one store,
and every other surface showing it follows. There is no dev copy and no player copy.

**This REPLACES what #422's own body proposed**, which was *the dev's value is the DEFAULT, the
player's is an OVERRIDE layered on top* — an `INHERIT`-style two-level read modelled on `ObjectKnobs`.
Two levels is exactly how the two come to disagree, so the ruling refuses the layering rather than
specifying it.

Battle zoom was already right, which is why this generalizes an existing precedent rather than
inventing one: the Game tab's picker writes the real `PlayerSettings` value, and `visual-clarity.md`
had already stated the reason — *writing the real setting is what stops the panel drifting from what
the player gets*. What the ruling adds is that **the surfaces must RE-READ**, which was a live bug:
the dev panel built its control once and nothing refreshed it, so changing the setting from the pause
menu left it stale *and showing the wrong column of knobs*. Both surfaces poll now — the store's own
doctrine (*"callers poll it; there is no changed signal"*), so no new seam.

**One refinement the wording does not itself reach**, recorded here rather than improvised later: for
a value with *both* a source declaration and a per-player cfg, "never disagree" cannot mean one storage
location, because the dev's lives in source and the player's in `user://`. It means **one live runtime
value**, and **eligibility moves the value's home**: the moment a knob becomes player-facing,
`PlayerSettings` owns it and the dev panel writes *that*, with the authored default being the `DEFS`
literal saved to source.

**Still nothing exercises it — and the case named here as the one that would did not.** *(Something does now: [#394](https://github.com/Phaazoid/Godoiosis/issues/394) (2026-09-01) moved the unhovered-bar-numbers knob into `PlayerSettings.UNHOVERED_BAR_NUMBERS`. The Game tab writes the real preference, and its Save writes the `DEFS` default through `KnobSource`'s third shape. See [visual-clarity.md](visual-clarity.md) → *Every bar, if the player says so*.)* This paragraph
predicted #422's reticule colour would move its home; it does not, because it turned out not to be this
section's case at all. See *The aim palette* below, and take the correction as the general lesson:
**which section a value belongs in is decided by whether the dev and the player move it along the SAME
axis, and that is worth asking again at build time rather than inheriting from the filing.**

**Captured 2026-09-03 (scratchpad, not decided): the HOVER-UNTIL-APPEAR delay is the next candidate, and
it arrives asking for the shape the ruling forbids.** The dev's filing (2026-08-22, [#467](https://github.com/Phaazoid/Godoiosis/issues/467)
round 3) was *"maybe hover until appear time should be a dev mode toggle"*. Today the action ring's readout
waits out `gui/timers/tooltip_delay_sec` — the **project** setting the inspect panel's own tooltips already
read, chosen deliberately (*"same amount as in the inspect menu"*, `ActionMenuController.hover_delay`), so
there is exactly one number and no second seam. A dev toggle would be a second writer of it. Three things
worth having written down before anyone builds it:

- **It is arguably a PLAYER setting, not a dev one.** A slow reader and a fast one want different waits —
  the same argument that put `CAMERA_PAN_SPEED` / `MOUSE_SENSITIVITY` / `CAMERA_SMOOTHING` in
  `PlayerSettings` as `Scale` choice rows (#394). If that is the call, *eligibility moves the home* exactly
  as this section says, and it needs **no new widget kind** — unlike the reticule colour, which is why this
  is the cheaper first exerciser of the two.
- **The store is a THIRD kind, and that is the part worth knowing.** Every value this page has ruled on so
  far lives either in a source declaration (`@export`, a `static var`, a `LookPreset`) or in
  `user://settings.cfg`. This one lives in `ProjectSettings`, and **Godot's own tooltip machinery reads it**.
  So "one live runtime value" here means whoever wins has to keep the project setting itself in step rather
  than shadowing it, or the ring's readout and every built-in `tooltip_text` drift apart — which is the exact
  drift the single-store choice was made to prevent.
- **The dev-toggle form is refused, not deferred.** Under the ruling there is no version of this where a dev
  control and a player control hold different waits; if the dev wants a short one while authoring, he moves
  the one value.

### The aim palette: the player picks BETWEEN authored sets ([#422](https://github.com/Phaazoid/Godoiosis/issues/422), BUILT 2026-09-01)

**The player chooses WHICH palette; the dev goes on authoring what is IN one.** Two different axes, so
this is the camera-pitch case above and not the one-store case — which is what kept it small: the store
gains a single ordinary CHOICE row (`PlayerSettings.AIM_PALETTE`, #418's kind, no new widget and no
third row kind — the store had two at the time; [#136](https://github.com/Phaazoid/Godoiosis/issues/136)
added a LEVEL for volume later, which does not touch this) and not one colour leaves `OverlayManager`.

**DEFAULT IS NOT A ROW IN `AIM_PALETTES`, and that is the load-bearing part.** It falls through to the
authored statics — what the Game tab's knobs write and what Save-to-source authors. A copied row would
be a second answer to *what colour is an attack reach* and would go stale the instant a knob moved, so
the table holds the ALTERNATIVES entire. The fork lives inside the two accessors
(`attack_reach_color` / `aim_fill_color`) and nowhere else. There were three until #1057 part 2 retired
the footprint's breathing pulse and its derived low point, `aim_pulse_color`: the travel-order flash
below only whitens the live fill, so it has no colour of its own to fork.

**A colour knob therefore moves the DEFAULT palette alone** (dev, 2026-09-01: the alternatives are
authored in source and nowhere else). With another palette live the three aim rows are inert — correct,
and #264's born-dead slider unless the panel says so, which is why the Game tab wears a polled NOTICE
naming the live palette. A LABEL, never a control: offering a picker there would put a second writer on
a player setting, which is exactly what the ruling above refuses.

**...and the inertness is this palette's, not every palette's** ([#685](https://github.com/Phaazoid/Godoiosis/issues/685)
round 5). These alternatives RE-AUTHOR their colours, which is what strands the knob. A palette
whose values are semantic can ADAPT the authored ones instead and strand nothing — see *A palette can
ADAPT instead of re-authoring* below, and note it names widening this vocabulary (#675) as the place
to ask whether attack-vs-heal is semantic in the same way.

**Scope is the reach pair plus the footprint** (dev's call). A watch aim keeps `WATCH_REACH_MODULATE`
under every palette, pinned so a half-widening is loud. Worth a look in play: the watch's red-orange
and the colour-blind palette's vermillion are neighbours, where against the DEFAULT red they were tuned
apart — widening the vocabulary belongs to
[#675](https://github.com/Phaazoid/Godoiosis/issues/675), which inherits that measurement.

**Two doors it needed, both found rather than reasoned about.** `_ready` paints the two aim layers, so
it reads through the accessors — with it reading the statics directly, three suites were **33 cases
green** between them, both ends correct and nothing connecting them (#103's shape); it is pinned now by
`tests/ui/test_aim_palette_reaches_the_board.gd`, whose whole fixture is choosing the palette BEFORE the
scene is instantiated. And the layers are otherwise painted only on entering an aim and leaving one, so
`SettingsScreen` re-applies through `refresh_aim_colors` on close — the door the Game tab's colour knobs
already use. The footprint layer is shared with `PICKING_TARGET`, so a rescue or squad-up pick is drawn
on it having never aimed at all, which is what makes both doors reachable rather than theoretical.

**No test says what any colour is.** Every expectation derives from the accessors, so the dev may retune
all four authored colours *(three since #1057 part 2 retired the pulse)* and the palettes themselves without reddening anything.

### The aim FLASHES in the order the attack travels ([#1057](https://github.com/Phaazoid/Godoiosis/issues/1057) part 2, BUILT 2026-09-22)

**Every aim footprint flashes, tile by tile, in the order the attack reaches it** (dev, #1054 ruling
19: *"For true aoe, they all flash together. For swings, they flash in the order the attack
travels"*). A true AoE flashes at once; a swing from the attacker row by row moving away; a swing
placed at range ring by ring from the impact; a single-target swing along every path at once,
stopping where it hits, a revisited tile flashing on each visit; and a shock's current after the blow,
one hop per step (ruling 29). It replaced the whole-layer breathing pulse, which moved only when the
attack hit the ground; the victims' own sprite pulse is unchanged.

**The look is a WHITE flash over the steady fill** (ruling 27, chosen off a rendered mockup over
"light up from dim" and "fill, hold, clear"): the footprint rests at its plain aim colour, so the
covered tiles stay readable between flashes, and each tile goes white on its step and falls back.
That it only ever ADDS white is what made the whole thing one channel per tile, and what lets it sit
on any palette, heal or watch fill without a colour of its own.

**Who owns what.** The ORDER is geometry and the cut: `Conduction.Sweep.steps` is filled beside
`cells`, from `Reach.travel_steps` for the area kinds and from the gather's own cut for paths.
`AimFlash2D` is the CLOCK and the 2D renderer; it lives under Game, so the modal freeze holds it still.
`OverlayMirror` copies its per-tile levels into the AIM quads each frame through
`BoardOverlays.set_cell_colors` and keeps no clock of its own, which is #176's authority rule and why
the pause menu stills both views at once. Five `GameKnobs` rows under Aiming: time between steps,
flash length, rest before the loop repeats, brightness, and the still's brightness.

**What the aim DROPS flashes too** ([#1058](https://github.com/Phaazoid/Godoiosis/issues/1058) D2b,
ruling 52). A payload's tiles are INSET squares, the aim's yellow a size smaller, and each LEVEL
flashes together one step after the level above it: level k at the aim's last step + k. They ride the
same clock and the same one-channel rule: the steps arrive with an `insets` list beside them, and the
flash whitens the inset square rather than the whole tile. In 3D they are their own layer
(`Layer.PAYLOAD`), lit from the same `levels()` as AIM. A sixth Aiming row sizes the square; its colour
is the footprint's own. The rule and the resolve behind it are in [weapons.md](weapons.md) → *Payloads*.

**Photosensitivity (#217) holds it still, GRADED IN WHITE** (ruling 28): the first step palest, each
later one less, the last step plain, and a true AoE plain throughout, since it has no order to show.
The mockup first drew the grade as dimming the later tiles; that needed a second per-tile channel in
both views, and the dev took the one-channel version.

### The player SCALES what the dev authored ([#394](https://github.com/Phaazoid/Godoiosis/issues/394), BUILT 2026-09-01)

**A third shape, and it is the one #394 was filed without.** That ticket asked whether a value can live
in both places — dev default and player setting — and the [#422](https://github.com/Phaazoid/Godoiosis/issues/422)
ruling answered *no, it moves*. The camera-handling knobs are neither: the dev authors `pan_speed_screens`,
`orbit_sensitivity`, `zoom_step_share` and `smoothing` (renamed from `pan_speed`/`zoom_step` by #1280, when both became per-screen shares), and the player picks a **step that multiplies them**.
So nothing leaves `GameKnobs`, Save-to-source is untouched, and the ticket's own framing — *five rows
move to `PlayerSettings`* — is wrong about what shipped.

Stated as a rule: **a value can be scaled from the player's side without leaving the dev's.** It is the
palette's different-axes case one turn further on. The palette asks *which authored set*; this asks
*how far from the authored number*, which is the same fork wearing arithmetic.

**Its advantage over the palette, and the reason to reach for it first:** a multiplier never makes a knob
inert. Dragging *Pan speed* while the player is on Slow still moves the board, just scaled — where a
palette leaves three colour rows tuning a set nobody is looking at. What the Game tab has to say is
therefore the *other* half: while a step is off Normal the dev is tuning a base he is not feeling, and a
value that felt right ships a factor away from what a Normal player gets. One polled clause per row that
is off Normal, from the store's own title and `CameraRig3D.scale_of`'s own factor.

**AMENDED by [#685](https://github.com/Phaazoid/Godoiosis/issues/685) round 5** — see *A palette can
ADAPT instead of re-authoring* below. The inert-knob cost is re-authoring's, not the palette's.

**`NORMAL` is absent from `SCALE_FACTORS` and falls through to 1.0** — `AIM_PALETTES`' rule, for the same
reason: a factor of 1.0 written down is a second answer to what *unchanged* means. Factors are **per
setting**, seeded identically, because `blend = 1 - exp(-smoothing * delta)` is nonlinear and the step
that feels right on smoothing is not the one that feels right on pan speed.

**Three rows over ONE enum** (`PlayerSettings.Scale`), each with its own labels — *Slow/Normal/Fast*,
*Low/Normal/High*, *Cinematic/Normal/Snappy*. Deliberately not called `Pace`: `Pacing` is the beat table,
and two camera-adjacent names one letter apart is a trap for whoever greps next.

**Two things are deliberately OUT.** `glide_smoothing` answers how a shot TRAVELS when playback moves the
camera — direction rather than comfort, and its own declaration already keeps it separate from the input
rate — so welding it to the smoothing row would hand the player a dial on the end of every Execute. And
the four **limit** rows (both tilt clamps, pan margin *(pan stray, `pan_stray_screens`, since [#879](https://github.com/Phaazoid/Godoiosis/issues/879))*, zoom-out slack) stay dev-only: a player widening
the steep limit is not choosing a preference, they are choosing to see billboard art from overhead.
`playback_distance` left the group entirely — it is authored direction, and sits on the Playback tab now.

**The rig reads its orbit rate ONCE for both axes.** Turning and tilting are two halves of one drag, so a
player's sensitivity has to reach them by the same number; scaling only one is a diagonal drag that
CURVES, which no straight-line case can see. `tests/presentation/test_camera_scale.gd` drives an
equal-magnitude diagonal at every step and asserts the ratio — and with the pitch read reverted, 27 cases
of `test_camera_rig` stayed green while that one failed.

**The flat 2D view is untouched**, and that is a declared divergence rather than an oversight:
`CameraController.move_speed` / `scroll_speed` are separate exports in no knob table at all, so the
preference moves the 3D rig only. Widening it is [#292](https://github.com/Phaazoid/Godoiosis/issues/292)'s
business.

**Every save that can overwrite asks first (#380's convention, dev: "anything that can overwrite
settings should").** Every tool's Update — load-gated *and* confirmed — plus the Game tab's source
save, the Tiles tab's tileset save, and the Moods tab's *Update default* (#386, confirmed but not
load-gated: there is one default and it is always the target, so what the ask guards is "not yet"
rather than "the wrong file"); `DevWidgets.confirm_overwrite` is the shared wording. Save
As is the one save that never confirms, because `refuse_existing_file` makes it structurally unable to
overwrite anything.

**And every save says whether there is anything to do** (#389): a panel holding unsaved changes
wears `Save *`, via `DevWidgets.mark_unsaved`. It never disables — Save As is legitimate on a clean
panel, and a greyed Save would bury the precise "nothing has moved" its handler already reports.
The three knob panels answer `has_unsaved_changes()` differently (Moods and Game diff a baseline,
Objects has none since its edits land in the live TileSet), which is why they shipped as one
ticket rather than three improvisations. *(Since [#1376](https://github.com/Phaazoid/Godoiosis/issues/1376) (2026-10-22) Moods and Game latch a dirty flag on any change. The Tiles page, Objects then, keeps three: its tile fields', its ground rules' and its game-wide defaults', the last judged against a baseline.)*

**And a knob page must not dictate the window's WIDTH** ([#403](https://github.com/Phaazoid/Godoiosis/issues/403),
2026-08-21). `DevWidgets.add_knob_scroll` is the one answer to how a knob page scrolls — the
ScrollContainer plus the row VBox inside it, which Moods, Game and Objects each built identically.
Its horizontal axis is `SCROLL_MODE_AUTO`, and that is the fix rather than the tidy-up: **a
ScrollContainer with an axis DISABLED declares its content's full width as its own MINIMUM**, so a
panel pushed its widest row all the way up to the window. An `add_color` row is 841px — label 190,
swatch, and four 0-255 slider/SpinBox pairs whose SpinBoxes measure **87 each however small a
minimum they are asked for** — against the 678 a 900-wide window left a page, so the six colour
sub-tabs ran off the right edge while every other page fitted. Scrolling costs nothing at the
default size (the rows still EXPAND to fill a window with room) and degrades to a scrollbar rather
than to silent clipping when the window is dragged narrower. Measurement moved the fix: an
`HSplitContainer` does **not** squeeze its first child, so the tool tree was never displaced and
the split-offset clamp the report proposed would have fixed nothing.

**A search box sits at the window's top right** ([#1184](https://github.com/Phaazoid/Godoiosis/issues/1184),
2026-10-01), and it finds a page by reading the BUILT window, never the knob tables: a tab is a
leaf or a sub-tab title, a section is a label `DevWidgets.add_heading` tagged, and a value is the
first Label of a row that also holds an input (or a label/input pair in a grid, or a CheckBox's own
text). So a new page is searchable with no entry anywhere, and a row the page HIDES is never
offered (dev ruling: search offers what you would see if you went there). Its stated limit is the
same fact from the other side: it finds what is built, so the Unit Editor offers nothing until a
unit is clicked. `DevOverlay.reveal(control)` is the one door to bring a control into view. **And
only the mouse changes the page**: the tool tree and every sub-tab bar take no keyboard focus,
because a focused Tree moves its selection on the arrow keys and on letters (`allow_search`), so C,
the brush's turn key, landed on Characters. `tests/dev/test_dev_page_keys.gd` walks the built
window for anything that could.

**A global is the DEFAULT, an object may override it** (dev, 2026-08-16). `BoardMirror` is the only
place that resolves the two, so nothing downstream knows a global exists.


### A palette can ADAPT instead of re-authoring, and then no knob is inert ([#685](https://github.com/Phaazoid/Godoiosis/issues/685) round 5, BUILT 2026-09-04)

**This amends *The player SCALES what the dev authored*, above.** *"A palette leaves three colour
rows tuning a set nobody is looking at"* is true of `AIM_PALETTES` and is **not** true of palettes as
such — it is the cost of **re-authoring**. The action-queue dock's second palette derives its element
colours from the same seven `ElementPalette` statics *(nine since Corrosion, [#811](https://github.com/Phaazoid/Godoiosis/issues/811), and Heat, [#1320](https://github.com/Phaazoid/Godoiosis/issues/1320))* the dev's knobs write, so dragging *Fire* moves
both palettes, and the Scale row's advantage over a palette shrinks to just the arithmetic.

**The fork is whether the value is SEMANTIC or a ROLE**, and one palette usually holds both:

| | example | how the alternative gets it |
|---|---|---|
| **semantic** | *Fire is orange* | **ADAPT** — carry the meaning-bearing property through untouched, derive the rest from the ground |
| **role** | *the text that reads against the card* | **AUTHOR** — near-white on slate becomes near-black on cream, and an inversion has nothing to derive from |

For a colour that means to be a value of `Color.h`; the ground decides value and saturation. So
`QueueStyle.PALETTES` holds 22 *(34 today)* authored chrome roles and **no element colours at all** — those go
through `element_ink`, which is `ElementPalette`'s answer with its weight adapted. Two projections of
one store, not two stores (Law #4).

**Ask it of the aim palette before widening that vocabulary** ([#675](https://github.com/Phaazoid/Godoiosis/issues/675)):
attack-vs-heal is arguably semantic in the same way, and if it is, the colour-blind palette could
adapt rather than re-author and the three aim knobs would stop going inert. That is a design question
about what those colours MEAN, not a mechanical one — do not assume the answer from this entry.

**What survives unchanged from #422:** DEFAULT is a FALL-THROUGH and never a table row, for exactly
the same reason in both files — a copied default drifts, and it orphans the knob that writes the
original. And the re-apply act on `SettingsScreen`'s way out is now a *pair* *(four today: the aim colours, the queue, the dock and the info card)*: **any surface painted
on an EDGE rather than polled needs the settings page to fire that edge**, and the queue dock's
chrome was the sharper case, since it had only ever been painted in `_ready`.

**Its own cost, stated:** the two values that turn an element colour into ink (`PARCHMENT_INK_DEPTH`,
`PARCHMENT_INK_SATURATION`) are themselves inert while the default palette is live — #422's problem
one level in. That is acceptable where the original is not, because you tune them while *looking* at
the palette they belong to, and the dock repaints under the slider.
### GLOW IS TWO QUESTIONS, and only one of them can be per-source ([#420](https://github.com/Phaazoid/Godoiosis/issues/420), 2026-08-21)

The dev's ask was *"the glow settings belong on the Fire tab"*, and the ticket was filed as a
composed-VIEW question — one page showing rows from two knob tables, each still saving to its own
home. **That framing was wrong, and re-deriving from the code is what showed it.** The rows it
proposed to compose are the wrong rows.

| | what it is | scope it can have | where it lives |
|---|---|---|---|
| the bloom **pass** | `WorldEnvironment.environment:glow_*` — one screen-space post-process | scene-wide. **Cannot** be per-source: there is one Environment per board | Moods → Post, **mission mood, and staying there** |
| what a source **throws into** it | `emission` + `emission_energy_multiplier` on the source's own material | genuinely per-source | the source's own table |

The second row **had no knob anywhere**. Fire's was four hardcoded values — `Color(1, 0.55, 0.15)`
and `2.5` in the flame material, plus `Color(1, 0.62, 0.3)` for the light it casts, while props
have had a tunable `prop_light_color` since #380. So the only glow-shaped dial in the whole panel
was the scene-wide one, which is exactly why it got reached for: the dev went looking for *make the
fire glow harder* and found *make the whole image bloom harder*.

**The fix was therefore to ADD the missing knobs, not to move any.** `flame_glow_color`,
`flame_glow_energy` and `flame_light_color` are Fire-group rows beside `flame_light_energy`, its
natural neighbours — and once they exist, the thing being tuned next to the flame IS a Fire-table
row. **No cross-table view is needed, and none was built.** *Do not build one on spec.*

The coupling to know: `glow_hdr_threshold` is a silent gate — emission below it does not bloom at
all, so raising a source's glow under a high threshold makes it brighter without haloing. Both
ends carry a tooltip pointing at the other; it is not an argument for moving a row.

**The underlying complaint stands and is unresolved**: the tabs are organised by *where a value is
stored*, the dev tunes by *what he is looking at*. #420 answered it the cheap way — group the rows
better (see the Elemental tab below) rather than invent cross-table views. Expect it again.

**CASTING LIGHT AND GLOWING ARE DIFFERENT QUESTIONS, and only the second constrains the form.**
A light is its own node — parent an `OmniLight3D` beside anything and it lights the scene, whatever
the thing beside it is drawn as. Making the ART itself glow is emission, and emission is a
**material** property, so it is only available to something that has a material.

**A `Sprite3D` does not.** Measured 2026-08-21: `SpriteBase3D`'s entire surface is `modulate`,
`shaded`, `alpha_cut`, `alpha_scissor_threshold`, `alpha_antialiasing_*`, `billboard`, `cast_shadow`,
`gi_*`. Very likely why #324 built the flame as a `MeshInstance3D` + `QuadMesh` +
`StandardMaterial3D` in the first place. So **a thing that should GLOW needs a form that can emit**,
and authoring `prop_lit` on a `BILLBOARD` tile gets the `OmniLight3D` and silently **no glow from the
art** — a half-working state with no warning, worth a `BoardLint` check once more than one tile can
get it wrong.

**Three tickets sit on this split, and it is what separates their costs:**

| | casts light | its art glows |
|---|---|---|
| **fire** (#324, #420) | yes, always did | **yes** — it is a `MeshInstance3D` already, which is why #420's emission knobs were cheap |
| **the lamp** ([#454](https://github.com/Phaazoid/Godoiosis/issues/454)) | yes, since #255 | **no** — a `BILLBOARD` prop is a `Sprite3D`; this is the whole reason that ticket pairs the glow with the model |
| **carried gear** ([#320](https://github.com/Phaazoid/Godoiosis/issues/320)) | **buildable today** — the light is a sibling node, so `UnitSprite3D` being a `Sprite3D` does not block it | **no, and doubly so** — the sprite has no material, *and* a unit is ONE sprite, so there is no staff-head to emit separately even if it did |

That last row is the useful one: **#320's cast-light half is unblocked and its glow half is a
different feature**, needing the carried item to be its own drawn thing rather than pixels inside the
unit's sprite. Do not let the second silently ride in on the first.

Their shared question is **where a light source's values live**, and there are already three homes
(a `BoardMirror` global default, a per-type TileSet column, and the `LookPreset` a mission wears).
Carried gear must land in one of those shapes rather than inventing a fourth — Law #4, flagged on
#320 at filing and now concrete, since #454 pins the prop side.

**Which is why lamp emission is [#454](https://github.com/Phaazoid/Godoiosis/issues/454) rather than
part of #420**: closing that gap on the billboard path means changing the node kind, and the dev's
own plan retires that form (*"I don't like lanterns as a billboard… the current setup is wholly
temporary"*). The census is what makes the consequence exact — **two** `BILLBOARD` tiles exist
(Lantern, Tree) and **exactly one tile is `prop_lit`: the Lantern**, so moving it to a solid form
leaves **zero lit billboards** and nothing waiting on that path. On the block path emission is a
`set_surface_override_material` over a duplicate of the generator-baked material, per surface —
no node-kind change, no test rewrites, no UV question, roughly a third of the cost, and it survives.

*(The estimate this replaces said converting the billboard path "touches every tree, banner and
fence". Wrong — fences are `PLANE` and already go through the meshlib block path. #263's precedent:
an assumption reversing under measurement, in the direction that made the work smaller, which is
the direction nobody checks.)*

### The Elemental tab (#420)

`Fire` and `Cover` both map to an **Elemental** sub-tab of the Game tab. Cover moved off *World*
because #326 already ruled it the same kind of thing — a terrain STATE whose art draws objects —
and the two now sit together. Frozen tiles joined them as the *Ice surface* group (#1630).

It stays a SUB-TAB rather than its own tree leaf, and that is the storage rule again: elemental VFX
are game constants, so they want `GameTool`'s existing Save-to-source. A separate leaf would need
its own panel and its own save — a duplicate seam for nothing. A new element is one `GROUP_TABS`
line.

Shock arrived beside them at #887 and split into **six groups** at #900 — the strike, the current,
one bolt, the screen flash, sparks, the crawl — all on this tab. Thirty-five rows under one heading
was past the ~15 where Water took its own sub-tab, and the split does double duty: the Attack
Editor's per-attack look sections are those same groups, read off the same table, so the two panels
cannot arrange the values differently (see *An ATTACK may author what its element looks like*).

**A tab named for a category with two members is a promise, not a category** *(It has grown well past two since: the shock's six (#887, #900), #358's five unit groups and #965's Wounded one are among them. #455 is still open, for what nothing draws yet: embers over a long fire, a reflective FROZEN, and states that do not exist yet.)* — what keeps it is
[#455](https://github.com/Phaazoid/Godoiosis/issues/455), the board channel of *elemental state made
visible*. Its strongest single item is that **BLAZE and BURNING are still visually identical** (moot since #890 retired BLAZE: there is one fire, and how long it burns is the ground's)
(#174's one-texture ruling; #324 recorded not fixing it as deliberate), i.e. two mechanically
different states the board refuses to distinguish. **Its sibling is
[#358](https://github.com/Phaazoid/Godoiosis/issues/358), the UNIT channel** — built for Wet and
Chilled, on the sprite in its slice 1 and around it in slice 2 (see *A unit WEARS its element
state*) — and the two are named together
because they can disagree: a CHILLED unit wearing a frost sheen while standing on a FROZEN tile drawn
as a flat blue quad was two answers to one idea, until the tile got ice of its own (#1630). That is why #358's grill REFUSED a frost blot under
a Chilled unit: it would have been a second answer beside FROZEN ground. What #358 settled for
intensity (a lit tint plus glowing marks) is the doctrine here too. Restraint governs both
(dev, #346): *effects in the correct places rather than everywhere* — "the tab looks empty" is not a
reason for a state to earn one.

**A knob written once at build needs a SWEEP or it is not a knob**, and this ticket paid it twice.
`_rebuild_fires()` was already the answer for the five geometry knobs (#324); emission and the
light's colour join them. It also caught an existing one: **`flame_light_range` had shipped with no
setter**, so dragging it moved nothing on a board already alight — `_animate_flames` refreshes
`light_energy` alone and the props sweep walks `_props` by design. `flame_light_energy` keeps no
setter on purpose: the animation loop re-reads it every frame, and a second path to one property is
a second authority.

**INHERIT is zero, and that is forced rather than chosen.** `TileData.has_custom_data` answers
whether the *layer* exists, never whether *this tile* wrote to it, so an unauthored field arrives as
its type's own default and the sentinel has to BE that default. A `Color` layer's default is opaque
black, not transparent — so blackness means inherit there, since a black light is the same non-value
a zero energy is. The cost is that a literal zero is not authorable, which for these fields is no
cost: `prop_lit = false` already says "no light", and better.

**Which props glow is CONTENT** — it lives in the tile's own `prop_lit` column. It used to be a
hardcoded name list in `BoardMirror`, which is exactly the shape Law #4 warns about: a fact the
content layer should hold, sitting in a script because that was where the first reader stood.

---

## Decisions

### Two presentations, parallel stacks (dev, 2026-08-12)

The HD-2D presentation (#176) is built as its own parallel stack. **The flat-2D game stays alive, playable, and untouched** — the experimental sandbox, the test harness's home, and the dev tools' host. No feature-parity obligation in either direction. **Ruled again 2026-12-29 ([#292](https://github.com/Phaazoid/Godoiosis/issues/292)): the flat view is a DEV TOOL ONLY for now.** A new feature does not have to work there, a gap is not a bug, and a new 3D-only look no longer needs declaring on #292. Bringing it up to parity stays a far-future idea.

- ~~A launch-time chooser (which battle scene Mission Select boots) arrives around stage 4~~ — **SETTLED 2026-08-14, and the answer is no chooser: the game always boots into 3D.** `Battle3D.tscn` is the `main_scene`; it hosts `Main.tscn` and the existing **F4** toggle is the whole 2D escape hatch. The dev declined a title-screen 2D button for now: *"the 2D mode is an afterthought at this point — the development will be focused on the 3D version, and if there's extra time somehow, the 2D version can catch up."* The parallel-stacks doctrine above is unchanged; what changed is which stack is the default, not whether the other still runs.
  - `Battle3D.auto_play` defaults **false** so the hosted game opens **Mission Select** for itself. True is a dev shortcut that jumps straight to `mission_path`, and shipping with it on would skip the title screen, the mission list and Load Game.
  - The cost, paid immediately: **`Main` is no longer at `/root`**, so `game.gd`'s absolute `/root/Main/DevOverlay` lookup returned null and F1 went dead in the 3D build. Now relative. Any other absolute `/root/...` path inside the game subtree is the same bug waiting.
- **No formal BoardView interface up front.** The interface direction is right, the up-front project is not: an interface designed before its second implementation exists gets shaped wrong. Stages 1–4 build presentation-neutral seams (cell↔world, picker, facing, overlays), each stage leaving the sim/view boundaries it touches cleaner — by stage 4 the interface exists *de facto* and formalizing it is a rename, not a refactor. (The `HoverPresenter`/`MainActionMenu`/`OrderExecutor` extractions are the precedent: extract when the tangle earns it.)
- **The trailer beat** — opening on the flat 2D game, then dramatically becoming HD-2D — stays achievable: a capture cut works today; the live version (both stacks reading one sim, crossfade) becomes a small job once stages 1–4 exist. *(They exist. No issue owns the live crossfade; [#209](https://github.com/Phaazoid/Godoiosis/issues/209)'s theater mode names the trailer beat as one thing a replay could render through both stacks.)*
- **Elevation in the 2D style (dev ruling, 2026-08-12):** *"a Z level is just a variable"* — 2D spritework can emulate elevation (the FFT/Tactics Ogre lineage proves it: sprite offsets, stacked tile sides, drop shadows), so rules-level elevation (#116) does **not** retire the 2D side. The honest difference is cost, not possibility: the 3D board renders height structurally for free; the 2D board pays an authored-cleverness tax per effect — and with no parity obligation, that tax is optional per feature. *"With a little bit of cleverness, any effect can work in both styles."*

### The 3D view is solo-playable, and the 2D game is its UI (#222, stage 4c, 2026-08-13)

Stage 4b made the 3D view playable by keeping the whole 2D render as a corner picture-in-picture — a declared crutch. 4c retires it. **The hidden 2D game is now the UI surface**: its container covers the window at native scale over a transparent viewport with its board visuals hidden, so every Control draws over the 3D world and takes physical clicks natively (real tooltips, menus placed at the real cursor, the `ModalLock` click path untouched). Consequences worth knowing:

- **Board markup mirrors, it is not reimplemented.** `OverlayMirror` polls `OverlayManager`'s retained state each frame and diffs it into `BoardOverlays`/`UnitMirror` — no trigger-site hooks, and the 2D stays the one authority for every cell set, texture, tint and animation (the aim's travel-order flash is `OverlayManager.aim_flash_levels()`, polled). The parallel-stacks doctrine holds: two representations, one declared authority.
- **A diff key must cover everything the render reads, and markup is drawn through TWO stores ([#308](https://github.com/Phaazoid/Godoiosis/issues/308), 2026-08-16).** The 2D is the authority for *which* cells are marked; `BoardHeights` decides how each one is *drawn* — the tilt a fill lies at (#281) and the surface a flame stands on. Neither is in a cell list, so a **rise painted onto a cell whose elevation does not change** left `_fill`'s `Array[Vector3i]` byte-identical and the quad kept its old tilt. The rule: a poll that draws through a second store **gates on that store having changed**, never on a copy of what it reads — a copied key is a second spelling that goes stale again the moment the render grows an input. `DirtyCells.version` is that gate, a monotonic count beside the cell list, non-consuming so it does not touch `battle3d`'s ONE-CONSUMER claim on the list itself. Coarse on purpose (any height edit re-pushes every fill layer) because height edits are authoring events, and the alternative pays per cell per layer per frame forever.
- **Overlays render UNSHADED** (dev ruling): gameplay markup must never read as terrain, which is why fills are unshaded quads rather than Decals — a Decal's albedo modulates the lit surface by construction.
- **Markup LIES ON the surface it marks; anything that STANDS on one stays upright ([#281](https://github.com/Phaazoid/Godoiosis/issues/281), 2026-08-15).** Dev: *"they should be flat against the ground, even on slopes."* `BoardSpace.surface_transform` is the one answer to how a flat thing lies on a cell — position *and* orientation, with `surface_point` as its origin so the two halves cannot drift. The tilt derives from `Terrain.gradient_of_corners`, the same call the ramp wedge's own yaw comes from, so ground and markup can never disagree about which way a slope climbs. **A CORNER CELL HAS NO SUCH TILT, and the fold moved to the MESH ([#427](https://github.com/Phaazoid/Godoiosis/issues/427) slice 4 follow-up, found in play).** Four non-coplanar surface points, and an affine transform maps a plane to a plane — so the best-fit plane crossed the ground by a quarter of the climb at every corner, six times `fill_lift` *(at its 0.02 then; about three times since [#710](https://github.com/Phaazoid/Godoiosis/issues/710) slice 4 raised it to 0.04)*, which is what z-fighting on a corner tile's flat half and arrows cutting through it both were. `surface_transform` now returns an identity basis there rather than a tilt it cannot honour, and `BoardOverlays._surface_mesh` gives the marker four vertices at their true heights, split on the diagonal `Terrain.height_at_uv` splits on. Planar cells — flat ground and every cardinal ramp — keep the one shared `PlaneMesh`, so this costs a predicate and nothing else on the boards that exist. A SPRITE's shape travels in its marker entry **alongside** the basis, because the knockback drop pointer carries an orientation of its own and lies on nothing: an absent shape means airborne. Units, flames and props keep reading `surface_point`, and billboards and the hover bracket (a cell *volume*) are declared non-tilting. **The tilt carries a stretch**: a ramp face is 1.414 cells long *(a whole level's climb over one cell; since [#427](https://github.com/Phaazoid/Godoiosis/issues/427) the stretch is derived from the four corners in `BoardSpace.lie_on`, about 1.118 on a half-level slope)*, so markup that only rotated would leave it bare at both edges — stretching is also what makes an arrow foreshorten exactly as the ground under it does. Both values are derived geometry, not taste, so neither is a Look knob. **The tilt is the surface's; the LIFT is not ([#432](https://github.com/Phaazoid/Godoiosis/issues/432), 2026-08-21).** Every ground marker clears the ground it lies on by `fill_lift + sort * lift_step`, and that clearance goes **straight up**, never along the marker's own normal. What the lift buys is a shared *plane* — every marker on a layer the same distance off the ground, which is what lets one ribbon run through several of them — and since `BoardSpace.surface_height_at` already meets exactly at a shared edge, only a **constant** vertical offset leaves the markup meeting there too. Riding the normal instead decomposed on a slope into half up and half *downhill*, sliding every ramp marker `lift·sin(45°)` out of the cell it marks — a gap at the uphill join, an overlap tucked under the downhill one, and layers misregistered against each other in proportion to their own sort, which is the opposite of what #281 chose the normal for. It also made `lift_step`, whose documented job is vertical spacing, silently control horizontal placement on slopes. The price is that a 45° slope's *perpendicular* clearance is `cos(45°)` of the flat ground's — `fill_lift` is the knob if a ramp ever speckles, and the flat ground it was tuned on is unchanged.
- **Path arrows have three styles, swapped live ([#227](https://github.com/Phaazoid/Godoiosis/issues/227), BUILT 2026-12-29; which one stays is the dev's pick).** *Path arrow style* on the Game tab (Markers): **Flat**, on the ground, the look since 4c and the default; **Raised**, the same arrow floating `path_arrow_height` higher; **Leaning**, tipped up to `path_arrow_lean` degrees toward the camera and turning with it.
  - `BoardOverlays._apply_marker` applies it for the `path_style` layer alone. The shove trail (`KNOCKBACK`) stays flat, because its drop pointer joins it at a right angle.
  - A lean stops once the arrow squarely faces the camera (a ramp may face it already), and the arrow rises just enough that no corner dips into its tile, ramps and corner cells included.
  - **What the pictures showed:** a path is one ribbon cut into tile-sized pieces. Flat and Raised keep it whole, over ramps too. Leaning turns each piece about its own middle, so the ribbon breaks into steps wherever it runs toward or away from the camera, and into separate dashes at a diagonal view. A standing form would need one mesh per path, not a tilt per tile.
- **Board clicks skip events entirely.** The picker calls `game._on_left_click` / `_on_right_click` (the dispatchers game.gd's own `_unhandled_input` only feeds), and `game.board_input_delegated` stands the 2D derivation down so one physical click cannot act twice. That bool is the whole arc's only game.gd input edit; unset, the flat 2D game is bit-for-bit unchanged — **all hosting mutations are runtime**, never authored into `Main.tscn`.
- The corner PiP survives as a **dev debug view** (F4 *(Shift+F4 now: plain F4 swaps to the flat 2D game, `DevController._handle_view_key`)*), not a player-facing mode. The launch-time chooser named above is still stage 4d *(settled at 4d as no chooser at all: see the struck line above)*.
- **A mirror that copies a FLAG inherits every writer of that flag — mirror the QUESTION instead ([#232](https://github.com/Phaazoid/Godoiosis/issues/232), found in play, 2026-08-14).** 4c copied `$MapSprite.visible` to get planning-ghost parity, and `Unit._show_downed_sprite` writes that same flag for an unrelated reason (swapping in the separate downed art) — so going down made a unit vanish from the diorama one line after the mirror had correctly given it the downed pose. The fix is Law #4 at the source: `UnitVisuals.projected` is now declared, so the two questions stop sharing storage. The twin, same commit: the faction tint is set on the **Unit node** and 2D multiplies it down the tree for free, so copying only the child's `modulate` left every enemy un-reddened in 3D — the mirror takes the product. **The general rule for anything polling the 2D: copy what the 2D *renders*, not the field it happens to be stored in.**
- Both of the above were **green under the suite**: `test_downed_and_death_reconcile` asserts the texture swap and passes against a unit nobody can see. Parity tests have to assert what reaches the screen.
- **Draw ORDER is part of the mirror's contract, and the 2D's z-order is the authority for it** (found in play 2026-08-14: freeze icons drew over path arrows and planning ghosts). `BoardOverlays.LAYERS`' `sort` had terrain state at the top of its range while the 2D puts it at `TERRAIN_Z_INDEX` — *above the board, below unit sprites* — with arrows above that. The two orders are now tied together by a test that reads both sides, so retuning a sort is free but **contradicting the 2D reds**. Beneath that sits a structural rule the 3D had simply been missing: **`BoardOverlays.UNIT_RENDER_PRIORITY` puts every unit sprite above every overlay layer by construction** — the twin of the 2D's "tile overlays sit below `Unit.BASE_SPRITE_INDEX`". Planning ghosts are `UnitSprite3D`s, so they inherit it; before it they were priority 0 and *arrows* drew over them too, which nobody had reported yet.
- **The ground ghost left the terrain state's slot ([#894](https://github.com/Phaazoid/Godoiosis/issues/894), 2026-10-30).** An aim now ghosts what its forecast would leave on the ground (`game.preview_ground`, off `previewed_plan()`), and a ghost under the aim's own fill could not be seen. So it draws **over the aim fill and under the arrows** in both views: in 2D at the hover overlay's z, with tree order deciding the tie (hover, then the icons, then the arrows); in 3D as `Layer.TERRAIN_PREVIEW` at sort 5 on plane 4.5, between AIM (4) and the arrows (6), off the target-pick plane (5). `test_board_overlays.gd` pins the new slot, and the live terrain state keeps the old one. In 2D the aim flash whitens over the ghost during a flash; in 3D the flash is the AIM fill beneath it. **Leaving the aim puts the queued plan's ghosts back, or clears the layer when nothing is queued ([#1601](https://github.com/Phaazoid/Godoiosis/issues/1601), 2026-11-03):** with nothing queued there is no active squad, so `exit_current_mode`'s queue refresh never ran and a cancelled first aim left its fire on the board; that path now asks `preview_ground()` itself.
- **Anything that starts writing depth must first be checked for COPLANARITY — the two failure modes are opposite, and fixing one hands you the other** (fire, 2026-08-14, twice in one day). A flame that did *not* write depth lost to whatever did, which is how a body lying in fire swallowed it. Switching it to `TRANSPARENCY_ALPHA_DEPTH_PRE_PASS` fixed that and immediately produced the worst z-fighting on the board, because a centred 0.7-tall quad lifted 0.35 has its **bottom edge at exactly y = 0** — coplanar with the tile it stands on, seen at the grazing angle a pitched camera looks from. Harmless for as long as it stayed out of the depth buffer. The clearance is now a **clamp** (`BoardMirror.flame_base_lift`), not a default, so no authored knob can put the quad back in the ground *(while `flame_writes_depth` is on, the only time the clamp applies; that knob ships off)*; that is the flame's twin of `BoardOverlays.fill_lift`, and **every new depth-writing surface owes the same check**. **So does every surface drawn on top of another one — the corner CAP ([#427](https://github.com/Phaazoid/Godoiosis/issues/427), found in play 2026-08-25).** A cap sits on a column whose top block reaches exactly the cell's surface, and an OUTER corner's own surface has a whole triangle at that same height — three corners at the low side — so the cap and the block drew the same grass into the same plane. Fixed by *not drawing it twice*: **a cap draws nothing in its own floor plane**, which is the rule its side walls already followed. The tell that it was a mesh bug and not a markup one: it appeared on corner tiles and never on a wedge, whose low side is an EDGE with no area. **Two faces had to go, not one, and removing the first is what proved it** — the top triangle and the bottom QUAD both lived in that plane, and taking only the triangle handed the whole area to the quad. A back-facing polygon rasterises to no pixels, so the shimmer became **holes straight through the board**: when a coplanar pair resolves in favour of something that is then culled, the artefact is not a fight you can see, it is an absence. **Which way a duplicated face points decides only what the bug LOOKS like — so a coplanarity check has to count UP and DOWN faces alike, and skip degenerate zero-area triangles or it reds on correct geometry.** The residual — a flame and a unit sprite are both camera-facing planes through the same point, so they are coplanar by construction wherever a unit stands in fire — outlived both attempts, and **it is not a trade between two artefacts, which is what this bullet claimed until 2026-08-15 ([#298](https://github.com/Phaazoid/Godoiosis/issues/298))**. Both are `BILLBOARD_FIXED_Y` quads whose origins share the cell's X/Z, and a Y-billboard yaws about its own origin — so they are not two planes sitting close together, they are the **same plane**, and the flame fights the sprite whichever way `flame_writes_depth` is set. Swallowed ([#243](https://github.com/Phaazoid/Godoiosis/issues/243), closed — it stopped reproducing) versus speckled (#298, live *then; closed 2026-08-16*) is which way per-fragment precision fell, not a mode anyone picks. `flame_lift` reaches neither, because **Y is the one axis that cannot separate two vertical coplanar planes** — so the fix has to be geometry that separates them: an offset toward the camera, non-billboarded fire, or the particle version already on the Tier 1 wall below. **#324 took the first of those, and the reason it is a fix rather than a number is that it is recomputed every frame from the LIVE camera** — a baked offset is a guess about where the viewer is, and free orbit is exactly the thing that invalidates a guess. See *Fire is an effect, not a sprite* below.
- **A BURIED face is still a DRAWN face, and at an axis-aligned yaw a whole row of them lands on one scanline ([#559](https://github.com/Phaazoid/Godoiosis/issues/559), 2026-08-26).** The bullet above is about two surfaces meeting in a PLANE; this is its sibling one dimension down — two surfaces meeting along an EDGE. Every ground block emitted all six faces with no knowledge of its neighbours, so a side quad's top edge sat exactly in the top face's plane, where the neighbouring cell's top face also ends. Four surfaces, one line, and a pixel centre landing on it could be won by the dirt. **What made it a BUG rather than noise is the camera:** off-axis those wins scatter across scanlines and read as texture, while at yaw 0/90/180/270 an entire row of cell borders projects to a single screen row and the scatter becomes a clean brown hairline across the board — and `CameraRig3D.align_to_detent` snaps to exactly those yaws on the enemy phase, so the game drives itself into the triggering pose. Diagnosis rule worth keeping: **a CONSTANT artefact colour, unchanged by whatever is behind it, rules out every shading cause at once** (cascade banding, AO, depth haze all MODULATE the pixel underneath) and proves something is being drawn; and tracing a terrain edge THROUGH the artefact separates an overlay from a seam between two renders. The fix is geometry again, never a number: the sides now stop `BoardSpace.SIDE_RIM` short of the surface and a RIM wearing the TOP material closes the gap, so the surface still meeting the neighbour at a border is ground-coloured and a residual tie is invisible. Dropping the sides without the rim would have opened a band at every cliff crest — and since the same ticket put `cull_mode` back to `CULL_BACK`, that band would read as a hole through the board rather than as an inside face. **Culling had been silently insuring every open shell in the meshlib**; `_form_mesh`'s deliberate one is now pinned rather than merely argued.

### The camera contract, amended: free orbit rests, Q/E realign (#176 stage 4d, 2026-08-14)

The original contract locked **"yaw snapping in 90° steps"**. The dev asked the sharper question — *do we need to snap to anything at all?* — and the answer from the code was no:

- **Sprite facing never depended on it.** `UnitSprite3D.facing_flip_for` judges each step against the **live** camera basis, so it is correct at any continuous yaw today; the future `frame_for(unit_facing, camera_yaw)` seam quantizes the *relative* angle internally.
- **"Units can't hide behind terrain" is helped, not threatened** — free rotation reaches every angle rather than four.
- The genuine cost is **texel shimmer at off-axis rest**, which is aesthetic and about the *resting* pose, not about what happens mid-drag.

**So: yaw orbits freely and rests wherever the player leaves it; Q/E step to the next 90° detent, realigning in one press.** The crisp axis-aligned pose is now an affordance rather than a cage. A corollary the amendment forced: facing was only re-judged when a unit *moved*, so any rotation left standing sprites facing the old angle — snapping never protected against that either; the mirror now re-judges on camera turn.

Bindings are knobs, not canon: `orbit_button` was built to default to middle-drag so right-click could keep its press-to-cancel meaning, with the click/drag threshold built so flipping it was an inspector change. **The dev flipped it to right-drag after playing it (2026-08-14)** — *"you don't need to drag the mouse when canceling orders, so the overlap is a non issue"* — which is the knob working as intended; cancel now fires on release-under-slop, and moving the binding back moves it back to press. **Middle is no longer free since [#1037](https://github.com/Phaazoid/Godoiosis/issues/1037):** `pan_button` sits on it (the grab pan), and orbit wins a button both knobs name, so moving orbit back to middle also means moving `pan_button`, or the pan becomes unreachable while Controls still lists *Middle-drag: Pan*. **The overlap did cost something, in a place that quote was not about ([#1081](https://github.com/Phaazoid/Godoiosis/issues/1081), 2026-09-27):** a cancel on the RELEASE splits one physical right-click across two consumers. The action ring backs out on the press and frees itself, so nothing was left to catch the release; it reached a board at rest and undid the newest order, and whether it did depended on whether the player's PREVIOUS right-button gesture had been a click or a drag, since that was the travel the rig still held. The rule lives where the verdict is made: `CameraRig3D.last_gesture_was_click()` answers false for a release whose press the rig never received, so a press any surface consumed cannot come back as a board cancel. It is not a "the ring is open" gate on the board, for two reasons: by the time the release arrives the ring has already freed itself, and joining `menu_is_up()` would lock pan, orbit and zoom while the ring is up, which #471 rules out.

Also settled here: **the camera follows the action by mirroring the 2D camera** (which `AIController` already pans to each acting squad *(since [#987](https://github.com/Phaazoid/Godoiosis/issues/987) that opening pan is `OrderExecutor._frame_the_walk`'s, reading `AI_SQUAD_PAN` for an AI pass and `PLAYBACK_PAN` otherwise)*) rather than growing a second follow seam — so `Pacing.AI_SQUAD_PAN` keeps one number and one reader, and the 3D inherits the 2D's easing exactly. The gate is `ai_locked` *(`playback_locked` since [#520](https://github.com/Phaazoid/Godoiosis/issues/520), which also covers one squad's resolution pass)*, deliberately *not* the broader board lock, which also covers menus. **Entering an AI turn also squares the camera up** *(since #520, entering any playback shot does, the player's own Execute included: `battle3d._apply_shot`)* to the nearest detent (dev call, 2026-08-14): free orbit is the player's, but an enemy phase reads on an axis-aligned board. It fires on the *edge* into the turn rather than every frame, so the day orbit is allowed to stay live under an AI turn it squares up once instead of fighting the drag.

**The mirror reads the 2D camera UNCLAMPED** ([#974](https://github.com/Phaazoid/Godoiosis/issues/974), 2026-09-29). Under a 3D host the 2D camera is a publisher of where playback looks, not a view anyone sees, so `CameraController.clamp_target_position` stands down while `board_input_delegated` is set, and the one answer to *how far off the board may playback look* is the rig's own per-board `pan_limit`. Before that the 2D pan wall reached every playback aim, and since its bounds were refreshed only at boot and by the dev brush, a wall built for another board pinned a battle zoom four cells off its fight. The wall still binds wherever the 2D camera IS the view — F4's `FLAT_2D` and a bare `Main.tscn` — and there it is refreshed on every `board_loaded`, at the board's real 16 px pitch (it was built at 32, on the false premise that a board cell is two tiles wide). Declared residual on [#292](https://github.com/Phaazoid/Godoiosis/issues/292): the dev-only `CORNER` picture-in-picture can now look past the board edge while it follows an edge unit.

### The camera comes BACK when an order is committed ([#471](https://github.com/Phaazoid/Godoiosis/issues/471), 2026-08-22)

The mirror above answers *the AI is acting somewhere else*. #467's ring raised the other half: the ring
does **not** lock the board, so the player can pan the diorama anywhere while choosing — and then
commit an order that plays out around a unit no longer on screen. **A terminal pick brings the view
back to the acting unit; backing out with no order leaves it exactly where the player put it.** The
dev's line drawn once: *action versus no action*, not board-verbs versus UI-verbs. Inspect and Wait
yank the camera too, and that is a knob to turn in play rather than a rule to guess at.

- **The gate above is untouched, and reaching for it would have been the wrong fix.** `pan_to` moves
  the hidden 2D camera, which under `HD_2D` nobody is looking at, so widening `ai_locked` *(`playback_locked` since #520)* was the
  obvious answer and would have produced a change that runs and does nothing visible ([#103](https://github.com/Phaazoid/Godoiosis/issues/103)'s shape).
  `battle3d` already had a **player-initiated** rig recentre that never touches the mirror — SPACE —
  so this is a second caller of `_center_rig_on(cell)`, and the two guard cases in
  `test_camera_follow.gd` keep saying exactly what they said before.
- **SNAP, not glide** (dev call) — **SUPERSEDED 2026-08-27, and by the same person.** The original
  reasoning was that the rig smoothed yaw and distance but **not position**, so a glide was a
  mechanism to invent rather than a duration to pick. #520 diff 2b slice 1 invented it, on his own
  ruling that a camera on the board must never teleport, and this recentre is one of the four
  callers that changed. What did **not** change is the other half of the bullet, and it is still
  load-bearing: the 2D twin's `center_on_position` sets `lock_manual_input`, refusing the player's
  own camera on the way in, which is the wrong answer for someone who just gave an order — so the
  glide is the **rig's** own channel (`CameraRig3D.glide_to`) and never a hop through that door.
- **`game.focus_view_on(unit)` derives the cell ONCE and emits it.** The **projected** destination,
  which is already what every gate and pick layer means by "where this unit acts from" ([#126](https://github.com/Phaazoid/Godoiosis/issues/126)),
  so a queued move is followed rather than second-guessed. The 2D camera is written there and the 3D
  rig on the signal — one question, two cameras, no second answer about which cell.
- **The 2D write stands down under a 3D host, and that is load-bearing.** `battle3d._update_pointer`
  snaps that hidden camera on every motion purely to park the info card, so writing it from here
  would mis-anchor the card and change nothing else. Same flag, same reason, as the WASD poll's.
- **2D/3D** ([#292](https://github.com/Phaazoid/Godoiosis/issues/292)): both views answer it. `CORNER` deliberately does not — it is a debug PiP whose
  2D camera is already being dragged by the pointer.

**Riding along: the pointer poll re-derives on CAMERA movement, not only on mouse movement.** The
pick depends on both, and the early-out only compared the mouse — so panning the world under a still
cursor left the hover bracket on the cell the pointer had *left*, until you jiggled the mouse. True
of WASD and of SPACE long before this ticket; the return-to-unit is what made it frequent enough to
be worth fixing. It compares the camera's whole transform rather than the rig's position, because
yaw and zoom move the pick too and both lerp for frames after the input that started them.

**The invariant that keeps two authorities apart, worth stating because nothing in the code says
it:** *(The flag below is `playback_locked` since [#520](https://github.com/Phaazoid/Godoiosis/issues/520), and `_board_locked_for_player()` reads it through `playback_owns_board()`; the reasoning is unchanged.)* `_update_pointer` WRITES the hidden 2D camera and `_mirror_camera` READS it, so the two chase
each other to the pan limit if they ever run in the same frame. `ai_locked` opens the second gate and
the board lock shuts the first, so what keeps them apart is that a locked board is implied by
`ai_locked` — which is why, since [#484](https://github.com/Phaazoid/Godoiosis/issues/484),
`_board_locked_for_player()` **reads that flag** rather than only `game_state == AI_TURN`.

**This paragraph used to claim the pair was unreachable, and that claim is what shipped the bug.** It
argued the two are written in one block by `start_faction_turn`, so `ai_locked` without a locked board
could not happen. But `game_state` is TRANSIENT — `set_dev_mode` and `clear_board` both rest it on
`_base_state()` from anywhere — so toggling dev mode mid-enemy-phase (either direction; *off* lands on
`IDLE`) reached it, and the mouse became welded to the camera. **The lesson is the shape, not the
path:** an invariant that holds because of *who writes what, in what order* is a coincidence with good
manners, and the fix is to make the pair unrepresentable rather than to enumerate the ways in. Two
other things that same window opened, both worse than the camera: board clicks stopped refusing during
an enemy phase, and `can_control` returns `true` for *any* unit in `DEV_MODE`, so enemy units became
commandable.

Note the containment is one-way and deliberate. `_mirror_camera` still gates on `ai_locked` alone,
**narrower** than the board lock, because that predicate also covers `MENU` and Mission Select opts out
of the modal lock — mirroring there would yank the rig to a stale 2D position the moment a menu opened.
Widening *it* was the obvious-looking fix and is the wrong one; the two `test_camera_follow.gd` guard
cases still say so.

### The rig aims at the SURFACE, never at the board's ceiling (dev report, 2026-08-23)

Found by playing the section above, and **pre-existing since 4d rather than caused by it** — which
is what made it worth a rule instead of a patch. Recentring on a unit in Level_1 put the view above
them, and *so did the enemy phase*.

`CameraRig3D._aim_at` lifts the opening shot to **the top of the whole board volume** — its own
comment says why: so the pitch looks down at the surface rather than through it. That is right for
FRAMING a board and wrong for LOOKING AT something standing on one, and **nothing ever re-derived
it**: `_center_rig_on` and `_mirror_camera` both kept `_rig.position.y`, so the opening shot's
height was the aim height for the rest of the battle. Level_1 has columns to level 4 and an
authored `camera_start` that froze `aim.y = 5` against a ground surface of `y = 1`, so the look-at
point floated four cells in the air; at close zoom the unit rode off the top of the frame. Prolog
is flat, which is why it never showed there and why the report named two boards and an AI turn.

**The rule: whatever the rig is aiming AT, it aims at the surface under it.** Both readers now do:

- `_center_rig_on(cell)` takes `BoardSpace.surface_point`'s WHOLE answer — the same seam
  `UnitMirror` places the sprite with (#273), so the camera looks where the unit visibly is, ramps'
  half-level rise included.
- `_mirror_camera` takes the continuous twin, `surface_height_at` (#259) *(through `battle3d._aim_over` now, which takes the STAGE's height instead while a fight is on stage: #602 rounds 3–4, 2026-08-29)*. The 2D camera answers
  WHERE and the board answers HOW HIGH; continuous rather than per cell because an AI pan is a
  GLIDE, and a height that stepped at cell boundaries would jolt the diorama mid-beat.

One authority, two entry points `BoardSpace` already ships — not two answers.

**What is deliberately NOT fixed, and is the reason this is a rule rather than a finished feature:**
WASD panning still leaves `position.y` where the last recentre put it, so panning from a valley
onto a hill re-opens a smaller version of the same gap. Making the aim height track the terrain
*continuously* would mean teaching `CameraRig3D` about the board, which it deliberately does not
know (the look-dev scene shares it and has no board at all). Filed as its own question rather than
smuggled in here. *(No issue carries it. Since [#1280](https://github.com/Phaazoid/Godoiosis/issues/1280) (2026-10-09) `CameraRig3D._reseat_pivot` re-seats the pivot on the ground at the centre of the screen whenever the player's hand moves the camera (a WASD hold's start, an orbit or pan press, the wheel, Q/E), so the gap closes at the next touch. A long WASD hold still does not track the ground.)*

**The general shape, worth carrying:** a value that is correct at INITIALISATION and never
re-derived is invisible for exactly as long as its initial answer stays close enough — and a flat
board keeps it close enough forever. Two of this suite's own cases had pinned the inherited height
as CORRECT (`is_equal(Vector3(point.x, before.y, point.z))`), which is how a bug outlives the tests
written over it.

**The opening shot is the player's squad, not the board (dev feel-check, 2026-08-14: fitting all 64×40 of Prolog opened too far out to play from).** These are two different questions and the rig now takes both — `frame(shot, bounds)`: the *shot* is what is on screen at load, the *bounds* are the box the view may never leave, and only the bounds set the zoom ceiling and the pan limit. Solving the ceiling off a close shot would have clamped the player out of ever seeing the rest of the map, which is the same class of bug as the cells-passed-as-a-distance one this stage fixed. Falsification note worth keeping: the obvious test — *are the player's units on screen at load?* — **passes against a window aimed at the board's centre** on both authored missions, because both squads start near the middle. The aim itself has to be asserted, or "opens on your squad" is pinned by nothing.

**With nobody placed yet it opens on the DEPLOYMENT zone ([#1766](https://github.com/Phaazoid/Godoiosis/issues/1766), 2026-12-27).** Fifteen missions stand no player unit until the deployment phase, so the derivation used to give up and open on the whole board (the seven measured sat 41 to 71 away). The zone gets the same width (`opening_view_cells`), at the zone's own ground rather than the board's full height, and the shot is slid back inside the board's edges, since a zone usually sits against one. Those seven open at 36.1 now. The whole board is the last resort: no units and no zone. → [`camera.md`](../architecture/camera.md) → *What a board opens on*

### A mission may AUTHOR where it opens ([#234](https://github.com/Phaazoid/Godoiosis/issues/234), 2026-08-15)

**Two answers to "where does the camera open", declared per Law #4: an authored pose is AUTHORITATIVE, and the squad derivation above is the fallback for a board that authors none.** Same shape as the `objectives`-vs-painted-`zones` guard in [`missions.md`](missions.md). A derivation is the right default and the wrong authored answer — a handcrafted level opens on the gate you have to breach, which is not necessarily where your squad is standing.

`ScenarioData.camera_start` holds it, as a `CameraPose` (aim + yaw + distance). Four things are declared rather than obvious:

- **A pose, not a volume, which is why `frame()` could not be the insertion point.** `frame()` *derives* position and distance from a box and deliberately never touches yaw. Free orbit (above) makes yaw part of what a shot IS, so the shot half needed its own door — `pose(aim, yaw, distance, bounds)`. The **bounds half is the same `rebound()` call**, so an authored start replaces the shot and nothing else moves: ceiling and pan limit stay derived from the board.
- **Yaw is set BEFORE the bounds are solved, and that is load-bearing.** `rebound()` solves the fit through the camera's own basis, so a ceiling computed at the previous yaw is a fit for an orientation the shot will never be seen at. Caught by the equivalence assertion in `test_camera_rig.gd`, not by reasoning. `pose()` also adopts yaw as **home** — R means "back to the opening shot", and an authored one includes its angle — which is the one place it deliberately differs from `frame()`. **A board with NO start calls `face_scene_yaw()` first ([#1766](https://github.com/Phaazoid/Godoiosis/issues/1766))**, or it would open at whatever angle the last board left.
- **A REFERENCE on `ScenarioData`, unlike `look_preset`'s name-only rule (#253).** The difference is whether the resource has a life of its own: a `LookPreset` is a file, so a ref can dangle or silently embed (#177's `unit_data` trap). A `CameraPose` has no file and no existence outside its board — embedding it as a sub-resource on save is exactly the wanted behaviour.
- **A board already authored how WIDE it opens.** `opening_view_cells` is a Look knob, i.e. scene mood, so every `LookPreset` carries it and a board names a preset. `camera_start` is therefore a second influence over a *different* axis (where / which way / how far), not a duplicate — it simply retires the width knob for the boards that use it.

**Nothing validates a start (dev call, 2026-08-15).** A stale aim — the board was edited after the shot was captured — is **clamped, silently**, by the `pan_limit` clamp `_process` already runs and by `set_zoom`'s existing bounds. There is deliberately no validity predicate, i.e. no second answer to "where may the camera be"; re-capture is the fix. Known consequence, accepted: an aim at a *deleted* cell that is still inside the board is not clamped at all, and simply looks at empty space.

**Save/resume: the authored start, every load** (dev call). The camera stays out of the #87 mid-battle snapshot, so a resumed save opens where the mission says rather than where the player left the view — which is #144's *"a menu arrival trusts the file"* read straight, since the file's only camera fact IS the authored start.

**3D only, declared** ([#292](https://github.com/Phaazoid/Godoiosis/issues/292)'s rule: a declared asymmetry is a design, an undeclared one is drift). The flat view has no opening shot to diverge *from* — nothing frames the 2D camera on a board load (the flat view's bounds refresh only pulls it inside the new board's limits, #974), and under `HD_2D` it is dragged around by the 3D pointer purely so the hover card parks against a live view. Serving 2D here would mean inventing a 2D opening shot, derived half included, which is that umbrella's work and not this one's.

Authored through the dev-tools **Scenario tab**: fly the camera, press Capture, save the board. Deliberately not typed in as numbers — and deliberately a field on the capture the tab already owns rather than a new tool. Out of scope but not precluded: the dev's slow orbit-and-descend that *lands* on the start, which is why the pose is one resource instead of three loose floats — a keyframe sequence extends it rather than re-homing three fields that had grown callers.

### The mirror is LIVE, and the turn-boundary approximation is retired (#231, 2026-08-14)

Stage 4a shipped two declared cadences: the board mirrored on `board_loaded`, and tile states re-read at `turn_started`. Both were honest v1 approximations, and both became wrong the moment authoring moved into the 3D view — you painted and nothing happened until F2, which is the round trip the whole dev-tools-in-3D arc exists to kill. They are gone.

**Fire is now reconciled per cell and polled**, so a mid-pass ignition appears when it happens. That also removes the artefact the old cadence produced: a flame that rendered wrong appeared to "come back at the end of the turn" because the *marker* was rebuilt, not the state. Poll rather than signal, and for a reason worth remembering: a `states_changed` signal fires *inside* the resolver's per-effect loop, so it would create and free markers many times within one pass, where a poll coalesces a whole frame into one reconcile.

**Terrain syncs per cell too, but only while `DEV_MODE` is active** — the sim never paints terrain, so the diff stays entirely out of the shipping game. (An engine signal was the first choice and does not exist: `TileMapLayer.changed` does **not** fire on `set_cell`/`erase_cell` in 4.7. Measured, with a property write as the control.)

**That diff used to be a whole-board walk, and the property it bought is now a law instead ([#319](https://github.com/Phaazoid/Godoiosis/issues/319), 2026-08-16).** Re-reading everything every frame caught every writer with *no trigger site to remember*, which was the point — and it cost O(board) per frame, i.e. a whole 60fps budget on Prolog before anyone painted anything. The trade: writes now announce which cells moved (`BoardGrid.paint`/`erase`/`reset`, `BoardHeights.set_cell`), the poll reconciles only those, and the cost goes flat in board size. **The "no trigger site" guarantee did not survive that and was not meant to** — `tests/law/test_board_writes_announce.gd` carries it now, and since [#391](https://github.com/Phaazoid/Godoiosis/issues/391) it has no exceptions: the bulk `tile_map_data` write was one — a property assignment a door cannot cover, made safe by `board_loaded` → `rebuild()` — until the authoring undo needed the same wholesale write and it got `BoardGrid.restore`, which `mark_all`s. Numbers and the two traps — a lowered floor still full-syncs; the board rect grows in place but shrinks by re-deriving — are in [`docs/performance.md`](../performance.md).

Two rules this settled, both general:

- **A repaint can add or erase a COLUMN**, which is what the picker table and the camera bounds derive from — refresh them with it, or the cell you just painted is unclickable. Bounds only, never a re-frame: painting a tile must not yank the camera, matching what `CameraController.refresh_bounds` has always done in 2D.
- **Authoring scaffolding mirrors only while the 2D shows it.** `ZONE_PATROL` (the brush's default kind) and the picked-zone highlight had no 3D twin at all (since [#710](https://github.com/Phaazoid/Godoiosis/issues/710) the highlight is ALSO the play-time leash reveal, so its gate reads *authoring OR revealed* while `ZONE_PATROL`'s stays authoring alone); giving them one means mirroring *cells and visibility*, because the 2D reveals those layers solely while the Tile Brush tab is up. Mirror the question — "should this be on screen" — never the field the cells happen to live in.

### What mirrors for free, and what needs a channel ([#321](https://github.com/Phaazoid/Godoiosis/issues/321), 2026-08-16)

The attack lunge never reached the diorama, and the reason generalizes past this one effect. `UnitMirror` keys on **`unit.position`** — the Unit node — while `UnitVisuals` plays the lunge on **`$MapSprite.position`**, a local offset inside that node. The mirror was faithful and blind at once: it reproduced where the unit *is*, and the lunge deliberately never moves where the unit is. The walk is the counter-example that always worked, because `MovementComponent` moves the Unit node.

**The rule: anything a 2D effect expresses on the Unit node mirrors for free; anything it expresses as a child-sprite offset arrives through `UnitVisuals.animation_offset()`, and that is the whole of the offset channel.** Measured rather than assumed — the rest of the class's vocabulary is `modulate` (already mirrored as the product of both nodes, #222), `visible`/`projected`, `z_index` and `scale`, none of which needs a second answer. The only other writer of that offset is the invalid-order shake, which now crosses too.

Three things were decided here rather than discovered later:

- **Mirroring the offset, not giving the 3D its own playback.** The lunge direction is a **board cardinal** (`GridUtils.cardinal_direction_between`), not a screen axis — in the flat view those are the same thing — so the offset reproduces exactly under any camera yaw, and the 2D stays the one animation authority (#222's ruling). A second playback off the same `AttackAction` beat is what an eventual *real* attack animation wants; it is not what a half-cell lunge needs.
- **The lunge distance stays a 2D value** (`GridUtils.TILE_SIZE / 2`). There is deliberately **no 3D-side multiplier**: a view-local scale would mean the two views disagree about how far a lunge goes, which is the same second-authority problem one layer down. If it reads weakly at the pitched view, move the 2D constant and both views move — the same shape as `OverlayManager`'s attack-reach colour, which the 3D mirrors rather than duplicating.
- **The offset is added LAST, after the step, facing and cell derivations.** Those all read the sprite's position, so folding the lunge in earlier makes an out-and-back swing register as two steps — the unit ends facing backwards — and puts a mid-swing unit on the cell it is leaning into. `UnitSprite3D.art_offset` exists so the board point stays recoverable: position is always *board point + art offset*, one writer.

A 2D y is board **DEPTH**, never height, here as everywhere else on this stack (#263's fence, #280's flowerbed).

### A terrain STATE whose art draws objects takes FIRE's route ([#326](https://github.com/Phaazoid/Godoiosis/issues/326), 2026-08-16)

Burrow's COVER pops up as three mud bumps — the dev's ask, twice: *"cover should POP UP as three individual mud bumps cropping up, NOT the whole sprite rotating vertical"*, then *"burrow terrain should pop like the flowers do."*

**A state is not a tile, so `prop_shape` cannot answer for it** — cover is deposited at runtime through `TerrainStateManager` and has no meshlib entry to bake a form into. The question that *is* already answered is the one fire asked: what does a terrain state look like in a diorama? `BoardMirror` owns the standing form (the flame + light IS fire) and `OverlayMirror` skips that state's flat icon on the LIVE channel while keeping it on the PREVIEW channel, where the ghost is the only warning a queued order gets. Cover is now the second member of that rule; **FROZEN is genuinely flat and stays a ground quad** (it left the layer too at #1630, for ice of its own, and that ice is still flat). So `Layer.TERRAIN` grew no "this state stands up" fork — the state left the layer instead. `OverlayMirror.STANDING_STATES` is the declared list, and it earned being a list at exactly two members (FROZEN is the third).

**The bumps themselves are #280's decomposition, unchanged**: split the drawn pixels into 8-connected clusters and stand each one up at its own place — x from its centre column, z from its **bottom** row, because a top-down drawing's y is depth. One difference is worth stating, because it is where the two arts differ: a **tile** is opaque ground with things drawn on it, so its background colour has to be measured and keyed out; an **icon** already carries its own alpha and is clustered as drawn.

**The art had to answer "three" before the code could.** Measured before building, and it reversed the issue's own premise: `Cover.png`'s three mounds *touched* — one cluster 8-connected, two 4-connected — so the mechanism as shipped would have stood the whole icon up, which is the exact outcome the dev vetoed. Three pixels of seam were erased (dev's call). The general rule: **a decomposition can only find the objects the art separates**, so before reusing one, count the clusters in the art you are pointing it at.

Two smaller rulings ride along. The icon is the **2D's own**, not a 3D copy, so a re-drawn Cover reaches both views — which is also why its `detect_3d/compress_to` had to be cleared in the same diff (#250's trap: first 3D use silently re-imports a shared texture to VRAM + mipmaps, degrading the 2D that draws it too). And `cover_scale` is a **second** knob beside `tuft_scale` rather than a shared one, on the lantern-vs-flame rule: two different objects at two different drawn sizes, and one number would force whoever tunes the second to un-tune the first. (Both were Look knobs until [#272](https://github.com/Phaazoid/Godoiosis/issues/272) moved them to the Objects tab, and both left again — `cover_scale` is a Game-tab global on the Elemental sub-tab since #420, and `tuft_scale` went back to the tile page in #902. See *Where a presentation value is authored* below.)

### Fire is an EFFECT, not a sprite standing on a tile ([#324](https://github.com/Phaazoid/Godoiosis/issues/324), 2026-08-16)

Fire came back in three separate feel-checks — #215's close (*"the fire looks not great"*), the #236/#243 depth fight, then the v0.39.0 playtest (*"the fire effect needs fixing too"*) — and each time it was tuned rather than designed. What shipped until now was **one static `QuadMesh` wearing the look-dev TORCH texture**, 0.5 × 0.7 in a 1×1 cell: no frames, no motion of any kind, and a lamp's art doing duty as terrain fire. The knobs were never the problem; the effect had never been designed, only positioned.

Four rulings, and each is reusable past fire:

- **A cell on fire is not one flame.** `flame_count` quads stand on a ring of radius `flame_spread`, seeded so the scatter is DERIVED from the cell — one tile always burns the same way, no two burn in step, and nothing needs a per-cell store to remember it. The same shape as #280's tufts one level up: *several small things placed across the square* is what reads as the square being the thing, and it is why a single sprite in the middle always read as an object standing on a tile.
- **Motion belongs in the ART, and the art is a sheet.** Eight looping frames generated by `tools/lookdev/gen_lookdev_assets.gd` (analytic, not per-frame noise — every term is periodic in `frame / count`, so the loop closes with no seam), stepped by sliding `uv1_offset` along `uv1_scale`. A shader could have faked fire without any texture, and was rejected for the reason the whole generated-greybox pipeline exists: **when an artist arrives the textures swap and the meshes stay**, and a sprite sheet is what an artist delivers. The sheet imports **lossless with no mipmaps and `detect_3d/compress_to` cleared** — block compression bleeds colour across frame boundaries and mipmaps blend neighbouring frames into each other, which is a hazard a single-image texture does not have.
- **Every strobing effect ships THROUGH #217's switch, never beside it.** `BoardMirror.flame_animated` is that switch's first tenant and its only reader here: off holds the frames still and the light at steady energy — *a still flame, never a missing one*, which is what [#217](https://github.com/Phaazoid/Godoiosis/issues/217) requires of every toggle-off state. It is excluded from `LookPreset` capture, and that exclusion is the sharper half of the ruling: **an accessibility choice is the player's, so authored content must not be able to reach it.** The player-facing half **SHIPPED as #217**: a `PlayerSettings` entry (`PHOTOSENSITIVITY`) the settings screen projects, ANDed with this flag in `BoardMirror._flame_animating()` — one composed reader, declared in the store, never beside the effect.
- **A tuning knob that only applies to the NEXT one built is not a knob.** Fire is reconciled per cell and left standing, so the poll never re-runs on a static board — every geometry value (count, spread, size, lift, the depth switch) re-stands what is already burning through its setter. The animation values need no such thing because the loop re-reads them every frame; that split is worth noticing before adding a knob anywhere that reconciles rather than redraws.

**#298 is addressed here rather than separately, and the redesign alone did not do it.** Scattering the flames off the cell centre helps and does not solve it: a Y-billboard yaws about its own origin, so a flame offset *sideways in screen space* is still in the unit sprite's plane, and which flames those are changes as the camera orbits. The separation has to be along the view — `flame_camera_offset` pushes every flame toward the live camera each frame, which is why it holds under free orbit where a baked number could not. It also delivers what that issue argues is correct anyway: **a body lying in fire now reads as on fire**, because the flame draws in front of it. Verdict is the dev's eye on a burning board; the geometry is what the tests can pin.

**Deliberately not done.** BLAZE and BURNING still look identical (moot since #890 retired BLAZE) — #174's *one Fire texture covers both* stands, and making the permanent state read fiercer is a design call, not a free win (the expressive version, embers + smoke + haze, is already on Tier 1/3 below). Every flame is a quad and a draw, so `flame_count` is the one knob here with a real cost on a heavily-burning board; the answer if that ever bites is [#311](https://github.com/Phaazoid/Godoiosis/issues/311)'s one-mesh-per-cell, not a smaller number.

### A PARTICLE is one emitter told where to spawn ([#656](https://github.com/Phaazoid/Godoiosis/issues/656), BUILT 2026-09-04)

**The project's first `GPUParticles3D`, and the answer [#551](https://github.com/Phaazoid/Godoiosis/issues/551) exists to stop four tickets each inventing separately.** Its deliverable is the dust a tile throws when it lands in the battle-zoom transition; what generalises past dust is below. The dev's own priorities set the shape: *"making it look cool, without making it difficult to run… I want flexibility, and I don't want performance costs."*

**ONE EMITTER PER EFFECT KIND, NEVER ONE PER CELL OR PER EVENT — and `emit_particle()` is what makes that possible.** `restart()` on a shared emitter kills the burst already in the air, so a per-cell effect otherwise needs a pool of nodes round-robined (`HealthBlockDebris`'s slot shape). `emit_particle(xform, velocity, colour, custom, flags)` spawns at an arbitrary transform on a system that is already resident, so twenty tiles landing across three seconds cost **one node and one draw**. This matters because **per-particle cost is ≈ zero and per-EMITTER cost is real** — a GPU particle's only genuine cost is the compute dispatch and the draw, so the failure mode is forty emitters of eight particles, never one emitter of four thousand. For a CONTINUOUS per-cell effect (embers over every a burning cell, ambient motes) the same rule points at the water mask: `BoardMirror._rebuild_water_mask` already pushes a per-cell texture as a global uniform, and a particle shader can read a board mask the same way rather than growing an emitter per cell.

**Three engine behaviours were MEASURED on 4.7.1 rather than assumed, and each one shaped the design.** All three fail silently, which is why they are written down here rather than left to be rediscovered:

- **`emitting` stays FALSE.** `emit_particle()` fires perfectly well on an emitter that is not emitting; setting `emitting = true` **clears every live particle** on the next emit, so a puff already in the air is wiped. There is no state in which a manually-emitting system wants its process material spawning as well.
- **`amount` is a silent cap, twice over.** It is the live-slot count *and* the emission buffer, and `emit_particle` past it is dropped with no error and no warning — measured: with the buffer full, emitting eight more grains changed the rendered frame by nothing at all. So `amount` is sized **from the knobs that determine the overlap**, never authored, or the effect quietly stops on a busy board. Changing it restarts the system.
- **`ParticleProcessMaterial` overwrites `COLOR` and scale.** Per-grain colour does not survive, so colour and size are **one material value each** and `EMIT_FLAG_COLOR`/`EMIT_FLAG_CUSTOM` are never passed. Position and velocity do survive, which is the half that matters.
- **`visibility_aabb` culls the whole system, and its default is eight cells around the emitter.** This is the one that shipped broken, so it is worth stating as the rule rather than as an anecdote: **a particle emitter draws nothing outside its own box, however correctly it emits** — and a board-scale effect emitted from a node at the origin is outside it by default. Measured: **0 lit pixels** for a puff at the diorama, **1248** for the identical burst inside a box that contains it, with a control puff at the origin proving the mesh and material were right all along. **Derive the box from the volume the effect can reach and re-derive it wherever that volume is written** — for the dust that is `battle3d._board_volume()` merged with itself lifted by `stage_offset()`, since the two arms of the transition are a lift apart. *(Since [#1362](https://github.com/Phaazoid/Godoiosis/issues/1362) every effect asks `BoardSpace.effect_volume(board, margin)`, which lifts by `lift_offset()`, where a tear-out WOULD go: the box is swept when nothing is staged, so the live offset lifted nothing.)* Generously grown: an over-large box costs nothing, and a small one costs the entire effect.

**THE SCATTER IS DERIVED, NEVER `randf()` — and on a GPU system that is a choice `emit_particle` hands you for free.** Because the CPU supplies each grain's position and velocity, the whole scatter is ordinary arithmetic a test can state — `HealthBlockDebris`'s doctrine (*"a deterministic scatter costs nothing, keeps RNG out of presentation entirely, and means a test can assert where a cube went"*) kept intact on a system that is simulated on the card. A seeded `RandomNumberGenerator` is not the thing that rule forbids; the global unseeded roll is.

**A SEED POLICY IS PART OF WHAT AN EFFECT IS, and there are three in this table.** The dev asked the question that forced this to be named — *"is there a way to pseudo-randomize the effects? I don't want every particle cloud looking the exact same every time, for some things"* — and the answer is that "every time" means different things per effect:

| policy | seed | who wants it |
|---|---|---|
| **cell** | the cell alone (`BoardMirror._cell_phase`) | a CONTINUOUS state effect — fire. One tile always burns the same way, so a reconcile that re-stands it does not visibly re-scatter. |
| **occurrence** | the cell **and** `BoardSpace.staging_version` (`StagingDust.burst_key`) | an EVENT burst — the slam dust. Different every Execute, different per tile within one, and reproducible, so a replay matches and a case can assert it. |
| **free** | a new one on every deal, from a generator of the effect's OWN (`DustMotes._deal`) | AMBIENT air nobody replays: dust motes. Never the same twice. |

`staging_version` rather than a counter of the effect's own: it already bumps once per landing step and once per `begin_flight`, so it separates both axes and there is no second thing to keep in step or to reset. **Reach for a counter that already exists before minting one.** **Free still never means the global generator**: `GPUParticles3D.restart()` draws its seed from there unless `use_fixed_seed` is on, so the dust turns that on and hands over its own seed (#551, 2026-12-26). (A fourth, which arrived with #358 before the free one was built: **per unit**, a phase from the instance id, for a continuous effect worn by a unit rather than a cell.)

**COPLANARITY IS PAID BY GEOMETRY, as everywhere else on this page.** A grain spawned exactly at `surface_point` is half inside the ground it was thrown off, so a burst lifts by half a grain — a clearance, not a proportion, the same distinction `flame_base_lift_for` draws. Dust draws `TRANSPARENCY_ALPHA` with no depth write, so unlike fire (#236) it never needs that lift *clamped*.

**THE CULL BOX IS WHY "I MAXED THE KNOB AND NOTHING CHANGED" IS A DIAGNOSIS, NOT A COMPLAINT.** Every knob this effect has was tunable, correct and reaching the emitter while the effect drew nothing at all — because the failure was a MULTIPLY BY ZERO downstream of all of them. That signature is worth recognising on sight: when a dial's whole range produces no change, stop tuning and look for the gate, the cull, or the visibility flag between the value and the screen. It is the same shape as #264's born-dead slider read from the other end, and the same shape as the camera-cuts-ahead experiment that made a knob inert in #602 round 3.

**What a test can and cannot see, stated rather than implied by a green run ([#506](https://github.com/Phaazoid/Godoiosis/issues/506)'s law).** A GPU particle is never read back, so no case asserts that a grain was drawn or moved or read as dust — that is the dev's eye, exactly as fire's is. What IS pinnable is every CPU-side decision (the burst function is pure and static), plus **the wire**, which is reachable headless: `_drive_transition` runs off `battle3d._process`, so a flight driven by hand and then given idle frames is advanced by the real driver. The wire case has to leave the crossing frame to the DRIVER — a setup that advances past the landing itself consumes it, and then proves only that `advance_flight` works.

**`advance_flight` names the cells that landed rather than answering yes/no**, and nothing else can: an exit KEEPS its landed cells in `_flight` holding `_flight_to` (#602 round 7), so `flying_cells()` never shrinks and a frame-over-frame diff reports **zero landings on every exit**; the version bumps once per STEP, not per cell. Law #4 — the bool was a lossy projection of the same question.

**Where a puff GOES is `BoardMirror.surface_point`, which already carries the staged offset** *(since [#1363](https://github.com/Phaazoid/Godoiosis/issues/1363) it is `battle3d._surface_of(cell)`, `BoardSpace.surface_point` plus `BoardSpace.drawn_offset`, so a puff over water lands on the drawn water)*, so the effect is direction-blind and neither arm of the transition needs a rule of its own. **Measured and worth knowing before scoping the neighbours: the EXIT's landings are outside the frustum.** #602 round 7 holds the camera at the diorama through every exit landing (the tiles are watched *falling*, and the flash covers the drop home), so a puff forty units below the aim cannot be seen. #656 inherited *"tiles thud back into their sockets"* from #521, which predates that restaging — the ticket's stated target is a **stale premise**, and the ENTRY is where a slam reads. Left firing on both, because the alternative is a fork whose only content is a fact about today's camera.

**Hitstop is not this effect's problem and IS the neighbours'.** `Pacing.hitstop` has one caller, `battle3d._on_impact` during the action pass; the tear-out is a different phase, so the two never overlap. [#188](https://github.com/Phaazoid/Godoiosis/issues/188) and [#523](https://github.com/Phaazoid/Godoiosis/issues/523) put particles *inside* the pass and owe the measurement — whether `GPUParticles3D` honours `Engine.time_scale`, with `speed_scale` as the wire if it does not. **Measured at #358 slice 2: it does.** The engine hands the renderer the scaled step, and `tools/status_world_probe/` saw 0 pixels move across ten frames at `time_scale = 0` (see *A unit WEARS its element state*), so a particle already in the air freezes with the world and no wire is needed.

**Not gated by [#217](https://github.com/Phaazoid/Godoiosis/issues/217), deliberately.** That switch governs strobe and flicker; dust does neither, and the white-out beside it already reads the setting. Gating a non-flashing effect would be gating by category rather than by behaviour. If a puff ever gains a bright pop or a lit flash, it acquires the gate.

### THE BLOW-LANDED WIRE, and the first attack that draws itself ([#887](https://github.com/Phaazoid/Godoiosis/issues/887), slice 1 BUILT 2026-09-10)

**A presentation layer knew nothing about attacks until this.** The diorama learned that a blow had
landed by watching HP fall — `UnitMirror` polls it and calls `report_impact`, which knows a number
moved and nothing else: not what fired, not which element, not where it was aimed, not whom else it
caught. `battle3d` connected to nothing on `OrderExecutor`, and `ElementalReaction.vfx_tag` had been
declared since the elemental system landed with no reader at all. So an effect that draws the
*attack* had no channel to hear about one, and #884's shock arc — a rule that pulls half a squad
into one volley — played on screen as three unrelated lunges.

**`AttackAction.impact` is that channel, and `OrderExecutor.volley_struck` re-publishes it.** Three
things about its shape are the reusable part:

- **It fires at the PAYLOAD moment**, not at the top of `execute()` — a bolt has to arrive when the
  blow does, and a lunge is a wind-up. Since [#480](https://github.com/Phaazoid/Godoiosis/issues/480)
  that moment is the lunge's PEAK: `play_attack_lunge` returns there and its return leg plays on.
- **It is ABOVE the target block**, so a cell attack (#47, target null) publishes too. Every shock
  rune touches the MAP, so a shock aimed at open water is a legal order that hits nobody and lights
  a whole river; an emit guarded on having a victim would go silent exactly when there is most to
  draw.
- **One blast, one moment.** The `is_secondary_hit` gate lives on the action beside the readiness,
  vial and watch spends rather than at the subscriber, because it is the same rule they enforce.
  A payload LEVEL (#1058, ruling 51) still emits once per payload volley, so each blast draws its own
  bolt, but with nothing shoved it plays in one frame, and `AudioDirector.play` sounds the same cue
  once per frame, so the level is one sound.

The event carries the `AttackAction`, which is what makes it worth building once: everything an
effect could want is already stamped on one — the aim, the attack, the footprint, and now the
current's own route tree.

**The current is a TREE, and it is stamped rather than re-derived.** `Conduction`'s flood always knew
which live cell it reached each new one from and discarded it; `Conduction.Link` keeps that, one hop
per conducting cell with the BFS depth on it. It is stamped on the volley beside the footprint at all
three sites *(four today: the authored volley and the counter in `SquadManager`, the triggered watch shot and the payload's drop in `PlanResolver`)*, and playback may not ask again — the conductor set depends on the **pass's own wetness**
(a soak queued three orders earlier lives in the resolver's hypo and nowhere else), so a flood run at
execution reads the live board and quietly draws a different current from the one that dealt the
damage. R3, one system over.

**The bolts cover every cell the current reached, occupied or not** (dev, 2026-09-10: *"the only
thing that's missing is arcing above water tiles it effects as well"*). That is the honest picture as
well as the asked-for one: `Conduction`'s whole doctrine is that the conductor set IS the victim set
and the danger reads off the board rather than off the bodies, so a player looking at the flash can
see which tiles are live and therefore where it is safe to stand next turn.

**`ArcLightning` is `StagingDust`'s shape one effect along** — a resident node owned by `battle3d`,
its own clock, handed events, every look value a `static var` with a Game-tab row. Four things it
settles that the next ribbon effect inherits:

- **One mesh for the whole storm, twice.** Every bolt is a SURFACE on a shared `ImmediateMesh`
  rebuilt each frame, so a twenty-cell current is two draws and there is no pool to grow,
  round-robin or exhaust — the failure mode a per-node effect has. The pair is a narrow blooming
  CORE and a wide dim CORONA, two instances rather than two materials because the width is a shader
  uniform and the point of the pair is two widths.
- **The per-bolt AGE rides in the VERTEX COLOUR**, which is the only channel that varies inside one
  draw. `sight_beam.gdshader` multiplies by it and a mesh with no colour array reads white, so the
  aim's own sight beam is untouched — the shader has two tenants now and the file name is the
  first one's. *(It has since taken the reach marks, the focus edge and the squad's lines, and
  [#1109](https://github.com/Phaazoid/Godoiosis/issues/1109) round 2 gave the squad's lines a dark
  CASING through two uniforms that are inert at zero width on every other tenant — see
  visual-clarity.md → *Round 2: the casing*.)*
- **`BoardOverlays.add_beam_strip` is the one spelling of the ribbon recipe**, static and appending,
  with `beam_tangents` beside it. The overlay's `set_line` is one caller of it.
- **The STRIKE is the attack's own trajectory.** `Reach.sight_trace` already computes what the aim
  gate judged, so an attack authored to clear any height (Spark's `arc_clearance` of 99) descends
  almost vertically and one authored flat draws a horizontal rod — the effect describes the content
  instead of overriding it, and there is no angle constant anywhere in it. `ArcLightning.strike_tail`
  takes the last N cells of that fall; `BoardSpace.trace_point` is the one conversion from a trace's
  space to the world, hoisted out of `OverlayMirror` for the second drawing of it.

**It is computed at PLAYBACK, and that is the one place this arc parts company with R3 —
deliberately, because a sight trace is not an OUTCOME.** It is pure geometry over the attack, two
cells and the terrain's heights, none of which can change during a pass, so it answers the same
whenever asked; stamping it would put a trace on every attack in the game to serve the few that are
shock. The staging offset is the host's half: the trace knows nothing about the tear-out, and the aim
cell's offset is the whole fight's, the stage lifting as one body.

**[#217](https://github.com/Phaazoid/Godoiosis/issues/217)'s second reader, and only its flicker is
gated.** What strobes is the RE-ROLL, so the safe mode freezes each bolt at its first shape; the
strike, the spread and the fade are untouched. A bolt that appears and fades is not a flash, and the
setting's promise is a steady state rather than a missing effect — the same reading the tear-out's
white-out makes. Fire's `flame_animated` was that toggle's only reader until now.

**`EFFECT_RENDER_PRIORITY` is `FLAME_RENDER_PRIORITY` renamed**, its own comment having asked for
exactly that on a third tenant (fire, then the slam dust, now the arc). The band is unchanged and the
two laws under it still speak of fire, fire being what a layer drawing over it would visibly erase.

**Deliberately absent: the sprite blowout.** `UnitMirror` rewrites every unit sprite's `modulate`
each frame from the 2D authority, so an effect writing the same property is stomped and is a second
writer to a single-driver channel. What a unit LOOKS like belongs to
[#358](https://github.com/Phaazoid/Godoiosis/issues/358), and since its slice 1 there IS a channel for
it that does not touch `modulate`: `UnitSprite3D.show_status` and its material. A blowout would be a
new tenant of that material, not a second writer to `modulate`.

**3D only** — the flat view keeps the aim wash it already has, on
[#292](https://github.com/Phaazoid/Godoiosis/issues/292)'s ledger.

**SLICE 2 added the three channels that each cross a system the ribbons do not**, and what they
share is the arc's own clock: every one is measured against the same elapsed seconds the bolts are,
so a hitstop freezes the lot rather than three of four.

**The SPARKS mark a BODY, which is the half the bolts cannot say.** The arcs draw the current over
the ground, so they answer *which tiles are live*; a burst on each caught unit answers *who was
caught*. They fire on the hop that reaches each body, and the delay is **read back off the stamped
tree** rather than tracked beside it — whichever hop ENDS on a victim's cell carries the step the
current took to get there, so the sparks travel with the bolts by construction and there is no
second schedule to keep in step. A burst starts `spark_lift` above the body's feet AS DRAWN, which the
host hands over as `feet_of` ([#1363](https://github.com/Phaazoid/Godoiosis/issues/1363), dev's pick
off a mockup, 2026-10-22): a wader's feet are under the water, so its sparks come off the same spot
on its body as on land, not off the water's surface. The bolts' `bolt_lift` measures from the water
you see, so since the basin they cross a wader's chest rather than passing over its head.

**The scatter is SHARED with the slam dust, not copied.** `ParticleFan.scatter` is #656's own fan
with every number lifted into parameters, so what genuinely differs between dust and sparks is the
MATERIAL and the knobs — additive rather than alpha, up rather than out. Two emitters that both mean
*throw N particles from a point* are two answers to one question the moment either is tuned.
`BoardSpace.effect_volume` is the same move for the cull box, and there it is stronger than tidiness:
a stale copy of that volume draws NOTHING at all and no test can see it (#656's zero-lit-pixel
measurement), so a second spelling of it is a bug with no symptom.

**THE WHITE-OUT HAS TWO DRIVERS NOW, and that is the sharpest thing in the slice.** It was built for
the tear-out with exactly one writer, so its driver's idle branch simply pushed a flat 0 — which
with a second driver is one caller clearing the channel out from under the other (#602's shape). Each
driver keeps its own LEVEL, one function composes them, and the louder wins. **MAX rather than a
sum**, because both are the same physical thing and adding them would make a shock struck during a
tear-out brighter than either can be alone, past the cap #217's safe mode is enforcing. The shock
inherits that cap and the muted tint by driving the existing channel rather than a rect of its own —
one accessibility gate, on the apply path, where it already lived. **A THIRD driver arrived with [#1260](https://github.com/Phaazoid/Godoiosis/issues/1260)'s thunderstorm** (`WeatherMirror.flash_level`), composed by the same `max` and capped by the same gate: a new flash is one more term, not a second channel. **The board's own flashes (the shock and the storm) read 0 while any menu or card is up ([#1780](https://github.com/Phaazoid/Godoiosis/issues/1780), dev ruling 2026-12-28: "Yes, all of them")**: the rect covers the whole window, and the title leaves its board standing behind it, so a strike lit the main menu. The tear-out is not gated, because it must finish.

**A mutant is what got that case right, and the failure it exposed generalizes.** The first version
called the composition function directly and PASSED with the frame-path push deleted: the arithmetic
was under test and the wire was not. The real hazard was never the `max` — it was that the
transition's driver returns early the moment nothing is flying, i.e. on every frame a shock is ever
struck on, so the second driver needed a push on the ordinary frame path. *When a channel gains a
second writer, test the frame that reaches it, not the function that composes it.*

**The CRAWL is drawn by the WATER, and that is why it is the ranked-last treatment rather than the
cheap one.** The filaments are the water shader's own caustic net at a tighter scale and a faster
rate — one function, so a lake bed's light and a discharge cannot disagree about what a filament
looks like — driven by a mask holding one texel per cell with that cell's own hop count, decoded
through the board mask's **existing** rect. It samples NEAREST where the board mask samples linear,
because a hop is a CATEGORY and a step interpolated between two cells is a hop that never happened.

**Five new shader globals, in a NAMED CLOSED CATEGORY on the water law rather than an exception to
it.** They describe something happening TO the water rather than a property of either water, so a
deep/shallow pair could mean nothing and a Water knob row would be a second answer to values the
effect already owns. That law's own comment predicted this shape — *"the mechanism working as
designed rather than around"* — and this is its second use.

**The `project.godot` edit round-trips through `ProjectSettings.save()` with zero churn, measured
rather than argued** (a throwaway tool SCENE, run and deleted). That is the dirty-tree rule's own
instruction: make the committed bytes BE what the writer emits, and prove it by round-tripping
rather than by reasoning that the format looks right.


### An ATTACK may author what its element looks like ([#900](https://github.com/Phaazoid/Godoiosis/issues/900), BUILT 2026-09-10)

#887 put all thirty-five of shock's values on the Game tab, which is the right home for *what
electricity is* and the wrong one for *what THIS attack is*. The dev's ask, on merging both slices:
*"I want these lightning effects to be tunable per lightning attack I author... I imagine having a
new section in the attack editor that only exists if the attack is an authored lightning attack?"*

**THE RULE STAYS GLOBAL; THE LOOK BECOMES PER-ATTACK.** `elemental-interactions.md` already ruled
the arc's reach a game constant — *"arcing through water is a property of electricity"* — and
`ArcLightning`'s own header says the order the hops light in is the rule showing rather than a look.
That line is what decides eligibility: everything on the far side of it is an attack's to author,
and `SHOCK_ARC_RANGE` is not.

**A NAMED LOOK SEVERAL ATTACKS POINT AT** (dev, 2026-09-10, on the one fork the ticket left open).
`EffectLook` is a shared library resource under `Resources/EffectLooks/`, the way `AttackShape` has
been a shared stamp since #808 — so a family of shock weapons can wear one feel and one of them can
differ. It is a REFERENCE rather than a name, which is the opposite of `ScenarioData.look_preset`
and deliberate: #253 chose a name because a dangling `ext_resource` can take a whole file down, and
#808 answered that same hazard the other way by REFUSING to delete a library file anything still
references. Same hazard, guard already built, so this follows #808.

**PARTIAL BY CONSTRUCTION, and the alternative was measured against the dev's own loop.** A look
holds only the rows it disagrees with; everything absent falls through to the Game tab's value. A
COMPLETE capture (`LookPreset`'s shape) would leave that tab tuning a set nobody is looking at — the
cost #422's palette carries — and would break iteration: retune the base bolt width and every look
would stop following. So a new look is empty and changes nothing, and there is no *capture the Game
tab into a look* button and no default file. `(none)` IS the default, which is also why #253's
outside-the-scanned-folder rule does not apply here: there is nothing to shadow.

**PRESENCE IS THE OVERRIDE — no sentinel, and that is the one way this improves on ObjectKnobs'
columns.** A `.tres` dictionary can say *no opinion* directly, so #660's trap (a row whose resolved
value EQUALS the sentinel cannot be authored at all) cannot arise. A row authored to the same number
the default happens to hold is still an override.

**THE ROWS ARE A PROJECTION OF `GameKnobs.CLASS_KNOBS`, never a second table.** Label, tooltip,
range and type are declared there already; a parallel list would be Law #4 with the ink still wet.
The split that keeps it honest: **shipping code needs no table at all** — a read is the look's
dictionary with the effect's own static as the fallback — so `GameKnobs` stays dev-only, the
property that made `ObjectKnobs` safe to put in `dev/`. What each side declares is the smallest
thing it can: `EffectLook.LOOKABLE` (shipping) says which elements may be authored for at all,
`GameKnobs.LOOK_GROUPS` (dev) says which rows each has, and a law refuses them to drift.

**The Shock group split into SIX**, all on the Elemental tab — the strike, the current, one bolt,
the screen flash, sparks, the crawl. Thirty-five rows under one heading was already past the ~15
where Water took its own sub-tab, the runs were contiguous already, and it costs six `GROUP_TABS`
lines. It also hands the attack editor its sub-headings from the same store, so the panel that tunes
the default and the panel that overrides it cannot arrange the values differently.

**FIRE IS DELIBERATELY NOT A TENANT.** Its knob group is what a BURNING TILE looks like while it
stands, and since #890 a tile's fire outlives the attack that lit it — the ground owns that clock.
Only an effect scoped to the blow itself can be an attack's to author.

**Six of the rows are MATERIAL-level** (the core colour, both widths, both brightnesses, the edge):
shader uniforms on one shared pair of meshes, which is the whole reason there are two instances.
While two shocks overlap in the air the most recent strike owns them. Declared rather than solved —
grouping bolts by look means an instance pair per distinct look, for the case of two simultaneous
shock attacks with different authored looks.

**Two things the panel structurally cannot author, and one it cannot prevent.** A look stamps the
element it describes and a slot lists only matching looks, so a mismatch is unreachable through the
UI; and a new look is stamped from the slot it was made in. What no panel can show is an ORPHANED
KEY — a knob rename leaves a row nothing reads — so `GameKnobs.stale_look_keys` sweeps that per
FILE, since a shared look would otherwise be counted once per wearer and an unworn one never at all.
`AttackLint` carries the per-attack half (a mismatched element, a slot for an element the attack no
longer carries), both DEGRADES: the attack fires correctly either way, and a BLOCKS would refuse the
one panel that can repair it.

**A SECTION NOW HIDES WITH ITS ROWS.** #825 made relevance the resource's own answer and applied it
live off `changed`; the look section is the first that can be empty, and a heading drawn over
nothing is worse than an absent section. The rule is DERIVED in `_draw_sections` — a heading hides
when every row the section drew is registered and hidden — so the resource states relevance once,
and a section with a bespoke row that owns its own visibility (the range block) keeps its title.

**Three consequences worth knowing before meeting them.** A carving's element is DERIVED, so a recipe
that delivers lightning makes the SHOCK look section appear (Deep Alchemy Phase 2, 2026-10-11; before it,
adding Quickening to a Fire circle did) — which comes free from the existing binder. An
attack that gains SHOCK only from a fitted MOD authors no look and plays the defaults, because the
editor authors a file and the mod belongs to a weapon. And the Chemical Spitter's charged form is
its own attack: if it names no look it plays the defaults, not the base form's.

**What it cost elsewhere, and both were collapses rather than additions.** #808's pick / name / fork
/ delete / used-by flow is now `LibraryField`, shared by the stamp and every look — six non-obvious
decisions in one place instead of two copies that agree until one is taught something — and
`users_of` moved with it to `ResourceCatalog`, the question being about a path and a `.tres` rather
than about shapes. And `PlanResolver.elements_of` stopped branching on the subclass: what an attack
AUTHORS is `AttackData.authored_elements`, which the editor asks too, and the resolver adds the
wielder's fitted mods on top. One answer, two readers, one fewer branch than before.

**Measured rather than argued: the new field adds no save churn.** An empty dictionary is omitted at
its default, and no shipped attack's round trip emits it — checked with a throwaway tool SCENE, run
and deleted, which is the dirty-tree rule's own instruction one ticket on.

### A unit WEARS its element state ([#358](https://github.com/Phaazoid/Godoiosis/issues/358), slice 1 BUILT 2026-09-22; slice 2 2026-09-23)

With health bars off by default (#350), a unit's element state was invisible on the board unless
hovered. The sprite itself now wears it. The look was grilled against rendered mockups on the real
art before anything was planned (the rulings are on #358): **Wet** is a water tint with drip STREAKS
running down the body; **Chilled** is an icy desaturated tint, a SHEEN band sliding down the body,
RIME on the top edges, twinkling GLINTS and ICICLES hanging from overhangs on the sprite's own plane.
Crisis was cut from this ticket (dev: *"just wet and chilled for now"*) *(it is [#1094](https://github.com/Phaazoid/Godoiosis/issues/1094), BUILT 2026-12-26: *A unit in CRISIS shows glowing veins*, below)*. **3D only**, on
[#292](https://github.com/Phaazoid/Godoiosis/issues/292)'s ledger: the flat view is dev-only.

**The mechanism is a HAND COPY of the engine's own sprite material, and that is a declared second
representation.** Godot 4.7.1 exposes no way to read the shader a `BaseMaterial3D` generates, so
`sprite_material.gdshaderinc` (split out of `unit_status.gdshaderinc` by #1286, which shares it with the plants' sway) reproduces it from the engine source (`get_material_for_2d` plus
`SpriteBase3D`): per-pixel shading, `depth_prepass_alpha`, cull disabled, the FIXED_Y billboard keyed
off `MAIN_CAM_INV_VIEW_MATRIX` (which is what keeps shadows consistent), and `modulate` arriving as
the sRGB vertex colour. **Measured pixel-identical** (0 differing pixels) for a real sprite (prepass,
cast shadow, flip, faction tint), a ghost and an atlas frame, by `tools/sprite_parity/`, which needs
a window and so is a TOOL rather than a test. **The engine stays authoritative: re-run that probe
after any engine upgrade.** **Since #1758 every unit wears it, state or none**, for the light it is
kept at, so the copy now includes the engine's lighting (`sprite_light.gdshaderinc`) and the probe
measures that too, under a second sun, a lamp and a spot. The ghost variant sets
`render_priority` itself, because the engine applies it to its OWN material only when `alpha_cut` is
DISABLED (#317) and never to an override.

- **The ART rules are a pure scan, not shader logic.** `StatusArt` turns a sprite's image into an
  effect map, the same size and read with the same UV: rime weight, icicle depth under an overhang,
  and the ink-height fraction the sheen rides. It also returns the OVERHANG list, the one answer to
  where the body drips; slice 2's drops fall from exactly where Chilled's icicles hang. An
  `AtlasTexture` frame resolves to its parent sheet, because a Sprite3D's UVs index the parent.
  Icicle LENGTH is clipped in the shader against knobs, so no knob can leave a stale map in the cache.
- **Tint is lit; the marks GLOW.** The tint goes to `ALBEDO`, so a unit still belongs to its scene;
  streaks, sheen, rime, glints and icicles go to `EMISSION`, so the state reads on a night board
  (#229's reasoning for the health cubes). **The tints are mixed in DISPLAY space**, as the approved
  mockup mixed them. Run on linear albedo, the same formulas turned the art's black outline mid-blue.
- **Time is the effect's own clock.** `UnitMirror` advances one status clock and every fade by the
  SCALED delta, so `Pacing.hitstop` freezes the lot (#887's law); the shader never reads `TIME`.
  Measured: a new `Engine.time_scale` reaches `_process` one frame late, so a hitstop's first frame
  still carries a real delta.
- **The door is `UnitSprite3D.show_status`**, called every frame by the mirror. It READS `texture`
  and never writes it, so `_apply_state_texture` stays the one writer (#629), and walk art, downed
  art and an animation's borrow all rebind on the next push with nothing to announce them.
- **Ghosts wear the unit they stand in for.** A queued move or a shove preview hides the real
  sprite (#232), so the state rides the ghost, or it vanishes exactly while the player plans
  around it. `OverlayMirror` tags planning and knockback ghost entries with their unit's id, inside
  the entry so `_last_ghosts` sees who a ghost IS (#308), and the mirror dresses each ghost every
  frame, outside that rebuild gate. The move-hover stand-in (#1069) stays plain: it is a move nobody
  has made.
- **A third seed policy, per UNIT**, beside #656's per-cell and per-occurrence: a phase from the
  instance id, so two sprites of the same art do not twinkle in lockstep. Presentation only, and never
  replayed.
- **Knobs:** `StatusLook`, fifteen rows on the Game tab's Elemental page. No sweep is needed, because
  `StatusLook.push` reads them every frame. The HUES are not knobs of their own:
  `ElementPalette.color_for_state` (Water, Ice) is the answer, so tuning an element colour moves this
  too. The ticket's "Look tab presets" line predated #373; nobody should disagree about a status read
  between boards.
- **A readback law, because a readback lies.** A `ShaderMaterial` stores a parameter it was handed
  whether or not the shader declares it (measured), so a misspelled uniform reads back fine and draws
  nothing. `test_unit_status.gd` checks every pushed name against the shader's own uniform list in
  both directions.
- **A tint BRIGHTER than the art rides this material too ([#1251](https://github.com/Phaazoid/Godoiosis/issues/1251), 2026-10-07).**
  The engine sprite carries `modulate` as a vertex colour, which clamps at 1.0, so every cue that
  brightens a unit (the pin flash, the aim pulse, the queue-row highlight, the hover flash) drew
  nothing in 3D while the flat view showed it. Measured: a tint of 2.2 rendered pixel-identical to
  1.0, while 0.5 darkened. `UnitSprite3D.set_tint` is the one door now (the mirror's two writers, a
  real sprite and a ghost, go through it): the vertex colour takes what it can hold, the part above
  1.0 rides the `overbright` uniform, and the shader applies it where the flat view does -- multiplied
  in display space, clipped at white, before lighting. So a bright unit goes white with its outline
  kept, like the 2D sprite. The material is worn while a state shows OR the tint is over 1.0 OR, since
  [#1269](https://github.com/Phaazoid/Godoiosis/issues/1269), the weather's snow cap shows -- so under a
  blizzard every unit wears it (re-measured by the parity tool: still 0 differing pixels at rest);
  `_sync_material` is its one writer, and at `(1, 1, 1)` the term is skipped, so parity at rest is
  untouched (re-measured: 0 differing pixels). `UnitSprite3D.tint()` reads the whole tint back.

**Slice 2 is the world half: what a worn state throws OFF the body** (BUILT 2026-09-23, in two
PRs: the particles, then the damp blot). A Wet unit drips from its overhangs and each drip
splashes where it lands. A Chilled unit sheds cold mist that sinks off its edges and pools at its
feet, and breathes frost from one anchor every sprite shares, toward the way it faces.

- **Four more emitters, on #656's rules unchanged.** `StatusParticles` is one class with a KIND
  (drip, splash, mist, breath) and one resident emitter per kind: `emitting` false, `amount` sized
  from the knobs for 48 wearers at once (24 until #1269 made a blizzard's whole roster breathe), swept
  into `battle3d._cover_effects`. They sit on
  `WORLD_RENDER_LAYER`, so the blot's decal will never paint them, and they are unshaded -- the
  grill's "the bright marks glow".
- **A CONTINUOUS per-UNIT effect is scheduled on the CPU.** #656 answered continuous per-CELL
  effects with a board mask; a per-unit effect is a handful of units, so `StatusWorld` (a child of
  `UnitMirror`, fed by it once a frame) keeps an accumulator per wearer -- `owed += rate x level x
  delta`, one emission per whole unit -- on the mirror's scaled delta. A fading state thins out
  rather than cutting off, and a hitstop stops it with the world. Which overhang, which edge and
  which jitter come off a hash of the unit and a counter, the per-unit seed policy above: the
  scatter is derived, never rolled.
- **Where on the art is StatusArt's answer plus one piece of engine arithmetic.** The scan gained
  the body's EDGES (where mist leaves) and its per-row ink (where the breath is anchored).
  `UnitSprite3D.texel_to_world` maps a sheet texel to the world with the engine's own sprite math
  (`Sprite3D::_draw`), and a case pins it against `art_top_height`, the same rule read from the other
  end. Drips fall from exactly the overhangs icicles hang from.
- **A drip lands EXACTLY, with no collision node.** It falls at the constant speed that ends its
  fixed lifetime on the surface under it (`BoardSpace.surface_height_at` plus the cell's staged
  offset, so a tear-out is honoured), and its splash is queued for that instant at that point. The
  trade, said out loud: a drip does not accelerate. At a third of a second it is hard to see, and it
  buys a landing a headless case can state.
- **The breath's ACROSS is measured along the mouth's own ROW**, not the ink box. A weapon held out
  widens the box, and a share of it put the breath halfway down the Knight Templar's sword (the render
  probe showed it). It is still one anchor for every unit, as the grill ruled.
- **Effects follow the sprite that STANDS for the unit**: the real one, or the LAST ghost tagged
  with it, since a shove's landing ghost follows its move ghost and is where the plan leaves the unit.
- **Measured, closing #656's owed question: GPU particles FREEZE at `Engine.time_scale = 0`.** The
  engine hands the renderer the scaled step (`main.cpp`), and `tools/status_world_probe/` confirms it
  on 4.7.1: 0 pixels moved across ten frames with time stopped, 7556 once it ran. A particle already
  in the air therefore holds through a hitstop with no `speed_scale` wire.
- **Knobs:** twenty-four more `StatusLook` rows *(thirty-two since the damp blot and its ripple added eight Wet rows, [#1100](https://github.com/Phaazoid/Godoiosis/issues/1100), the same day)*, under *Wet around a unit* and *Chilled around a
  unit*, read every frame. `amount`, which an emitter must not rewrite casually since setting it
  restarts the system, is written only when a knob has moved it, and `lifetime` with it. (This line
  used to say `lifetime` restarts a system too; #1304 measured that it does not.)

**The damp blot** closes slice 2 (BUILT 2026-09-23): a `Decal` under every Wet unit, chosen over a
lit patch mesh after the two were drawn side by side (dev). At rest they look the same; mid-walk over
a step the decal splits onto both tops where a patch would hang as a sheet.

- **It is GROUND, so it is lit and paints the ground's own material** -- the one piece of the world
  half that does not glow. Which is also why a decal is right here and wrong for markup (the
  UNSHADED-overlays ruling above): markup must never read as terrain, and this is meant to.
- **The ground owns render layer 1, and that is the whole cost of the choice.** A decal paints every
  instance its `cull_mask` meets, and a `GridMap` cannot be re-layered (it is not a
  `VisualInstance3D`), so `BoardOverlays.GROUND_RENDER_LAYER` is 1 and `WORLD_RENDER_LAYER` moved to
  its own bit. Everything the board draws that is not ground sits there: every overlay, props,
  flames, bolts, the brush ghost and every particle kind. The hole lips ARE ground and stay on
  1. Nothing read layers as a mask before this, so the move is invisible to all but the decal.
  `tests/law/test_only_the_ground_takes_a_decal.gd` walks the live scene and refuses anything but a
  lip on the ground bit, because a forgotten `layers =` means the blot quietly darkens that thing.
  **A fourth bit since [#1269](https://github.com/Phaazoid/Godoiosis/issues/1269):
  `PROP_RENDER_LAYER` (8), carried beside WORLD by the BLOCK props' bodies alone**, so the snow's cap
  decal paints their tops and nothing else (a decal masked on WORLD would paint the move grid and every
  marker); the same law refuses it on anything but a block prop.
  The render probe measures the split on the real renderer: a quad on `WORLD` lost 0 of its 2308
  pixels while the ground around it darkened.
- **Where the unit STANDS, fixed to the floor** -- the board point (`global_position - art_offset`,
  so a lunge does not drag it). It shipped first under where the art DRAWS the feet, and the dev's
  playtest (2026-09-23, the "damp 1"/"damp 2" reports) found it sliding across the tiles as the
  camera turned: a billboard faces the camera, so a point drawn off-centre circles the cell, and
  jumps across it when the facing flips. The general rule: **anything that belongs to the ground
  must never be placed through `texel_to_world`**, whose answer depends on the camera by design.
  Measured over every map still, drawn feet sit 0-6 texels from the board point (a fifth of a
  cell at most), well inside a patch 0.6 of a cell across *(`wet_blot_size` ships at 0.95)*. The "lowest row of ink" was also the
  Swordsman's sword tip, so the feet anchor was wrong on its own terms too.
- **It must not read as a SHADOW, and darkening alone does.** On the pale stone of those reports
  the patch rendered `#C2D5D8`, the grout's own colour, beside sun shadows that are blue on that
  map. Two changes, the dev's pick from a mockup of five: the tint leans to the Water hue
  (`wet_blot_tint` 0.3 -> 0.9; 0.97 as shipped), and **a drip that lands in the patch RIPPLES it** -- a ring that
  steps outward like a sprite animation (`RIPPLE_STEPS`, `wet_ripple_time`, `wet_ripple_reach`,
  `wet_ripple_light`), clipped to the patch because past its edge there is no water to ripple. A
  shadow never moves, and the ring comes from the drips the player already sees landing.
- **The ring is BAKED into the patch's own texture, never a second decal.** Godot orders
  overlapping decals by distance to the camera, so a ring decal would sit over the patch from one
  side and under it from the other. Each patch is painted by the pure `StatusWorld.paint_blot`, only
  when a ring steps; the colour moved out of `modulate` and into the texture to make that possible.
  **Every paint hands the decal a NEW `ImageTexture`, never `update()`**: a decal draws from the
  renderer's decal atlas, which copies a texture when it is assigned and never re-reads it. Measured
  on 4.7.1 by the render probe -- the ring was in the texture and 0 pixels drew until the decal was
  given a fresh one -- and pinned by the wire case asserting the texture object changes.
  *(#965 needed two decals at one point after all, a spatter over a damp patch.
  `Decal.sorting_offset` fixes their order from every side; the ring stays baked because it is
  clipped to the patch.)* `StatusWorld.patch_texel` puts a landing
  point into the patch's texels through the decal's own transform (texture u along +X, v along
  +Z), and the render probe measures that reading through a rotated patch.
- **A fourth fade level, `w`.** It spreads on its own time and dries on a longer one, so the patch
  outlives the drips while the ground dries, and it is held at zero while the unit stands on WATER
  (`UnitMirror.water_at`, battle3d's Callable over the authored terrain kind). Three cells deep, so
  a one-level step darkens both tops, with `normal_fade` keeping it off the face between them.
- **The shape is built, not drawn**: four irregular patches from hashed discs on the ground's own
  texel grid, painted and upscaled nearest so the decal's linear filter blurs a fraction of a texel,
  not a texel. That keeps the pixel edge without a `project.godot` decal-filter setting.

Chilled blocks Wet as a RULE in #1092, so this slice never draws both. Reaction beats (steam,
shatter, freeze) are their own follow-up, [#1095](https://github.com/Phaazoid/Godoiosis/issues/1095), open.

#### A Wounded unit BLEEDS ([#965](https://github.com/Phaazoid/Godoiosis/issues/965), BUILT 2026-12-25)

A unit that has gone down this battle and is back on its feet looked like one that had not. The dev
picked the look from real-UI mocks (look A): red **streaks** down the body, about one falling
**drop** a second, and a small dark **spatter** on the ground under it. Its health bar carries the
bandage too (`visual-clarity.md`, the downed-glyph entry). **3D only**, on #292's ledger: the flat
view still says Wounded through the unit card and the inspect panel.

- **`Unit.wears_wounded()` is the one answer: Wounded AND on its feet.** The sprite, the bar row, the
  hover card, the inspect panel's badge and the Play API's board view all read it. A downed body does
  not bleed, since DOWN already says it; the bleeding returns with the rescue. Drowning and held in
  the ice are both "awaiting rescue", so they stop it too. **The rules never read it**: what a wound
  costs still asks `wounded` (the smaller limb blow, the Crisis gate, the tinted next-at-risk limb).
- **It is a CONDITION, not an element state**, so it has its own levels beside the element ones:
  `UnitMirror._condition`, a `Vector4` per unit (x the wound, y its spatter, z and w free), faded on
  the same scaled clock. It wears the same material through `show_status` and is thrown by the same
  `StatusWorld.wear`.
- **The streaks are LIT, and only the drops glow.** They replace the art's colour where they run, so
  blood darkens with a night board. Away from a light on a night board they are quiet, as in the mock.
- **Streak columns are SPREAD, one per run of the body's width, never a coin per column.** A coin
  leaves some units with none, and a Wounded unit with no streak is the bug this closes. The per-unit
  seed picks which column in each run.
- **Drops fall from the same overhangs Wet drips from**, through the same landing arithmetic, and make
  no splash.
- **The spatter is a second ground decal**, the damp patch's life without the spread: at the BOARD
  POINT, ground-only, held at zero on water. Its shape is built from hashes (a ragged pool plus strays
  flung clear of it, which is what stops it reading as a small damp patch). It is darker than the
  streaks by its own knob, through the decal's `modulate`.
- **It stacks with everything.** Streaks draw over a Wet or Chilled tint, and the spatter over the damp
  patch. Smoked has no sprite look, so a Smoked unit simply bleeds inside its cloud.
- **Knobs:** *Wounded on a unit*, on the Elemental page, read every frame.

#### A unit in CRISIS shows glowing veins ([#1094](https://github.com/Phaazoid/Godoiosis/issues/1094), BUILT 2026-12-26)

Crisis is the one state with no net under it, and until now only a skull in the hover row said so. Both
devs picked sketch 8, "Heartbeat veins", and the dev picked its settings from a mock in the running
game: thin **veins** spread from a start inside the body, a bright **light** runs out along them on a
double heartbeat, and when it reaches the edge the **outline** flashes. **3D only**, on #292's ledger.

- **Three colours, by the unit's MAIN element**: violet, white-blue or crimson
  (`StatusLook.crisis_hues`), with violet for a unit that has none. Read every frame, so an element
  changed in the unit editor recolours it. Never a red TINT over the body, which an enemy already wears.
- **One Crisis, one set of veins** (`CrisisVeins`). Where they start and how they branch is dealt once,
  when the Crisis starts, and kept through walking, turning and a slider. A new Crisis deals a new one.
  The deal comes from `UnitMirror`'s own generator, never the global one or anything a rule reads.
- **The start is well inside the BODY, never in a held weapon.** The art is one flat picture, so the
  body is found by shape: the largest patch that is deep enough and well surrounded.
- **The veins are traced on the STANDING art and moved with the body** into the walk and animation
  pictures, by the shift that lines the two pictures up best. Each sprite's art is read once per run of
  the game, when a unit wearing it first reaches the board (load, deploy, spawn), so no Crisis waits
  for it.
- **It is drawn OVER the sprite's material** (`unit_crisis.gdshader`, chained after the outline in the
  sprite's `material_overlay` since #1758),
  so Wet, Chilled and Wounded keep the one below. Unshaded and clear of the FOG, so it reads at night;
  a cloud of gas still hides it with the unit.
- **It follows the real state only (Law #2)**, as Wounded does: a PREDICTED Crisis starts nothing, and a
  planning ghost wears its unit's own veins. A body awaiting rescue shows none.
- **Reduced flashing**: veins and outline hold still, no light runs. The held outline is dimmed in
  COLOUR, not thinned: a thinned crimson went tan over grass.
- **Knobs:** *Crisis on a unit*, on the Elemental page. The shape rows (count, reach, wander) retrace a
  Crisis already on the board from its own start.

#### Every unit wears a pale outline, with a dark band climbing it ([#1758](https://github.com/Phaazoid/Godoiosis/issues/1758), first part BUILT 2026-12-28)

Units were hard to find on a dark or a busy board. The dev, from mocks in the running game: *"Why don't
we make the outline, and have it slowly pulsate. Let's keep it always on, for visibility purposes."*
The first pulse, the whole line breathing between full and half, could not be seen in play. He asked for a
darkening from bottom to top instead, and picked it from mocks. **3D only**, on #292's ledger.

- **One texel of pale line on the open air touching the body** (`unit_outline.gdshader`), unshaded and
  clear of the fog, so it holds in the dark. It is the ring a Crisis flashes (`CrisisVeins._find_rim`),
  worked out in the shader from the picture showing now, so a walk frame brings its own. The rule being
  shared, a hole in the art one or two texels wide fills too: a blade drawn see-through reads as pale.
- **Every sprite wears it**: both sides, a body on the ground, planning ghosts, the move-hover stand-in.
  It says "here is a unit" and nothing about whose turn it is, which is the finished tick's job
  (`docs/design/visual-clarity.md` → *A finished unit wears a tick*).
- **A dark band climbs the line from feet to head** in 1.2 seconds, then rests for 1, every unit's together,
  off `UnitMirror`'s status clock (`StatusLook.outline_band`). The rest of the line holds one strength.
  **Reduced flashing**: no band, a plain line at full.
- **The band climbs the DRAWN BODY, not the canvas** (`MapSpriteInk.ink_of`), so a slime and a lancer both
  show the whole climb in the same time.
- **It shares `material_overlay` with the Crisis veins**, and `UnitSprite3D._sync_overlay` is that slot's
  one writer: the outline first, the veins chained after it on `next_pass`, one render priority up. So in
  a Crisis the flash wins the ring for its moment. By day it now reads as the line changing colour.
- **It gives way to a snow cap**, on the same texels. Where snow settles is one shader rule for both,
  `snow_cap.gdshaderinc`.
- **A body frozen into the ice keeps it**, seen through the glass; the faint copy drawn over the ice
  wears none.
- **On snow the band is what shows**: a pale line has nothing to stand out from there, a dark one does.
  #1758 stays open until the dev has seen it in play.
- **Knobs:** *Outline on every unit*, on the Game tab's Unit HUD page.

#### Units are never drawn darker than a minimum ([#1758](https://github.com/Phaazoid/Godoiosis/issues/1758), BUILT 2026-12-28)

On a night board units were silhouettes, outline or not. The first answer was a light of their own whose
strength each mood set. It did not hold: a mood's number cannot know the weather over it, and an ash storm
sank units on any board, by day too. The dev, from mocks at three strengths, 2026-12-28: *"I like 60,
though. let's go with that."* **3D only.**

- **One minimum for the whole game: 60 of 255**, a unit's art averaged on screen. It holds in every mood and
  weather, from every side, in shadow or out of it. A unit already brighter does not change. Nor do the
  ground, the props and the weather. Planning stand-ins and the copy of a body in the ice get it too.
- **Fire, lamps and lightning still add on top**, so a flash still flashes on a unit.
- **Colour is put back where a weather greys the picture**: half of what it takes (1.6 times the art's own
  in an ash storm), off the weather's greying as it eases. A mood that is grey is meant to be, so a mood's
  own saturation is never answered.
- **The haze over a unit does not count toward the minimum.** It lifts brightness without making anyone
  easier to see. So a hazy board reads a little above 60, and a blizzard, whose white bands are not in the
  sum either, a good way above.
- **It is worked out, never read off the screen** (`UnitBrightness`), so it cannot flicker or lag. A mood
  has no say in it: the *Unit light* row left the Moods tab and every mood file.
- **Measured** by `tools/unit_brightness/`: the 11 moods in use, in clear weather and the five darkest, from
  four sides. The darkest reading is 64.
- **Knobs:** *Unit brightness*, on the Game tab's Unit HUD page. #1758 stays open until the dev has seen
  units on snow and pale ground.
- How it works → `docs/architecture/presentation.md` → *The minimum units are kept at*.

#### A body the ice holds is drawn frozen INTO it ([#1506](https://github.com/Phaazoid/Godoiosis/issues/1506), BUILT 2026-11-07)

Since #1498 one pass can melt the ice under a unit (it sinks and drowns) and freeze the water
again over it. The dev picked the look from four rounds of real-UI mocks (round 4, V2): the body
**standing**, frozen mid-pose, inside a ring of glass crystals, with a faint copy of the body drawn
over the ice so it reads through.

- **The trigger is DERIVED, never stored**: a body awaiting rescue (downed, or drowning since #1657) on FROZEN water it would drown in were the
  ice gone (`RulesService.held_by_ice`, asked once a frame by `UnitMirror`). Every such body has the
  same rules, however it got there: a melt drops it back in the water, and a rescue lifts it where it lies. So a unit
  cut down while standing on ice over deep water shows frozen in too. Shallow water never sinks
  anyone and a Waterwalker never goes under, so neither is held. A stored "went under" fact was
  weighed and not built: a save field and a resolver stamp, read only by the look.
- **A look only**: no rule reads it.
- **The body**: `UnitSprite3D.set_in_ice` makes "in the ice" beat downed in the one texture door. It
  wears the Chilled look at full and none of the Wet, and throws nothing into the world (no drips,
  mist or breath).
- **The ring** (`FrozenInIce`, a child of `UnitMirror`, `StatusWorld`'s shape): built once per body
  off the unit's status seed. Ten six-sided crystals stand round the body with nothing at the middle,
  and five small ones lean out at the foot. **Glass, not frosted plastic**: a face looking at the
  camera is clear, an edge is dark and near solid. Round 3's inverted-hull outline was dropped because
  its back faces hid the body inside. It grows in when the ice closes and shrinks away when the body
  leaves it.
- **The body copy** is a plain `Sprite3D` with a ghost's settings (#317). It is drawn after the ice so
  the body reads through the glass.
- **Knobs**: `StatusLook.in_ice_*`, group *Frozen in the ice* on the Elemental page. The face colour
  is Ice under Element colours.
- **What ice surfaces themselves look like** is the next section.

#### A frozen tile is ICE, and the water under it stops ([#1630](https://github.com/Phaazoid/Godoiosis/issues/1630) + [#584](https://github.com/Phaazoid/Godoiosis/issues/584), BUILT 2026-12-25)

A frozen cell used to wear the 2D game's 16×16 icon, tiled flat and unlit, over water that went on
moving. The dev picked the replacement from three looks mocked in the real board: *"I like the pane, I
think it works best."*

- **Over water: a clear pane.** You see the river held still underneath, through cloudy patches, cracks
  and a broken white rim where it meets open water. **Over ground: frost** on the tile's own art. The two
  stay easy to tell apart.
- **One sheet, not one tile repeated.** The pattern is drawn off the board's plan, so a frozen lake has no
  seams and no two cells match.
- **FROZEN stays flat** (#326's ruling, unchanged). A raised slab was mocked beside it and not picked.
- **It is lit like the board**, where the icon ignored light. On a night board that makes it quieter, so
  it also gives off some of its own colour: the **Glow** knob, started at 0.40 because a player has to
  find the ice from far out.
- **Everything reads over it**: the move and aim fills (the icon hid them), fog, gas and cloud shadows.
- **A queued freeze previews as a faint version of the same ice**, over the aim's fill (#894). The water
  under it keeps moving: nothing has frozen yet.
- **The flat 2D view keeps the icon**, a declared asymmetry.
- **Knobs**: the *Ice surface* group on the Elemental page.
- **Not built:** a reflection (Tier 2 below), and the step where ice on low water meets the bank
  ([#1296](https://github.com/Phaazoid/Godoiosis/issues/1296)).

Mechanism: `docs/architecture/presentation.md` → *The ice on frozen tiles*.

### Gas: the volume and the pixel puffs, mixed ([#508](https://github.com/Phaazoid/Godoiosis/issues/508), harness BUILT 2026-10-01, mixes 2026-10-02)

Four rounds of throwaway probes narrowed the look to four candidates, and choosing between them
"is going to take a lot of seeing" (dev), so the look harness built all four into the game behind
the Experiments choice **Gas style**. He played them and ruled (2026-10-02): **the realistic volume
mixed with the pixel puffs wins**, but with Pixel puffs' whole layer rather than one puff a tile
("multiple, in different sizes, and they move around"), its snow crystals over the volume's glints,
and pixel lightning with every glow in the cloud. The other styles were deleted and the switch now
holds four MIXES in that direction, each differing from the first in one way. The store is
terrain.md's `GasField`; nothing here is a rule.

| Mix | What differs | Measured on round 4's zoo (1080p, RTX 2070 SUPER) |
|---|---|---|
| Puff field | the full puff layer over the full volume | +1.41 ms |
| Drifting puffs | every puff also wanders a slow loop round its spot | +1.42 ms |
| Haze + puffs | the volume at about half height and half density | +1.18 ms |
| Puffs in the cloud | up to three puffs a tile, floating through the column | +1.39 ms |

GPU timings wobble by several tenths of a millisecond run to run; the haze's saving is its shorter
march boxes. The mixes are a `MIXES` const table in `GasMirror` (a slot table, a drift, a volume
height and density scale), not knobs: a knob and a preset would fight over one value, and the
winner's numbers become plain defaults when the experiment ends.

**The pixel floor is a readout the player asks for** (dev, 2026-10-02: he likes the shaded tiles but
not as the default on the board). It shows only while **Alt** (`show_gas_floor`, a held action) is
down, and then the volume and its pool fade to `held_cloud_strength` and the puffs hide, because a
floor under full-strength smoke and opaque puffs would still be covered. The mirror reads the key by
polling `Input`, so a press is a visibility flip, never a rebuild; the floor mesh is built with
every gas change whether or not anyone is holding the key. Round 1's *hold a key to see every unit
through everything* belongs on this key when it is built.

**`GasMirror` (`presentation/`, built by battle3d beside the arc) owns all of it** and polls rather
than listens: the gas, heights and grid versions, the staging, the mix and the sun *(and since then the basin's version, whether a tear-out is in flight and the markup's geometry version; the wind re-packs the looks without a rebuild)*. A change
rebuilds the board textures, the region boxes, the floor mesh and the puff instances; every frame
only re-sends the camera, the light, the lamps, the lightning, the clock and the key. Its every value
is a Game-tab row on a **Gas** tab; what one GAS looks like is its `GasLook` under
`Resources/GasLooks/`.

- **The volume is the project's first CompositorEffect** (`GasVolumeEffect` + `gas_volume.glsl`,
  two compute versions of one file). MARCH runs at the volume resolution and casts one ray per texel
  through every region box it crosses; COMPOSITE runs at full resolution, upsamples depth-aware (a
  nearest/farthest checkerboard in the march so a unit's edge has a tap on each side) and integrates
  the **pool in closed form against full-res depth**, which is what keeps the cell edge crisp at half
  resolution. Both cover only the boxes' screen rectangle. `GasRegions` keeps the boxes DISJOINT,
  because the march takes them one after another and an overlap would count gas twice.
- **`get_cam_projection()` is already reversed-Z and y-flipped** in a compositor callback; applying
  `Projection.create_depth_correction` on top is what made the STOP-0 spike draw nothing.
- **A changed `.glsl` needs a re-import.** The compute shader is an imported `RDShaderFile`, so a
  worktree that edits it keeps running the OLD SPIR-V until `--import` runs again; round 6's first
  measurement drew nothing for exactly that reason ("uniform buffer supplied (656) is smaller than
  ... (672)"). The editor re-imports on focus, CI imports fresh.
- **The ground under the gas is the true surface**: four corner heights and the centre per cell,
  decoded in the shader as a fan round the centre. The centre is `Terrain.height_at_uv`'s answer and
  lies on whichever diagonal that rule splits on, so the fan is exact on every corner form without
  a second copy of the split rule. The fog floor's mesh is built the same way. It is the surface as
  DRAWN: over water every corner and the centre drop by `BoardSpace.basin_drop`, and the region
  boxes drop with them or a pool in the basin would be clipped
  ([#1363](https://github.com/Phaazoid/Godoiosis/issues/1363); the floor, puffs and strike glows
  take `BoardSpace.drawn_offset`).
- **The mix's height and density are folded into the packed looks**, so the march, the region boxes
  and the puffs that rise with the column all read one scaled look rather than three.
- **Layering is a second switch, `GAS_OVER_UNITS`**, because the probe and the round-1 ruling
  disagreed in practice: unit sprites, markup, flames and health bars all draw in the TRANSPARENT
  pass, so `POST_TRANSPARENT` (on, the default) veils all of them and `PRE_TRANSPARENT` (off) leaves
  all of them crisp on top. The puffs are alpha-scissored, so they depth-sort with the units and the
  volume veils the ones behind gas either way.
- **Cost.** The march is two thirds of it and is spent on samples INSIDE the gas, spread evenly: an
  exact empty-space skip (jumping whole steps through cells with no gas near, the picture provably
  unchanged) bought nothing on the zoo and was reverted, and dropping detail noise or the exact
  ground bought about 0.1 ms. Steps and resolution are the levers. The default stays half / 32 / 4,
  the dev's call over a 1.2 ms budget after seeing the candidates side by side.
- **A rebuild costs the gas, not the board** ([#1518](https://github.com/Phaazoid/Godoiosis/issues/1518),
  2026-10-29). Since #1517 every gas-laying volley rebuilds mid-playback, and on Prolog one rebuild
  was a 330–460 ms frame. It had three causes, all fixed without changing a byte of what is drawn:
  - **The lamps were read once per puff and once per floor cell**, and `BoardMirror.lights()` walks
    every prop: 1.8 ms a call. They are now read once per build and handed to `_tint_at`.
  - **The cells texture was filled over the whole grid rect, and the ground rebuilt with it.** Now
    only cells within one of gas are written, and every other texel keeps an empty image's zero,
    which is what a gasless cell wrote. The ground half (corners and centre) is kept until the
    rect, heights, grid or basin version moves.
  - **Every kind's mask was resized ×8 cubic over the whole rect**, absent kinds included. Godot's
    cubic (4.7.1 `_scale_cubic`) is 4-tap Catmull-Rom at an exact ⅛, so a texel reads only the cells
    within `MASK_REACH` (2) of its own. So `upscaled_mask` resizes each cloud's box with 2 more
    around it, and the result is byte for byte the whole resize. An engine whose resize reaches
    further would break that silently, so `test_gas_mirror` compares the two directly.

  The landing frame on #1517's probe board went from 148–211 ms to 9–48 ms, the high end being the
  first gas a board ever draws. A probe dumped every texture, the floor and forecast meshes and the
  puffs on 10 scripted board states, before and after: all identical, apart from ozone's flash
  alpha, which the clock rewrites every frame.
- **The per-frame lamp read is cheap too** ([#1525](https://github.com/Phaazoid/Godoiosis/issues/1525),
  2026-10-29). `_add_lamps` asks for the lamps every frame while gas shows, and the walk cost about
  1 ms on Prolog. `BoardMirror.lights()` now keeps the LIST until a prop or a fire comes or goes;
  each call still asks which lamps are shown, and the values (a fire's flicker) are read live. So
  `_add_lamps` costs 0.03 ms. The list is not keyed on the gas: a fire's lamp arrives with no gas
  change. A probe dumped the lamps handed to the volume every frame, before and after, through a fire
  lit and put out, a lit prop painted, replaced, hidden by the camera, dropped and erased, and a fire
  knob drag: identical on all 112 frames.
- **The puffs are one MultiMesh**, billboarded, boiled, bobbed, wandered and given each gas's moving
  extra by `gas_puff.gdshader` from the pushed clock; `GasPuffArt` draws them from each look's
  palette into one Texture2DArray at startup (a sprite sheet replaces it once a mix wins). A cell's
  slots lean toward neighbouring gas and tuck in from an empty edge; a mixed cell picks each slot's
  gas by the levels. **The dummy renderer a headless run uses keeps no MultiMesh instance data**
  (every transform and custom datum reads back zero), so `GasMirror.puff_entries()` is the readable
  record of what the MultiMesh was handed. **The puffs and the fog floor draw at the sprites' density**,
  `UnitSprite3D.texels_per_unit` (#250's dial), read when the mirror is built (#1434; it restated 32
  before). The dial is written once, at `UnitMirror._ready`, before battle3d builds the mirror, and
  nothing moves it after, so build time is the only read it needs.
- **Three levels step the look** (#508 PR 2, 2026-10-03; the store holds thin, medium or thick
  rather than 0-14). The volume's density is the level's third, so the existing `thin_floor` still
  sets how much thin steam shows; the puffs COUNT the level -- a slot table's thresholds are levels
  now, so thin shows one puff, medium three and thick every slot, each a size bigger. A first pass:
  whether the three read apart is the dev's to judge in play.
- **The fog floor** is a fan per cell lifted into the markup stack at `BoardOverlays.GAS_FLOOR_SORT`,
  under every layer, and `gas_floor.gdshader` works out the shape per art pixel from the cell's
  neighbour bits: rounded outer corners, square inner ones, ink, rim, pattern, and a mixed cell
  dithered by its levels. Colours go to both shaders LINEAR, because a plain vec4 uniform is not
  converted the way a texture's sRGB texels are.
- **Holding the same key also outlines NEXT round** (#508 PR 2; the dev's pick, *"Alt shows next
  round"*, against the worry that a creeping cloud must be readable from turn to turn). A second
  copy of the floor, `GasForecast`, is built from `GasField.next_round` -- the round's own rule, so
  the outline cannot show a round the board will not play -- and drawn by the same shader in its
  `outline_only` mode: the region's ink edge alone, `forecast_width` art pixels per level, so thick
  steam next round reads as a bolder border. It shares the floor's sort with a `sorting_offset` so
  the two sheets never trade places. **It is not a markup layer, and that is measured**: the plan
  was three dashed line layers in `BoardOverlays.LAYERS`, and every integer sort from 0 to 15 is
  taken under the flame band at 16, so a new layer meant sharing a sort with layers whose cells it
  overlaps or renumbering pinned ones.
- **A tear-out's diorama carries its gas**: a lifted region reads the same field at the stage offset,
  only from the cells that went up. Gas on cells IN FLIGHT is hidden until they land.
- **Ozone (Thunder until #1335) has one CPU flash schedule** per 2x2 cluster, and its arcs belong to a STRIKE, not a cell:
  the schedule that lights the film also lights the arcs and throws the motes, so they cannot
  drift apart. Under photosensitivity the film holds a steady dim glow and no arc or mote ever shows.
- **Frost's sparkle is the pixel snow.** The volume's own glints (a distance-to-the-ray test per
  falling grid cell) were deleted with their two knobs and `GasLook.sparkle`.
- **3D only, declared** (#292's ledger): the flat 2D view has no drawing of gas at all, and the mirror
  stands down in it. **One exception since 2026-10-03, the plan preview's ghost** (below): it rides
  the shared deposit-preview layer, which is 2D-authored and mirrored, so it draws in both views
  while the gas it promises draws in one.
- **Where a pass WILL leave gas is ghosted before Execute** (#508 PR 1, Law #2). `ResolvedPlan.pending_deposits`
  (the walk `game._preview_plan_effects` hands the board, and the Play API's preview prints, since #46)
  adds a `{cell, gas}` entry per cell and kind beside the tile-state ones, `OverlayManager.show_terrain_preview`
  draws it at the same ghost modulate as a pending fire or cover, and `OverlayMirror` carries it into
  the diorama with every other deposit ghost. **The art is a PLACEHOLDER**: `GasPuffArt.icon(kind)`,
  one small puff per kind baked from its `GasLook` on a tile-sized canvas and kept for the process.
  Whether a flat ghost is even the right shape, against previewing the volume itself, is the dev's to
  judge in play.

What headless tests can see is the CPU half: the uniform block against the shader's own declaration,
the dispatch rectangles, the region boxes, the board textures against the store, the floor's
vertices on a corner cell, the puff counts per mix, a strike's arcs on its own tiles, the haze's
lower boxes, and the real key showing the floor and fading the cloud. Nothing rendered. Not built
here: a hovered unit shining through the gas, a live tuning page for the cloud gases' looks.

**A tile-card line for gas, and room for eight kinds** (#1324 slice 5, 2026-10-21). The tile card's
**Air** section names each gas on the cell with its level and what it does to the air, then the cell's
own reading where it differs from the board's (`TileReadout._air_section`; the rule is deep-alchemy.md
-> *What is built*). Essence, the 7th kind, needed the per-kind uniform arrays widened:
`gas_puff.gdshader`'s `boil_seconds`/`bob`/`sway` and `gas_floor.gdshader`'s `patterns` were sized to
exactly six and `palettes` to 24, which only a render can catch. They are sized to EIGHT now, the cap
the cells texture's one-byte kind mask sets, and `tests/law/test_gas_look_coverage.gd` reads the shader
source and reds an array shorter than `Gas.Kind.size()`. Essence's look is a first pass in aether's
pink, for the dev to tune.

**Smoke spreads, and an Air hit clears it** (#1335, 2026-10-22; the rule is deep-alchemy.md -> *What is
built*). Smoke gained a rules file, so the existing SMOKE look now drifts and fades like steam, and every
ignition puts thick smoke on its cell. Three presentation pieces came with it, all placeholders:
- **Every list of a unit's states** shows Smoked while it stands in medium or thick smoke: the world-space
  status row, and since #1319 the hover card, the inspect panel's states bar and the Play API's unit line
  (`GasRules.states_of`, asked of the board). The icon is the generated smoke puff
  (`StateIcons.GAS_STAND_INS`), CHILLED's borrowed-art precedent, until a 16px icon exists.
- **A cleared cell is ghosted before Execute**: `pending_deposits` adds a `{cell, clears_gas}` entry, drawn
  with the Air element's icon (`OverlayManager.GAS_CLEARED_ICON`) at the deposit ghost's modulate.
- **The tile card's gas row** adds what standing there does ("Smoke, thick: Smoked: -2 COH").

**Alt's outline draws a spreading fire's smoke.** The round now runs the gas before the tiles, so
`GasField.next_round` (the outline) already holds the smoke the fire front will give off this round.

**Ozone took the old Thunder look** (#1335, 2026-10-22; replaced by #1538, below). `Gas.Kind.THUNDER` was
renamed `OZONE` and `GasLooks/THUNDER.tres` moved to `OZONE.tres`. Every shock hit leaves thin ozone on the cells it struck and the cells its current
ran through, ghosted before Execute with the kind's puff like any deposit.

**A hit that shoves blows the gas, and Alt outlines from where it lands** (#1332, 2026-10-22; the rule is
deep-alchemy.md -> *What is built*). No new art: a push is a cleared tile plus an ordinary deposit, so
the board ghosts the Air icon on the tile the gas leaves and the gas's own puff on the tile it lands on,
both through `pending_deposits`. The outline now folds the previewed plan's deposits
(`game.next_round_board`, battle3d's `_gas_outline_board` until #1430 moved it), so holding Alt with a
push queued shows next round spreading from the landing tile, and the same is true of every queued
deposit. *Declared:* the gas JUMPS to its new tile when the deposits land, as a cleared cell vanishes; a
drift along the line of the cast is a follow-up *(no issue tracks it)*.

**A queued fire spreads in the outline, and the round's smoke split turns a tether red** (#1430,
2026-10-23; the rules are deep-alchemy.md -> *What is built*). No new art. With a Fireball queued onto
grass, Alt now outlines thick smoke on every tile that fire will take at the round, as it does for a tile
already burning. A member whose leader next round's smoke will blind past reach wears the STRAIN red a
stranding move draws (dev, 2026-10-23: the same red), on hover, selection, both move modes and aim, for
either side.

**Heat haze takes the eighth and last slot** (#1427, 2026-10-23; the rule is deep-alchemy.md -> *What is
built*). Its first look was a faint warm cloud, replaced by #1460, below.

No shader changed: the per-kind arrays were already eight wide. Every kind is now spent, so
`tests/law/test_gas_look_coverage.gd` also reds a kind count past the cells texture's one-byte mask,
which a ninth kind would overflow.

**Ozone and heat haze are drawn on the ground, not as clouds** ([#1538](https://github.com/Phaazoid/Godoiosis/issues/1538),
[#1460](https://github.com/Phaazoid/Godoiosis/issues/1460), BUILT 2026-12-26). The dev picked both from mocks
(2026-12-25): ozone the crackle, "a little bit of motes" added; heat haze the ripple, plus crisp tiles and
rising curls, because he could not tell which tiles the ripple covered.
- **The tile film** (`gas_film.gdshader`, `GasMirror._build_film`): the gas's colour laid on exactly the cells it
  holds, stronger as it thickens, with a line round the outside of the patch only. It is the fog floor's
  mesh, so slopes, sunken water and a tear-out come with it, and it sorts under every marking. Two film
  gases on one cell blend, and take turns along a shared line in dashes.
- **The film carries the gas's own faint marks** (`film_marks`: waves for heat, zigzags for ozone, the held-Alt
  floor's patterns through one shared `gas_pattern.gdshaderinc`). They were not in the mock. On Level 1's
  grass a real attack range and a flat thin haze come out nearly the same tan, so no colour could keep them
  apart; no range has a pattern. Zero leaves the film plain.
- **Heat curls**: `curls` per level on each tile. One straight strand is drawn, and the shader bows it by a
  slow sine, so it can curve but never zigzag.
- **Arcs and motes**: `arcs` per level at each strike, on that strike's own tiles, each throwing `motes` sparks.
  `motes_idle` is the share that also wink between strikes: few, or it looks like frost's snow.
- **The shimmer** (`GasShimmerEffect`, `gas_shimmer.glsl`) runs in two halves, because what must stay still is
  drawn between them. GROUND bends the bare board before the transparent pass; the engine then draws the
  film, the markings and the sprites; STANDING bends only what stands above the ground, by the offsets
  GROUND kept. **Health readouts are left out by where they stand** (`GasMirror.readouts_source`). Curls, arcs and
  motes (`gas_spark.gdshader`, the puffs' second pass) have no depth of their own, so they stay crisp too.
- **GROUND must refuse a pixel that is not drawn yet.** A sprite's depth is in the buffer before its colour is,
  and a flower tuft's lowest pixels sit too low to count as standing: the first build smeared black beside
  each tuft. It also never drags ground across a ledge.
- **A film gas has no cloud and no puffs** (`extinction` 0, `puffs` off): it is never marched, and a cloud sharing
  its cell looks exactly as it would alone.
- **Cost, 1080p, thick haze seen close: about 1.2 to 1.6 ms for the shimmer** in most readings (they ranged
  from nothing to 2.2), and about 0.1 ms zoomed out. That is close to what a steam cloud costs, and ozone alone
  costs a few tenths. Another session was using the card, so read these as rough.
- **Every value is a slider** (`GasLook.ROWS`, on the Air & gas page). **Look again with `tools/gas_look_probe/`.**

### Weather: rain and the storm ([#1260](https://github.com/Phaazoid/Godoiosis/issues/1260), BUILT 2026-10-08)

The first slice of [#277](https://github.com/Phaazoid/Godoiosis/issues/277), grilled against three mockup sheets drawn over real `board.png` frames. Four weathers, each its own entry (dev: *"light/medium/heavy rains should all be different weathers, and with thunder yet another option"*): Light Rain, Rain, Heavy Rain, Thunderstorm. A board names one (`ScenarioData.weather`; since [#1509](https://github.com/Phaazoid/Godoiosis/issues/1509) it may instead offer a set, one drawn at mission start, and the look preset does not follow the draw until #278), and its one rule, the WET soak, is [terrain.md](terrain.md)'s *(since #1324 each rain also adds vapor to the air's reading: [terrain.md](terrain.md)'s #1324 banner; since #1660 Rain, Heavy Rain and Thunderstorm also strike the ground with water at the round's end: its #1660 banner)*. **Effects only:** the mission's look preset stays the grade (amended by #1269 below: a weather may carry a grade of its own on top, and every shipped rain still leaves it at identity), and the author pairs Storm with Thunderstorm by hand; #278's stack is not built. 3D only, declared on [#292](https://github.com/Phaazoid/Godoiosis/issues/292): the flat view's WET icons are its readout of the rule.

**`WeatherMirror` draws it off the RULE store** (`ScenarioManager.current_weather`), resident under battle3d beside the gas and the arc, so a board can never look like one weather and soak like another. What each weather looks like is its `WeatherLook` file (`Resources/WeatherLooks/`, GasLook's shape); every value in it is a row on **Project → Weather**, which edits the cached look the mirror draws from (a slider shows the next frame) and saves through `DevWidgets.save_over`, asking first. The rows are `WeatherLook.ROWS`, declared beside the fields, and `test_weather_tool` refuses a field without one.

- **Rain is the project's first `shader_type particles` shader** (`rain.gdshader`). Drops are born in a box FITTED TO THE CAMERA'S FRUSTUM every frame (the four corner rays on the plane the camera looks at, plus its own column, grown by the wind's drift), so the rain fills the view at every zoom, the battle zoom included. A drop dies the instant it reaches the surface under it, or a floor placed below where the lowest frame edge leaves the farthest drop's fall, so **it only ever disappears where it lands or off screen** (dev: *"It should only disappear once off screen"*). Over a hole or past the board's edge it keeps falling. Drops are pixel streaks at the sprites' own texel density (`UnitSprite3D.texels_per_unit`), faced to the camera about their own fall axis, and faded out close to the lens, where one would otherwise be a pillar across the frame.
- **Where a drop lands is `WeatherMask`**: one texel per cell holding its four corner heights in world units, staged lift included, so a fight torn out onto the stage is rained on up there. The board, its heights or its basins moving REBUILD it. The tear-out moving (staging, each frame of a flight, the put-back) only re-PLACES the staged cells' texels in the kept image, whose texture every shader stays bound to. So a flight never walks the board ([#1562](https://github.com/Phaazoid/Godoiosis/issues/1562): it used to rebuild the whole mask every flight frame, about 13 ms on Prolog under any sky). It is built only for a reader: every look draws off it, and under a clear sky the wind's specks pull it through `WeatherMirror.mask()`. The shaders decode it as `Terrain.height_at_uv` does; `WeatherMask.surface_at` is the same lookup in GDScript, and `test_weather_mask` pins it against `BoardSpace.surface_height_at` on flat, ramp and corner cells. It is the board-mask route of #552 and #656 (a continuous per-cell effect reads a mask, never an emitter per cell), pushed as a MATERIAL uniform since the materials are built in code, so `project.godot` carries no new globals.
- **Splashes are their own system** (`splash.gdshader`): rings born on the ground at their own rate over the same box, lying on the surface's slope and played as `WeatherArt`'s flipbook. They are not tied to particular drops, so no sub-emitter is needed, and the eye cannot tell.
- **The amount is never authored** (#656: past `amount`, births are dropped silently), and **a system born in the camera's box is HELD at its cap** (`WeatherMirror.hold_emitter`, #1304). That covers rain, splashes, flakes, ground drift and the wind's specks.
  - **Setting `amount` restarts a system and replays its whole lifetime in one frame** (`preprocess`).
  - **Why holding matters:** the camera's box is fitted to the view, so every zoom moved the wanted count. A slow flake falls from above the camera for 20–120 s, so a re-size meant simulating up to 200k flakes for a minute in one frame. Measured on Level_1 with a wheel sweep, the worst frames were Light Snow 1363 ms, Sandstorm 376, Dust Wall 254 and Blizzard 229; clear stayed at 14. Held, every one peaks at 16 ms or less.
  - **What follows the view:** only the `lifetime` and a `keep` share that trims births to the authored density. **Setting `lifetime` restarts nothing** (measured: moving flake pixels held at 3,700–4,200 through a lifetime change, against 52 after an amount change). Past the cap the density thins.
  - **The trade-off, the dev's ruling (2026-10-10):** after a big zoom-out the outer area refills over the fall time instead of instantly. That's a few seconds for sand and blizzards and up to ~30 s for Light Snow *(since [#1305](https://github.com/Phaazoid/Godoiosis/issues/1305) a flake falls only from its ceiling, so Light Snow's fall takes about 7.5 s: its 12-unit ceiling over its 1.6 fall speed)*.
  - **A weather switch** `restart()`s the held systems, so the new weather starts already falling. That one replay at the cap costs about 0.2 s, once.
  - **Board-sized systems** (fog cards, grit, motes and embers) keep `size_emitter`, whose count moves only with the board or a dial.
- **The ground is two board-sized decals** (`WetGround`), tall enough to reach the stage, on the ground layer only. The WET layer darkens and glosses every cell with ground and no water. The PUDDLES lie on flat, walkable, dry ground, each drawn **inside its own cell's block with an inset**, so a puddle past its tile or over nothing cannot be drawn (dev: *"some of the puddles were appearing past their tiles, over nothing"*). Which cells puddle is fixed per cell (fire's seed policy), and a lower coverage is a subset of a higher one. **Measured on 4.7.1: a decal's ORM rides its ALBEDO ALPHA.** An ORM with no albedo texture changed no pixel, and with one the brightest ground pixel went from 0.40 to 1.0, so each decal pairs its albedo with a one-texel ORM. Its textures are REASSIGNED, never `update()`d (#358). **Every weather decal fades at `WeatherMirror.WALL_FADE` (0.55), above the 0.5 a wall sits at** -- see *Snow, round 2* below for the measurement; the wet sheen had painted every cliff at about 13% until then.
- **The storm strikes beyond the board's edge and never onto a cell** (dev ruling: a bolt on a tile reads as an attack). `StormBolts.plan_strike` places a bolt on a bearing past the board's corner radius, and `keep_outside` holds every kink off the board, on the plan and on every re-roll; `test_storm_bolts` asks it over hundreds of strikes. It is drawn on `ArcLightning`'s look through `BoardOverlays.make_ribbon` (hoisted out of ArcLightning for this second drawer), so there is one answer to what lightning looks like. A strike also drives the WHITE-OUT as its THIRD driver, a `DirectionalLight3D` in from the strike's side with long shadows, and the sky's glow. **At play distance the board fills the frame, so a bolt is seen only in the battle zoom and wide shots**; while planning, the flash, the light and the glow carry the strike. Under #217's setting a strike is one soft swell at half strength.
- **The sky glow writes `ProceduralSkyMaterial.energy_multiplier`, a property no Look knob names**, and `test_weather_mirror` keeps it that way, so a preset can never fight the storm for it. When #278's stack exists the glow becomes one of its interrupts.
- **Declared residuals.** Units are dry in the rain until their first turn ends (the soak's clock). Burning tiles keep burning (the dev's ruling; dousing is #277's). A hitstop freezes the rain with the world (#358's measurement). Drops are unshaded, so a strike brightens them only through the white-out. The END OF TURN row's rain icon is a generated PLACEHOLDER.
- **What no headless case sees is measured by `tools/weather_probe/`**: it loads a real mission into the real Battle3D and counts what the rain moves against a clear frame, what the decals alone darken, and that a strike reaches the screen and draws its bolt. Re-run it after an engine upgrade or a shader change.

### Weather: snow, and a weather's own grade ([#1269](https://github.com/Phaazoid/Godoiosis/issues/1269), BUILT 2026-10-09)

The second slice of #277, grilled against two rounds of rendered mockups; the rulings are in #1269's body. Three strengths, each its own weather (rain's ruling): **Light Snow, Snow, Blizzard**. **A LOOK ONLY** (dev: *"Full look, rules later"*): no `WeatherRules` file, so `TileHitAction.soaks` adds nothing and the parity ledger declares all three `inert()` -- the snow on a unit and its frost breath are drawn before any Chilled rule backs them. 3D only, on #292, as rain is. *(Since #1324 each has a `WeatherRules` file that moves the air's reading and soaks nobody: [terrain.md](terrain.md)'s #1324 banner. Since #1660 Snow and Blizzard freeze water at the round's end and a Blizzard chills, so the frost on a unit in a blizzard is backed by a rule: [terrain.md](terrain.md)'s #1660 banner.)*

**What falls is the look's `Fall`** (`WeatherLook.Fall`, RAIN or SNOW). Every rain path in `WeatherMirror` is gated on it, the snow fields sit in their own export groups, and Project → Weather draws only the rows of the look's fall (a `ROWS` entry's `fall` key; `WeatherLook.row_shows` is the one rule). The grade fields belong to either.

**By strength** (the dev's table; every value a knob, the shipped files written through `DevWidgets.save_over`):

| | Ground | What settles | Also |
|---|---|---|---|
| Light Snow | a dusting: frost and flecks | nothing | a slight cold grade |
| Snow | patches | caps on rocks and props, not units | |
| Blizzard | nearly full cover | caps on everything, units included, and every standing unit's breath fogs | swirling flakes, ground drift, the whiteout veil |

- **Flakes** (`snow.gdshader`) are born in rain's frustum-fitted box (`view_box`, extracted so both falls share it, and public since #1286 so the wind's specks share it too) and fall slowly, each wandering on a per-flake SWAY and a shared SWIRL -- a divergence-free field of eddies that LOOPS the flakes when it outruns the fall, which is what keeps a blizzard from reading as rain (the dev's round-2 note on the mockup). A flake that lands LIES there for its settle time and melts. **Since [#1305](https://github.com/Phaazoid/Godoiosis/issues/1305) a flake is born no higher than its look's CEILING above the ground at the centre of the view, and lives only long enough to fall to that ground** (`flake_ceiling`, 12 world units by default; the wind's upwind pad shrinks with the fall), fading in and out by its age (`flake_fade_in` / `flake_fade_out`, shares of its life; `snow.gdshader` keeps the age in `COLOR.r`, which reaches the draw shader). Before it, a flake was born above the camera and lived until it had fallen past the bottom of the frame, so on a board seen zoomed out the held budget sat above the camera and upwind and renewed slowly: Level_1 at its widest drew 1,101 Ash Storm flakes on screen, about 9,000 with the ceiling. **The trade, ruled by the dev off a sheet and two clips:** zoomed out, no flakes fall high by the camera, and a flake over ground lower than the view's centre, or past the board's edge, fades out above it. That is the flakes' rule; rain's *only off screen* stands. **The board's own height range was tried as the ground and rejected by measurement**: its taller column stretched slow ash, so Ash Storm drew 2.3x today's flakes at Level_1's opening shot and a quarter fewer zoomed out than the approved prototype. `snow_flake.gdshader` draws one of `WeatherArt.flakes`' two frames per flake -- a single art pixel or a plus -- at the sprites' texel density, faded near the lens. **Measured**: slow flakes live long, so the amount is large (the shipped blizzard wants about 136k on The Ford's view); `MAX_FLAKES` is 200k. Close up no strength reaches it; zoomed out to the widest, Ashfall and Ash Storm still do on Level_1 and The Quarry, so their density thins there (#1305 measured it). `tools/weather_probe` prints wanted against drawn.
- **Ground drift** (`snow_drift.gdshader`) is loose snow born on the ground and streamed along the wind, riding the surface and dying over the void or at a step; it is drawn by `rain_drop.gdshader` as a streak along its own velocity, which gained an `age_fade` rain never reads. Only a drift rate above zero runs it.
- **The cover is a third ground decal** painted by `SnowGround`: where rain wets (`WetGround.is_wettable`, reused), each cell only inside its own block, so nothing lies past its tile or over a hole. Patches are the engine's value noise (`FastNoiseLite.get_image`, native, offset to each art pixel's BOARD position) thresholded with a Bayer-dithered edge, so they flow across neighbouring cells and stop dead at water; frost whitens, flecks sprinkle. A higher cover is a superset of a lower one, and since #1278 a slope keeps only a share of it and the cover stands up off the ground (*Snow, round 2* below). **Measured**: the same noise in GDScript cost 6.6 microseconds a pixel, 4.3 s on a 64x40 board; native it is about 0.6 s there, and a repaint after the first waits for a slider to settle (`COVER_SETTLE`).
- **Caps.** A BLOCK prop takes a decal masked to the new `PROP_RENDER_LAYER` (see *The ground owns render layer 1*), whose `normal_fade` keeps its sides bare. A BILLBOARD prop's faces stand upright where no decal settles, so it wears an overlay sprite of `SnowCapArt` (snow on the art's top edges and the texel under them), built lazily through `BoardMirror.set_snow`, the one door (`set_prop_caps` until #1278 gave it the tufts too); a prop built while it snows is dressed at once. **The top edge is `StatusArt.is_top_edge`, the rime's own rule, asked of the cropped FRAME** -- a packed tileset's neighbour is not air. Tufts take none: since #1278 tall grass and flowers are BURIED while it snows. Measured on the real renderer: the overlay draws over its prop with no z-fight.
- **Units** wear the cap through `UnitSprite3D.show_cap`, beside `show_status` and `set_tint`, on the status material: one texel of snow PILED on the open air above the silhouette's TOPMOST texel per column (the mockup's rule; capping every top edge read as noise, and whitening the outline lost the silhouette against white ground). The shader scans up no further than the shown frame (`frame_origin`). `UnitMirror` fades ONE board-wide level on the scaled clock; ghosts wear it and the hover stand-in does not, as for states. **The cap's colour is the look's `unit_cap_color`** since #1278's follow-up (it was `snow_color`, one colour for ground, props and units, until the dev found the caps vanished against a white ground and picked "deep ice" blue from in-engine renders); props keep `snow_color`, and there is still no StatusLook cap knob. **Breath**: `StatusWorld.wear` takes a breath level, `_breathe` uses the larger of it and the chill, and a downed body does not breathe; mist and drips still read the state, so nothing fakes CHILLED. `StatusParticles.WEARERS` is now 48, a whole roster.
- **The grade is the WEATHER's** (dev: *"I also like the cold look that you showed"*), a new doctrine beside rain's: `WeatherGrade`, a canvas layer at -1 holding a full-rect `weather_grade.gdshader` reading `hint_screen_texture`. **Measured before it was built:** a layer below the 2D game's (0) grades the finished 3D frame, after the board's own look, and the HUD's pixels do not move -- the probe re-checks it on every snow. Saturation, brightness and a tint (its alpha the amount), then the blizzard's WHITEOUT, slow noise bands drifting with the wind. It eases between weathers over `grade_fade`, is hidden at identity, and writes nothing but its own material: no Environment property and no Look knob, which `test_weather_mirror` keeps true. **Declared**: it grades everything in the 3D frame -- move and attack tiles, HP cubes and the player's colour-blind aim palette -- and the semi-transparent markup loses contrast over a full white cover; the shipped saturations stay moderate for that reason.
- **What no headless case sees**: `tools/weather_probe` measures each strength on a grass board (flakes, the cover, the grade greying the board, the HUD unmoved) and saves crops of a unit and the view, and since #1305 counts the falling flakes, tinted magenta (luminance hides grey ash on soot), at the opening shot and at the widest, failing if the widest keeps under three quarters of them (sand is left out: its moving dust swamps the count); `tools/sprite_parity` saves a capped sprite.

### Snow, round 2: a readable ground ([#1278](https://github.com/Phaazoid/Godoiosis/issues/1278), BUILT 2026-10-09)

The dev's review of #1269: *"The ground being full white makes it very difficult to see small hills, and we can't really see the snow on units because of the basically full white backdrop. Also, it is silly that the grass and flowers pop through the snow."* Plus two bugs he filed from play: a checkerboard when zoomed out, and snow painting the walls it touches. The ground was ruled from in-engine renders of four flat options he turned down and two with depth; he took **relief plus slopes shedding**, asking for room to tune it. The units' cap colour waits until the ground is settled (his call).

- **Slopes shed snow.** `SnowGround.paint_cover` takes the heights and a `slope_cover` share: any cell `BoardHeights.is_ramp` answers for keeps `cover * slope_cover`, so a hill reads by its thin flanks. The threshold is per cell, so a higher cover is still a superset of a lower one on every cell. Light Snow keeps everything (a dusting has nothing to shed).
- **The cover stands up.** `SnowGround.relief` turns the painted cover into the decal's `texture_normal`: every full-alpha pixel is raised, its top lumped by a second board-keyed native noise, its edge softened by a bilinear resize round trip, then `Image.bump_map_to_normal_map`. **That pass WRAPS its last row and column onto the first**, so the height map takes a bare margin first and is cropped after. A decal's normal map is masked by its albedo alpha, so bare ground takes none. Flecks are full-alpha too and catch a little relief, by design. Relief 0 assigns no normal map at all.
- **Five knobs on Project → Weather**: Slopes keep, Relief, Edge softness, Lumps, Lump size. The cover's key carries all five and the heights version, so editing a slope repaints. **Measured**: cover and relief together repaint Level 1 (480x320 art pixels) in about 90 ms.
- **Rejected: real geometry.** A slab of snow a couple of art pixels thick, with walls, shadows and AO, was built and rendered beside the relief. It OCCLUDES the ground markup (move tiles, aim footprints), which a decal never can, and every fleck became a pillar.
- **Tall grass and flowers hide in any snow** (dev: *"Hidden in any snow"*). `BoardMirror.set_snow(caps, cap_color, buries_tufts)` is the one door for what the snow does to props, and whether a blade shows is ONE rule, `_tuft_shown`: its density rank (#904) and not buried. A prop built while it snows is dressed in `_reconcile_prop`, caps and tufts alike. Buried is derived from the fall rather than a knob, by the ruling; winter plants to stand in their place are [#1274](https://github.com/Phaazoid/Godoiosis/issues/1274).
- **Snow on walls was the decals' `normal_fade`.** Godot remaps the angle between a surface and the decal's axis to 0..1 before fading, so a vertical face sits at 0.5 and any fade below that paints it. The weather decals used 0.35. **Measured on the dev's board**: a wall pixel read (161,153,152) under snow and (133,113,96) with the cover hidden, and exactly (133,113,96) again at a fade of 0.5. All four weather decals (wet, puddles, cover, caps) take `WALL_FADE` 0.55, which leaves a 45-degree ramp about 79% of its snow. The damp blot (`StatusWorld`) already fades at 0.5.
- **The checkerboard was the whiteout veil's hash.** `weather_grade.gdshader` hashed each lattice corner with `fract(sin(x) * 43758)`, which turns a last-bit difference into a different value, and the GPU rounds a shared corner differently in neighbouring cells, so cells disagreed and met along hard straight seams. **A hash read at a shared lattice corner must be an INTEGER hash** on the corner's integer coordinates (`weather_mask.gdshaderinc` already used one). `tools/weather_probe` now renders the veil alone in an isolated viewport and fails on a jump between neighbouring pixels past what smooth noise can make: the old shader measured 153 levels, the fixed one 6.

### Weather: fog ([#1285](https://github.com/Phaazoid/Godoiosis/issues/1285), BUILT 2026-10-09)

The third slice of #277, ruled over two rounds of in-engine renders on Terraces; the rulings are in #1285's body. Three strengths, each its own weather: **Mist, Fog, Thick Fog**. **A LOOK ONLY** (dev: *"Full look, rules later"*, snow's ruling): no `WeatherRules` file, the parity ledger declares all three `inert()`, and the elemental table's Fog row (less sight, less LDR) is unbuilt *(since #1324 each has a `WeatherRules` file that adds vapor to the air's reading and soaks nobody, and its parity rows are no longer `inert()`: [terrain.md](terrain.md)'s #1324 banner)*. 3D only, on #292, as the other weathers are. Its wind was the look's own until [#1286](https://github.com/Phaazoid/Godoiosis/issues/1286), which made the wind the BOARD's: see *Weather: wind*. *(Since #1324 each has a `WeatherRules` file that moves the air's reading and soaks nobody: [terrain.md](terrain.md)'s #1324 banner.)*

**What fog IS** (the dev's pick of four shapes; the plain haze was rejected): a **ground layer** over every surface, **pooling** in the low ground with the high ground standing clear, and drifting **banks** that swallow units. By strength, as first built: Mist pooled only, Fog added the layer, Thick Fog added the banks. **RE-TUNED the same day, after the dev's first play (2026-10-09): that whole ladder was too thick, and the old Mist is the thickest fog** (dev: *"where you have mist, is what I envision the thickest level of fog to be"*). So Thick Fog is the old Mist exactly, and Fog and Mist are two lighter steps of the same shape: all three pool in the low ground with the high ground clear, and they differ only in how much (the pass's strength, pool depth, and the cards' amount, opacity and height). **No rung uses the ground layer or the banks now**; both stay as dials on the Weather page, so a look can take them back. The script's fog defaults are the middle rung, Fog, so a fresh fog look starts there.

**How it is DRAWN** is the dev's "mix 4" of four mixes rendered in motion: *"cards lead, a thin pass under them"*, with dials. A third `WeatherLook.Fall`, FOG, gates it; every value is a row on Project → Weather (a row's `fall` may now name a list, so density and fall speed show for rain and snow only).

- **`fog_field.gdshaderinc` is the one answer to how thick the fog is at a point**, and both halves include it, so a card can never drift where the pass says there is none: the layer over the surface, the pooled depth, the banks (board-keyed noise, about four to a tile of `WeatherArt.fog_noise`), all faded at the board's edge and broken up by drifting noise. The ground is `WeatherMask`'s -- the rain's mask, no second height texture -- so fog follows a tear-out onto the stage as rain does.
- **`FogGround` is where fog may stand**, one texel a cell read linear: R the EDGE FADE (a third on a cell beside a hole or off the board, full a cell further in by default -- the render the dev picked kept fog up to the edge without a wall there), G the POOLED DEPTH. **Pooled fog is a depth over each cell's OWN ground, never a level the low ground fills up to** -- the dev's ruling against the rectangle of fog a fill-to-level pooling stood over the ramp off Terraces's stage. The pool level is the height a `pool_share` of the board's surfaces lie at or under, so a board's low ground is its own. `test_fog_ground` holds the no-box rule as a property; a fill-to-level mutant breaks it.
- **The pass** (`fog_pass.gdshader`) is a full-screen quad marching each view ray from the eye to the depth buffer's surface through the slab fog can stand in (`WeatherMask.span` plus the tallest reach), 24 jittered steps. **Pixel steps** snap each sample's x and z to the ground's art grid and band the opacity -- never y, which round 1 measured as stair ladders up every wall.
- **The cards** (`fog_card.gdshader`, drawn by `fog_card_draw.gdshader`) are `WeatherArt.fog_wisps`' three generated PLACEHOLDER wisps, born over the whole BOARD only where there is fog on the ground below, drifting with the wind and riding the surface DOWN but never up: a card meeting higher ground holds its height and dissolves against the face, and a ramp counts as higher ground (dev, 2026-10-09, on the verticality board: wisps jumping up platforms *"looks kinda silly"*, while rolling down them *"makes sense"*). **Down is slow too**: a card coming off higher ground still eases down, but never faster than **Card sink** (`card_sink`, world units a second, default 0.25, about four seconds a level), so fog spills off a ledge at a slant instead of dropping (dev, same day: the fall was *"really fast especially from higher platforms"*). **And a card never pops out at the board's edge**: one drifting out over the void, off the board or over a hole, holds its height, keeps drifting and dissolves instead of dying on the spot (dev, same day: *"when entire clouds pop out of existence, it looks kinda silly"*). A card is 2.75 cells wide at the default size, so half the wisp was already hanging past the edge when its centre crossed. Both dissolves take **Card dissolve** (`card_dissolve`, seconds, default 1.0; the wall dissolve was a 0.5 s constant before it became the dial), and once begun a dissolve finishes. Both dials apply to every fog strength. The dissolve rides the particle's own `COLOR.a`, all four `CUSTOM` channels being taken, faded over their life and by the fog under them. **A card asks WHERE there is fog, at the ground, not how thick it is at its own height**: the first build asked the latter and every card came out faint. They draw at the GROUND art's density (`ART_PIXELS_PER_CELL`, 16 a cell), the density the dev picked them at, so they are chunkier than a unit's 32. **The board is their birth box, never the view, and that is measured**: they first shared the rain's camera-fitted box, whose area moves with every zoom, and setting a system's `amount` RESTARTS it -- through one zoom out and back the amount changed six times and every card was re-dealt each time, so the clouds visibly changed shape (dev report; 63,962 sampled pixels moved against 17,821 for the drift alone). Rain and the flakes keep the view box, because a falling thing must fill the view. Since #1304 they are held at their cap, so a zoom re-deals and re-sizes nothing there either: re-sizing had also cost whole frames, because a slow flake lives up to two minutes.
- **Ordering.** Both sort under every piece of markup, the gas floor included (`BoardOverlays.FOG_RENDER_PRIORITY`, `FOG_CARD_RENDER_PRIORITY`: the dev's "markup and rings stay on top"). Units draw after the pass, so the pass veils the ground and never a unit; a unit is crossed only by a card nearer the camera, which is the swallow in the renders. A card can cross a unit's opaque health cubes the same way; the default card height keeps them low.
- **Colour** is the look's `fog_color`, taken toward the sky's horizon by `sky_tint` (`WeatherMirror.fog_tint`). The sky is read and never written, so a night look darkens the fog without the two fighting. The grade is the weather's own, snow's machinery, no new field.
- **The noise drifts on the mirror's own scaled clock** (`fog_drift`), so a hitstop holds the fog with the world, as #358 measured particles do.
- **A declared SECOND volume renderer.** `GasVolumeEffect` (above) is a compute march too, but over `GasField` regions in disjoint boxes and behind #508's open mix pick; fog's density is a board-wide function of the ground. Riding one renderer would make a weather change a gas change, so there are two, named here.
- **Measured** by `tools/weather_probe`: each strength changes the board, the End Turn button's pixels never move, and -- zoomed out with the grade held at identity -- the void three cells past the board's edge does not change (a fog allowed over the void touches 3275-7056 of its 7830 sampled pixels). A void pixel counts past 0.02 in luminance, because **the look's own volumetric fog dithers the background by a level from frame to frame** with no weather at all. Fog costs about 0.1-0.8 ms of GPU at 1280x720 on the dev's card, varying run to run. The pass's cost grows with the pixel count, so expect roughly twice that at 1080p, against the gas's 1.2 ms there; the step count is the lever if it ever matters.

### Weather: wind ([#1286](https://github.com/Phaazoid/Godoiosis/issues/1286), BUILT 2026-10-10)

The fourth slice of #277, and not a fourth weather: **the wind is a second board axis beside the weather**, so it blows under any of them (dev: *"wind as a separate toggle with different strengths that can be applied alongside other weathers"*). Four strengths, `Wind.Kind` (Calm, Breeze, Strong Wind, Gale; APPEND-ONLY, Calm the default and the "off", `Weather.CLEAR`'s shape), and a direction, `Wind.Direction`, eight compass points with East first (east is +x, south +z, north grid up). The board carries both (`ScenarioData.wind`, `wind_direction`); `ScenarioManager.current_wind` / `current_wind_direction` are the live store, captured and applied with the scenario so a save slot, F2, a report and a replay carry them, and zeroed by `clear_board`. Authored on Project → Scenario beside the weather (*Wind* and *toward*); tuned on Project → Weather, whose picker lists the three strengths after the weathers. **A LOOK ONLY** (dev: *"Looks only, rules later"*): no rule reads it, `BoardContext` has no wind, and the parity ledger's `winds()` axis declares every strength `never` for Play and AI, so `test_the_wind_reaches_no_rule` reds the day one does. The elemental table's Tempest row (shoving units, scattering gas) stays #277's. 3D only, on #292. *(The rules came with [#1660](https://github.com/Phaazoid/Godoiosis/issues/1660), 2026-11-12: `BoardContext.wind` carries the wind, each strength's `WindRules` file drifts gas downwind each round and leans on a shove with or against it, and `test_the_wind_reaches_no_rule` became `test_a_wind_declared_inert_has_no_rules`, the gas and weather twin. Nothing here changed: the look is still `WindLook`, and a gas cloud's DRAWN drift is still its `wind_share` of the board's wind, which now also walks the cloud a tile at the round's end. See [terrain.md](terrain.md)'s #1286 banner.)*

**The board's wind is the only wind** (dev: *"Board's wind only"*). `WeatherLook` lost `wind_x` / `wind_z` and `GasLook.wind` became `wind_share`, so a blizzard on a calm board falls straight and nothing drifts in still air. **`WindLook.vector(kind, direction)` is the ONE composition** (world units a second, zero at Calm), and battle3d composes it once into a `wind_source` it hands to WeatherMirror, GasMirror, BoardMirror and WindMirror. Each strength's look is a `WindLook` file under `Resources/WindLooks/`; Calm has none.

- **The weathers.** Rain and snow fall with the board's wind; fog's noise and cards drift at its `fog_speed` share; the blizzard's ground drift stops at Calm, there being nothing to stream it along; the whiteout veil keeps its own slow drift in a fixed direction *(at its own `veil_speed`; only its sideways sense follows the sign of the wind's x, `WeatherGrade.drive`)*.
- **Gas drift.** Each gas's drawn drift is the board's wind times its `wind_share` (packed into float slot 20 of its look by `GasMirror`, which repacks when the wind changes); at Calm a cloud only churns. The spread rule is untouched. *(Until #1660: the round now also walks each cloud its `WindRules.drift` tiles downwind, `GasSpread._drift`.)*
- **Plants sway.** Tufts, tall grass and tree billboards lean along the wind, sheared above their base (`prop_sway.gdshaderinc`) with a per-plant flutter, on the same gust envelope as the specks (`WindMirror.gust_at`) and on BoardMirror's scaled clock, so a hitstop freezes them. A gale leans a plant a quarter of its height (the dev's pick of three renders), a breeze a fifth of that. The sway needs a shader on a prop sprite, and the engine's Sprite3D material already had one hand copy, so **that copy was SPLIT out of `unit_status.gdshaderinc` into `sprite_material.gdshaderinc`**, included by both rather than copied a second time; `tools/sprite_parity` measures the unit material, a plant and a snow-capped plant at 0 differing pixels against the engine's own. **A plant wears the sway material only while the wind blows** (`BoardMirror._dress_for_wind`, at a prop's build and at every change of the wind or the snow); at Calm it is back on the engine's, and a snow cap sways with its plant.
- **Blown specks** (`wind_speck.gdshader`, drawn by `wind_speck_draw.gdshader`): leaves and dust, a mix by default (the dev's pick), `WeatherArt.specks`' generated PLACEHOLDERS (four leaf frames that tumble, two of dust). One emitter, born in the weather's own view box (`WeatherMirror.view_box`, public now) on the weather's own ground mask (`WeatherMirror.mask()`), so the wind adds no second answer to where the camera looks or where the ground is. Held at their cap like everything else in that box (#1304), so a zoom never re-deals them. They streak along the wind, flutter across it, and die over the void or against rising ground. **Under a CLEAR sky only** (dev, 2026-10-10: *"it shouldn't happen when wind is mixed with other weathers"*): `WindMirror` asks `WeatherMirror.kind()`, the weather it is drawing.
- **Cloud shadows** (`cloud_shadow.gdshader`): a full-screen pass on the fog pass's pattern, rebuilding the ground point from depth and darkening it under drifting seamless noise (`WeatherArt.fog_noise`), the sky skipped. **They drift at a small share of the wind** (`cloud_speed`, 0.2; dev, 2026-10-10: *"clouds are very far away, their shadows generally move slower than particulates in the air. Even a slower moving cloud shadow gives the impression of fast wind"*). Pixel-stepped edges by default, a per-strength toggle (`cloud_pixels`): the dev could not tell the two apart in stills, so the pick is his in play. **Under a CLEAR sky only**, like the specks (dev, 2026-10-10: an overcast sky casts no cloud shadows).
- **Ordering.** The shadows sort under the fog (`BoardOverlays.CLOUD_RENDER_PRIORITY`) and the specks just over the fog cards (`SPECK_RENDER_PRIORITY`), both under every piece of markup. Units draw after the shadow pass, so it darkens the ground and the props and never a unit.
- **Measured** by `tools/weather_probe` on Level_1: each strength changes more of the board than the one below it, the End Turn button never moves, and (on Terraces, zoomed out, since Level_1 fills the frame) a gale leaves the void past the board's edge untouched. The cloud pass costs less than the GPU timer's run-to-run noise. **No headless case sees** the sway, the specks' motion or the clouds' drift; the renders and the dev's play are the check.

### Dust motes in a clear board's air ([#551](https://github.com/Phaazoid/Godoiosis/issues/551), BUILT 2026-12-26)

Small lit specks hanging over the whole board. They glint in the sun and go dark in shadow, so a low sun picks its light out of the air. Built from the look the dev approved in a mock. **A LOOK ONLY**: no rule reads them.

- **Off until a Mood asks.** `density` is motes over each cell and every shipped Mood holds 0, where nothing is dealt, drawn or placed. Density, brightness and tint are the Mood's (the Moods tab, "Dust motes", beside the fog); size, forward glow, height, drift and life are the game's (the Game tab, same name).
- **Lit, not glowing.** `dust_mote_draw.gdshader` adds the scene's own light and nothing else, brighter towards the sun (`forward_glow`). So a dim board has dim dust, and a night board needs a higher brightness before any shows. The shader must never set `shadows_disabled`: that stops a mote being shaded at all, not only casting.
- **The aurora's motes with another draw.** `DustMotes` holds one `RisingMotes`, whose `spread` is the birth box, count and wind the other two already used, and whose shader took `hangs` and `drift` (off for them, and their frames came out pixel-identical). Born over the BOARD, so a zoom never re-deals them; each board load does, on the free seed above.
- **A clear sky and the 3D view only**, like the wind's specks. They hang rather than blow: a tenth of the board's wind, since half of it emptied the upwind side. One carried past the board's edge dies there.
- **Under everything that has to be read.** `BoardOverlays.DUST_RENDER_PRIORITY` is one over the specks: below the markup, the effects, the units and the bars. No twinkle, so #217 has nothing to switch off.
- **In a fight they stay with the resting board**, so the lifted stage has a few at most.
- **Measured** on the dev's PC at 1080p, close and zoomed out, at 1, 3 and 8 a cell: every difference was inside the GPU timer's noise (about 0.2 ms). The script costs under 0.1 ms a frame while they are out. `tools/weather_probe -- only=motes` re-measures it, and checks that no sampled unit or HUD pixel moves and none lands past the edge.
- **Not built:** drifting pollen and leaves, the rest of #551.

### Weather: aurora ([#1298](https://github.com/Phaazoid/Godoiosis/issues/1298), BUILT 2026-10-10)

The fifth slice of #277: the table's **Aetheric Storm / Aurora** row, as three strengths, each its own weather: **Faint Aurora, Aurora, Aetheric Storm** (`Weather.Kind`, appended). **A LOOK ONLY**, like the snows and fogs: no `WeatherRules` file, the parity ledger declares all three `inert()`, and the row's rule (a boosted aura, free AETHER conduction) waits on the alchemy layer. The aether is the heavens (codev), so an aetheric storm is the heavens coming down to the board. A fourth `WeatherLook.Fall`, AURORA, gates it (the page's first row reads **Draws as** now), and every value is a row on Project → Weather. *(Since #1324 each has a `WeatherRules` file that moves the air's reading and soaks nobody: [terrain.md](terrain.md)'s #1324 banner.)*

**The sky is never in frame, so the whole look lives on the board.** The rig's FOV is 30° and its tilt band -80°..-20°, so the top of the frame points at least 5° below the horizon. Letting the player look up is pinned as [#1299](https://github.com/Phaazoid/Godoiosis/issues/1299). The look was picked from in-engine prototype renders and two captioned clips (step 1), and these are the dev's picks:

- **Glow curtains**, not the "lit" style: `aurora_curtain.gdshader`, a full-screen pass that rebuilds the ground point from depth and ADDS bands of light there (`blend_add`, so it only brightens). Each band swings along its line, ramping from a heart colour to a fringe colour across its width, broken along its length by drifting rays (`WeatherArt.fog_noise`). The light thins off steep faces (the ground normal from screen derivatives), so a curtain never streaks down a cliff, and the sky is skipped, so the void stays untouched.
- **Pixel steps, with soft as a dev switch** (`curtain_pixels`): the ground point snaps to the art grid and the glow brightens in five steps.
- **The colour CYCLES** (dev: *"this is our own special effect"*): three schemes (A green into pink, B aether orchid into violet, C teal into aether pink), six `Color` rows, each held for `scheme_seconds` (12) and blended into the next over its last `scheme_blend` (a third). **One CPU clock** (`AuroraLights.scheme_at`, pure) picks the pair, and the curtains, the light and the motes all take it, so all three shift together.
- **An aurora light on everything**: a `DirectionalLight3D` in the cycle's colours (swinging slowly between the pair), coming in at the look's elevation (40°) from in front of the camera, following its yaw, because units and plants are camera-facing sprites a light from overhead would miss. No shadows, `light_volumetric_fog_energy` 0, `SKY_MODE_LIGHT_ONLY`. The prototype measured it lighting units once its energy was raised (0.6 / 1.2 / 1.6 by strength).
- **Rising motes** (`aurora_mote.gdshader`, drawn by `aurora_mote_draw.gdshader`): born everywhere over the BOARD on the weather's ground mask (`WeatherMirror.board_rect` / `mask()`) -- never the view box, since a mote count sized off the camera re-dealt every mote on each zoom, the fog cards' #1289 lesson met again in play, rising at their own share of `mote_rise`, drifting with half the board's wind (straight up at Calm), dying over the void. **Dots** (2x2 art pixels, camera-facing) for Faint Aurora and Aurora, **streaks** (1x6, upright, stepping from dim at the top to bright at the bottom) for the Aetheric Storm (`mote_shape`, the dev's pick). Drawn additively in the fringe colour eased a third toward white. **The shape is generated in the draw shader**, so the motes need no art and add no static to `WeatherArt`. Kept subtle (0.05 / 0.15 / 0.4 a cell a second).
- **Discharges, Aetheric Storm only**: the thunderstorm's strike, unchanged, turned on by the look's `lightning`; the Storm rows now show on aurora pages too. **A bolt's corona is its look's `bolt_element`** (`ElementPalette`), SHOCK by default and AETHER for this storm, carried PER BOLT on the strip's vertex colour with the corona material left white (`sight_beam.gdshader` multiplies by `COLOR`, #887's channel), so the thunderstorm's file and look are unchanged. **A fix found in review**: a strike's height read `_aim_y`, which only a fall's birth box set as a side effect; `_strike` now asks the camera's aim itself, so an aurora storm with its motes off strikes from the right height.
- **Day boards: the weather darkens them itself**, through its own grade (brightness 0.88 / 0.75 / 0.65, lower saturation, a violet tint), so the curtains read on a bright board as dusk. The grade darkens the finished frame, curtains included; if Day curtains still do not read in play, the next step is darkening the ground UNDER the glow inside the curtain pass.
- **Photosensitivity (#217)** holds the slow pulse the light and the curtains share at its mean (`AuroraLights.pulse_at`); the cycle and the ripple stay, being gradual. The motes do not twinkle, so there is nothing of theirs to hold, and the discharges get the storm's existing softening.
- **It eases** in and out over the look's `grade_fade`, driven above `WeatherMirror._process`'s early return as the grade is, so leaving an aurora fades it rather than popping it.
- **Structure.** `AuroraLights` (`presentation/`) is a child `WeatherMirror` builds and drives (`aurora()`), listed in its `emitters()` cull sweep and its mask list; its motes are a `RisingMotes` since #1302, which hoisted them so an ashfall's embers share the one birth box. Three copies became one in the same diff: **`BoardOverlays.make_screen_pass`** mounts the fog's pass, the clouds' and the curtains'; **`screen_ground.gdshaderinc`** is the depth-to-ground lookup, sky test, art snap and banding all three passes hand-copied (functions only, so it adds no uniform to collide with `weather_mask`'s `cell_size` -- which a parameter named `cell_size` DID, caught by the parse case); and `WeatherMirror.process_material` / `draw_material` / `particles` are static, so the wind's and the aurora's emitters are built the one way.
- **Ordering.** The curtains sort under the clouds' slot, the fog and every piece of markup (`BoardOverlays.AURORA_RENDER_PRIORITY`), so move tiles and rings read over the light and units draw after it. The motes share the specks' slot (`MOTE_RENDER_PRIORITY`), declared: the specks blow under a clear sky only, so the two never draw together.
- **Measured** by `tools/weather_probe` on Terraces: each strength changes more of the board than the one below it (mostly the grade), the End Turn button never moves, and zoomed out with the grade at identity and the strikes off, the void past the edge is untouched. About 0.15 ms of GPU at 1280x720 on the dev's card. **No headless case sees** the curtains' ripple, the cycle's blend or the motes' rise; the clips and the dev's play are the check.

### Weather: ball lightning ([#1308](https://github.com/Phaazoid/Godoiosis/issues/1308), BUILT 2026-12-26)

A few glowing globes loose over an Aetheric Storm's board. **The dev's pick of three mocked in motion** (*"I like the globe. I think it's a good starting point, good enough to put in the game as is, at least"*), the other two being a bare spark darting between the units and a low spark crawling the seams between tiles. Both nearly vanished over pale ground or gas and sat among the ground marks, and a spark with four long arms read as a tiny running person. **A LOOK ONLY**: no rule reads an orb.

- **What one is.** A globe with a bright rim, a dark skin and three slow threads turning in it, 1.5 cells up, carried on half the board's wind plus a slow wander of its own, throwing a small shadowless light. The storm's grade darkens the finished frame, so nothing can be drawn brighter than the ground: **the dark skin is what makes it read.** It takes the look's `bolt_element` colour; following the aurora's cycle sank it into the light behind it.
- **How many** is a DENSITY, as the motes' is: `orbs` per hundred cells of the board, never under one nor over `BallLightning.MAX_ORBS` (16). By the board, never the view.
- **How one goes.** `orb_end`: a POP (it swells, then throws short threads and one thin ring) or a FADE. One blown off the board's edge always fades. **Rejected: a leap**, one bolt up into the sky, for the ruling that a bolt on a cell reads as an attack.
- **#217.** A pop never touches the white-out and pops come at least a second apart over the whole board. Under the photosensitivity setting every orb fades and its threads hold still.
- **Any STORM look may carry them** (rain and aurora falls); only the Aetheric Storm asks for some. Nine rows on Project → Weather, beside the bolts'.
- **Its course is its own number's**: every pick comes from a generator seeded by the orb's number, never the global one.
- **In a fight the orbs stay with the resting board**, under the lifted stage and out of the frame, looked at on Level_1 and The Lodes. In a gale most are swept off the edge and fade there, so about four of six are loose at once; on a calm board they only wander, and about five are.
- **Structure.** `BallLightning` is a child `WeatherMirror` builds and drives, easing over `grade_fade` as the aurora does. Bodies are one MultiMesh (`ball_lightning.gdshader`) in the effect band, so a unit always draws over one; a tree or a rock does not. A pop's threads are the bolts' ribbons, all in one surface (`BoardOverlays.add_beam_strips`).
- **Measured** for six orbs on the dev's PC: about 0.25 ms of script a frame, 0.7 ms while one pops; 0.02 ms of GPU zoomed out, and at the opening camera under the noise.

### Weather: sand and ash ([#1302](https://github.com/Phaazoid/Godoiosis/issues/1302), BUILT 2026-10-10)

The sixth slice of #277: the table's **Sandstorm / Ashfall** row, as two weathers of three strengths each -- **Dust, Sandstorm, Dust Wall** and **Light Ashfall, Ashfall, Ash Storm** (`Weather.Kind`, appended). **LOOKS ONLY**: no `WeatherRules` files, the parity ledger declares all six `inert()`, and the row's rules (less sight, slow going, abrasion on the unsheltered) wait under #277. Two new falls, `SAND` and `ASH`. The look was picked from in-engine prototype stills and two captioned clips, and these are the dev's picks.

**A fall draws PARTS, and one table says which.** A sandstorm draws snow parts and fog parts at once, so "which fall is this" stopped being the mirror's question. `WeatherLook` declares each part as the list of falls that draw it -- `FLAKES`, `FALLING`, `COVER`, `CAPS`, `DRIFT`, `HAZE`, `GRIT`, `MOTES`, `STORM` -- and both readers take it from there: `WeatherMirror._draws(part)` gates every path, and the Weather page's rows name a part list as their `"fall"`. A row therefore shows exactly where its part is drawn, which is the law `test_weather_tool`'s per-fall page case holds. The ground-cover rows read "Ground cover", "Cover colour" and "Cover gloss" now, since sand and ash pages show them; their fields keep their `snow_*` names (renaming them would migrate the snow files), and the fog rows keep theirs, their tips saying they drive a sandstorm's dust.

- **Sand** is the snow's flakes drawn as fine **specks** (no plus-shaped flakes, `flake_wind` 2 so they fly at twice the wind), a **sand cover** (`SnowGround` in sand, lumpy relief), the blizzard's **ground drift** in sand, and **dust**: the fog's pass and cards, standing everywhere (`layer_amount` 1, no pooling) with banks for the rolling clouds, fast (`fog_speed` 1.5) and ochre. Plus a warm, dulled grade and a brown veil.
- **Grit is the one new part** (`sand_grit.gdshader`, drawn by `rain_drop.gdshader` as a streak along its velocity): the blizzard's drift lifted into the air, each grain at its own height up to `grit_height` (most fly low), riding the surface with a little bob, dying over the void or where the ground rises into it, so a wall stops blown sand. **It is born over the BOARD rect, never the view box** -- sand only flies over the board, and #1301's rule. It flies at `grit_share` times the board's wind, so **a calm board has no grit** and its specks swirl in place (the ruling that sand follows the board's wind).
- **The ladder went LIGHTER** (dev, off the prototype): the Dust Wall is about the prototype's Sandstorm, so the board always stays readable -- the fog ladder's ruling again.
- **The river (`water_haze`).** The prototype's dust turned the river pale. The probe found why the obvious dial did nothing: a dust card reads the fog field through a curve already full at a little fog, so thinning the field left every card over the water fully present, and cards born on land drift straight across it. So the share of the fog that stands over water is `FogGround`'s own channel (**B**: `water_haze` on a cell drawn in its basin, `BoardSpace.is_basin`; 1 everywhere else), multiplied into the fog's density AND into a card's presence (`fog_field.gdshaderinc`'s `fog_share`). Sand uses 0.3; fog keeps 1 and is unchanged. The probe measures the dust over the water against the water's own motion: 0.042 of luminance above it at 1, 0.017 at 0.3.
- **Ash** is the flakes as **falling ash** (slow, grey, a fifth of them clumps, the dev's "reads correctly"), a **soot cover**, caps on the props (Ashfall up) and on the units (Ash Storm only, light grey so they read on soot), the tufts buried as snow buries them, and **embers**. **The ground was re-picked** from four rendered alternatives because the clip's pale, raised patches "read a little like snow": **dark soot** (`snow_color` charcoal, no relief, no lumps, no flecks).
- **Embers are the aurora's motes, hoisted.** `RisingMotes` (`presentation/`) is the motes' particle system, birth box and style -- born over the board, drifting with half the wind, dots or streaks -- and there are three: `AuroraLights`' (its colour the cycle's fringe) and `WeatherMirror`'s for any `MOTES` fall that is not an aurora (`_embering()`), whose colour is the look's `mote_color`, and the clear sky's `DustMotes` since #551, with a lit draw of its own. `mote_size` scales the first two (embers are double-size dots). The `mote_*` rows show on aurora and ash pages; the two shaders keep their `aurora_` names, with their second tenant named in `RisingMotes`' header.
- **Smoky grade**: dimmed and greyed with a faint red cast (the grade's tint), a dark smoke veil in the storm.
- **Photosensitivity**: nothing here flashes or pulses, so nothing new reads #217's setting.
- **Measured** by `tools/weather_probe`: each strength changes more of the board than the one below, the End Turn button never moves, and zoomed out with the grade and veil held and the falling specks or ash off (they fill the view by design, the snow's way), the grit, dust, drift, soot and embers leave the void untouched. Sand costs about 0.85-1.0 ms of GPU at 1280x720 on the dev's card (the fog pass, mostly), ash 0.2-0.55 ms. **No headless case sees** the grit fly, the dust roll or the embers rise; the clips and the dev's play are the check.

### Conventions the art commission must carry (pending look-dev experiments)

Two Tier-1/2 ideas below change *what art gets ordered*, so they are experiments to run in the look-dev scene **before** any commission, then locked into #176's conventions list *(#176 closed 2026-10-08; the list is in its body, and no open issue carries either experiment)*:

1. **Emission channel** — windows, runes, crystals authored with an emission mask so bloom picks them selectively. Cheap to demand up front, impossible to retrofit across a finished sprite library.
2. **Normal-mapped pixel art** — generated from sprites (e.g. Laigter-class tools) so flat-lit art still takes directional light convincingly. This *amends* the flat-lit convention rather than breaking it (albedo stays flat; the normal map carries the depth). Decide by eye in the look-dev scene.

### A prop's FORM is authored art data, not a rendering choice (#255, 2026-08-15 — MEASURED, not predicted)

Stage 5b stood every object-shaped tile up as a billboard and the dev judged the result: *"most of it looks awful… things that are supposed to be blocky, like the chest and the crates, look so odd like this, they really want to be textures on a 3D model. The fences don't work at all. The lamps, surprisingly, are fine. I think **anything that's thin already works in this style**."*

That sentence is the convention, and it is the same split Octopath uses (billboarded foliage and lampposts; real geometry for crates, walls and buildings). **A prop therefore has four possible forms, and which one it is belongs to the ART, decided when it is drawn:**

| Form | What it is | Renders as | Art it needs |
|---|---|---|---|
| **Billboard** | thin, roughly symmetric about its vertical axis — lamps, trees, banners | camera-facing sprite, pivot at the base | one front-on sprite (what a tilesheet already gives) |
| **Oriented plane** | thin but DIRECTIONAL — fences, railings, low walls | thin slab, run authored per piece | one front-on sprite **plus a facing** |
| **Block** | volumetric — crates, chests, rocks, barrels | real geometry standing on the ground block | a **top** texture and a **side** texture, minimum |
| **Tuft** | ground WITH things growing on it — flowers, weeds | one small camera-facing sprite **per plant the art draws**, over a generated speckle in the tile's own colours | the ground tile itself, nothing more |

**The form is ONE authored column, `prop_shape` on the tileset** (`GridUtils.PropShape`, read by `BoardMirror` and by `gen_lookdev_assets.gd`). It began as #255's `stands_up` bool and was widened by #264 rather than joined by a second column: a tile's shape and whether it stands up are one question, and two answers to it can disagree. `FLAT` is the ground itself; `BILLBOARD` is the thin form; `CUBE` / `FACETED` / `ROUND` are the block form, with the member naming the solid so a crate and a boulder differ without a second seam; `PLANE` is #263's oriented plane; `TUFT` is #280's.

**All four forms are shipped: billboards (#255), blocks (#264), oriented planes (#263), tufts (#280).**

#### A TUFT splits "does it stand up" from "does its art leave the ground" (#280, 2026-08-15)

The dev's ask was *"I want grass to pop up a bit as well, have a tiny bit of 3D presence, similar to unit sprites… flowers and clover… on their respective tiles."*

**A cell's top face has THREE possible answers, and a tuft is what forced the third.** The meshlib generator bakes a FLAT tile's own art, and a standing prop's face as the bare kind base — the ground it stands on, so a tree is drawn once rather than also lying flat under itself. A tuft is a prop by that rule, but the kind base is the wrong ground for it: those bases are the Stage-0 generated set (grass is a muted olive) while the sheet's grass is a bright green, so a tuft cell would read as a *patch* among its neighbours. So a tuft's face is **generated from the tile itself** — its own field colour, sparsely speckled in its own other colours. Same technique as a prop's generated faces (#274), same rule that only measured colours are worn, and it needs no *"which tile is this one's base?"* relationship.

*(A first pass instead kept a tuft's whole art baked, on the theory that a tuft is still ground — the dev's feel-check killed it in one line: drawing the flowers flat AND standing them up "looks very silly", which is #255's double-render in miniature. The predicate that split had introduced was deleted with it.)*

#### A tuft is ONE SPRITE PER PLANT, because a top-down tile's y is DEPTH

The first build stood the whole tile up as one quad, and the dev's feel-check found two things wrong with it at once — one obvious and one structural.

The obvious one: **the green behind the flowers stood up with them**, so the board grew squares with pictures of flowers on them. The fix is to key the background out, and the reason it does not need the *which tile is this one's base?* relationship the form ruling above avoids is that **the background is the tile's own most common colour**, measured — which holds by construction for a tuft, since ground with something on it is mostly ground (76–96% across the authored tiles, and the same flat green `grass_basic` is 100% made of). `BoardMirror.background_colour` is that one answer and both stacks call it: the mirror keys the colour OUT to cut the plants, the generator FILLS the cell's face with it, so the plants cannot end up standing on a field they were not cut from. **A veto on a mechanism is not a veto on the outcome** — masking was rejected at design time for needing a base tile, and the same result came back out of the tile alone.

The structural one is the keeper. **A ground tile is drawn TOP-DOWN, so a flower's y inside it is depth into the cell, not height.** Standing the rectangle up silently converts every depth into an altitude: two flowers drawn at different depths come out one above the other, with the lower one hanging in the air. *This is the same reading error #263 made with the foreshortened `fence_ver` pieces, and it is worth stating as a general rule — **before standing any ground art up, ask what its vertical axis MEANS.***

So a tuft decomposes its tile: background keyed out, what remains split into connected clusters, and **each cluster stands up at its own place in the cell** — x from its centre column, z from its **bottom row**, because in a top-down drawing the lowest drawn pixel is where the plant meets the ground. Each is planted on its own base, so every plant touches the tile.

Two consequences worth knowing:

- **Only clusters above `BoardMirror.TUFT_MIN_CLUSTER_PIXELS` stand up**, and the threshold is measured rather than picked: the shipped sheet's clusters are 2-px specks or 23-px-plus objects with nothing in between. A speck loses nothing by staying flat, because the tile keeps its full bake — it is still drawn, just not duplicated. Standing every speck up as well is [#311](https://github.com/Phaazoid/Godoiosis/issues/311), and needs one mesh per cell plus a per-quad billboard to stay affordable, because a whole-mesh billboard would swing the plants around the cell centre as the camera orbits.
- **`grass_clover` is not a tuft**, and that is the art's own answer rather than a design call: its content is five 2-pixel dots. It is grass speckle, not clover.

#### How much grass a tuft plants is a KNOB, and what made the first tall grass wrong ([#904](https://github.com/Phaazoid/Godoiosis/issues/904), 2026-09-11)

**The measurement that settles every density question: a map sprite is 16 px drawn at `UnitMirror.texels_per_unit` = 32, so a soldier stands 0.50 world units -- half a cell.** [#891](https://github.com/Phaazoid/Godoiosis/issues/891)'s first tall grass stood 0.22, i.e. ankle-deep, and shipped because the tile was treated as an art footnote on a mechanics ticket rather than a LOOK decision owed a rendered mockup. Read blade height against 0.50, never against the cell.

**What read as wrong was REGULARITY, not blade count.** Every cell draws the same tile, so a comb of equal stalks tiles into visible stripes across a field-sized board; varying height, tone and column offset per blade is most of the difference between a thicket and a fence. Randomising WHERE the blades sit per CELL is the real cure for the repeat and is [#905](https://github.com/Phaazoid/Godoiosis/issues/905) -- deliberately deferred, and it wants a hash of the CELL rather than a per-build random, since `_tuft_tiles` caches the decomposition per TILE.

**Touching blades are a TOOL rather than a failure.** Two that collide weld into one wider cluster, which stands up as a single broader sprite -- a clump rather than two stalks, which is both cheaper and less mechanical. The shipped tall grass draws 20 blades and decomposes to 9 clusters, 4 of them welded, so a cell costs 9 sprites and not 20; engineering blades apart to guarantee a count is the mistake #891 made.

**`BoardMirror.tuft_density` is `tuft_scale`'s twin for COUNT.** Each blade carries the density it needs, RANKED by a stable hash of its own rect -- build order walks the art top-down, so thinning by it would strip whole bands off the back of the cell rather than thinning evenly -- and the ranks spread over `[0, 1)` against a strict compare, so n blades at density d show `ceil(d * n)` and dragging off zero shows a blade immediately. **It HIDES rather than skips building**, which is what makes it live at all: the sweep has no grid to rebuild a tuft from (`_override_on`'s reason), and a value read only at build time would need a repaint to show. **So it is a LOOK dial and not a node-count one** -- a density that settles below 1.0 wants the tile redrawn with fewer blades and the knob put back, and if the COUNT itself ever bites the answer is #311, not this.

#### A tuft is planted PER PLANT, because a corner cell has no one surface ([#342](https://github.com/Phaazoid/Godoiosis/issues/342), 2026-08-25)

Every other prop is one object standing at `BoardSpace.surface_point` — the cell's surface at its centre, which is all a one-body prop can be asked about. **A tuft is the exception, and it is exactly the exception #427's corner tool made visible:** its plants are spread across the square, and a square with four independent corner heights is not level under them. Planted against the centre, the plants toward the high side are buried in their own ground and the ones toward the low side hang over it.

Each cluster therefore reads **`BoardSpace.surface_height_at` at its own point** — the same answer a sliding sprite reads, so the plant and the tumble agree about where the ground is. It stays **upright** rather than tilting with the face: these are `BILLBOARD_FIXED_Y` sprites and a plant grows up whatever the hill does, which is why `surface_transform` — the seam #342 was filed predicting — is the wrong one. Exactly zero lift on a level cell, so nothing on a flat board moves.

**That lift is a LOCAL delta, so both of its terms belong to the BOARD frame ([#992](https://github.com/Phaazoid/Godoiosis/issues/992), 2026-09-16).** It is `surface_height_at` at the plant's point minus the surface at the cell's CENTRE, and the centre was read off the point the root was placed at — which `BoardMirror.surface_point` had made staging-aware in #521. On a torn-out cell that subtraction evaluates to minus the lift exactly: the root rode 40 up into the diorama and every plant was pushed 40 back down, so the ground left and the grass stayed standing on the board for the whole stage (the dev, on a screenshot: *"tall grass does not join the battle zoom"*). The centre now comes from `BoardSpace.surface_point`, which knows nothing about the tear-out, so the delta is what #342 always described. **The comment on that line never stopped being true — its premise was falsified underneath it**, which is the shape to watch for whenever a seam gains an offset: every ABSOLUTE read that is subtracted from it goes wrong in silence. The Burrow cover bumps are the same decomposition through the same builder and were never wrong, because they leave their own y at zero and let the root carry everything.

**...and the other half of the dev's report was a DIFFERENT bug with the same symptom ([#893](https://github.com/Phaazoid/Godoiosis/issues/893), 2026-09-18), which is worth knowing because #992 read as having closed it.** #992 is settled-stage arithmetic: nothing is moving, a rebuild has already run, and the plant's lift cancelled its own root's. #893 is the FLIGHT: the placement is right at every version bump and nobody re-asks between them, so the whole standing set — props, flames, cover, hole lips — hangs at the height of the last landing while the ground climbs past it. Same screenshot, opposite causes, and fixing either alone leaves the dev reporting the same sentence. `BoardMirror.reseat_cell` is #893's answer and #992 is what makes it one line: **because every part is a local delta under a root carrying the whole of `surface_point`, moving the root moves the plants correctly, so the two fixes compose rather than fight.** Had #992 been fixed by re-adding the offset at the plant instead of asking the delta in one frame, this one would have had to touch every prop shape.

**A lip is the one arm of that re-seat a prop case cannot reach**, and a mutant proved it: deleting it alone reddened nothing across 122 presentation cases. It is keyed on the HOLE's own cell rather than on the ground around it (so it needs the hole itself staged, which a cell attack aimed into a chasm does) and it is the one per-cell node in that file not placed by `surface_point` — built in world vertices spanning shared edges, taking the bare offset. **The general shape: an arm whose INPUT differs from its siblings' is the arm to check a sweep actually covers.**

Its twin is a rule about every prop, not about tufts: **a prop follows its ground.** `_reconcile_prop` early-outs on identity, and that identity was the TILE alone until #342 — so moving the ground under a rock, a tree or a flowerbed left it where it was sown. #471's law one store along; the identity carries the cell's corners now, and a corner change REBUILDS rather than re-places, because a tuft has no single position to move.

`BoardMirror.tuft_scale` is the Objects-tab knob (#272; it was a Look knob until then) — a real one, because a tuft is a runtime `Sprite3D` unlike the baked block props. It scales through **`pixel_size`, never node scale** (a Y-billboard rebuilds its basis from the camera, and `pixel_size` scales the base offset with it, so a plant shrinks *toward* the tile), it never moves a plant's place in the cell — where a flower grows is not a matter of taste — and its setter re-sizes tufts already standing, since props reconcile only when their tile or their ground changes.

**Tufts are the one prop form that casts no shadow**, and that is a count rather than a look call: `Prolog` paints over a thousand tuft cells against a dozen lamps and trees.

#### The facing is a SET OF EDGES, and it is a second column (#263, 2026-08-15)

`prop_shape` says what form a tile takes; it cannot say which way that form points, so the facing is its own authored column, `wall_edges` — a declared second representation per Law #4, because the two answer different questions. Folding direction into the shape would mean `PLANE_EW` / `PLANE_NS` / `PLANE_CORNER_ES`… for one concept.

**A third column joined them for the RULES, not the looks** (#660): `prop_rule_height`, how tall a
prop stands for the sight trace. Same Law #4 reasoning one step further — how a prop is *drawn*
(`prop_height_scale`, a 3/4-perspective correction) and how tall it *is* are different questions, and
#642 had already ruled the look knob may never source legality. Owned by `verticality.md` → *Line of
sight*, because what it feeds is a rule; it appears here only so the tile's columns read as a set.

**It is a mask of cardinal edges, not a yaw**, because the pieces an artist draws include corners and a corner reaches *two* directions. Each authored edge becomes a half-length slab from the cell centre out to that edge, so **a straight run is two collinear halves — one wall — and a corner is two perpendicular halves — an L. One rule, no corner special case**, and it falls out that each half wears the matching half of its tile's art, so a straight run reassembles the whole sprite un-squashed.

**The facing is per-TILE, and the payoff is that nothing at runtime holds a yaw**: the meshlib item is already keyed per tile, so the generator bakes each piece's orientation into its own mesh and `BoardMirror` plants a fence with the same `_make_prop_block` it plants a crate with. If a sheet ever needs one generic fence tile placed in both axes, the override belongs in the reader (`GridUtils.wall_edges_of`), not in a second column — at the cost of that zero-runtime property.

Two things were **measured** on the way, and both reversed an assumption the issue was filed on:

- **Godot's own alternative-tile transform flags cannot serve.** They were the recommended candidate — an existing-but-unused mechanism rather than an invented convention — but no authored board uses one (0 non-zero alternatives in 5,712 cells across all three), the in-game Tile Brush cannot write one, and a transform bit rotates the **2D** sprite too, so it cannot carry a 3D-only facing without drawing a front-on palisade lying on its side.
- **Not every piece's art can be a wall face.** In this sheet the east-west pieces are drawn face-on (15×13, top-aligned) and are worn directly, keeping the #250 rule that the 3D shows the game's tiles. The north-south pieces are drawn edge-on — 7×16, successive posts stacked *down-screen* — which is a top-down foreshortening, not a picture of a wall; on a plane facing east it renders as a tower of logs. Those faces are **generated in the tile's own measured palette**, the same reconciliation #274 already made for solid props.

A plane is also the one prop form NOT sized by its art's opaque bounds: it is thin by definition in the axis it does not run along, so its thickness and height are generator constants. Being baked, they get no live knob at all — the same call `PRISM_PROFILE` records.

##### WHICH slabs wear the tile's own art is a fact about the MATERIAL, not the axis (#554, 2026-08-26)

The bullet above reads as a rule about walls and is a rule about **palisades**: face-on across, foreshortened along. The stone wall the sheet also ships is drawn as a **plan of its footprint in both axes**, so its sprite is a picture of no wall at all — `stone_wall_hor_top` is opaque in 5 of its 16 rows, and worn on a slab it renders as a grey ribbon floating over an invisible one.

So the axis test became **`GridUtils.plane_own_art_edges`**, a mask of the edges whose slab wears the sprite: `EW_EDGES` for a palisade, `0` for masonry, and every other slab takes the generated face. It is keyed on **`Terrain.Kind`**, which is already what this generator asks for *what a tile is made of* — a `ROCK` block wears stone down its sides — so the material question gets one answer rather than a column of its own. The generated face forks the same way: `_prop_side`'s `PLANE` arm draws a running-bond masonry course for `ROCK` and the palisade for everything else, and it is the only shape that forks on kind, because a wall is the only form this sheet draws in more than one material.

**A corner is one patch now, not two.** With no face-on axis, both of a stone corner's slabs share the single generated face — so `_patch_widths_for` had to ask the same question the walk asks, which is why it takes the `TileData` rather than a shape and a mask.

Pinned from both ends, because either alone is blind: `tests/presentation/test_board_mirror.gd` asserts the rule per material (nothing in a running game reads it, so a wrong answer reddens nothing), and **`tests/law/test_a_wall_face_covers_its_slab.gd`** asserts the baked artifact — every slab's art must be opaque over **more than half** its rows, measured off the committed meshlib and the atlas that mesh itself names. Half is a definition of *mostly*, deliberately **not** `PLANE_HEIGHT`, which is a feel value the palisade art happens to match to the row (13/16).

### Block props are GENERATED, not commissioned (#264 + #274, 2026-08-15)

The block form looked blocked on art, and it was — but on *one face*. **The blocker was never the shape: it was that a single 3/4 sprite cannot supply a top face**, and at the board's ~40° pitch you see plenty of top. Everything else was already free: the GridMap stacks, and `gen_lookdev_assets.gd` had built cubes with independent top and side UV rects since Stage 0.

So the generator supplies the missing half. **Every face is generated in that sprite's own measured palette** — planks on a crate, staves on a pot, per-facet stone on a boulder — packed into extra rows of the same composited atlas the ground already uses, so the board is still one texture.

> **The atlas is a PNG on disk as of [#540](https://github.com/Phaazoid/Godoiosis/issues/540) (2026-08-26), reversing "no PNG is written".** That clause was a *rendering* rule dressed as a storage one: what the #250 trap actually forbids is an atlas imported with mipmaps, not an atlas on disk, and the fire sheet three sections up had already shown the answer — author the `.import`. Embedding it turned out to have its own cost. An `Image` sub-resource behind an `ImageTexture` **cannot keep a stable id**: `set_image()` uploads to the RenderingServer and keeps no reference, so `get_image()` rebuilds an anonymous Image and every save mints a fresh one — `lookdev_meshlib.tres` went dirty on any editor save that rewrote it, three times in its own history, for an edit nobody made. **Only an `ext_resource` survives a save**, and the only Texture2D that is one is a file. `Art/LookDev/ground_atlas_0.png` (one per tileset source) imports lossless, no mipmaps, `detect_3d/compress_to=0` and `process/fix_alpha_border=0` — the last because it rewrites the RGB of transparent pixels, invisible under NEAREST filtering with an alpha scissor but enough to make the imported atlas differ from the composed one, which is what `_write_atlas` compares to catch a stale import. Pinned by `tests/law/test_no_embedded_image_resources.gd`. It also costs 458 KB less in the pack and 650 KB less in the repo, the atlas compressing ~22:1 as PNG against the raw RGBA8 an embedded Image ships.

**The sides started as the sprite and that lasted one playtest (#274).** A sprite cannot *wrap*, so #264 put the whole sprite on every facet — and the dev's verdict was precise: *"the rocks and the pots need it most, their sprites do not map to their models."* A crate is a box, so a box-shaped drawing lands on its four sides tolerably; a ten-sided barrel rendered as **ten overlapping copies of itself**. Generating the strip fixes it structurally rather than cosmetically:

- **Each facet owns a distinct, equal, contiguous slice of the side strip**, inset by its own half texel. One UV rule for both prisms — whether the slices read as a continuous wrap (a pot) or as separate stone faces (a boulder) is decided by the *texture*, not by the mesh code.
- A prism's strip is therefore one atlas patch **per facet**: slicing a single 16px patch into ten facets would leave 1.6 texels each.
- **No baked shading.** The material is shaded, the sun is real, and a prism's facet normals already differ, so lighting does that work and the albedo stays flat — the convention every look-dev texture holds to.

**This is the one place the 3D deliberately does NOT show the game's tile art**, which is worth declaring because #250's whole finding was the opposite. The reconciliation is that the *colours are still measured from that art* — a prop's palette is its own sprite's dominant shades, read back rather than invented — and that a volumetric object genuinely cannot wear one 3/4 drawing, which #264 measured rather than assumed. A billboard is the one form a sprite maps onto correctly, and billboards still wear theirs.

**Material is not yet a question the data can answer.** Crate and chest are both `CUBE` and share one plank recipe; they are both wooden boxes, so that is honest until something complains. Note that `terrain_type` **cannot** be pressed into service for it — barrel, chest, rock and lantern all carry `Terrain.Kind.ROCK` and crate carries no kind at all, the same counterexample set that stopped `stands_up` being inferred from kind in #255.

**The `ROUND` prop was authored `pot` until 2026-08-15**, and several dev quotes above still say so. The profile made it read as a barrel and he kept the reading rather than re-tuning toward a pot: *"those pots resemble barrels now. And I'm going to make the call — that's actually better. Pots were just a random texture in the sheet I was using. Barrels make more sense in the context."* Worth recording because it is the tile that changed to match the geometry, not the other way round — **the generated form settled what the content was**, which is a thing procedural greybox can do and a commission cannot.

Two rules worth keeping:

- **The mesh is sized by the art's OPAQUE BOUNDS, not by the cell.** A rock is 32% transparent, so a cell-wide cube around it is mostly air. Measuring makes a small sprite a small object with no tuned offset anywhere. **A billboard is PLANTED by the same measurement** — a tile region may carry transparent padding (the lantern's art stops 5 rows above its region's bottom edge), and planting by the region left the visible lamp floating a third of a cell for as long as billboards have existed. One rule, `BoardMirror.opaque_bounds`, read by both stacks.
- **A prism's silhouette is a PROFILE**, a list of (height fraction, radius fraction) rings, not a single taper. Two rings make a truncated cone standing on its widest part, which is the opposite of a vessel — a pot is narrow at the foot, widest at the belly and drawn back in at the rim (dev, 2026-08-15: *"the geometry needs to come back to a central point on the bottom to make them look round"*). The numbers are a feel value with no runtime knob, because the mesh is baked: rounder is a line in the table plus a regenerate.
- **The footprint is square.** A 3/4 drawing says nothing about depth, so inventing a second number would be a guess dressed as a measurement.
- **But the art gives a HEIGHT only where the art is drawn UPRIGHT** (#323, 2026-08-16), and that is the second declared exception to art-sizing beside the plane's. A crate and a barrel are drawn upright, so their vertical extent is a height. The `FACETED` rock is a top-down cluster of boulders, so its 16 rows are mostly **depth into the cell** — read as height they build a solid 1.0 cells tall on a 0.875 footprint, i.e. taller than it is wide, which is *why* the dev's word for it was "column" (*"too much like columns, not blocky/crunchy enough"*). A shape whose art cannot answer *how tall* declares it instead: `FACETED_HEIGHT_OF_WIDTH` is a proportion of the measured footprint. **This is the third time the same misreading has cost a build** — #263's foreshortened `fence_ver`, #280's flowerbed, now this — and the first time it landed on a solid's height rather than on standing art up. The general rule is already stated above under the tuft; what this adds is that it applies to a mesh's *proportions*, not only to decomposition.

**What a boulder needs beyond a profile (#323).** Two rings could not be fixed by jitter alone, because the irregularity was in the wrong axis: the wobble was drawn once per facet and reused down the whole solid on purpose, so the footprint was an irregular polygon *extruded straight up* — every facet edge dead vertical. `PRISM_JITTER` is now three fractions per shape — **facet** (the original per-facet radius wobble), **ring** (a further wobble drawn per facet *per ring*, which is what tilts the edges off vertical), and **angle** (facets no longer evenly spaced around the axis). A barrel takes none of it; turned things are regular by definition. Fewer facets is the other half of "blocky": the rock went 7 → 6, which incidentally fixed a wrap seam, since `_prop_side` walks tones as `1 + (facet * 2) % 3` and at 7 facets that put the same tone on both sides of the seam.

**This is the project's normal pipeline, not a compromise** — every look-dev ground texture is RNG-generated too, and that is the art that passed Stage 0's gate. The honest ceiling is coherent greybox: a generated rock reads as a faceted lump, not as a rock someone drew. **When an artist arrives the textures swap and the meshes stay**, so the commission line below still holds — it is now a quality upgrade rather than a prerequisite.

**Consequence for the commission**: the sprite sheet must say, per prop, which form it is — and blocky props are best ordered as a top + side pair rather than as a single 3/4 view. That is cheap to specify up front and expensive to retrofit, which is exactly the bar the two conventions above are held to.

### A unit sprite can play FRAMES ([#629](https://github.com/Phaazoid/Godoiosis/issues/629), 2026-08-28)

Until this, a unit's visual was **one still `Texture2D` swapped between three authored stills** — map, move, downed. There was no frame animation anywhere in the project: no `AnimatedSprite2D`, no `SpriteFrames`, no `AnimationPlayer`, no `AnimationTree`. Three tickets named that missing layer and none owned it — [#603](https://github.com/Phaazoid/Godoiosis/issues/603) (the sprite half of the battle zoom), [#358](https://github.com/Phaazoid/Godoiosis/issues/358) (the status-effect stack), and [#414](https://github.com/Phaazoid/Godoiosis/issues/414)'s deferral, which sits in shipped code as the *block moment* comment in `Classes/actions/AttackAction.gd`.

**What a frame is: a rect into one sheet, never a cut-out file.** `Sprite3D` honours an `AtlasTexture`'s region (only `StandardMaterial3D` quads do not — the note on `BoardOverlays._apply_atlas_uv`), so 55 frames cost one texture and 55 rects. A wrong frame is then a **number to fix rather than a file to re-cut**, and the sheet stays the authority.

**`SpriteAnimator` is the clock and the frame choice, and knows nothing about the node it drives.** The caller asks `texture_now()` and assigns. That is what lets `frame_at` be static and pure, so the frame maths is exercised with no scene, no viewport and no waiting on real frames — a case states an elapsed time and an expected frame instead of sleeping through 277 GBA frames of Attack.

**Time arrives as a PARAMETER, and that is load-bearing.** The caller passes its own `_process` delta, which Godot has already scaled by `Engine.time_scale` — so **#520's hitstop freezes a swing along with the world, for free and by construction.** An animator holding its own `Timer` or `Tween` would have had to learn about the freeze separately, and would have drifted from it.

**`UnitSprite3D.texture` is ONE door now.** Five places used to spell the same decision out of the sprite triple plus `_downed`/`_walking` (`for_unit_data`, `walk_path`, `set_downed`, `set_walking_visual`, `_step_to_next_cell`), which is what made an animation a *sixth* writer with nothing arbitrating between them. `_apply_state_texture()` holds the decision and an animation **borrows** the property against it — `CameraRig3D.stash_view()`'s shape, and its lesson: the **gate**, not the assignment, is what makes a borrow safe. Going down interrupts a swing, or a unit killed mid-gesture finishes the gesture before falling.

**The door only holds while every writer USES it — and a POOLED GHOST has no state behind the door ([#747](https://github.com/Phaazoid/Godoiosis/issues/747), 2026-09-05).** `UnitMirror.set_ghosts` drove `texture` around `_apply_state_texture()`, and a ghost is built with `.new()` rather than `for_unit_data`, so its sprite triple is empty and the door's own answer is **null**. Two things then had to line up, and both did: **`set_process(false)` in `_init` does not survive entering the tree**, so a node fresh out of the pool ticks `_process` exactly once, and that tick took the *"the animation ran off the end"* branch with nothing ever having played — handing `texture` back to a state that did not exist. The ghost went blank on the frame it was built, in the diorama only, while the flat view drew its 2D twin correctly; and `OverlayMirror._ghost_sync`'s whole-array cache meant no later frame pushed again, so it stayed blank until the move was cancelled and requeued. **Two rules came out of it**: `_process` hands the property back only if it BORROWED it (the gate again, on the release side this time), and the pool writes through `show_still()` — so every *other* `_apply_state_texture` caller is harmless on a ghost too, rather than one of them being the next thing to wipe it. **The observable is not `visible`**: it stayed true throughout, which is why `ghost_count()` and all three existing ghost cases pass with the bug present; the case that pins it reads the sprite's texture and its render base.

**Reading a card-format sheet is `CardSheet`'s, separate from the tool that writes the artifacts** — `AttackLint`'s split, for `AttackLint`'s reason. Three rules there are measured rather than chosen, and each is written up at the source: cards are found by **card colour** (a not-the-page scan welds neighbours wherever a sprite overhangs its gutter), a row that **starts** an animation has its name printed to the left of it (which is what reads an animation wrapping three rows correctly, where a gap-size heuristic cannot), and a duration that cannot be glyph-matched **exactly** is a hard failure — a wrong duration is invisible in the output and surfaces only as bad feel.

**Not every sheet can be read this way, and no tool fixes that.** Of the four GBA rips in `Art/Units/ZoomAnimations/`, only the Sage is card-format. The other three carry neither **timing** (not on the sheet) nor **registration** — a card is a fixed *viewport*, so where the sprite sits inside it **is** the per-frame offset, and a sheet without cards yields only tight bounding boxes, which play back as a jitter rather than a step. Dev ruling, 2026-08-28: *"All of these are very old uploads, there doesn't exist others as clean as the sage's."*

**All four of those sheets are GONE, and `CardSheet` with them ([#139](https://github.com/Phaazoid/Godoiosis/issues/139), 2026-09-14).** They were the last Fire Emblem rips in the project — [#937](https://github.com/Phaazoid/Godoiosis/issues/937) took the map sprites and this took the battle-scene art, with no replacement, so the zoom has no art at all until [#603](https://github.com/Phaazoid/Godoiosis/issues/603) resumes. Everything above stays as the record of what the format was and why only one sheet yielded to it; **what it is no longer is a description of anything in the tree.** The reader and its generator went because they could only ever read that one dead format — a duration OCR'd off printed digits is not a rule that survives its sheet — and because the dev's own next step supersedes them: he paused this direction wanting *a dev tool to author timings*, which is [#635](https://github.com/Phaazoid/Godoiosis/issues/635) re-scoped. **`SpriteAnimator` and `UnitSprite3D.play_animation` deliberately stayed**: they drive any `SpriteFrames`, so they are unfed rather than dead, and they are the seam #603 comes back to.

**Where a frame HANGS FROM is a second fact about the art, and the sheet is the only thing that can answer it** ([#634](https://github.com/Phaazoid/Godoiosis/issues/634), 2026-08-28). `UnitSprite3D`'s pivot is tuned for the map art — 16 is half of 32, and on a 32x32 map sprite whose ink runs to the texture's bottom edge that lands the origin on the feet. A 66x42 card inherits neither half of that: half of 42 is 21, and the character's column inside the card is **not** the card's centre, because the space is lunge room. On the shipped Sage the idle pose stands at column 18.5 of 66 — most of half a tile out. **The still pivot is `MapSpriteInk.SHEET / 2` since [#937](https://github.com/Phaazoid/Godoiosis/issues/937)** (2026-09-13) rather than a typed 16 -- the sheet is 64 now and the same reasoning holds unchanged, which is exactly why it should never have been a literal.

So the **stand point is measured once, off the idle pose, and stored with the set**: frame 0 of every animation is the stance a gesture returns to, which is verified rather than assumed — all five of the Sage's animations open on a byte-identical frame, and the generator **refuses** rather than picking one if a sheet's idle poses ever disagree. `CardSheet.ground_point` is the rule (split from the writer, same reason as above) *(gone with #139, above: `UnitSprite3D._ground_point_of` now reads a `ground_point` stored on the set, and a set without one hangs from the still pivot and warns; authoring one is [#635](https://github.com/Phaazoid/Godoiosis/issues/635)'s)*; the generator measures on the **painted** atlas, because on the source a card is a flat opaque rectangle whose ink bounds are the whole card.

**Only the reference point moves — never the per-frame ink.** That is the viewport rule restated: the sprite's place inside its card is the animation's footwork, and correcting it per frame would delete exactly what the card format exists to carry. Measured on the Sage: the ink's bottom sits at row 41 on all 58 frames while its centre sweeps columns 16 to 46 across one attack.

Two things there were measured against the engine rather than reasoned about, and both would have been wrong by a plausible guess. The origin sits at column `w/2 - offset.x` and row `h/2 + offset.y` — the two axes do **not** share a sign. And **`flip_h` leaves the quad exactly where it is and mirrors only the UVs**, so the horizontal correction has to invert with it: a fixed correction is right facing one way and nearly a full cell out facing the other, which is *worse* than the symmetric error it replaces. (`get_aabb()` reports nothing at all until the sprite is in the tree, which is its own trap — a probe that answers zero for both branches of a fork has answered neither.)

**The pivot is restored inside `_apply_state_texture()`, the one door**, so all three ways a gesture ends — stopped, run off its last frame, interrupted by going down — inherit it, and so will a fourth. A restore beside each caller passes the stopped case and leaves a unit that simply *finished* swinging hanging from a card pivot for ever.

**Still open, and deliberately:** *which* gesture plays *when*, and off what — #603 entire, five forks unpicked. This layer answers only how a frame reaches the screen. Whether a framed blow should anchor to the unit's tile **at all** is that ticket's too: standing where the unit stands is right for the board and may be wrong for a shot a director is composing, in which case #634 becomes the default it overrides rather than the thing it fights.

---

## Tier 1 — finishing the HD-2D canon

Proven Squeenix-style ingredients Stage 0 didn't include. All stage-5 material.

- Particles: dust motes in light shafts, embers above a long-lived fire, drifting leaves/pollen, low ground-fog cards. **The ground-fog cards are BUILT by the fog weather ([#1285](https://github.com/Phaazoid/Godoiosis/issues/1285), 2026-10-09)**, their one home by #1269's ruling; see *Weather: fog*. **Filed 2026-08-26 as [#551](https://github.com/Phaazoid/Godoiosis/issues/551), scoped to the AMBIENT half only** — motes, pollen/leaves, ground-fog cards — because every other clause already has an owner: embers + smoke + haze over A long-lived fire is [#455](https://github.com/Phaazoid/Godoiosis/issues/455)'s (which calls it *"the single most-earned item here"*), rain and snow are [#277](https://github.com/Phaazoid/Godoiosis/issues/277)'s, which punts its own particles forward in as many words, tile debris is [#523](https://github.com/Phaazoid/Godoiosis/issues/523)'s, and the unit channel is [#358](https://github.com/Phaazoid/Godoiosis/issues/358)'s. The measured state that made it P1 rather than someday: **there was not one particle node in the repo** — no `GPUParticles3D`, `CPUParticles3D` or `ParticleProcessMaterial` outside `addons/` — so four open tickets each wanted a particle and not one of them had anywhere to put it. Whichever built first would invent that answer on its way to something else, which is Law #4 failing in its usual way: late, and once there are two. **That is no longer the state, and #551 is not what changed it: [#656](https://github.com/Phaazoid/Godoiosis/issues/656) built the first particle on 2026-09-04** — the dev's own list of wanted effects was the EVENT half (slam dust, fire-damage feedback, sprite states), none of which #551's ambient scope covers, and the entry slam is both the cheapest of them and the one whose every wire was already published by #521. So the seam exists and is written down under *A PARTICLE is one emitter told where to spawn* above; **#551 keeps its ambient deliverable and inherits the conventions instead of declaring them**, and the neighbours read that section rather than re-deriving from this bullet. *(Since 2026-10-10 the wind blows leaf and dust specks ([#1286](https://github.com/Phaazoid/Godoiosis/issues/1286)) and an ashfall carries rising embers ([#1302](https://github.com/Phaazoid/Godoiosis/issues/1302)), both as weather. **The motes are BUILT since 2026-12-26**, see *Dust motes in a clear board's air*; #551's drifting pollen and leaves, and #455's embers over a long fire, are still unbuilt.)*
- God rays through interior windows (volumetric fog + tight shafts).
- Animated pixel water with real reflections and foam edges (Octopath 2's showpiece). **[#552](https://github.com/Phaazoid/Godoiosis/issues/552) slice 1 SHIPPED 2026-08-26 — a moving, lit, legible surface; foam/shoreline and reflection are separate and #552 stays open.** Three things it settled. **(1) The fork it existed to answer: a cell's own SURFACE is its meshlib item, a MARKER is a per-cell node** ([#324](https://github.com/Phaazoid/Godoiosis/issues/324)'s fire) — so `Scenes/LookDev/water.gdshader` replaces the water items' top material, the GridMap batches every water cell into one draw, and the waves run off **world XZ** so a lake reads as one body of water rather than as N tiles rippling privately. This is the codebase's second `.gdshader` and the convention the next one copies: lit `shader_type spatial` (never `unshaded`, which is what makes the mood presets grade it with no table row), OPAQUE, and it **perturbs `NORMAL` without ever displacing a vertex** — `BoardSpace.lie_on`, `surface_point`, the hover bracket and every markup quad assume a flat top face at a known Y. (The one displacement since is [#654](https://github.com/Phaazoid/Godoiosis/issues/654)'s basin, which lowers the whole top by one published constant and so keeps both halves of that assumption; see below.) **(2) [#543](https://github.com/Phaazoid/Godoiosis/issues/543)'s legibility raise is answered from the RULES' own flag** — the generator bakes `deep` from the tile's `walkable`, and the base colours were the two tiles' authored `modulate`, which reached the flat view too (see [terrain.md](terrain.md) → *Water — shallow vs deep*) — **that half is superseded by [#578](https://github.com/Phaazoid/Godoiosis/issues/578) below: 3D water's colour is a knob pair now and the modulate serves the flat view alone**. Measured before the fix and worth keeping: the sheet painted **both** tiles the identical `(77, 155, 230)`. **(3) Water stopped wearing its own surface down its sides** — the one kind that did — and now pairs a top with a generated `water_side.png`, as `grass_top`/`dirt_side` and `stone_top`/`stone_side` always have. Two things it deliberately did not do. A **FROZEN** cell showed moving water under a flat ice icon until #584 (`OverlayMirror` mirrors FROZEN as a marker, per [#455](https://github.com/Phaazoid/Godoiosis/issues/455)'s *"genuinely flat"*); the meshlib route carries no per-cell state, so the fix is the same board-sized water mask the foam pass needs — one channel saying *frozen*, and the surface holds still and goes pale. And the shader draws its own faint **cell seam**, because a lake driven off world position erases the grid, and on water the hover bracket is otherwise the only thing saying where a tile ends — `BoardSpace.SIDE_RIM` is built to make that seam invisible and SSAO cannot see a coplanar boundary. Thirteen `GameKnobs` rows tune all of it, as global shader uniforms rather than material parameters, because writing to the meshlib's material would mutate a generated artifact at runtime.
- **Slice 1b (2026-08-27) fixed two knobs that moved nothing, and they turned out to be one problem with the ice read.** `Body shade` ran only on side-facing geometry in surface 0 — the four RIM quads, and `BoardSpace.SIDE_RIM` is `0.004`, a rim [#559](https://github.com/Phaazoid/Godoiosis/issues/559) built to be invisible — while the walls in surface 1 wore a plain material the shader never saw; the shader wears BOTH surfaces now and forks on the world normal, taking a second sampler (`body_tex`) because the two surfaces carry different UVs and one sampler would smear the whole tilesheet down every wall. `Shallow bed` was per-ART-PIXEL noise at ±20% on the water's own colour: below what the eye resolves at a playing distance, and a bed made by tinting the water can never look like a bottom. **The compositing ORDER was half of it** — the mottle multiplied the surface bands, so it read as grain painted over the highlights rather than as something underneath. **And that is the ice fix, not a separate one.** Contrast, ripple and specular all make bright hard highlights, so the only expressive channels the first slice shipped could push a pale cyan surface further toward ice and nowhere else; what separates shallow water from a frozen pane is that you see the BOTTOM through it, the bottom is WARM, and **caustics travel over a bed that stays still** — ice moves all of itself or none of it. So the bed is a real layer now (its own authored colour, a pebble grain in art pixels, a ridged caustic net whose speed derives from the wave speed) composited UNDER the bands. **Worth stating for the later slices: reflection cannot rescue an ice read, it deepens one** — that is [#455](https://github.com/Phaazoid/Godoiosis/issues/455)'s own point, that SSR is what would make FROZEN read as a literal mirror.
- **Slice 1c (2026-08-27) made every water dial PER TYPE, and the lesson generalises past water.** Shallow's character was a fixed RATIO off deep's — wave scale ×1.7, speed ×1.35, body shade ×0.6 — living in the shader as constants, justified at the time as *"the character split, not the pace"*: the knobs set how fast the pair goes, these only say which is busier. **That is a dial you cannot turn.** One Wave speed moved both types together, so *shallow choppy, deep glassy* was unrepresentable, and the dev found it the moment he tried (*"we need these dials separate for the different water types"*). **A RATIO BETWEEN TWO AUTHORED THINGS IS ITSELF AN AUTHORED THING** — burying it in a const does not stop it being a feel value, it makes it a feel value with no surface, which is the tuning rule violated while appearing to follow it. Eight values split into deep/shallow pairs (the six surface ones plus body shade and cell seam), the five bed/caustic knobs renamed with `shallow_` since they were already shallow-only by nature, and the constants **deleted** rather than kept as a fallback — a deleted seam cannot drift back. The shader picks with `mix(shallow, deep, deep)`, which is exact because `deep` is baked 0 or 1 and stays sensible if a fractional depth is ever authored. Two things worth carrying: the split shipped as a **visual no-op** (each shallow default is the old ratio already folded in, so the board looked identical and only the panel changed — his tuned values are authored content and a split that silently re-tunes them loses his evening), and **cell seam splitting was his call over mine** — the bed's mottle already breaks shallow water up while a deep expanse has nothing else going on, so the two have genuinely different grid-legibility needs. Twenty-one rows, and Water took its own sub-tab at that size.
- **Slice 2 (2026-08-27) is the shoreline, and the real deliverable is the board-sized water mask under it.** [#552](https://github.com/Phaazoid/Godoiosis/issues/552) objected to keeping water a MeshLibrary item precisely because *"a foam edge has to know its neighbours, and a meshlib item knows nothing about the cell next to it"* — the dev took the meshlib route anyway, and this is where that debt comes due. **`BoardMirror._rebuild_water_mask` builds one texel per cell, white where that cell is water**, pushed as a global `sampler2D` beside the tuning globals; the shader turns a world position into a texel with a single `vec4` rect, because `BoardSpace.CELL_SIZE` is 1.0 and a 2D cell's `y` **is** the world `z`. **The elegant part is free: texel centres land on CELL centres, so `filter_linear` hands over a distance-to-shore ramp — 1.0 well inside the water, exactly 0.5 on the shared edge with land — with no distance field baked and no neighbour walk anywhere.** `repeat_disable` clamps, so water running off the board meets its own value and does not foam against the void. It rebuilds from **both** sync doors (`sync` and `sync_cells`), since only one of those is on the path a brush edit takes. Four knobs, per type per slice 1c's rule, and the foam colour's **alpha is its strength** — a surf hue and how much of it there is are one decision, not two. The band breathes on the wave field the shader already computes, because a static band is a painted outline rather than surf, and it composites **after** the cell seam on purpose: the seam draws every boundary, and a grid line through the surf is what a shore must not have. **Declared 3D-only ([#292](https://github.com/Phaazoid/Godoiosis/issues/292), with [#285](https://github.com/Phaazoid/Godoiosis/issues/285) as the model):** the flat view's water is a tile *pick* and a shoreline is a sub-tile gradient no tile pick can express, and that view already carries the one distinction the rules make. Two things it cost. **The type-ambiguity law from 1c had to grow a category** — the mask names no water type and never can — so `BOARD_GLOBALS` is a declared exemption whose membership is asserted in *both* directions, since a hole a future knob can fall into unnamed is the law quietly deleted. And the three cases that each parsed `global uniform` lines for themselves all broke at once on the sampler's `: filter_linear` hints, which is what forced them onto one helper. **Measured, and it invalidated a test that was passing:** headless, `ImageTexture.get_image()` answers the FIRST image the texture was ever given and never changes — a second `set_image`, even at a different size, still reads back the original. Two mask cases were green because each ran on a fresh texture; the case that mattered (*the board changed, did the mask follow*) could not see its own subject until the assertions moved to the `Image` at the push funnel. **What this unblocks:** the FROZEN-over-moving-water item three paragraphs up wanted exactly this mask and now needs only a channel; so does distance-from-shore for [#578](https://github.com/Phaazoid/Godoiosis/issues/578). **Both foam widths default to 0, OFF, since #654's submerged bank (2026-10-10):** the surf sits on the bank's upper edge and the dev turned it off in the mockup he approved the bank from. The knobs still bring it back.
- **Slice 2b (2026-08-27) turned the mask from a bitmap into a small FIELD, which fixed two complaints at once.** The dev, feel-checking slice 2: corners of L-shaped water read rough, and the shallow/deep boundary was stark. **Both were the same shape of problem — a value that could only ever be 0 or 1 where the eye wanted a gradient.** (1) **Rough corners were a GRADIENT artefact, not an art one.** Thresholding a *binary* mask through `filter_linear` gives a foam band whose width follows the interpolation gradient — steep across a straight edge, shallow near a corner — so an L-shaped patch grew a fat mushy corner while its straight runs stayed crisp. R is now a **signed distance to the shore**, built by a two-sweep chamfer transform in `_rebuild_water_mask` (CPU, once per terrain edit), encoded 0.5 exactly on the boundary and saturating `SHORE_RANGE` cells out. A real distance field has a **constant gradient, so the band has a constant width** — that is the whole fix, and on a straight shore the 0.5 crossing lands exactly where the bitmap put it, so straight runs are a visual no-op. The shader also samples the mask at the **art pixel's centre** rather than the fragment's, so the shoreline stair-steps like the bands and the bed instead of being the one smooth anti-aliased curve on a 32-pixel-per-cell surface. **The honest limit: two water cells touching only diagonally still meet at a point** — that is geometry, not encoding. (2) **The stark depth seam was structural: `deep` was a per-MATERIAL uniform**, baked 0 or 1 by the generator from the tile's `walkable` flag, so all eleven `mix(shallow, deep, deep)` sites snapped at the cell edge and the bed popped from present to absent in one pixel. **There was no code path that could blend.** G is now deepness in the same mask, the per-material uniform is **deleted**, and the two water materials collapse to **one** — because a bake beside a mask channel is two answers to *how deep is this water*, the duplicate-seam shape that fails late. At a cell centre G is exactly 0 or 1, so away from a type seam this reads identically to the baked version; at a seam all eight knob pairs glide across and the bed fades out *into* the deep. **The subtlety that makes it work: land texels take the deepness of the water beside them** (one 8-neighbour dilate, deeper wins a tie) — without it, bilinear from a deep cell's centre reaches into its land neighbours and drags every cliff rim toward shallow, fading the bed in against the wall. **Residual, stated rather than discovered:** the two tiles' authored `modulate` still steps at the cell edge, because that is tile art and no shader can unbake it per fragment. **And `walkable_of`'s justification got SHARPER rather than weaker**: the generator was its second caller and no longer reads it, but `BoardMirror`'s mask does — and the render needs the tile TYPE's flag precisely because a FROZEN water cell is *walkable* while still being deep water to look at, which `BoardContext.is_walkable` cannot say. The decode scale (`water_board_shore_range`) is **pushed rather than spelled in both languages**, and joining `BOARD_GLOBALS` is the closed exemption list from slice 2 being widened *deliberately* — the mechanism working as designed rather than around.
- **[#646](https://github.com/Phaazoid/Godoiosis/issues/646) (2026-08-28) — the rule slice 2b's gliding seam was missing, and it generalises to every shader that blends two parameter sets.** Making all eight knob pairs `mix()` on the mask's depth value is right for the amplitudes and **wrong for the two that set PHASE**. A sinusoid's frequency and phase rate do not linearly interpolate: with `scale` a function of position the surface becomes a spatial **chirp**, and with the phase *rate* a function of position it becomes one that tightens forever. Phase is `(p.x + p.y) * scale`, so a glide of 1.4 across the one-cell transition crammed **~6.7 extra periods** into that cell at board `(20, 10)` — worse the further the lake sits from the world origin — while the speed difference added `TIME × 0.94` on top, **unbounded**. The dev reported it as *"horrible aliasing trying to merge them"*, and it was neither aliasing nor a mis-tune: the bands, the shoreline wobble and the specular all ringed at once because all three read the same wave value, and past a couple of minutes the rings went finer than an art pixel and became moiré. **A PARAMETER THAT SETS PHASE CANNOT BE INTERPOLATED ACROSS SPACE; ONE THAT SETS AMPLITUDE CAN** — so `wave_at` evaluates BOTH fields and interpolates the *result*, which is an amplitude, and the caustics run at shallow's own pace since the bed is a shallow-only layer already gated on `(1.0 - d)`. Cost is one extra `wave()` per sample. **Declared residual:** inside the transition cell the two fields crossfade, so band contrast dips slightly there; not pre-compensated, because that is a feel call. **Measured rather than argued** — the shader and `_rebuild_water_mask` were ported to an offline renderer, and band edges crossing the transition went 11/13/14 at TIME 0/30/120s to 3/2/1. `PHASE_GLOBALS` in `tests/law/test_water_looks_as_deep_as_it_is.gd` is the closed category, the `BOARD_GLOBALS` shape, and **it says out loud what it cannot catch**: it pins the `mix()` spelling, so a hand-rolled `a * (1.0 - d) + b * d` chirps identically and passes — confirmed by a mutant rather than asserted, per the rule that a law overselling its reach is worse than no law.
- **[#578](https://github.com/Phaazoid/Godoiosis/issues/578) (2026-08-28) — the colour half, and it cost the *"one number, both views"* line above.** Slice 2b left a stated residual: the two tiles' authored `modulate` still stepped at the cell edge, because a shader cannot unbake a per-tile tint per fragment — by `fragment()` the two tints are two texels in one atlas. The dev's eye confirmed it within a day and again on the #646 report. **The fork was put to him rendered rather than described** (an offline port of the shader, four options, real tints decoded out of `ground_atlas_0.png`), and he chose the honest-cost answer over the tidy one: **the shader owns water's colour, two knobs, and the flat view keeps the modulate — a DECLARED [#292](https://github.com/Phaazoid/Godoiosis/issues/292) divergence.** So the generator composes water untinted, water's top face stopped sampling the atlas, and the `atlas` sampler is DELETED from the shader — a tint left baked there would have had no reader, which is the *declared but unread* smell this file's own law exists for. `test_the_composed_atlas_carries_each_water_tile_s_authored_tint` INVERTED into `..._leaves_water_untinted`, and its teeth are the non-vacuity guard: some water tile must still AUTHOR a modulate, or "untinted" is evidence of nothing to skip rather than of a skip. **The second half is that G stopped being a FLAG.** It was 0-or-1 with a one-cell bilinear glide, so the depth ramp could only ever be a cell wide however it was tuned; it is a signed chamfer distance from the shallow/deep seam now — R's own trick, one boundary along — encoded over a fixed range and **decoded by a knob, so the width is tunable without rebuilding the mask**, exactly as foam width already was. Widening it moves **every** per-type pair, which is what makes the two waters read as one body that deepens rather than two kinds meeting; 0.5 reproduces the old step. A third channel (B, distance from land) drives water losing light as it leaves the shore — the one depth cue that is DARK rather than bright, which is the direction his whole #552 sweep moved. **B could not reuse R**: R is encoded over two cells precisely so the foam band keeps sub-art-pixel precision, and stretching it to carry a depth cue would step the surf visibly. Two of the six new knobs name **neither** water — they describe the transition between them — so `SHARED_GLOBALS` joins `BOARD_GLOBALS` as a second declared exemption from the naming law, closed list, membership asserted both directions.
- **[#654](https://github.com/Phaazoid/Godoiosis/issues/654) (2026-10-08) — the BASIN, built behind an Experiment because the dev was not sure he wanted the look, and PROMOTED to the default on 2026-10-10.** Water read flat because its surface was flush with the grass, so nothing marked where a pond ends; the reference was Metal Slug Tactics, where water sits a little below the tiles. Two rendered mockups settled the shape, and the rulings are: **every water cell dips by one shared depth** (shallow left flush, as a step or as a slope, was tried and rejected), **the exposed bank is dirt** for now (its own side art is [#638](https://github.com/Phaazoid/Godoiosis/issues/638)'s), **a unit in water WADES**, and **a recess is not a drop**, so the knockback edge-drop pair keeps the rules height. It was built behind **Session → Experiments → Water basin**, so that off drew the old flush water exactly. The dev played it and ruled it in on 2026-10-10, together with the submerged bank below, so the flag and its off branch are gone and every board dips. Five things are load-bearing.
  - **Only a column's TOP block takes the twin.** (Ground columns split the other way since [#1773](https://github.com/Phaazoid/Godoiosis/issues/1773): the rows below the surface are plain buried blocks. Water has none.) `gen_lookdev_assets` emits one *basin twin* per flat water block (`<base>_basin_block`, and one for the `water_block` fallback), the same `_block_mesh` wearing a duplicate of that source's water material with `basin_surface = true`, and `water.gdshader` lowers that block's upper vertices by the `water_basin_drop` global. A water column is a stack of one-row blocks, so lowering every block's top would open gaps in the column wall wherever one is exposed. The suffix ends in `_block` so every meshlib law classifies a twin as a ground block rather than a cap. The twins are emitted after every other item; since #1315 every tileset item keeps the id its name already had, so no regeneration moves one. Sloped water is a cap and gets none. The bank needs no art of its own, because the neighbouring ground's side faces were already drawn and buried (#559, #876) and lowering the water uncovers them.
  - **The vertex rule above is AMENDED, not broken.** Its reason was that markup and units assume a flat top at a known Y. The basin keeps both halves: the top stays flat, lowered by one uniform rather than per frame or per fragment, and its Y is published. `water_basin_drop` is the water law's fourth declared exemption, `BASIN_GLOBALS`, closed and asserted in both directions like BOARD, SHARED and SHOCK.
  - **`BoardSpace.basin_drop(cell)` is the one answer to how far a cell is drawn below its rules surface**, written by `BoardMirror._write_column` as it draws the twin (so the drawn columns and the published set cannot disagree) and unwritten by `_clear_column` and `clear_board`. The `surface_*` functions stay rules-pure, on `staged_offset`'s precedent: each reader that LIES something on a water cell subtracts the drop at its own placement site (`OverlayMirror._anchor`, which carries every marker, ghost and the crown; `BoardOverlays._marker_transform` for fills and the hover bracket; `StatusWorld.ground_under`; `HealthBlockDebris._surface_under`; since [#1363](https://github.com/Phaazoid/Godoiosis/issues/1363), `GasMirror`'s floor, puffs, strike glows, volume ground and region boxes, and battle3d's `_surface_of`/`_feet_of`, which place a shock's bolts and sparks and the tear-out's landing dust), so the edge-drop pair, the flight levels and the camera keep the rules height by construction. **`BoardSpace.drawn_offset(cell)` is the composed answer**, the tear-out's offset plus the drop, for a reader that adds a Vector3 to a rules point: rain, gas, the shock and the dust. It moved there from `WeatherMirror` (#1363) so they share one spelling.
  - **The wade asks the rules, not the tile.** `UnitMirror.wade_at` is the wade depth exactly where `RulesService.wets_in` says the unit is IN the water, so Waterwalk and FROZEN stand on top and a drowning body wades. The sink is eased per unit over `WATER_STEP_TIME` on the scaled delta, so stepping in reads as a step and freezes with a hitstop. It is applied in `_sync` after the staged offset and never in `stand_height`, which feeds `fall_depth` and the camera.
  - **The depth knob is POLLED.** A knob writes a static that announces nothing, so `battle3d._poll_basin` re-pushes the drop when it moves, recorded as `BoardMirror.basin_drop_pushed` inside the push so a test can see the push itself. `BoardSpace.basin_version` is the store's signal: `OverlayMirror`'s fill gate reads it, because a fill diffs on its CELLS and a dip moves none, while markers need nothing since they diff on the positions `_anchor` computes. Three Game → Water rows tune it (*Water basin*: depth, clamped to 0.45 world units, short of the one row a block is tall; wade; step time).
  - **Left on the rules height on purpose:** the knockback ribbon and drop pointer (ruled), and camera framing (under a quarter block). The rest were each a small fix worth doing only if the look was kept. It was, so they are filed together as [#1296](https://github.com/Phaazoid/Godoiosis/issues/1296). Gas over water came off that list as [#1363](https://github.com/Phaazoid/Godoiosis/issues/1363) (2026-10-22), fixed with two readers it had missed: a shock's bolts and sparks, and the tear-out's landing dust. The fix exposes one residual, which the dev accepted off the mockup: the gas volume speckles along any vertical ground step under it (a land cliff on Terraces already did), and a pool sunk in the basin puts the bank's lip under the gas. Still on #1296: a hole's rim bordering water; picking, which reads GridMap occupancy, so a click on the thin far-bank band picks the water cell in front of it; move-hover stand-in ghosts, which dip but cannot wade since they carry no unit; zone walls, which trace the rules surface; and sloped water, which has no twin. **What no headless case can see is whether it LOOKS right**: the drop happens in the vertex stage, and the riskiest assumption is that lowering only the top block reads cleanly wherever a water wall is exposed, at a board edge, a cliff or beside a hole. That is reasoning from the geometry, and only a look confirms it. `tests/presentation/test_water_basin.gd` pins everything that can drift.
  - **The SUBMERGED BANK (2026-10-10), the reference's other half, built as its own Experiment and PROMOTED with the basin the same day.** You can see the neighbouring tile's side a short way down through the water. It is a shader FAKE, the dev's pick over the real version (a see-through surface over a solid basin, which reverses the opaque ruling and restructures the column), and it was approved off a rendered mockup with his slider values as the defaults. It is not a band painted along every shore: that would also cover the near bank, which you cannot see from above. **Each water pixel follows its own view ray** down into the water, refracted through the same wave field that bends the highlight, and steps cell to cell until it either meets a bank wall or the water swallows it. So the far bank shows, the near one does not, and the view moves when the camera orbits. Four things carry it.
    - **The walls are BAKED, not traced through terrain.** `BoardMirror._bank_bits_at` writes four bits per water cell into the board mask's ALPHA (the mask went RGB8 to RGBA8), one per edge with GROUND behind it: not water, not a hole, not off the board, and standing at least as high as the water at the shared edge, since only then does the neighbour's side face reach down into it. A fifth bit, `BANK_ON`, said the experiment was on while it was one. Promoting it deleted the bit, so a water cell's alpha holds its walls and nothing else. The bits are read with `texelFetch`, never through the mask's linear filter, and they ride the same two sync doors as the rest of the mask. Bits 4 to 7 are free, and #584's frozen flag is the obvious tenant.
    - **The wall continues the real face.** The shader samples `dirt_side.png`, the texture every ground side wears, set on the water materials by the generator as `bank_tex`. It maps it exactly as `_block_mesh` maps a side face (along the edge per face direction, one repeat per ROW), so the wall does not jump at the waterline. The shader cannot read `BoardSpace.ROW_HEIGHT`, so it spells it again, and the water law pins the two together. The wall is tinted by the water's hue (`BANK_TINT`), darkens with depth (`BANK_DIM`) and smoothsteps into the water at the visible depth: the mockup's numbers, as consts.
    - **Foam defaults OFF.** It sits right on the bank's upper edge, and the dev had it off in the mockup. While the bank was an experiment the shader read that off its own cell's `BANK_ON`. Once the bank was always on, that would have left the Foam width sliders doing nothing, so both widths default to 0 instead and the knobs still bring the surf back.
    - **Two knob pairs**, Bank depth and Bank wobble on Game > Water, per type like every water dial, defaulting to 0.6 and 0.55. The walls reach the mask through its two sync doors and nothing else; the poll and the switch the experiment needed are gone.
    - **Left as declared residuals:** a stone bank shows dirt below the waterline (#638 is per-tile side art); a ramp beside water counts by its edge height but is traced as a straight wall (filed with the basin's follow-ups as #1296); a frozen cell shows the bank under its ice; wading legs stay hidden, since the surface is still opaque; and the flat view gets nothing. **No headless case can see the trace itself**, because the fragment stage never runs. The law's parse canary catches a shader that fails to parse, and `test_water_knobs` and `test_water_basin` pin the bake and the wire. Whether the GLSL port matches the mockup, chiefly the waterline mapping and the wobble's strength, is the dev's to judge in play.
- Weather: rain/snow with wet-tile specular response; per-preset lighting already exists to receive it. **Rain BUILT by [#1260](https://github.com/Phaazoid/Godoiosis/issues/1260) (2026-10-08)**, with the wet sheen, puddles and a thunderstorm; see *Weather: rain and the storm* above. **Snow BUILT by [#1269](https://github.com/Phaazoid/Godoiosis/issues/1269) (2026-10-09)**, see *Weather: snow* above. **Fog BUILT by [#1285](https://github.com/Phaazoid/Godoiosis/issues/1285)** the same day, see *Weather: fog*. **Wind BUILT by [#1286](https://github.com/Phaazoid/Godoiosis/issues/1286) (2026-10-10)** as a second board axis beside the weather, see *Weather: wind*; the other wind-borne weathers are not filed *(they were, and are built: the sands and ashes, [#1302](https://github.com/Phaazoid/Godoiosis/issues/1302), see *Weather: sand and ash*)*.
- Per-map color grades; the four look-dev presets were the seed and are now **real** ([#253](https://github.com/Phaazoid/Godoiosis/issues/253) parts 1 and 3, 2026-08-15). The Moods tab saves named `LookPreset`s to `Resources/LookPresets/`, and twelve ship: Day / Sunset / Night / Overcast ported from `look_dev.gd` — whose own copy [#393](https://github.com/Phaazoid/Godoiosis/issues/393) then DELETED, the look-dev scene resolving those four by NAME through `LookKnobs` instead, so the seed is not a fork — the un-tamed **Forest Fire** that got #212 filed, Dawn, Storm, a deliberately-overcooked **Diorama** that exists to show what the tilt-shift knobs do, and the four **Opus** grades below. Dev rulings, 2026-08-14/15: a preset stores the **whole table** (a diff-preset would let a later scene re-tune silently re-skin every mission that never mentioned that knob) — and it stores **scene mood, not game settings**, so camera *framing* rides along while camera handling, board markup and prop geometry do not (all three have since LEFT the look table outright — #272, then #373). **Part 2 landed the same day and CLOSED #253**: `ScenarioData.look_preset` names the board’s look, `battle3d` applies it on every board load, and `Resources/DefaultLook.tres` is what a board wears when it names nothing — so `Battle3D.tscn`’s inline values have stopped being a second source of truth for "what does this board look like". Everything ABOVE that base layer — weather overriding it, battle flashes interrupting and unwinding — is [#278](https://github.com/Phaazoid/Godoiosis/issues/278), and weather itself is [#277](https://github.com/Phaazoid/Godoiosis/issues/277).
- Camera micro-sway; tasteful, deterministic impact shake. **Not a ticket of its own — noted onto [#520](https://github.com/Phaazoid/Godoiosis/issues/520) (the battle-zoom camera director) on 2026-08-26**, whose scope already named *a shake* in one word, with a shorter note on [#534](https://github.com/Phaazoid/Godoiosis/issues/534) where the post-turn pass meets [#188](https://github.com/Phaazoid/Godoiosis/issues/188)'s ask for the same feedback from the unit side. `CameraRig3D` has neither today *(it has both since #520 diff 2b, 2026-08-27: `shake()` over `shake_offset`, and `sway_offset`, both deterministic curves; see [visual-clarity.md](visual-clarity.md) → *The camera JOLTS, SWAYS and STOOPS*)* — no shake, no sway, no noise source at all — and the only "shake" in the codebase is `UnitVisuals`' 2D sprite tween, which is a unit effect and not a starting point for a camera one. Two things the wording carries: *deterministic* is load-bearing under Law #1 (a curve over time, never a noise roll), and **micro-sway is the half nobody had named** — it is a *resting* behaviour, so it inherits #519's CINEMATIC/BOARD profile fork rather than living only inside a zoom.
- **Impact frames — an OPTION in the battle zoom's eventual control set, not an addition to the zoom (dev ruling, 2026-09-12 scratchpad sweep).** The entry was three words, *"Impact frames in battle zoom"*; asked which half he meant, he declined the framing: *"Rather than treat this as an immediate thing to add to the battle zoom, I think this should be treated as an option to add to the eventual more thorough set of controls I'll want over the battle zoom."* So the wanted thing is the anime/fighting-game technique — a high-contrast flash or abstract silhouette drawn OVER the moment of contact for a frame or two — and the wanted shape is a thing the player can turn off. **The half that is easy to mistake for it already ships:** [#520](https://github.com/Phaazoid/Godoiosis/issues/520) diff 2c built the impact FREEZE (`Pacing.hitstop`, `Engine.time_scale = 0.0`, one caller at `battle3d._on_impact`). What is worth recording is that **the control set he is describing already has an inhabitant waiting for it** — `CINEMATIC_HITSTOP` / `BOARD_HITSTOP` are dev knobs picked by [#519](https://github.com/Phaazoid/Godoiosis/issues/519)'s profile, so the player's only say over the whole impact moment today is [#647](https://github.com/Phaazoid/Godoiosis/issues/647)'s three-way cinematic mode, which is on/off/combat-only for the entire zoom. A per-effect control set is therefore the #394 shape (*the player SCALES what the dev authored*, above) aimed at playback rather than at the camera, and the first question it has to answer is whether each row is a toggle or a scale. The effect itself would draw through the [#887](https://github.com/Phaazoid/Godoiosis/issues/887) blow-landed wire and belongs with [#603](https://github.com/Phaazoid/Godoiosis/issues/603)'s sprite-side blow, not beside it.
- Emissive pixel art (see Conventions above).

## Tier 2 — modern-3D tricks on a pixel diorama

- **Decals as persistent battle scars**: scorch after a fire, frost creep for CHILLED, footprints in mud/snow lasting the mission. Cheap, stateful storytelling. **The first Decal shipped as #358's damp blot**, and any other takes its ground-only cull mask (`BoardOverlays.GROUND_RENDER_LAYER`) for the same reason -- see *A unit WEARS its element state*.
- **SSR so FROZEN water is literally a mirror** — beauty that *communicates the state*.
- Heat-haze distortion above fire and torches (screen-texture displacement). *(Built for the heat haze GAS by [#1460](https://github.com/Phaazoid/Godoiosis/issues/1460), `GasShimmerEffect`; fire and torches have none.)*
- Wind sway on foliage sprites — gusts synced to the *Gust* carving. **The sway is BUILT by [#1286](https://github.com/Phaazoid/Godoiosis/issues/1286) off the board's wind** (*Weather: wind*); the sync to the *Gust* carving is not.
- Drifting cloud shadows (animated fog-density or projected noise). **BUILT by [#1286](https://github.com/Phaazoid/Godoiosis/issues/1286) (2026-10-10)** as a full-screen pass darkening the ground under drifting noise (`cloud_shadow.gdshader`); see *Weather: wind*.
- Hovered-unit rim light replacing the 2D modulate highlight.
- Snap-orbit transitions with a settle/ease; light as UI (the aim pulse becomes emissive glow + a faint point light on targeted units).
- Normal-mapped sprites (see Conventions above).

## Tier 3 — Iosis-only: systems made visible

The tier nobody else can copy, because it renders systems Iosis alone has.

- **Elemental states as materiality.** The paired-state pattern (marker + clock) gives clean enter/exit hooks for material transitions: WET darkens and sheens, FROZEN mirrors, CHILLED frosts outward with breath-puffs on units standing in it, SHOCK arcs across cell borders, a long-lived fire gets embers + smoke + haze. Thermal-loop reactions become staged set-pieces — temp-shock a crack-flash and steam burst, douse a hiss, grass ignition creeping tile to tile *in the direction it actually propagated* (the resolver knows). *(Partly drawn since: WET's darkening and sheen (#358, #1260), a CHILLED unit's frost breath (#358) and a SHOCK's arcs (#887). FROZEN's mirror, the reaction set-pieces ([#1095](https://github.com/Phaazoid/Godoiosis/issues/1095)) and a long fire's embers (#455) are not.)*
- **Render the future.** Law #2 means the resolver computes the exact post-execution world — every other tactics game's preview is RNG soup; ours is truth. A hold-to-peek "spectral diorama" of the resolved end state (ghost sprites, ghost fires, ghost outcomes staged on the board) is a marketing-grade feature whose data structure (`ResolvedPlan`) already exists. The strongest single idea on this wall.
- **Alchemy as art direction.** Glowing ground sigils for channeled carvings (aura-colored, per-affinity palettes), channel-threads of light from alchemist to carving — and the thesis-level version: the classical alchemical stages are *color* stages (blackening → whitening → yellowing → **reddening: iosis itself**). A mission or campaign arc whose grading walks that sequence makes the game's name its visual spine. **This one has left the wall: `Opus 1 Nigredo` / `2 Albedo` / `3 Citrinitas` / `4 Rubedo` ship as real presets (#253 part 3), so the question is no longer "would it read" but "does it" — load them in order and look.** They are grades only; the per-affinity sigils and channel-threads above are untouched.
- **Crisis**: entering Crisis desaturates the world for a beat while the berserker alone stays vivid (screen grade + per-sprite exemption).
- **The downed clock** as a fading ring decal under the body — readable and moody. **It now has a plain
  readout to earn its way past** ([#322](https://github.com/Phaazoid/Godoiosis/issues/322),
  2026-08-21): the turns left are digits beside the downed glyph in the head channel. So this is the
  #259 shape — a built number owed a presentation — with one question attached, since a ring under
  the body would put *what this unit IS* in the channel #346 gave to *what this INTERACTION is
  about*.
- ~~**Squad cohesion** drawn as a soft light tether/field (the `SquadCohesion.field` is already computed; render it instead of tile fills).~~ **BUILT as LINES by [#1070](https://github.com/Phaazoid/Godoiosis/issues/1070)** -- a marching dashed stroke round the range and a tether from each member to its leader; see `visual-clarity.md` -> *The squad's LINES*.
- **Zones**: capture/extraction as diegetic alchemical light columns, intensity tracking progress. *(The marking half is built: since [#955](https://github.com/Phaazoid/Godoiosis/issues/955) part 1 a zone wears a rim, a wall of light and an emblem, see [visual-clarity.md](visual-clarity.md) → *Marking a zone on the board*. Intensity tracking progress is not.)*
- **Turn count drives the sun** — dawn on turn 1, dusk by turn 12; time pressure made visible. (Pure presentation; the rules never read the clock.)
- **The shove-off-cliff kill is REAL as of #259 (2026-08-20)** — it still owes this earned presentation: a slow focus-racked camera tilt, the tilt-shift rig doing dramatic work.

## Tier 4 — the far wall (flagged as such)

- Battle intros zooming from a tabletop map into the living diorama; UI as parchment-and-brass instruments framing it (the "toy soldiers" conceit).
- **Defeat as the diorama reveal — the twin of the intro above (scratchpad, 2026-08-19).** Losing a battle pulls the camera *out*, and out, and out, until the battlefield is seen to **be** a diorama: a strategist stands over the table, mulling a plan that did not work. The player is then offered **watch the replay** (to study the failure) or **try again**. Two things make this cheaper than it sounds and one makes it expensive. Cheap: the HD-2D stack already *literally renders the battle as a diorama*, so the reveal is a camera move rather than a new asset class — `CameraRig3D` is the rig, and `MissionEndBanner` is the surface that already owns the defeat moment; the "watch the failure" half is a straight consumer of [#209](https://github.com/Phaazoid/Godoiosis/issues/209)'s replay substrate and buys nothing until that exists. Expensive: **the strategist is a character in a scene**, i.e. real art and a real staging question, which is what keeps this on the far wall rather than in Tier 3 with the other camera work. **The story value is the part to preserve if it is ever cut down**: every defeat reframed as *a plan failing on a table* rather than as your people dying — which is a tonal claim about what a loss means, and it costs nothing to honor in wording long before the camera move exists.
- Fog-of-war as physical volumetric fog carved by torch/unit light — needs vision rules that don't exist yet.
- FROZEN reflections showing *planned* ghost positions instead of the present — deliciously on-theme (the ice previews the plan), possibly too weird. Kept on the wall per instructions.
- Photo mode — the look-dev scene's free camera and per-ingredient toggles are accidentally 80% of one already.

---

## The reference shelf (mooch deliberately)

- **Octopath Traveler I/II** — the post stack itself (DoF + selective bloom), OT2's water as the bar for Tier 1, and the map→battle transition framing.
- **Triangle Strategy** (dev-requested 2026-08-12) — *the tactical sibling*, closest commercial cousin to Iosis and the richest mine here:
  - **Elevation-heavy battle maps** — proof HD-2D handles real tactical verticality (multi-story towns, cliffs, ladders); the direct reference for #116's presentation.
  - **Elemental terrain interplay** — fire spreads, ice melts, rain leaves puddles that conduct lightning: the nearest shipped VFX language for the thermal loop, quickdry/chill/temp-shock included. Study how it *telegraphs* states at tactical camera distance.
  - **The camera pair** — orbiting diorama view plus a pulled-back tactical overview toggle. That overview is philosophically our 2D sandbox living inside the 3D engine; a cheap readability win to keep on the wall.
  - **UI anchored in 3D** — floating unit banners, the turn-order ribbon, damage forecasts pinned above sprites: stage-4 reference material.
  - **Shove-off-ledge presentation** — falls and height damage staged legibly; again #116.
- **FFT / Tactics Ogre / Fell Seal** — the 2D-elevation trick catalog (sprite offsets, stacked tile sides, drop shadows), i.e. the evidence base for the dev's "a Z level is just a variable" ruling above.

## Mobile & quality tiers (the Forward+ question, answered 2026-08-12)

Godot supports per-platform renderer overrides (`rendering_method.mobile`), so the Forward+ switch costs one line to undo *per platform*. The real constraint is the stack: as of 4.7, volumetric fog / SSR / SSAO are Forward+-only, while glow and DoF (and, likely, decals) survive on the Mobile renderer — **re-verify per feature at port time**. The mitigation is work PC scaling wants anyway: the look-dev scene's per-ingredient toggles are a quality-tier system in embryo (a "low" tier fakes fog with billboard cards, drops SSR/SSAO, keeps glow + DoF). Octopath's own mobile release proves the look scales down; a 14×14 diorama is tiny by its standards. Steam Deck is the nearer target and runs Forward+ natively.
