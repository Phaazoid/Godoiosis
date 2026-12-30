# Visual Clarity — working guidelines

Home for the board-legibility & action-queue readability pass. Umbrella issues:
[#44 Visual Clarity Overhaul](https://github.com/Phaazoid/Godoiosis/issues/44) (board side) and
its child [#49 Action Queue UX](https://github.com/Phaazoid/Godoiosis/issues/49) (the queue widget).

This is a *guidelines* doc, not a spec — it captures the principles we're holding the work to,
plus the running order of the queue-UX checklist. Update it as items land.

**Canon checked through #1649 (2026-11-09); only an entry trips a watch (#1654) folded in 2026-11-11; #1660 slice 2 (the wind leans on a shove) folded in 2026-11-12; #1657 (drowning becomes its own state) folded in 2026-11-12; #1319 slice 10 (two key hints in the top-right strip) folded in 2026-11-30; #1710 (an aim's squad lines take each squad's own side) folded in 2026-12-06; #965 (a Wounded unit bleeds) folded in 2026-12-25; #1094 (a unit in Crisis shows glowing veins) folded in 2026-12-26; #421 (the ring opens after a move), #724 (the pause menu's order) and #1044 (the kit slice says Attack) folded in 2026-12-28; #1776 (a finished unit wears a tick) folded in 2026-12-28; #1779 (an `Ashore` badge; the DOWN/DROWNING badge names the countdown that kills first) folded in 2026-12-28; the health cubes face the camera on purpose, and #229's panel half is closed, 2026-12-29; #421's ring opens beside its unit and its readout is width-capped, 2026-12-29.**

## Principles

1. **The queue never lies (Law #2), and now it must also be legible.** Every row previews exactly
   what execution does. Clarity work may *reformat* what a row says, never *change* what it claims.
   If a number is shown, it comes from the resolved outcome (`action.resolved`), never a re-computation.

2. **One motif per meaning — keep them distinct.**
   - **Flash** (pulsing brightness, like the Execute button) = "act now / attention here."
   - **Glow / steady highlight** = "this is the thing you're hovering / it's related."
   - **Mute / desaturate** = "this is inactive or out of focus" (e.g. non-active squad icons).
   - **Color-code** = validity (valid vs invalid target/cursor), reusing
     `CursorController.CursorState.VALID/INVALID`.
   - ~~**BREAK banner**~~ — **RETIRED 2026-08-09 with the BREAK doctrine's repeal** (resolution-pipeline
     R9, [#155](https://github.com/Phaazoid/Godoiosis/issues/155)/[#158](https://github.com/Phaazoid/Godoiosis/issues/158)):
     plans no longer diverge, so the moment this motif marked cannot occur. Never built. The full-screen
     flash is now an unclaimed motif — if a future meaning wants it, it still must be reserved for
     exactly one thing, or the signal dies.
   Don't let two motifs collide (e.g. don't also *flash* something that's merely highlighted).

3. **Most important info first, at a glance.** A row should read left-to-right in priority order:
   who → does what → to whom → for how much → with what consequence. Lethality (DOWNS/MAIMS/KILLS)
   and elemental reactions are consequences and sit after the numbers.

4. **Progressive disclosure over density.** When a section gets crowded (volleys, long combos),
   collapse-and-expand beats cramming. The default view is the summary; detail is one click away.

5. **Numbers carry units of context.** A bare `-5` tells you the hit; `12 -> 7` tells you whether
   it matters. Prefer showing the *consequence* of a number, not just the number.

6. **The tooltip doctrine — never require memorizing the table** (from the 2026-07-04 transmutation
   grill). Hovering any elemental effect on the field shows an easy-access list of what it reacts
   with; hovering any carried rune, same deal. The elemental/transmutation system is deliberately
   too big to memorize — reactive tooltips are the contract that keeps discovery fun instead of
   homework. (Board-side #44 scope; pairs with the codex's "public geometry, private lexicon"
   policy in [transmutation-model-proposal.md](transmutation-model-proposal.md).)

   *Progress ([#135](https://github.com/Phaazoid/Godoiosis/issues/135), 2026-08-11):* the
   unit-state and tile halves are BUILT — state icons (hover card + inspect bar) explain
   themselves in place, and **every real tile carries a hover card** (playtest round 2: icon +
   kind header, states with live clocks, and which elements can touch it — filtered through
   `TerrainReaction.applies_to_tile`, the resolver's own deposit gate), all reading
   `Glossary.short` (`Classes/core/Glossary.gd`, the one term registry). Every attack row's
   readout ends with its targeting channel — `(unit)` / `(tile)` / `(unit/tile)`, one spelling
   on `AttackData.targets_text`. The global tooltip delay went 0.5 → 1.0s the same round (the
   note `project.godot` cannot carry: dev, *"most people know what attack and move mean"* — the
   readouts stay, they just stop popping up mid-flow). Still open here: the rune "reacts-with"
   list — #167's inventory tooltip shows recipe/hit/strain, not reactions (the middle term was "payload" until #1058 gave that word to the attack a hit drops).

   *A tile is READ ON A CLICK since [#1105](https://github.com/Phaazoid/Godoiosis/issues/1105)
   (2026-09-23, reshaped by two play reviews), out of the 2026-09-22 stream playtest ("no way to
   inspect things on tiles like overwatch paint, and zones").* **Nothing shows on hover any more —
   this reverses round 2's "every real tile carries a hover card".** The dev's 2026-09-27 ruling,
   after a unit card and a full tile card were drawn together: *"This is just too much on the
   screen at once... Nothing on hover, at all. While the radial menu is up for a unit, we get that
   unit's card up. Inspect from the menu brings up the full one. For tiles, nothing on hover.
   Clicking a tile brings up the full tile for it."* So the one info card has two faces: a unit's
   card for exactly as long as its ring is up, and the **tile card** — one boxed section per layer,
   **Overwatch** (who watches it: side, unit, attack), **Zones** (each drawn zone and what its kind
   asks, including *how* to take a capture point) and **Ground** (states with live clocks, rules,
   which elements can touch it) — for a clicked empty tile, or beside the dock for the tile an
   inspected unit stands on, following that unit as it walks. *(Since
   [#1324](https://github.com/Phaazoid/Godoiosis/issues/1324) there is a fourth layer, **Air**, and
   the card shows ONE section at a time, under a tab row with a key to turn the page, because the card
   cannot scroll: `TileInfoSections`.)* **A tile is never read inside the
   dock** (*"much better than including the new info in the unit overlay"*). Two earlier shapes were
   built and thrown out, and why is worth keeping: a click opening the tile in the full-height dock
   (*"far too much"*, and it stood beside the hover card for the same tile), then the Z key growing
   the hover card in place (*"the Z button just isn't doing it for me"* — it all has to be reachable
   by mouse). Right-click closes a card before it undoes an order, since a card now comes up on every
   empty-tile click. *(Since [#1629](https://github.com/Phaazoid/Godoiosis/issues/1629) an open
   matchup card is the first rung, closed before anything else.)* `TileReadout` (`Classes/board/`) is the ONE builder and `TileInfoSections` the
   one renderer and the one redraw diff — whose old `""` sentinel, doubling as an empty readout's
   signature, is what showed a rock the grass tile's fire (dev report, 2026-09-26). The hover setting
   slice 2 was to add (Verbose / Minimal / Off) was dropped when #1105 closed (dev, 2026-09-27): with
   no hover card left, there is nothing for it to set.

7. **A HUD surface catches its own clicks** ([#929](https://github.com/Phaazoid/Godoiosis/issues/929)
   follow-up, 2026-10-09). A click no Control catches falls through to the board, where
   `battle3d._unhandled_input` picks the cell under it, so a click on a see-through box aims, moves or
   selects whatever lies beneath. Found in play: the aim strip shipped `IGNORE` throughout and a click
   on its arrow queued an attack at empty ground (a self-anchored carving takes any cell as a facing,
   and a carving that deposits may aim at nothing). The objectives box, the F3 sign, the version stamp
   and the turn banner had the same hole. The rule is Godot's own picking: a box (or an ancestor up
   to its full-screen host) is `MOUSE_FILTER_STOP`, while the full-screen host stays `IGNORE` so the
   board is clickable around its boxes. `PASS` does not count, because nobody handles it and it falls
   through like `IGNORE`. A scroll still reaches the camera through `STOP`, which passes the wheel up
   by default (`mouse_force_pass_scroll_events`).
   - **The law:** `tests/law/test_hud_catches_its_clicks.gd` walks every CanvasLayer in the game's
     viewport, visible or not, and names each control a click would fall through. A surface that is
     see-through on purpose goes in its `SEE_THROUGH` table with the reason; today that is only the
     playback hint, which shows only while playback has locked the board.
   - **What it cannot see:** a surface its fixture never builds — a card (safe anyway: a card freezes
     the game or locks the board), the update banner, the dialogue box.
   - **What a real click does:** `tests/presentation/test_hud_clicks_stay_off_the_board.gd` clicks
     the strip, its arrows and the corner text on the 3D scene and asks the board door whether
     anything arrived. That measurement also retired a claim #740 had recorded, that a click a
     Control catches still reaches the 3D view: it does not. The pre-mission screen still joins
     `game.menu_is_up()`, for the reasons that survive (it must stop picks anywhere on the board,
     and the camera's WASD poll is something no Control can catch).


## #49 Action Queue UX — CLOSED, all items shipped

**Found stale during the 2026-07-16 design-doc sweep:** this checklist read as an active running
order with only item 2 checked off, but issue #49 is closed and every item is built — verified
directly against `Classes/ui/queue/SquadActionQueueControl.gd` / `ActionQueueRow.gd` /
`AttackAction.gd`. Kept as a build-record (the principles above stay live guidelines):

1. **More info per row — damage + target HP before -> after.** — **DONE.**
   `AttackAction.get_outcome_summary()` renders `-N (before->after)`, with a dedicated honest form
   for CRISIS rows (extended alongside #57). *(No live surface calls it now: the row's before→after
   is `ActionQueueRow._show_hp_delta`.)*
2. **Counters render after all attacks.** — **DONE** — `ActionQueueDisplayEntry.build_for`
   builds COUNTER as its own section, last, with skipped counters hidden. *(The section is headed
   REACTION now, and END OF TURN follows it, last.)*
3. **Group a volley into one expandable row.** — **DONE** —
   `SquadActionQueueControl._collect_volley_group` / `_add_volley_group`, per-actor expand/collapse
   state (`_expanded_actors`), `ActionQueueRow.setup_volley_summary`. Since #1122 the toggle is the
   header's `[+] xN` readout (`ActionQueueRow.expand_toggled`); a click on the header row requeues.
4. **Outer scrollbox for the whole queue.** — **DONE** — `_section_scrolls: Array[ScrollContainer]`,
   one per section plus the outer list. *(One `OuterScroll` since
   [#685](https://github.com/Phaazoid/Godoiosis/issues/685), which deleted `_section_scrolls`.)*
5. **Click-drag to reorder attacks.** — **DONE** — full drag machinery (`_drag_row` / `_drag_section`,
   `reorder_attacks_requested` signal) in `SquadActionQueueControl`. *(The signal is
   `reorder_requested(action_type, ordered_actors)` now.)*

**A click on a row REQUEUES its order ([#1122](https://github.com/Phaazoid/Godoiosis/issues/1122),
2026-09-28).** Dev: *"jump to that unit in game, with the action menu brought up, to requeue that
action."* The click SPENDS the order through the row's own X path (`game._on_queue_cancel_requested`,
so a move takes its unit's main with it, move-before-main) and then opens the way back in: move
planning for a move row (`begin_move_planning`, where right-click's re-plan goes), the unit's ring
for anything else, beside where the camera is taking the unit (*It opens by itself after a move*). The
spend is not a design preference but a precondition: the ring hides every main action while one is
queued (`MainActionMenu.can_take_main_action`), so a ring opened over the live order offers only
Inspect, and the spend must come BEFORE the ring opens because `build_tree` snapshots at open. A row
that is not an order (`is_reorderable()` false: a counter, a watch shot, a tile hit, a sink) only
moves the camera. **A HOLD is the exception ([#1158](https://github.com/Phaazoid/Godoiosis/issues/1158),
2026-09-29)** — dev: *"clicking on someone with an empty move... nothing happens."* It is not an order
(no drag, no X), but it IS the unit's move slot, empty, so its row re-plans like a move row, main
action included. `is_reorderable()` answers the DRAG's question and the click asks whether a row leads
back to an order, so the click's gate adds `action_type == MOVE` rather than widening
`is_reorderable()`. A click is a release that reordered nothing AND travelled no further than
`GearDropZone.CLICK_SLOP`, since a click now costs an order and an abandoned drag must not. How the
player is told any of this is [#1085](https://github.com/Phaazoid/Godoiosis/issues/1085)'s.

## Tooltip / popup legibility — open items (added 2026-07-29)

*(All three items below shipped; nothing here is open. The heading keeps its words for the links
that name it.)*

Collected at @Phaazoid's direction while building [#90](https://github.com/Phaazoid/Godoiosis/issues/90) and [#88](https://github.com/Phaazoid/Godoiosis/issues/88). All three are "the text is there but the player can't use it" problems, which is this umbrella's remit.

1. **Popup line width — DONE 2026-07-29.** Long tooltips ran off the right edge of the screen and became unreadable (found by feel-test on a new ability description). Godot's built-in tooltip is a `Label` with autowrap **off**, and autowrap is a property rather than a theme item, so there is no global switch — every tooltip in `Classes/ui/` now routes through `UiText.wrap()` (`TOOLTIP_WIDTH`, playtest-tunable). Pinned at **runtime** by `tests/ui/test_tooltip_rendering.gd`, which populates the real inspect panel with a unit dressed in the authored content that caused the regression, walks the live `Control` tree, and asserts every rendered tooltip is already in wrapped form (`wrap(t) == t`, valid because `wrap` is idempotent). Known trade-off: a single word longer than the width overflows its line rather than breaking mid-word — `wrap` leaves it alone, so it does not read as a violation.

  > **Corrected 2026-08-01 (suite audit).** This was originally pinned by a **source-level** law at `tests/law/test_tooltip_wrapping.gd` that grepped each `Classes/ui/` function for the token `UiText`, justified by "this layer has zero runtime coverage (#114)". That premise was **false** — [#114](https://github.com/Phaazoid/Godoiosis/issues/114) measured the game scene instantiating cleanly under the runner, and `tests/ui/test_game_scene_smoke.gd` had said so since 2026-07-29. The runtime replacement is strictly stronger: falsified against a site that wrapped at the **wrong width**, which the source scan could not see because `UiText` still appeared in the function.
2. **A rune has no meaningful inventory tooltip — DONE 2026-08-10 ([#167](https://github.com/Phaazoid/Godoiosis/issues/167), filed during #166 playtest, a #44 sub-issue).** `inventory_panel._tooltip_for` had a `WeaponInstance` branch and an `ArmorData` branch; a `RuneData` fell through to the generic case and showed only its name plus flavour text. The new branch is a readout, not new machinery: a temper/size/used-capacity headline, then one line per inscribed carving built from the exact `attack_detail`/`attack_block_reason` pair #166 built for the Transmutation submenu's rows (same detail-then-reason order, so the two surfaces read consistently) — a carried-but-unequipped rune, or one force-stripped by a maim, now explains itself the same way an equipped one's submenu does. Read against the panel's own unit (the tooltip's wielder), since the numbers are per-wielder. Pinned by `tests/ui/test_rune_inventory_tooltip.gd`, sibling fixture to #166's `tests/ui/test_menu_catalogue_rows.gd`, asserting on the rendered slot tooltip rather than the builder function in isolation. **That whole composition moved to `ItemText.hover` at [#137](https://github.com/Phaazoid/Godoiosis/issues/137)** — the rule is unchanged and so is this readout; what changed is that the pre-mission surfaces now say the same words, where both had answered with the item's name alone. *(Since [#962](https://github.com/Phaazoid/Godoiosis/issues/962) each carving's line leads with its recipe, "Asks …", whoever carries it.)*
3. **The Transmutation submenu reads as a catalogue, not just a picker — BUILT 2026-08-10 ([#166](https://github.com/Phaazoid/Godoiosis/issues/166); the item was #88's, filed as a ticket out of [#157](https://github.com/Phaazoid/Godoiosis/issues/157)'s plan and a #44 sub-issue).** #157's equip gate killed the fully-dead-rune case but is "at least one channelable carving", so a partial rune's dead entries permanently owe the player a reason — the gate made this readout more necessary, not less. Both dev-requested parts shipped, and the mechanism under them is deliberately general:
   - **Un-channelable carvings are LISTED and greyed with a reason.** `RuneData.choice_attacks` is now the catalogue (every inscription), matching `WeaponInstance.secondary_attacks`, which always returned all extras and let the row disable them; whether a given carving can be paid for is asked per entry. *(Every carving but the watch-only ones: it is `fireable_only(repertoire)` now.)*
   - **Every row carries a hover readout** — recipe · hit · strain (the middle term was "payload" until #1058 gave the word to the attack a hit drops), derived per wielder (`TransmutationData.mechanical_text`, the carving's answer to the role `ArmorData.mechanical_text` plays for a worn piece). Deliberately derived rather than authored: an `AttackData.description` for prose can be appended as one more line whenever it is wanted, at the same cost. **Since [#1083](https://github.com/Phaazoid/Godoiosis/issues/1083) every attack row, weapon or carving, fire or watch, also says whether it hits allies** — one line, the only one of the cards' channel list the ring carries, by ruling (the rest is the item card's, [#1152](https://github.com/Phaazoid/Godoiosis/issues/1152)). The rule is in `weapons.md` → *The ally line*.
   - **The generalization, which is the reusable part: a menu can only grey what it can explain.** The reason a row is dead belongs to the data layer, not the menu — `EquippableData.attack_block_reason(wielder, attack)`, answered per kind (a weapon reports readiness in its family's own `status_text()` words, a rune reports aura), with `Unit.is_attack_fireable` **derived** from it so the refusal and its explanation can never drift (Law #4). The menu side is one row builder, `MainActionMenu._entry(name, blocked_reason, detail)`, which any other menu can adopt without new machinery. The one hardcoded reason string that used to live in the menu is gone.
   - **Which options get listed-and-greyed is still per-menu policy, and only this one changed.** The Weapon Action *self-verbs* (Reload/Rev/Burrow) stay hidden when unavailable, because `can_reload()` conflates "this family cannot reload at all" with "the magazine is already full" — they need that distinction before they could honestly say why. `populate()`'s top-level rows likewise stay omit-when-unavailable; a permanently full main menu is a UX change, not a readout fix. *(Reload lists and greys with its reason since [#97](https://github.com/Phaazoid/Godoiosis/issues/97) (`has_reload_verb` / `reload_block_reason`), so only Rev and Burrow still hide. And since [#1409](https://github.com/Phaazoid/Godoiosis/issues/1409) the ATTACK row opens on the kit having a main at all, greyed when it cannot fire.)*
   - This is also **why the category opens for a single carving** rather than requiring two: with descriptions and greyed entries it is informative even when it offers no alternative choice. Note the category's *row* still gates on something ACTIONABLE (`Unit.has_transmutations`, the same loop `has_weapon_actions` uses) — the catalogue is what's inside it, not what opens it.

## Reading a turn: pacing and history (added 2026-07-29)

From the scratchpad, @Phaazoid's note about AI turns being unreadable. One observation, two issues,
because they solve different halves: **pacing** helps you read a turn *as it happens*, a **log** lets
you read it *afterwards*. Both are #44 children.

- **[#118](https://github.com/Phaazoid/Godoiosis/issues/118) — a beat between actions. BUILT
  2026-08-10.** The filed half was right but was only half the problem: an AI turn read *backwards*.
  `OrderExecutor._execute_action_sequence` advanced the instant an action reported
  `execution_complete` (a lunge is 0.18s, so a three-unit swing phase was ~0.5s) and the AI's plan
  went from queued to resolving with no frame in between — while the one part that already had a
  pace, `CameraController.pan_to`, spent **2.0s per squad** gliding. So the fix both adds time and
  takes it away; the dev's words were *"parts are too fast, but others are too slow."*

  **`Classes/core/Pacing.gd` is the one seam — a tuning table, not a system**, in the shape of
  `UiLayers`: five constants at the time, each with exactly one reader (`AI_SQUAD_PAN`, `AI_PLAN_READ`,
  `AI_ACTION`, `PLAYER_ACTION`, `TURN_HANDOFF`), plus `beat(host, seconds)`, which every pause routes
  through. The two pre-existing numbers moved onto it rather than being duplicated — the pan's
  default arg, and `game.start_faction_turn`'s hardcoded `create_timer(1.0)`, whose TODO read
  *"later make small waits between each enemy movement"*, i.e. this ticket.

  Three decisions worth keeping:
  - **The beat lands BEFORE each action, never after.** That spaces a phase off the previous one for
    free — the parallel move phase, then each side-channel batch — so there is no separate
    between-phases pause to keep in sync, and no trailing pause before the squad's turn ends. An
    empty batch returns early, so a phase with nothing in it costs nothing.
    *(**"Never after" was REPEALED 2026-08-27** — see *The camera STAYS* below. It was written when
    a beat had nothing worth watching on its way out; health-cube debris is what made a trailing
    pause a feature rather than dead air. The rest of this bullet stands: the hold still lands
    before, and it is still what spaces the phases.)*
  - **AI and player are two values off one read.** `execute_orders` keys on the same
    `is_ai_faction` call its invalid-plan concede already makes (#103), so a hotseat faction with AI
    off is a *human* and paces like one. `PLAYER_ACTION` is **0.0** by dev call (2026-08-10): an AI
    plan is being read for the first time, a player's was authored by the person watching it.
    *(0.3 since [#519](https://github.com/Phaazoid/Godoiosis/issues/519), which reversed that call.)*
  - **`AI_PLAN_READ` is skipped when the squad only holds position.** Queueing repaints the queue
    panel, arrows, ghosts and target markers synchronously, so the pause buys a real readout — but a
    squad with nothing to do would just add dead air per squad, which is the complaint being fixed.

  **The headless escape in `beat()` is a safety property, not a convenience** (same gate
  `ReportUploader.is_configured` and `BugReporter.capture_frame` use): `execute_orders` is awaited
  directly by 34 test call sites across 12 suites (nine at #118; measured again 2026-08-27), so a literal timer at an await site would put real wall clock on
  every case that resolves a plan. `pan_to` got the same escape and snaps instead of tweening —
  `tests/ai` went **19.0s → 7.5s** on that alone. `play/play_session.gd` is untouched and stays at
  zero unconditionally; it is the synchronous mirror by design.

  **What the suite pins, and what it cannot.** `tests/core/test_pacing.gd` asserts exactly one thing
  — a beat costs a headless run **zero frames** — measured in frames rather than seconds so there is
  no duration threshold to hard-code and **no assertion anywhere about what any of the five numbers
  are** (dev, 2026-08-10: tuning by feel must never turn the suite red). Falsified against its own
  bug: delete the headless check and it waits the full 30s and goes red. It cannot see that the
  beats are *wired in* — they are zero headless by construction — which is the `went_downed` shape
  (#103): the gate for that, and for the five numbers themselves, is watching an AI turn, never a
  green run.
- **[#119](https://github.com/Phaazoid/Godoiosis/issues/119) — a reviewable battle log.** Nothing
  like it exists yet. The principle this doc contributes: **share the widget, never the data
  source.** The queue is a *live derived preview* rebuilt from the plan on every change
  (`ActionQueueDisplayEntry.build_for`), while a log is a *frozen record of what executed*, whose
  inputs are gone by the time it's read. Rendering log rows through `ActionQueueRow` is right and
  cheap; handing the log a squad and a plan and calling `build_for` is Law #4 with the sign flipped —
  one code path answering both "what will happen" and "what did happen".

  What a log must show that **no queue row ever did** *(halved 2026-08-09: the other half was
  post-BREAK reality, and the BREAK repeal — resolution-pipeline R9 — means execution never diverges
  from the preview, so there is no post-divergence state to report)*: every event that isn't a player
  order at all — Crisis outcomes, expiring downed clocks, squad ejections, terrain deposits. Those
  are precisely the events players miss.

  **"Invisible to the queue by construction" was too strong, and #419 is what showed it** (2026-09-01).
  End-of-phase burn damage was the first item on that list and it is now an **END OF TURN** queue
  section — the queue already drew derived non-orders (counters, watch shots), so what actually kept
  the burn out was that nobody had derived it, not the panel's construction. Read the remaining items
  as *not derived yet*, and check each against the resolver before assuming a log is the only home
  for it; what stays genuinely log-only is anything whose inputs are **gone by the time it is read**,
  which is the split the paragraph above draws.

## The volume above a unit ([#229](https://github.com/Phaazoid/Godoiosis/issues/229), BUILT 2026-08-15)

4c's move to billboarded selection icons opened real estate the flat board never had, and the dev's
read was that it is *better* than the 2D placement and worth building on. **The first deliberate
occupant is a health readout**, and until it shipped **nothing showed HP on the board in either
view** — the hover card was the only answer, which costs a glance away from the diorama.

The rulings, all dev calls, all made before building:

- **Hover-only, and health alone.** Status icons, Will and turn state stayed out. At most one unit
  is hovered, so the crowding question the umbrella worried about does not arise yet — it returns
  the moment anything here becomes always-on. **#313 below is that moment**, and it answered the
  crowding question by folding the prediction into the SAME bar rather than adding a second one.
  **#350 is the LITERAL case** — every unit, always, because the player asked — and it answered the
  same way, widening #313's crowding knob instead of growing a second one. What that density does to
  bars that OVERLAP is named as still-open in its section below.
- **A bar AND a number**, world-scaled like the icons beside it rather than screen-constant: it
  belongs to the scene, not to the glass. Consequence to accept: it shrinks as you zoom out.
- **Two flat colours, never a ramp.** Fill is what the unit HAS, red is what it has lost. A bar that
  also changes hue as it shortens says the same thing twice. *(The rule survived #314 whole; only its
  spelling moved — red was a BACKING showing through the bar, and is a shrunken red cube now.)*
- **It stacks UNDER the selection icons.** Crown/squadmate on top, health tucked beneath. (The
  target reticle was in that list until #346 retired it to the ground channel — see below.)

Three findings that generalise past this ticket:

1. **`shaded = false` is not "unlit".** It skips direct lighting only; volumetric fog, glow, filmic
   tonemap and DoF all still run. Gameplay markup that must not be atmospheric needs
   `disable_fog`/`disable_ambient_light` on an explicit material — which means `Sprite3D` and
   `Label3D` cannot do it, since neither exposes one. **Whole-frame post has no per-object
   exemption at all**; true immunity needs a separate render pass, which nothing has paid for yet.
2. **One display means ONE billboard.** Per-object billboarding rebuilds each element's basis about
   its own origin, so any world-space displacement shears as the camera orbits, and the in-plane
   offsets that survive it are not applied identically by every node type (a `Label3D` moves its
   glyphs and its outline by different amounts, which renders as a doubled, overlapping copy).
   Rotate the parent; lay the children out in ordinary local space.
3. **Anything hung over a unit's head must MEASURE the art, not assume a height.** Map sprites carry
   transparent padding — the same fact [#279](https://github.com/Phaazoid/Godoiosis/issues/279)
   pinned a floating lamp on — and it differs per sprite, so a fixed offset from the feet sits at a
   different apparent height on every unit. `UnitSprite3D.art_top_height()` is the one answer.

**The flat view has no counterpart and that is a real gap, not a design** — filed to
[#292](https://github.com/Phaazoid/Godoiosis/issues/292); #313 below inherits that gap rather than
widening it, and its 3D-only scope is declared there. **Successor BUILT:
[#314](https://github.com/Phaazoid/Godoiosis/issues/314) replaced the bar with a grid of cubes — see
its own section below; everything above about placement, the one-billboard rule, the unlit materials
and measuring the art still holds, and only the GAUGE itself changed.**
[#188](https://github.com/Phaazoid/Godoiosis/issues/188) wants damage numbers in the same volume;
#314 measured that it does NOT need the shared damage event #229's ticket assumed — the mirror diffs
HP it already reads — so #188 is free to build sprite-level feedback on its own terms.

## The same bar shows the FUTURE ([#313](https://github.com/Phaazoid/Godoiosis/issues/313), BUILT 2026-08-16)

Law #2 says the queue never lies and Law #1 says there is no randomness, so a queued plan does not
*forecast* a unit's HP — it *is* what that HP will be. This draws it: while a plan is queued, every
unit it changes wears a readout with a **notch** at the predicted HP and the span between there and
now filled in. **Presentation only.** It computes no damage; if it ever needs to, that is the bug.
*(An open aim feeds it too since [#929](https://github.com/Phaazoid/Godoiosis/issues/929): the
hovered aim's whole plan, `game.aim_forecast`, stands in for the queued one.)*

*(The NOTCH was deleted by #314 below. Everything else in this section — who wears one, what the
alarm means, the hypo-not-`target_hp_after` rule — is unchanged; with one cube per point of HP,
colouring the exact cubes the plan takes says where it lands more precisely than a mark beside them,
so the notch became a second statement of one fact.)*

The rulings, all dev calls, all made before building:

- **A notch on ONE bar**, not a ghost twin beside it. Current and predicted are one fact about one
  unit, and a second bar over everybody the plan touches is exactly the crowding #229 deferred.
  *(The one-readout half is what survived #314; the notch itself did not.)*
- **Anyone the plan CHANGES** — which reaches enemies your own attack will hit, allies caught in
  splash, and anyone a derived counter strikes, which is most of the value; and it reaches nobody
  the plan leaves alone, with no second rule to maintain. *(Spelled "predicted HP differs from
  current" until #354 below, which is where that spelling failed.)*
- **The alarm is the NAMED RUNGS ONLY** — predicted DOWNED, KILLED or CRISIS. "Too low" as a
  fraction would have been a new game rule needing a home and a justified number; the ladder
  already names the outcomes worth flinching at.
- **3D only, declared** rather than drifted — the flat view has no health readout of any kind to
  diverge from, which is #229's gap and not a new one.

Three things that generalise past this ticket:

1. **The plan-level number is the HYPO, not an outcome's `target_hp_after`.** That field is per HIT;
   a unit struck twice has two of them and neither is what the pass leaves behind.
   `PlanResolver.projected_hp` / `projected_lifecycle` — kept alive on the plan by #124 for exactly
   this class of question — is the whole-pass answer, and it covers derived counters for free.
2. **The display clamp is a SEAM, and it had one user before this.** The threaded HP goes negative
   on a fatal hit; the queue panel had been clamping that to 1-for-a-down and 0-for-a-kill inline.
   A second spelling over the unit's head is Law #2 broken at the point it is being rendered, so the
   ladder moved to `LethalityRules.displayed_hp` and both surfaces read it. It **mirrors execution**
   (`_go_downed` clings at exactly 1) — which this ticket also read as a free teardown, *"the readout
   puts itself away"*, and #354 below is that claim being wrong.
3. **A pulse must not become a second writer of the thing it pulses.** The existing rule is that a
   live pulse OWNS `sprite.modulate`; a 3D readout has no modulate, its colour is a material. So
   `Pulse` now takes the PROPERTY name (the cadence is the one thing every "look at this" cue must
   agree on) and the bar exposes a colour property the tween drives, leaving its own `_paint` the
   single writer of albedo. The redraw had to become value-diffed for the same reason — an
   unguarded rebuild repainted over the tween sixty times a second.

**"No prediction during an AI turn" is what this ticket claimed, and it is FALSE — measured
2026-08-18 while building #354.** The reasoning was that `resolved_plan_for` guards on squad
identity so an AI squad's resolve never matches the player's active squad; but `active_squad` is set
by `SquadManager.queue_action`, which Law #3 makes the AI's own door, and `execute_orders` resolves
for whatever squad it is running. So both sides name the AI squad and they match: an enemy order
puts a doomed bar over the player unit it is about to hit. Whether that is a leak or a *feature* (it
lands during `Pacing.AI_PLAN_READ`, the beat that exists so a drawn AI plan can be read) was filed
as [#362](https://github.com/Phaazoid/Godoiosis/issues/362) and **RULED A FEATURE on 2026-09-16**:
the dev wants *more* enemy intent shown *earlier*, which is [#710](https://github.com/Phaazoid/Godoiosis/issues/710)
(see *What the enemy COULD do* below).

Successor filed the same day and **BUILT 2026-08-19**: [#350](https://github.com/Phaazoid/Godoiosis/issues/350)
— a player toggle pinning **every** bar on, which was one more disjunct in this same visibility
expression and then almost entirely a question of where a player setting lives. See *Every bar, if
the player says so* below. Note also that the predicted-down alarm is a **pulse**, so it joins
[#217](https://github.com/Phaazoid/Godoiosis/issues/217)'s photosensitivity registry — a registry
whose first member (fire) shipped, and which since #350 has a home (`PlayerSettings`) and a page.

## The readout belongs to the PLAN, not to the board ([#354](https://github.com/Phaazoid/Godoiosis/issues/354), FIXED 2026-08-18)

#313's readout was gated on *predicted HP differs from current*, and that one comparison was
answering three questions at once. Two of its answers were wrong, and the dev found the loud one in
play: **bars winked out one at a time, each at the exact moment of impact.** Nothing re-resolves
during a pass, so the prediction stays frozen while live HP drains to meet it — and the instant a
unit's hit lands the two numbers agree and *its* bar switches off, at the single moment the bar is
most worth looking at. The quiet one was the same collision standing still: a unit at exactly 1 HP
that the plan fells has a predicted HP of 1 (the display clamp mirrors `_go_downed`'s cling), so it
never wore a bar at all and never raised the felling alarm.

**Dev call: through the end of the resolution PASS**, not the mission — every bar that was up when
Execute was pressed stays up until the whole exchange finishes, then they drop together. The
mission-long reading would have been [#350](https://github.com/Phaazoid/Godoiosis/issues/350)
arriving as a default rather than a toggle, inheriting its unanswered crowding problem.

- **Membership is a question about the PLAN, so it is asked of the plan.** `PlanResolver.plan_changes`
  compares the hypo's end state to the hypo's *own* baseline — `_Hypo.start_hp` was already threaded,
  and `start_lifecycle`/`start_in_crisis` join it — so the answer is settled when the plan is and
  cannot go false as execution applies the very damage it predicted. No latch, no new owner, no
  "the pass is over" event to fire.
- **Only the FILL tracks the board.** A bar now drains down to its notch as the hit lands, instead of
  vanishing at impact. Membership, notch, span and alarm are all the plan's. *(Since #314 the fill is
  a count of standing cubes and the notch is gone; the split it names is unchanged — what the unit
  HAS tracks the board, everything the prediction says belongs to the plan.)*
- **Nothing new dismisses them**, because `OrderExecutor._end_squad_turn` already did: it is the one
  terminal state of a pass and it always empties the queue, which nulls `active_squad` and takes the
  previewed plan with it. That covers the AI concede (same call) and a mission ending mid-pass
  (`MissionController.check()` is not awaited, so the end-of-turn still runs in the same frame).

Two things that generalise past this ticket:

1. **A display CLAMP can never also be a membership test.** `displayed_hp` exists to flatten a
   sentenced unit's number onto what execution will really leave it at — which is exactly the
   information a "did anything change?" question needs, destroyed. Ask the raw threaded value.
2. **The previewed plan and the last resolve are different questions while a pass is running.** A
   kill mid-pass fired `unit_died` → `game._on_unit_died` → `refresh_action_queue` → `resolve_plan`,
   re-resolving a queue whose earlier attacks had already landed. `OrderExecutor.executing_plan` is
   the plan being played out, and `game.previewed_plan` (battle3d's until #1430) prefers it. *(This paragraph used to end
   by calling that re-resolve a live Law #2 break in EXECUTION as well. It was not — see the next
   section, which closed the re-resolve at its source. The preference stays as belt-and-braces.)*

## A running pass owns its plan ([#361](https://github.com/Phaazoid/Godoiosis/issues/361), FIXED 2026-08-21)

`game.refresh_action_queue` now refuses to re-derive while `order_executor.executing_plan` is
non-null. The gate sits at that shared entry point rather than at the death handler because
**thirteen callers ask that one function the same question**, and `_on_unit_died` is merely today's
loudest; one gate covers the rows, `_preview_plan_effects`' shove and deposit overlays,
`validate_squad_plan`'s `is_valid` writes, `SquadManager._last_resolved_plan`, and
`GuardAction.resolved_spent`. A null squad still clears the panel — *"there is no squad to show"* is
a different question, and a mission ending mid-pass must empty it.

Three things generalise:

1. **The ticket's own diagnosis was wrong, and re-deriving it from the code is what found the real
   shape.** #361 was filed claiming the re-resolve overwrote `AttackAction.resolved` on attacks that
   had not run yet. It never could: `resolve_plan` builds fresh `AttackAction`s every call (victims
   are derived, never stored — the #15 rule) and `execute_orders` iterates a plan it captured in a
   local, so the phantom and the pass share no objects. Damage always landed as previewed. Read the
   code, not the issue text — including the issue's own account of the cause.
2. **It was the READOUT, which inverts #354's parting line.** That ticket said the presentation seam
   could not fix a value execution was reading; in fact execution read nothing, and presentation was
   exactly where this lived. #354 fixed only the health-bar half; the queue rows and the board
   overlays were still being rebuilt from the phantom, mid-pass, in front of the player.
3. **"Cosmetic by accident" is not a settled boundary.** Nothing read the re-resolve's output during
   a pass *yet* — but `GuardAction.resolved_spent` is a stored, still-pending order the resolver
   rewrites, i.e. the door already standing open. The next reader of `_last_resolved_plan` or of a
   stored order during a pass would have inherited a real damage bug for free.

The regression law (`tests/law/test_no_reresolve_mid_pass.gd`) runs a real pass with the kill in the
**middle** of the queue — a kill in slot one leaves no already-landed damage to double-count, so the
phantom comes out numerically identical and the case is blind to its own bug. Falsified two ways:
deleting the gate reds the row assertion with the double-count printed, and *moving the gate below
the resolve* — paint suppressed, re-derivation still running — leaves the rows correct and is caught
only by the stored-plan assertion. The second mutant is the one worth copying: **a gate that
suppresses an EFFECT is not a gate that suppresses the CAUSE, and only a mutant that moves the gate
can tell the two apart.**

## A board swap ends the pass in flight ([#661](https://github.com/Phaazoid/Godoiosis/issues/661), FIXED 2026-10-08)

#361's gate made `executing_plan` load-bearing, and #661 is what that costs when a pass never ends. F2 (or
any load) during a walk frees the walker, so the pass suspended on its walk never resumes, never reaches
`executing_plan = null`, and every reader of it treats the NEXT board as mid-pass for good: the queue
panel refuses to re-derive, the danger field never resolves your plan, the 3D readouts are fed a dead plan.

Two halves, because a suspended pass ends one of two ways:

1. **It never resumes** (it waits on a freed unit's tween). `ScenarioManager.clear_board` calls
   `OrderExecutor.abandon_pass()`, which releases what the pass's own end releases: `executing_plan`,
   `effect_pass_hits` (`effect_pass_subjects` until #1428), `_downed_pending`. The rule is #602's: enumerate the paths that END a pass.
   The walk's leader-handover hold is the one exception ([#1358](https://github.com/Phaazoid/Godoiosis/issues/1358)):
   `SquadManager.clear_all_squads` DROPS it with the squads, because releasing it judges reach and would
   eject members on the board being torn down.
2. **It resumes on the new board** (a beat's timer, a pan). `ScenarioManager.board_generation` is the one
   answer to *is the board I started on still standing*, bumped first in `clear_board`; every coroutine
   that awaits across a pass or a turn (`OrderExecutor`'s phases, `apply_end_of_turn_tiles`,
   `AIController.take_faction_turn`, `game.end_turn`, `game.start_faction_turn`) takes it on entry and
   stops after an await that moved it. Without this an interrupted AI turn would go on to `end_turn` the
   board that replaced it.

#723 already greys Restart, Save and Load in the pause menu while a pass runs, so the doors left were F2
and Mission Select after Return to Title. `tests/flow/test_board_swap_mid_pass.gd` pins both halves on a
real walk, the one suspension a headless run keeps; its resume cases move the generation by hand, because
a real swap frees the walker and a pass waiting on a freed unit never resumes.

## The bar runs on to the END OF TURN ([#1428](https://github.com/Phaazoid/Godoiosis/issues/1428), BUILT 2026-10-23)

Fire's burn, and since #1331 steam's scald, land when a unit's own side's turn ends. The queue's
END OF TURN section said so; the bar did not, so a unit standing in fire looked full until the pass
took the cubes. **Nothing lied, it was silent:** the rows the queue showed were exact, but they exist
only while a plan is previewed, and they speak only for the units that plan reaches (#1353). A unit
idling in old fire, or whose squad had already executed, had no row anywhere.

The rulings, dev calls made before building:

- **The whole side whose turn is ending**, queued or not. The units the previewed plan speaks for use
  its rows; everyone else uses the rows End Turn will actually run. An enemy in fire shows nothing on
  your turn: its burn lands at the end of its own turn, after it has moved, so a bar would be a claim
  about what the enemy decides (the intent readout #1069 retired).
- **The same amber as a queued hit.** *"Damage reads as damage, no matter the source. Keeps things
  cleaner."* One span, from where the bar stands now to where the end of the turn leaves it. A
  separate end-of-turn colour was modelled and turned down; `UnitHealthBar` is untouched.

How it is built, and the parts that generalise:

- **`TurnBoundary.forecast` is the one composition the bars read.** It takes the plan's rows for every
  unit in `ResolvedPlan.end_of_turn_subjects` and `TurnBoundary.tile_hits` (live) for the rest of the
  side. That is two derivations of one composition, declared: the plan answers for the units it
  spoke for, row or no row (a member who walks out of the fire is answered "nothing", which is not
  the same as never asked), and the live board answers for the others, since nothing the plan does
  reaches them. The queue still lists the plan's rows alone.
- **The bar computes nothing.** `TileHitAction.shown_hp_after` reads the unit's last row that reads
  HP. The rows are threaded from where the plan leaves the unit, so that number already carries the
  plan's hits. `ResolvedOutcome.displayed_hp_after` is the one spelling the queue row, the AI's intent
  and the bar all print. A soak alone moves no number, so rain alone raises no bar. The alarm is
  either moment's rung (`TileHitAction.names_a_rung`).
- **While the end-of-turn pass plays, the bars hold the list it is walking** (`effect_pass_hits`),
  which is #354's rule one phase along: re-read live once a burn lands, a unit still standing in the
  fire would show a second burn. For the same reason `game.previewed_plan` answers null during that
  pass. Orders still queued at End Turn are shed at the hand-off and never run, and until this their
  damage stayed on the bars through the pass. `game.next_round_board` reads the same answer, so Alt's
  outline and #1430's red tether also stop folding in those orders' deposits while the pass plays.
- **A body this plan rescues is one it speaks for**, even from another squad (a downed unit always
  lies in a solo squad). An ordinary rescue threads nothing into the hypo, so before this the body
  got no row, and the bar's live fallback would have shown it dying in a fire the rescue stands it
  up in. The queue gains that row too.

What it does not do: a move only previews once it is queued (the hover preview never resolved into
the plan, for the queue either), and a forecast is only as good as the next squad's silence: another
squad acting first changes it, and the bars follow the moment that squad queues.

## Every bar, if the player says so ([#350](https://github.com/Phaazoid/Godoiosis/issues/350), BUILT 2026-08-19)

The third reason a readout is up, and the only one that is a **preference** rather than a
derivation: the player asked for all of them. #229 was hover, #313 was the plan; this is *show me
the board at a glance*, and the dev asked for it at #313's merge.

The model half is one more disjunct in the same expression — today `hovered or foretold or marked or
preferred` — with no new per-unit state and nothing computed. **What made it a ticket is that the
toggle had nowhere to live**, which is the part worth keeping. (`preferred` was the bare `always_on`
bool until #418 made the preference three-valued; the expression's shape is unchanged.)

`marked` is the fourth, added by [#534](https://github.com/Phaazoid/Godoiosis/issues/534): the
end-of-turn effect pass raises a readout over everyone it is about to burn. It is the *same* reason
as `foretold` — something is about to happen to this unit — reached from the other direction, since
that phase has no `ResolvedPlan` to be read out of and must not fake one. It matters because it is
the phase's whole point: `_settle_health_change` skips a hidden bar, so with the preference off the
pass panned to a unit, damaged it, and showed **nothing at all** — not even the cubes. *(Since
[#1428](https://github.com/Phaazoid/Godoiosis/issues/1428) the pass publishes its ROWS,
`OrderExecutor.effect_pass_hits`, and `marked` is read off them; see* The bar runs on to the END OF
TURN *below.)*

The rulings, all dev calls, all made before building:

- **It gets a SETTINGS SCREEN, not a keybind and not a checkbox bolted to the pause card.**
  `presentation-effects.md` had already ruled that a settings surface, once it exists, *drives*
  #217's photosensitivity switch rather than a second one growing beside it — so the choice was
  build the surface or build the second switch. `SettingsScreen` is `GlossaryScreen`'s shape exactly
  (a `ModalCard`, reachable from the pause menu **and** the title screen, because a preference set
  before the first mission is one nobody has to pause to find).
- **The page is a PROJECTION of `PlayerSettings.DEFS`**, so it never learns a setting's name. That
  is the whole point of paying for a table with one row in it: #217 is a store edit, not UI work.
  **Its descriptions are HOVER TEXT as of 2026-09-02** (dev: the page was getting crowded) — the
  projection is unchanged, `desc` is still the one place the words live, only where they draw moved.
  Two mechanics carry it and either one ships a half-working page: the text goes on **every control
  the row built** (a Button has `mouse_filter` STOP, so Godot asks IT and never walks up), and a
  **`Label` must be given `MOUSE_FILTER_STOP`** or it is never asked at all — which would leave every
  choice row's title silently bare while the toggle rows looked fine. The trade is stated rather than
  hidden: a player who does not hover now reads nothing, which is ordinary for an options page but is
  the reason a row whose text is load-bearing would want to stay visible.
  A test pins "every declared setting gets a row" so the property cannot quietly lapse.
- **Persisted, not session-scoped.** `user://settings.cfg` via `ConfigFile`, keyed by the enum
  member's NAME — `Experiments`'s shape, minus its cull-the-flags doctrine, because a setting is a
  promise to the player rather than an experiment. A static class, not an autoload; this project
  has none, and `Stats` / `Elemental` / `Experiments` are all class-level statics. **Only a value
  that differs from the default is written** ([#648](https://github.com/Phaazoid/Godoiosis/issues/648),
  2026-10-09): putting a row back to its default erases the key, so a player who wandered across a
  choice strip and back still follows the next default the dev ships.
- **The preference governs the HOVER reason only.** A bar that is up because a queued
  plan is about to change that unit stays up either way. Law #2 says the queue never lies, and #354
  had just finished ruling that a prediction survives to the end of its pass; a preference that can
  hide what the queue is promising would undo both. The quietest setting is #229's behaviour, not
  "no readouts". (Two states at #350; three since #418 below, which did not touch this clause.)
- **Bars only; the digits stay a hover reward.** Reused rather than re-decided — `ghost_shows_number`
  had already answered this one level down for prediction bars, so the knob simply **widened**
  (renamed `unhovered_shows_number`, since the question is *how crowded may this volume get* and
  that does not change with why a bar happens to be up). One knob, not one per reason.
  **It stopped being a knob in [#394](https://github.com/Phaazoid/Godoiosis/issues/394) (2026-09-01)**
  and became `PlayerSettings.UNHOVERED_BAR_NUMBERS` — the dev and the player were setting it on the
  same axis, so per #422's ruling it has one store. The Game tab still shows it, as a control that
  writes the real preference; what the dev's Save writes there is the `DEFS` default, i.e. what a
  player who never opens the options page gets.

Two things that generalise past this ticket:

1. **A global static read is a hermeticity hazard in the SUITE, not just in the game.**
   `PlayerSettings.is_on` fell through to `user://settings.cfg`, so any suite asserting *which*
   units wear a bar silently read the developer's own saved preference and redded on a machine
   where the toggle was on. The per-suite answer — `reset_for_test()` in `before_test`, which both
   bar suites took — was never *enforceable*, and the bill arrived at
   [#449](https://github.com/Phaazoid/Godoiosis/issues/449): **22 suites instantiate the real board
   and none of them called it.** The rule is structural now — **a headless process honours nobody's
   preferences**, so the store is born with persistence off and the suite reads DEFAULTS, the same
   spelling of *nobody is watching* that `Pacing.beat` uses. Any future store with a disk fallback
   owes the same seam on the same day it is written; `reset_for_test()` keeps its other job, wiping
   a value a suite SET, because `_state` is a static that outlives a case.
2. **The gate is ONE named expression, deliberately.** [#357](https://github.com/Phaazoid/Godoiosis/issues/357)'s
   state-icon row rides it rather than growing its own, so a second visibility rule in `UnitMirror`
   is the bug — the ticket said so before it was built, and what shipped is stronger than the
   ticket asked: the icons hang off the bar, so there is no second rule to keep in step.

**Still open, and named rather than fixed: `render_priority` is a GLOBAL sort key in the alpha
queue, not a per-bar one.** Each `UnitHealthBar` claims `UNIT_HUD_RENDER_PRIORITY + 0..+6` for its
five coplanar quads and its two labels (the HP digits and, since #322, the rescue clock — both at
+6, since neither can overlap the other), so two bars that overlap on screen interleave **by layer rather
than by distance** — a far bar's notch and digits draw over a near bar's outline. #245 already
proved priority beats depth here (a flame at priority 0 sat under a `Layer.TERRAIN` overlay at 2 and
read as erased). It could not show while at most one bar was up; at always-on it can, and a bar is
`bar_width_texels` 26 ÷ 16 px-per-cell = **1.63 cells wide**, so two units on *adjacent* cells
overlap before any camera pitch is considered. The fix, when the dev's eye says it is needed, is to
collapse the quads into one mesh at one priority (vertex colours) so bars sort by depth against each
other. **#314 did most of that for a different reason and the note is now PART-STALE: the gauge is a
grid of opaque cubes, which write depth and therefore sort against each other by distance the way
solid objects should — the coplanar-quad ladder they used to need is gone. What still rides
`render_priority` is the two labels in front, so a far readout's DIGITS can still draw over a near
one's cubes; the cubes themselves cannot. (Round 4 deleted the backing quad, which was the last
thing on that ladder besides the text.) The width figure above is also
superseded — the grid is 41 texels ÷ 32 px-per-cell = 1.28 cells at 20 max HP, and it scales with the
unit's max HP rather than being fixed.** *(4-texel cubes shipped the same day (`38dde3c2`), so a row
is 31 texels, about 0.97 cells.)* Deliberately not built: that ticket was the toggle, and
whether the crowding actually reads
badly is a question only play answers.

**3D only, inherited** — the flat view still has no health readout of any kind to toggle, which is
#229's gap under [#292](https://github.com/Phaazoid/Godoiosis/issues/292) and not a new one.

### ...and a third value: DAMAGED ONLY ([#418](https://github.com/Phaazoid/Godoiosis/issues/418), BUILT 2026-08-28)

The player picks between three now — **under the cursor** (#229, still the shipped default),
**damaged units**, **every unit** (#350). Nothing about what a player who never opens settings sees
has changed.

The model half is what the section above promised it would be: **one more value of the same
preference, not a second visibility rule.** `_sync_bar`'s gate is still `hovered or foretold or
marked or preferred` — four disjuncts, one named expression — and only the last one moved, from a
bool to a three-valued read. #357's icon row therefore rides the new mode with nothing to keep in
step, exactly as the ruling above intended.

The rulings, all dev calls, all made before building:

- **DAMAGED is HP BELOW MAX, full stop.** The alternative on the table was "anything to report" —
  HP loss *or* a held element state — because #357's row rides the bar's gate, so a full-HP unit
  that is SOAKED wears no icons in this mode until you hover it. Reachable (heal a burned unit to
  full and it keeps the state), and ruled acceptable: the mode's job is to thin the board out.
- ~~**A body needs no clause of its own.**~~ `_go_downed` clings the unit at 1 HP, so it was damaged
  by the ordinary rule and #322's DOWNED glyph and rescue clock stayed up — the lifecycle term the
  obvious reading of "damaged" would have added was genuinely unnecessary. **REVERSED by
  [#1002](https://github.com/Phaazoid/Godoiosis/issues/1002) (2026-09-17), and the DAMAGED ruling
  above is untouched:** a heal on a body raises real HP now, so a body healed to full stopped
  qualifying and took its own glyph off the board with it. The ruling's stated ground was that a
  body already qualifies; that ground is gone, so `UnitMirror` asks `is_downed()` beside the HP
  compare. A worked example of a justification going stale while the rule it defends stays right —
  the term was added where the reason was, not where the ruling was.
- **`foretold` is untouched, and gets its own case under the new mode.** The clause the ticket said
  it may not touch. It has its own test rather than resting on the always-on cases, which cannot
  see it: with EVERY set, every bar is up for the preference anyway.
- **No cfg migration.** `ALWAYS_SHOW_HEALTH` became `HEALTH_BARS`, so a saved "always on" resets to
  hovered-only once. That is this store's already-declared behaviour — a deleted member leaves a
  dead cfg key — and the project bans legacy shims. Named because a play-check runs under the dev's
  own `settings.cfg`.

**The real cost was the settings TABLE, and it is paid once.** `DEFS` described booleans and
`SettingsScreen` is a pure projection of it, so this is the first non-checkbox row the page has ever
had. What landed:

- **A row's KIND is derived from the table, not stated in a second field** — a row with `options` is
  a choice. `is_choice` asks that question and there is nothing to keep in step.
- **A generic core with typed façades**: `value_of` / `set_value` / `default_value` are what a
  caller walking `DEFS` uses (`board_fingerprint` is the one such caller; *the Game tab's setting
  rows now read and write through them too, `GameKnobs.read_class` / `write_class` and `GameTool`*), and `is_on`/`set_on` plus
  `choice_of`/`set_choice` sit over them for callers that know their row's kind. `default_of` folded
  into `default_value`. The five production `is_on` readers are untouched.
- **The projection property survives**, which is the whole reason (a) was chosen over two bools: the
  page learns that a row is a toggle or a choice, never *which setting* it is looking at. The test
  that pins "every declared setting gets a row" asks about both kinds — narrowing it to the toggles
  would have retired the property for exactly the rows that needed it.
- **`PlayerSettings.HealthBars`'s values ARE the option indices** — a declared duplicate per Law #4,
  with the enum authoritative and a test holding the two in step. Nothing else could notice them
  drifting: a list one label short leaves EVERY unpickable, silently, with the strip looking right.
- **An out-of-range cfg value falls back to the default.** The cfg is a text file the player can
  open, so an index past the options list is reachable *input*, not a bug.

**The widget is a SEGMENTED STRIP, and an `OptionButton` was structurally out.** A dropdown opens an
embedded `PopupMenu`, and `CLAUDE.md`'s SubViewport gotcha (2) records that those do not dismiss on
outside-click inside `GameView` — the #26 reason the action menu has been Control-based ever since
and "must not go back to a `Popup`". `ReportForm._build_kind_row` is the same shape already
shipped, and its own comment states the other half of the reason: every choice is readable, and
which one is picked is readable, without a click. Three toggle `Button`s in one `ButtonGroup`, so
"two modes chosen at once" is unrepresentable rather than merely avoided.

### ...and the ZOOM overrides all of it (2026-08-28)

Found in play once the three modes shipped: **a zoomed clash read one-sided.** Under the shipped
hovered-only default the TARGET already wore a bar — `foretold` names everyone the plan changes, and
#354 keeps it up to the end of the pass — while the ATTACKER wore nothing unless it was countered.
The dev's rule: *"healthbars should always be on in the battle zoom, no matter the settings."*

**An OVERRIDE of which mode is in force, NOT a fifth reason to be up.** `bars` reads `EVERY` while a
fight plays, and the gate below it is untouched — still `hovered or foretold or marked or preferred`,
four disjuncts, so #357's icon row keeps riding it with nothing to keep in step. A fifth disjunct
would have claimed the zoom is *its own reason a bar is shown*, which is a weaker and different
statement: what was asked for is that the preference stops applying for the duration.

**The signal is a PASS-level twin of `beat_profile`** — `CameraController.playback_cinematic`,
published by `execute_orders` right after it claims the camera, cleared on both edges by
`set_playback_locked` beside the line, span and weight. **Its lifetime being structural is the whole
design**: "the pass ended" and "this is false" are the same event, so no reader needs a second fact
to know when to stop.

**Why not just read `beat_profile`, which already says CINEMATIC?** Two reasons, both measured, and
each alone is fatal:

- It is **held, not cleared** — its own note says *"between passes the last beat's profile stands"* —
  so a readout gated on it says CINEMATIC for ever after the first clash and never puts the bars away.
- It **toggles within a pass by design**: an action that named no beat publishes `BOARD`, deliberately,
  so the camera sway does not ride in from the previous beat. Bars keyed to it would blink several
  times inside one fight, even with the zoom on ALWAYS.

The mirror in `battle3d._mirror_camera` therefore sits **above** that function's early return, where
`beat_profile`'s own copy sits below it. Below the return the poll simply stops when the lock
releases, which is the same staleness one layer along.

**WHICH passes: `_shows_a_fight`** — cinematic AND a non-empty sheet — extracted from
`_stage_the_fight` rather than written twice, since the tear-out was already asking exactly this pair.
The `cells` half is load-bearing under ALWAYS, where *every* beat is cinematic: an empty sheet means
no main actions, so a pass of nothing but walking is not a fight and forces nothing.

**The crowding note above is why this was asked for**, and it stays open: "damaged only" thins the
board out, which is a *workaround* for overlapping bars as much as a preference. Collapsing the
remaining labels onto one priority is still the fix if the dev's eye says it is needed.

**What the row EXPOSED, found in play the same day: the settings card had no ceiling.** The choice
row is taller than the checkbox it replaced, which pushed the page past the 1280×720 viewport and
left Close off the bottom edge — and since the card swallowed Esc, opening settings locked the game.
Neither half was new: the card was one row from overflowing before #418, and `PauseMenu` and
`GlossaryScreen` ate Esc exactly the same way. Both are fixed at the scaffold — see `CLAUDE.md`'s
`ModalCard` entry for the cancel mechanism and the bound-your-own-body rule.

Two things worth carrying out of it. **A card that fits by showing NOTHING satisfies "the exit is on
screen"** — the first version of the regression case passed against a body collapsed to zero height,
and only a mutant found it; the case now asserts the body is real as well as the exit reachable.
And **the existing round-trip case pressed Close by calling it**, so it stayed green against a button
at y=2145 on a 720-tall screen — #131's *a button nobody can press*, one level up: a test that
reaches a control by reference cannot tell you a player could have reached it.

## Health is a grid of CUBES that fall away ([#314](https://github.com/Phaazoid/Godoiosis/issues/314), BUILT 2026-08-22)

Dev idea from #229's own feel-check: *"In fire emblem, health bars are denoted by a green bar with
individual ticks in it per unit of health, that visually drain. That would be cool to do with 3D
blocks, that visually fall away, explosively."* This replaces #229's bar outright — one cube per
point of HP, and losing HP knocks the cubes that were standing out of the grid.

**Why counting beats estimating HERE.** A continuous bar communicates *roughly how hurt*, which is
the right readout for a game where the next hit's damage is a distribution. Law #1 says there is no
randomness and Law #2 says the queue never lies, so this game's player wants *exactly how many
points stand between this unit and the next rung* — and a cube per point answers that at a glance.
It is the readout the ruleset actually earns.

The rulings, all dev calls, all made in a grill session before building:

- **A cube is 5 texels INCLUDING a 1-texel black cage, ten to a row.** *(Shipped at 4, the cage
  still 1, since `38dde3c2` (2026-08-22); both are Game-tab rows.)* Ten is what makes it a glance
  rather than a count — one full row plus four reads as 14 without counting. Rows grow upward, the
  BOTTOM row fills first, so losses show along the top where a cube has clearance to leave.
- **The cage is where the 3D read comes from, not lighting.** Dev's words: *"each edge of the cube
  should be black, corner to corner. I'm thinking little green squares, with black outlines."* It is
  a generated texture — black frame, white centre — on all six faces, tinted per role through
  `albedo_color`, which is #325's ring-outline trick reused: black survives the tint and white takes
  it, so one texture serves green, red and amber alike. **Lighting was ruled out rather than
  forgotten**: #229 already established this display must be fog- and light-immune, so a lit gauge
  would change with the time-of-day preset and wash exactly as its first pass did.
- **A lost cube is RECESSED and RED, not gone.** Every socket keeps a cube, so max HP stays readable
  from the grid's shape, and the dent is a second cue beside the colour — which is what makes the
  readout survive distance, peripheral vision, and the green-against-red pair. *(Rounds 3–4 moved the
  dent from depth to SHRINK — see below — and the "full rectangle" half was always the backing quad's
  doing rather than the grid's: a max HP that does not fill its last row is an L now.)*
- **#313's notch is DELETED.** Colouring the exact cubes the plan will take says where it lands more
  precisely than a mark beside them, so keeping both would state one fact twice (Law #4).
- **A socket the PLAN takes away is a see-through OUTLINE ([#1480](https://github.com/Phaazoid/Godoiosis/issues/1480)
  stage 5, 2026-10-25).** Dev: *"Mark the lost sockets. Rather than a new color, perhaps a see
  through outline."* When the plan strips a CON piece (a severed limb, or a chill, under a gated
  plate), max HP falls. The grid stays at the live max, because it says what the unit has NOW, and
  each socket at or past the planned max wears the cage with its core cut out (alpha scissor, so it
  stays in the opaque pass). It outranks doomed and fill, because the socket itself goes. The
  planned max is read off the plan's copy (`PlanResolver.state_of(unit, plan.hypo)`), and its tint
  is a knob (`UnitMirror.bar_lost_color`, *Predicted lost socket* on the Game tab), defaulting to the
  cage's black. A planned max ABOVE the live one is not drawn: no order can raise it yet (#113's
  payload). No shipped gear reaches this today.
- **Losing HP pops the cubes out, tumbling, with ONE bounce off the board.** Scatter is derived from
  the cube's index, never `randf()` — Law #1 is about gameplay so a random sparkle would not break
  it, but a deterministic fan costs nothing, keeps RNG out of presentation entirely, and lets a test
  assert where a cube went.
- **A heal RAISES cubes out of their dents rather than flying them in.** The socket is a restored
  cube's natural origin; an arriving cube would need an invented one.
- **A death detonates the whole remaining grid**, harder than an ordinary hit. *Going DOWN needs no
  special case* — `_go_downed` parks the unit at exactly 1 HP, so the ordinary diff bursts everything
  above 1 for free.
- **No readout, no burst.** Cubes are pieces of a thing you can see. Damage taken with nothing on
  screen is #188's gap, and it wants a shake on the SPRITE, which is visible either way.
- **The HP digits survive.** The cubes are the glance read and the digits the exact one — different
  speeds of reading, not a duplicate. It also keeps #322's rescue clock anchored to the size
  reference it takes from them.

Four things that generalise past this ticket:

1. **A TICKET'S OWN PREMISES ARE STALE-ABLE, and three of #314's were.** It asked for a shared damage
   EVENT with #188 — `UnitInstance.hp_changed` already existed, and the readout is told HP every
   frame anyway, so the mirror diffs what it already reads and no seam was built. It claimed the flat
   view's answer was in scope — the flat view has no over-unit health readout at all, which this doc
   had already declared. And it implied the falling cubes might not be seen — measured false: the
   plan a readout rides is live for the whole resolution pass on player *and* AI passes, so a unit
   taking a hit already wears one at default settings.
2. **A BASELINE THAT ONLY ADVANCES WHILE A DISPLAY IS UP GOES STALE.** `UnitMirror` tracks every
   unit's HP every frame, *before* the visibility gate — because a baseline refreshed only while a
   readout was up would read the entire hidden loss as damage taken this frame the moment the readout
   reappeared. The general form: **when a diff drives an effect that is gated, the diff and the gate
   are two different questions and must be evaluated in that order.**
3. **A POLL CANNOT SEE A DEATH.** `die()` emits and `queue_free()`s in the same frame and `reconcile`
   skips a unit already queued for deletion, so the mirror never observes HP at 0; and noticing the
   unit VANISH instead would fire on `clear_board`, which frees without dying. `unit_died` is
   therefore the one signal this deliberately poll-based node listens to, and the exception is
   structural rather than a preference. *(Since #480 the host also HANDS it each blow — see "When the
   cubes fly" below — for the same kind of reason: a poll sees one number fall and cannot say how much
   of it was the fall.)*
4. **A TEST'S PRECONDITION THAT IS NEVER ESTABLISHED IS NOT A PRECONDITION.** The baseline case
   (2 above) originally never let the readout be up *before* the damage, so `_last_hp` was never
   seeded and the `.get(id, current)` default silently stood in for it — the case passed against a
   mutant that froze the baseline behind the gate. Found by falsification, fixed by hovering first.
   The mutant that PASSES is the finding.

**3D only, inherited** — the flat view still has no health readout of any kind, which is #229's gap
under [#292](https://github.com/Phaazoid/Godoiosis/issues/292) and not a new one.

**Spun off:** per-attack burst character — a heavy blow scattering wide, a pierce punching through —
filed as [#469](https://github.com/Phaazoid/Godoiosis/issues/469), raised by the dev during the grill and deliberately out of scope here.

### Round 2 — the playtest (2026-08-22)

The dev played it and sent eight things. **Two were bugs I shipped, and both are worth keeping for
their shape rather than their fix.**

1. **The HP digits were invisible, and no knob could have rescued them.** The label was placed at the
   cube's CENTRE depth; a cube spans zero to a full block toward the camera, and the cubes are opaque
   and write depth — so the text sat *inside* a solid and was depth-rejected. **The general form: the
   moment a flat display gains DEPTH, every "just in front of it" offset in it becomes wrong, because
   the thing it was measured against stopped being a plane.** Pinned now as a relationship (the label
   clears the front face), not a value.
2. **The heal pop could not animate, because it borrowed the RECESS as its travel distance.** Two
   texels is a couple of screen pixels, and at a recess of 0 — a legal setting the dev was actively
   considering — the animation had exactly zero distance to cover, so it read as instant however long
   the time knob said. **An animation's amplitude must never be a knob that may legitimately be zero.**
   It has its own `hp_pop_lift_texels` now.

The six feel calls, each a dev ruling:

- **A killing hit throws the RED cubes too** — *"On a killing hit, even the red blocks should fly
  away."* So `burst` takes a colour per cube: one sweep, the standing ones leaving green and the lost
  ones red, rather than two bursts that would each restart the stagger.
- **A multi-cube burst MARCHES** — *"march through the bricks that blast out, from start to finish."*
  Each cube waits its turn, and a waiting cube **sits in its socket rather than hiding**, so the grid
  breaks apart in sequence with no gap running ahead of the cubes.
- ~~**Only the FRONT face wears the cage**~~ — **REVERSED BY ROUND 3, and the reversal is the more
  useful entry; see below.** The complaint was *"The top of the cubes blend in a little too easily,
  and look like another row. Tops should be all one solid color."* Taking the cage off five faces
  answered a bigger question than the one asked, and cost the cubes their read entirely.
- **The grid FACES THE CAMERA by default (dev, 2026-12-28: *"I like the way they are now"*).** This
  replaces his first ruling, that it is held in place: *"The health bars are 3D, they should not
  billboard towards the camera."* Held in place it sits on the board's own axes like the voxel props; `hp_grid_faces_camera` is the knob.
  Held, the cost is declared rather than fixed: orbit past one and it goes edge-on to a line, which is what
  keeping it in place *means*. *(The 2026-08-27 `tuning` commit
  (`ef3ef1e1`) flipped it from false to true, before the ruling. Held in place, the grid
  squares to the level's own viewing angle since [#562](https://github.com/Phaazoid/Godoiosis/issues/562).)*
- **The recess needed a second pass, and the reason generalises.** *"The recessed red doesn't
  actually look too great, it looks somewhat different than the image you built for me."* He was
  right and the diagram was the thing at fault: it drew a socket with a dark inner rim, which the
  geometry cannot produce — a cube pushed back is still a same-sized square head-on, because there is
  **no socket wall to see**. It now SHRINKS and DARKENS as well, so a lost cube pulls away from its
  neighbours' cages. **A mock-up can promise a read the geometry has no way to deliver; when the
  in-game version differs from the picture, suspect the picture.** *(Round 3 then took the depth out
  of the default entirely — it and holding the grid still are incompatible.)*
- **Spun off rather than chosen:** [#474](https://github.com/Phaazoid/Godoiosis/issues/474), three
  heal animations to try — the priest *shooting* the cubes in, cubes falling from the sky, cubes
  sprouting from the ground. The interim pop stays as the fallback. Its blocking design question is
  the same one #469 has: an arriving cube needs a SOURCE, and the readout deliberately knows only
  that HP moved.

### Round 3 — the cage comes back (2026-08-22)

*"We were only supposed to differentiate the tops of the cube from the rest of the bar — now they
don't look like cubes at all, just a green mass with black painted on."* He was describing round 2's
own fix, and the finding is about the SCOPE of a fix rather than about cubes:

**A fix scoped to ONE element is not made stronger by applying it to the whole class the element
belongs to — it becomes a different fix.** The ask was *tell the top apart from the front*; what
shipped was *take the cage off everything that is not the front*, which also removed the thing the
cage was for. The tell was available before the build: the complaint named the top and the fix named
five faces.

- **The cage is back on all six faces; the TOP is darkened instead** (his own suggestion). Per-face
  **vertex colours** carry it — with `vertex_color_use_as_albedo`, albedo is
  `albedo_color × texture × vertex colour`, so the black frame survives any shade (zero times
  anything is zero) and only the coloured core dims. One mesh and one material still; a second
  surface with its own material would double the draw calls on every cube of every grid. This also
  collapsed the grid and debris meshes back into one, which is what round 2's fork had split.
- **Not billboarding WINS over depth.** *"I think pushing them back and having the thing not
  billboard are incompatible, and having it not billboard is more important to me. I do like the
  slightly shrunken effect, though."* So the recess depth defaults to 0 and the shrink carries the
  empty socket alone. The knob stays — *"I'll have to play around with it"* — it just starts out of
  the way.
- **An accessor that collapses at a legal knob value is not one a test can lean on.** `block_is_proud`
  read DEPTH, so at a recess of 0 it answered true for every socket (it had no caller left and went
  in #1447). Anything asking *which sockets are full* reads the material now (`block_is_filled`).
- **The march starts at the TOP RIGHT** — *"The top right is the start of the healthbar… when we hit
  the second row, right side again."* Since the grid fills bottom-up and left-to-right, that is the
  burst order simply REVERSED, with no second rule to keep in step.

### Round 4 — there is no background (2026-08-22)

*"This is a 3D display, we don't need one at all, and my option slider can't get rid of it. It's just
a weird black rectangle floating in space."*

**The backing quad was a VESTIGE of the 2D bar, and its knob had stopped meaning what it said.**
`bar_outline_texels` was the flat bar's black border — a quad drawn slightly larger than it — and
#314 kept the quad, renamed it the plate, and gave it a second job (something for a lost cube to sink
into). At an outline of 0 that leaves the grid's exact bounding box in black, which is why the slider
could not remove it: **zero was never *off*, it was *no margin*.** Both are deleted.

- **A knob that survives the thing it names will be read as still meaning it.** The dev spent a round
  dragging a slider whose whole range was margin, on a rectangle he wanted gone. The general form:
  when a feature absorbs an older one's node, its knob needs re-justifying or retiring — inheriting
  it silently is how a dial ends up unable to say the thing its name promises.
- **The L is the honest shape.** Max HP is base ± the CON band, so 18 and 22 are real, and at ten per
  row that leaves a partial top row. The backing painted black behind the sockets that do not exist,
  which read as *lost* HP rather than as *absent* — a small lie, since lost HP is red. The grid now
  shows exactly the sockets a unit has.
- **The state-icon row measures off the GRID now**, not the deleted quad's edge — at the shipped
  outline of 0 those were the same place, which is why nothing moved.
- **The law pins the ABSENCE as a relationship** — no quad the readout draws sits behind the cubes'
  front plane — rather than as *there is no node called the plate*, which the next backing under
  another name would pass. It also subsumes round 3's z-fight case, since the fight needed something
  coplanar with a cube's back face and nothing is drawn there any more.

### Round 5 — a heal FILLS IN (2026-08-22)

*"Currently, heals pop in all at once, I think they should fill in in reverse order that they are
knocked out from attacks."* The order was already decided by round 3: the burst leaves **descending**,
so the **lowest** socket of a run is the last one knocked out — and reversing that makes it the first
one back. Ascending is also the order the grid fills, so a heal grows it exactly the way adding max
HP would, with no second convention to keep in step. **A cube comes back the way it left, backwards.**

- **One clock, N delays — not N tweens.** The pop's driven property was a 0→1 phase every rising cube
  read, so they shared one clock *by construction*. It is elapsed **seconds** now, tweened to a span
  that outlives the last cube's delay, and each socket subtracts its own. The ownership rule is
  unchanged (a redraw writes the target, never the clock), and killing a half-finished march is still
  one `kill()` rather than a hunt.
- **`hp_pop_stagger` is its own knob, not the burst's.** Both answer *how long until the next one*,
  but the burst's races a cube's whole **flight** while this one races a single **rise**, so the same
  number does not mean the same thing on the two. Its default is deliberately larger than the burst's
  for that reason: a stagger much smaller than the pop time leaves every cube mid-rise at once, which
  is one blob however slow you make it — the shipped `block_pop_time` of 0.54 is what made the
  simultaneous version so visible.
- **A SCHEDULE can be read without racing the clock that plays it.** The burst's twin case asks which
  *slot* launched first, because a slot IS its launch order; a healed cube never leaves its socket, so
  there is no such handle. Chasing the depths instead would have let two idle frames decide how far a
  tween had got. `pop_delay_of(index)` is public for exactly that, and it is the SAME derivation the
  animation runs on, so what the test reads cannot drift from what plays.
- **Declared consequence, not designed away:** staggering creates a state that did not exist before —
  a cube *waiting its turn*. It is GREEN while it waits, because the material comes from the HP
  numbers and was left alone. Holding it red would couple the colour seam to the animation seam and
  soften `filled_block_count()`, round 3's non-collapsing answer to *which sockets are full*, in the
  middle of a pop.

### When the cubes fly ([#480](https://github.com/Phaazoid/Godoiosis/issues/480), BUILT 2026-09-29)

*"Let's make it so that the health bar drop only occurs when an attack hits, or when the unit actually
hits the ground from falls, rather than mid swing."* The readout has no moment of its own — it bursts
on the first frame HP moves — so this is two retimings, and only one of them touches the rules' clock.

- **The payload lands at the lunge's PEAK.** `UnitVisuals.play_attack_lunge` returns when the OUT leg
  completes (a `lunge_peaked` signal off a tween callback between the two legs) while the return leg
  plays on; `AttackAction.execute` then emits `impact` and applies the payload there. The bodyguard's
  block lunge is the same function, so a guarded hit lands at the BLOCK's peak — consistent, and
  stated. Only *when* a resolved number lands moved (Law #2 intact). The headless executor
  (`play_session._apply_attack`, which calls the same state steps back to back since #46) has no
  animation and needed nothing.
- **A fall's cubes wait for the landing — in the READOUT only.** `ResolvedOutcome.fall_damage` is
  folded into `damage` and stays so: ONE `take_damage` at the hit, because splitting it would change
  the lethality ladder's overkill arithmetic and break preview == execution. What moved is the burst.
  `battle3d` hands `UnitMirror.hold_falls` every blow off `OrderExecutor.volley_struck`; it ARMS each
  struck unit's `fall_damage`, the unit's next HP drop HOLDS `min(armed, loss)` of it standing, and the
  hold ends on `movement.landing_falling`'s true→false edge (the touchdown), with the shove being over
  as the fail-safe. The readout draws HP plus the hold, and the cubes thrown are the difference in THAT
  between frames — so the hit's share leaves at the hit and the fall's at the landing, with one rule.
  The NUMBER is part of the readout and waits too: a hovered falling unit reads HP plus the fall until
  it touches down, while the 2D unit card reads live HP throughout.
- **The baseline and the hold are both written above the visibility gate** (#314's rule, unreopened):
  a hidden readout holds and lets go like a shown one, and simply throws nothing.
- **A LETHAL fall never holds.** The fall is folded into the one `take_damage`, so the unit dies AT
  THE HIT, before any hold exists, and `_on_unit_died` detonates the whole pre-hit grid there — the
  fall's cubes do not wait for the ground. A death while a hold stands (something else killing the
  unit mid-fall) would detonate the whole grid as well, held cubes included, since they are drawn
  filled.
- **The camera jolt stays at the hit.** It rides the live HP diff; the landing reports nothing of its
  own, since the blow was already reported once.
- **Declared edges.** A shove that falls at TWO breaks releases the whole fall at the FIRST touchdown
  (the outcome carries one fall number, and splitting it per edge would be a re-derivation). The
  water holds nothing: it takes no HP since #1657. A triggered shot landing on a volley member between the lead's
  blow and that member's own would spend the member's arm. The cube grid is 3D-only, so this is a
  declared [#292](https://github.com/Phaazoid/Godoiosis/issues/292) asymmetry.
- **Declared edge: a fall that DOWNS.** When hit plus fall reaches the unit's HP within the overkill
  ceiling, `take_damage` downs it AT THE HIT: the downed art and the DOWNED glyph arrive there, while
  the hold keeps up to `fall_damage` cubes (and the number) standing over the body until touchdown —
  the transient contradiction #322's glyph exists to prevent, for the length of the fall. The down
  also clamps the loss at HP−1, and `min(armed, loss)` then splits it FALL-FIRST: HP 8, a hit of 5 and
  a fall of 5 throw 2 cubes at the hit and 5 at the landing, although the hit alone took 5. Iron Will's
  cap skews the split the same way. Kept as built (the approved plan's `loss − held` read literally);
  skipping the hold when the hit downs the unit is an open fork for the dev.
- **What a headless suite can and cannot see.** The fall beat is instant headless and never raises
  `landing_falling`, so the real slide ends the hold at the fail-safe there; the touchdown case raises
  and lowers the flag itself inside a real slide and says so. The peak IS observable headless — the
  lunge is a real tween — so the payload case records the attacker's art offset at the instant HP moves.

## Two marker channels, one rule ([#346](https://github.com/Phaazoid/Godoiosis/issues/346))

The volume above finally has a rule about what may occupy it, and it came from measuring rather
than arguing. [#316](https://github.com/Phaazoid/Godoiosis/issues/316) made the target-pick GROUND
marker visible for the first time (it had pointed at an atlas coord the sheet never had), and Squad
Up then marked every candidate twice — a tile under the recruit and an `IconType.TARGET` billboard
over its head. Seeing both at once, the dev's call was that **the ground one reads better**.

- **Ground / tile = what this INTERACTION is about.** Transient, mode-scoped, cursor-driven:
  pickable candidates, reach, selection, the cells a thing would affect.
- **Above the head = what this UNIT IS.** Persistent, mode-independent: element states, downed /
  maimed, Crisis, and the hover health readout #229 already put there.

**Retired by this rule:** `IconType.TARGET`, whose only producer was `draw_create_squad` — the
target-pick ground marker is now the single answer to *which unit may I pick*. `CURSOR` and
`INVALID` went with it as never-produced leftovers. **`CROWN` and `SQUADMEMBER` were answered by
[#325](https://github.com/Phaazoid/Godoiosis/issues/325), and the dev's verdict after playing both
styles (2026-08-19) was a MIX rather than a winner:** membership is a per-squad coloured RING under
each member; leadership is the **original crown over the head**, unchanged from before the ticket,
including its timing — hover *any* squad member and that squad's leader wears it. The legacy green
squares lost outright and are **deleted**: no toggle, no second style, `SQUAD_MARKER_RINGS` gone.

The leader wears **both** — a ring because they are a member, the crown because they lead — and
that is the two-channel rule of this section working rather than an exception to it: the ring says
what this INTERACTION is about, the crown says what this UNIT is.

**The interim design — the crown as a badge on the health bar — is deleted, and why it lost is
worth keeping.** It read fine in isolation; what killed it is that it made leadership conditional
on a *different* marker's visibility. [#350](https://github.com/Phaazoid/Godoiosis/issues/350)
landed a day later and made the health bar a player preference that is **off by default**, so a
squad leader silently had no persistent 3D marker at all. Neither ticket was wrong on its own and
neither could see it; it appeared only in composition. **The rule that falls out: a marker answering
"what is this unit" must not ride another marker's visibility gate** — which is also the standing
caution for [#357](https://github.com/Phaazoid/Godoiosis/issues/357), whose state-icon row is
specified to ride exactly that gate. Riding it is a choice about defaults, not a free consolidation.

**Two things are now single-sourced by the deletion**, both Law #4 in miniature: `ICON_TEXTURES` is
the one answer to what a marker type LOOKS like (applied once at `setup`, so `_style_icon` only ever
decides tint and z — it used to assign textures too, a second place a marker's art came from), and
`OverlayMirror._icons` routes by TYPE rather than by mode (CROWN to the head channel, everything
else to the ground; *since [#414](https://github.com/Phaazoid/Godoiosis/issues/414) `GUARD_WARD`
rides its own `GUARD_ICONS` layer*). The per-type y-stagger went with the squares; since
[#1776](https://github.com/Phaazoid/Godoiosis/issues/1776) the finished tick shares the head channel and stands a step above
the crown.

**The premise this ticket was filed on was wrong, and the correction generalises.** #325's body
said `Layer.SQUAD` "already draws the squad's footprint" — measured false while planning: that
layer is the Squad Up / Join Squad *candidate bubble*, `SQUAD_RANGE` is the cohesion leash (both LINES since #1070: a dashed range stroke and tethers), and
the head-icon channel (`OverlayManager.icons_by_unit`) was the **only** membership marker in the
game. So the build RELOCATED that one channel rather than restyling a fill, and the icon
lifecycle never moved. Third instance of [#228](https://github.com/Phaazoid/Godoiosis/issues/228)'s
law — *an issue's own premises are stale-able; re-derive from the code before building.*
**The 2D/3D asymmetry the badge introduced is gone with it** — both views now draw the same head
crown, so there is nothing here for [#292](https://github.com/Phaazoid/Godoiosis/issues/292) to
carry.

**The ring became a STANDING marker behind a player setting (#423 slice 1, dev call 2026-08-21).**
Planning [#423](https://github.com/Phaazoid/Godoiosis/issues/423)'s form/dissolve/shatter animation
found that the thing it proposed to animate does not persist: `SQUADMEMBER` icons are produced only
by selection and hover paths and destroyed by `clear_selection_icons`, exactly as the sentence above
says — *the icon lifecycle never moved*. #325 relocated the ring from head to ground and left it a
**selection** marker wearing a membership meaning.

**That killed the half #423 called most valuable, and the reason generalises.** The ticket's best
argument was that the two *un-previewed* ejections are where feedback earns most. But
`OrderExecutor.execute_orders` clears the icon channel BEFORE the pass and both ejection sweeps run
after it, and the turn-start sweep fires when nothing is selected — so **at both settle points there
was no ring on screen to shatter.** A marker's visibility schedule is part of what it can express:
an interaction-scoped marker cannot carry an event that happens when no interaction is open, however
right the marker looks the rest of the time. Fifth instance of
[#228](https://github.com/Phaazoid/Godoiosis/issues/228)'s law.

So the animation waits *(#423 closed 2026-09-27: the shatter became the tether's break, which
Membership MOMENTS at the end of this file covers)*, and what shipped first is the lifecycle it needs:
`PlayerSettings.ALWAYS_SHOW_SQUAD_RINGS`, **off by default**, which keeps every multi-member squad's
rings up instead of only the squad being looked at. It is a toggle rather than a switchover on
purpose — the same play-both-then-decide shape #325 itself used, and the loser gets deleted.
`game.refresh_squad_rings` is the one sweep; it REBUILDS the channel rather than adding to it,
because `create_unit_icon` only ever adds and a squad shrinking back to one member has to lose its
rings. It is gated on having squadmates (`Unit.has_squad`'s question) and deliberately **not** on
`ring_hue`, which is dealt once at the first squadmate and never reset — that gate would leave a
lone leftover wearing a colour forever.

**A standing squad wears its rings AND its leader's crown** — the dev's ruling, 2026-08-21, taken on
[#449](https://github.com/Phaazoid/Godoiosis/issues/449). `draw_squad_unit_icons` is one answer to
*draw this squad's membership markup*, so the standing sweep raises the crown with the rings and it
does not come back down on the way out of a hover; the setting's own description names the crown for
that reason. **This is not the #325 law being broken.** That law is about a marker going MISSING —
the crown badge died because the health bar's preference could hide leadership entirely — and here
the OFF branch is exactly the pre-#435 behaviour, so no leader is ever left with no persistent
marker. What needed ruling was a branch nobody had decided, and which a test had quietly assumed the
other way: `test_overlay_mirror` asserted *"the crown clears on the way out"* as an unconditional
truth after #435 had made it conditional. **A setting that forks a marker's lifecycle forks the
tests that pin it**, and the branch left unpinned is the one that goes wrong silently.

**A CHANNEL THAT IS CLEARED WHOLE HAS TO BE REDRAWN WHOLE, and the per-squad redraw is where that
bit.** `OverlayManager.redraw_squad_unit_icons` clears every `CROWN`/`SQUADMEMBER` marker and then
draws the ONE squad it was handed — fine for a decade of selection-scoped markers, since the only
markers that should exist belong to the thing being selected. Standing rings are the first tenant of
that channel that has to survive somebody *else's* redraw, and `HoverPresenter` calls it on every
hover-move preview: so hovering one squad stripped every other squad's rings, which is the state the
board would have sat in for most of a feel-test. `standing_squads_source` (a Callable injected by
game, the `SquadManager.board_source` idiom) is what lets the redraw put the standing set back
without `OverlayManager` learning what a player setting is. *(Now `OverlayManager.standing_rings_drawer`,
which draws the standing set rather than returning its squads.)* The general form: **adding a persistent
tenant to a channel means auditing every writer that clears the channel, not just the ones that
draw the new thing.**

**It bit a SECOND time, at a different clear, and that one reached the dev.** `clear_selection_icons`
is called by `HoverPresenter._hover_idle` on **every hover change while nothing is selected** — bare
ground included — so the rings drew at load and the first mouse movement wiped them: *"I toggle them
on, go back into the level, and they are not on. I still have to hover to show them."* Every headless
case passed because none of them ever **moved the cursor**, which is the one thing a player does
constantly. The fix is the method's own name taken literally — it drops the SELECTION's markers, and
standing rings are not the selection's, so they go straight back up. `game.draw_standing_rings` is
now the single implementation of *what is on this channel with nothing selected*, called by that
clear and, through `OverlayManager.standing_rings_drawer`, by the per-squad redraw; the injected
Callable DRAWS rather than returning a squad list precisely so there is not one answer here and
another in `game`.

**The sharpened form: find the clears by grepping for them, not by imagining which ones matter.**
Both misses were writers that clear the channel for a reason unrelated to the new feature, and the
second was reachable by a mouse movement on a board with nothing selected — the most ordinary state

**A SENTINEL MUST NOT BE REACHABLE AS A DISPLAY VALUE ([#441](https://github.com/Phaazoid/Godoiosis/issues/441), 2026-08-21).**
The dev found solo units flashing a **white** ring between AI turns in Prolog. `Color.WHITE` is
`Squad.ring_hue`'s *undealt* sentinel — dealt only at a squad's first squadmate — so the instant it
rendered it was being read as a colour. Cause: `redraw_squad_unit_icons` drew a ring for every member
of whatever squad it was handed, and **two of its three callers had no membership gate**
(`_on_squad_has_no_actions`, `_on_unit_action_cancelled`; only `_repaint_squad_plan` checked). The
timing was the tell — `_end_squad_turn` drains the queue with `remove_action`, each firing
`action_cancelled` into the ungated redraw, which is exactly *"after one ends their move and another
starts theirs"*. **It predated the rings' standing lifecycle entirely** (verified byte-identical on
`main`), so #435 neither caused nor could have caught it.

The gate now lives in `draw_squad_unit_icons`, where the *meaning* is — a ring says "this unit is in
a squad with somebody", so a solo squad has nothing to say on the channel and every caller inherits
the answer. The crown rides the same gate: a solo unit leads nobody, which is the rule
`_on_squad_became_active` already applied to its own crown, so the two now agree.

**The question had three spellings and was one gate away from a fourth** — `Unit.has_squad()`,
`_repaint_squad_plan`'s `has_squadmates`, and #435's standing sweep each re-derived
`get_members().size() > 1`. It is now `Squad.has_squadmates()`, and all three route through it;
Law #4 says extend the existing answer rather than add another, and the *fourth* spelling is exactly
what a bug fix is tempted to write.
the game has.

**JOIN SQUAD PICKS WITH THE RINGS THEMSELVES ([#442](https://github.com/Phaazoid/Godoiosis/issues/442), 2026-08-21).**
Dev, on seeing the standing rings in play: *"when joining a squad, a target icon appears the units
that are joinable. However, with the squad rings, now we have two icons kinda representing the same
thing."* Entering the mode now draws each joinable squad's own rings and **pulses** them, and the
generic target-pick ground marker is suppressed **for this flow only**.

**This refines #346 rather than excepting it.** Ground markup still carries the interaction; what
changes is the *form* inside that channel when the thing being picked is a **squad**, because then
the squad's own ring already says what the pick marker repeats. The other three pick flows keep the
marker and are untouched — rescue and intimidate target a unit with no ring to collide with, and
Squad Up's candidates are solo units who by definition have none. Squad Up had already been through
this reduction: `draw_create_squad`'s comment records #346 deleting its TARGET icon as *"two markings
of one fact"*, and join-squad was the half left behind. *(The function and its comment are gone
since; see the retirement list above.)*

**Three things the build settled, each worth keeping.** The **hue is never the undealt sentinel
here** — `can_join_squad` ends in `squad.leader.has_squad()`, so a joinable squad always has
squadmates and therefore a dealt colour, which is why #441's `Color.WHITE` trap cannot reach this
flow. **The ring pulses and the crown does not**: principle 2's motif rule, and #346's channel split
in miniature — the ring is what the interaction is about, the crown is what the unit is. And
**suppressing a marker must never suppress the CLICK**: `target_pick_cells` is still filled, since
`_click_picking_target` validates against it, and the two are set two lines apart — a case pins the
pair, falsified by moving the cell list inside the same guard, which reads in play as *"Join Squad
does nothing"* rather than as a missing marker.

**One answer replaced two that disagreed.** `draw_joinable_squads` marked **leaders** while the
candidate query made **every member** clickable — the marking and the clickable set were separate
enumerations of one question. `game.joinable_squads` is now that question, read by both.

The pulse is `Classes/core/Pulse.gd`, the shared "look at this" cadence, and the tween is hosted on
the ICON so it dies with it rather than depending on a call site to stop it — `Pulse`'s own contract
is that one left running keeps writing its property underneath everything else. `_style_icon` yields
to a live pulse, the same way `UnitVisuals.set_highlighted` does. Peak brightness is a `GameKnobs`
row (`SQUAD_RING_PULSE_GAIN`) — a **gain on the ring's own hue**, so a pulsing ring still reads as
its squad's colour: the pulse says LOOK HERE, the hue still says WHICH SQUAD.

**Two findings worth keeping.** First, **persistence is what made a stale copy visible**:
`OverlayIcon` stored the cell it was built on and `OverlayMirror` anchored on that copy, which was
invisible only because markers were rebuilt constantly — the instant one outlived a move it sat on
the cell its unit had walked off, in both views. The marker now asks its UNIT where it is
(`OverlayIcon.current_cell`), one answer read by the 2D position and the mirror alike, which is
[#308](https://github.com/Phaazoid/Godoiosis/issues/308)'s law arriving on a second shelf. Second,
**standing rings deliberately stand down for a whole resolution pass**: a marker sits on its unit's
*projected destination*, which mid-pass is a cell the unit has not reached, so a ring left up would
jump ahead of the unit rather than travel with it. Riding the animated position is a separate build.
The restore is the LAST line of `_end_squad_turn`, because that method opens by clearing the channel.

Both views move together, so there is nothing here for
[#292](https://github.com/Phaazoid/Godoiosis/issues/292) to carry.

Two things the retirement exposed, both worth keeping in mind. **The head icon was never the
general answer**: TARGET was created in exactly one flow, so rescue, intimidate and join-squad had
their candidates marked *nowhere in either view* until #316, and Squad Up only looked right because
someone had patched that one screen. And **the freed channel's first occupant was filed in two
halves (dev direction, 2026-08-18), of which the first is now BUILT:**
[#357](https://github.com/Phaazoid/Godoiosis/issues/357) puts a `StateIcons` row just above each
unit's health bar, and [#358](https://github.com/Phaazoid/Godoiosis/issues/358) — slice 1 BUILT
2026-09-22 for Wet and Chilled and slice 2 (the world half) 2026-09-23, Crisis split to [#1094](https://github.com/Phaazoid/Godoiosis/issues/1094) and BUILT 2026-12-26
(see `presentation-effects.md` → *A unit WEARS its element state*) —
makes the sprite itself wear its status, the channel that keeps
states readable when [#350](https://github.com/Phaazoid/Godoiosis/issues/350)'s toggle hides the
bars. Always-on state icons remain the trigger #229 named for the crowding question it deferred —
two states cannot crowd, a longer vocabulary can.

**#357's structural point is that the row has NO visibility rule of its own.** The icons are
CHILDREN of `UnitHealthBar`, so a hidden bar hides them by construction — there is no second
expression to keep in step with the gate, which is what the ticket asked for one level more weakly
(*"specified to ride it"*). Everything else follows the shape the bar's own parts already use — and
that shape outlived the crown badge #325 briefly put beside them (deleted 2026-08-19, above): quads
in the group's local space, so `face()` turns the whole display and nothing gets a billboard basis
of its own; sizes in texels; a POOL that parks extras rather than freeing them, since the count
changes every time a state lands or expires. Three Look knobs (icon size, row clearance, spacing),
preset-excluded like the rest of the Unit HUD group — a mission may not hide what a unit IS.

**CHILLED's art is the FROZEN terrain tile, as a declared placeholder (dev call, 2026-08-19).**
`StateIcons.ICONS` carried WET alone, and the alternative — falling back to a text label in world
space — reads as mush at icon size. The stand-in lands in the shared table rather than at one
surface, so the hover card, the inspect bar and the row all show it, and a real 16px CHILLED icon
is a one-line swap. Two consequences were paid at the same time, both of them Law #4 arriving on
schedule: `ActionQueueRow` had kept its **own** one-entry copy of the art table, which would have
started disagreeing the moment CHILLED existed (it now reads `StateIcons.ICONS`); and the two
source images disagree in size (32px wet, 16px ice), so `populate` now renders every icon at
`ICON_SIZE` — the recipe `HoverInfoPanelControl` already uses to draw these same terrain icons.

**A DOWNED BODY WEARS THE GLYPH AND ITS RESCUE CLOCK ([#322](https://github.com/Phaazoid/Godoiosis/issues/322), 2026-08-21) — the section's line above about downed/maimed belonging here, made real.**
The complaint was the readout, not the marker: `_go_downed` parks a downed unit at **exactly 1 HP**,
so a body and a living unit clinging on both render `1/20`, and those are two completely different
board states — one is a rescue, the other can still act, still counter, and still be finished off.
Three things about the answer generalise.

**It is a ROW ENTRY, not a fourth reason to be up.** The glyph is appended to `set_state_icons`'
array by `UnitMirror`, in the hover card's own order (element states first, lifecycle after), so it
inherits every property #357 bought — one gate, one layout, no second visibility expression. Riding
the bar's gate is legitimate *here specifically* and the reason is worth stating, because #325's law
says a marker answering "what is this unit" must not ride another marker's visibility: **the downed
fact is already carried unconditionally by the unit's downed ART**, so the glyph disambiguates a
readout rather than being the only thing that marks the body. A status with no art of its own could
not make that argument.

**The FORM was already decided, one shelf along.** `hover_info_grid_container` has always drawn
downed as *icon then turns-remaining*, and `info_panel` as a `DOWN 3` badge tipped "Dies in N turns
without rescue" — so the ticket's three candidate forms (grey the bar / a state icon / show the
clock) were not really open: the game had picked icon-**and**-clock, and a board band inventing a
fourth spelling would have been a second answer to a question already answered. The clock is also
the number that drives the decision, which is what made it the interesting candidate. **Since
[#1002](https://github.com/Phaazoid/Godoiosis/issues/1002) the MARK is unconditional and the COUNT
is not** — a body whose clock has stopped wears the glyph with no number beside it, and the info
panel's badge drops to a bare `DOWN`.

**The glyph got a home on the way through.** `Down.png` was preloaded independently by the hover
card and by `AttackAction`; a third surface is where that stops being tolerable, so `StateIcons`
gained a `DOWNED` const — deliberately **not** an `ICONS` entry, since that dictionary is keyed by
`Elemental.State` and a lifecycle is not one. `AttackAction`'s DOWN/KILL/MAIM triple stays put: a
predicted lethality **rung** is a different question, and it needs kill and maim art no status row
has any use for.

**A STANDING WOUNDED UNIT WEARS THE BANDAGE THERE TOO ([#965](https://github.com/Phaazoid/Godoiosis/issues/965),
2026-12-25), on the same licence:** the sprite itself bleeds, whatever the bars are set to, so the
glyph names a fact already carried rather than being the only mark of it. Same row, same place in the
order (after the element states, where a body's DOWN glyph would be), and never both: a downed body
is Wounded, and DOWN says it. Both come off `Unit.wears_wounded()`, as the hover card's does.
→ `presentation-effects.md`, *A Wounded unit BLEEDS*.

**THE HP DIGITS ARE THE FLOOR FOR ANY NUMBER IN THIS VOLUME (dev, in play, 2026-08-21):** *"any
number needs to be at least as big as the numbers in the healthbar to be readable. Smaller than
that is just impossible."* The clock shipped smaller and had to be raised — and the ruling that
came with it is the more useful half: **that is a legibility floor, not a taste value, so it is not
a knob.** The count reads `number_height_cells` directly, joining the colour and outline it already
inherited, and its own size dial was deleted rather than re-defaulted — a dial whose entire lower
range is unreadable is worse than none, and every value removed is one fewer way for two texts on
one display to disagree. Wanting a number *bigger* than the HP digits would be a knob to add
deliberately. Pinned as a RELATIONSHIP (`downed_count_glyph_height >= number_glyph_height`), so
retuning the HP number moves both sides and can never red the suite — the tuning razor's own shape,
applied to a rule rather than a value.

**No 2D half, and that is not a new gap.** The flat view has no over-unit health readout of any
kind, so there is no `1/20` there to disambiguate — the ticket's own "the 2D has the same gap" line
was measured false. The 2D already says downed twice (the swapped sprite, the hover card's icon and
count). #229's absent flat-view readout remains the declared
[#292](https://github.com/Phaazoid/Godoiosis/issues/292) asymmetry it always was.

The doctrine governing everything that enters these channels (dev, 2026-08-18): *"Having access to
fancy effects doesn't necessitate using them. Using them in the correct places rather than
everywhere makes them have more effect."* Unit status (#358) is a sanctioned place; a fancy effect
everywhere is a fancy effect nowhere.

## The action menu is a RING ([#467](https://github.com/Phaazoid/Godoiosis/issues/467), BUILT 2026-08-21)

The floating dropdown became a radial with the unit's own map sprite in the middle. The dev's two
complaints were separable and only one of them was a widget problem: the look, and the bloat —
`ACTION_DATA` declares nineteen verbs and a leader with a rune on a capture point beside a downed
ally is offered fifteen at once. **A ring does not fix that by being a ring.** It fixes it by
nesting, which is arithmetic: at the same arc length per slice, a ring at twice the radius holds
twice the slices, so no single ring has to hold nineteen. *(`ACTION_DATA` holds 17 rows now, three
of them category headers: verbs left in round 2 and with Will
([#1174](https://github.com/Phaazoid/Godoiosis/issues/1174)), and Reposition and Undeploy joined
([#772](https://github.com/Phaazoid/Godoiosis/issues/772)), then Hold ([#421](https://github.com/Phaazoid/Godoiosis/issues/421)).)*

Five rulings, all the dev's, none of them re-derivable from the code:

1. **The ring COMPACTS** — only live verbs are drawn. *"There are far too many unit dependent
   actions. Group move only shows for squad leader, etc."* A fixed ring of greyed slices would be
   mostly empty wedges on most units. The price is positional constancy: a verb's angle moves with
   the unit. `ACTION_DATA` order is still the clockwise order, so the *sequence* holds still even
   when the angles do not — which is the half of the muscle memory that was recoverable for free.
   **This leaves #166's deferred decision deferred**: top-level rows stay omit-when-unavailable, so
   the reason-first ladder is not owed at this level. **Compaction is the MAIN ring's membership
   policy and nothing else's** — a rune's un-channelable carvings are still listed and greyed with
   a reason one ring out, which is where #166's catalogue law now lives.
2. **CATEGORIES all the way down** — five slices (Move / Attack / Act / Squad / Turn), verbs one
   ring out. Chosen over a flat ring of live verbs having seen both laid out: *"better in every
   scenario."* It also **overturned #88's separation of Weapon Action and Transmutation**, which
   `MainActionMenu`'s header had recorded as settled law — *"I was going to get around to grouping
   attack and transmutation option in the old menu anyways, I just was waiting for a full rework."*
   Worth carrying: that was a **holding position pending this rework**, which is a different thing
   from a ruling being wrong, and the file asserted it as law either way.
3. **CONCENTRIC expansion, and the ring PERSISTS** — a category grows a full ring around the one it
   came from, and the inner rings stay drawn. The reason given is stronger than "more room" and is
   the actual requirement: *"the whole menu sticks around until we've made a final choice, making
   it easy to choose again if we click wrong without having to start over."* A deeper ring is
   **rotated to begin at its parent's angle**, so a group blooms out of where you pointed.
4. **Selection is ANGULAR and the hit area is UNBOUNDED** — *"we don't even need the clicks to be
   on the menu; as long as the mouse is in the radial area of where an option would open up to on
   the map, they are hovering it."* Hover previews the next ring in a not-open-yet state, so every
   category's contents are readable without spending a click; right-click goes back one ring, so
   *"we never need to even see the mouse."* **Radius means nothing**: the deepest open ring owns
   every angle, and shallower rings are drawn as the path taken rather than pointed at. The
   rejected alternative (radius picks the level) gives the unbounded area to *one* level and a thin
   annulus to every other, and cannot port — a stick holds an angle indefinitely but not a radius.
5. **A deeper ring PAINTS less than the one inside it** — *"if we try to fill in a full radial
   circle for every secondary or tertiary menu, it will look ugly."*

### What the build had to declare, because two of those rulings only work together

**The drawn shape and the hit sector are two different things.** Sectors always tile the full 360°
— that is what "the deepest ring owns every angle" means — and a wedge merely *paints* part of the
sector it owns. `selection_at` therefore does not take a paint fraction and `slice_polygon` is the
only function that knows about one. The falsifiable form is a 360° sweep asserting every degree
resolves to exactly one slice; teach the hit test about the paint and it reds immediately.

The consequence is that **pointing into the air between two painted wedges still selects the
neighbour**, which would be a lie if nothing showed it — and ruling 4 already requires the current
selection to be drawn at all times. The two rulings are consistent only *together*, which is worth
knowing before anyone simplifies either one alone.

**Two behaviour losses, both deliberate.** With an unbounded hit area there is no "miss", so
clicking the board no longer dismisses the menu (a click anywhere commits the direction you were
pointing) — the replacements are right-click and a dead zone at the centre. And right-click no
longer means dismiss first; it means collapse one ring, dismissing only at the top.

**The tree is snapshotted at open.** A ghosted category shows its contents before it is opened, and
those contents come from real board walks (`guard_candidates`, `adjacent_downed_allies`). Querying
per hover would be wasteful and, more importantly, *wrong*: a preview that re-queries can disagree
with what commits. Safe by construction, since the menu is modal.

**The portability is a seam, not a side effect.** `(level, index)` is the one authority and the
mouse is one adapter feeding it — `aim_at` / `commit` / `back` is the whole vocabulary. This ticket
ships no gamepad bindings (there are none in `project.godot` at all; *one now, Dialogic's own
`dialogic_default_action`, and still none on a game action*); what it ships is the shape
that keeps them from being a rewrite.

**The look is knobs, not guesses** (#253's rule): centre gap, ring thickness, gap, dead zone, wedge
fill and its per-level falloff, preview opacity, three slice colours, and — since #560 — the
sprite's lift and the name's baseline, all on the Game tab.
They are `CLASS_KNOBS` statics rather than `KNOBS` rows because **the menu is transient** — there is
no standing node for a knob to name and nothing to re-apply a change to, which is
`MovementComponent.SHOVE_SLIDE_SPEED`'s shape exactly.

### The centre names its unit (#560, 2026-09-08)

The dev's ask was *"under a unit's sprite, I think I want their name there as well. It'd mean
bumping up the unit sprite slightly."* Two things about the result are not re-derivable from the
code, and both came out of measuring the art rather than reading the ticket.

**There is no plate, and the disc is the reason** (dev call). The ticket asked for *"a non
transparent background like the menus, so its readable"*, and `CENTRE_COLOR` at 0.94 alpha already
is one — a `READOUT_*` panel here would be a second opaque background drawn on top of an opaque
one. So the name reuses `READOUT_TITLE_COLOR` and `_draw_centred_line` and mints no look values of
its own. It is drawn **always**, never gated on the hover the readout waits for: a name answers a
question that does not depend on where the pointer is.

**ONE lift serves every unit because every base map sprite ends its ink on the bottom row of its
texture.** Measured over all 18 (2026-09-08): the feet are on row 31 in every one, so a single
constant puts every unit's feet on one line and only the height above that line differs — 16 texels
for the Priest, 26 for the Dragon, with Pegasus, General and Wyvern between. **That is also why
`SPRITE_FIT` cannot grow into the disc's empty crown, which looks like waste and is not:** the crown
is the dragon's headroom. Raising it past about 1.5 puts that art through the rim, and the ceiling
is set by the tallest sprite in the game rather than by the one you happen to be looking at.

**The rule survived the art change; both its numbers did not ([#937](https://github.com/Phaazoid/Godoiosis/issues/937), 2026-09-13).** The Fire Emblem set is gone and Zerie's replaced it, so the sheet is 64 and the feet are on row 64; the tallest art is Werebear and Orc rider at 37 rows where most units draw 20. **What is new is that the baseline is now BUILT rather than found** — the Zerie feet landed anywhere from row 54 to row 60 of their own cell, and `tools/sprites/extract_stills.gd` re-canvasses each still so the spread is zero by construction. The old set had it by an artist's care; ours has it because a tool guarantees it, which is the stronger version of the same property. `SPRITE_FIT` also stopped measuring the sheet and started measuring the INK: the Zerie cell is mostly lunge room for attack frames, so a canvas fit drew every unit at a third of its old size while reading as perfectly reasonable code.

The name's WIDTH is deliberately not a third knob — it is the disc's own chord at the text's lowest
pixel (`centre_name_width_budget`), so it follows `DEAD_ZONE_RADIUS` instead of being a number that
goes stale when that knob moves, and a wider name has less room precisely because the disc is round.
Overrun shrinks the font to `MIN_LABEL_FONT_SIZE`, the same floor and the same rule a slice label
uses. Nothing shipped reaches it: the budget is ~83px and *Rebecca*, the longest name in
`Resources/units/`, is ~64.

### A weapon's live count rides its attack rows ([#1045](https://github.com/Phaazoid/Godoiosis/issues/1045) + [#663](https://github.com/Phaazoid/Godoiosis/issues/663), 2026-09-28)

From the watched first-time playtest: *"There is no easy way to see a Carbine's current and total
ammo. Should be much more obvious. Next to the attack name in the menu, even."* The magazine was
readable in Inspect and on the pre-mission card (`ItemText` → `status_text()`) and nowhere on the
board. The look was grilled against a to-scale mockup of the real ring, and five rulings came out:

- **Form A, plain text** — `Shot 4/6`, the count after the name in the name's own colour. Pips and
  a segmented rim strip were drawn beside it; text read best at 1x and needs no new drawing.
- **Kit rows only**, never the Attack category slice — hovering it already ghosts the kit ring
  legibly, so the count is one hover away without a click.
- **Every family's count**: Carbine rounds, Mace charge, Springspear spring (`Stab 0/1`), the
  Chemical Spitter's tank (on its main, under either form), **and the Chainsword's rev timer**.
- **The timer must look meaningfully different from an ammo count** — so it reads in turns and is
  TINTED (`Slash 2 turns`, `ActionMenuController.GAUGE_TIMER_COLOR`, a Game-tab row under *Ring:
  readout*). Orange on the selected blue wedge is the weakest contrast of the candidates, which is
  why it is a knob rather than a number.
- **#663 in the same diff**: the headless unit legend appends the family's `status_text()`.

**One answer, and what keeps it one.** `WeaponGauge` is the structured answer — a STOCK or a TIMER,
current and maximum — and `WeaponInstance.gauge()` is each family's. `status_text()` now words its
numbers FROM it, so the Inspect sentence and the ring cannot disagree about how many rounds there
are; `readiness_noun()` stays the other question (the rule, not the state). **Which rows print it** is
`EquippableData.attack_gauge(wielder, attack)`: the readiness flags by default (#108 — the flags are
the only thing a family may consult), with two declared overrides because neither reaches its attacks
through a flag — the tank rides `is_main_form`, and rev rides every attack the sword fires (it is what
makes all of them ignore DEF). `MainActionMenu._with_gauge` attaches it BESIDE `name`, never into it,
so the name stays the row's identity for `_append_unique` and the readout title.

**The label is drawn only through `ActionMenuController.slice_label_parts`** — `[text, colour]` runs —
so a headless case reads what reaches the screen and a gauge has no second path to take. The whole
label shares the existing shrink-to-fit floor, so a crowded kit ring (a Carbine carrying three
granted attacks, six rows) shrinks `Overwatch 6/6` rather than dropping the count; that was the
declared residual at build time. What no headless suite can see is the draw itself and how the tint
reads over a live board — those are play-checks.

### Round 2: what the first play-through changed (dev, same day)

Six items, and three of them had something underneath worth recording.

**A category whose ONE child is its own verb collapses to a terminal slice.** *"There is no reason
to put Move under Move."* Deliberately **not** "collapse whenever there is one child" — a lone Squad
Up names something the word Squad does not, and single-option submenus are explicitly meant to
survive (they just draw small, below). The same rule is the entire implementation of **"Inspect is
top level"**: a group of one holding the verb of its own name. No special case, no new key.

**The generic Attack row is gone and the ring lists every attack by its own name** — *"the whole
point of that was to save time, but if we already have to navigate through a menu to get to it,
it's pointless."* The trap under it: `WeaponInstance.secondary_attacks()` **excludes** the main
attack, so the Attack verb was the only way to reach it, and deleting the row as literally asked
would have left a plain sword unable to attack at all. What the ask actually requires is the MAIN
attack listing by name alongside the alternatives. Two consequences: a rune's default attack *is*
one of its carvings, so a group is filled with a name-dedupe; and a weapon family whose main attack
was never given a `display_name` now says so on screen, which the dev noted as the point (*"maybe
it'll give us a reason to actually name the basic attack names for each weapon family"*).

**Three verbs left the ring entirely** — Execute Orders, Cancel Actions, End Turn — because each
already had a richer HUD door. The principle worth keeping: **the unit's menu is what the UNIT does;
the turn is the HUD's business.** The one capability genuinely lost is *"wipe everything this unit
has queued in one press"*, which is now N presses of the queue row's X.

**So the End Turn button stopped waiting for every squad to act** — it is up whenever ending the turn
is on offer, and ONE `visible` composes two terms. The CONTENT term is
[#541](https://github.com/Phaazoid/Godoiosis/issues/541)'s (dev, 2026-09-27: *"The End Turn button
should not appear while queuing orders… the buttons are easily confused. It should also be hidden
during the enemy turn."*): not while the ACTIVE FACTION is an AI faction, and not while a squad's plan
is open (`squad_manager.active_squad`), where it sat under Execute as the same red rectangle. The
AI's turn is read off the active faction rather than `playback_owns_board()`, because the faction
switches at the handoff, a whole `TURN_HANDOFF` beat before the lock was claimed (since #1220 an AI
faction claims it before the beat, to plan its first squad there, and the faction stays the read that
names whose turn it is); and "the AI's turn"
rather than "not the player's", so a hotseat faction keeps its door. `active_squad` got a SETTER for
it, since its null writes land after `squad_became_empty` or with no signal at all. The HIDE term is
one mechanism answering two questions. [#722](https://github.com/Phaazoid/Godoiosis/issues/722) stands
it down while a cinematic pass owns the frame, on a different predicate entirely (see *The shell's
menus, and what the cinematic owns* below); [#739](https://github.com/Phaazoid/Godoiosis/issues/739)
stands the same pair down -- End Turn and the queue dock, through `game.set_battle_hud_hidden` -- for
the pre-mission placement phase. A cinematic is nobody LOOKING; the phase is nobody ACTING, which is why the two
readouts stay up there and not here. The second one is load-bearing rather than tidy: the button's
press gates on `_board_locked_for_player()`, which is FALSE during the phase, so an un-hidden button
would run `end_turn()` on a turn that never started.

**And the slot it vacates is where the phase's own affordance goes**
([#774](https://github.com/Phaazoid/Godoiosis/issues/774)). Standing the pair down left the board
preview with no chrome at all: a lit deployment zone and two keys nobody had been told about. The
corner is the right home for the replacement rather than a free one, because `MissionStatusPanel`
reserves that slot whether or not anything is in it -- so `PreMissionBar` reflows nothing, and takes
its height FROM the reservation (`BUTTON_CLEARANCE - CORNER_MARGIN`) rather than measuring the slot a
third time. *(It caps at `HEIGHT_CEILING`, which is `BUTTON_CLEARANCE` itself; the minus form is
`PlaybackHint`'s, from [#545](https://github.com/Phaazoid/Godoiosis/issues/545).)* The general rule the pair of tickets makes: **a surface that stands down owes the frame
whatever the player still needs from that corner.**

What its old visibility rule became is the FLASH, and the
same predicate (`faction_all_squads_acted`) now also decides whether pressing it **asks first** —
so a flashing button never interrupts and a still one always does, and the cue and the confirmation
cannot disagree. Two notes measured rather than assumed while making it permanent: `MissionStatusPanel`
already reserved its corner slot *even while it was hidden*, so nothing reflows; and the queue dock
occupies y 25..490 against the button's y 676..712, so the old "these two are never on screen
together" argument was retired without its conclusion changing. #541 then made them rarely on screen
together again, for a reason that is not layout; the measured gap is still what the suite asserts.
What #541 leaves up is declared: behind a menu or a finished mission (the press refuses there), and
ending a turn with a half-built queue now means executing or cancelling it first —
[#1086](https://github.com/Phaazoid/Godoiosis/issues/1086)'s cancel-the-whole-queue is what makes that
cheap. *(#1086 is still open: today a queue empties one row at a time, by its X or by right-click.)*

**A wedge is capped at how much it PAINTS** (`MAX_WEDGE_DEGREES`) — *"the massive balloon arcs just
don't look great."* A compacting ring produces rings of one and two constantly, and without a cap
those are a full donut and two hemispheres. It moves no hit boundary, which is the drawn/hit split
paying for itself a second time: the sectors still tile the circle, the leftover angle belongs to
the nearest wedge, and the always-drawn highlight says which.

**Labels ride the curve of their own wedge**, flipped on the bottom half so they are never upside
down, and shrink to a floor rather than overrun. Note the dev's wording was *"ones on the bottom
should face outwards, on the top, inwards"* — which is the unreadable half; his own purpose clause
(*"to be readable"*) is what settled it the other way, and he asked for it built and shown rather
than argued.


### Round 3: naming, and making the readout readable

*(The kit slice's name was REVERSED on 2026-12-28, [#1044](https://github.com/Phaazoid/Godoiosis/issues/1044): it says **Attack** whatever is equipped. A
watched new player holding a rune did not read "Rune" as the way to attack, and being found beats
being exact. What the slice holds beyond attacks is the readout's job. The first two paragraphs
below are the reasoning as it stood.)*

**A slice is named after WHAT IT HOLDS, not after the most exciting thing in it.** Reload and Burrow
are not attacks and most carvings are not either, so a slice called *Attack* was lying about half
its contents at any given moment — and "Weapon Action" was both long and only half the story. The
kit slice is now labelled **Weapon** or **Rune**, after whatever is equipped: it says whose verbs
these are and claims nothing about what they do. `Act` became `Action` in the same pass. The dev
floated *Channel* for the rune side and then answered himself — *"or maybe we could keep it simple,
Rune and Weapon"* — which is the version that solves both complaints with one rule instead of
mixing a verb with an object.

**`MainActionMenu.CATEGORIES` is the ONE answer to what a slice is called** *(`category_display`
until #1044 took the per-unit fork out)*, and it is public for that reason: three test suites had spelled `"Attack"` themselves, and all three
went red the moment the label moved. A label typed twice is a label that goes stale.

**The readout is solid, backed, and waits.** Transparent text over a live board was the complaint
(*"the transparency + lack of background hurts the eyes"*), so both colours are fully opaque and the
hierarchy between a name and its explanation is **brightness** — alpha is what made it unreadable in
the first place. It sits on a panel, and it appears only after the hover is held for
`gui/timers/tooltip_delay_sec`: **the project setting the inspect panel's own tooltips already
read**, so *"same amount as in the inspect menu"* stays one number rather than a copied constant.

**A preview has to be legible or it is not a preview.** `GHOST_ALPHA` went from 0.32 to 0.8, and a
ghosted ring's LABELS stopped being dimmed at all — the label is the entire point of previewing.
What still says *not open yet* is position and the absence of a highlight, not faintness.

### Round 4: the camera comes back ([#471](https://github.com/Phaazoid/Godoiosis/issues/471), 2026-08-22)

The ring deliberately does not lock the board — that is what lets the player pan around while
deciding. It also means the unit they are deciding *for* can be off screen by the time they commit,
and the order plays out around that unit. **So a terminal pick snaps the view back to it, and
backing out with no order does not.** One line, drawn where the dev drew it: action versus no
action. Every terminal pick returns for now, Inspect included; narrowing it to *verbs that need the
board* is a play call, not a design one, and would cost `ACTION_DATA` a new fact.

The mechanism belongs to the camera contract, not to the menu — see
[`presentation-effects.md`](presentation-effects.md) → *The camera comes BACK when an order is
committed*, which holds why the `ai_locked` mirror *(`playback_locked` since #520)* was the wrong place to reach for, why it snaps
rather than glides, and the pointer-poll fix that rode along.

What the ring owes it is exactly one call, and **where** that call sits is the whole of the menu's
share: on `action_selected`, which only a TERMINAL pick emits. `cancelled` fires on commits too —
that ordering is #467's own preserved quirk — so the cancel handler structurally cannot tell a pick
from a back-out, and hanging the return there would return the camera on a dismiss as well. Pinned
by a case that dismisses and asserts the camera did not move; a mutant that moves the call into the
cancel handler reds exactly that one and nothing else.

### It opens by itself after a move ([#421](https://github.com/Phaazoid/Godoiosis/issues/421), 2026-12-28)

Most turns queue a main action straight after the move, so a move that is really queued opens that
unit's ring (dev, 2026-12-27). It is the click's own door, `game.open_unit_ring`, called
from `_click_choosing_move` once `exit_current_mode` has let go of the selection, so nothing is carried
through the `clear_selection()` that trap is about. A click that queues nothing opens nothing, and
neither does a unit with no main action left (`MainActionMenu.can_take_main_action`, the ring's own
gate). **Group Move does not**: several units have moved and none of them is the one to ask about.
Right-click closes the ring and keeps the move.

**The camera glides to where the unit will stand and the ring sits beside it.** The first build opened
it at the cursor with the camera still; dev, on playing it (2026-12-28): *"it feels weird to not jump
the camera to where the unit moved to, as well. Because now we're potentially opening menus in weird
areas of the screen, instead of one normal position."* The second put it mid-screen, which is where the
glide puts the unit. Dev, playing that (2026-12-29): *"It pops in the center of the screen, directly over
the character you're trying to look at. This gets in the way, it needs to be off to the side somehow."* So
it opens to the RIGHT of mid-screen, `ActionMenuController.BESIDE_UNIT_OFFSET` over, still the same spot
every time. **All three doors that glide share it** (`game._glide_and_open_ring`): a queued move, F and
Shift+F, and a queue-row click. Nothing moves when no ring opens, and clicking a unit yourself still opens
at the cursor with the camera left alone.

- **Right, not left** (dev, from pictures of both). On the left an open Inspect panel is in the way, and a
  pointer still resting on the unit points at Attack; on the right it points at Hold, which costs nothing.
- **The readout wraps before it reaches the action queue.** Dev: *"We can adjust the boxes so their max
  width doesn't allow it to overlap with the action queue."* `READOUT_MAX_WIDTH` caps every ring's readout,
  measured in pixels of the font it draws in (`ActionMenuController.wrap_readout`), never in characters.
- Both numbers are knobs (Game tab, Action ring). Zoomed in past roughly half the default distance, an open
  submenu can touch the unit's health blocks; the menu itself does not.

**The ring ignores the second half of the double click that opened it.** The ring is on its one spot and the
pointer is still over the tile, and since distance is discarded the second press picked whichever slice lay that
way, "Move" included, which starts the move over. Only a left press flagged `double_click` that is the
FIRST press the ring receives is ignored: two quick picks inside it arrive flagged too, and count. It
holds for every ring a click opens (`ActionMenuController._is_opening_double_click`).

**A unit that only wanted to move picks Hold**, a slice of its own, last in the ring. Dev (2026-12-28):
*"I just want to hold, or wait there. There's no way to choose this. I can click off the menu to get the
same effect, but that feels too hacky."* It queues nothing and stores nothing: a unit with no main action
already does nothing in the pass, so the queue still says exactly what will happen, and the unit can be
clicked again and given an action after all. It is offered while the unit's squad has orders open, to a
squadmate who never moved as well, and **never beside Wait**, which spends the whole squad's turn and is
offered only with no orders open. The name is his too: *"In fire emblem [...] the term 'wait' is
essentially an end turn button for a unit. So I think keeping the 'skip turn' as wait is better."*

**The cost is one more click for a unit that only moves**, and it is why this has a setting, on by default
(*Open the action menu after a move*). The ring takes every click while it is up, so reaching the queue
panel or Execute straight after a move takes Hold or a right-click first. A double-click gesture was the other
candidate and was not built: nothing on screen would tell a player it is there.

## A move's markup ends with the MOVE ([#558](https://github.com/Phaazoid/Godoiosis/issues/558), FIXED 2026-08-26)

Reported in play, on the branch that had just put the camera on the action: *"during AI turns, the
AI ghost unit stays around for a bit after the unit already reaches its move destination, rather
than disappearing on unit arrival."*

**Nothing pulled a ghost until `_end_squad_turn`.** `execute_orders` opens a pass by calling
`set_projected(false)` on every actor — the real sprite comes back so it can walk — but never
cleared the ghost that had been standing in for it. From arrival onward that ghost was a translucent
copy of a unit standing on the same cell, and it stayed through every other member's walk, every
attack and every side-channel hold. Only the camera work made it visible; the lifetime predates it.

**The arrow was a DIFFERENT bug, and the dev ruled on it rather than inheriting the assumption**
(2026-08-26: *"let's have the arrow match the ghost's lifecycle"*). `MoveAction.execute` freed its
own preview sprites at the FIRST STEP, so the trail vanished exactly when it was most useful. That
clear was also only durable by luck: `redraw_planned_paths` rebuilds every arrow from
`planned_move_by_unit`, which still named the walking unit, so any redraw during a pass put it back
— and #520's choreography is one such redraw away.

**One lifetime, two doors in.** `OverlayManager.clear_move_markup(unit)` is the single call, reached
from `game._on_unit_action_cancelled` (the move was CANCELLED) and from `OrderExecutor` as each unit
arrives (it was CARRIED OUT). Leaving `planned_move_by_unit` is the durable half — both `redraw_*`
rebuild from it, so a clear that only frees sprites is undone by the next redraw, and one that only
erases the store leaks a trail nothing can free again.

**Per unit, not per phase.** The move phase ends with the SLOWEST walker, so a phase-level clear
would leave a short hop standing under its own ghost while a long one finished.
`_execute_action_phase_parallel` already polled `execution_complete` every frame; it now visits every
action instead of breaking on the first unfinished one, and fires an optional per-action hook. The
phase runner still does not know what a move is — the hook is generic and the executor supplies the
meaning. *(Now `OrderExecutor._execute_move_phase`, which retires each move through the move-specific
`_retire_move_markup`.)*

**The test lesson, which generalizes past this ticket.** The first version of the walking-arrow case
waited for the other unit to arrive, and PASSED against the mutant that restores the first-step
clear: `clear_move_markup`'s own `redraw_planned_paths` rebuilds every OTHER unit's arrow from the
store, so the arrival republished the very sprites the mutant had freed. **A publisher standing
between the bug and the assertion hides the bug** — the case now asserts with no frame awaited, the
one moment in the pass with nothing in between. Its sibling: asserting `planned_move_by_unit`
directly in the arrival case made the redraw case *unfalsifiable*, since every store-shaped mutant
reddened earlier and truncated the file. The store claim moved to the redraw case, where a mutant
can reach it.


Five inbox ideas that this doc owns. Each is recorded with what already answers part of it, because in
every case something does. (*A third health-bar state: damaged only* was the sixth — **BUILT as
[#418](https://github.com/Phaazoid/Godoiosis/issues/418)**, recorded in its own section above.)

**Unit sprites should LOOK hurt.** Art reflecting health, so a nearly-dead unit reads as nearly dead
without a bar at all. This is **the same thread as the Crisis-sprite item below** — sprite-as-status,
art-gated, and a future tenant of [#358](https://github.com/Phaazoid/Godoiosis/issues/358)'s
effect stack, which EXISTS since 2026-09-22 (`UnitSprite3D.show_status` and its material). Treat them
as one design: whatever answers "how does a sprite show a state" answers both, and answering them
separately is how two effect stacks get built. #358's grill kept this out on purpose (dev: *"just
wet and chilled for now"*). Two constraints already on
the books: the #346 channel rule says what a unit **is** belongs *on/above the unit* (this qualifies),
and the restraint doctrine — *fancy effects in the correct places rather than everywhere* — bites
hard here, since "every damaged unit" is close to "everywhere". Must reach both views or be declared
on [#292](https://github.com/Phaazoid/Godoiosis/issues/292).

**Squad join / leave feedback on the ring channel.** Animate the per-squad ring under a unit's feet
**forming** on join and **dissolving** on leave; a forceful removal **shatters** it. The genuinely
useful half is *which events to hook*, and it is wider than the menu: **cohesion ejection**
(`SquadManager.enforce_contact`) and **downed ejection** both drop membership at settle points and
are noted in the codebase as **un-previewed** — a squad silently losing a member is exactly the
moment feedback earns most, and it is not a click the player made.

**Two of this capture's premises were measured FALSE while planning it (2026-08-21) — see the #423
slice 1 section above.** The ring was a *selection* marker, so at both settle points there was no
ring on screen to shatter; and the dependency on #358 was wrong, since `OverlayIcon` is its own
overlay node while #358's stack rides the unit's `MapSprite`. The persistence this needs shipped
first as `ALWAYS_SHOW_SQUAD_RINGS`. What remains open is the animation itself, and one design
question the restraint doctrine sharpens: squads re-form often, and three of these firing at once
during a settle is worth designing for rather than discovering.

**Built on the TETHER rather than the ring by [#367](https://github.com/Phaazoid/Godoiosis/issues/367) (2026-09-23)**, #423 folded in: see *Membership MOMENTS* at the end of this file.

**Warn when a move ends on — or crosses — an element-afflicted tile — the QUEUE half BUILT
([#419](https://github.com/Phaazoid/Godoiosis/issues/419), 2026-09-01).** *(Merged capture: the
action-menu warning recorded 2026-08-18 and the queue-row warning recorded 2026-08-19 are the same
fact asked at two surfaces.)* Of the three surfaces that wanted it, one shipped: the queued row, as
an **END OF TURN** section closing the panel, one derived undraggable row per unit the tile will
damage — actor sprite, the tile's own icon, and the same `hp->hp` readout with the same DOWN/KILL
rung art every other row uses. **Overwatch's architecture, generalized** (dev's call, and the
starting point): a standing board condition whose consequences the resolver derives per pass into
its own `ResolvedPlan` list, which the panel draws as rows that ask the action about themselves.
[terrain.md](terrain.md) → *Hazardous tiles and pathing* owns the mechanism and the two open halves.
*(Both are DECIDED since 2026-10-05,
[#920](https://github.com/Phaazoid/Godoiosis/issues/920) and [#1220](https://github.com/Phaazoid/Godoiosis/issues/1220):
crossing became a route preference in `RulesService.route_to`, and not ending on a hazard is the AI's
alone. [#509](https://github.com/Phaazoid/Godoiosis/issues/509), terrain that hurts to cross, is what
stays open.)*

Two findings the build produced, both about the ask rather than the code. **The "crosses" half had
nothing to report**: crossing fire costs nothing today, so a path-crossing warning would have
described a rule that does not exist — that is [#509](https://github.com/Phaazoid/Godoiosis/issues/509),
and it lands as another moment on the same derived list. **And the action-menu entry cannot carry
this at all for a move**: the Move row is picked *before* a destination exists, so at that moment
there is nothing to warn about. The surface that could is a **destination-time notice during move
planning** (the path arrow / ghost) — unfiled, and the honest replacement for the menu-entry line
in the original capture. Not a confirm: a prompt on every step into fire would be miserable.

Two rows of cleanup rode along, each collapsing a hand-listed answer the order already gave.
`ActionQueueRow`'s cancel-is-inert triple became `not action.is_reorderable()` (the same question the
drag already asks), and its HP readout now asks `BaseAction.resolved_outcome()` instead of testing
for `AttackAction` — `aimed_at()`'s sibling door, and the reason a burn row draws its numbers with
no new UI code. `AttackAction.lethality_icon` went static for the same reason: two spellings of what
a down looks like would let the panel disagree with itself.

**A queued move still offers "Move" — BUILT ([#417](https://github.com/Phaazoid/Godoiosis/issues/417),
2026-08-21).** Picking it **cancels** the queued order and re-enters move planning, so backing out of
the pick leaves the unit with **no move** rather than the one it was replacing — the old order is
spent on entry, not held in reserve (dev's spec). The cancel is `SquadManager.cancel_move_for_unit`,
which already existed and already fires the `action_cancelled` the arrow and the ghost clear off;
`revert_if_only_hold` goes with it, because that cancel leaves a hold-position filler and a solo unit
that backs out would otherwise strand its squad **active** behind a queue panel with no X on a hold
row and nothing for right-click to undo. Both of its existing callers already pair the two.

Three things worth keeping, because they are why this was small. **The replacement was already
built**: `Squad._queue_action` removes whatever the incoming order `displaces()` — same actor, same
type — and `SquadManager._hypothetical_actions` previews with the same predicate, so a second move
could never have stacked beside the first. **The invalidation was already exercised**: by the
2026-08-02 fork a re-planned move is never refused for breaking a queued aim — the aim falls to
invalid-in-red instead. **And a re-planned move goes to the BACK of the queue**, since displacement
is remove-then-append; that is pre-existing and invisible today, and is written down here because
[#412](https://github.com/Phaazoid/Godoiosis/issues/412) makes move order tactical, at which point
drag-reorder is the escape hatch rather than a surprise. **#412 shipped 2026-08-26 and that is now
live on both counts**: re-planning a move still sends it to the back of the queue, and the MOVE
section is draggable, so the escape hatch exists exactly where this note said it would need to.

Two things deliberately did NOT change. **Move-before-main stands**: a unit holding a main action
still loses the row, because `MoveAction.actor_block_reason` refuses the order at the chokepoint, so
relaxing that would be a rules change and not a menu one. Greying it with a reason instead of hiding
it stays a live idea, and stays governed by the top-level ruling above — a permanently full main menu
is a UX change, not a readout fix. **Group Move was one-shot for one day**: both rows read
`_can_move` since #443, so the queued-move clause moved down to the Group Move row rather than being
deleted, and [#461](https://github.com/Phaazoid/Godoiosis/issues/461) then removed it — see below.
Pinned by `tests/ui/test_move_replan.gd`, which drives select → press the real button → click a
tile, and asserts on the queue.

**Round 2 (same day, dev call): right-click CYCLES through it.** A queued move is not deleted by the
press — it re-opens its planning, exactly as if you had hit Move again — so the button now walks
`move queued → planning → nothing`. The third rung is free: planning already spent the order on
entry, so leaving the mode is the outright cancel. Scoped to a **lone** move, so a formation still
pops whole (see [squad-system.md](squad-system.md) → *Action queue rules*, its "Right-click is a LIFO
undo" rule).

Two seams carry it, and both exist to avoid a second answer. `game.begin_move_planning` is the Move
*gesture* — cancel the queued order, then enter the mode — called by the menu row and by the
right-click branch alike; `game.enter_move_mode` stays the bare mode entry, because thirteen
presentation call sites use it purely to paint the overlay and would start deleting orders otherwise.
*(Its one production caller is `begin_move_planning` itself; the rest are test setups.)*
`game.select_unit` is the extracted select write point (#107), since re-entry has to select before
`_click_choosing_move` can read anything. Pinned in `tests/ui/test_right_click_cancel.gd` — where
**two existing cases had to be rewritten**: both ended on an order count of zero, which stays true
under re-entry, so neither could have told undo from re-planning until they started asserting
`game_state`.

**[#461](https://github.com/Phaazoid/Godoiosis/issues/461) finished it one row along — and the half
worth remembering is the bug re-derivation found, not the relaxation.** A queued FORMATION is now
re-plannable on the same rule (`game.begin_group_move_planning` spends the formation it replaces, so
backing out leaves the squad with no moves), and that part is two lines — `queue_group_move` batches
through `queue_action`, so `Squad._queue_action` displaces each member's move for free.

What made it worth doing in that diff: **Group Move was being offered when a SQUADMATE held a main
action.** `_can_move` only ever sees the unit whose menu is open, `GroupMoveSolver.plan` authors a
move for that member anyway, `queue_action` refuses it (move-before-main), and the all-or-nothing
rollback cancels *every* member's moves. #443 closed precisely this for the leader and stopped there,
because the gate had no way to ask about anyone else. As a dead click it cost nothing; the moment the
row became re-enterable it would have eaten a committed formation, and a squadmate with an attack
queued is common. `_can_group_move` now asks `_can_move` of every member — **at the Group Move
caller, because Move is a per-unit question and must not start reading squadmates.**

The rollback itself is untouched: the AI and the Play API reach `queue_group_move` without the menu,
so it stays their backstop, and `tests/squad/test_group_move_batching.gd` pins the member case at
that layer too. Its loop is now `SquadManager.cancel_squad_moves`, which the new gesture also calls —
two questions (*give up the advance*, *spend the formation*), one act.

**Still destructive, declared:** with the gate closed, the only rollback cause a player can still
reach is the rare cell-contention case cohesion already records (`followable_destinations` cannot see
two members competing for one bubble cell). Re-planning into that clears the squad's moves. Fixing it
means snapshot/restore around the batch, which would have to be justified at the AI's
give-up-the-advance caller too — not free, and not this ticket.

**Right-click still pops a formation whole** (dev call) — `game._lone_queued_move` scopes the
re-plan rung to a single move, and a formation is one decision (#228).

**Streamline move -> main action.** After a move commits, open the unit's main-action menu
automatically; or a double-click shortcut. Pure flow-feel, no model question. Open: which gesture,
and whether auto-open irritates on the turns a player only wanted to move. **One caution from this
codebase specifically** — `game.clear_selection()` runs on every *terminal* menu pick, not just
cancel (`ActionMenuController` emits `cancelled` before `action_selected`), and that ordering has
already produced two bugs; anything that chains one menu into the next lands directly on it.
*(#467 narrowed it: a CATEGORY pick no longer emits `cancelled` at all, which is the same fix one
level down — but a terminal pick still does, so this caution stands for whatever auto-open ends up
chaining into.)*

**Player-chosen aim colours — BUILT as a PALETTE ([#422](https://github.com/Phaazoid/Godoiosis/issues/422), 2026-09-01).**
The dev's half-joking aside at #212 (*"a color slider to set whatever color they want"*) turned out to
be closer than it sounded, and to want a different shape than it asked for. **The player picks a named
palette, not four free colours** — which needed no new widget kind at all (an ordinary `DEFS` choice
row, #418's), and serves the underlying want better: a palette is designed as a SET, where four freely
picked colours can be chosen into a combination nothing reads against.

That also dissolved the collision this entry was filed to warn about. The dev and the player move
different things — he authors what is in a palette, they choose between palettes — so no player
override sits on top of a dev-tunable constant, and no colour leaves `OverlayManager`. The rule and
the doors it needed are in
[presentation-effects.md](presentation-effects.md) → *The aim palette*.

**What is left of the original ask, deliberately:** free per-colour pickers, which need a colour row in
`PlayerSettings.DEFS` **and** a game-side widget, since the `ColorPicker` family is banned from the dev
window (#212, law-tested) and an embedded popup does not dismiss on outside-click inside `GameView`;
and real colour-blindness support, which wants the whole markup vocabulary rather than the aim's three
channels — the sibling of [#217](https://github.com/Phaazoid/Godoiosis/issues/217) this entry always
said it was. Filed as [#676](https://github.com/Phaazoid/Godoiosis/issues/676) and
[#675](https://github.com/Phaazoid/Godoiosis/issues/675) respectively; #676 carries the
ColorPicker-ban finding so it is not rediscovered.

> **The camera sections start here** and run through *Camera dev tools* (#705) — thirteen of them, chronological,
> each answering *why is it like that*. **For what a WORD means and which symbol owns it, read
> [`camera-language.md`](camera-language.md) instead** ([#671](https://github.com/Phaazoid/Godoiosis/issues/671)):
> the channels and their doors, LIVE vs SETTLED, the shot words, the five movers, and the two things
> a camera feature keeps re-deriving. That page names and points; this one tells the story.

## The camera takes an ANGLE ([#520](https://github.com/Phaazoid/Godoiosis/issues/520) diff 2a, BUILT 2026-08-26)

Diff 1 made the camera *go to* the action and made the action wait for it. This is the first of
#520's choreography: the camera also turns, so a blast is seen **side-on** — attacker and target
across the frame instead of one behind the other — and the turn between beats reads as a spin.

**Yaw is the only axis of this camera that was already authorable, which is why it went first.**
`battle3d._mirror_camera` writes `_rig.position` *(until slice 1, next section: it writes the aim through `hold_at` now)* from the 2D camera every frame, so the rig's
position is a mirror and moving the node stages nothing — the `UnitMirror` reconcile trap one layer
up. Yaw and distance are the rig's own and already eased in `_process`, and free orbit and Q/E
already write `_target_yaw_degrees` directly with no bounds re-solve, so a director doing the same
is doing exactly what the player does.

**`pose()` is not the door.** It snaps the yaw, adopts the result as the OPENING SHOT, and calls
`drop_stashed_view()` — which is what the camera return is holding. `CameraRig3D.aim_along()` is
the director's own entry point and writes one thing: a yaw target. *(Since diff 2b it also writes the pitch target, the stoop, and since #1132 it carries the clearance's turn.)*

**Three yaws now live on the rig, named apart** (Law #4). `_home_*` is where the BOARD starts and
is what R restores; `_borrowed_*` is where the PLAYER was standing, restored when playback gives
the camera back; `_squared_up_yaw` is where THIS PASS started — the detent `align_to_detent()`
snapped to. A directed shot is measured from the third. Captured on the edge rather than read live,
because a live read compounds: beat two would lerp from where beat one landed, so a partial
strength would give the fifth beat more angle than the first.

**Strength is a per-profile multiplier, not a switch** — `Pacing.direction_of`, sitting beside
`drama_of` and shaped the same way. `BOARD_DIRECTION` ships at **0.0**, which is bit-for-bit the
square-on enemy phase the game has always played, so wanting some angle on the plain board later is
one number rather than a restructure. Both are `GameKnobs` Playback rows.

**Two of the three questions cross the seam as data, not as an angle.** `OrderExecutor` cannot see
the rig — it talks to the 2D `CameraController`, which is what the 3D mirrors. So a beat publishes
its **aim line** (`origin_cell → target_cell`, the resolver's own aim) and the rig turns that into a
yaw, because only the rig knows what to measure from. The line comes off the ATTACK rather than off
the two units, so #47's swing at open ground still has a direction and a victim freed mid-pass
cannot take the angle down with it. `BoardSpace.side_on_yaw` is the arithmetic, and it returns the
NEARER of the two perpendiculars — which is what makes the shot a spin instead of a lurch. (Still
true of `side_on_yaw`; since [#1132](https://github.com/Phaazoid/Godoiosis/issues/1132) the shot
clearance may add a TURN on top when the nearer side has something standing in it.)

`_beat_lines` is a third schedule beside `_beat_holds` and `_beat_subjects`, keyed identically by
the beat's opening action, and inherits their rule: **a beat left out means the camera keeps the
angle it has.** A MOVES beat, punctuation and the side-channel tail have no pair and so no line.

**The consequence to know before touching this: every sprite on the board re-faces as the camera
turns.** `UnitMirror._refresh_facing_on_camera_turn` re-judges `flip_h` against the live camera
basis and the health cube grids `face()` it too, so a spin re-faces the whole board continuously.
That is the effect, not a side effect — it is what makes 2D-in-3D read as dimensional.

**The testing trap, and it is the claimed-camera one again.** A pass on the player's own turn
releases at the end, and the release fires the view return — so the yaw an assertion reads after
`execute_orders` is the camera coming home, not the shot. Claim the lock first (the AI-turn shape)
so the pass's own save/restore lands on `true`. The other half is non-vacuity: **an aim along a
board axis is already seen side-on from a detent**, so an axial fixture gives a case that passes
whether the camera turns or not — the first draft of `test_a_pass_turns_the_camera_to_see_each_blast_side_on`
did exactly that and survived every mutant. It aims diagonally now, and asserts the gap is real
before asserting the camera closed it.

## The camera MOVES AS ONE THING ([#520](https://github.com/Phaazoid/Godoiosis/issues/520) diff 2b slice 1, BUILT 2026-08-27)

Yaw and distance were eased from the start; **position never was.** `CameraRig3D._process` lerped
`rotation_degrees.y` and `_camera.position.z` and nothing else, so every writer that moved the rig
across the board cut. That is what the dev's scratchpad note is about — *"the camera still has a few
cases where it teleports - this should never happen, it should always be a pan"* — and it is the
same movement the tear-out needs, which is why the two are one slice.

**The rule has a SCOPE, and it is his** (2026-08-27): *"that only applies while we're on the map.
One exception we can make is the transition from the map view to the battle view — what we're
creating now. We can start with a pan, but I reserve the right to change the call on that."* So it
is not a global invariant: three writers still cut on purpose (four since #1037's grab pan), and the transition is a declared
exception rather than an instance of the rule.

**`position` became DERIVED from two channels** in this slice, `_aim + _lift`, written in exactly one
place. (Diff 2b adds a third, the flourish -- see *The camera JOLTS, SWAYS and STOOPS* below -- and #602 a fourth, the drop; the sum as it stands is [camera-language.md](camera-language.md) → *The channels*.)
- `_aim` is the point on the board. `hold_at()` snaps it, `glide_to()` pans it. A raw
  `rig.position = …` is *overwritten* on the next frame rather than half-honoured — which is a
  loud failure, and it invalidated five test fixtures that had been shoving the rig that way.
- `_lift` is how far the torn-out diorama has risen (#521). Its own channel because the two ease on
  different clocks: **board tracking under playback is HELD** — the 2D camera it mirrors already
  tweens its own travel, and easing on top of an ease is lag between the action and the frame it is
  in — while the lift is the map→battle transition and is the one thing that pans.

**Which writers glide, and which still cut.** The four the dev named are the whole glide list:
the pass-end view return (`restore_view`), both recentres (SPACE and #471's return to the acting
unit), and R. The snaps are `frame()`/`pose()` — a rig still lerping unprojects at one distance and
picks at another, desyncing every screen-space read taken on the way in — WASD, because a held key
is already continuous and easing it only adds lag, the playback mirror, for the compounding
reason above, and the middle-drag grab pan (#1037), which an ease would slip out from under the hand
(it starts from the live aim, so a drag taken mid-glide cancels the glide where the camera is rather
than jumping to its destination). All of them go through `hold_at`, so none leaves a stale target for
the ease to fight.

**THE GAP THIS CLOSED, and it was flagged at PR #568 and missed in its own build:** `_aim_over`
answers the *board's* surface, so before this the fight lifted into the diorama and the camera
stayed down watching the hole. The lift poll deliberately sits **above** `_mirror_camera`'s
playback gate: `execute_orders` clears the staging and puts the lock back in one synchronous
stretch, so a poll below the gate would never see a frame with the tiles home and the rig would
stay in the sky for ever.

**`_center_rig_on` must never be reached while the board is staged** — `BoardSpace.surface_point`
carries the staged offset and `_aim_over` does not, so a call there would lift twice. *(Correction, 2026-10-21 sweep: it is `BoardMirror.surface_point` that adds the staged offset; `BoardSpace.surface_point`, which `_center_rig_on` calls, is the unstaged frame. So the double lift does not happen as written; a call while staged would aim at the unstaged ground instead.)* Unreachable
rather than guarded there: every caller is refused while playback owns the board, and playback is
the only thing that stages anything. The objectives panel's zone rows (#955 part 3) are the one
caller that asks for itself, since that panel stays up through the pass.

**An AI move is framed across BOTH ENDS** (dev: *"instead of just centering on the unit, it should
try to show both their start and end position in the initial shot (should be doable unless super
zoomed in)"*). Two already-eased channels, no new machinery: the 2D camera travels to the
**midpoint** via `pan_to_position` — `pan_to`'s position-taking half, which the unit-taking one now
delegates to — and the rig **widens its distance** through `widen_to_fit`.

- **The follow is gone, and that is the point.** `pan_to` ended with `follow(unit)`; framing both
  ends only means anything if the camera *holds* while the walk crosses it, because following would
  drag the far end straight back out of frame. `test_the_move_phase_takes_the_camera_to_whoever_is_walking` (now `test_the_move_phase_frames_the_walk_across_both_its_ends`)
  was rewritten rather than patched — its name pinned the rule that changed.
- **`widen_to_fit` widens only, never narrows.** A short hop already has both ends in frame at the
  playback distance; pulling *in* to fit one answers a question nobody asked. `set_zoom` is the
  door, so the board's own ceiling still clamps it — which is the ticket's own *"unless super
  zoomed in"*, expressed as a clamp rather than a special case.
- **It is an EDGE, never a per-frame apply**, the same rule the playback-distance reset follows —
  originally so the wheel was the player's again for the rest of the pass, and since #602 round 4
  (the wheel is dead under playback) because the zoom is a meeting point of edges: the walk's widen,
  the stage's fit, the trained pull-in and the dolly all write the same target, and any of them
  asserting per-frame would stomp the rest. Gated on `framed_span` itself — the store the answer is
  drawn from — not on a copy of what it resolves to. *(Since #672 the edge is `ShotDirector.update`, which reports a change when a cause changes, and each framing is an arm of `battle3d._apply_shot`. The dolly is an ADDEND on the distance, not a writer of its target.)*
- **`framed_span` is a THIRD published field beside `directed_line`,** and folding them together
  would be wrong: that one is an ANGLE and this is a FIT, so one field answering both would spin the
  camera side-on to every walk.

**The testing shape, and the limitation stated rather than hidden: the ease is invisible headless.**
`_process` lands both position channels in one frame — the fourth escape of its kind in the repo,
beside `Pacing.beat`, `pan_to` and `CameraController._process` — because a suite sampling an
asymptotic lerp reads frame timing rather than the rig. So the cases pin the **decision**: a pan
moves where the camera is *heading* and leaves the camera alone, a snap moves both. That difference
is exactly what separates the four calls from the three, and it is what every mutant here attacks.

One live interaction the change surfaced: **the pointer re-picks on camera movement** (#471), so
the cell under a motionless cursor legitimately changes while the rig is in the air — a SPACE case
must read the cell it acted on *before* the flight, not after.

## The camera STAYS ([#520](https://github.com/Phaazoid/Godoiosis/issues/520) diff 2b slice 2, BUILT 2026-08-27)

Three findings from one play-check, two of them the same bug.

**Every pause in the game landed BEFORE its action** — `_execute_action_sequence`'s own comment said
so, and it was right when it was written. Then health readouts gained debris. `AttackAction.execute`
does await its lunge, its block, the knockback slide and the plummet — but the cube burst is thrown
by `UnitMirror`'s own per-frame HP poll (and by `unit_died` for a death, because `die()` emits and
`queue_free`s in one frame), flies on `HealthBlockDebris`'s own clock, and **nothing anywhere holds a
reference to it.** *(Still true of the linger. Since #602 round 4 a void death's show does wait on the cubes, through `UnitMirror.death_show_live()`.)* So the last counter killed someone and the pass cut away mid-explosion — the dev's
report, widened by his own ruling to *"every action action kind... even basic attacks knock away
health cubes and we want that focused too."*

**`linger_for` mirrors `hold_for` clause for clause**, with two deliberate differences.

- **It is FLAT** — no profile, no `is_ai`, not multiplied by `drama_of`. A hold is *anticipation* and
  scales with how dramatic you want the pass; a linger is matched to an ANIMATION that runs in real
  time whichever profile is live. Drama-scaling it would give the plain board none at all
  (`BOARD_DRAMA` ships at 0.0), which is the instant cut it exists to close. `linger_for` is the one
  line that would fork if the board ever wants its own pace.
- **Its volley branch has ONE rung** where the hold's has five: what makes a beat longer to *watch*
  is how much debris it threw, and only a death empties the grid. A shove's slide and a plummet are
  already awaited inside `execute`, so they are not waiting this needs to invent.

**`_beat_lingers` keys on the beat's LAST surviving member** where its three sibling schedules (five since: holds, subjects, lines, emphases and profiles) key on
the first. That is the whole of *one blast is one moment however many it hits*: a volley pans and
holds at its opening action, plays every member, and lingers once after the final one. Keying both
ends on `[0]` puts the pause between the first hit and the second.

**The await is REASONED, NOT PINNED, and says so at the call site.** `Pacing.beat` returns without
awaiting in a headless run — the escape that keeps every resolve-pass test off the wall clock — so
deleting the `await` leaves the whole suite green. **Measured, not assumed: 86 cases across four
suites passed with the linger computed and never awaited.** That is a property of the suite rather
than of the line, and `clear_guard_preview` three phases up already carries the same declaration for
the same reason. What *is* pinned is the table and the schedule.

### The ladder gained a floor

`HOLD_ATTACK`, and `hold_for`'s volley branch seeds from it instead of `0.0`. The dev found it as a
missing control — *"I don't see controls for holding the most common thing, a regular attack"* — and
it was worse than missing: a hit that only did damage earned `hold = 0` and took the bare base beat,
which also left every other rung a number with no zero point to be read against.

**It is not in `coda_hold`.** That answers for side-channel *verbs*, and `ActionType.ATTACK` is
deliberately its "undeclared" example (`test_an_undeclared_verb_never_shortens_the_beat`). Attack is
an entry of the panel's Actions list; in the code its numbers live in the volley branch. Different
lookups, same page.

### The Playback page, in six sections (seven since diff 2b added Camera flourish, which diff 2c then filled out)

Thirty flat rows, of which fifteen said `Hold:` and were really two different questions — six
*outcomes* of an attack, nine per-*verb* numbers — and half of which did nothing depending on a
setting the panel never mentioned. His fix, and it is the right one: *"an actions section, where
there's a dropdown with each action in it, so if we ever add more tuners per action it doesn't bloat
the page."*

**The sections cost no machinery.** `GROUP_TABS` already maps several groups onto one tab (Water does
it) and `_add_heading` already fires per group, so a section is a group name — The profile / Actions
/ Outcomes / Camera travel / The tear-out / Motion — and the only requirement is that a group's rows
stay contiguous in the table, since that order *is* the section order. *(Since #1074 the panel is built group by group in `GROUP_TABS` order through `DevWidgets.add_heading`, so row contiguity no longer matters; `_add_heading` is gone, and "Camera flourish" split into five `Flourish:` groups — jolt, sway, shots, emphasis and freeze.)*

**A battle-zoom picker sits at the top and writes the real `PlayerSettings` value.** The first dev
tool to write one. It is not a knob row and cannot be: a `PlayerSettings` value has none of
`KnobSource`'s three save shapes and needs no Save, the store being its own persistence. Writing the
real setting is what stops the panel drifting from what the player gets — and it doubles as the
page's profile filter, which is what kills the born-dead slider: **you always tune the mode you are
watching**, and a row that would move nothing is not in front of you.

**A THREE-WAY PICKER since [#647](https://github.com/Phaazoid/Godoiosis/issues/647), and its labels
are the store's own** (`PlayerSettings.options_of`), never a copy typed into the panel — the settings
page projects the same list, so the two surfaces cannot disagree about what the modes are called any
more than about which one is picked. The filter asks the MODE rather than a beat: `COMBAT_ONLY` runs
the cinematic over blows and counters, so its rows are the ones worth tuning and only `OFF` puts the
plain board's numbers in front of you.

**...and the picker FOLLOWS the store, it does not merely write to it** (dev ruling, 2026-08-28:
*"if there is a setting in both dev and player controls, I don't want them to ever disagree. If one
knob is changed and the option exists elsewhere, I want that knob changed too."*). This was a live
bug, not a precaution: `_build_playback_header` ran once at build time and nothing refreshed it, so
changing the setting from the pause menu — a **second OS window**, on screen at the same time — left
the panel showing the old mode **and the wrong column of knobs**, i.e. tuning `CINEMATIC_*` rows
while the game ran `BOARD`. A poll, not a changed signal, which is the store's own doctrine
(*"callers poll it"*) and needs no new seam; `SettingsScreen` reconciles its own controls the same
way, with `set_pressed_no_signal` so the page never becomes a second writer. The general rule is
under *Where a presentation value is authored* in `presentation-effects.md`: **one value, one store,
however many surfaces show it.**

**The `zoom off` / `zoom on` pairs were never a binary.** They are one dial measured under each of
two live play modes, and showing both branches of a fork at once is what made them unreadable. The
page shows one column. The base beat is the ragged cell — zoom-off forks again on whose pass it is,
zoom-on does not — and it stays in The profile rather than Actions, per his ruling that *"a base
value all these sliders execute against shouldn't be tied to one of the actions."*

**EVERY ROW IS STILL BUILT; the filter only sets `visible`.** Load-bearing rather than lazy: the
panel laws walk the whole tree for a row per knob and never ask about visibility, so building on
demand fails them for every row not currently showing — confirmed by mutation, which reds with
*"has no row in the panel at all — the filter is not building it"*. `TileBrushTool._set_paint_mode`
is the same idiom one panel over; `GameTool` and `MoodsTool` had only ever torn down and rebuilt, so
`DevWidgets.add_knob_row` now returns the span it appended.

**A completeness law covers the surface, which neither existing law could see.** `coda_hold`'s law
proves a verb has a *number*; it cannot prove the dev can *reach* it, and ATTACK fell through exactly
that gap. So every `MAIN_ACTION_TYPES` member must now have a hold row, a linger row, and a place in
the Action picker.

Still open on #520 at the time of that slice: the impact layer (pitch driver, shake, micro-sway) and
the follows — the rest of diff 2b, landed in the next section — plus lethality-aware direction (2c).

**A VERB THAT PUBLISHES NOTHING EARNS NO BEAT ([#931](https://github.com/Phaazoid/Godoiosis/issues/931), BUILT 2026-09-16).**
The third per-verb column, `Pacing.CODA_EARNS_AN_AI_BEAT`, and the only one that can answer *no*.
**Rev is today's one no**, because the entire presentation layer knows one thing about it — the
menu label — so its beat panned the camera across the board and then held on a unit standing
perfectly still, every enemy turn, for every chainsword that could not reach anybody. This is the
restraint doctrine at the top of this page applied to the camera itself: *"using them in the correct
places rather than everywhere makes them have more effect."*

- **It is scoped to the AI's pass, by dev ruling.** The player authored the order a second ago; an
  AI plan is being read for the first time, which is the same fork `Pacing.base_for` already makes.
  So `HOLD_REV` and `LINGER_REV` are **player-only knobs** from here on, and their Game-tab tips say so.
- **THE SKIP IS AT CONSTRUCTION, and that is what makes it reach the tear-out.** `BeatSheet.read`
  simply does not append the coda — the same move it already makes for a hold-position filler,
  *"the honest reading of a phase in which the board does not change."* *(Since
  [#1454](https://github.com/Phaazoid/Godoiosis/issues/1454) it also skips a side-channel order whose
  actor the pass felled, asking `is_inert()`.)* Because `_gather_cells`
  walks the beats, dropping one takes its actor's cell off the **stage** as well: with the battle
  zoom at its shipped `ALWAYS`, every beat is CINEMATIC, so that one cell was the difference between
  a silent pass and the full diorama — brace, flight, settle, and the same again going home. The
  `_shows_a_fight` flag (a function, `OrderExecutor._shows_a_fight`, published as `CameraController.playback_cinematic`) it clears is also what overrides the player's health-bar setting for a pass,
  so the bars stop flashing around it too. One skip, three symptoms.
- **Per ORDER, never per pass.** An AI squad that swings *and* revs still gets its diorama; the
  rev just stops adding its own cell. Pinned, because gating the stage on the pass is the obvious
  over-reach and would flatten a real fight the moment somebody in it revved.
- **The missing KEY is the sentinel**, since a bool has no `-1.0` to hide in: `get()` defaults to
  *yes* so a forgotten verb keeps playing exactly as it does today, and
  `tests/law/test_action_registry.gd` is what refuses the omission — degrade in play, red in the
  suite, the same bargain `hold_for` makes when it floors `coda_hold`'s sentinel.
- **Deliberately NOT extended to the other silent verbs.** RELOAD is the same shape and is left alone
  on purpose; the table asks the question out loud instead of answering it for him. (RALLY and
  INTIMIDATE were the other two, left alone because they moved Will, which
  [#965](https://github.com/Phaazoid/Godoiosis/issues/965) said had no board channel; #1174 retired both.)
- **What was NOT built, and why:** a persistent *revved* board marker. It fails #322's licensing
  test — a marker answering *what is this unit* may ride the health readout's gate only where an
  unconditional carrier already exists, and Rev has no art at all. That is the same ground #965
  closed the head volume on, so filing one would be the same ticket twice.

## The camera JOLTS, SWAYS and STOOPS ([#520](https://github.com/Phaazoid/Godoiosis/issues/520) diff 2b, the impact layer, BUILT 2026-08-27)

The camera had learned where to go, which way to face, and how long to stay. This is what it does
*while it is there*: it is knocked when a blow lands, it breathes while it holds a shot, and it comes
down toward eye level for a directed blast so the fight looms instead of being read from overhead.

**The FLOURISH is a third position addend, and its separateness is the design.** `position` was
`_aim + _lift`; it is now `_aim + _lift + flourish()` *(and since #602 the drop too; [camera-language.md](camera-language.md) → *The channels*)*. The first two are *where the camera looks*.
The third is not — it is a displacement laid over that, and two consequences fall straight out of
saying so. It is summed **after** `pan_limit`'s clamp, so a blow at the board's edge jolts exactly as
hard as one in the middle; and it is **never stashed**, so the view handed back at the end of a pass
is the one the player left rather than one caught mid-shake.

**One gate, and it already existed.** All three effects live only while `_view_borrowed` is true —
the flag `stash_view` sets on the claim edge and `restore_view`/`drop_stashed_view` clear. That flag
already answers exactly this question for all three claimants (a player pass, an AI turn, the burn
phase), and the look-dev scene never stashes so it never flourishes. A sway under the player's own
hand is motion sickness rather than mood; no second flag was needed to say so.

**The impact is read ABOVE the health bar's visibility gate, and that placement is the whole point.**
The instant a blow lands is `take_damage` inside `AttackAction.execute`, which `OrderExecutor` cannot
see — it awaits the whole action. *(Since #887 the executor does hear the landing, as `AttackAction.impact` → `volley_struck`, for the shock; the jolt still rides the mirror's HP diff.)* The only thing that observes it is `UnitMirror`'s HP poll, which
computes its diff and then returns early on `previous == current or not bar.visible`. The cubes are a
*readout* and rightly go when the readout is hidden; a camera jolt is not a readout, and
`HEALTH_BARS` ships **HOVERED** — so reporting below that line would leave the default settings
with no impact in them anywhere, which is [#534](https://github.com/Phaazoid/Godoiosis/issues/534)'s
bug verbatim. Sharing one observation with the burst is also what keeps them in step: the jolt and
the cubes cannot disagree about when the hit landed. *(Amended by
[#480](https://github.com/Phaazoid/Godoiosis/issues/480): the early return now compares what the
readout SHOWS, `was_shown == shown or not bar.visible`, HP plus a held fall; the jolt still rides the
live HP diff above it. The jolt and the HIT's cubes share that one observation, while a shove's fall
cubes deliberately wait for the touchdown — see "When the cubes fly".)*

**A death fires the down rung ALONE.** `die()` emits and `queue_free`s in one frame and the reconcile
skips a unit already queued for deletion, so the poll **never** observes a unit at 0 HP. Without a
second report on `_on_unit_died` the loudest moment in a pass would be the one with no jolt at all —
and because the poll structurally cannot see it, the two can never double-fire.

**Strongest wins, measured against what is LEFT of a jolt in flight** rather than against what it
started at — the holds' own rule (*the loudest single one wins, by value*) applied to an impulse.
Summing would make a three-victim volley hit three times as hard as a duel, the opposite of *one
blast is one moment*. The comparison reads the decaying **envelope**, not the instantaneous offset,
which crosses zero twice a cycle and would let any scratch win at a crossing.

**Both curves are pure and deterministic** — a damped `amp·e^(−t·decay)·sin(t·freq)` for the jolt,
two sines at an irrational ratio for the sway so the bob never settles into a metronome. Law #1 at
the smallest scale it can be asked: the same blow reads the same on every replay. World-Y only, no
camera basis — a vertical jolt is the GBA-era hit being mocked against, it cannot fight the XZ pan
clamp, and it needs no re-derivation when the yaw turns.

**The two split on the profile question, and NOT the same way.** A jolt is matched to the health
cubes bursting on their own real-time clock, so it is **flat** and applies with the battle zoom off
too — the linger's reasoning, not the hold's, since drama-scaling would give the plain board none at
all. A sway is anticipation, so it forks like drama and direction do, and `BOARD_SWAY` ships at 0.

**The pitch driver is `aim_along`'s twin and cost no new seam.** #586 had already made pitch a third
eased channel and `restore_view` already stashed and restored `_target_pitch_degrees` exactly as it
does yaw — so a directed shot writes one target through the door that exists, and the view return
undoes it. The stoop is **derived inside `aim_along` from the line already published**: one fact, two
channels, nothing to keep in step. It is measured from `board_pitch_degrees`, the board's authored
angle, which nothing in a pass moves — measuring from the *live* pitch creeps to full over a few
frames because the mirror re-solves every frame, and the strength knob then stops meaning anything.
That is diff 2a's mutant one axis over, and only a **partial** strength can separate the two.

**The claim edge deliberately does NOT square the tilt up.** It was in this slice for one run, on the
theory that a player parked at the shallow end leaves the stoop nowhere to go. Both halves are wrong:
the stoop is absolute off the authored angle, so where the hand left the camera cannot reach it — and
#586's rule is that a tilt survives everything but R, which `test_a_realign_keeps_the_tilt` pins over
`align_to_detent` itself. A beat with no aim line keeps whatever tilt it found, which is already
`aim_along`'s stated idiom for the yaw.

**The knockback follow was already built and had no law.** `pan_to(unit)` has closed with
`follow(unit)` since [#118](https://github.com/Phaazoid/Godoiosis/issues/118), `_process` re-reads
`follow_unit.global_position` every frame, and an attack beat's subject *is* its victim — so the
camera has ridden shoved bodies all along without anyone claiming it. Three correct pieces and no
case over the join is [#103](https://github.com/Phaazoid/Godoiosis/issues/103)'s shape exactly; it is
pinned now, at the decision (who is being followed when the pan lands) rather than by watching a body
fly, since the slide is headless-escaped like everything around it.

**The headless escape is on the CLOCK, not on the offsets.** Both curves are naturally zero at t = 0,
so a headless run leaves `position` bit-identical to one without this channel — which matters because
the rig suites assert coordinates, and #520 slice 1 already paid once for making a value easable
under tests whose names claim it lands. Headless refuses to *spend* time, exactly as `Pacing.beat`
does; a case that wants to watch a curve supplies the elapsed time itself.

Nine knob rows under a new **Camera flourish** section *(split into five `Flourish:` groups since #1074)* on the Playback page — its own group rather
than more rows under Camera travel, because that section is how long the camera takes to *get*
somewhere and this is what it does once it is there.

Spun out of #520 here: the **cliff follow**, [#602](https://github.com/Phaazoid/Godoiosis/issues/602),
because it is the one piece that is a build rather than a composition — both fall animations are
mirror-side Y offsets, so a unit's board position never descends and following one down needs a
vertical authority of its own. **BUILT 2026-08-29**; its own section below. Then
lethality-aware direction, which is the next section.

## The director knows the ENDING ([#520](https://github.com/Phaazoid/Godoiosis/issues/520) diff 2c, BUILT 2026-08-27)

Every `ResolvedOutcome` carries its lethality rung *before* playback starts, so the camera is not
discovering a kill as it happens — it can shoot the beat knowing how it ends. The ticket names three
gestures: *wind up, freeze mid-swing, dolly in*.

**The wind-up was already built and needed nothing.** `Pacing.hold_for` seeds at `HOLD_ATTACK` 0.25
and takes `HOLD_DOWN` 0.9 for a downed/killed/maimed beat, drama-scaled per profile — a killing blow
has held roughly three times as long as a scratch since #519. Worth stating because reading the
ticket's list literally would have built it twice.

**`Pacing.emphasis_for` is `hold_for`'s TWIN, not a rescaling of it.** That one collapses a beat's
facts to *seconds*; this collapses the same facts to a 0–1 *weight* for the camera. One number
meaning two things is the duplicate seam Law #4 refuses, and the two rankings may legitimately
disagree — a held breath earns a long pause and not much of a push-in. Same structure either way:
seeded from nothing, **loudest single rung wins by value**, so which rung outranks which is a knob
rather than a line of code. An ordinary blast earns 0 and is the baseline the rest are read against.

**Published per beat on `CameraController` beside `directed_line` and `framed_span` — a third
question, so a third field.** That one is an ANGLE, that one a FIT, this is a WEIGHT; the rig turns
it into a distance, since only the rig knows distances. Cleared on both lock edges for the reason
its neighbours are.

**Every subject-carrying beat publishes its own emphasis INCLUDING ZERO.** Absence-means-hold is
`directed_line`'s idiom and would be exactly wrong here: the camera would stay pushed in from a kill
through every quiet beat after it, and the pass would never breathe.

**The push-in is an ADDEND over the shot's base, never a `set_zoom`.** The base was the player's
distance when this shipped (the 2026-08-26 carve-out left the wheel live through a pass); since
#602 round 4 it is the DIRECTOR's own — the trained or the wide distance — and the addend shape is
what made that repeal a base swap rather than a rewrite. It re-solves from the published weight
every frame rather than accumulating, so the mirror's poll is idempotent and a beat ending needs
nothing unwound — the same shape `aim_along` has, one axis across.

**THE FLOOR IS ON THE DOLLY'S OWN CONTRIBUTION, NEVER ON THE TOTAL, and that distinction is the
whole care in this slice.** This rig has **no zoom-in floor on the wheel** by dev ruling (asked
twice, *"please remove it entirely"*) — scrolling in past the aim point takes the camera through
its target to look back, which is his call for *his hand* (since #1280 a notch SCALES the distance, so the wheel approaches without crossing; `set_zoom` is still floorless, so this arm's reason stands), and that ruling keeps its scope now that
the wheel's scope shrank: outside playback. Under playback the floor guards the DIRECTED base the
same way it guarded the player's: a base already closer than `DOLLY_FLOOR` — a trained distance
tuned tight — gets **no push-in** rather than being shoved back OUT to the floor, which would be
the push-in doing the opposite of its name on the tightest shots. Round 4 briefly deleted that arm
as "the player carve-out's leftovers" and its case went red on the spot — the arithmetic stands on
its own reason, whoever owns the base.

**`Pacing.hitstop` sits beside `beat()`** because it is a playback pause like any other — it just
spends its time by stopping the world. Three things are load-bearing: the unfreeze timer is created
with `ignore_time_scale`, or it would be frozen by the freeze it exists to end and hang the game;
re-entry is **counted**, so a volley killing two cannot have the first restore end the second freeze
and race; and the restore wrote `1.0` literally, which was correct only while nothing else wrote
`time_scale` — until #545 made `Pacing._apply_time_scale` the one writer, so a release now comes
back to the playback speed.

**It fires from the death path and needed no new plumbing.** A killing blow already reaches
`UnitMirror._on_unit_died` alone — the HP poll structurally never observes 0 HP — and that is already
where the death jolt fires. The freeze and the jolt are the same instant.

**It is GATED on playback owning the camera**, which the jolt did not need: the rig's flourish channel
is already dead unless the view is borrowed, but a time freeze is *global*, so ungated a `die()` from
any source — a dev-tool kill, a teardown — would stop the whole game with nobody watching a pass.

**The freeze and the death linger are additive, and that is the design.** `die()` runs synchronously
inside `take_damage`, so the freeze starts and the executor's `LINGER_DOWN` timer then begins while
frozen — and `Pacing.beat`'s timer respects time scale. It is correct because `HealthBlockDebris`
runs on `_process(delta)`: the cubes freeze with the timer and resume with it, so the linger still
covers the burst exactly. Deliberately **not** "fixed" with an ignore-time-scale linger, which would
desync the two.

**`report_impact` carries a KIND now, not an amplitude.** What the mirror observes is that a blow
landed and how final it was; what that is *worth* — a jolt, a freeze, both — belongs to the consumer.
Handing over `Pacing`'s shake numbers had the mirror knowing the camera's tuning table, and it is
what lets one observation drive two consequences.

**Declared cut: "freeze mid-swing" cannot literally exist yet.** `play_attack_lunge` completes both
halves of its tween and is *awaited* before `take_damage` runs, so the sprite is back at rest by the
instant the death signal fires — there is no swing to freeze mid-. What 2c ships is the **impact
freeze**; the anticipation freeze needs frames to freeze between, which is
[#603](https://github.com/Phaazoid/Godoiosis/issues/603). *(Half of that premise moved with
[#480](https://github.com/Phaazoid/Godoiosis/issues/480): the lunge now returns at its PEAK and the
payload lands there, so the attacker is mid-swing when the death signal fires. Whether the impact
freeze now reads as a swing held at its top is an eye check nobody has made; the anticipation
freeze is still #603's.)*

**Superseded, not forgotten:** #520's original scope named a *keyframe/segment layer over `pose()`*.
It was never built and is not owed — the published-fact channels (`directed_line` / `framed_span` /
emphasis) are what a director turned out to need, each one fact the rig derives its own answer from,
and `pose()` stayed the authored-shot door it was.

Eight knob rows joining the Camera flourish section.

## The profile is a fact about a BEAT ([#647](https://github.com/Phaazoid/Godoiosis/issues/647), BUILT 2026-08-28)

The battle zoom gained a third setting — **off / combat only / every action** — and the third one is
what forced the shape. *"Combat only"* is the dev's own wording: *"actions where a unit is actively
dealing or taking damage."*

**Which beats count is a ruling, not a derivation** (dev, 2026-08-28). `VOLLEY` and `TURNOVER` are
combat; `MOVES`, `CODA` and `CELL_EFFECTS` are not. The turnover is the case his wording did not
settle and it lands on the combat side, because the act break where the defending line raises weapons
is punctuation *inside* a fight — dropping to plain for it cuts the exchange in half between an attack
and its counter. `CELL_EFFECTS` is the edge that could have gone the other way (a unit standing in
fire *is* taking damage) and stays plain rather than reversing a standing call: the environment pass
forks on neither profile nor faction, because the board acts there. *(`CELL_EFFECTS` was retired by
[#1498](https://github.com/Phaazoid/Godoiosis/issues/1498) stage 2: a volley's tile changes land with
it (`ResolvedPlan.play_landing`), so there is no environment beat any more.)*

**`Pacing.active_profile()` is DELETED, and that is the load-bearing half.** It answered for a whole
pass, and once `COMBAT_ONLY` exists there is no such answer — a move and the volley after it run
under different profiles. Left in place it would have been a seam that quietly *mis-answers* rather
than one that fails, which is Law #4's late failure. `Pacing.profile_for(beat)` replaces it: the one
collapse from (mode, beat) to a profile, `duration_for`'s shape one question over.

**The gate lives in the SCHEDULE BUILDERS, not the executor.** `OrderExecutor` already built per-beat
dictionaries keyed on each beat's opening action, so the profile is computed there and published as
**`CameraController.beat_profile`** — the fourth field of the trio #520 established (an angle, a fit,
a weight… and now the cause). `_execute_action_sequence` needed no change at all. *(These ordinals collide across sections; the published fields as they stand are listed in [camera-language.md](camera-language.md) → *The grain: five doors*.)*

**The rig has no beat in hand, which is what the published field is for.** `CameraRig3D` mirrors it
and every flourish channel scales through it *(all but the jolt, which is flat across profiles by design — `Pacing.SHAKE_*`)*. **The sway is why the field exists**: the angle and the
weight are published per beat and could in principle have been filtered at source, but a sway is a
*resting* behaviour polled every frame while the view is borrowed — nothing else about a quiet beat
would ever tell the camera to stop drifting.

**A FIFTH field joined it for the health readout (2026-08-28), and the split is the point.**
`playback_cinematic` answers *does the pass now running show a fight* — the PASS level, where the
four above are per BEAT — and it exists because **`beat_profile` structurally cannot answer "is a
zoom happening right now"**: it is held between passes on purpose, so it reads CINEMATIC for ever
after the first clash, and it drops to `BOARD` for any unframed action inside a pass. Held is right
for a value the rig SPENDS every frame and wrong for one a reader GATES on, which is why the fifth
field is a field rather than a second read of the fourth. It is cleared on both edges of
`set_playback_locked` beside the line, the span and the weight, so its lifetime is the pass's.

**The lines and weights beside it are deliberately NOT filtered.** All four `BOARD_*` values ship at
`0.0`, so a plain beat publishes its angle and its weight and they land at zero strength. That keeps
the fork in one place *and* keeps the BOARD knobs reachable — dial `BOARD_SWAY` up and a plain beat
sways, which is the *"the shape exists but is dialled out rather than absent"* rule `Pacing` already
states. Filtering the schedules instead would have made those four sliders move nothing, i.e.
manufactured the born-dead slider the Playback page's own filter exists to prevent.

**The conversion had a silent failure mode, and the fix was a rename.** `is_on` is
`bool(value_of(...))`, so a caller left behind by the boolean-to-choice change would compile and read
`COMBAT_ONLY` as full cinematic; `set_on` would write a *bool* into a choice row, which `choice_of`
reads back as `int(true)` = 1 and `load_state` re-reads the same way, so the wrong value survives a
relaunch consistently wrong. `BATTLE_ZOOM` → **`BATTLE_ZOOM_MODE`** makes every stale caller a parse
error instead — #418's own trick, which was doing that conversion's safety work without saying so.
The general guard landed with it: **the typed façades now refuse the other kind's row**, so the next
conversion does not depend on remembering the trick, and the writers refuse outright rather than
degrade (a bad read is one wrong frame; a bad write is a cfg the player carries between sessions).

## The fight TEARS OUT of the board ([#521](https://github.com/Phaazoid/Godoiosis/issues/521) slice A, BUILT 2026-08-26)

The ground a fight happens on lifts off the board into a diorama and thuds back when the pass ends.
This slice is the **seam and a static tear-out** — no rise off the top of frame, no white-out, no
one-by-one slam. What it buys is the question every later slice depends on: does the reconstruction
read right?

**One question, one answer: `BoardSpace.staged_offset(cell)`.** The dev's ruling on #410 puts it
here — *answered where `BoardSpace` is already consulted*, never in a separate diorama scene, which
would be a second answer to where a thing renders. `Vector3.ZERO` is the board, so every reader is
inert on a board that has never staged.

**It makes `BoardSpace` stateful for the first time**, and that is declared in its own header: the
file was pure arithmetic. A `Staging` class it delegated to would be two names for one fact.
`Pacing` and `PlayerSettings` are the precedent, and #449's hazard comes with it — a static outlives
a suite, hence `reset_for_test()`.

**Two mechanisms honour that one answer, and the split is forced by the engine.** A **GridMap cell
cannot be offset individually** — it is a lattice — so:

- **The ground routes to a second `GridMap`** (`$StagedBoard`), same mesh library, same `cell_size`,
  same cell coordinates, with the displacement as its **node transform**. A staged cell's column is
  written there and cleared from `$Board`, leaving the socket the exit thuds back into. Because both
  share one lattice, **the reconstruction is exact by construction** — board-relative geometry,
  horizontal and vertical, with no arithmetic to get wrong.
- **Everything else adds the offset at its own placement site** — and there are far fewer than there
  look to be. `BoardMirror.surface_point` is the one seam every prop, flame, cover cluster and state
  marker in that file is placed by; `OverlayMirror._anchor` is the one seam every marker gets its
  transform from. Units are the exception that proves why the offset is its own question:
  **`UnitMirror` places horizontally from PIXELS, not from `BoardSpace`**, so an offset hidden
  inside `surface_point` would have lifted a unit vertically and left it behind horizontally.

**A sprite's CELL is still a board fact.** `UnitMirror` reads it *before* adding the offset —
reading it off the displaced point would name a cell in the sky.

**...and that seam places a prop's ROOT, which is not the same as placing its PARTS
([#992](https://github.com/Phaazoid/Godoiosis/issues/992), 2026-09-16).** A tuft is the one prop
whose plants each sit at their own point on the cell, so each carries a LOCAL lift measured against
the cell's surface — and it read that surface through `surface_point`, i.e. through the tear-out.
Root up 40, every plant down 40: the ground rode into the diorama and the grass stayed standing on
the board, for the whole stage. **A delta under a displaced root must be asked entirely in the BOARD
frame** (`BoardSpace.surface_point`, never `BoardMirror`'s), which is also the arithmetic #342 wrote
before the tear-out existed — the comment on that line stayed true while its premise was falsified
underneath it. The Burrow cover bumps are the same decomposition and were never wrong, because they
leave their y at zero and let the root carry everything.

**A MAIN ACTION is what tears the board open — movement never does** (dev, on playing it:
*"there have to be main actions at play. Movement by itself doesn't do it."*). `BeatSheet.cells` is
therefore what main actions touch: an attack's origin, its aim, the blast's **whole footprint** (occupied or not —
[#754](https://github.com/Phaazoid/Godoiosis/issues/754): a volley's members all share one aim cell, so
reading the aim alone left a line's far victims and the ground under the beam on the board), its
knockback flight and terrain deposits, plus the actor and target of every side-channel verb *(and since #367 part 2B both ends of every tether a blow ends or begins)*. Asked of `BaseAction.is_main_action()` rather
than of `SIDE_CHANNEL_ORDER` membership — the two lists agree today and nothing pins that they must.

**The GATE falls out of the SET rather than sitting beside it**: no main actions means no cells
means nothing lifts. That is one rule, not two, and it is why `_stage_the_fight` asks whether the
fight's cells are empty **before** the bystanders flag adds anything — asking after would let the
feels-test put move-only passes back in the sky, which is the exact thing it exists to be judged
against.

What this replaced was a sweep over every cast member's standing cell, and the symptom was a hole
in the board at the end of every move. It was also a Law #4 duplicate: whether a *non-fighter's*
ground comes along is the feels-test flag's question, and the cast sweep was a second answer to it.

**The tear-out waits for the walk.** An attacker's `origin_cell` is its *post-move* cell, so staging
before the move phase makes it walk toward a hole and pop into the sky on arrival. The board is
where you move; the diorama is where you fight.

**Staged on the profile too, so #521's law is a property rather than a promise** — nothing stages
under `BOARD`, and `tests/presentation/test_staging.gd` asserts zero displacement for **every
painted cell** after a plain-board pass, read off the seam directly. Since
[#647](https://github.com/Phaazoid/Godoiosis/issues/647) `_stage_the_fight` asks the **sheet** rather
than taking a profile: the tear-out is once per pass, so the question is whether this pass has a fight
in it at all — which under *combat only* is the same question as "does any beat run cinematic", and a
pass of nothing but walking stays on the board.

**The feels-test fork is one bool**, `Experiments.Flag.DIORAMA_BYSTANDERS`: off stages the cells the
fight touches, on adds the ground every other unit stands on so the diorama keeps its spatial
context. A session-scoped dev toggle — one of the two gets deleted once it has been played. *(It is not session-scoped: Experiments flags persist to `user://experiments.cfg`. Both arms are still live and no ticket tracks deleting one.)*

**The camera goes up with it** — built in #520 diff 2b slice 1 above, not here. Slice A shipped
without it, and the section above says why that gap was invisible from inside this one.

### ...and it TRAVELS there ([#521](https://github.com/Phaazoid/Godoiosis/issues/521) slice B, BUILT 2026-08-28)

Slice A moved the tiles instantly. Slice B gives them the journey: they leave their sockets, a
white-out covers the swap, and they slam into the diorama **one at a time in the order their owners
act** — which cost nothing to get, because `BeatSheet._gather_cells` already appends in playback
order. The ticket's "quietly foreshadowing who acts first" was a property of the set all along.

**`StagingFlight` is the schedule, and the schedule is the contract.** Pure and static — cells and
knobs in, times out. `OrderExecutor` awaits its total while the 3D host renders its progress, so the
two sides read *one artifact* rather than each deriving its own from the same knobs; that is the
difference between agreeing and agreeing until one is edited. It is also the only part a headless
test can watch, so the cases pin the schedule and the decisions and the travel is a play-check.

**Flight is an OVERLAY, never the stored state.** `stage()` still writes the landed board and the
flight is a transient delta on top of it, so a run with no driver — headless, the plain board, a bare
fixture — never populates it and reads exactly what it read before slice B existed. Every slice-A
assertion passes untouched, which is the property that had to hold. The executor ends the flight the
moment its await returns, because headless nothing ever advanced it and the fight would otherwise
play out over a board still sitting in its sockets.

**The stagger is DERIVED, not authored.** A fixed per-tile gap reads well on a four-cell skirmish and
costs seconds on a twenty-cell brawl, and this plays on *every* Execute — so the arrival is given a
window it must fit inside and the gap is whatever fits, capped so a small fight still gets a punchy
one-two-three.

**A tile in the air gets its own GridMap.** A cell is a *column*, and a node transform is the only
thing that carries a whole stack; one map is one offset, so tiles arriving at different moments
cannot share the landed lattice the way the settled ones do. `_other_map` became `_maps_besides` in
the same breath — a name that quietly stopped being true the moment a column could be in three
places, where the failure would have been a tile drawn twice.

**The version bumps on LANDINGS only** *(and on `begin_flight`; since #602 round 6 on `_end_flight` too)*. `OverlayMirror` rebuilds every standing prop when
`staging_version` moves, so bumping per frame would rebuild the board on every frame of the
transition. Landings are discrete and travel is not. Units ride, because they are per-frame
reconciles and read the offset already, and fighters arriving standing on their own ground is the
shot.

> **...and a tile no longer flies BARE ([#893](https://github.com/Phaazoid/Godoiosis/issues/893),
> 2026-09-18). The version rule above is untouched; what changed is that it was never the whole
> answer.** This paragraph used to end *"so a tile flies bare and is dressed the instant it is
> home"*, and that was a real cost the dev reported twice — first a burning tile's flame, then *"tall
> grass and fire on tiles don't follow platforms up and down… when the platforms fall, these objects
> stay in middair."* **The mistake was treating REBUILDING and PLACING as one act.** What #521
> measured and rejected was the full-board rebuild (drop the node, `_make_prop` it again); a
> `position` write is not that, and `BoardSpace.staged_offset` was already live every frame of the
> flight — nobody was asking it. `BoardMirror.reseat_cell` is that ask, called from
> `_sync_flight_maps`, the loop that already moves the ground: **one line answers "where is this
> column right now" for the column and for everything standing on it**, so a flame cannot end up on
> a different schedule from its own tile. It touches no version and drops nothing.
>
> One line was enough only because of [#992](https://github.com/Phaazoid/Godoiosis/issues/992): every
> standing node's parts are LOCAL deltas under a root carrying the whole of `surface_point`, so the
> root IS the answer and a tuft needs no case of its own. **The generalizable form: "invalidate more
> often" and "re-read the number" are different prices, and a gate written against the expensive one
> silently forbids the cheap one too.** #893 itself ranked parenting the flame to the flying column
> first and that was the wrong order — `_flight_drawn[cell]`'s GridMap is freed the moment the cell
> lands, so it cannot own a prop that outlives the flight.
>
> **Still true and still declared: a FILL layer carries no staged offset at all.**
> `BoardOverlays.set_cells` → `_marker_transform` never adds it, so a move/reach/aim fill on a staged
> cell draws on the board forty units under the diorama, staged *or* flying. Invisible because
> playback clears the overlays before the tear-out, which is why nothing has reported it; markers are
> fine, reading the offset live through `_anchor`.

**The camera's height became its own published fact.** `camera_lift()` equals the diorama at rest and
differs during exactly one window — the one that needs them apart, since the cut treatment puts the
camera over empty sky *before a single tile is there*. A third field beside the angle, the fit and
the weight; one field answering two questions is what spins a camera side-on to a walk. *(`camera_lift()` is a `BoardSpace` function, not a `CameraController` field; and since #602 round 7 it also differs on the exit, where the camera drops under full white before the stage clears.)*

**The white-out reads [#217](https://github.com/Phaazoid/Godoiosis/issues/217).** The timing is
identical either way — deliberately, since the schedule is shared with the executor — and what
changes is the **curve and the peak**: eased and muted instead of linear and white. That cap is a
`const` and not a knob, alone among this slice's feel values: a slider that could return it to full
would repeal the accessibility promise it exists to keep.

**One Experiments flag, and it gates the SHOT alone** *(since #602 round 7 it also chooses where the entry flash starts, `StagingFlight.flash_anchor`)*. The travel is identical in both arms — a tile
always runs between its socket and the diorama — so `DIORAMA_CAMERA_CUTS_AHEAD` decides only where
you watch from: cut ahead to the empty sky and watch the fight assemble, or travel up with the
tear-out and watch the board come apart. Everything else is knobs, which reach both arms and every
blend between them. The cut is sanctioned rather than a violation: #520's never-teleport rule is
about the map, and the dev carved this transition out of it by name (2026-08-27).

**FOUR HELD BEATS, because the travel alone still cut straight from one thing to the next** (dev,
2026-08-28, after playing it: *"the action starts the moment all the tiles slam up, I want a pause
there too"*, and *"we love drama"*). The board **braces** intact before it comes apart; the camera
holds on **empty sky** before the first tile rises into frame; the assembled diorama **settles**
before the first blow; and it holds once more on the **aftermath** before the tiles go home. Each
dials to 0 for the hard cut back. *(Since #1132 round 3 the brace and the aftermath run through `OrderExecutor._settle_then`, so they wait at least `Pacing.CAMERA_SETTLE` whatever their own knob says; only empty sky and settle still reach 0.)*

The empty-sky beat is a **lead on the schedule, not a wait before it** — the white-out is drawn off
that same clock, so stopping the clock would stop the flash with it. The exit asks for no lead,
because the diorama is already there and its own beat is the aftermath.

**THE TIMINGS ARE THE DEV'S, MEASURED IN PLAY, AND THEY OVERRULED THE FIRST CUT BY ROUGHLY 5x.**
Slice B shipped with values an order of magnitude smaller and a comment saying they were "budgeted
small on purpose" because this plays on every Execute. He **maxed four of the seven sliders** and
said it was still short. The reasoning was not wrong about the cost — it was wrong about what the
cost buys: this is the moment a fight becomes a set piece. Ceilings were raised to leave headroom
*above* where he landed rather than to bracket it. Measured at his settings, the non-fight
transition runs **6.9s for a two-cell skirmish and saturates at 11.9s from eight cells up** — the
derived stagger is what stops it growing past that.

**A SLIDER CAN BE PERFECTLY WIRED AND STILL BE DEAD, and this arc found its own instance.** He moved
"Camera holds with the board" from 0.15 to 0.95 and nothing happened: that knob is only read when
the camera-cuts-ahead experiment is **off**, and it defaults **on** — which his `experiments.cfg`
confirmed he had never changed. The beat he was reaching for did not exist, so it was built as its
own row (empty sky) rather than by making one knob answer two questions. **When a dev moves a
slider and reports no change, check the gate before checking the wire.**

~~Still open on #521: strata on the cut edges, which is art-pass work.~~ *(#521 closed 2026-08-29 with strata a declared cut, deferred to the art pass; the art pass, #140, closed 2026-10-08, and nothing tracks strata now.)* The **dust shockwave** — which
was indeed the project's first particle system — shipped as
[#656](https://github.com/Phaazoid/Godoiosis/issues/656) on 2026-09-04, with one correction to the
ask: the EXIT thud is the half that cannot be seen, since the camera holds at the diorama through
every exit landing (round 7, below) while the tiles fall forty units away from it. The effect is
direction-blind and the ENTRY slam is where it reads. See `presentation-effects.md` →
*A PARTICLE is one emitter told where to spawn*.

## The camera RIDES A BODY DOWN ([#602](https://github.com/Phaazoid/Godoiosis/issues/602), BUILT 2026-08-29)

A unit shoved off a ledge or into a void falls, and the camera used to watch it go from the lip. The
sibling item this was spun out beside — knockback follow — cost nothing, because a shove writes the
unit's own `position` and `CameraController._process` has re-read `follow_unit.global_position` every
frame since #118. **A fall is invisible to exactly that mechanism**: both fall animations are
mirror-side Y offsets (`MovementComponent.plummet_depth`, `landing_fall_depth`), folded into the
sprite's stand height by `UnitMirror`, so the unit's board position never descends and the camera
dutifully follows a body the board thinks has already arrived.

**Two premises in the ticket were stale by the time it was built, and the shape reads differently
against the code.** The aim is *not* Y-zeroed — `battle3d._aim_over` has re-derived it from
`BoardSpace.surface_height_at` since 2026-08-23, so the aim already tracks board height; it tracks
the **surface**, which is exactly why a fall escapes it. And vertical authority no longer has to be
invented: `camera_lift()` is a driven channel since #521 slice B. The ticket's refusal to *reuse*
that lift stands and is still right — it is per-**cell** staging, a GridMap's node transform, and a
falling unit is not a cell — so this is a fourth addend beside it rather than a second tenant.

### One arithmetic, two readers

`UnitMirror.stand_height` / `fall_depth` / `cell_under` are lifted verbatim out of `_sync`. The
camera reads the same numbers the sprite is placed by, because **a second spelling of this exact
fall is what #472 was filed for** — that bug was the preview and the playback asking the same
question two ways. `fall_depth` is `stand_height` read from the other end (surface minus stand), a
subtraction rather than a fourth branch, so the two answers cannot drift.

There are **three** vertical animations, not two: beside the void plummet and the cliff drop, an
airborne shove holds a body *above* the ground it sails over. So the depth goes negative, and the
camera floors it at zero — **a declared cut**, not a guard. Riding that upward is a different effect
nobody asked for; it is one `maxf` away if anybody does. *(Repealed in round 4 below: the drop channel now runs negative, so an airborne or higher-standing subject aims the shot up, and below zero `recovered` eases both ways.)*

### The channel is asymmetric, and that is the design

`CameraRig3D.recovered` is pure and static like the shake and the sway, but it is a curve over the
**gap** rather than over time. **Down lands at once** — the camera is chasing a body at nine cells a
second, and any easing at all is lag, which is the defect. **Up is eased**, on its own knob rather
than the rig's glide, because the climb back is nobody's animation but the camera's own; a slow one
is also what keeps the camera deep in the pit while the death jolt and the down-beat's linger play
out over it. Polled and re-solved every frame like the dolly, so a fall that ends — including by the
faller being freed — simply stops publishing and there is nothing to remember to undo.

**A beat at the bottom** (dev call): `plummet()` holds at full depth before the body is removed,
**inside** the flag rather than at the call site, because the depth is what the camera is riding —
clearing it first and then waiting would have the rig climbing out during the very pause the pause is
for. Void falls only; a cliff drop lands on ground and the shove carries on.

Four knobs under a new **The cliff follow** section on the Playback page *(six since #1104 and #1171 added the hang and the snap hold)*. **Flat across profiles**,
on the linger's reasoning rather than the sway's: a fall is an animation running in real time
whichever profile is up, and the body leaves the frame just as thoroughly with the battle zoom off.
The dial-out is the strength row, not the profile.

### The bug the fixture found, and the law in it

**A board swap mid-fall left the rig under the new board for ever.** `frame()` calls
`drop_stashed_view()`, so `restore_view` early-returns and never runs; the drop is polled *below*
the playback gate, and a swap releases the lock — so nothing at all closed the channel. **A channel
polled below a gate needs a door on every path that ends that gate, and the ordinary release door can
early-return.** `drop_stashed_view` is that door, and it **cuts** where `restore_view` **climbs**:
two doors for two meanings — a view handed back to someone who was watching, versus a pit on a board
that no longer exists.

It was found by `SharedBoard`'s leak fingerprint, not by reasoning: every fall case leaked the same
three cells into the next one. That is the fixture doing the job it was built for — a diff the reset
door cannot reach is a channel with no reset door.

### Round 2 — what a ten-level pillar found (2026-08-29)

The first play-check of the battle zoom on genuinely tall terrain, and it broke two ways at once.
The frame was **entirely empty for the whole tear-out**, and both causes were #521's.

**Nothing aimed the camera at the fight before the ground moved.** `_stage_the_fight` is the first
thing a pass plays, and `_frame_the_walk` returns early on an EMPTY span — which is exactly what a
hold-position queue produces. So seven to twelve seconds of brace, flight and settle played over
wherever the player had left the view; on the report, fifteen cells away. It pans to the fight's own
bounding-box centre first, at `PLAYBACK_PAN`, before the brace.

**And the aim took the height of the wrong ground — which is Law #4 with the two answers written a
month apart.** The rig's height is `aim + lift`, and the *lift* channel has carried the rule in its
own comment since #521: *"the whole stage, never the cell under the camera: the diorama is one thing
at one height, and asking per cell would dip the camera every time a pan crossed unstaged ground."*
The AIM never applied it — it read `surface_height_at` under the *camera*. On flat ground those
agree by accident, which is why it shipped; on a fight at the top of a ten-level pillar the diorama
sits at the pillar's surface plus the lift while the camera sat at the plain's surface plus the lift.
**The rule existed, was correct, was written down, and governed one of the two channels that answer
the question.** It is also the second-order jerk the dev reported: a pan crossing the pillar's edge
stepped the camera by the pillar's whole height. The staged branch of `_aim_over` became the one
answer (round 3 called it `_staged_surface()`; round 4 folded the latch into `_mirror_camera`'s
publish edge and re-keyed it on `shot_cells` — see Round 4 below). *(Since #672 the key is ShotDirector's edge: `_apply_shot`'s STAGE arm calls `_solve_stage_height` once per changed stage, and the `_stage_cells_solved` latch is gone.)*

**Round 3 corrected what that one answer reads.** The first version averaged the surface of every
**staged cell** — and `BeatSheet._gather_cells` puts the whole **knockback path** on stage. That is
right for the *ground* (a shoved body has to land on something) and wrong for the *shot*: a shove off
a pillar tears out the pillar top **and** every plain cell the body crossed, so the average sits
between them and the camera stares at the wall with the fight above the frame — worse the further a
body is thrown. The dev's words are the fix: *the units need to be at the center.* It reads the
ground under the **units on stage**, plus `Pacing.STAGE_AIM_LIFT`, because "centred" on a sprite is a
feel value and aiming at feet leaves them high.

**And it is LATCHED at the tear-out** (dev: *stage height held, dip for a fall*). Bodies get thrown
during a pass, and a live re-solve would find them standing on whatever ground they landed on and
walk the whole diorama's shot down after them. The stage's height is decided when the ground leaves
the board; only the cliff follow moves the camera after that.

**Two mutants survived before that paragraph was true.** The first draft claimed the latch stopped a
fall being double-counted; it doesn't — deleting the latch left every case green, because the height
is read off the *ground* and a falling body's ground doesn't move. The second claim, that the ground
read was what bought it, also stayed green — because the latch settles the height *before* anyone
falls, so ground and stand-height agree exactly at the only moment either is evaluated. **A latch
makes every choice behind it unobservable**, which is worth knowing before writing a case that claims
to pin one. The ground read is kept for what it means, and the comment says outright that no test
covers it.

### ...and the fall stops hugging the wall

The dev watched a shoved body **sink through the rock** for two and a half seconds and then snap
sideways. `_slide_to_next_cell` travelled a dropping segment in two halves, stopping at the
**midpoint of the shared edge** — i.e. exactly in the boundary plane, half inside the wall — falling
from there, and running the leftover half-step afterwards: eight pixels in a sixteenth of a second,
which is the "teleports into its centered position" he saw.

The body **steps clear into the landing cell and then drops** (dev's call). `_step_off` is one
function rather than a leg plus a fall because the two are only correct together: the fall flag has
to be raised *before* the step so the height is owned at the lip's level while the body clears the
wall. Without that the mirror falls through to its ground branch mid-step, and a *tumble* sinks
while a *flight* pops back to the launch surface.

**The sharp edge underneath it: the midpoint of two adjacent cell centres lands exactly on their
shared boundary, and `floori` resolves an exact boundary to the `+` side.** So the cell under the
sprite read as the cell being *left* for a shove north or west and the cell being *entered* for one
south or east — a symmetric-looking operation that was direction-dependent, and therefore wrong half
the time and invisible the other half.

### The rest of the fall: follow a bit, stop, then the bricks come up

The dev's shape for a death in a pit (2026-08-29): *the camera follows for a bit, then stops and the
unit keeps falling off screen, and all we see after — after a beat — is the health bricks exploding
from under the camera's view.*

The follow ceiling ships at **3 cells** rather than the whole 8-cell plummet, so the body genuinely
leaves frame; `PLUMMET_HOLD` is the beat; and the death burst rises into the bottom of the shot.
Legitimate rather than a cheat — the cubes already leave the readout's *sockets* rather than a
body, and they are a descriptor, not debris with mass.

Round 2 anchored that burst by re-deriving where the camera stopped from the body's own fall
(`Pacing.followed_fall` of the depth), reasoning that one spelling shared with the shot could not
drift. **It was a second BASE even as a single spelling** — the shot hangs off the *stage's*
height and the body off the *void's lip*, and on a fight staged above a pit those differ by the
whole cliff (5 units on the pillar board), so the cubes burst below the frame at every slider
setting while every number agreed with itself. Round 4 replaced the arithmetic with the fact:
`UnitMirror.frame_floor` is a callable the host wires (the `report_impact` shape) answering *where
the bottom of the shot IS*, and the burst is raised to it — `PLUMMET_BURST_UNDER` is a **const,
not a knob**, on `WHITEOUT_SAFE_PEAK`'s reasoning: a slider that could push the death show out of
shot would quietly repeal the invariant this round exists to keep (*"I'll always want the death
cubes in shot"*). `followed_fall` died with its last caller.

**Round 6 corrected what the callable ANSWERS.** Round 4 measured a fixed margin below the rig's
own height — the frame's CENTRE — and at this game's narrow fov that is inside the frame, so the
burst's staggered march assembled a full health grid on screen before a cube launched (*"a full
health bar appears on screen, and explodes. That kinda ruins the effect."*). Where the bottom
edge actually IS for a downward-pitched camera is `CameraRig3D.frame_drop`:
`D·tan(fov/2) / (cos p − sin p·tan(fov/2))`, and the recession term in the denominator is the
whole correction — the frame's bottom lands on ground FARTHER from the camera than the aim point,
so the tempting `D·tan(fov/2)/cos p` (round 5's formula, reverted with it) reads ~30% shallow at
the shipped pitch and puts an "off screen" anchor inside the frame. Round 6 fed it the LIVE
camera; **round 8 corrected that to the SETTLED one** (`settled_frame_floor`, which replaced the
live `frame_floor_depth` with its only caller; both became `frame_floor(SETTLED)` at #670) — the
live frame is transient, and a body dying mid-ease left it still descending onto the anchor; the
targets are the deepest the frame can get.
`PLUMMET_BURST_UNDER` (now 0.5 cells) is the margin UNDER that edge, still a const for the same
reason.

### The camera comes home before the tiles do

A pass whose last blow knocked somebody into a pit ends with the shot still deep below the board, and
the climb is *eased* — longer than `TEAR_OUT_AFTERMATH` — so the board used to start reassembling
mid-climb. The exit now waits on the rig's own published depth
(`CameraController.fall_depth`, the one fact that travelled rig → playback down that channel until
#1132's `view_arriving` joined it) rather
than on a beat of its own, which would be a second answer to how long the climb takes and would
disagree the moment the rate knob moved. Since round 4 the same wait covers the death show too —
the depth stays published until the last cube lands — and the exit's return pan restores the WIDE
shot before the tiles drop, so a pass ends on the full battle view it opened with.

### Round 4 — the playback director (2026-08-29)

The pillar board's second play-check turned four complaints into one ruling: *"The **only**
controls a player should have during battle zoom is the ability to skip it. Otherwise, we are
presenting the player a presentation. We control the camera, fully. Their zoom gets overridden,
period."* That RESTORES #520's own Done-when (*"manual camera input is suppressed for the
duration"*) after the 2026-08-26 carve-out had left the wheel live under playback — a ruling's
scope narrowing back to the player's own hand, outside playback, where the no-floor rule still
holds untouched. The skip is [#545](https://github.com/Phaazoid/Godoiosis/issues/545)'s build; the
wheel died here (`zoom_input_enabled` rejoined the same predicate that gates orbit — one question,
one answer, both halves).

**Two shots, and the states are facts already published — no new enum.** `follow_unit` valid is
the TRAINED close-up (`Pacing.TRAINED_DISTANCE`); a non-empty `shot_cells` is the WIDE
establishing shot (the playback distance widened until the staged volume fits); neither is the
plain mirror. *(#672 below made these named rows of `ShotDirector.Shot`: a non-empty `shot_cells` is STAGE, and WIDE now names the plain `playback_distance` base. "WIDE" in this round means today's STAGE.)* `Beat.subject()` was already the victim and `pan_to` already ends in `follow()`, so
the tumble follow the dev asked for (*"a close up of that unit's tumble, all the way through"*)
was three-quarters built — what round 4 added is the VERTICAL half: the trained shot rides its
subject through **every** fall. A landing fall is ridden to the ground (the round-2 clamp that
held the camera at the lip is repealed — its test's NAME pinned the old rule and was rewritten
with it); a void plummet is ridden to `CLIFF_FOLLOW_MAX` below the lip and held; a subject
standing above the stage's mean aims the camera UP (the drop channel runs negative, eased through
its whole negative range — below zero there is no fall, only a re-frame). `CLIFF_FOLLOW` (the
fraction dial) died with the ruling: a slider that can hold the camera at the lip is a slider that
can repeal it.

**The stage is PUBLISHED before the pan.** `CameraController.shot_cells` is the fourth published
field beside the angle, the fit and the weight — a PLACE — set by `_stage_the_fight` before its
`pan_to_position` and cleared with the staging, both edges of the lock, and the exit. Gated on
`BoardSpace._staged` (filled only at `stage()`), the whole approach hugged the terrain under the
moving centre — on the pillar board that is frame centre climbing a five-unit cliff face mid-pan,
which is what *"the camera just kinda stares at the wall before whiting out"* was. The stage
height solves ONCE per publish off the published cells (the round-3 latch, re-keyed; the claim
edge resets the key so two passes staging identical cells still each solve fresh), and the WIDE
fit reads `_shot_volume` — every staged cell's surface, not a corner pair, because the tallest
ground in the middle of a stage is exactly what corners miss.

**The death show is event-gated, never timed.** The camera used to start climbing the frame the
body was freed — racing the burst it was holding for, and winning at every `CLIFF_RECOVER`
setting, which is why the dev's linger tuning could never bring the cubes back (raising a RATE
knob shortens a linger; the panel now says HIGHER IS FASTER out loud). Now `UnitMirror` arms
`death_show_live()` at a void death's burst and clears it when the last cube lands
(`HealthBlockDebris.live_count()`, the debris' own fact); `battle3d._death_show_depth` holds the
last depth the body published for exactly that long, and the tear-down's camera-home wait covers
the whole show for free. Doors on every path that ends the gate, as always: the claim edge and
`drop_stashed_view` zero the held depth, so neither a fresh pass nor a board swap inherits a dead
show's pit.

Laws this round paid for: **a single spelling can still be a second BASE** (the burst above — the
two-base gap was invisible on flat ground and the whole cliff on a staged fight); **a repealed
ruling's arithmetic may stand on a reason the ruling never named** (the dolly floor's
contribution-cap survived the wheel it was written for; deleting it with the carve-out went red
inside the round); and **a knob whose store is re-pushed every frame is only tunable at the
store** (`HealthBlockDebris.lifetime` is overwritten from `block_lifetime` per frame — the
born-dead-slider guard, read from the other side).

### Round 6 — the end of a flight announces itself (2026-08-30)

Round 5 re-timed the exit flash onto the teleport and re-anchored the burst; the play-check came
back *"now it's buggy"* with five reports — after the rise-up, **the platforms the fighters stand
on disappeared**. The board data was intact and a headless replay of the exact battle was clean,
which is the fingerprint of a RENDER hole rather than a board one; the bundle was reverted whole
(playability first) and this round landed the two real defects it had been sitting on, plus the
instrument that would have named them in the first report.

**The race: the executor's transition await and the last landing cross `total` on the same
frame.** `_play_transition` awaits a `SceneTreeTimer` cut to the schedule's total while
`advance_flight` walks the same clock per frame — one length, two clocks, and the order inside
the crossing frame is scheduler whim. Timer first → `end_flight_now()` cleared the flight with
**no version bump**: the version-gated poll had last drawn that column as IN FLIGHT (excluded
from the seated board, per the #521 slice-B law), the per-frame flight draw stopped with the
flight, and with no bump nobody ever re-read — the column sat in neither draw, a hole where a
platform stood, for the whole battle on an entry (the exit's `clear_staging()` bump happened to
repair the same wound, which is why it only ever showed after the rise-up). The fix finishes the
slice-B law: a tile LANDING is a discrete event, and so is **the flight ENDING** — `_end_flight`
bumps `staging_version` whenever it clears a live flight, whoever killed it, so "the board is
where the transition left it" is true at the render layer on both sides of the race. The
interleave harness in `test_staging.gd` replays the exact ordering by hand (advance to just short
of total, assert the tile still flies, end by the timer's door, settle, assert every staged
column seated); its aimed mutant — silence the bump — reds exactly that case.

**Both fixes landed apart from the redesign they were found under.** Round 5 bundled the
flash re-timing with the frame-edge correction on top of the latent race, so the regression could
have been any of the three — which is what made the whole-revert the only honest move. The
flash-rides-the-cut design goes back in a later round, alone, on top of a board that provably
seats its columns.

**The reports diagnose themselves now.** The `View:` line in every `report.md` stamps the rig's
channel state — lift, drop→target, distance→target, `Engine.time_scale`, staged-cell count,
flight active — live/target pairs wherever a channel eases, so a report says both where the
camera IS and where it is trying to be. Round 5's forensics spent a session proving from pixels
that the eases were alive and the staging was stuck; those are six numbers now, on the line the
reporter already writes.

### Round 7 — the flash rides the cut, re-landed (2026-08-30)

Round 5's design returns, on top of a board that provably seats its columns — the dev's play-check
confirmed round 6's race fix closed the platform holes, so the re-timing lands whole rather than
piece by piece. **The white-out and the camera's teleport are ONE schedule** (dev: *"the white out
should always be tied to the last thing that happens, the teleport, no matter what. Its whole
purpose is to hide the teleport"*): the cut sits at the flash's first full-white frame, and the
flash anchors to the transition's cut-ward end — the entry's start, the exit's LANDING, the travel
entry's camera hold. The exit had been borrowing the entry's clock, so its flash played at the
start over nothing and the 40-unit drop home ran bare after the tiles fell. Now the tiles fall
dark (watched, deliberately — that part the dev liked), the flash ramps once the last one is home,
and the camera drops under full white — **snapped, not eased**
(`BoardSpace.drive_camera_lift(..., snap)` → `CameraRig3D.cut_lift`), because an eased 40-unit
drop is still settling as the fade reveals it. The schedule lives in `StagingFlight` beside the
travel it times — `flash_anchor` / `whiteout_level` / `cut_over` / `entry_total` / `exit_total` —
so the flash, the camera and the executor's await read ONE clock; the executor awaits `exit_total`
(travel + the whole flash) so the driver is never torn down mid-white.

**And a cell LANDS ONCE** — the re-land the flash tail exposed was never tail-only: an exit's
landed tile keeps holding its socket offset (absence means "home at zero", which an exit's home is
not), so every frame of the exit's landing window — first landing to `total`, in every exit the
game has ever played — erased and re-added it, a `staging_version` bump and a whole-board prop
rebuild per frame. The guard (`_flight[cell] != _flight_to`) makes a landing land once; the
round-6 flight-end bump beneath it is what makes ending that longer-lived flight safe on both
sides of the timer race.

### Round 8 — the death show owns the SHOT, not just the depth (2026-08-30)

The dev's play-check of round 7: the bar still forms in picture — *"or slightly off picture, but
then the picture immediately looks at it"* — with the ruling that scopes this round: **"the
camera should never look at where it forms, only the upward directed results of the explosion
should be visible."** His report's own View line named the mover in two numbers: `drop 5.0->5.0`
(round 4's depth hold, working) beside `zoom 8.3 → dist 11.0` — the camera mid-DOLLY over the
forming bar. A farther camera's frame bottom is DEEPER (~0.45 units per unit of dolly at the
shipped fov/pitch), so the bar never moved; the frame's edge descended onto it.

Round 4 gated one channel — the drop — on `death_show_live()`. Three movers never joined it, and
round 8 is those three joining:

- **The trained release edge DEFERS.** The moment the followed body was freed, the edge handed
  the distance back (`set_zoom(playback_distance)`) — the dolly-out. While the show is live the
  edge holds; `_trained_seen_id` does not advance, so the ordinary release fires the moment the
  last cube lands. Deferred, never skipped. *(That latch is gone as of #672 below — the deferral
  is a row in the priority table now, and the rule survives unchanged.)*
- **The teardown waits before it pans.** `_bring_the_board_home` panned to the stage centre
  FIRST and waited for the depth second, so a pass-end death re-framed mid-show. Now: release
  the follow (so the depth channel answers the show, never a living subject's standing fall,
  which would hold the wait open), wait out the held depth and the climb, THEN pan. The shot
  stays on the pit while the cubes erupt up into it, rises, and pulls back wide. The round-4
  ruling — the camera comes back to the battle view before the tiles drop — keeps its scope:
  only the pan and the climb swapped places between themselves.
- **The anchor measures the SETTLED frame** (`CameraRig3D.frame_floor(SETTLED)` — aim, target
  lift, target drop, target distance, the pure `frame_drop` at the end). A body can die while
  the drop is still easing toward its held depth, and an anchor measured off the live frame
  leaves the frame descending onto it after the sockets froze. Every term is a target because
  targets are the DEEPEST this frame can get — the dolly only moves closer, the eases only
  approach — so a socket below that line can never be scrolled onto.

Known residual, declared not built: a MID-pass death followed by more beats still pans *away*
with cubes flying — that abandons the show off-screen, which does not violate the ruling (the
camera never looks at the formation), and it gets its own ticket if it reads badly in play.

## The camera says what it just DID ([#669](https://github.com/Phaazoid/Godoiosis/issues/669), BUILT 2026-09-02)

Lever 1 of the camera-system standardization the arc above motivated (#669 telemetry, #670 frame
queries, #671 vocabulary, #672 the shot model). Diagnosis cost collapsed the moment the View line
existed — round 8 was read off two numbers in the dev's own report — so the law it encodes is
**build diagnostics in the channel that crosses the collaboration boundary**: Claude never launches
the game, `report.md` is the shared evidence surface, and every question a filed report answers by
itself is a play-check round nobody spends. (Sibling of the water arc's port-the-shader-offline
law.)

**The View line grew the HOLDS and a floor PAIR.** The channels say where the camera is; the holds
— playback lock, death show, followed unit — say *why it is held there*, which is the question
every round of the arc opened with. The floor is printed as a PAIR — live and settled — so the only
difference between the two numbers is live-versus-target, and a gap between them is exactly how far
the frame still has to descend. Flourish is excluded on both sides. It shipped as two functions,
declared a sibling rather than a second answer; #670 collapsed them (below).

**`CameraTrace` is the black box** — a bounded ring (`MAX_ENTRIES` 120) of named moments plus a
heartbeat, rendered as its own `report.md` section. A final-frame reading cannot show a sequence,
and rounds 5 and 8 were both sequence bugs.

**The heartbeat is the load-bearing choice, and hooking the rig's mutator doors is the design that
does not work.** Two facts kill it. `hold_at`, `drop_to` and `lift_to` are re-driven EVERY FRAME
under playback — the 2D camera tweens the aim, a fall ramps the drop at eight cells a second — so
a change-gated door hook writes ~60 rows a second and a 120-entry ring covers two seconds,
evicting the very edges the trace exists to show. And the doors are not the funnel for every
channel anyway: `stash_view`, `restore_view` and `drop_stashed_view` write `_target_drop` and
`_target_yaw_degrees` by **direct assignment**, and `_process` clamps `_target_aim` against
`pan_limit`. Reading the channels where they ENDED UP, last in `_process`, at 5 Hz, catches both —
~20 s of continuous motion in the ring and nothing at all while idle.

Discrete doors still `note_event` themselves, and that is what NAMES a cause: the zoom door (the
one distance door — `widen_to_fit`, `frame`, `pose`, `restore_view` and the wheel all arrive
there; *R writes the home distance directly, since #1280 `_reseat_pivot` relabels it past this door, and #705's `return_to_snapshot` cuts every channel directly — the heartbeat catches all three*), the lift cut, a landed shake, the borrow/restore/drop trio, and `battle3d`'s own edges —
the lock, the stage, the follow change, and **the round-8 deferral**, which needed its own rising
edge because `_trained_seen_id` deliberately does not advance while the show holds *(gone since
[#672](https://github.com/Phaazoid/Godoiosis/issues/672); the deferral is a `ShotDirector` row)*. A note that
fires on a no-op is guarded at each door for one reason: a row reading `11.0 -> 11.0` stands where
a cause should be, and enough of them evict the causes.

*(Since #672 those four `battle3d` edges are ONE: a shot transition, named by the table that
produced it. The rows are the same moments under better names, and the deferral no longer needs a
latch to be seen — it is the transition out of `DEATH_SHOW`.)*

`CameraTrace` is **pure on time** — every verb takes `now_msec`, `recovered()`'s idiom — so the
rate limit is asserted rather than slept through.

Residual, declared: whether the rendered section is *readable* in a real report is the dev's, by
filing one. **Answered 2026-09-02, played:** *"Those traces are very readable."*

## Where the frame's edge is — one answer with a WHEN ([#670](https://github.com/Phaazoid/Godoiosis/issues/670), BUILT 2026-09-02)

Lever 2 of the standardization. `settled_frame_floor()` and `live_frame_floor()` were the same
composition written twice, differing only in which channel values they read — so they became
**`frame_floor(when: When)`**, with `When { LIVE, SETTLED }` choosing the TERMS rather than the
function. A second edge (top, left, right) would have doubled the pair again; now it reuses the
same term selection. Callers: `battle3d._shot_floor` (SETTLED, the death-burst anchor) and the
View line (both).

**The ticket was filed larger than it turned out to be, and the two corrections are the durable
part — they are what stops the next camera feature re-deriving frame geometry by hand a fourth
time.** Both were found by checking the issue's own premises against the code:

- **"Is X in frame?" is not unanswered — for LIVE.** `Camera3D.is_position_in_frustum()` is exact
  and has always been there (verified against 4.7.1, not recalled). What the engine structurally
  *cannot* answer is the SETTLED question, because it can only see where the camera IS, not where
  its channels are heading. So the whole value of a general query surface sits in the SETTLED half
  — and that is precisely the half round 8 needed. Reach for the engine call for anything live.
- **`widen_to_fit` is NOT a caller of this seam**, though the issue listed it as one. It routes to
  `_fit_distance`, which calls `_aim_at(box)` and **re-aims** — answering *how far back must I sit
  to contain this box if I look at it*, in camera space, across all four edges. `frame_drop`
  answers *how far below the aim does the bottom edge fall*, in world-vertical. Shared
  trigonometry, genuinely different questions; folding them would force two questions into one
  seam, which is Law #4 run backwards.

The rest of the filed scope — the other three edges, a both-polarity margin query — was **deferred
rather than built, with no consumer today** (dev ruling, 2026-09-02). [#672](https://github.com/Phaazoid/Godoiosis/issues/672)
is the likely consumer: its invariants are frame-edge assertions and its headless harness is what
would ask them, so the shape is better learned from that harness than guessed ahead of it.
**Outcome: it did not become one.** The shot model's arbitration turned out to be about the
DISTANCE channel, not about frame edges, so it asks `frame_floor` no more often than round 8 did
and the three unbuilt edges still have no consumer. Deferring rather than building was right.

## The shot model — named shots and one priority table ([#672](https://github.com/Phaazoid/Godoiosis/issues/672), BUILT 2026-09-02)

Lever 4, and the reason the other three exist. The camera's shots were **implicit**: no object
called "the trained close-up", only five edge-driven writers of the distance channel inside
`_mirror_camera` whose precedence was TEMPORAL — whichever edge fired last won. Round 8's three
hand-rolled fixes were one sentence (*the death show outranks everything until its last cube lands*)
with nowhere to be written down, so every channel had to learn it separately.

**`ShotDirector` answers one question — which shot owns the camera — and the enum's ORDER is the
table.** `NONE` · `WIDE` · `SPAN` · `STAGE` · `TRAINED` · `DEATH_SHOW`, ascending, and `solve()`
picks the highest-ranked LIVE row. The framings live at the one apply site in `battle3d`, because
what a shot DOES needs the board volumes, the staged height and the rig; what it IS needs none of
them. Two questions, two homes, along the #176 grain.

Four things are worth carrying out of the build.

- **The lock is the table's GATE, not a row in it.** While playback does not own the camera the
  answer is `NONE`, so a release always restores. A `LOCKED` row would sit somewhere in the order
  and be outranked from above — which is how a death show still playing as the lock let go would
  hold the camera past the end of the pass.
- **The rank compare is the mechanism, and an if-cascade would only have looked like one.** Written
  as a cascade the enum's order is a convention nothing enforces, and a mutant that swaps two rows
  PASSES. Found by asking what that mutant would do before writing it.
- **What the death show outranks is the FALLBACK, not the close-up.** Its condition is *the show is
  live AND nobody is followed*, and TRAINED's is *somebody is followed* (or, since #1132, the battle-zoom approach's `pan_subject`, withheld while a show is live) — mutually exclusive, never
  in competition. `DEATH_SHOW` stands in TRAINED's place once the body is gone, and the rank that
  matters is the one over STAGE/SPAN/WIDE, the shots a release would otherwise fall to. **That is
  what makes the release a deferral, and reading round 8 as "the show beats the follow" is why it
  took three hand-rolled fixes to say once.** The deferral is no longer maintained: while the show
  holds the solve says `DEATH_SHOW`; when it clears the solve drops to whatever is next and the
  transition fires THEN. A priority table cannot express "skipped".
- **The shipped inconsistency the table exposed, and the dev's ruling on it.** A trained release
  hardcoded `set_zoom(playback_distance)` rather than asking what else was live. Since every beat
  is `pan_to(subject)` — whose first line nulls the follow and whose last re-follows once the tween
  lands — a staged fight read `stage fit → 7 → 11 → 7 → 11`: the stage's framing survived until the
  first beat and never came back, though `_shot_volume`'s own header calls that volume *"the WIDE
  shot"*. Nobody wrote that rule; it was what five independent edges added up to. **Ruled
  2026-09-02: a release falls to the next LIVE shot**, so the gap between beats now holds the stage.
  No feel value moved — what moved is which shipped shot the gap belongs to. (On the BATTLE ZOOM
  there is no gap since 2026-10-07: the next beat's approach is its shot from the pan's first frame
  -- see *The approach is the shot* under #1132. The ruling still governs every other release.)

Five latches retired from `battle3d` (`_playback_owned_camera`, `_framed_span`,
`_stage_cells_solved`, `_trained_seen_id`, `_release_deferred`), each of which half-answered "what
is the camera doing" and none of which could be asked. `_death_show_seen` survived: a show
BEGINNING while a subject is still followed changes no shot at all, so the shot transitions
structurally cannot carry that row.

**The transcript is the trace, not a second one.** Each transition notes itself through
`note_event`, so `report.md` gains the shot line for free — `shot TRAINED -> DEATH_SHOW (holds)`,
`shot DEATH_SHOW -> STAGE (deferred release)` — and there is one record of the camera's sequence
rather than two.

### What the build measured about testing a pass headlessly

Both findings came from writing the case that assumed otherwise and watching it report zero.

- **A played pass runs with NO FRAME IN IT.** `Pacing` collapses every beat to zero headlessly, so
  the move phase finds `all_complete` on its first check and returns before reaching its own
  `await get_tree().process_frame`. A real queued move records **zero** trace rows — the mirror is
  never polled while the lock is held. There is therefore no played-pass twin of the transcript
  case, and there cannot be one.
- **Even with frames, the inter-beat shot is invisible.** `pan_to` is `await pan_to_position(...)`
  then `follow(unit)`, and headless `pan_to_position` returns without suspending — so no frame
  falls inside the null-follow window where the between-beats shot lives, which is exactly the shot
  the ruling above moved.

So the transcript scripts its causes at the seam the mirror actually reads, and drives
`_mirror_camera()` by hand — the round-8 case's own idiom, for a sibling reason. What the executor
publishes is a different question with its own cases (the span, the stage, the trained edge).

The commit sequence is the argument: the harness landed FIRST, over the unchanged code, as a
characterization baseline; the refactor then had to leave its distance column identical; and the
ruled change is its own commit, moving two readings and nothing else.

## #44 board-side items (cross-referenced, not in this doc's running order)

*(Heading restored 2026-10-21: the #602 commit, 8da6aea5, replaced it with its own, which left this block reading as part of the section above. Its items are re-checked with the rest of this file's non-camera sections.)*

Flash-not-glow unit highlights; counter-hover -> show countering enemy's attack range;
enemy attack-range on hover during player turn; real Will bars on panels (closed: HP over a unit's head
landed as #229 above, the unit card draws an HP bar, and Will is moot since #1174 retired it --
#965 put Wounded on the board instead, 2026-12-25); squad-target
cursor color-coding; simultaneous-movement legibility (needs design first — the umbrella's core
problem).

**Dropped 2026-08-21 (dev), not deferred — deleted from the umbrella rather than left to rot:**
*muted squad icons when another squad is active* (the mute motif above stands; this particular
application does not), *fade queued move arrows and restore on hover* (the move to 3D made it
unnecessary), and *downed units respond to no sprite effect* (since #222/#232/#321 the mirror
copies `modulate` and `animation_offset` off the hidden 2D node ungated by lifecycle, so highlight,
flash and pulse already reach a downed unit in the boot view).

**A unit IN CRISIS must read as unmistakable at board glance (dev, 2026-08-09 — filed with
[#158](https://github.com/Phaazoid/Godoiosis/issues/158)'s ability re-homing):** the skull in the
hover states-row is the only marker today, and a battle-long no-safety-net state deserves more —
**the map sprite itself should reflect Crisis** (art-gated; needs a sprite/tint/overlay treatment
per unit or a generic one). "It should be very obvious a unit is in crisis mode." Scoped as the
third consumer of [#358](https://github.com/Phaazoid/Godoiosis/issues/358)'s effect stack, then
split out of that ticket at its grill (2026-09-22) as
[#1094](https://github.com/Phaazoid/Godoiosis/issues/1094). The one constraint found
on the way was that Crisis cannot be a red TINT, since an enemy already wears one. **BUILT 2026-12-26:**
glowing veins that beat, in the colour of the unit's main element. → `presentation-effects.md`, *A unit
in CRISIS shows glowing veins*.

*Authored by Claude (Opus 4.8) at @Phaazoid's direction, 2026-06-26.*

## The battle zoom sees past what stands in the way ([#1132](https://github.com/Phaazoid/Godoiosis/issues/1132), BUILT 2026-10-07)

The dev's play-check of #1104: *"a lot of the time, it will zoom in on action, but there will be
other units or terrain in its way ... The battle zoom camera should always zoom in such a way to
avoid that, or when it can't, selectively make things invisible."* Nothing in the camera had ever
asked what stands between the lens and its subject, and the beat's yaw was solved ONCE -- the
shorter of `side_on_yaw`'s two answers -- and never re-asked while the subject moved. That second
half is [#972](https://github.com/Phaazoid/Godoiosis/issues/972) exactly: a tumble bending 90
degrees, held side-on to the BLOW, on a cliff face for the whole death show. *(#972 closed on 2026-11-04, by a closing keyword in
[#1607](https://github.com/Phaazoid/Godoiosis/pull/1607)'s merge, though #1607's own text says it does
not fix the bent tumble's angle. That PR fixed
[#1594](https://github.com/Phaazoid/Godoiosis/issues/1594): the death show keeps what the close-up hid.)*

**His four rulings (2026-10-07, on the issue):** both halves, angle first then hide; units, props
and terrain may all be hidden; hide OUTRIGHT, no fade; the battle zoom only.

**`ShotClearance` (`presentation/`) is the whole rule**, ShotDirector's shape: a scene-free core plus
the one piece of state an edge needs.

- **The test is a sight line from the SETTLED lens to points on the action** -- each subject's
  middle and head, at its centre and both ink edges. A column blocks when the line passes inside its
  box from the board's underside to its drawn top; a prop or a unit when the line crosses its box.
  The box matters for the tear-out: the stage floats forty cells up, and "anything below the top"
  would call a line passing UNDER it blocked.
- **The walk is `BoardPicker.crossings`**, lifted out of `pick_cell` rather than copied: one walk,
  two questions, so the mouse pick and the clearance cannot disagree about which cells a ray
  crosses.
- **Turning comes first.** The turns `0, 180, ±45, 180±45, ±90` relative to the beat's directed
  yaw, ranked by unclearable blocks, then hides, then how far from side-on (both side-on angles
  rank equal), then the shorter swing. `CameraRig3D.directed_yaw` is the one spelling of the yaw
  `aim_along` writes, and `lens_at(yaw, When)` composes where the lens would settle at a yaw it
  has not turned to yet -- #670's LIVE/SETTLED axis, asked of the camera's position.
- **Hiding is what no angle clears**, and it GROWS within a shot: a blocker hidden stays hidden
  until the shot changes, so nothing pops in and out while a body tumbles. A fresh search runs on
  every shot edge and every new aim line, judged from where a running pan LANDS (see *The approach*
  below; it shipped deferred to the pan's end and that was the bug); every other frame checks only
  the angle held. This bullet first said that check SPUN to a fully clear angle when the held one
  became blocked, as #972's fix; round 3 below repealed that, and the check now only hides.
- **The action is never hidden**: the trained subject, whoever stands on the aim line, everyone on
  the stage, the walker -- and the ground under each. They still count AGAINST an angle, which is
  what keeps the old side-on reason (attacker and target across the frame, not one behind the
  other) inside the ranking. **Round 4 below narrowed this:** "everyone on the stage" made every
  bystander unhideable through every close-up, and a close-up only ever LOOKED at its victim, so
  that side-on reason was never actually in the ranking.
- **`DEATH_SHOW` holds everything**, matching its "writes nothing" rule; `WIDE` clears the hides and
  keeps the turn; the release, the gate going off and a board in flight clear both.

**Where the hides land is two existing seams, never a second writer.** A column goes to
`BoardMirror.hidden_board`, an invisible lattice, through `_map_for` -- the tear-out's own move, so
`reconcile_cell` does the routing; `_lattices(cell)` replaced four hand-spelled map lists while it
was there. What stands on the cell hides at its ROOT, and every builder (`_reconcile_prop`,
`_reconcile_state`, `_rebuild_fires`) asks the hidden set, because a staging bump rebuilds a staged
cell's prop and a hide written only on change would come back at the next landing. A unit is one
more conjunct on `UnitMirror`'s sprite gate and one VETO on the bar's -- which also silences that
unit's cube bursts and its status particles. **The gate is `playback_cinematic` (#722's answer to
"is the battle zoom on") AND the beat's profile**, so zoom-off, a Combat-Only walk and the burn
pass are untouched.

**Declared residuals:** a hidden lantern or fire goes dark with its root; a hidden unit's crown and
rings stay; a cell a tumbling body lands on reappears under it (ground under a participant is
protected); a hole's lip beside a hidden column stays; water surfaces do not hide; and a beat with
no aim line can only hide. The View line in every report now says the turn and what is hidden.

### The approach is the shot, and the hit waits for the camera (the same day's play-check)

The dev, on the build above: *"the camera first jumps to a combat, then the camera adjusts to the
proper viewing angle while the hit is playing out. What should be happening is, that first camera
zoom should just be going to the correct spot to watch the hit, and it should be there and still for
a moment before the hit even starts."* Three causes, stacked, and the first was this section's own:

- **The search waited for the pan to land**, because it judged from where the camera was passing
  through. The cure was to judge from where it is GOING: `lens_at` takes an aim, and while a pan
  runs `battle3d._landing_aim` hands it the aim over `CameraController.pan_destination` with the
  subject's drop applied through `_depth_below`, the arithmetic `_fall_below` already used. The
  `settled` deferral left `ShotClearance.step` with it.
- **The close-up only began on landing.** `pan_to` nulls the follow for the whole glide, so the
  TRAINED row was dark until the camera had arrived: the travel pulled OUT to the wide distance (or
  the stage) and the landing zoomed back IN. `pan_to` now publishes `pan_subject`, and on a
  battle-zoom beat `battle3d._shot_subject` lets it stand in for the follow -- never while a death
  show is live, which would pull the camera out of the pit mid-show (#602 round 8). **Consequence,
  stated in the plan he approved:** between two battle-zoom beats the camera goes close-up to
  close-up and no longer drops to the stage while it pans -- the 2026-09-02 ruling above made that
  gap hold the stage, and on the battle zoom there is no longer a gap. The stage is still framed
  before the first blow, after the last and through a tether break.
- **Nothing waited for the rig.** The hit waited for the 2D tween and a fixed hold, while the yaw and
  zoom eased on the rig's own clock -- a 180-degree turn starting at landing needed most of the hold
  to get within two degrees. `CameraRig3D.is_arriving()` answers "every eased channel within
  `ARRIVED_*` of its target", `battle3d` publishes it as `CameraController.view_arriving` beside
  `fall_depth` (the second fact that travels rig -> playback), and a CINEMATIC beat waits on it
  after the pan and before its hold, capped by `Pacing.CAMERA_ARRIVAL_CAP`. The sway is an addend
  with no target, so it keeps breathing through the hold.

Zoom off and Combat-Only walks are untouched -- every part is gated on the battle-zoom beat. *(Round 3 below widened the wait to every playback pan, in both profiles; only the approach-as-shot half stays battle-zoom-only.)* **The
wait itself is invisible headless** (a pan lands at once there, and the wait asks
`Pacing.unwatched()` like every playback escape since #545, so a skip collapses it too), so "the
blow starts once the camera has stopped" is a play-check; `is_arriving` and the approach's shot are
pinned. `OrderExecutor.gd` joined `test_playback_escapes_ask_unwatched`'s file list for that escape.

### The camera never moves while anything plays (round 3, the same day)

The dev, on the build above, with report `2026-10-07_15-34-16`: *"The camera is jerking towards a
new perspective as attacks are happening. If the camera is still moving to a new position, nothing
should be playing, and playback should always give at least a half second for the camera to settle
in a new position."*

**Measured, not guessed.** A throwaway headless probe (never committed) replayed that report's board
and orders with real-time pacing, logging the 3D camera every frame beside each unit's lunge and HP.
It ran by patching `Pacing.unwatched()` to answer only the skip. The approach above was already right:
one movement, then about 0.6s still. Then, **one frame after each of the five blows landed, the camera
spun 45 to 90 degrees**:

| Blow | Time | Spin |
|---|---|---|
| 1 | 8.670 | +90 |
| 2 | 10.454 | +45 |
| 3 | 12.070 | +90 |
| 4 | 14.603 | −90 |
| 5 | 16.387 | +45 |

The cause was this section's own #972 fix. At a lunge's peak the attacker's body enters the sight
line to the victim, and the per-frame check read a fixed participant on the line as a blocked angle.
A second finding: `ARRIVED_DEGREES` at 1° declared arrival while the yaw was still turning about 8°
a second, so part of every hold was spent creeping.

Three changes:

- **The angle changes on the approach and nowhere else.** `battle3d._clear_the_shot` passes
  `can_turn = cam.is_panning()`, so only a search made while a playback pan is still travelling can
  turn. `ShotClearance.step`'s per-frame path only HIDES what newly comes into the way, and
  `_first_clear` is deleted. **This repeals #972's fix as written above:** a tumble that bends behind
  a cliff now hides the cliff column instead of swinging the camera round, and a blocker that cannot
  be hidden (a fighter, or the ground under one) stays in view for the rest of that action.
- **Nothing plays until the camera has stopped, plus at least half a second.**
  `OrderExecutor._settle_then(hold)` waits for `view_arriving` to clear, then holds
  `maxf(hold, Pacing.CAMERA_SETTLE)` (0.5s, a Game-tab knob beside *Camera travel to the action*).
  The CINEMATIC gate is gone, because the dev's word was "always". So it runs after every playback
  pan: each beat in both profiles, the walk framing, the tear-out's brace, the way home and each
  burn hit. The cost, stated in the approved plan: zoom-off passes and the burn are a little slower.
- **Arrival means invisible.** `ARRIVED_DEGREES` 1.0 → 0.1 and `ARRIVED_UNITS` 0.05 → 0.01.

**The re-run on the fixed build, same board.** No turn anywhere in the pass. Camera motion counts
yaw, pitch, zoom and ground position, and excludes the vertical resting sway and the impact jolt:

| Blow | Still before the lunge | Frames moving during it |
|---|---|---|
| 1 | 0.508s | 0 |
| 2 | 0.517s | 0 |
| 3 | 0.592s | 0 |
| 4 | 0.519s | 0 |
| 5 | 0.518s | 0 |

The walk began 0.53s after its framing arrived and played under a still camera. Two things the probe
saw and this round leaves alone:

- **The resting sway** (#520 diff 2b) still breathes about ±0.04 units vertically through every hold.
  It is authored motion, not travel to a new position, with its own knobs (*Sway: how far*, *Sway
  strength (zoom on)*).
- **The stage's framing lift** (`_aim_over`'s `STAGE_AIM_LIFT`) snaps the aim up half a unit on the
  frame a stage is published. `hold_at` does not ease, and this happens at the start of the tear-out
  approach, not during a blow.

Pinned: a held angle that becomes blocked hides and never turns (`test_shot_clearance`); once landed,
a new blocker is hidden and the yaw target stays put, and a shot change after landing hides rather
than turns (`test_camera_clearance`). Both cases were falsified: letting the per-frame path turn
again, and dropping the `is_panning()` gate, each turns them red. The settle itself is
headless-invisible, so the probe numbers above are its evidence and the feel is his play-check.

### The clearance sees the units in the way, readouts included (round 4, the same day)

The dev, on round 3: *"the pacing has now gone from broken, back to normal. But the actual point of
the ticket hasn't done much yet... we had battles hiding behind units 3 times."* Three reports, each
`clearance turn +0, hidden 0/0/0`.

**What went wrong in my own verification.** Round 3's probe logged `hid 0/0/0` and turn 0 for every
one of 1,569 frames, on a board where units visibly stand in each other's way. I reported "no turn
anywhere" as the success it was meant to measure, when it was the symptom. A probe that measures a
feature must also show it ACTING where it should, not only that it never misbehaves.

**Measured on his board.** A print inside `_search` showed every candidate angle scoring clear
(`f0/h0`) in every search, for three stacked reasons:

- **A unit blocked only as its sprite's ink, about 0.47 units tall.** From the battle zoom's 30°
  camera, the line to the victim passes OVER the head in front. Under the zoom every unit wears its
  health readout (the zoom forces them on), about a cell wide and floating above the head, and that
  readout is what buried the victim. Soldier3's readout spanned y 41.76 to 41.98, and the line to
  Soldier2's middle crossed it at 41.89. The clearance had never counted readouts.
- **On a torn-out stage, everyone on it was the action.** The stage stays published through every
  close-up, so once readouts counted, every block came out unclearable and nothing could be hidden.
- **A close-up looked only at its victim.** With the first two fixed, beat 1 turned end-on and
  parked the victim in front of the attacker: the same complaint from the other direction.

The changes:

- `ShotClearance.Body` gains a `hud` box, built in `UnitMirror.body_of` from where the bar is and
  what it says its size is (`UnitHealthBar.half_extents` beside `top_extent`). `Body.blocks()` asks
  both boxes, so the gap between a head and its readout stays see-through.
- On a close-up the action is the trained subject and the aim line, and the close-up looks at both
  ends of that line. The ground under everyone on stage stays protected.
- Every walker is the action on a walk (dev ruling mid-build). The replay of the fix had hidden
  Soldier3 for 0.4s while Soldier3 was walking beside the framed walker.

**Re-run on his board:**

| Beat | Report | Before | After |
|---|---|---|---|
| 1, S1→S2 | 18-52-16 | nothing | side-on, hides Soldier3 |
| 2, S3→S4 | | clear | clear |
| 3, S6→S2 | 18-52-18 | nothing | turns +180, hides nothing |
| 4, counter S2→S1 | 18-52-22 | nothing | side-on, hides Soldier3 |
| 5, counter S4→S3 | | clear | clear |

Nobody was hidden during the walk. Round 3's stillness held: zero frames of camera motion during any
blow, and 0.50 to 0.52s still before each.

Pinned:
- a readout blocks a line that clears its head (`test_shot_clearance`);
- the readout box covers what the bar draws;
- a readout in front of the victim turns the camera;
- a bystander on stage is not the action on a close-up, and its ground is still protected;
- the close-up watches the attacker;
- every walker is the action on a walk (`test_camera_clearance`).

Each wire case was falsified with its own mutant. Writing the stage-publishing cases found a fixture
trap worth knowing: `set_playback_locked(true)` clears `shot_cells` on the claim, so a stage
published before `_frame` was silently wiped. The participants assertion passed vacuously until the
ground assertion beside it caught that, and `_frame` now publishes the stage after its lock.

## Camera dev tools: show a shot rather than describe it ([#705](https://github.com/Phaazoid/Godoiosis/issues/705))

The dev, after #1132's four rounds: *"Giving me camera dev tools, along with letting me pause, and
record camera movements during battle, will let me give you more clear instructions on the kinds of
things I want implemented going forward."* His rulings (2026-10-07):
- a recording is **his camera as a spec**;
- it is built from **key poses**;
- it is **delivered inside a bug report**;
- on resume **the director takes back over**.

Three slices, in this order:
1. the pause;
2. the key poses;
3. the Camera leaf (#705 as filed).

### Slice 1: P freezes the pass and hands over the camera

- **The freeze is one more reason in `Pacing._apply_time_scale`, the single writer of
  `Engine.time_scale`.**
  - It can't be a direct write: `PlaybackControl.tick` rewrites the speed every frame, and a hitstop's
    release (its timer ignores time scale) reapplies it.
  - At zero, everything a pass plays freezes: beat timers, every tween, sprite animation, particles,
    mirrors and board flight. The pass's awaits stall and resume cleanly.
  - Tether moments run on wall-clock milliseconds by design, so they keep marching. Declared.
- **The camera would freeze with it.** Its eases run on scaled delta, so under the pause
  `CameraRig3D._camera_delta` hands them a capped wall clock. The shake and sway clocks stay on game
  time, so nothing breathes while the dev frames.
- **Who holds the camera:** see `camera-language.md` → *The grain: five doors*.
  - Manual and zoom input open, and the director's per-frame writes stand down.
  - Resume CUTS back to the director's frame as it was at the pause, so the pass continues untouched.
- **Nothing can strand the game at time scale 0.**
  - `PlaybackControl` releases the pause on any frame playback stops owning the board: the pass
    ending, F2, a board swap.
  - `reset_playback` clears it.
  - P only pauses while a pass is playing.
- **Two waits made safe.**
  - Space (skip) refuses under the pause, since its tweens would sit frozen under the fade.
  - `OrderExecutor._wait_for_the_camera_to_come_home` stops counting frames while paused. It is a
    600-frame budget, and a long pause would otherwise send the tiles home under a camera still in a
    pit.

Pinned in `test_playback_control`:
- time holds at zero through a speed change and a hitstop;
- P works only during a pass, and from the dev-tools window too;
- the camera is handed over, the director stands down, and resume returns every channel;
- Space and the hint are off while paused;
- playback letting go releases the pause;
- the wall clock only applies while paused;
- the home-coming wait isn't spent by a pause.

The three wire cases (the stand-down, the cut back, the wait) were each falsified with a mutant. How the
camera *feels* to drive while paused is a play-check: headless, every ease lands in one frame.

### Slice 2: N records a key pose into the bug report

While paused, **N** drops a key pose. Each one holds:
- **the framing on screen:** `CameraRig3D.snapshot_view()`;
- **the director's frame** the pause is holding;
- **when:** the pass time, a scaled clock battle3d restarts on each playback claim, so it stands still
  under the pause;
- **what was playing:** the shot, who it is trained on, and the aim line;
- **a screenshot,** taken a frame later with the dev readout layer hidden, since it is a picture of
  the framing, not of the tool.

**Shift+N** clears the recording, and so does a board swap. Filing a report does not, so the same
recording can go out twice.

**Why it isn't a saved `CameraPose`:**
- That type has no pitch.
- A saved type would drag in the embedded-content sweep, for a value nobody keeps beyond the report.

So `CameraRecording` is plain in-memory data plus its renderers.

**What reaches the report.** Both arrive through two more pushed callables beside the View line and
the trace, and appear only when there are key poses:
- a `## Camera recording` section: one table row per pose (yours vs the director), then the same
  numbers as JSON to replay;
- `camera.png`: a contact sheet of the screenshots, K1 first, three across. A keyframe with no picture
  keeps its empty slot, so "the third tile" is always K3. It's one more `ATTACHMENTS` row.

Pinned in `test_camera_recording`:
- the copies;
- the table and the JSON round trip;
- the empty case;
- the slot rule;
- the cap.

Pinned in `test_playback_control`:
- N while paused keeps both frames, and the report sees it through the pushed source;
- N needs the pause, and Shift+N clears;
- a board swap clears the recording.

Pinned in `test_bug_report_text`: the section only when there is one, below the trace.

All three wires (the report push, the director frame, the swap clear) were falsified with a mutant. The
screenshots are null headless, so `camera.png`'s pictures are a play-check.

### Slice 3: the Camera page

**Session → Camera** in the dev window (`Classes/dev/CameraTool.gd`), #705 as filed plus the
recording. A projection with no store of its own, polled only while the window is up and the page is
showing. It shows:
- **the shot table**, every `ShotDirector.Shot` row lit or dark, with the active one marked;
- **the View line**, the same one a report carries;
- **the trace**, the same one a report carries, without its fences, rewritten four times a second (its
  times count back from now);
- **the recording**: K1…Kn with their pass time, shot and aim line, each with **Jump to** and
  **Delete**, plus **Clear all**.

**Why the table can't disagree with the camera.** The rows come from `ShotDirector.liveness`, one
clause per row, and `solve()` is now `highest(liveness(...))`. Before this, the clauses lived only
inside `solve()`, so a page drawing them would have been a second copy. `update()` keeps
`live_rows` for the page on every call.

**Where the rest comes from.**
- View and trace: the callables battle3d pushes at BugReporter, so the page says what a report filed
  that moment would say.
- The recording: battle3d's own, through `recording()`, `jump_to_keyframe` and `delete_keyframe`.

**Three choices worth knowing.**
- **Jump to works only while paused.** Anywhere else the director takes the camera straight back. It
  cuts through `return_to_snapshot`, the restore resume uses, so it is not a new door.
- **Delete renumbers the rest.** A K number is also the key pose's slot on the contact sheet, so a gap
  would put K3's row beside the second picture. `CameraRecording.version` moves on every add, delete
  and clear, and the page rebuilds its rows on that rather than inside a button's own signal (#741).
- **The trace box takes no focus.** A focused text box swallows the dev keys in this window, and P and
  N are exactly what you want while reading the trace.

**Pinned.**
- `test_shot_director`: each row lights on its own clause, the gate darkens the rest, and the rows
  follow every update and crown the active shot.
- `test_camera_recording`: Delete closes the gap, and every change moves the version.
- `test_camera_tool`, on the real Battle3D:
  - the host reaches the page, and it crowns the shot that owns the camera;
  - the View line is the report's, and the trace arrives without fences;
  - Delete renumbers and redraws, the PAUSED label recounts, and Clear all empties;
  - Jump cuts to the pose, and only while paused;
  - with no host the page says so.

The host forward in `DevOverlay.attach_3d_host` was falsified with a mutant. Whether the page is
readable while a fight plays, and whether Jump is useful in practice, is a play-check.

## The UI has a DESIGN SPACE ([#659](https://github.com/Phaazoid/Godoiosis/issues/659), BUILT 2026-09-02)

**An authored pixel size is a design-space unit, not a screen pixel.** Every Control in the battle
UI lays out in a fixed **1280×720** space that is stretched to fill the window, so a panel covers
the same fraction of the screen at 720p, at 1440p and at 4K. That is the whole ask: the co-dev's 4K
report showed the board filling the screen while the inspect panel — 300px, which is 23% of a 720p
width — shrank to 8% of theirs.

**Where it lives.** `Classes/ui/GameSurface.gd`, a script on `Main.tscn`'s `GameContainer`. It gives
`GameView` a `size_2d_override` sized to the window ÷ the scale factor, with
`size_2d_override_stretch` on — Godot's own 2D content scale, the machinery a Window's
`content_scale_mode = canvas_items` runs on, applied one level down from where it usually sits. The
root window is the wrong place for it here: the root's base size would clamp `GameContainer` to
1280×720 and the whole game would become a 720p texture blown up to the window. On `GameView`,
`size` stays physical, so 2D still *renders* at full resolution and only the layout space is scaled.
Text follows without help — `Viewport.oversampling` reads the same transform, so glyphs
re-rasterize at the effective scale rather than being magnified.

**One seam, deliberately.** Every panel mounts at `game.ui_layer` and every card and screen at
`game.card_layer` ([#1034](https://github.com/Phaazoid/Godoiosis/issues/1034)), both inside that
viewport, so all of them scale with no per-surface work — and so does anything added later. The seam
is the VIEWPORT, not either layer: any CanvasLayer mounted in it scales, which is what let #1034 add
one without touching this section's mechanism.
It rides on the *container* rather than on `Battle3D` because all four hosting paths must get it:
Battle3D's three views each work by setting that node's anchors or size, and a bare `Main.tscn`
launch sets neither, so `resized` covers the lot and `battle3d.gd` needs no edit at all. CORNER
falls out for free — it pins the container to the native size, so the factor is exactly 1 there.

**The factor is EXPAND, and never below 1.** `minf(size.x / 1280, size.y / 720)`: the smaller ratio
wins, so a window wider than 16:9 gets extra design *width* (the board breathes, the panels stay
against their anchors) and a taller one is bounded by its width instead of having the panels
squeezed inward. And `GameContainer.custom_minimum_size` floors the container at the native
resolution, so a window smaller than 1280×720 clips exactly as it always has rather than scaling
the UI down into illegibility. The design resolution is **not** a new constant — that same
`custom_minimum_size` is already "the one source of that fact" for `battle3d.gd`'s PiP.

Four things this changed that are easy to get wrong later:

- **`get_viewport_rect()` inside the game is the DESIGN space; `GameView.size` is still physical.**
  Comparing the two is now a category error. `tests/ui/test_queue_panel_docking.gd` says so at its
  own assertion, because that is exactly the mistake its old form made.
- **`Control.get_screen_transform()` does not compose the content scale** for a Control under a
  `CanvasLayer` — measured on the real scene, it returns the bare global transform. "How big is
  this on screen" is `viewport.get_final_transform() * control.get_global_transform_with_canvas()`,
  which is the chain `Viewport.push_input` inverts on the way in.
- **FLAT_2D reframes.** The Camera2D's authored `zoom = 2` now divides design pixels rather than
  physical ones, so F4 shows a fixed amount of board at any window size instead of more board on a
  bigger monitor. Arguably the fix rather than a cost, and the escape if it ever reads wrong is one
  line dividing that zoom by the factor.
- **Icons magnify at a non-integer factor.** `game._ready` sets the viewport's canvas filter to
  NEAREST, so the 16×16 action icons draw at ~3.7× on the dev's own window — cleanly nearest, but
  unevenly doubled. Left alone deliberately; it is a look call, not a bug.

**The dialog box joined the design space ([#687](https://github.com/Phaazoid/Godoiosis/issues/687),
2026-09-08).** Dialogic's layout used to mount on the **tree root** (`create_layout` defaults its
parent to `dialogic.get_parent()`), outside the SubViewport entirely — so the dialog box drew at
design-resolution pixels on a big screen while everything around it scaled, which on the Demo
milestone was the first UI a stranger sees. `ScenarioDirector._start` now hands
`game.get_viewport()` to `Dialogic.Styles.load_style` before every timeline, and both
`Dialogic.start` call sites route through it.

- **Per timeline, not once at boot.** `end_timeline` REMOVES and frees the layout under
  `dialogic/layout/end_behaviour` 0 (this project's value), and the next `start` rebuilds it — so
  there is no one-time place to register a parent, and a pre-created one would leave a full-rect,
  click-eating CanvasLayer in the tree between beats.
- **`game.get_viewport()`, never a path.** In the shipped tree that is `GameView`; in a suite whose
  board sits under the root it IS the root, so no dialog fixture changed. It also obeys the standing
  no-absolute-`/root/…`-paths rule that the dev overlay already paid for once.
- **A sibling of `Game`, not a child, and that is what made this small.** The ticket expected to
  re-home into `ui_layer` and pay for it three times over — the #370 synthesized-click behaviour,
  the `DialogFixtures.end_all_dialog` teardown, and a dialog freezing itself inside ModalLock's
  frozen subtree. None of that applies one level up: `ModalLock` disables the **`Game` node**, and
  the layout is a `CanvasLayer` at 1 over `UILayer`'s 0 — exactly the relationship it had to
  `GameContainer` at the root. Dev ruling 2026-09-08, asked before the plan: *preserve today's
  semantics*, the dialog still draws over everything and is still not frozen by a card. **Both
  halves of that ruling were REPLACED by [#1034](https://github.com/Phaazoid/Godoiosis/issues/1034)
  (dev, 2026-09-27)** — "preserve" was the right call for a scaling ticket, and the semantics it
  preserved were the bug a playtester then reported: a click on the pause menu advanced the dialog,
  because a `CanvasLayer` at 1 beats a card's `z_index` for the mouse as well as the eye. Cards now
  sit on their own layer above it, and `ModalLock` pauses Dialogic from the same group state as the
  Game freeze, since no card takes focus and Enter/Space otherwise advanced it behind the menu. The
  dialog still sits BESIDE `Game`; only what the freeze reaches moved. See `UiLayers`' header.
- **The ticket's own alternative was wrong, and the reason generalizes.** It proposed scaling the
  layout's `CanvasLayer` transform in place. A Control whose parent is a `CanvasLayer` anchors
  against `get_viewport().get_visible_rect()` — the canvas transform is not in it — so the layer's
  full-rect children would still lay out at the physical window size and then draw at 1.83×, with
  the textbox off the bottom edge. The design space IS `size_2d_override`, which is a **Viewport**
  property: the only way to reuse the seam is to be inside a viewport that has one.
- **Declared residual:** in `battle3d.gd`'s CORNER view (the dev-only PiP) the dialog now shrinks
  into the corner with the rest of the 2D game. Accepted, not special-cased — that is what CORNER
  already does to every other panel. `demo_mode` hides the container outright, and a watch-only boot
  never arms the director (#375), so no dialog can fire there.

**What still does NOT scale.** `Battle3D`'s own root readouts — the checkout stamp and dev badge, the help line having gone in #816 — do
not scale either, and stay that way on purpose: the whiteout transition shares their CanvasLayer and
must cover the real window.

**A FRAMED CARD IS SOLID, and that is the default rather than a per-card choice ([#820](https://github.com/Phaazoid/Godoiosis/issues/820), 2026-09-07).** `ModalCard._build_frame` built a bare `PanelContainer`, so every framed surface drew in Godot's theme panel — dark at **0.6 alpha** — and whatever sat behind it read through the words. Nobody chose that; it was the default nobody overrode, which is why the fix is the default and not a `panel_style` on each card (dev: *"These translucent menus just don't look good"*). `panel_style` survives for a card that wants something else and is null everywhere.

**Before making a palette-aware value a default, ask what it is under the OTHER palette.** `QueueStyle.panel_box()` reads `PANEL_BG`, which is dark under slate and — this is the part worth knowing — *also* dark under parchment, where it is the frame the paper lies on. So a card whose text is the engine's near-white stays legible in both, and #814's FRAME roles keep naming the right ground. Had parchment made it cream, this change would have reintroduced #814's own bug across seven surfaces at once; `tests/ui/test_pre_mission_contrast.gd` is what proves it did not, because it composites the ground down the ancestor chain rather than trusting a stylebox to be opaque.

## The shell's menus, and what the cinematic owns (captured 2026-09-03 — three tickets, three findings)

From the scratchpad sweep. All three became issues; what is recorded here is the half that outlives
whichever way each ticket is decided.

**1. The HUD stands down for a CINEMATIC, on `playback_cinematic` — not on either half of the lock
([#722](https://github.com/Phaazoid/Godoiosis/issues/722), BUILT 2026-09-03).** The dev's ask was *"no
menus during battle zoom (action queue, hover menus, etc)"*, and the measurement is that the HUD was
**disabled but never hidden**: all nine readers of `game._board_locked_for_player()` refuse an *action* —
the queue's execute, cancel and reorder arms, `refresh_action_queue`'s `ExecuteState.DISABLED`,
`refresh_end_turn_button`'s flash — while every surface's `visible` was driven by something unrelated
(entries present, objectives declared, what is under the cursor). `battle3d.gd`'s own header makes it
total rather than incidental: *"every Control — menus, cards, the queue panel, the HUD — draws over the
3D world."*

**This entry said `playback_owns_board()` when it was captured, and that was wrong.** That predicate is
`playback_locked or game_state == AI_TURN`, and an AI turn holds the lock end to end —
`execute_orders` restores the prior value rather than releasing — so it means *the whole enemy turn,
gaps and walk-only passes included*, which is [#541](https://github.com/Phaazoid/Godoiosis/issues/541)'s
question rather than this one. The right predicate already existed and had two consumers:
**`CameraController.playback_cinematic`**, published once per pass in `OrderExecutor.execute_orders` as
`_shows_a_fight(sheet)` (*any beat cinematic* **and** the sheet stages cells) and cleared on both lock
edges. Reading it makes the `BATTLE_ZOOM_MODE` fork evaporate rather than need answering — **OFF** never
hides, **COMBAT_ONLY** is true for the whole pass if any volley is in it so no per-beat flicker is
representable, and a walk-only pass is not a fight under any mode. `beat_profile` is its per-beat twin
and is the wrong field: it is held between passes, so it reads CINEMATIC for ever after the first clash.

**The generalizable half: when a surface should react to the cinematic, read what the cinematic
PUBLISHES — the disable path's predicate is the nearest one, not the right one.**

**The set is DECLARED and can never be `ui_layer.visible = false`** —
[#545](https://github.com/Phaazoid/Godoiosis/issues/545)'s key hint lives on screen during exactly
this window, in End Turn's slot, so the set stays declared and the hint is outside it by construction. Hidden: the queue panel, the hover card,
the inspect panel and End Turn. **`MissionStatusPanel` stays up** (dev, 2026-09-03) — objectives, the
build stamp and #182's tutorial instruction row, which has to survive the moment the lesson is being
demonstrated. Hard `visible = false`, no fade and no knob: there is no tuned value here to disagree
about.

Each surface conjoins the flag into **its own** gate rather than being written from outside — *one gate,
no second visibility expression*, the rule stated three times above. That is load-bearing, not tidy:
every show re-runs the info card's gate (and since #1105 a tile card redraws itself as its unit walks) while a
player's own Execute never leaves `game_state` at IDLE, so a one-shot write at the claim edge is undone by the next show.
`UnitInfoPanelControl.is_showing()`/`is_showing_unit()` therefore read the CONTENT half — a panel hidden
for a cinematic has not let go of its unit, and game asks those two where to park the card.
`#541` closed into this, and was REOPENED on 2026-09-27 for the wider rule its closing comment named:
End Turn now also stands down for the whole AI turn and while a squad's plan is open *(and closed
again the same day, with that rule built)*. It is still ONE
`visible` — the cinematic is the button's hide term and #541 its content term, the shape the other
three surfaces already had (see *So the End Turn button stopped waiting* above).

**2. The pause list has a chosen order
([#724](https://github.com/Phaazoid/Godoiosis/issues/724), BUILT 2026-12-28).** It was a build history:
each row had been appended as it was made, so Return to Title sat above three read-only pages and the
two exits were split apart. Now the rows stand in three groups with a small gap between them: this
mission (Resume, Restart Mission, Save Game, Load Game), pages that come straight back to the card
(Settings, Glossary, Report a Bug / Feedback), and the ways out (Return to Title, Quit Game), last. The
main menu's fixed rows follow the same order where they share rows, with Quit Game alone at the bottom.
`tests/ui/test_pause_menu.gd` reads the order and the gaps off the built card.

**3. Esc opens the pause menu everywhere, except the title screen
([#723](https://github.com/Phaazoid/Godoiosis/issues/723), BUILT 2026-09-07).** Esc used to fork on
`_board_locked_for_player()` and open a **bug report card**, defaulted to `Kind.BUG`, on the far side. The
chain was legitimate at every step — `open_mission_select` sets `MENU`; neither `MissionSelectScreen` nor
`PreMissionScreen` claims `ModalLock` (both load-bearing, both pinned); so `game._input` kept running and
took the locked-board branch. What went stale is the comment above it: *"an AI turn, a finished mission,
or the menu — exactly the moments a stranger most wants to complain."* That predicate covers **four**
situations, not the three it names, and the justification held for one of them.

The dev found it twice (*"it happens not only in the start menu now, but also in the pre mission modal"*)
and ruled **truly everywhere**, with one carve-out: at the title screen Esc does nothing, because that
screen already **is** the menu — its Load, Glossary, Settings, Feedback and Quit rows are on display
behind any card that would open over them. `MissionController.mission_select_is_up()` is the carve-out's
predicate, and it asks which SCREEN is up, which is a different question from whether the board is the
player's to click. **`menu_is_up()` and `_board_locked_for_player()` are NOT narrowed** — they are right
about their nine other readers, and only this one was wrong.

**Three things that ticket paid for, none of which the filing predicted.**

**(a) A freeze has never stopped a coroutine.** `ModalLock` disables the *Game node*, deliberately (see
its own header), while every wait in `Pacing` is a `SceneTreeTimer` owned by the *tree* with
`process_always` — so an AI pass would have played on behind a card calling itself PAUSED. `Pacing.beat`
parks while a modal is up, and it sits **above** the headless escape rather than below it: everything past
that line is invisible to a headless suite, so a park written below it could not be tested and a mutant
deleting it would pass. The pause menu additionally greys Restart / Save / Load / Return to Title
mid-pass with reasons (#166), because those free the Unit nodes the parked coroutine resumes into (#107).
Neither half is redundant — parking alone still resumes into a freed board, greying alone leaves the
battle playing.

**(b) A card that gates on state its own opener just wrote is asking the wrong moment.**
`_open_pause_menu` sets `game_state = MENU` on the way in, and `playback_owns_board()` reads `game_state`
— so by the time the card built, an AI turn no longer looked like one and the gate above greyed nothing.
`mid_pass` is read before the write and PASSED. Found by the test, not by review.

**(c) The restore became racy the moment Esc could reach a running board.** A pass that finishes under
the card writes its own state, and putting the stashed one back over it is the *"leaves the board locked
for good"* failure the GLOSSARY and REPORT arms already carry warnings about, arriving by a new road.
`game._restore_state` guards all six sites on `game_state == MENU` — still MENU means the restore is ours
to make.

**The title screen's own feedback door was below the bottom edge, and that is #418's bug one screen
over.** The dev asked for *"a dedicated feedback option on the title screen"*; one had existed since #131.
`ModalCard`'s unframed path returns a bare `CenterContainer`, which centres its child at the child's
**minimum** size and lets it overflow both edges with no scrollbar — measured at **778px against a 720px
design space** with no save on disk, 832 with one, so *Send Feedback* and *Quit Game* sat off the bottom.
**Not window-size dependent**, which is what made it worth fixing rather than shrugging at: `GameSurface`
lays the UI out in a fixed design space that is exactly 1280×720 for **any** 16:9 window, so a maximised
1440p monitor has the same 720px to spend as the editor does. The frame step is overridden to a full-rect
`MarginContainer` and the mission list expands into whatever the fixed rows leave — the list is the right
part to give, being the only region that can scroll, and a row added later (#724's reorder) now costs list
height instead of falling off. Pinned as a property against the viewport's own height, never a pixel count.

## The queue panel's chrome ([#685](https://github.com/Phaazoid/Godoiosis/issues/685), BUILT 2026-09-03)

The action queue was the oldest hand-authored UI in the game, and its two defects were the same
defect at different scales. **Structurally**, `BackgroundPanel/MarginContainer` sat at absolute
offsets — a ~64×32 box inside a 145×465 panel — so every child overflowed the container that was
supposed to hold it. That is what clipped the `MOVE` / `ATTACK` headers, at every resolution, which
is why #659 could rule it a pre-existing defect rather than a scaling symptom. **Per row**,
`_overlay_behind()` stacked four facts into three 32px squares through `show_behind_parent`: the
crown under the actor, elemental state icons under the verb, the `hp→hp` readout *over* that same
verb, and the fired reaction's art under the target. The elemental half was drawn and effectively
invisible, which was the dev's own complaint: *"the elemental sprites being behind the items in the
row they effect doesn't really do the trick."*

The grill this ticket owed happened in chat against a rendered mockup (2026-09-03). Three rulings,
each of which set the ticket's size:

1. **Palette → slate.** `Scenes/UnitInfoPanel.tscn`'s authored tokens verbatim, rather than a third
   palette. The inspect panel is the newest deliberate surface and it is docked on the opposite edge
   of the same screen; matching it collapses three disagreeing palettes to one, and dark chrome
   holds contrast over a lit 3D board where a bright fill does not. `QueueStyle` is where they live,
   because sections and rows are code-built and cannot carry a `.tscn` sub-resource.
2. **One line per order, the panel widens** 145 → 216 design-px. The two-line row was rejected on
   the count it costs: a row goes 32 → 46px, so a section shows three orders where it showed five.
3. **Elemental effects split BY WEIGHT.** A *state applied* gets a compact chip; a *reaction that
   fired* gets its own named line carrying the reaction's authored `popup` — a word the queue had
   never shown at all.

### The motif allocation, which is why "fun border effects" was the wrong answer

The dev's own suggestion was border effects. A row **already** colours itself to say *this order is
refused*, and Principle 2 above is one motif per meaning — so element claiming the border would
collide with validity on any row that is both elemental and broken. The allocation:

- **the BORDER is validity's** — and validity now has a predicate, `BaseAction.is_refused()`, with
  `get_ui_modulate()` derived from it, so the border and the icon tint cannot disagree;
- **the RAIL is element's** — a separate 3px channel down the row's left edge, which can sit beside
  a red border without arguing with it.

### What the row reads, and why two facts became recorded rather than derived

- **`ResolvedOutcome.elements`** — the *surviving* elements, stamped where `_surviving_elements`
  already computes them. Recorded rather than derived because `PlanResolver.source_elements`
  answers the **pre**-insulation question: a rail read off the authored attack would
  claim a fire hit the target shrugged off. An insulated hit therefore honestly wears no rail.
- **`ResolvedOutcome.fired_reactions`** replaced `reaction_icons: Array[Texture2D]` (Law #4). The
  row needs two facts per reaction — its authored word and the element that triggered it — and the
  reaction already holds both, so recording the icon alone made them unrecoverable. *(This used to
  say three, counting the art; the chip shipped text-only and nothing reads a reaction's `icon`,
  [#1443](https://github.com/Phaazoid/Godoiosis/issues/1443).)* Three sites in the whole repo, so
  a swap rather than a second seam. **Its producer had also been dropping any reaction with no
  `icon`**, which silently muted half the authored catalog; that guard went with it.

### A SETUP is said once

`ElementalReaction.is_combo()` (`required_state != NONE`) is the fork, and it is the data model's
own word: a NONE-requirement reaction *is* the setup half that deposits a state. `water_sets_wet`
carries the popup `"Wet"` **and** deposits WET, so a line beside its chip says one fact twice. A
reaction OWNS its popup whether or not it earns a line — that is what keeps the event pills
(`"Fell 2!"`, `"Drowning!"`, `"Into the void!"`, `"Insulated!"`, all already recorded by the
resolver and none ever shown before) from re-speaking a word the chip has said. **This was found by
its own test, not by reasoning** — the first build drew "Wet" twice.

### Element colour is a first, and it is knobs

Nothing in the project answered *what colour is Fire* — the board's own forks (`ATTACK_MODULATE`,
#422's `AIM_PALETTES`) are keyed on heals-vs-damage and watch-vs-attack, never on
`Elemental.Element`. `Classes/ui/ElementPalette.gd` is `StateIcons`' shape for colour instead of
art: seven `static var`s plus two projections (`color_for_element`, `color_for_state` — a state
borrows the colour of the element that deposits it rather than owning a second set). *(Nine today:
Aether, Corrosion and Heat joined. "Seven" below is the count at build.)* Seven
`GameKnobs.CLASS_KNOBS` rows on the **Elemental** tab, since a set of seven that must read against
one another and against a slate ground is exactly what the tuning rule exists for. Deliberately
**not** part of #422's aim palette: widening that vocabulary is
[#675](https://github.com/Phaazoid/Godoiosis/issues/675)'s, at P3.

Their re-apply is `GameKnobs._restyle_action_queue` → `SquadActionQueueControl.restyle()`, and the
door matters: `game.refresh_action_queue` is the mission-HUD precedent's shape but re-**resolves**
the whole plan, which a colour slider would fire once per tick. The panel already had a UI-only
re-render (the volley toggle's, reading cached `_last_entries`), so the knob takes that.

### What the drag survived on

Only the row's INTERNALS changed. The row is still the sole direct child of its indent
`MarginContainer`, and that wrapper is still a direct child of the section's inner `VBox`, so
`row.get_parent().get_parent()` and `_row_in(wrapper).get_child(0)` are untouched — and the section
card wraps **above** the `ScrollContainer`, never between it and its inner list, so `_render`'s
height cap still measures what it always did. Insert a styled wrapper between row and list and
`reorder_requested` fires with an empty actor array — silently, in production.
`tests/ui/test_queue_row_drag.gd` is the guard; its `_move_section` helper now walks for a
`ScrollContainer` by type, the same shape `test_watch_note_reaches_the_panel.gd` already used.

### Two declared gaps

A **heal** short-circuits above the elemental stage, and a **tile hit** is built by
`TileHitAction.make` rather than `_resolve_one` — so neither records `elements`, and both wear the
neutral rail. Stated rather than left to read as an oversight; both are one line if content ever
wants them.

### Round 2 — the play-check rulings (dev, 2026-09-03)

He liked the direction and gave six corrections. Four are worth keeping as rules rather than as a
changelog, because each names something the first pass got structurally wrong rather than merely
mis-tuned.

**A ROW SITS ABOVE ITS SECTION, NOT IN IT.** The first pass put the row at `0.137` against a `0.09`
section card — a step of nothing, and his reading was the honest one: *"it doesn't make the action
queue row stand out from the rest of the menu, and it's hard to see things against the background."*
The section is the **gutter** and the row is the **card lying on it**, so the contrast belongs on
the row (`0.23`), not in a darker section. Darkening the section instead would have made the panel
muddier while leaving the row exactly as hard to read.

**A 32px SLOT BOUGHT NOTHING AND COST THE WHOLE DOCK.** *"These rows are too tall. We can barely fit
one and a half of them on screen."* The action art is authored at 16 and was being upscaled 2×, so
the height was paid for no detail at all. Every slot is 16 now, the leader's crown is cut, and the
row lost its `custom_minimum_size` height floor of 34 — which would have held rows tall whatever the
slots did, and is the kind of leftover that makes a size change look like it did nothing.

**ONE SCROLL IN THE PANEL, AND IT IS THE OUTER ONE.** *"If there is space available, we shouldn't be
using scrollbars, we should be stretching to fit it until there's none left."* Each section owned a
`ScrollContainer` capped at `SECTION_MAX_HEIGHT = 160`, so a section began scrolling while the dock
still had 300px of empty space under it. Sections take their natural height now; only `OuterScroll`
catches overflow. That deleted the cap, `_section_scrolls`, and `_render`'s measure-after-a-frame
pass together — **a per-section cap is a second answer to "how tall may this get", and the panel's
own height was always the first one.**

**A STATUS BELONGS UNDER THE UNIT RECEIVING IT.** The consequence line started at the row's left
edge, i.e. under the ATTACKER, which he read immediately as *"confusing and unintuitive... that needs
to be below the image of the unit who is getting the status."* It is not a layout preference — a
chip under the attacker is a **lie about who is wet**. `Consequence` is indented to start under
`TargetTexture`.

The other two were straightforward: the `hp→hp` digits get the same tinted card the chips wear
(*"all the other text looks much more designed and professional, the damage numbers should have that
feel too"*), and Execute had **no stylebox at all**, so it was drawing the engine's default grey on
a grey panel — crimson now, with the disabled look still `EXECUTE_DULL`'s modulate over it rather
than a second style to keep in sync.

**The trap the readout card set on the way in**, worth knowing before adding any slot to this row:
the card carried the line's horizontal `size_flags`, so a row that HIDES it — a move, which has no
number — let the whole line collapse and packed the cancel X against the target sprite, breaking the
row's own "the X keeps its slot on every row so content stays aligned" rule. **A slot that can be
hidden must not be the slot holding the expand**; a dedicated `Slack` control owns it now, pinned by
`test_the_cancel_x_holds_the_right_edge_on_a_row_with_no_number` (falsified: X at 1146 against 1183).

### Round 3 — the chips come up into the line (dev, 2026-09-03)

Two corrections, and the second one reversed a rule round 2 had just written down.

**"ALL THE ICONS" MEANT THE UPSCALED ONES.** Round 2 read *"all the icons should be shrunk down to
the 16x16 size, including the arrows and the crossing swords"* as covering the unit sprites too,
on the reasoning that leaving them at 32 would keep rows 32px tall and not solve the height problem.
That was the wrong half to give up: *"I like that the big ones shrunk, but the small ones, the unit
sprites, shrunk too, and now they're not very readable."* The action art is authored at 16 and was
being drawn at 32 — shrinking it costs nothing and was the whole point. A unit's map sprite is
authored at 32 and shrinking it destroys the one thing a row is read by. **The rule the two share:
shrink what was being UPSCALED, never what was authored at the size it draws.**

**A CONSEQUENCE CHIP BELONGS IN THE LINE, NOT UNDER IT.** Round 2 indented the chips to start under
`TargetTexture`, which satisfied *"below the image of the unit who is getting the status"* and cost
a whole second line per elemental hit. He spotted the slack it was ignoring: *"we have room between
the rightmost unit and the damage, I think instead of fitting the statuses in an under row, we could
fit them there."* Measured, that gap is **~40px** on a 216px dock — the line is 181 wide and its
fixed contents (32 + 16 + 32 sprites, a 35px readout card, a 16px X, five 2px gaps) take 141.

So `Consequence` is now an `HFlowContainer` sitting **in the line** between the target sprite and the
readout, and it does three jobs at once:

- **it is the slack**, holding the line's horizontal `EXPAND` whether or not it has chips — which is
  what keeps the cancel X on the right edge of a numberless row, the thing round 2's readout card
  nearly broke and needed a dedicated spacer for;
- **it wraps rather than clips**, so a crowded hit costs the row a second line and never a word
  (measured: two chips take the row 24 → 40px, with its minimum at 209 inside a 215px section);
- **it keeps the receiver rule** — a chip after the target sprite is still not a chip beside the
  attacker, which is the part that was never about layout.

**THE BADGE WORD IS ITS OWN FIELD.** *"Electrocuted is a long word, so we could shorten it to Shock
to make it fit."* Shortening the authored `popup` would have done it in zero code, and it is what he
proposed — but `popup` is read by the glossary's composed interaction line and by the bug report,
where there is room for the dramatic word and it is the better one. `ElementalReaction.short_name`
is therefore a **declared** second representation (Law #4): two genuinely different questions, one
accessor (`badge_name()`, falling back to `popup`), and blank on the reactions whose word already
fits. Authored: `Shock`, `Shatter`, `Dried`, `Deep` — **retuned 2026-09-04 against a law that
measures them**, where round 3 had eyeballed the shortening and left two of the four overflowing.

**One claim from this round that was wrong and is worth keeping wrong-side-up:** the first version of
the chip comment said text-only was forced by the measurement. It is not — a mutant put the 16px icon
back and nothing clipped. Text-only is a *choice* about height (an icon costs ~19px, which is what
decides whether a second chip wraps), and the icon keeps its place in the tooltip. **A comment that
says "measured" has to name a measurement that was actually taken**, or the next reader inherits a
constraint that does not exist.

**Round 4, one line, and it is a rule about REUSE.** *"The text for the void and falling is grey
against grey, which is not readable."* Those pills — `"Fell 2!"`, `"Drowning!"`, `"Into the void!"`,
`"Insulated!"` — were tinted `ElementPalette.NEUTRAL`, which is the **rail's off state**: a
structural grey deliberately chosen to *disappear*. Reusing it as TEXT inverted its whole purpose
(measured at the fix: luma 0.29 against a row at 0.23, a delta of 0.06). `QueueStyle.EVENT_TINT` is
its own value now, deliberately **off the element wheel** — every element colour is saturated, so a
cool near-white cannot be mistaken for one, and the obvious warm amber would have collided with
Earth's ochre. It takes a knob, which is the one exception to this file's *no knobs on the chrome*:
the chrome mirrors a panel that has none, while this is a colour the queue INVENTS and that has to
read against the element chips beside it. **The general form: a colour picked to recede cannot be
promoted to a colour that must be read** — check what a value was chosen FOR before borrowing it.

### Round 5 — the losing palette comes back as a CHOICE

*"I'm looking at your plan again, and I really do like the parchment option too. Can you give me a
player setting toggle for it?"* The grill offered Slate and Parchment, he picked Slate, and round 5
hands the loser back without taking anything away: `PlayerSettings.QUEUE_PALETTE`, two options, and
no UI work at all — the settings page is a projection of `DEFS`. That is [#422](https://github.com/Phaazoid/Godoiosis/issues/422)'s
relationship exactly — **the dev authors what is IN a palette, the player picks BETWEEN palettes** —
so nothing moved out of `GameKnobs` and nothing became a `Scale` row.

**The fork that set the ticket's size** (dev ruling, 2026-09-04): the seven element colours are tuned
to *glow* against a dark ground and read as pastel mush on cream, so Parchment either authors a
second seven or **adapts** the one authored set. His words: *"I'm good with adapting the colors to
work with the cream background."*

**The split that falls out of that is the reusable part:**

| | what it is | how a palette gets it |
|---|---|---|
| an element colour | **semantic** — fire is orange on any ground | **ADAPTED** — hue carried through untouched, only ink weight moves |
| a chrome colour | **a role** — *the text that reads against the card* | **AUTHORED** — near-white on slate INVERTS to near-black on cream |

An inversion has nothing to derive from, which is why the 22 chrome roles are a table and the seven
elements are a function *(34 roles and nine elements today)*.

**It also corrects a line this project had written down as the cost of palettes.** `CLAUDE.md` says a
palette *"leaves the knob tuning a set nobody is looking at"* — true of `OverlayManager.AIM_PALETTES`,
whose alternatives **re-author** their colours, so a colour knob is inert while one is picked.
Parchment derives its element inks from the same seven statics those knobs write, so **dragging the
Fire slider moves both palettes**. That is the cost of RE-AUTHORING, not of palettes: a palette whose
values are semantic should adapt, and only a palette of *roles* has to be authored twice.

**DEFAULT is not a row in `PALETTES`** — #422's own ruling, load-bearing twice over here: a DEFAULT
row would be a *copy* of the authored consts, so `EVENT_TINT`'s knob would write a static the panel
had stopped reading, and the copy would drift the first time either end was tuned. `ink()` falls
through to the authored value instead, and `_authored` is a `match` rather than a const Dictionary
because a const table would snapshot that static at parse time.

**Two things had to grow before a swap could reach the screen, and both were invisible while there
was only one palette:**

- **`_cached` keys on the PALETTE.** Every stylebox is built out of `ink()`, so a cache keyed on the
  name alone hands the parchment panel the slate box it built first — the chips repaint and the
  frame, the sections and the rows do not. The key lives inside `_cached` rather than at each caller,
  so nothing has to remember.
- **`restyle()` re-applies the CHROME.** It was set once in `_ready`, which is correct exactly as
  long as a palette never changes: a swap re-rendered every row and left the frame, the title and
  Execute wearing whatever the game booted in. It sits above the empty-queue early return on purpose
  — an empty dock has no rows to re-render, and its panel still has to be right before the next order
  shows it.

Both are the same shape as `SettingsScreen.show_screen`'s exit act, which now carries two of them:
**a surface painted on an EDGE rather than polled needs someone to fire that edge when a setting
moves**, and the settings page is where that someone lives.

**What the tests deliberately do NOT pin.** The contrast law runs against **Parchment only**.
Parchment's ink is *derived*, so its readability is a property of the adaptation rather than of any
authored colour — an HSV colour at value `v` has luma ≤ `v`, so the floor is met by construction for
every hue the dev could ever pick, and only tuning the ink DEPTH pale can trip it. Putting the same
floor over the authored slate seven would quietly make seven knobs un-tunable past a threshold, which
is a constraint this ticket never agreed to and the tuning razor forbids.

The two ink values take knobs of their own and are **inert while Slate is live** — #422's cost
pointed the other way, and acceptable here for a reason it is not there: you tune them while
*looking* at Parchment, and the panel repaints under the slider.

### The row that escaped the dock — and the guard that could not fail (bug report, 2026-09-04)

*"The action queue row somehow got too big for the actionqueue. Might have had to do with resizing
the window? I haven't been able to repro."*

**It was not the resize.** The UI lays out in a fixed 1280×720 design space stretched to the window
(#659), so the dock is 216 design-px at every resolution. What escaped was a **consequence pill wider
than the line's leftover slack**, and he could not reproduce it because he was looking for the wrong
trigger: his board has void holes, a shove killed someone into one, and `"Into the void!"` is the
longest string the queue can print.

Measured on the real scene: the dock is **216** with **198** of row inside it; the line's fixed
contents (two 32px sprites, the verb, the hp card, the cancel X, five gaps) take **152**, leaving a
**46px** slack — and `"Into the void!"` is **72**. The row's right edge landed **4px past the panel**
with the cancel X flush on the border, and `OuterScroll`/`SectionsBox` grew 200 → 232 to carry it.

**The mechanism, which is a Godot fact worth carrying: an `HFlowContainer`'s minimum width is its
WIDEST CHILD.** Wrapping only ever happens *between* chips, never inside one, so a single over-wide
chip demands its full width from the line — and nothing between the row and `BackgroundPanel`
imposes a ceiling, because a plain `Panel` neither constrains nor clips its children. Minimum sizes
propagate upward and the whole column simply moves out of the dock.

**Two of my own round-3 claims were wrong, and they are the same mistake.** I reported *"a crowded
row's minimum is 209 inside a 215px section"* as evidence it fit. **That 215 was the section already
grown to fit the row** — I measured the symptom and called it the budget. The two guards written from
it compared the row against that same growing container, so **neither could ever fail**: one passed
at 224-in-230 while the row hung outside a 216px dock. The general form is worth more than the fix:

> **A budget that expands to fit whatever it is measuring is not a budget.** Assert against a
> reference that is *anchored* — here `BackgroundPanel`'s own rect, which the `.tscn` fixes — never
> against a sibling in the same layout pass.

The crowd guard was blind a second way besides: it crowded the row by **count**, using two short
words, which the widest-child rule makes irrelevant. **Pinning "several of these fit" says nothing
about "one big one fits."**

**The fix is what round 3 already invented, applied to the other kind of pill.** A reaction's badge
had been split from its dramatic word (`short_name` / `popup`); the world-event pills never were, and
rendered `popups` verbatim — a channel built for the **board's floating text**, where there is room
and nothing has to fit. So the row now builds those chips from the outcome's **recorded facts**
(`insulated`, `fall_levels`, `drowned`, `removed`) rather than parsing them back out of strings
*(since [#1629](https://github.com/Phaazoid/Godoiosis/issues/1629) through `OutcomeFacts.of`, which
the right-click `MatchupCard` shares)*,
prints its own short badge, and puts the dramatic word on hover — which is where the dev is taking
this anyway: *"I will probably slowly replace all of these with icons only... and we can move text
into hover menus when that time comes."*

Three of those four facts were **already on `ResolvedOutcome`**; only `insulated` had to be added,
and that file's own rule asked for it — `elements` holds what *survived*, so an insulated hit and a
non-elemental swing both arrive with it empty and nothing else could tell them apart. Reading facts
also deleted the string bookkeeping that decided which popup belonged to which reaction.

**`tests/ui/test_queue_badge_widths.gd` is the law**, and it measures every badge the row can print —
authored `short_name`s, state words, the four world events — against the anchored dock, **with the
widest hp readout in the line**, because a badge shares that line and sizing against a narrow one
leaves ~15px of budget a real three-digit exchange takes back. It priced the words rather than
guessing them: **`Immune` and `Drowned` both failed**, which counting characters would never have
shown (a proportional font makes `Thermal` overflow where `Chilled` fits). Authored badges are now
`Fell N` / `Drown` / `Void` / `Shrug`, and two reaction words were retuned with them. *(`Ashore` joined
them with #1779: a shove that brings a body out of deep water.)*

### A text role is a WEIGHT and a GROUND (#814, reported 2026-09-07)

*"I have the parchment style up reading the new loadout menu, and a lot of the text is white on off
white and unreadable."*

[#774](https://github.com/Phaazoid/Godoiosis/issues/774) named this fault and fixed one instance of
it. Twelve more were live in the pre-mission surfaces, and the reason they kept happening is that
`QueueStyle`'s text roles were only ever half a decision. **Under Slate every ground is dark**, so
one value could answer both *how loud is this text* and *what is it lying on*, and the second
question was invisible. Parchment inverts the paper and splits them:

|             | on the dark **frame**  | on **paper** (section / row) |
|-------------|------------------------|------------------------------|
| **title**   | `TITLE_TEXT`           | `NAME_TEXT`                  |
| **body**    | *(nothing needs one)*  | `BODY_TEXT`                  |
| **muted**   | `FRAME_TEXT`           | `HEADER_TEXT`                |
| **refused** | `FRAME_REFUSED_TEXT`   | `ROW_REFUSED_BORDER`         |

The empty cell stays empty: a role nothing needs is a role that will be picked wrongly.

**Slate did not move, and it is unchanged by construction rather than by inspection.** Each new role
took its Slate value from what its own sites *already rendered* — the engine's Label default for
`BODY_TEXT`, `TITLE_TEXT`'s own for `NAME_TEXT`, `HEADER_TEXT`'s for `FRAME_TEXT`,
`ROW_REFUSED_BORDER`'s for `FRAME_REFUSED_TEXT` — so only the Parchment column is new authorship.
`test_queue_palette` pins each to its provenance, which is what turns "slate is unchanged" into a
property; `BODY_TEXT`'s is read off `ThemeDB` rather than retyped, so an engine that changes its own
default reds and names itself. These are chrome, so authored consts with **no knobs**, per that
file's own rule that a knob on the chrome is a second place to tune one look.

**A third projection of `_adapt`.** Two chips on the card — a prosthetic's blue, an ability's violet
— were hard-coded pale tints authored to glow on a dark ground, and pale enough to glow is pale
enough to vanish on paper (contrast 0.08 and 0.11). Their HUE is what carries the meaning, so they
take `QueueStyle.adapted_ink()` alongside `element_ink`/`state_ink` rather than a pair of chrome
roles that would have authored the same two hues a second time.

**The law had to be a TREE WALKER, because a colour-pair test is structurally blind to the failure
that produced the report.** Five of the twelve sites carried *no `font_color` override at all* and
drew the engine's near-white: there is no colour to look up, so there is nothing for a pair test to
compare, which is exactly why the suite was green while the screen was unreadable.
`tests/ui/test_pre_mission_contrast.gd` builds the real screens under both palettes and asks each
control what it will actually draw with — `get_theme_color`, i.e. override → theme → engine default
— against a ground **composited down the ancestor chain**, since a stylebox may be translucent
(ModalCard's frame was the engine's panel at alpha 0.6, and is `panel_box()` at 0.97 since #820 made a solid frame the default -- still translucent, so the compositing is still load-bearing, and this suite is what proved the swap kept every pair legible under both palettes). One case, every finding, named by node path:
a failing case truncates the rest of its suite file, and a sweep whose first finding hides the other
six is a sweep you run seven times.

**Three things it found that the ticket had not enumerated**, on its first run: `ShapePlate`'s
caption sits *outside* the plate's own cells and so is on the frame, not on paper; the fitting card's
"empty" placeholder was wearing `SECTION_BORDER`, a *border* borrowed as ink, at a gap of 0.12 **on
Slate**, which no palette caused; and the walker's own first version substituted a button's chrome
for its ground instead of compositing it, which is a reading a translucent box makes wrong.

**And a mutant found the door the walker could not see.** #745's hover rewrites the stat grid in
place and puts it back, and "back" was spelled as *removing* the `font_color` override — correct only
while the resting colour is the theme's, i.e. only while the ground is dark in both palettes.
Restoring that one line leaves the walker, `test_queue_palette` and all of `test_pre_mission_screen`
green at 32/32, because the walker measures the tree as **built** and never drives the transition.
The generalizable form: **a sweep over a surface's resting state is blind to every state it can be
put into** — enumerate the doors that write the same property, not the property.

One consequence outside the roles: `PlayerSettings`' own description still said Parchment dressed
*"the order panel on the right"*, which stopped being true when the pre-mission surfaces adopted the
palette. Ruled a whole-UI skin (dev, 2026-09-07), so the setting is now **Menu colours**.

### The Inspect dock and the info card join the palette ([#1105](https://github.com/Phaazoid/Godoiosis/issues/1105), 2026-09-27)

The palette was ruled a whole-UI skin above, and the two panels it had never reached were the ones slate was copied FROM: the Inspect dock's scene boxes were `PANEL_BG`/`SECTION_BG`'s source, so under parchment it stayed dark beside a parchment screen, and the info card was a salmon box of its own. Both now ask `QueueStyle`, and their scenes carry no box of their own (the queue scene's precedent):

- **The dock:** the frame is `panel_box()` (dark in both palettes, so the stats on it keep their colours and only the muted tags take `FRAME_TEXT`), the inventory and squad boxes are `section_box()` paper, and the slots are the queue's `row_box` with the **selected** slot in the row's hover look. The slot names moved from `modulate` to a font colour, because `modulate` multiplies the theme's white and cannot darken it for paper; `modulate` is also invisible to the contrast walker.
- **The info card:** both faces wear `panel_box()`; a tile card's sections are `section_box()` under a `header_box()` strip, rows in `BODY_TEXT`, explanations in `HEADER_TEXT` (drawn and approved as a mockup).
- **`EMPHASIS_TEXT` is a role of its own, crimson in BOTH palettes** -- an equipped or worn item, a squad's count and leader. The dock's gold adapted to parchment as a dark mustard; drawn on paper it read badly, and of the candidates the dev ruled for a TEXT colour over a border or fill, because *"we don't want to communicate things differently in the slate than in the parchment."* It equals `READOUT_ENEMY` today and is kept separate on purpose: what marks your gear and what marks an enemy are two questions.
- **Both restyle on Settings close**, beside the queue (`SettingsScreen.show_screen`), since either can be up behind the page.

The contrast walker moved to `tests/support/palette_contrast.gd` so `tests/ui/test_info_card_contrast.gd` asks the same law of these surfaces; it learned `RichTextLabel` (the squad box) on the way.

The action-queue panel's section headers joined it in [#1356](https://github.com/Phaazoid/Godoiosis/issues/1356) (`tests/ui/test_queue_contrast.gd`). They had read the slate const `QueueStyle.HEADER_TEXT` rather than `ink(Role.HEADER_TEXT)`, so they stayed slate grey on parchment's tan, a gap no pair test could see. That suite walks only the header strips: every row carries a hidden `DescriptionLabel`, and the walker cannot tell a hidden label from a drawn one.

## A ring frames the CHARACTER, not the canvas ([#930](https://github.com/Phaazoid/Godoiosis/issues/930), BUILT 2026-09-12)

The aura readout is a ring of ticks around a portrait, on the pre-mission card and in the inspect panel both. Three things it settled are about looking at things generally rather than about aura.

**The measurement moved, not the number.** Every 32×32 map sprite draws its ink in the lower half of its sheet — `x 8..23, y 13..31` — so a ring centred on the sprite's BOX sits a third of the box above the person inside it. #560 found that scanning the deployed-force strip and solved it there as `INK_OFFSET = (-4, -11)`: the right answer, at one size, in one screen's constants. A second consumer at a different size cannot reuse a pixel offset, so the **texel rect** is now `MapSpriteInk` and both surfaces derive from it — `window_offset()` reproduces the shipped `(-4, -11)` exactly, which is what makes this a MOVE rather than a rewrite, and a test pins that it still does. **Law #4 belongs on the measurement, not on whichever consumer solved it first.**

**[#937](https://github.com/Phaazoid/Godoiosis/issues/937) replaced the art underneath all of that, and the measurement is the only thing that had to move** (2026-09-13): `SHEET` 32 -> 64 and `INK_RECT` to the Zerie median box, both read off the extraction tool rather than typed. The `(-4, -11)` provenance pin went with the art it described -- re-pinning whatever the new art produces would be a number nobody could check -- and its case now asserts the PROPERTY it was really protecting, that a sheet-sized sprite at `window_offset()` centres the ink in its window. **A provenance pin outlives the move it witnessed, not the content it measured.**

**...but the SWEEP that carried that law missed a surface, and the card is it ([#990](https://github.com/Phaazoid/Godoiosis/issues/990), 2026-09-16).** #937 re-derived `ActionMenuController`, `UnitSprite3D`, `MapSpriteInk` and `PreMissionScreen` off the ink and left `AuraRing` fitting the whole 64px CELL into its 52px box -- so 52px of column bought ~19px of character, and the ring, honestly framing ink that really was that small, came out 32px across inside a 52px node with the top 28 of it blank canvas. The **24px deployed-strip disc drew the same character larger**, cropping at 1:1, which is the measurement that settles *is there room* without an opinion in it. The card ZOOMS now -- `MapSpriteInk.ink_fit_rect` is the third answer beside the offset and the reach, and the sprite is drawn to fill the ring rather than the box -- which made the ring concentric with its node and retired the `Fit` enum, both of whose branches then computed the same centre. **A measurement law must be swept over every surface that DRAWS the art, not every surface that reads the helper**: all five read `MapSpriteInk`, and the one that was wrong was wrong about what it did with the answer.

**[#1082](https://github.com/Phaazoid/Godoiosis/issues/1082) (2026-09-27) found the surface that law's own enumeration could not: the action-queue row drew the sheet without reading `MapSpriteInk` at all**, fitting the whole 64px cell into a 32px `TextureRect` -- a third playtest report of the same bug, and the one a grep for the helper can never list. **Enumerate by what reaches the ART** (`get_map_sprite_texture()`, `unit_data.map_sprite`), never by who calls the helper. It gave the helper a fourth answer, `portrait()` -- at first a 1:1 window of the sheet as a texture, ink centred across and feet on the window's floor, for a slot that can only be handed a texture -- and it passes anything not sheet-sized through untouched, because the row's target slot also shows a move's 16px terrain icon. **The window stopped being 1:1 a day later (2026-09-28): the dev asked for the sprites to FILL the slot**, was shown a to-scale mockup of a shared zoom beside a per-sprite fit, and ruled the per-sprite fit. `portrait()` now hands over the square around THAT sprite's own ink (`MapSpriteInk.ink_of`, which is `BoardMirror.opaque_bounds` cached per texture) and the slot's `TextureRect` stretches it, so every unit fills its slot and nothing is cut off, at the declared cost that units there no longer share one scale. It is the one surface that does not read `INK_RECT`, and the one where the median is the wrong answer: a zoom sized to it cut the lance, scythe or blade off five of the twelve characters the shipped missions field.

Two things about the SHAPE of that fix worth keeping. The old case pinned *the ring sits below the box's middle*, which is how an ink-centred ring proved itself while the sprite was fitted cell-and-all -- and the fix makes that false, the centre being the box's middle exactly. **A test's assertion can be the right rule wearing the old mechanism's arithmetic**, so the rule was restated against the two values together (the drawn ink fills the ring's inner circle) rather than deleted. And filling the ring with the INK means the CELL is drawn larger than the node, so an outlier sprite -- `INK_RECT` is a MEDIAN and the pack's big monsters overflow it on purpose -- puts its own overflow outside the column; declared rather than clipped, because the ring's ticks reach the node's edge and a clip would shave them.

**Geometry is derived from the rect a widget lands in, never from a size passed to it.** The panel's ring is a `FULL_RECT` child of a `Panel`, and a `Panel` aggregates no minimum from its children — so the constructor argument that looked like it sized the ring never did, and the scene's own 108 was silently the only answer. Two answers to *how big is this*, agreeing by luck. A mutant is what found it: growing the constant changed nothing at all, which is the tell that a value is not load-bearing.

**Fixed positions are what make a wheel learnable, so the ORDER is a rule with a reason.** `FIRE / AIR / WATER / AETHER / EARTH`, clockwise from twelve: Fire↔Water and Earth↔Air are the two elemental oppositions, five arcs put the furthest pair 144° apart, and this order puts *both* pairs there — Aether, the odd one, takes the arc left over. Because the positions never move, colour alone carries identity at card scale and no labels are needed; the tooltip names what the cursor is in.

**A docked panel has a height budget and nothing says so out loud.** The inspect panel is 300 × **720** — the viewport's own height — and its body already wanted 648 of that before this ticket, so every future row competes for 72px. The first attempt put a 160px wheel in the body and overflowed by 92: the squad box and the states bar ran off the bottom of the screen, silently, because a `VBoxContainer` lays its children past its own rect without complaint. The ring moved onto the portrait (108px box, +12px of header) and the budget is now a law in `tests/ui/test_unit_info_panel_refresh.gd`, asked as a property against the panel's own height rather than as a pixel count — the lesson [#723](https://github.com/Phaazoid/Godoiosis/issues/723) learned on the title screen, arriving at a surface that is not a `ModalCard`. It reads the outermost CONTAINER, never the panel `Control`, because a plain Control aggregates nothing and answers `(0, 0)` however much is built underneath it.

**The budget decided [#1105](https://github.com/Phaazoid/Godoiosis/issues/1105)'s first layout, and then the tile left the dock altogether.** Re-measured on every authored unit: **660 of 700**, so a tile's sections could not simply go under a unit's. The first build answered with a Unit/Tile switch in the dock's header and a scroll area for the tile body (three watches, two zones and a fire on one cell need 766 there); the 2026-09-27 ruling put the tile in the info card BESIDE the dock instead, which retired both. **The card cannot scroll** (the wheel zooms the board), so it has to fit: at its 300px width it measured 94 (plain grass) and 632 for the three-watch case, of the 704 the screen leaves it (98 and 636 before the palette's header strips) -- and 675 since #955 split that case's two zones into a section per kind and framed the picture, pinned alone and beside the dock by `tests/ui/test_tile_inspect.gd`. The two ways to show a unit card and a tile card at once were drawn for the dev first (stacked: 225 + 4 + up to 636, off the bottom; side by side: 464px wide), and his answer was one card at a time. Getting there needed one fix, and it later needed a second: a free-floating card of autowrapped rows reports a tall minimum before layout hands the rows their width, and the container never shrinks back by itself, so the first measurement read 514px for one line of grass; `HoverInfoPanelControl` snaps its tile panel down whenever its minimum settles lower. The second was the GIANT CARD (dev report 2026-09-27): the redraw also sized the card to that tall mid-layout minimum on the spot, and the snap waits on a signal that fires only when the minimum changes from the LAST value it reported -- so a second tile with the same readout settled straight back to it and the card stayed 514px tall, parked off the top. Nothing but the snap may write the size now; a per-frame fit was tried as a backstop and dropped, because no case needed it and it hid that old line coming back.

**[#1324](https://github.com/Phaazoid/Godoiosis/issues/1324) (2026-10-21) found the card full, and the answer was one section at a time.** Re-measured in a real 1280×720 window, the three-watch case had grown to **701 of the 720** before any gas, and the new Air section took it to 908 with its rows entirely below the screen. Folding the air into one Ground row still ended at 814, so no layout of the rows could fit. The dev saw the screenshot and ruled for paging, then picked from four drawn mockups: **a tab row** (one tab per section in the mark its header wears, the shown one lit) **with an arrow beside the key** so the player can see what the key does, and **T** as the key. A tile opens on its first section; a live redraw keeps the section on show by its layer and heading, so a section appearing ahead of it does not turn the page; a click on a tab jumps to it. The busiest card is now 307 px on its tallest page. `tests/ui/test_tile_inspect.gd` measures every page against the screen, drives the real T key and the clicks, and turns from the tallest section to the shortest to prove the card gives the height back.

**[#966](https://github.com/Phaazoid/Godoiosis/issues/966) (2026-09-28) spent 38 of what was left on the inventory.** Its item slots were a two-column grid of plain `Panel`s, which lay out nothing, so every row sat at its slot's top edge and a name wider than the slot ran past the border. Measured in the game's own font, the grid gave a name 98px: 13 of 43 authored names did not fit on their own, and almost no equipped or worn item fit once `(E)`/`(W)` was added. Four fixes were drawn to scale (trim the line, trim the name and pin the tag, two lines, one column), and the dev picked **one column of full-width rows**, where every authored name and tag fits (236px against a widest of 197). The section went 140 → 178 and the body **660 → 698 of 720**, so the budget has 22px left, and in one column **each inventory slot past six costs 28px** (a `Deep Pockets`-style slot bonus would fail the law). The label trims with an ellipsis only as a guard against a future name the column cannot hold, so it can never widen the panel (#685's edge); `tests/ui/test_inventory_slot_layout.gd` pins the centring, the containment, the column span and that trim against the panel's anchored rect.

**[#1033](https://github.com/Phaazoid/Godoiosis/issues/1033) (2026-10-08): the dialogue owns the bottom strip while it talks.** The card parks on the screen half opposite what it describes, and with the dock open its bottom park sits right of the dock, on the dialogue box (a playtester's report; since #1034 the box draws over the card, so the card's foot was what vanished). Ruled: while a dialogue is up, a card that would park at the bottom parks at the TOP instead, dock or no dock, and goes back down when the line ends. The cost was taken knowingly: a card for something in the top half then sits over it. The card asks `ScenarioDirector.is_talking()` -- the answer the playback skip already reads -- through a source `game.gd` wires, and re-parks when the answer flips, because a line can begin under a card that is already up (the Prolog's `UNIT_SELECTED` beat starts as the ring opens). Pinned by `tests/ui/test_card_yields_to_dialogue.gd`.

### Marking a zone on the board: a rim, a wall, an emblem ([#955](https://github.com/Phaazoid/Godoiosis/issues/955) part 1, 2026-09-27)

The problem and the rulings are `missions.md`'s; this is how it draws. **`ZoneMarks` (`Classes/board/`) is the one home** -- MoveGrid's shape, statics both views read and the Game tab tunes (*Markers > Zone marks*), art GENERATED rather than baked so a knob moves it.

- **The rim.** Every cell of a drawn zone wears a texture for the sides it faces out of (`cell_masks`, which also notches an L's inner corner): a dark outline, a bright line, then a glow fading inward to a faint fill. White-with-alpha plus BLACK, tinted by the kind's colour -- black survives any tint (#325's ring trick), which is what keeps green-on-grass readable. It is generated at `BoardOverlays.ART_PIXELS_PER_CELL` (16), because a SPRITE marker's quad is sized by its art's pixels. The diorama draws it on **`Layer.ZONE_MARKS` (-5)**, tinted by the kind's LIVE layer colour; the flat view draws the SAME texture object as sprites sized to its own tile (`OverlayManager._rebuild_zone_marks`), so the two views cannot disagree about what a zone looks like. Nothing washes a play zone any more: the four kind `LAYERS` rows are each kind's colour home, and the flat view's four wash layers are gone.
- **The wall** (the diorama only). **`ZoneWalls`**, vertical strips standing on `ZoneMarks.wall_outline`, one mesh per wall CELL since [#1118](https://github.com/Phaazoid/Godoiosis/issues/1118) so a tear-out can place each with its ground -- the tracer the COH line and the enemy focus edge share, stepped `WALL_INSET` (half a texel) inside the zone, trimmed at outer corners and run on at inner ones so the ring stays closed -- faded upward with a shimmer on `zone_wall.gdshader`'s own clock.
- **The emblem**, one per zone on the cell `emblem_cell` picks, on **`Layer.ZONE_EMBLEMS` (-3)** in the diorama and as a sprite in the flat view.

A zone knob restyles both views through one door (`GameKnobs._restyle_zone_marks`, `_restyle_move_grid`'s shape): the diorama re-reads `ZoneMarks` every frame, and the flat sprites are rebuilt.

**A kind's COLOUR has one live store since [#1374](https://github.com/Phaazoid/Godoiosis/issues/1374) (2026-10-21).** Dragging *Capture zone* used to recolour the diorama alone: the 3D read the layer's runtime colour, while `ZoneMarks.colour_of` (the flat marks, the tile card's emblem, the objectives panel's) read the authored `LAYERS` entry. The four kind layers' runtime colour is now CLASS-level on `BoardOverlays` (`kind_color`), because those three readers have no BoardOverlays node to ask (a headless Play board has none at all); `set_layer_modulate` and `layer_modulate` still write and read it, so the store per layer stays one. A colour row also rebuilds the flat sprites and the objectives panel through their existing doors (`_restyle_zone_marks`, `_refresh_mission_status`); the tile card re-reads its sections every frame already, so `TileReadout.signature` carries a section's marking colour for its diff to see the change. Pinned by `test_zone_looks`. Still open on the issue: the 2D move and out-of-range tints restate `LAYERS` with literals that differ from it (the out-of-range grid is grey flat and navy in the diorama), which no unification can fix without changing a colour he sees. *(#1374 closed 2026-10-24: the dev's 2026-10-23 ruling put the F4 flat view out of scope, and [#1492](https://github.com/Phaazoid/Godoiosis/pull/1492) fixed the `INVALID_MOVE` comment.)*

**LIT, from the objectives panel ([#955](https://github.com/Phaazoid/Godoiosis/issues/955) part 3, 2026-09-27).** Hovering a zone row in the objectives panel lights every drawn zone of its kind: a fuller wash in both views (`ZoneMarks.texture(mask, lit)`, the same rim over `ZONE_LIT_FILL_ALPHA`) and, in the diorama, a taller and stronger wall. Each wall strip now carries its own height, and its strength rides the vertex alpha, so the wall is still one mesh and one draw. `OverlayManager.lit_zone_kind` is the one store; `set_lit_zone_kind` bumps `drawn_zones_version`, so both views rebuild on the hover's edge and never per frame. Three knobs sit beside the rest (*Lit fill*, *Lit wall height*, *Lit wall strength*). The dev picked this from a drawn mockup over two alternatives: the pale wash a sentry's patrol area gets, and fading every other zone. The fade had a hole, since a board with one kind of zone has nothing else to fade. What the row itself does is `missions.md`'s.

**Why -5 and -3**: above the picked-zone highlight, UNDER every range tone -- a zone is ground, and the interaction reads over it (#346); the emblem a slot above the rim it shares a cell with. Pinned as a relationship in `test_board_overlays`. **The wall rides a tear-out since [#1118](https://github.com/Phaazoid/Godoiosis/issues/1118)** (it used to hide for the whole staged fight): each frame a staging is up, and once more as it ends, `OverlayMirror` PLACES every cell's strips at `BoardSpace.staged_offset` -- a position write, #893's place-don't-rebuild, never the rebuild. Declared: **a wall on a column the battle zoom hides (#1132) stays standing**, as that zone's rim marks do; **the flat view has no wall**, a flat view having nothing to stand one in; and **two kinds on one cell share `ZONE_MARKS`' plane** -- #955's own shared-plane finding (Level_1's extraction and deployment cells are identical before turn 1), per-kind layers being the fix if it ever shows.

**How it got here.** The dev saw three looks drawn and asked to judge them in play, so they shipped behind an experiment (PR #1114): A a painted edge, B a soft rim, C a light wall. His first play found two bugs, one cause each. *"The painted edge goes too far outside of the zone"*: the art was generated at 32 texels, copied from `MoveGrid` -- but `Layer.MOVE` is a FILL layer, whose quad is one cell whatever its texture, while a SPRITE marker's quad is its art's pixels over 16, so every edge landed half a cell OUTSIDE the zone. `OverlayManager` already warned of exactly this beside the watch mark (*"32px art is a FOUR-CELL decal"*); it was not read. *"z fighting light wall"*: the wall stood on the border, the plane a full-cell crate's face and a raised neighbour's side stand in, hence the inset. He then ruled C = B's rim + the wall, and after playing it, *"wipe the experiment, and go with C"*. The wire suite had counted marks and never measured one, which is how a two-cell quad passed; `test_zone_looks` now asks the drawn quads' footprints, every wall vertex, and the flat twin's texture identity, each falsified.



## What the enemy COULD do ([#710](https://github.com/Phaazoid/Godoiosis/issues/710) slice 1, BUILT 2026-09-16; reshaped by slice 3 and corrected by slice 4, 2026-09-17)

**The ask (dev, 2026-09-02):** *"before you've executed your plan, the game should preview which of your units the AI will attack"* -- Triangle Strategy's lines from each enemy to its target, Fire Emblem's danger zone underneath.

**Two tiers, because the two questions cost different things.** *Who CAN reach this cell* is a reach field, cheap enough to keep live; *who WILL attack whom* is a real AI turn per engaged squad, and is debounced. They ended up on separate keys for a better reason than cost, though: they answer different questions, and the dev found in play that showing both as beams was *"a bit too much"*.

**The field is `Classes/ai/ThreatField.gd`, and it is the ARCHETYPE'S OWN ENVELOPE rather than a generic danger zone:** Hold fires from where it stands, a Sentry fires only from its zone + post and only INTO its zone, Rushdown walks its whole move range; each origin is dilated by every fireable attack under the same vertical gate `AITactics._attack_candidates` applies, so the field and the AI's own builder cannot disagree about geometry. `game.threat_field()` builds it once and drops it whenever the plan or the board moves, or a unit goes down, dies or is revived *(since [#1360](https://github.com/Phaazoid/Godoiosis/issues/1360) the field stamps the store versions it was built on, so terrain needs no drop, while a door that moves, adds, removes or re-arms a unit still drops it; since [#1344](https://github.com/Phaazoid/Godoiosis/issues/1344) a build shares trace verdicts within itself only, `TraceMemo`)*: the unit's own `went_downed`, `game._on_unit_died`, and the dev Revive button (`revive()` announces only its downed clock since [#1009](https://github.com/Phaazoid/Godoiosis/issues/1009), a panel signal the field does not hear; its one other caller, a rescue, lands mid-pass, and the pass end drops the field).

**IT IS BUILT ON THE PROJECTED BOARD, the same positional snapshot the plan tier plans against (slice 4).** Slice 1 read the LIVE board, which was the only board there was until slice 2 built the snapshot -- a premise that expired without anybody noticing. The cost was a duplicate seam the dev then caught in play: the intent LINES described the board after his pending plan and these tones described the board as it stands, so a line could name a victim the tones said was out of reach, with the line telling the truth. `AIController.stand_on_projected`/`restore_cells` are the one door both tiers open.

**It carries TWO envelopes since slice 3, and the second was already being computed and thrown away.** `_origins_of` answers where a unit may fire FROM; keeping that as `move_by_unit` beside `by_unit` gives the FE two-tone for about fifteen lines. **Archetype-honest by construction rather than by a second rule** -- a Hold unit yields exactly its own cell, because that is where its archetype fires from. Under a raw move range it would paint its whole MOV and read as a charge that is never coming, which is the dev's ruling and the reason it is not FE's version of the same picture.

**COHESION IS IGNORED, and until slice 4 it was not.** `_origins_of` read `compute_move_range`'s `reachable` alone, which files every cell outside the squad's bubble under `squad_unreachable` -- measured against where the LEADER stands now. On the enemy's own turn the leader moves FIRST and `GroupMoveSolver` measures each member against its DESTINATION, so the clamped half is exactly the ground a follower walks and this field, whose whole contract is an upper bound, was under-stating it. Both buckets now: the standable footprint, the same pair `followable_destinations` unions.

**A PATROL ANSWERS OUTSIDE ITS LEASH (dev, 2026-09-17: _"technically they can attack one tile outside of their range if already there in counter situations"_).** The zone clip is a fact about a Sentry's AGGRESSION, not its counter -- and because the clipped reach is a subset of the zone while the origins cover the zone, nearly the whole red layer sat underneath the blue: measured, a melee patrol showed **2 of its 30** reach cells and a bow **5 of 36**, so the outer silhouette of the threat was the MOVEMENT tone. `_add_counter_reach` is a second, unclipped pass over the counter attack alone, borrowing `SquadManager.can_counter`'s own gates so an unarmed or dry enemy adds nothing. **It adds nothing to any archetype WITHOUT a leash either** (measured: rushdown +0, hold +0), because their counter is already inside `get_selectable_attacks()`. For a RANGED patrol the rim is its bow's own range rather than one tile, which is the consequence the dev ruled on: it will never OPEN from out there and will always ANSWER from there. It deliberately does NOT ask `is_standing_watch()` the way `can_counter` does. A watch standing NOW fires during your own move, on the cells you walk through, and that is the watch overlay's to draw, not this field's; dropping the rim there would under-state exactly where the warning matters. (This sentence used to say an armed watch was a mechanism the field "cannot draw at all". #1197 below made the field draw the lanes a watcher could set NEXT turn, so the claim is narrowed to the watch already standing.) Whether a poked sentry should then AGGRO is its own ticket.

*(Superseded 2026-10-21 by [#1377](https://github.com/Phaazoid/Godoiosis/issues/1377). The dev ruled that a Sentry's zone limits where it walks, not what it hits, so the zone clip this paragraph answered is gone: a patrol's whole reach runs past its leash, and the rim now adds nothing for a patrol either. The poked-sentry question was [#1015](https://github.com/Phaazoid/Godoiosis/issues/1015), answered by the same ruling: it fights anyone it can reach from inside its zone, attacker or not. See ai-tactics.md -> *The Sentry's leash is footing, not reach*.)*

**THE FIELD DRAWS THE WATCH SHOT AND THE CURRENT ([#1197](https://github.com/Phaazoid/Godoiosis/issues/1197), 2026-10-03).** The field promises an upper bound, and two live mechanisms hit cells it painted safe.

- **The watch shot.** Stepping into a lane a watcher could set is a shot, and a watch attack is never in the fire view ([#590](https://github.com/Phaazoid/Godoiosis/issues/590)), so the reach pass never saw one. The Carbine's Shot fires at exactly 2 and its watch lane runs 1 to 4. That was live on The Causeway's Bridge Watch, where a watch set over a cell an enemy already stood in also fired on the spot ([#1003](https://github.com/Phaazoid/Godoiosis/issues/1003)). Since [#1654](https://github.com/Phaazoid/Godoiosis/issues/1654) only an ENTRY trips a watch, so the lanes are a looser upper bound: a unit that stays put in one is marked and never shot by it.
- **Shock arcs.** A SHOCK hit runs on through water and through anyone wet, and the field never asked `Conduction`. That was live by The Quarry's ford.

So the prediction reach (`ThreatField._threat_of`) now has four parts:
1. **Fire, accumulated by attack.** Keyed by attack because the current depends on the element of the attack that made the hit.
2. **The counter rim**, as above.
3. **`_add_watch_reach`.** The union of every lane `AITactics.watch_lanes` could set from every origin, asked only of an archetype whose declared priority list has OVERWATCH (Rushdown's is NEVER), and only of the watch attacks `AITactics.watch_attacks_for` says are ready (every one since [#1433](https://github.com/Phaazoid/Godoiosis/issues/1433), not only the first).
   - These are the builder's own two doors, so the drawn lanes are the lanes it could set.
   - **They are not zone-clipped:** the shot takes anyone in the lane, and a Sentry at its post aims at the nearest enemy wherever that enemy stands.
4. **`_add_arc`.** `Conduction.arc_cells`, seeded with each attack's own cells.
   - One flood over the union is the union of one flood per aim, because it is a bounded multi-source search.
   - Not zone-clipped either; a current doesn't respect a leash.

**Your own red (`reach_from`) keeps parts 1 and 2 only.** It is a permission, and a watch in your hands shows what it can fire at, not the lanes it could set.

**A soaking your own plan hasn't made yet counts (dev, 2026-10-03, chosen over declaring it as a limit).** The board only knows who is wet now.
- The usual case is wading the ford onto dry ground beside the lit water.
- `game.threat_field()` therefore resolves your pending plan first, on the live board, through `AIController.viewer_plans` (`#1001`'s loop, extracted), and hands its hypo to `ThreatField.build`. `Conduction` reads wetness through that hypo exactly as a pass does.
- `preview_turn` passes the same hypo, so the two tiers still feed the field the same inputs.
- **It re-resolves rather than reading the plan cache, because the cache is one order stale at that moment.** `_on_unit_action_queued` and `_on_unit_action_cancelled` drop the field BEFORE `refresh_action_queue` resolves the new order, and the drop rebuilds synchronously.
- **One plan, because one squad holds orders at a time.** `MainActionMenu.can_take_main_action` refuses a squad while another is mid-activation, so `pending_hypo` reads the active squad's plan, which `viewer_plans` resolves last.
- A resolve republishes that plan's own shoves, which is what was published already, so building the field leaves the board as it found it.
- Not mid-pass, for `refresh_action_queue`'s reason: a resolve then counts the hits that already landed twice.

**Measured on every shipped board as loaded** (no pending plan):

| Board | Cells gained |
|---|---|
| The Causeway | +7 (watch) |
| The Quarry | +25 (7 watch, 18 arc) |
| Level_1 | +7 |
| The Dry Field | +8 |
| The Ford | +7 |
| Castle Assault | +1 |
| 2, Terraces | 0 |

The red grows modestly everywhere.

**Declared limits:**
- ~~**Placed-blast splash and payload landings.**~~ **Closed by [#1207](https://github.com/Phaazoid/Godoiosis/issues/1207) inside #1220 (2026-10-05).** For an attack placed at range, `Reach.get_all_attack_cells_from` answers the range ring, not the blast area around each aim, so `ThreatField._add_splash` dilates the ring by the stamp (and a payload by its knockback, then its own footprint; since #1660 the knockback plus the wind's lean). It had to land with #1220's candidate aims: the AI now drops a blast beside a target, and `_squad_can_reach_anyone` relies on the field covering every aim the AI can take.
- **A wet unit HOVERING a dry destination beside lit water reads safe until the move is queued.** The field is per cell, not per unit; queued, the field rebuilds with the unit standing there.
- **A soaking from the enemy's own turn is not chained** (their Splash, then their Spark). No shipped squad pairs the two.
- **The dormant plan preview's AI still plans against live states**, the positions-only snapshot from #1001. The field it gates is a superset either way.

> **REPEALED by [#1066](https://github.com/Phaazoid/Godoiosis/issues/1066) (2026-09-21) — the two tones below are ONE, and the ordering ruling went with them.** An enemy no longer says where it can STAND as against where it can HIT; that pair is the vocabulary your OWN unit speaks now. The record below stays because the *field* is unchanged — `move_by_unit` and `by_unit` are both still computed, and the archetype honesty and the counter rim are exactly as described — only the DRAWING merged. See *...and what #1066 re-cut about the vocabulary* at the end of this half.

**The board draws it as two fills and a leash, all on the GROUND channel (#346), all copied 2D -> 3D by `OverlayMirror`:**

- **The reach tone** (`DangerOverlay`, red) -- every cell an enemy could attack.
- **The move tone** (`EnemyMoveOverlay`, blue) -- every cell it could stand on, drawn **OVER** the reach (dev ruling: a body's standing room is the louder fact) and **UNDER** your own yellow move range, so the cell you are about to step on still reads. That ordering is the whole reason the negative sort stack moved down two in slice 3: `DANGER` shared `MOVE`'s sort 0, and with equal `render_priority` and equal depth the winner fell out of pool allocation order rather than out of the table. In 2D it is tree order; in 3D it is the sort number, and `test_your_own_two_tones_draw_over_the_enemys_field` pins the relationship (renamed with the ruling it pins -- see the repeal above).
- **The leash reveal** -- a Sentry's PATROL zone on the picked-zone highlight layer. **This reverses [missions.md](missions.md)'s 2026-09-11 "PATROL is authoring-only" ruling, on demand only.**

**BLUE for the move tone, settled against a drawn mockup rather than in prose.** Every other tone on that board is warm -- grass, dirt, your yellow range, the red reach -- so a cool hue is the only candidate that cannot be mistaken for terrain. Its risky neighbours are the cyan capture zone and the violet deployment zone. Noted for the day your own move range turns blue: the ENEMY hue moves, not yours.

> **That last sentence was FALSIFIED by [#1066](https://github.com/Phaazoid/Godoiosis/issues/1066) (2026-09-21), and the correction is worth more than the prediction was.** Your own move range did turn blue — this exact value — and the enemy hue moved too, to a reddish purple over its whole field. The reasoning above is still right about *why blue works on this board*; what it got wrong was assuming the two tones would go on belonging to the enemy. **A contingency written into canon is a guess about which fact is load-bearing, and this one named the wrong one.**

**Three ways to ask, and they compose into ONE standing set.** `game._redraw_enemy_ranges` is the only writer: *drawn = standing UNION transient*, where standing is every enemy while **V** is on else the pinned set, and transient is whoever is under the pointer. It has to be one door because `show_threat` replaces its layer wholesale, so any path painting a subset on its own erases the rest -- which is also why `drop_threat_field` repaints unconditionally rather than only while a toggle is on. **That repaint is SYNCHRONOUS and has to be:** slice 4 briefly deferred it to idle and the sweep re-derived its subject from `hovered_enemy()`, which reads `last_hovered_cell` -- written by the hover `_process` and NOT by `update_hover_visuals` -- so any path drawing markup directly lost it a frame later to a repaint that disagreed about what the pointer was on. The staleness that deferral was written for does not exist: a queued shove is already published when the drop runs, because `queue_action`'s candidate gate resolves the plan WITH the candidate before `Squad._queue_action` emits.

**The KEY'S OFF now clears the pinned set, reversing the dev's own earlier ruling (2026-09-18).** Slice 4 shipped *"a pin OVERRIDES the toggle"* — the standing set being what the door draws while the key is off, so the key could not clear it on its way down — and he changed his mind reading it back in play: *"when V is pressed to cycle enemy targeting off, I'd like it to turn off even shift clicked enemy targets."* The reason is that a pinned set had **no way back**: the pointer cannot clear one by design, an order deliberately must not, and the only remaining door was shift+clicking each enemy again. So V's OFF is the clean-board gesture, and the cost — from pins-up-with-the-key-off it takes two presses, on then off — is accepted, the intermediate frame being momentary.

**What deliberately did NOT come with it is the distinction to protect:** a pin still outlives the pointer leaving the enemy *and* an order being queued. Those are the two properties `drop_threat_field`'s unconditional repaint exists for, its comment still describes them correctly, and only the KEY moving may drop a pin. **The test's NAME was the thing carrying the old rule** (`test_a_pinned_enemy_survives_the_key_being_turned_on_and_off_again`), so it was rewritten rather than patched, into `test_the_ranges_key_going_off_drops_every_pin`, with the reversal and its date in the case itself — a renamed case is where the next reader looks for a ruling that flipped.

- **V** (`toggle_enemy_ranges`) -- every enemy at once, FE's danger zone.
- **Hovering an enemy** -- that one enemy, transiently.
- **Shift+left-click an enemy** -- PINS it, so it stays up past the pointer AND past V going off (dev: the pin overrides the toggle). Keyed by instance id, dropped in `game._on_unit_died`, and scoped to IDLE and PRE_MISSION -- the modes below own their click outright. **Right-click could not take this gesture**: it is the LIFO undo, and the most common moment to undo is right after queueing an attack, when the cursor is still sitting on the enemy you targeted.

**HOVERING AN ENEMY IS READ IN THE ENEMY'S OWN VOCABULARY (dev ruling: unify).** It used to borrow THREE of the player's layers -- the yellow `MOVE` range, the orange `SQUAD_RANGE` cohesion bubble and the red `INVALID_MOVE` -- and all three answer the RAW question, *where could this body physically walk*. The cohesion bubble was the sharpest: a third picture of enemy movement, and the one `ThreatField` deliberately ignores. The enemy arm of `_hover_idle` draws the enemy's own field and the leash and none of those. **[#1109](https://github.com/Phaazoid/Godoiosis/issues/1109) brought one back in another form**: the enemy squad's range and tethers, as a membership readout in the enemy's colour. See *An enemy squad's LINES* below.

**The FRIENDLY arm grew the other half of that ruling in [#1066](https://github.com/Phaazoid/Godoiosis/issues/1066)**, and the dev's words were the whole spec: *"friendly units having different colors for showing movement and nothing for attack range is really outdated, and needs to be fixed. Blue for movement, attack range as red, like everyone else."* Until then your unit answered where it could WALK and said nothing at all about where it could HIT, while every enemy on the board answered both. The reach is drawn on HOVER as well as on selection, on his ruling: deciding who to move is when you want to know who they can touch.

**The reach LINES are GONE** (dev, 2026-09-17: *"it's functional, but it's a bit too much"*). A beam per attacker answered the same question the two-tone fill answers for the whole board at once. `Layer.THREAT_LINES`, `OverlayManager.show_threat_lines` and `ThreatLines2D.segments` went with them.

> **REPEALED by [#1066](https://github.com/Phaazoid/Godoiosis/issues/1066) (2026-09-21), by the same dev playing it back: _"if multiple are highlighted, and you hover one, the other ranges become too dim. They shouldn't dim at all, the outline on the main one should be the only differentiator."_** `DANGER_DIM`, `ENEMY_MOVE_DIM`, `ENEMY_RANGE_DIM`, `dimmed_tone` and `show_dim_ranges` are DELETED rather than neutralised, so a stale caller is a parse error. The stroke below carries the whole job alone. The three decisions recorded here are kept as the record of *why a dim tier is hard to get right* — the subtraction in particular is a real hazard the moment anybody reaches for one again.

**...AND THE CROWD DIMS SO ONE FIELD CAN BE READ OUT OF IT (slice 4, dev: _"when hovering a specific unit, their grid should highlight"_).** With V on, three enemies union into one blob and the pointer changed nothing about it. Every enemy the pointer is NOT on now falls back to `DANGER_DIM`/`ENEMY_MOVE_DIM` -- the same two tones at `ENEMY_RANGE_DIM` alpha, so the crowd still reads as move-versus-reach, just quietly -- while the hovered one stays at full strength. Three things are decisions rather than mechanics:

- **The crowd is subtracted from the focus and never the other way.** The bright pair goes on overlapping exactly as it shipped, because the move-over-reach ruling composites blue OVER red and making those two disjoint would repaint every cell the dev approved. What must not happen is a dim quad UNDER a bright one: four coincident alphas read differently from two, so a focused cell would change tone wherever a neighbour's field crossed it.
- **With nothing hovered the dim layers are UNUSED, not merely equal**, so a board nobody is pointing at looks exactly as it did.
- **The dim is ALPHA ONLY.** Multiplying the whole `Color` the way `BLOCKED_REACH_DIM` does pulls both hues toward the dark board until neither reads as a hue -- drawn both ways in the mockup before choosing.

**A STROKE ROUND THE FOCUSED FIELD** (`Layer.ENEMY_FOCUS_EDGE`, the dev's addition to that mockup: _"a small outline to the range of the hovered unit, so that when multiple units are in a group, it is very clear which field you are hovering"_). One two-point segment per outward-facing cell edge of the whole footprint -- move and reach together, since what it answers is *this is the field you are pointing at* and not which tone a cell carries. It needed no new machinery: `ThreatLines2D.segment`'s TRACE SPACE is already the shared convention, so the flat view flattens it and `OverlayMirror` lifts it through `BoardSpace.trace_point` exactly as it lifts an intent beam, and each endpoint takes the inside cell's own corner height so the stroke follows a ramp. It DID need two things stated out loud: for a LINE layer `sort` has only ever meant render priority (`set_lines` applies no lift), so the spec names a separate `lift_sort` -- the first above every FILL -- and it carries its own beam width and brightness, because the shared trio is tuned for a laser and at the sight bead's width and bloom a stroke round forty cells reads as a rope of light.

### ...and what #1066 re-cut about the VOCABULARY (2026-09-21)

**The ask came back as a whole-readout complaint, not a range one** (dev, 2026-09-20, playing #1042/#1059): *"I think we need some changes, still. Not just to the threat lines, but to the targeting as a whole."* Four items, and then — mid-thread, in place of answering four options put to him — a replacement of the entire colour vocabulary:

> Actually, let's go with what fire emblem does. Enemy range is a reddish purple for the whole thing, movement and attack range, unbroken. Player range is what we currently have for enemies. When enemy range overlaps with your blue, it turns it a bit purplish to show that there is intersect.

**Three layers now, and the renames are the point.** `Layer.DANGER` would have meant *the player's reach* and `Layer.ENEMY_MOVE` would have meant nothing at all, so:

| today | what it is |
|---|---|
| `Layer.MOVE` (sort 0, **blue**) | where your hovered or selected unit may STAND |
| `Layer.REACH` (sort −1, red) | where it could HIT from anywhere in that blue |
| `Layer.THREAT` (sort −2, reddish purple) | the enemy's WHOLE field, move and reach together |

**THE ORDER IS THE DESIGN, and it is the reverse of slice 3's.** Yours sorts ABOVE theirs, so a cell both fields cover composites as blue TINTED purple rather than as purple — which is what says *both* with no third colour authored anywhere. That composite is what the dev judged: four purples were drawn, each in three places (alone, over your blue, beside your red), and he picked **C, "barely purple"**, with *"could perhaps be a little darker"*. A sort IS a plane (`_lift_of`), so this is a real depth relationship and not pool-allocation luck; `test_your_own_two_tones_draw_over_the_enemys_field` pins it, and a sibling law refuses the four deleted layer names outright.

**Sorts −3 and −4 fell vacant with the dim pair and are LEFT vacant.** Compacting them would move the whole negative stack, and what a shift threatens is the FLOOR — `_lift_of` is `fill_lift + sort * lift_step`, and the zone band at −7 sits at 0.012 with `fill_lift` 0.04. *(No longer vacant: [#955](https://github.com/Phaazoid/Godoiosis/issues/955)'s `ZONE_EMBLEMS` took −3 and [#1247](https://github.com/Phaazoid/Godoiosis/issues/1247)'s `QUEUED_FOOTPRINT` took −4. Nothing was compacted, so the floor reasoning stands.)*

**The one thing here that is not a colour: the player's reach may not ride `ThreatField`'s own origins.** `_origins_of` unions `reachable` with `squad_unreachable` on purpose (see *COHESION IS IGNORED* above), which is right for a **prediction** about an enemy and wrong for a **permission** about your own unit — your blue is where you may actually be ordered, so your red must grow from those cells and no others. So the walk is exposed rather than reused whole: **`ThreatField.reach_from(unit, board, origins)`** *(and an optional `bodies` since [#1529](https://github.com/Phaazoid/Godoiosis/issues/1529))*, a thin public static over the private `_reach_of` the enemy path already calls, with the origins passed IN (Law #4's *pass it in, don't rebuild it locally*). The enemy path is untouched and the counter rim and archetype rules come along for free. **The rule at every caller is that the red grows from exactly the cells drawn BLUE plus the one the body is standing on** — `get_move_range` drops that cell because there is nothing to say about walking where you already are, and everything to say about shooting from there — which is also what makes group-move mode correct for free: its blue is only the FOLLOWABLE subset, and the red narrows with it.

**Cost, reasoned rather than profiled:** one reach walk per hover change over ~40 origins, against `docs/performance.md`'s measured 1.5 ms for `ThreatField.build` over *every enemy on Castle Assault*, cached until the board moves. If hovering ever feels sticky, re-measure before believing this. *(3.6 ms once [#1197](https://github.com/Phaazoid/Godoiosis/issues/1197)'s watch and current joined it: `performance.md`'s later table.)*

**A PINNED ENEMY FLASHES** (dev: *"units that are toggled need to be indicated in some way. I think they should flash, too."*), and the surface is his ruling too — the unit SPRITE, not a marker, which gets the diorama for free through `UnitMirror`'s per-frame `modulate` copy. It is a THIRD tenant on that channel beside the aim pulse and the hover highlight, so the precedence is stated in code rather than discovered: **the aim pulse outranks it**, because *this unit is about to be hit* is news where *you pinned it* is a bookmark you set yourself. `UnitVisuals.pinned` is a flag rather than a reading of the tween precisely because the pin OUTLIVES its own pulse and has to come back when the aim moves on — the half a plain precedence misses, and its own case. `game._sync_pin_flashes` sweeps every unit on each redraw rather than diffing: `set_pinned` is idempotent, and a pin ends three ways (shift+click, the key's OFF, the body dying), so one sweep is cheaper than three correct diffs.

**THE GROUND FILLS CAME UP** (dev: *"the alpha values in the ground tile overlays are a little too light, we want to make them a bit less see-through"*), across the three range fills only. The orange cohesion bubble and the mauve `INVALID_MOVE` are deliberately untouched — see the residuals below.

**Knobs:** `OverlayManager.REACH_MODULATE`, `THREAT_MODULATE`, `FOCUS_OUTLINE_COLOR`, `ZONE_HIGHLIGHT_MODULATE`, `BoardOverlays.LAYERS[MOVE]`'s colour, plus `outline_width`/`outline_intensity`; each a `CLASS_KNOBS` or `KNOBS` row with a re-apply. **Tune them as a STACK, never one at a time** — what the player reads is what they composite to where they cross, and there is no fourth colour authored for that intersect anywhere. Note the standing fork the `MOVE` row inherits: a `layer` knob moves the 3D entry, and `OverlayManager._ready` restates the same literal for the 2D, exactly as the zone layers do.

**Declared residuals at close:**

- **The intent cone is still a see-through triangle** and the dev wants *"a solid 3D shape around the line"*. Recorded on PR #1061 with the mechanism sketched; its own pass.
- **The orange cohesion bubble and the mauve `INVALID_MOVE`** both sit beside the new blue and the new purple, and `INVALID_MOVE` is itself a desaturated reddish purple. Ruled *re-evaluate after this lands* (dev, 2026-09-20).
- **What the suite cannot see, and is the dev's:** whether the darkened purple reads against the red at the new alphas, whether the intersect says *both* without a third colour, and whether a board carrying three enemies plus your own two tones is legible.

## ...and what they WILL do ([#710](https://github.com/Phaazoid/Godoiosis/issues/710) slice 2, BUILT 2026-09-17)

The other half of the ask: not *who could reach this cell* but **who will attack whom, and for how much**. Each hostile squad's real decision is run against the board the player's pending plan will leave behind.

### The mechanism is a POSITIONAL SNAPSHOT, and that is the whole design

The preview has to answer *where will everyone be*, and the first draft answered it three times: fix the whiff gate, give published knockback an owner, teach the AI's reads to project. Each was a third of the fix -- `AITactics` picks targets and walks from the player unit's LIVE cell at eight sites, and `compute_move_range` starts a shoved enemy from where it stood.

**So the preview moves the units instead.** `AIController.preview_turn` stands every unit on its `get_projected_destination()` for the duration, plans, harvests what they intend, and puts them back. Every read -- movement, targeting, the whiff gate -- is answered correctly with no rules code edited. Safe on three facts that were checked rather than assumed: planning is wholly synchronous, `UnitMirror` reads `position` in `_process`, and `set_cell` is already the teleport door.

The generalisable shape: **when several readers disagree about a fact, moving the fact beats fixing the readers.**

### What it costs, and the early-out slice 1 paid for

A recompute skips any squad whose reach envelope holds no hostile unit -- exact, because that field is a superset of what the squad's own builder could aim at. **The early-out weakens as ranges grow** (dev's caveat): a long-range unit is legitimately never skipped.

**`is_squad_actable` split for this.** It refuses a squad whose `has_acted` is true, and that flag is cleared only for the *incoming* faction at its own turn start -- so during the player's turn every enemy squad still carries last turn's, and asking it would have returned an EMPTY preview from turn 2 onward. Under the always-attack ruling an empty preview reads as *provably safe*: a confident silent lie, on every turn but the first. `is_squad_previewable` is the same predicate minus that clause, which is correct rather than a loophole -- the flag is about the turn that finished, and the preview is about the turn that is coming.

### Drawing it

**One MARK per intent, and its LETHALITY rides the mark.** `Layer.INTENT_LINES` and `Layer.INTENT_LINES_FATAL` are two LINE layers at their own sorts, because two marks can cross. **That split has now been justified three times by three different arguments, which is worth knowing before anyone tidies it away.** Slice 2 refused it (the damage NUMBER carried the distinction, so a second layer differing only in hue was a duplicate seam). Slice 3 made it (the number moved to the health bar, so the beam had to say it, in a second hue). [#1042](https://github.com/Phaazoid/Godoiosis/issues/1042) kept it and deleted the hue: a flash is a shader TIME TERM, a term is per material, and a material is per layer -- so the layers are what makes a per-mark animation expressible at all.

> **REPEALED by [#1069](https://github.com/Phaazoid/Godoiosis/issues/1069) (2026-09-21), and the FOURTH argument is that the question stopped being asked.** The pair collapsed into one `Layer.REACH_LINES` when the marks stopped answering about intent: a reach line says who could reach a cell, which cannot know lethality without running the ladder, so there is nothing left for a second layer to express. The flash channel went with it -- uniforms, setters, knob rows and the shader branch -- because that layer was its only tenant. Worth keeping the three arguments above anyway: each was right about the *mechanism* at the time, and a future readout that does know lethality inherits #1042's answer (a flash is per material, so it is per layer) rather than having to rediscover it.

### ...and what #1042 re-dressed it as (2026-09-19)

**The dev watched a first-time player read a threat line as a way of aiming a fireball**, and asked for three things: *"They need to pulsate from the enemy to the unit the enemy targets, they need an arrow indicating direction, and they need to be visually different from the targeting lines."*

**The vocabulary was measured rather than argued, against a drawn mockup.** The intent channel collided with the AIM channel at BOTH of its colours, not just the one the report named: the old amber `(1.0, 0.8, 0.2)` against the aim footprint's pure yellow, and the old lethal red `(1.0, 0.2, 0.15)` against `SightTrace2D.BLOCKED_COLOR` `(1.0, 0.25, 0.2)` -- two BEAMS, effectively the same red. **PINK won because it is the only hue nothing on this board owns.** Blue was drawn and discarded: an intent mark in the enemy's own blue spends most of its length inside the enemy's own blue move tone. Violet was drawn and discarded for the same reason one phase over -- the deployment zone is `(0.65, 0.5, 1)` and PRE_MISSION leaves the board unlocked, so T draws intents over it.

**LETHALITY IS NOT A COLOUR (dev ruling):** *"I don't think the color should change for lethal intent - perhaps the whole line can flash?"* Both layers carry one pink; the felling one flashes toward white in colour AND alpha. `ThreatLines2D.INTENT_FELL_COLOR` was DELETED rather than retuned -- the diff removes a value rather than adding one.

**The end form is GEOMETRY, and it is its own stroke.** `BoardOverlays.beam_tangents` averages the two directions at a joint, so any corner drawn inside one polyline twists the ribbon open at exactly the point the form exists for. (#1042 shipped an arrowhead here; [#1059](https://github.com/Phaazoid/Godoiosis/issues/1059) replaced it with a cone -- see below. The stroke-splitting rule is what survived, and the reason is unchanged.)

> **CORRECTED by #1059, and the correction is the reusable part.** This paragraph used to justify the head's 0.4-cell inset as clearance: *"the mark hangs at `Reach.EYE_HEIGHT` (1.0) and the crown and guard ward hang at `billboard_lift` (0.85) just under it."* **Both halves are wrong.** `EYE_HEIGHT` is 1.0 **rule** units = 0.5 world, while `billboard_lift` is 0.85 **world** -- so the crown hangs a third of a cell ABOVE the mark, not under it; and the guard ward is a `Kind.SPRITE` layer, which lies on the ground and was never in that band at all. The mockup that produced the finding drew `EYE_HEIGHT` as a whole cell and the map sprites at half their real size, and both errors ran the same way. **The inset is a taste value with nothing to clear.** *(Since #1070's third play-check `billboard_lift` is the crown's clearance above its unit's head, not a height off the tile; the crown still hangs well above the mark.)* The lesson that travels: a comparison between two authored heights is only a comparison once both are in the same UNIT, and a mockup is a measuring instrument -- check its scale before reading a finding off it.

**The bead measures in WORLD distance and chains across a mark's strokes.** `add_beam_strip` writes `UV2.x` as a running distance beside `UV.x`'s normalized one, and `set_marks` restarts it per mark: normalized, a two-cell mark and a nine-cell one would pulse at wildly different speeds off one number, and unchained, every stroke would run a little pulse of its own. Chained, the bead sweeps the mark and arrives through its end form. `set_lines` is now a thin wrapper over `set_marks` -- one mechanism, not two.

**#217 takes both motions, and the FROZEN state is designed rather than defaulted.** `BoardOverlays.beams_animating()` is the one composed read (`BoardMirror._flame_animating`'s shape); `OverlayMirror` polls it because `PlayerSettings` has no changed signal. With the setting on, **nothing is lost**: direction is carried by the mark's end form, which is geometry, and the flash holds at its ALPHA peak so a felling mark stays the louder of the two. It deliberately does NOT hold the WHITE peak -- a permanently white mark is the sight beam's own colour, on the one channel whose whole ticket is being different from it.

**The two motions are split by SIGNATURE, not by exclusivity (dev, 2026-09-19).** The threat mark gets a single travelling BEAD; the repeating DASH pattern is reserved for player attacks, which is [#674](https://github.com/Phaazoid/Godoiosis/issues/674)'s sight-trace ruling given a second reason to exist.

> **Amended by [#1070](https://github.com/Phaazoid/Godoiosis/issues/1070) (dev, 2026-09-22): the moving dash is SHARED, told apart by colour.** The squad's tethers and cohesion stroke march orange dashes now, and #674's aim line, when it is built, marches its own in the aim palette's colours. The bead stays the threat mark's alone.

### ...and what #1059 fixed about its FORM (2026-09-20)

He played it and reported three things: *"They should be shallow arcs rather than straight lines, and the point of origin needs to come from the actual unit rather than over its head. The arrows also just don't look great in practice. Perhaps a narrow cone at the end instead?"*

**The origin complaint is exact, and the numbers are the whole finding.** In world units above a unit's feet: the median character's head reaches **0.625** (`MapSpriteInk.INK_RECT` is 20 texels at `UnitSprite3D.texels_per_unit` 32), the mark hung at **0.5** (`Reach.EYE_HEIGHT` 1.0 x `BoardSpace.ROW_HEIGHT` 0.5), and the crown hangs at **0.85**. So the mark left at **80% of body height** -- and `Reach.gd`'s own header records the dev's 2026-08-20 ruling that it should be *"the center of the sprite"*, which is 0.3125. It had never been that.

**`Reach.EYE_HEIGHT` CANNOT MOVE FOR A LOOK, so the mark gets its own height -- a DECLARED second answer (Law #4).** That constant defines what a wall is for `Reach.sight_trace` and the vertical aim gate; lowering it would change which shots are legal. The declaration: **a sight trace draws the TRAJECTORY the rule judges and must hang where the rule says; an intent mark is a statement about who attacks whom and may hang where the body is.** `ThreatLines2D.MARK_HEIGHT` is that answer, in rule units, beside the mark's other shape statics.

**...and that decision uncovered a latent bug, which is the half worth remembering.** `segment()` measured from `board.elevation_at`, a cell's **LOW side** -- `BoardHeights` says so, and for a ramp it is the floor the ramp climbs FROM -- while a body on that ramp stands at the slope's **visual midpoint**, half a level higher (`verticality.md`, and the reason `BoardSpace.surface_point` exists). `EYE_HEIGHT`'s 1.0 rule unit happens to EQUAL that half level, so a ramp mark left at the feet **by coincidence**; at the sprite's centre it would have sunk 0.19 world units into the slope on every ramp cell in the game. It reads `Terrain.height_at_uv(corners, 0.5, 0.5)` now -- #427's one surface -- which agrees with `elevation_at` on flat ground, so flat boards are untouched by construction. **A constant that is right for the wrong reason survives every test until something else moves.**

**The bow is authored PER CELL of run, never as an absolute.** "Shallow" is a property of the shape rather than of a distance: a fixed lift is a hump on an adjacent-cell mark and nearly flat on a nine-cell one, so one number could not read as shallow at both. `MARK_BOW_PER_CELL` is measured off the card the dev ruled on.

**The cone rides `UV2.y` as `scale - 1.0`, and that offset encoding is the design.** A ribbon's width is a per-MATERIAL uniform, so a shaft and a cone on one layer cannot differ by one; `UV2.y` was the only free per-vertex channel (`add_beam_strip` wrote `Vector2(travelled, 0.0)`). Carrying `scale - 1.0` rather than `scale` makes **zero mean unchanged**, so the sight bead and `ArcLightning`'s bolts are untouched *by construction* rather than by care -- the same inert-by-default discipline #1042 gave the bead and flash uniforms. A mark is two strokes (the sampled arc, then the cone) and they SHARE the base point, so the bead's chained measure stays continuous with nothing double-counted.

**Declared residual:** a proportional bow means a long mark rises high -- a nine-cell one lifts ~1.1 world units, above the crown band. Left uncapped rather than clamped, because a cap is a second rule to tune; the per-cell knob is the first thing to move if it reads badly across a big board.

### Declared limits

- **Kills are not applied to the BOARD, but a felled attacker's intent is dropped ([#1001](https://github.com/Phaazoid/Godoiosis/issues/1001)'s cheap half, built with #1042).** `AIController._felled_by_viewer` resolves each viewer squad's real queue on the live board and drops any intent whose ATTACKER the plan leaves non-live. It filters the HARVEST rather than the snapshot, so what the AI decided is untouched -- a doomed enemy still influenced its squadmates' plan. The question is `PlanResolver.actor_is_live`, the same predicate execution uses (#1005), and deliberately **not** `plan_fells`, which answers true for a unit entering CRISIS -- a unit in Crisis is emphatically still attacking, and dropping its mark would UNDER-warn.
  > **#1001 CLOSED not-planned (dev ruling, 2026-10-09): threat lines are DUMB REACH LINES.** His words: *"I want those threat lines to show. They should be dumb lines that only indicate what is in reach of what."* An enemy your plan will kill still draws its line. The lines on the board already obey: since #1069 they are reach lines off `ThreatField`, which reads each enemy as it stands and removes nobody for your pending plan's kills (it reads that plan for wetness alone). The filter above lives only on this DORMANT plan preview, so the ruling changes no code today; **if the preview is ever revived to draw lines, the filter goes with it.**
- **A void-removed enemy** publishes no landing and previews from where it stands. Same direction.
- **Only factions the AI drives are previewed** -- an unmanaged faction is nobody's to predict.

## The threat view is a CYCLE, and the damage rides the health bar ([#710](https://github.com/Phaazoid/Godoiosis/issues/710) slice 3, BUILT 2026-09-17)

> **REPEALED by [#1069](https://github.com/Phaazoid/Godoiosis/issues/1069) (2026-09-21).** The whole cycle is gone -- `ThreatView`, the `T` binding, the debounce and the damage span -- because the readout it gated retired. The record below is kept because its *diagnosis* generalizes and outlived its own subject: a gate that owns one channel and is read nowhere by a second is how "it never turns off again" gets shipped, and that shape is worth recognising the next time two channels share a key. What it predicted about the enemy RANGES held: they stayed on V, they are still there, and they were never in this cycle.

**The report (dev, 2026-09-17):** *"when I hit 'T', it cycles on the damage number. That's fine, but it never turns off again."*

**The cause was a missing gate rather than a missing state.** `toggle_threat_view` owned the fills; the intent channel was driven by the debounce from turn start and read the flag **nowhere at all**. So `game.threat_view` is `ThreatView {NONE, INTENTS, EVERYTHING}` and gates the whole channel. **At NONE no preview runs** -- the point is the work, not the picture, since a recompute is a real AI turn per engaged squad; `AIController.previewed_squad_count` is what a test reads to prove it.

**STICKY across turns, booting at INTENTS** (both dev calls). Turning it off should buy more than one turn of quiet; and a stranger who never finds the key should still see the feature, which is what the demo bar is for. **The enemy RANGES are deliberately NOT in this cycle** -- they are V's, and they answer what an enemy COULD do rather than what it WILL.

**EVERYTHING adds the damage, drawn as the predicted span on the victim's own health bar** (dev: *"instead of showing a giant number, I'd like to show it how we already do"*). That makes `UnitMirror`'s prediction channel the first with TWO writers, and they **compose rather than one winning**, because that is the real timeline: your plan resolves, then they act.

**The arithmetic needs no rules call.** `ThreatIntent.damage` is already `hp_before` minus the DISPLAYED hp after, and `LethalityRules.displayed_hp` answers 1 for a down and 0 for a kill -- so subtracting it from a unit your plan does not touch lands exactly on the rung. Summed **per victim** rather than kept per attacker, since a bar draws one span; which attacker owns which part of the bite is [#1012](https://github.com/Phaazoid/Godoiosis/issues/1012).

**Two limits, both over-warning:** an intent was measured against the board BEFORE your plan, so a heal plus a lethal blow shows the alarm over a bar that is not empty; and two non-lethal bites summing past a unit's HP clamp at zero and alarm, because this readout cannot tell a down from a kill without running the ladder.

**The gate belongs to `game`, never to `OverlayManager`.** The harvest is kept at INTENTS because the LINES draw from it; only the BARS are gated. Wiring `battle3d` to the store directly instead of through `game.threat_forecast()` reintroduced the reported bug one layer down, and a case caught it.


## ...and what #1069 re-cut about the GRAMMAR ([#1069](https://github.com/Phaazoid/Godoiosis/issues/1069), BUILT 2026-09-21)

**#1066 gave the three range layers Fire Emblem's COLOURS. This gave them its GRAMMAR** -- when each piece appears, what shape it is, and what it is about. The dev played #1066, tuned the alphas, said the tiles were "in a good place", and came back with six items after looking at 3D FE again. Five of them repeal something, and four of the five repeal one of his own rulings from ten days earlier, which is worth stating plainly: this arc is being steered by playing it.

### The movement range draws as GRIDLINES

> the player movement tiles don't actually flood fill, only the gridlines of the tiles get the color highlights. So what we have now, but with the centers removed.

**`Kind.FILL`'s entire flood-fill look was one shared texture**, so this is a per-layer `"texture"` key on `LAYERS` and NOT a new render kind. `MOVE` is still a FILL, which is what keeps the sort, the lift, the ramp tilt, the corner-cell fold, `set_layer_modulate` and the mirror's per-frame tint copy applying to it untouched. The key is declared LAST on its line, because `KnobSource.LAYER_COLOR_LINE` is a regex requiring `"color"` to be an entry's FIRST key -- a key ahead of it makes every colour save in the dev panel fail silently.

**Only YOUR movement range**, on his ruling. The reach under it and the enemy's field under that stay washes, so the readout is line art over two tints rather than three grids.

**Two traps, both paid.** `reach_overlay` and `threat_overlay` are `move_overlay.duplicate()` -- for the tree position and the cell metric -- so they inherit its tileset and had to be handed a fill one back explicitly; a silent inheritance would have drawn the enemy's whole field as an empty grid. And the 3D outline const has to be declared ABOVE `LAYERS`, since a const table may only read a const already declared.

**The two textures are authored in two places and that is each folder's own convention, not a fork.** The 3D one is generated beside `cell_fill.png` in `tools/lookdev/gen_lookdev_assets.gd`, which authored its sibling and is the only place the two can be kept in step (the run is byte-stable over the existing textures -- verified, nothing else moved). The 2D one is a hand-authored PNG in `Art/Board/` like every other tile there, minted by a throwaway script on the `LookPresets` precedent: the artifact is the committed thing, not the generator.

> **Re-cut by [#1074](https://github.com/Phaazoid/Godoiosis/issues/1074) (2026-09-22).** Both PNGs and the `"texture"` key are gone. The art is GENERATED at runtime by `MoveGrid` from four Game-tab knobs, in both views, and `Layer.MOVE` says `"grid": true`. The softened outer ring described above is what the dev read as the tiles being disconnected -- see *what #1074 tightened* at the end of this file.

### The reach grows from ONE cell, and appears once you have named one

> it doesn't show the attack range as the total possible attack range. Hovering a unit doesn't show the attack range at all, actually. Selecting a unit, though (for us, bringing up the radial menu, and also choosing a move, etc), brings up the unit's attack radius from the unit's tile.

**That repeals #1066's own rule** -- *"the red grows from exactly the cells drawn BLUE plus the one the body is standing on"* -- and his ruling that the red belongs on hover. Both for one reason, which is worth having written down because the union looked like the more informative answer and is not: **a union answers "could this unit ever hit that square", which is true of most of the board and tells you nothing, while one origin answers "what do I threaten if I stand HERE"**. Hover is before you have said which cell. The ring and the move gesture are after it.

| moment | blue | red |
|---|---|---|
| hover a friendly | gridlines | **none** |
| ring opens (battle or pre-mission) | as hover left it | from the unit's **projected** cell |
| enter move / group move | gridlines over standable | from the body's own cell |
| hover a destination | unchanged | **from that cell** |

**The ring's origin is the PROJECTED cell, not the body's**, because `enter_attack_mode` already reads `get_projected_destination()` as its reach origin: a unit with a queued move attacks from where it will stand, and the ring's red and the aim's red have to be one answer about one unit.

**Painted at the CLICK rather than by the ring**, because opening the ring draws no overlays of its own -- `TILE_SELECTED`'s hover branch clears nothing and draws nothing, so what is on screen while it is up is whatever the last hover left. Taking it down needed no new door: every close, pick or back-out, already runs `clear_selection_overlays`.

### A stand-in on the cell you are hovering

> we currently don't show the unit's plan ghost until a new tile is selected, but I think we should show it on move hover, along with the attack radius from each tile.

Measured before building: **there was no code path at all.** `show_hover_move_path` draws ARROWS, and `redraw_projected_units` rebuilds exclusively from `planned_move_by_unit`, whose sole writer runs *after* `queue_action` has accepted the move.

A **declared second store** on `knockback_ghost_by_unit`'s precedent, because `projected_unit_sprites` means *a move is QUEUED* to `has_projected_unit` and to the queue-row hover -- and this is a move nobody has made. **It does NOT hide the real sprite**, which every other ghost here does: both of those pair "hide the real one" with "draw a stand-in" because `unit_at_pointer` leans on that identity, and a preview of a move you have not made must not take the cell the unit is on. The formation branch stands one per MEMBER, since what is being chosen there is where the whole squad lands.

**It had to be taught to the mirror.** `OverlayMirror._ghost_sync` walks the queued store alone, so a ghost in its own store is 2D-only -- the dev-only flat view -- and **nothing in 2D can see that omission**, which is what its own mirror case exists for.

### The lines answer who can REACH you, and only while you choose a move

> the threat lines are handled a bit differently than I'd thought. They aren't conveying enemy intent at all, just who can reach who. And they don't show all the time, just during move hover mode, to let the player know, if they drop in that spot, they're in range of this set of enemies.

**This is slice 1's channel coming back, and the reason slice 3 deleted it is the reason the new trigger works.** "A bit too much" was about a board-wide beam channel standing up AT REST beside the range fill, not about the channel itself. Bound to move hover the lines answer something the fill cannot: not *who can reach here* for the whole board, but **who reaches ME if I stop on this tile**, which is the question a player is actually asking with the cursor on a destination.

**Slice 2's intent READOUT retires with it** -- `ThreatView` and the `T` binding, the debounce and `Pacing.THREAT_PLAN_DELAY`, `OverlayManager.threat_forecast`, and `UnitMirror`'s second predicted span, which was that channel's first and only case of two writers. **The prediction does NOT** (dev: *"don't get rid of the intent logic, we might end up using it somewhere else"*): `ThreatIntent`, `AIController.preview_turn`/`preview_faction_turn` and `_merged` stay live, keep their own cases, and are stated in their headers as having no production caller -- because a seam nobody draws is the kind that rots quietly.

**Cost:** one `attackers_of` dictionary lookup per hovered cell against the already-cached `ThreatField`, so the 77 ms per engaged squad `performance.md` prices for a recompute is not paid at any cadence.

**No FATAL variant.** Reachability cannot know lethality without running the ladder, and slice 1's lines had none either. Declared rather than forgotten.

### The cone becomes a SOLID

The [#1061](https://github.com/Phaazoid/Godoiosis/issues/1061) residual, folded in on his ruling: *"I don't want the cone to be its own PR because lots of separate small PRs cost me more than jumbo ones, between the increased shard testing time and other factors."*

**Why no knob could have fixed it.** `sight_beam.gdshader`'s whole look is `falloff = pow(1.0 - edge, beam_softness)` -- a bright core reaching **zero alpha at both rims by construction**, so every ribbon is translucent and edgeless and no width or intensity can make one read as a volume. That is exactly right for a beam and exactly what the dev reported as "a see through triangle". Forcing the falloff to 1.0 would make it an opaque TRIANGLE: still flat, still camera-facing.

**So the cone is real geometry on its own shader**, and the second file is forced rather than stylistic: the beam's `render_mode` carries `depth_draw_never` -- load-bearing for a translucent ribbon that overlaps itself -- so an opaque surface drawn through it resolves its own back faces by EMISSION ORDER and flickers as the rig orbits, and `render_mode` is per shader FILE. `reach_cone.gdshader` writes **no `ALPHA` at all**, which is what makes it opaque: it lands in the opaque pass, writes depth and depth-tests like any object, which is also why `cull_disabled` is safe there where it would be fatal with blending. A closed convex solid resolves front-over-back by DEPTH, so the cone cannot be turned inside out by a mis-wound triangle and needs no `render_priority`.

**Still no new `Kind`, no new layer, no new sort, no 2D fork.** The facet shade is baked into the vertex colour -- the only channel that can vary inside one unshaded draw, `UnitHealthBar._build_cube_mesh`'s trick one surface along, and the reason this is not a lit `StandardMaterial3D` (which `test_board_overlays` refuses outright). `UV2.x` carries the same world measure, so the bead runs off the shaft and through the cone as one sweep. The flat twin already drew a filled polygon and is unchanged.

**The bake is against a fixed WORLD direction, not the camera, and that is the design**: vertex colour is baked when a mark is rebuilt, on a hover change, so a camera-relative bake is stale the moment the rig orbits. A world-fixed one holds still, which is what lets the shape read as a volume while you turn.

**Knobs: everything he had set is kept, and exactly one number is not carried over.** Length, base width, colour, bow, inset and the bead are existing rows at their existing values, relabelled *Reach*. Three are new, because a solid has a property a ribbon does not -- which way its faces point: *Reach cone glow*, *Reach cone shading* (the floor of the baked facet shade; 1.0 is a flat silhouette), *Reach cone facets*. **The glow starts at 1.0 rather than inheriting the shaft's 2.4**: a ribbon at 2.4 is far dimmer than 2.4 over most of its area because its rim fades out, while a solid is 2.4 everywhere -- past the diorama's `glow_hdr_threshold` of 1.2 across the whole face, which blooms the head into a white blob and erases the shading. The two that bake into the MESH rebuild it; the one that is a material uniform is re-pushed. Both shapes exist on that node and only one is obvious.

### A leader may not strand a squadmate

> we need to block the user from even being able to make moves with a squad leader that leaves a member of their squad without any legal moves.

**It could, and the hole was structural at three layers at once.** `RulesService.compute_move_range` builds a cohesion field only `if not unit.is_leader()`, so a leader's `squad_unreachable` is empty BY CONSTRUCTION; `enter_move_mode` painted `INVALID_MOVE` only for non-leaders; and `SquadPlanValidator._check_leader_range` iterates the plan's **move actions** and skips the leader by name, so a member who queues nothing is invisible to it. The leader walked to the edge of its MOV, every member stayed, the plan validated clean, Execute ran, and `enforce_contact` ejected them afterwards. **`SquadManager`'s own header claimed movement could no longer author a split "because the validator refuses it", and that sentence was false for this path for as long as it was written** -- it now says so.

`GroupMoveSolver.followable_destinations` already answered exactly this, including *"stay put counts as a placement"*, and group move already ran that sweep at its own mode entry. So it is the same sweep at the same moment on the same cache -- renamed `group_move_followable` to `leader_followable`, because a store named for group move that the individual move reads is the kind of name that misleads the next reader. The hover refuses it too, off the same cache and in the same order `_hover_choosing_group_move` uses; the reach and the reach lines still move onto a refused cell, since what a tile would cost you is worth knowing about one you are being stopped from taking. **Repealed at #1070's second play-check (2026-09-22):** a refused tile now draws only the ghost and the red tether, because a tile wearing its reach reads as one you may take. See *A grey tile says only why it is grey* below.

**`MainActionMenu._can_move` is deliberately untouched** -- its own header says Move must stay a per-unit question and never read squadmates. This is scope at the DESTINATION, which is [#461](https://github.com/Phaazoid/Godoiosis/issues/461)'s ruling from the other side.

**Declared limit:** the AI and the Play API reach `queue_action` directly and keep `enforce_contact` as their backstop. The clause belongs in a fixed-point loop `HoverPresenter` runs *per hovered cell*, and a per-member solver sweep at that cadence is a real cost for a path a human can no longer take.

### The pin flash goes white and lingers

> the flashes are very hard to see. Instead of going dark, the flashes should be going white, and linger on the white part of the flash a bit longer, to draw attention.

**The cause was the SHAPE, not the value.** `Pulse.start` is a symmetric base-to-peak-to-base ramp: it touches its peak for one frame and spends half the cycle returning to normal, so the eye adapts to the bright state and reads the DIPS as the event -- which is literally *going dark*. It gains an optional `hold` that parks the tween at the peak, defaulting to zero so all eight existing callers are bit-identical.

**That repeals #1066's "deliberately shallower than the aim's".** The two cues stop differing by DEPTH and differ by **CADENCE** -- the aim breathes continuously, the pin snaps to white and sits -- which is principle 2's actual rule about not letting two motifs collide, and it leaves the pin free to be the brighter of the two. The precedence is untouched: an aim pulse still outranks it and the pin still comes back.

Both values get their first knob rows anywhere (`PIN_PULSE_MODULATE` had been a `static var` nothing could reach since the day it was written), and both **REBUILD** rather than re-push: a running `Tween` holds the endpoints it was STARTED with, which is [#591](https://github.com/Phaazoid/Godoiosis/issues/591)'s lesson from the aim pulse breathing back to its old colour twice a second after a knob moved. `_sync_pin_flashes` cannot do that job -- it is idempotent by design -- so `restyle_pin_flashes` is its own door.

### Declared residuals at close

- **The orange cohesion bubble and the mauve `INVALID_MOVE`** are still deferred, now FILED as [#1070](https://github.com/Phaazoid/Godoiosis/issues/1070) rather than parked on a merged PR for a third round. *(Built: see* The squad's LINES *below.)* They matter more after this slice, not less: the squad markup is the only flood fill of the player's OWN that survives the gridline change.
- **What the suite cannot see, and is the dev's:** whether gridlines read at speed on a busy board, whether reach-from-one-tile is informative enough after losing the union, whether the solid cone reads as a volume at the diorama's pixel scale, and whether the white pin flash is now too loud.

## ...and what #1074 tightened ([#1074](https://github.com/Phaazoid/Godoiosis/issues/1074), BUILT 2026-09-22)

The dev's second look at the #1069 board. There were three asks, and all three shipped in one PR on his standing ruling.

### The grid runs to the tile's edge, with a faint square inside

> having just the interior of each square outlined, and not to the edge, makes the lattice look really odd. that space between tiles should be highlighted too, so the range doesn't look as disconnected.

**The cause was the art's softened outer ring.** #1069's outline PNG graded its rings 0.7 / 1.0 / 1.0 / 0.45, with the outermost texel dimmed to fight aliasing. Two neighbouring tiles therefore put two dim rings side by side between two bright bands, and a dim seam reads as a gap. The fix removes the softening rather than retuning it: at an inset of 0, a tile's line runs to its last texel at full strength and meets the neighbour's.

**He also asked for a second, much fainter wash of the same blue over each tile's centre** (*"same shade, much fainter alpha"*). It is the same texture carrying an inner square at a fraction of the line's alpha, tinted by the one `Move fill` colour. That makes it the same blue by construction, with no second colour authored anywhere.

**Both are GENERATED, from four knobs** -- `MoveGrid` (`Classes/board/`), `ThreatLines2D`'s shape: a `board/` class whose statics both views read and `CLASS_KNOBS` tunes. The four knobs are line inset, line width, inner gap and inner fill. The first three are in pixels of the diorama's 32-texel tile. The dev picked the defaults off a slider mockup before anything was built: inset 0, width 1, gap 0, fill 0.25. *(Tuned in play since to width 2 and fill 0.57; inset and gap are still 0.)* `MoveGrid.image(size)` is the one rule, and each view rasterizes it at its own size -- the diorama at 32, the flat view at 16, asked of its own tileset. `Layer.MOVE` says `"grid": true`, and #1069's `"texture"` key went with its only user.

**A texel is judged by the span it covers, not by its centre**, and the dev's width is why. A one-pixel line sampled at texel centres lands outside every texel of the flat view's 16-texel tile and vanishes. Judging the span `[ring, ring+1)` is exactly centre sampling at 32 texels for whole-pixel knobs, and it keeps the line at 16.

**Declared consequence of edge-to-edge lines:** a line BETWEEN two tiles is two tiles' lines side by side, so it draws twice as thick as the rim of the range. Matching them needs each tile's art to know which neighbours are in range, a per-cell mask. That is a known follow-up, left unbuilt until the dev says the doubling reads wrong.

**Two things a future edit must not undo:**

- **A restyle builds a NEW texture and hands it to every grid marker.** `ImageTexture.update()` on the shared object would have spared the pool walk, but the suite runs on the dummy renderer, where `update()` never reaches the pixels a read sees. Measured: both cases pinning the restyle went red against a correct `update()` and green against the rebuild.
- **`Game.tscn` keeps a plain fill sheet on the move tileset as a PLACEHOLDER.** An atlas source needs a texture to hold its tile at all. `OverlayManager._install_move_grid` replaces it before anything is painted, and a case asserts the tileset holds the generated texture, so the placeholder can never be the thing that draws.

### The Game tab is cut by subject

> the dev tools need more headers in the Game area. Those sets of controls are a bit dense right now.

**The panel builds GROUP-major now.** `GameTool` walks `GameKnobs.GROUP_TABS` in declaration order and draws one heading per section: that section's node-property rows, then its class-value rows. So `GROUP_TABS` order is the order inside a tab. *(It was the tab order too until 2026-12-22, when the dev asked for the tabs alphabetically: `DevWidgets.sort_tabs`.)* The table-major builder it replaced could not put rows from the two tables under one heading, which is why the Markup and Colours tabs were split by how a value is STORED. The reach mark's controls lived on both tabs at once. That builder also drew "The tear-out" heading twice, because its rows were not contiguous.

Asked and answered: **regroup by subject**. Markup is now the readout, in this order: range readout, movement grid, enemy focus, reach lines (arc, cone), aiming, sight beam, watch. *(Queued attacks and Unit highlights joined it after the cone, from [#1247](https://github.com/Phaazoid/Godoiosis/issues/1247) and [#1251](https://github.com/Phaazoid/Godoiosis/issues/1251).)* Markers (was Colours) is everything else laid on the board. The dense groups on other tabs got sub-sections too: Unit HUD, Action ring, Fire and Camera flourish. No row moved in either table and no value changed; only group names and `GROUP_TABS` did. `MARKUP_COLOUR_GROUP` became `AIM_GROUP`, so the palette notice sits over the three rows it talks about.

### Every pinned enemy flashes on one timer

> the flashing enemies should all flash on the same timer, rather than per enemy clicked. It looks odd having them flash out of synch.

**A flash that starts JOINS one already running**: `Pulse.start`'s optional `in_step_with` steps the new tween to `fposmod(anchor elapsed, cycle)`. That covers both a fresh pin and one coming back after an aim pulse lets go of it; the second is the path a plain precedence restarts from scratch. `UnitVisuals.PIN_FLASH_GROUP` is the set a starting flash looks in, and `drop_pin_flash` is the one door a pin tween closes through.

**Anchored to a live tween, never a clock.** Every pin tween pauses with the Game node (ModalLock, a hitstop's `time_scale`). A wall-clock phase drifts from the standing flashes the first time the pause menu opens, while tweens that paused together stay in step.

**The plan called for a two-pass restyle** (drop every flash, then restart). It was built, then taken out as UNOBSERVABLE. The pins are always in step before a restyle, so a rebuilt flash lands on one phase whichever flash it joins, old or already rebuilt. A choice no case could tell apart from its absence is the trap `CLAUDE.md` names, so the single pass stayed.

## The squad's LINES, and one answer for "walkable, not now" ([#1070](https://github.com/Phaazoid/Godoiosis/issues/1070), BUILT 2026-09-22)

This is the orange cohesion bubble and the mauve `INVALID_MOVE`, deferred through #1066 and #1069 until the dev had played the new board. He had, and brought four asks and a fifth from a friend's playtest. There were four rulings from the questions (below), and one follow-up went to [#423](https://github.com/Phaazoid/Godoiosis/issues/423).

**Every squad line wears a dark CASING since [#1109](https://github.com/Phaazoid/Godoiosis/issues/1109) round 2**, both sides': see *An enemy squad's LINES* → *Round 2: the casing*.

### Hover and Move now answer the same question about a leader

> a squad leader, when hovered, shows his full move range. When move is selected, that move range is cut if squad mates can't follow. These two floodfills disagreeing is problematic.

**Measured, and it was one missing call.** The grey he asked for already existed as the Invalid-move fill. Members wore it on hover and in Move. A leader wore it only in Move, because the stranding sweep (#1069) ran only at `enter_move_mode`. Hovering painted his whole range blue, and the ring, which shows whatever hover last drew, sided with the hover.

`game.leader_range_split` is now the one split. Both move modes and the idle hover call it: about 7 ms, once, when the pointer lands on a leader.

**The split names WHO.** `GroupMoveSolver.stranding` records which member's `satisfied` set lacked each destination. `followable_destinations` is now a projection of it (the destinations with nobody stranded), so the two cannot disagree. The corridor count is squad-wide, so it strands every follower unless somebody was already named.

**The colour is a GREY GRID** (ruled against hatched blue, amber and keeping the mauve). It is `MoveGrid`'s own lattice switched off, which is what "walkable, not now" means. The mauve was in the enemy purple's own family, which is the point #1070 was filed about.

- In 2D the invalid-move layer shares MOVE's tileset outright.
- **Trap:** the reach and threat washes had borrowed THAT tileset as their plain fill. They now take the attack sheet's (0,0) tile. Borrow a tileset only from a layer whose art is a wash by definition.

### The cohesion range was not hidden, it was DELETED

`OverlayManager.show_overlay` erased the squad-range cells wherever the move layer drew. That rule was left over from the yellow wash, to stop orange and yellow muddying. So the range only ever showed where you could NOT walk.

He asked for "a different solution than another tile color fill". From four candidates (outline, dashed outline, dim outside, tethers) he took two:

- **The range is a DASHED STROKE** round its edge, lying on the ground like the enemy focus edge.
- **Membership is a TETHER** from each member to its leader, hung at the middle of the bodies (dev: *"connect the middle of the sprites, rather than being on the ground"*).

Both are orange, dashed, with the dashes slowly moving, so they read as one system. `Layer.SQUAD` and `SQUAD_RANGE`, their 2D TileMapLayers and the erase rule are deleted. `COHESION_EDGE`, `TETHERS`, `TETHER_GHOST` and `TETHER_STRAIN` replace them.

**Every tether points AT THE LEADER** (dev: *"for all these tethers"*), ending in the reach mark's own cone SHAPE (*"the same cones we used before"*). `SquadLines2D.tether` builds a mark in `ThreatLines2D.mark`'s shape, so `cone_of` and `mark_widths` read both arrows alike.

**The shape is shared; the knobs and the opacity are not** (dev's first play-check, same day):

- **Size.** The arrow had read the reach mark's `CONE_LENGTH` and `CONE_WIDTH_SCALE`, so tuning one arrow moved the other. It now has its own pair, `SquadLines2D.ARROW_LENGTH` and `ARROW_WIDTH_SCALE` (*Tether arrow length/width* under Squad lines). `cone_of` and `mark_widths` take the width scale as a PARAMETER, so each caller names whose arrow it is drawing.
- **Opacity.** He lowered the ghost tether's alpha and the shaft faded while the arrow did not, which is the residual this section had declared. The three tether layers now carry `"cone_alpha"`, which puts their arrowhead on `reach_cone_alpha.gdshader`: the same facet shading, with the colour's ALPHA, `cull_back` and the layer's sort. The reach mark's cone stays solid, #1069's ruling for an intent.
- **Winding.** `cull_back` is what keeps one layer of blend per pixel. It exposed that `add_beam_cone` had been wound inside out: its facets ran outward by `(b-a)x(c-a)`, and Godot's front face is `(v0-v2)x(v0-v1)` (#876). A windowed render probe read the outside as a back face before the swap and a front face after. The opaque cone culls nothing, so it never showed.

**Three states, one layer each**, because a layer is one material and the pluck is a uniform:

- SOLID for a member.
- GHOST for a unit that could join. Squad Up draws one from every candidate; Join Squad draws one from the joiner to every leader it could join.
- STRAIN, red, for the tether a hovered move would break: a member past its leader's range, or each member a leader's destination would strand. *(Since [#1430](https://github.com/Phaazoid/Godoiosis/issues/1430), 2026-10-23, also a member the round's smoke will split off at the next turn start, on either side's lines, in the same red by the dev's call: `SplitForecast.round_leavers`, on the board Alt's outline rules on.)*

**Tethers connect what the board is DRAWING.** Each end is the unit's projected cell, or its hover or formation ghost while a move is previewed, which is the anchor `OverlayIcon`'s ring rides. The range centres on the leader's drawn cell, so it follows the hovered destination in both move modes. Group Move's range now follows too; before this it stayed at the leader's own cell.

`UnitSprite3D.body_middle()` is the hang height. It is derived from the ink rect, not tuned. `ThreatLines2D.MARK_HEIGHT` was measured to the same number and stays its own knob: a reach mark may hang elsewhere for a look, and a line joining two bodies may not.

**The dashes, in both views, off one set of statics** (`SquadLines2D`):

- **3D:** `sight_beam.gdshader` gained a dash window on `UV2.x` that moves on `TIME`, like the bead.
- **2D:** the flat view cuts the same spans on the CPU in `dash_spans`, and is the first flat markup that moves.

The period is set as DASHES PER TILE rather than as a length. That is what lets the range's stroke stay one pattern while it is drawn as one segment per outward edge, never chained into loops.

The stroke is also WOUND now. `OverlayManager.EDGE_CORNERS` runs every edge with its region on the right, so the dashes march clockwise. LEFT and DOWN had run backwards, which a solid stroke could not show. `outline_segments` is the one builder, shared with the focus edge.

On a ramp an edge is longer than a tile, so the phase slips slightly at that corner. This is declared, not solved.

**The cone carries no bead.** `_style_cone` pushed the reach mark's pulse to EVERY cone it built. A tether's arrowhead would have pulsed while its shaft stayed dark, so the bead now follows the layer's own `"beam"`.

### The refused click answers back

The dev's addition:

> when a unit tries to queue a move into an area they can normally move but is out of squad range, the tether should turn red, and if they try clicking, the tether gives a shake

A click on a grey tile calls `OverlayManager.shake_tethers()` and **stays in the mode** (ruled over shake-then-leave). A click outside the whole range still leaves, as before.

**It is the board's one refusal that answers back.** Every other refusal stays silent. Nothing here makes that a general rule; it is scoped to the case where the reason is on screen as a red line. (A refused EXECUTE answers back too since #1121, on the same scope: its reasons are red rows already on screen. See *A refused Execute says why* below.)

The pluck is a string plucked in the middle: a perpendicular offset weighted by `sin(pi * along)`, so both ends stay pinned, with a decaying swing. One envelope drives both views:

- **3D:** a `shake` uniform on `TETHER_STRAIN` alone, pushed per frame while it rings.
- **2D:** the same envelope on the CPU.

The shaft is sampled densely, because a two-point ribbon has nothing between its pinned ends to bend.

**Photosensitivity (#217)** stills the dashes and the pluck. `BoardOverlays.beams_animating` became static so the flat view reads the same composed answer. The RED stays, so the message survives.

### Squad Up from the leader ([#1043](https://github.com/Phaazoid/Godoiosis/issues/1043))

A friend of the dev's formed a squad and then tried to grow it from the leader; a first-time player on stream had done the same. `can_create_any_squad` refused anyone with squadmates. It now refuses only a unit in somebody else's squad. `can_squad_up` never asked whether the squad being joined was solo.

**The pick STAYS OPEN** while anyone could still join (ruled over one pick at a time), so a squad is built in one gesture:

- `create_squad` re-enters itself from inside the pick's callback, which bumps `_pick_generation`, which is what #116 built so a pick can chain.
- It re-asks the candidates after each join, since a join spends capacity.

### Rulings (2026-09-22)

| Question | Ruling |
|---|---|
| The moving dash, which #1042 had reserved for the aim's sight line | SHARED, told apart by colour (see the repeal note above) |
| The out-of-range tiles | A grey grid |
| Squad Up's pick | Stays open |
| A refused click | Stays in Move and shakes |

### The second play-check: a grey tile says only why it is grey (2026-09-22)

> hovering a normally valid but currently invalid move tile because of squad zone... we should not get most readouts. The enemy threat lines and the unit's attack range should not appear while hovering those tiles. Having those appear sort of read the movement as valid, while it isn't.

This repeals #1069's "the reach still moves onto a refused cell", above.

- **A grey tile** draws the unit's ghost and the red tether, and nothing else. That covers a member past its leader's range, a leader's stranding tile, and Group Move's stranding tile. The red reach, the reach lines, the path arrow and the plan re-validation are withheld. The red the last legal tile drew is cleared, not left standing.
- **Outside the whole range**, the red goes back to the unit's own tile, which is what Move paints when it opens. Before this it stood wherever the last legal tile had left it.
- **The Squad Up marker has a black border.** It is the white corner-bracket tile (`OverlayManager.TARGET_ATLAS_COORDS`), which vanished on white stone. The border is a 1px ring baked into the art, so every unit pick carries it: Rescue, Guard, Join Squad and Squad Up. Both views read the one tile.
- **The range's outline has its own width** (`BoardOverlays.cohesion_line_width`, *Range outline width (3D)*), starting at double the tethers'. It is its own beam set, `"cohesion"`, and `DASHED_BEAMS` keeps it on the tethers' one dash pattern. The flat view keeps its single stroke width.
- **The grid's colour is the dev's.** He tuned the out-of-range grid to navy. "Grey" in this section names the role (MoveGrid's lattice switched off), not a hue.

### The third play-check: a count beside the crown, and a crown that stands on the head (2026-09-23)

> when we're picking squad members from the squad up button, as we start picking, there's no real way to know how many we can pick.

- **Squad Up wears a count beside the leader's crown**: the squad's size over its capacity, LEADER INCLUDED, so a solo leader opens at "1/3" and a full squad reads "3/3". It first counted recruits only ("0/2"); the dev corrected it on play: *"how many people can be in the squad, total. So we'd always start with a 1/X, because of the leader."*
  - It sits at the crown's point even before the first join, when there is no crown yet, so the number never jumps as the crown arrives.
  - `OverlayManager` is the one store and its three verbs are the lifecycle. `create_squad` SHOWS the count on every entry. The join that closes the pick SETTLES it: a brief last number, then a fade (`SQUAD_COUNT_HOLD` / `SQUAD_COUNT_FADE`). Leaving the pick any other way CLEARS it at once, since a cancel changed nothing.
  - A pick that ends early with room left settles the same way (dev: *"we don't need to fill up the squad every time"*).
  - The text is never stored. `squad_count_text` asks the squad.
  - The number takes the HP digits' own size, outline and colour, which is #322's rule that no number on the board is smaller than those. It adds no style knob; only the gap to the crown is new.
  - It is moved sideways in WORLD space along the view, never through `Label3D.offset`, which moves a label's glyphs and outline by different amounts (`UnitHealthBar.make_label`'s note).
- **The crown stands on the head, not the tile.** It hung a fixed `billboard_lift` (0.85) off the CELL, while the health readout hangs off the art's top and grows upward: a row per 10 max HP, then a status row. A default 20-HP unit's readout already sat in the crown's band.
  - `UnitMirror.head_height` is now the one answer: the art's top, or the readout's top while one is up (`UnitHealthBar.top_extent`, read off what is drawn).
  - `billboard_lift` is now the crown's CLEARANCE above that. At 0.225, a crown over the standard sprite with no readout up sits where the old 0.85 put it.
  - **The ruling:** the crown sits just over the head and LIFTS while a readout shows. It is not parked above the tallest readout the unit could wear.
  - It lifts for any of the readout's four reasons, not only hover.
  - Its ground and XZ are unchanged, so it still does not follow a walk.
- **What only the dev can judge:** the crown's lift on hover, the hold and fade lengths, the gap, and whether the count reads beside the crown.

### Declared residuals

- ~~**A ghost cone is darker, not see-through.**~~ **Built the same day**, on the dev's first look: see *The shape is shared* above. It took the second shader file this line predicted.
- **The tether BREAKING** when a shove or melting ice ejects a member went to #423, with the correction comment's warning attached. Tethers are interaction-scoped, so at a settle point there is usually none on screen to snap, and the break has to be its own short-lived effect. **#423 folded into [#367](https://github.com/Phaazoid/Godoiosis/issues/367) on 2026-09-23 — see *Membership MOMENTS* below.**
- **What only the dev can judge:**
  - dash size and speed;
  - whether the range and the tethers read as one system;
  - whether ghosts read as "maybe";
  - the pluck's feel;
  - whether grey reads as "walkable, not now";
  - all of it in the flat view.

## An enemy squad's LINES, on enemy hover and while aiming at it ([#1109](https://github.com/Phaazoid/Godoiosis/issues/1109), BUILT 2026-09-27; aiming and lime [#1256](https://github.com/Phaazoid/Godoiosis/issues/1256), 2026-10-07)

The dev, after playing #367 part 1: *"there's no good way to see the enemy's COH range at all."* Hovering an enemy now draws its squad's cohesion range and tethers, exactly as your own squad's are drawn, in the enemy's colour.

**It reopens one line of #1066.** That ruling (*an enemy is read in the enemy's own vocabulary*) took the orange cohesion bubble off enemy hover before tethers existed. What came back is a readout of who is in the squad and how far its leash reaches, not a third picture of where it will move: `ThreatField` still ignores cohesion.

### Rulings (grill, 2026-09-27, off an inline mockup on the real sprites)

| Fork | Ruling |
|---|---|
| Colour | *(Superseded by Round 3: lime.)* The threat field's purple, **lightened** (`SquadLines2D.ENEMY_TETHER_COLOR`) so it reads over that field and over bare ground alike. One colour for every enemy squad. Not taken: the exact threat purple (its dashes vanished over its own field), the squad's ring hue (dealt per squad, and the enemy orange nearly matches your tethers), bone white (reads as the white focus outline). |
| What shows | **Both** the range stroke and the tethers. |
| An enemy's break and draw-in | **The enemy colour too**, so an enemy tether looks the same standing or breaking. A break still strains to the one strain red, which means "breaking" for either side. |
| While your squad is mid-plan | **Shown anyway**: that is when a shove to split them gets planned. The enemy's rings keep their gate. |

### How it is built

- **Whose side** is `SquadLines2D.is_hostile(faction)`, which is `Team.is_enemy(PLAYER, faction)`. It asks WHOSE SIDE, never who is in control (`MusicDirector`'s ruling), so a hotseat enemy squad wears the enemy colour while you command it, Join Squad included.
- **The draw's side, and each squad's own.** `OverlayManager.show_squad_lines(..., hostile, sides)` stores `squad_lines_hostile`, the draw's side, which both views read. `game.draw_squad_cohesion` reads the side off the squad's leader, so all its callers are right with no edit. A draw of several sides' squads ([#1710](https://github.com/Phaazoid/Godoiosis/issues/1710)) also passes `sides`, one per bubble, and a `hostile` on each link, which outrank the draw's side (`squad_outline_hostile`, a tether's `hostile`). The 3D view draws every squad line on a WHITE material with the colour in each mark's vertex tint, linearized, as the moments already did.
- **Moments carry their own side.** `SquadTetherPresenter._link` stamps `hostile` and `moment_drawing` reads it. Moments of both sides already share `TETHER_MOMENT`, since each rides its own vertex tint.
- **A pass takes the hover's lines down when it starts** (`OrderExecutor.execute_orders`). The 3D picker stops polling while the board is locked, so a hovered tether would otherwise stand intact, at its old cells, beside its own break at the blow. This covers your own squad's lines too, which had the same gap.
- **Knob:** Game tab → Squad lines → *Enemy tether and range (2D+3D)*.

**Test-craft worth carrying.** A case about hover markup during a pass has to hold the pointer the way the 3D picker does (`HoverPresenter.pointer_source`). In the flat scene the hover reads the live mouse, the pass pans the camera, and the hover's own repaint clears the lines by accident. The mutant without the pass-start clear passed that way until the case held its pointer.

### Declared residuals

- **Pins draw no lines.** V and Shift+click stay field-only; this is hover alone, as the issue scoped it (and, since Round 3, the aim).
- **The Split chip stays tether orange**, even on a row whose blow splits an enemy squad (2A's ruling, not revisited here).
- ~~**How the rose reads in the lit diorama** over the real threat fill is the dev's to judge. The mockup's field was a flat blend with no lighting.~~ **It read badly, and Round 2 below answers it.**

### Round 2: the casing (2026-09-27)

The dev, after playing it: *"it is too hard to see this rose color inside the enemy threat field color."* He sent a Shift+F3 report, and its frame said why.

**What the frame measured.**
- Over pale stone the enemy field renders LIGHT PINK, about (215,163,174), and its brick pattern spans (208,96,128) to (216,200,208).
- The enemy line pixels sat at about (250,145,185), inside the field's own range, so the lines vanished on colour.
- The range stroke runs along cell edges, which is exactly where the grout lines are, so it vanished on pattern as well.

**Why the first mockup lied.** It blended the threat purple over the floor flat and unlit, which made the field BROWN. The rose looked fine against brown. **Build a look mockup from a REAL FRAME, never a hand-composited floor:** the round-2 mockup took his own screenshot and repainted only the lines' own pixels.

| Fork | Ruling |
|---|---|
| Treatment | **Keep the rose, add a dark CASING**: an outline round each dash, tether and arrowhead. It reads on any floor, the casing on light ground and the rose on dark. Not taken: dark plum ink (fails on dark ground), and a near-white core with a rose edge (reads as the white focus outline). |
| Scope | **Both sides.** Your own orange lines wear the casing too, so it is one look for the whole system. |

**How it is built.**
- **The ribbon.** `sight_beam.gdshader` gained `casing_width` and `casing_color`, INERT at zero width: the fragment then takes its original path untouched, so the sight bead, the reach marks, the focus edge and the arc's bolts are unchanged by construction. The cased path draws a crisp core inside a dark band, and cuts the band with the dash window dilated by the casing's width, so every dash is outlined at its ends as well as its sides. The casing's alpha follows the line's, so a ghost's casing is as see-through as the ghost.
- **Which lines.** `"casing": true` goes last on the six squad-line entries of `BoardOverlays.LAYERS`, and `_style_beam` pushes a width only where it is declared. A law case in `test_board_overlays` holds every other LINE layer at zero.
- **The arrowhead.** An INVERTED HULL: a second, larger cone per arrowhead, drawn front-faces-culled on `reach_cone_casing.gdshader`, one render priority under its layer. `BoardOverlays.casing_cone` keeps the apex angle, pushes the base back by the width and the tip out by `width / sin(half_angle)`, which puts the whole cone exactly the width inside it.
- **The flat view.** `SquadLines2D` draws a wider polyline under each dash, extended at both ends (`CASING_PX`, one pixel), a triangle grown about its incentre under each arrowhead, and the same under a break's pieces.
- **Knobs.** Game tab → Squad lines → *Squad line casing (2D+3D)* (the colour, `SquadLines2D.CASING_COLOR`) and *Casing width (3D)* (`BoardOverlays.squad_casing_width`; zero takes the casing off).
- **Checked by eye before building on it.** A headless suite cannot see a shader's pixels, so a scratch windowed render of a cased and an uncased ribbon over the measured pink came first. The uncased rose on a grout line all but vanished, as reported; the cased one did not.

**The line's core is CRISP now**, where it had a soft falloff to its rim, so every squad line is a little harder-edged than it was.

**Declared residuals.**
- **Sparks are cased too.** They share `TETHER_SHARDS` with a break's falling pieces, and a material has one casing. Splitting them onto a layer of their own is the fix, if the outlined sparks look wrong.
- **A ghost's arrowhead reads a little darker**, because its outline shows through the see-through cone.
- **The arrowhead's outline runs to a longer point than the mockup's.** A constant-width outline round a sharp cone meets in a miter, `width / sin(half_angle)` past the tip, where the mockup's pixel dilation rounded it. The tip stops short of the leader (`TETHER_INSET`), so most of that point sits behind the leader's sprite. If it reads as a needle, capping the apex push is the fix.
- **A stroke's free start can show a sliver of casing with no ink** for a moment, as a dash marches off it. A tether's start sits under its member's sprite.
- **The Split chip is still orange** on a row whose blow splits an enemy squad.
- **What only the dev can judge:** the casing's width and darkness in play, the harder edge, and outlined sparks.

### Round 3: lime, and the lines while aiming ([#1256](https://github.com/Phaazoid/Godoiosis/issues/1256), 2026-10-07)

The dev, after more play: *"when targeting enemy units that are in a squad, you don't have an easy way to see that squad's COH range"*, and *"the enemy coh range arrows are too close to the color of the red field."*

**What the renders measured.** The candidates were rendered IN-ENGINE by a windowed probe, not repainted onto a frame: the dev's own Shift+F3 board (grass and dirt, with an enemy squad formed on it) and The Causeway (pale stone). The casing did not save the rose, because it is a HUE problem:
- the rose is hue 343°;
- the threat field over stone is 347°;
- the field's grout lines over dirt are 359°.

The arrowheads, which are mostly cone face, suffered most.

| Fork | Ruling |
|---|---|
| Colour | **Lime `(0.8, 1.0, 0.25)`**, picked from four in-engine candidates. Not taken: the rose (A), lavender (B), and violet (C, my recommendation, about 90–120° from every field pixel). Lime is the loudest against red. Its cost, accepted: it sits nearer the yellow cursor, crown and aim footprint, and about 57° from bare dirt. The casing and the strain red are unchanged. |
| Your own squad's lines while aiming | **Swap**: when the aim is on an enemy squad, show that squad's lines. |

**A corrected premise, on the second fork.** The question claimed your own squad's lines are usually up while you aim. They are not. A menu pick runs `clear_selection` (which takes every squad line down) and then `HoverPresenter.refresh()` while the board is still IDLE, because `cancelled` precedes `action_selected`. So the aim opened showing whatever squad sat under the menu slice, frozen for the whole aim: usually nothing, sometimes yours, sometimes an enemy's. "Yours come back" therefore had nothing to bring back. **Away from an enemy squad, the aim shows no squad lines**, which matches how aiming usually looked.

**How it is built.**
- **Which squads.** `HoverPresenter._draw_aimed_squads` collects two sets of units:
  - the unit under the pointer, IN REACH OR NOT, since aiming is also where the next shove is planned;
  - every victim of the aim: the sweep, its current, and its payloads.

  A unit counts when it opposes the ATTACKER (`Team.is_enemy`) and has squadmates, so a hotseat aim shows the side it is aimed at. Nothing caught means `clear_squad_lines()`. The aim owns the squad lines while it is open.
- **One draw for several squads.** `game.draw_squads_lines`: an AoE can catch two squads. It shares `_member_links` with `draw_squad_cohesion`. Each squad wears its own side's colour, in the two colours there are ([#1710](https://github.com/Phaazoid/Godoiosis/issues/1710)): an OTHER attacker opposes every side but its own and NEUTRAL, so one aim can catch a PLAYER squad and an ENEMY squad together.
- **The aim repaints at once.** `MainActionMenu._pick_attack` and `_pick_watch` call `refresh()` after entering the aim. Without that, a melee aim picked with the pointer already on the adjacent enemy showed nothing until the pointer moved a cell. The visible side effect: the aim footprint, sight trace and target pulse also paint the moment the aim opens. It lives at the menu doors rather than in `enter_attack_mode`, whose many direct test callers would all change.

**Test-craft.** The cases enter the aim through the real menu ordering (click, then `cancelled`, then `action_selected`), because the stale-lines fault exists only in that ordering. Five mutants, each red on its own case: the pointer clause, the victims clause, the empty-set clear, the menu repaint, and drawing only the first squad.

**Declared residuals.**
- **The pointer off the board** keeps the last lines, as idle hover does: `update_hover_visuals` returns before any arm on an off-map cell.
- **A queued shove is not forecast on the lines.** A tether is drawn from the member's projected cell, so a shove already queued moves its end, but it stays SOLID rather than straining. The Split chip on the queue row is the forecast.
- **What only the dev can judge:** lime in motion beside the yellow cursor, crown and aim footprint, and the aim's readout painting the moment it opens.

## Membership MOMENTS: a join draws the tether in, a leave reels it in, a forced exit breaks it, a death or a down plays a look of its own ([#367](https://github.com/Phaazoid/Godoiosis/issues/367), part 1 BUILT 2026-09-23, part 2 BUILT 2026-09-27; [#1104](https://github.com/Phaazoid/Godoiosis/issues/1104) BUILT 2026-09-27)

#367 asked for a visible moment when a squad forms, a unit joins, or one leaves. #1070's tethers gave membership a body, and the dev's framing was that they are the vehicle: *"We have new tethers now for additional effect vectors."* [#423](https://github.com/Phaazoid/Godoiosis/issues/423)'s break folded in the same day. It is one mechanism, built as two PRs, and #423 closes with the second.

### The rulings (grill, 2026-09-23, off animated mockups with the real sprites)

| Question | Ruling |
|---|---|
| Join | **Draw in.** The tether grows from the member to the leader, then the cone pops. |
| Voluntary leave (Leave Squad, Disband) | **Reel in.** The tether is pulled into the leader. |
| Forced break (part 2) | *"the snap, sparks, and shatter"*: red strain, a snap with sparks at the break, the dashes shatter and fall, and the arrowhead drops too. |
| Downed | Breaks, like a shove (part 2). **Superseded 2026-09-27 (#1104):** a down plays the death looks, and the snap is kept for displacement. |
| Death | *"death should have other effects, for a later issue"*: [#1104](https://github.com/Phaazoid/Godoiosis/issues/1104), since built (*A death's own moment*, below). |
| Leadership passes | The old links play their exit, **then** each remaining member draws in to the new leader. |
| Factions | Breaks play for every faction, each in its own side's colour since [#1109](https://github.com/Phaazoid/Godoiosis/issues/1109). Joins and leaves only ever come from the player; nothing in `ai/` forms or leaves a squad mid-battle. |

### A moment is its own drawing, never a state on a standing tether

Tethers stand only while something is selected, and membership changes at settle points when nothing is. That is #423's visibility-schedule law, and it rules out animating a standing tether. So each change plays a short-lived **moment** that draws whether or not a tether was up.

- **Who does what.** `SquadTetherPresenter` (`board/`) decides which moments play. `OverlayManager.squad_tether_moments` holds them while they do. `SquadLines2D.moment_at` / `moment_drawing` is the one answer to what a moment looks like at a given age, and both views read it. The diorama draws on `Layer.TETHER_MOMENT`, rebuilt every frame while a moment is in the air and cleared once after: `ArcLightning`'s rebuild-while-alive shape, costing nothing when idle.
- **The presenter diffs; it does not react per signal.** One call can change membership several times: a leader leaving picks a new leader, and that leader's range and capacity can eject members in the same call. Handled per signal, a tether would draw in to the new leader and end in the same frame. So the presenter keeps a baseline of every member-to-leader link and asks, once the operation is over, which links ended, which began, and why each ended. An ended link takes the MEMBER's cause if the member left, otherwise its leader's; a death at either end wins over both (#1104). The baseline advances on every flush whether or not anything plays, so it cannot go stale.
- **A join settles at once, a leave at the end of the frame.** `join_squad` emits last, and Squad Up redraws the squad's tethers one line later in the same frame. Settling first is what lets the recruit's tether be held back from its first frame; a deferred settle showed it whole for one frame in 3D, because `OverlayMirror._process` lifts before the deferred queue runs. A leave defers because a disband loops and a leader's leave cascades.
- **A draw-in holds back its pair's standing tether.** A draw-in over a tether that is already whole is invisible. `squad_tethers` stays the truth, and `drawn_squad_tethers` omits any pair a draw-in is standing in for, running or waiting its turn. Both views read the drawn list. The draw-in hands over once it has popped if a standing tether exists for its pair (mid-Squad Up); if none does (Join Squad has just closed its pick), it holds, then fades.
- **Where the new leader's links wait.** A link that begins in the same operation as one that ends waits for the exit to finish. That is the dev's "then": the reel-in's time after a voluntary leave, the break's after a forced one.
- **Dashes stay where the whole tether's would be.** A part-drawn tether carries its distance from the chord's origin: the flat view's `_dashed(start)` and the diorama's `set_marks(..., starts)`. The pattern neither slides nor restarts, and the hand-over is seamless.
- **Loading is inert.** `arm()` takes the baseline silently. `MissionController._begin_turn` and `_open_deployment` call it, and those are where every load lands: fresh start, commit, restart, resume and the pre-mission phase. `ScenarioManager.clear_board` resets it.

### Why a unit left: `SquadManager.LeaveCause`

`squad_member_left(squad, unit, cause)` is the twin #182 deliberately left unbuilt. It is emitted from `_erase_from`, the one erase door. **`disband_squad` used to erase directly and was the one loss nothing announced**; it goes through the door now.

- `leave_squad(unit)` is the VERB. The menu, replay and the Play API call it, and it is always VOLUNTARY.
- Every forced exit that keeps the unit standing is `eject(unit, cause)`: FORCED for `enforce_contact` and both `check_reassign_leader` ejections, DOWNED for `handle_unit_downed`.
- `handle_unit_death` is DEATH. `release` (the pre-mission undeploy) is RELEASE.
- Leaving a solo squad to join another is VOLUNTARY too, and ends no link.

What plays: VOLUNTARY reels in. FORCED BREAKS (part 2B, below). DEATH and DOWNED play one of four looks of their own (*A death's own moment*, below), and a body shoved into a hole breaks at the ledge. RELEASE plays nothing, since an undeploy has no ruling.

### Two facts the build measured

- **A vertex colour is stored at EIGHT BITS a channel** (0.5 reads back 0.498). The moments' colours and fades ride the vertex colour, which is fine for a fade, but a case comparing colours needs a step's tolerance.
- **`reach_cone_alpha.gdshader` reads `COLOR.rgb` and `COLOR.a` now**, with a cone's tint multiplied into its baked facet shade (`add_beam_cone`'s `tint`). White bakes (shade, shade, shade, 1), which is exactly the `COLOR.r` read it replaced. The solid `reach_cone.gdshader` is untouched.

### Declared residuals

- **The moments run on the wall clock**, like the pluck. A modal opened mid-moment lets it finish unseen, and a hitstop does not freeze it.
- **What only the dev can judge:**
  - the timings;
  - whether the pop reads at his zoom;
  - whether the new leader's "then" is too slow;
  - all of it in the flat view.

### Part 2A: the Split forecast and the queue chip (BUILT 2026-09-27)

The dev's playtest of part 1 found the queue silent about exactly this: *"when I have an attack queued up that will remove an enemy from their squad… there is no feedback anywhere telling me in advance"*. That is a Law #2 gap, so part 2 opens with the forecast rather than the look.

**Rulings (2026-09-26/27, the second off an inline mockup of the row and the zoom):**

| Question | Ruling |
|---|---|
| Queue | A chip on the **row that causes it**. The word is **"Split"**, and "Split 2" when one blow sends out two. |
| Chip colour | **Tether orange** (`ActionQueueRow.split_ink()`, the tether's own knob adapted to the palette). |
| Hover | The names only, until the dev words it. |
| Break inside the battle zoom (part 2B) | The zoom lifts only the fight's cells, 40 cells up, and a moment draws at board height today, so it would play unseen. **Ruled Z2:** the far end of each breaking tether is lifted with the fight. **With battle zooms off, it plays on the board.** |

**What counts.** A unit that leaves a squad of two or more because of the blow: the victim going down, anyone the successor cannot hold (range or capacity), a shove out of range. **So every blow that downs a squadded unit also wears Split.** A death is never counted: it is not a split, and its tether plays a look of its own (#1104). Nor is leaving a squad of one.

**The forecast is `SplitForecast` (`squads/`), stamped into `ResolvedOutcome.splits` by `SquadManager.resolve_plan`** (and, since [#761](https://github.com/Phaazoid/Godoiosis/issues/761), by `resolve_hypothetical` too: the AI's score reads it, see `ai-tactics.md` → *Attack scoring*). It replays the live settle in its live order:
- a death settles at once, mid-pass, so a killed leader's successor is judged where everyone stands at that blow;
- at pass end, the downed leave in the order they went down, skipping one finished off later in the pass, and a downed leader hands over;
- then the contact sweep.

The RULES inside each step are shared, never copied: `SquadManager.successor_among` and `capacity_overflow` are what `check_reassign_leader` now calls too, and range is `SquadCohesion.in_range_of` over `Squad.range_of` / `capacity_of`, which take the leader's BODY so a successor the plan has not appointed can be asked, as the pass leaves it. **Bodies at a blow are rebuilt too** ([#1499](https://github.com/Phaazoid/Godoiosis/issues/1499)): a unit has its live body until the last blow that moves one of its stats, and the plan's copy from then on (`resolution-pipeline.md` → R1). **Positions at a blow are rebuilt, not snapshotted**: once the walk is over only a knockback moves a unit, and each outcome records its own `knockback_from` / `knockback_to`.

**A contact break is owned by the blow after which the pair STAYED out of range**, the last in-range to out-of-range transition, whether the member or its leader was the one shoved, or a blow moved a stat of either (an arm taken with the piece that lengthened the leash). The last blow to MOVE either is the tempting wrong answer: a second shove that only carries a member further away would take the chip off the blow that broke the link.

`tests/squad/test_split_forecast.gd` is the Law #2 harness: every case runs the REAL pass and requires the forecast to name exactly the units `squad_member_left` then reports as FORCED or DOWNED out of a squad with members left.

**Its five declared residuals were built after part 2B** (dev's ruling, 2026-09-27): see *Part 2A's leftovers* below.

### Part 2B: the break, at the blow, in the zoom (BUILT 2026-09-27)

**Rulings it carries:**

| Question | Ruling |
|---|---|
| Timing (2026-09-26) | A fight-caused moment plays **at the blow**, inside the battle zoom. Ones nothing predicts (turn-start ice melt) play on the map. |
| Z2 (2026-09-27) | The far end of a breaking tether is lifted with the fight; with battle zooms off, the break plays on the board. |
| Camera (2026-09-27) | While a break plays, the camera **pulls back to the stage**. The close-up at `Pacing.TRAINED_DISTANCE` cuts off a 3-6 cell tether's far end. |

**The look is `Moment.BREAK`**, one more branch of the moment every view reads (`SquadLines2D.moment_at` / `moment_drawing`):
1. **Strain.** The whole tether turns toward `TETHER_STRAIN_COLOR`, the #1070 strain red, and shivers with the pluck's own amplitude and swings, growing rather than decaying.
2. **Snap**, at the middle of the shaft. Sparks fly out of it as short streaks, each as long as the way it travelled in `SPARK_TRAIL_SECONDS`.
3. **Shatter.** Every dash on screen at the snap (the march frozen at that instant) becomes a piece, kicked apart along the chord and scattered sideways by index (the golden angle, `HealthBlockDebris`'s doctrine), tumbling. The arrowhead falls with them.

- **Nothing about the fall is a knob.** Each piece is eased onto the ground under the chord (its body-middle height taken back off) exactly as the shatter time runs out: the drip's rule from #358.
- **The seven Break knobs** sit on Game → Markers → Squad lines: strain, shatter, kick, tumble, sparks, spark speed, spark time.
- **Why a second line layer, `TETHER_SHARDS`.** The squad beam marches its dashes along a stroke, so a piece drawn on `TETHER_MOMENT` would be cut up as it fell. The pieces and sparks ride a SOLID layer, the `"shard"` beam: squad width and glow, no dash.
- **The shiver is baked into the shaft's points**, not pushed as a uniform: the pluck's uniform is one per layer, and moments of every age share `TETHER_MOMENT`.
- **#217.** The shiver is stilled (a shake is motion, the pluck's own rule) and the sparks do not whiten. The strain red, the snap and the fall all still play.
- **The flat view has no height** (`_flat` drops it), so there the fall reads as a scatter and fade. A declared #292 difference.

**The forecast names LINKS.** `SplitForecast` also stamps `ResolvedOutcome.relinks`: the member-to-leader links each blow ends or begins, recorded where it already decides who leaves.
- **A leader's leaving ends every member's link.** A member the successor then cannot hold ends on its OWN cause (FORCED), and the rest end on the leader's, which is exactly how the live presenter reads them.
- **The survivors' links to the successor begin.** So a handover's new leader is named once, in the one place that walks the settle, rather than re-derived at the blow.
- **The link check.** `test_split_forecast` requires that the links before the pass, with every relink applied blow by blow, equal the links the real pass leaves.

**It plays at the blow.**
- **The hook.** `OrderExecutor.after_the_blow` runs in `_execute_action_sequence` once `execution_complete` says the lunge's peak, the shove and the fall are done (the lunge's return leg may still be playing since #480): the first moment a shoved member stands out of range. Every attack passes through that loop (aims, counters, coda shots and the walk's own watch shots), so there is one call site.
  - It asks `SquadTetherPresenter.foretell(outcome)` to play the outcome's relinks now.
  - While a fight is staged (`shot_cells` non-empty), it releases the follow, so `ShotDirector` falls from TRAINED to STAGE.
  - It lingers `max(linger, shown)`. `shown` is the break's own length, plus a handover's draw-in up to its pop (`SquadLines2D.shown_seconds`), so tuning a break can never outrun the camera.
- **A kill already settled live.** `handle_unit_death` runs mid-blow, and the presenter's ordinary deferred flush plays it at that blow. So `foretell` skips any link `_current_links()` has already changed, and nothing plays twice whichever of the two gets there first. Since #1104 the kill's own look still holds its blow (*A death's own moment*, below).
- **The settle reads a ledger.** Everything foretold goes into `_foretold_ends` / `_foretold_begins`. After `enforce_contact`, the executor calls `flush()` SYNCHRONOUSLY, and the diff consumes the ledger instead of playing those links again. Then `end_pass()` clears whatever is left, so a link the forecast named but the pass never changed cannot swallow a later, real leave.
- **An exit no forecast saw breaks at the settle, on the board**, through the ordinary diff. Since *Part 2A's leftovers* the pass's own ice is forecast; what still arrives this way is a burn's break, at the end-of-turn settle, and the contact backstops outside a pass (turn start, a pre-mission reposition).

**Z2 is two edits.**
- **The stage.** `BeatSheet._gather_cells` marks both cells of every relink on the outcomes it already stages. Mid-walk shots stay off it, as their footprints do.
- **The 3D moment.** `OverlayMirror._moment_point` adds `BoardSpace.staged_offset` to every point, blended between the two end cells' offsets along the chord. Z2 stages both ends, so in practice that is one offset. The blend keeps a moment joined if one end is not staged.

With zooms off nothing stages: the break plays on the board, at the blow, with the same wait.

**Testing it.** Sampling the store per frame cannot see "during the pass": headless, everything after the shove's slide runs to the settle without another frame. So `tests/squad/test_split_break_in_play.gd` reads the ORDER at the settle's own `squad_member_left` for the member: the break must already be in the store then. It also checks that the break is in the store once across the whole pass, and it measures that the break is strung between exactly the cells the stage lifted.

**Declared residuals:**
- **A moment still fading when the tiles go home drops to the board with them.** The wait covers the break and a draw-in's pop, not a draw-in's hold and fade.
- **A mid-walk watch shot's break plays on the board**, before the tear-out, like its footprint.
- **A break the forecast predicted but the pass did not deliver has already played**, and nothing redraws the tether until it is next shown. The link check makes this a bug to fix rather than a mode.
- **A down's handover is judged at end-of-pass positions** (the settle's own order), so a member shoved out of the successor's reach before the down plays the down's look at its blow, as its chip says.
- **The dashes' march is frozen at the snap from the flat view's clock.** The diorama's shader marches on its own `TIME`, so its last dash positions and the pieces can differ by a fraction of a dash.

### Part 2A's leftovers (BUILT 2026-09-27)

2A declared five things its forecast got wrong or could not show, and the dev ruled they come after 2B. Each was re-derived from the code before building; two were not what 2A said.

| Leftover | What the code did | What changed |
|---|---|---|
| **The end-of-turn burn** | `stamp` never read `plan.tile_hits`, so a burn that downed a squadded unit wore no Split. | The burn settles after the contact sweep, in the live order: a death hands over at once, and the downed leave once every burn has landed (`apply_end_of_turn_tiles`, then named `apply_burning_tile_damage`). It settles on the ground the pass leaves, and its Split rides the END OF TURN row. *(Since [#1353](https://github.com/Phaazoid/Godoiosis/issues/1353) that section also speaks for every other unit of the side this plan reaches: `PlanResolver._end_of_turn_subjects`.)* |
| **This pass's ice** | A pass's deposits land in ONE batch after the attack volley (`OrderExecutor._apply_cell_effects`), while the forecast read only the pre-pass board. A melt that stranded a member was missed; a freeze that restored a path gave a false Split, whose break 2B then played for a link the pass kept. | `BoardContext.with_deposits` folds deposits over the live store through the existing `TerrainStateManager.projected_states_at`. The walk and the volley settle on the board as it was, the counters onward on the landed one. A pass that deposits anything copies every squad with members, since a melt splits one no blow touched. Ownership counts each blow's OWN deposits (`ResolvedCellEffect.cause`), so the melt's Split is on the fire. *(Superseded by [#1498](https://github.com/Phaazoid/Godoiosis/issues/1498), 2026-10-27/28: playback lands each volley's tiles after its last member, and the forecast settles each blow on the ground landed by then, read through `PlannedTiles` (`board.planned`). `with_deposits`, `projected_states_at` and the batch are retired.)* |
| **A watch shot halting a walk** | Unreachable, measured. The validator judges a halted walk where the shot catches it (`MoveAction.get_destination`), so a catch out of range reds the walk and the plan is refused. A catch in range makes the shove an ordinary in-range to out-of-range change the forecast already owned. | Nothing in the forecast. `test_split_forecast` pins the refusal, since the forecast now leans on it. |
| **A leader killed mid-walk** | Every walk starts together and a watch shot plays while the others keep walking, so the successor's reach was read at the frame of the kill. The pan, the shot's length and the battle-zoom setting decided who stayed; the Play API, which finishes every walk before any shot, already disagreed with the game. | **A live rule change (dev, 2026-09-27).** The successor is still named at once (it reads LDR, not cells), but its reach, range then capacity, waits for the walk to end: `SquadManager.hold_handovers`, held across `OrderExecutor._execute_move_phase`. The forecast defers the same check past the last mid-walk shot and keeps the chip on the killing blow. On screen, the new leader's tethers draw in at the kill, and anyone still out of its reach breaks off when the walk ends. |
| **The collapsed volley row** | A collapsed volley shows no chips; expanding it shows the Split. | **Ruled as-is (dev, 2026-09-27)**, the same as every other consequence. *(Per-victim consequences still stay on the members. Since [#695](https://github.com/Phaazoid/Godoiosis/issues/695) slice 2, 2026-11-08, the header draws the AIM-level facts, the empowered form it fires and the vial it burns (`OutcomeFacts.of_aim`); approved at that slice's mock.)* |

**Declared residuals:**
- **A burn's break plays as the burn phase settles, on the board**, not at each burn: the live burn list is rebuilt at end of turn (`TurnBoundary.tile_hits`), so there is no forecast outcome at a burn to play it from.
- **A burn is forecast against this squad's pass.** Another squad's pass later in the turn can change it, as with any forecast.
- **A mid-walk kill and a later mid-walk shove that both matter**: the kill's row wears the chip.

### A death's own moment ([#1104](https://github.com/Phaazoid/Godoiosis/issues/1104), BUILT 2026-09-27)

A death used to play nothing on its tether; only the health cubes burst (#314). The dev picked the look off an animated mockup on the real sprites.

**Rulings (grill, 2026-09-27):**

| Question | Ruling |
|---|---|
| Look | **All four, one at random per death**: Drain, Slack, Pulse and Motes (below). |
| Colour | The tether **turns grey** (ash), whichever side it was. |
| Pacing | **The pass waits for it, like a break.** In the zoom the camera pulls back to the stage. |
| A leader dies | Every member's tether plays **the same** look, and the heir's tethers draw in after it (the "then" rule, unchanged). |
| A down (his play-check, 2026-09-27) | A squadded enemy almost always goes DOWN before it dies, so **a down plays the looks too**, the same ash. **The snap is kept for displacement** (a FORCED exit). |
| Shoved into a hole (same play-check) | It is broken off by the distance as much as by the death, so it **SNAPS at the ledge, before the camera follows the body down**, and the dead end **rides the body to the ledge** (picked off a second mockup). |
| The hang (his play-check of that, same day) | *"hover over the ledge a moment, wile e coyote style, until the tether snaps, then the unit falls."* The body **hangs over the hole from its arrival** (`Pacing.VOID_HANG`, a knob), the tether **holds taut and keeps shivering** until the hang ends (off a third mockup), and only a tethered body hangs. |
| The snap has to be SEEN ([#1171](https://github.com/Phaazoid/Godoiosis/issues/1171), his report, 2026-09-29) | *"the unit is falling and the camera is following before snapping animation from the tethers has a chance to play and be seen."* The build fell in the same instant it snapped, and lengthening the hang only moved both. Now the body **stays up after the snap** for `Pacing.VOID_SNAP_HOLD` (its own knob, so the shiver and the gap tune apart), **then** falls. |

**The four looks** are `Moment.DRAIN`, `SLACK`, `PULSE` and `MOTES` (appended; `SquadLines2D.DEATH_LOOKS`), drawn by `_death_drawing` beside the break's. In each, the dashes stop where they stood and become solid pieces on `TETHER_SHARDS`:
- **Drain.** Ash runs from the dead end to the other, then the tether fades.
- **Slack.** It sags, and the dead end drops to the ground under it, greying as it falls, then fades. `slack_point` clamps to the ground the break's pieces land on.
- **Pulse.** A warm light runs from the dead end to whoever is left, emptying the tether behind it, and the one it reaches flashes.
- **Motes.** It greys, then crumbles into pale motes that rise and fade.

**Which look is DERIVED, never rolled** (`SquadLines2D.death_look`). It hashes where the body fell and how many deaths the board has seen, and steps on if it would repeat the look before it. That is the presentation's scatter rule (`HealthBlockDebris`, `ParticleFan`), so a replay plays the same looks. Law #1 is untouched: none of this is gameplay. `DEATH_LOOK` pins one look for tuning (Game → Markers → Squad lines → *Death look*).

**The fall is taken at the fall.** `squad_member_left(DEATH)` fires inside `Unit.die()`, before `queue_free()`. The presenter's flush is deferred, and by then the body is going. So `_note_fall` reads the cell, the side and the look at the death, and `_link` strings a dead body's end from that capture; any other gone end still leaves the link empty.
- **A unit's moment is decided ONCE.** A down foretold at its blow and a body that broke at the ledge already have one. So a unit downed then killed in one pass plays once, and owes no second wait.
- **A fall at either end wins** (`_fallen_end`, then `_exit_for`), a death or a down, over the other end's own reason. A member the heir cannot hold is ejected FORCED in the same call, and would otherwise break while its squadmates played the look.
- **Each link says which end fell** (`leader_died`), so Drain and Pulse run the right way and Slack drops the right end. It also names the survivor, for the flash.

**The pass waits for it.** A kill settles mid-blow, so its look plays from the ordinary flush, not from `foretell`. While a pass runs (`OrderExecutor.executing_plan`), `_note_fall` also owes the blow the look's time, plus a draw-in when a dead leader leaves two or more. The next `foretell` (the same blow's `after_the_blow`) returns it: the same linger and camera release a break gets. A death outside a pass holds nothing.

**A down plays at its blow.** Its ejection waits for the pass's end, but the forecast names the down's links. `foretell` now takes the blow's victim: when the outcome is DOWNED, every relink touching the victim plays the victim's look, including a FORCED relink whose leader is the victim. The settle's flush then finds those links in the ledger. Foretold links are strung from the relink's own cells, the ones the stage lifts. At every call today these agree with the live cells (a mutant swapping them survives), so that choice is declared rather than pinned.

**A body shoved into a hole snaps at the ledge.** The removal plays slide, plummet, then `die()`. The camera rides the plummet and holds in the pit for the burst, so a look played at `die()` was never on screen, and the playtest found exactly that.
- **At the blow, before the slide**, `AttackAction` emits `going_over`, per victim. It is wired beside `impact` in `OrderExecutor._listen_for_the_blow`, which covers aims, counters and watch shots.
- **The executor's `_break_at_the_ledge` calls `SquadTetherPresenter.foretell_removal`.** That plays the removal's relinks as BREAK, strung from the struck cell, and marks the victim decided, so its death plays nothing more.
- **The break is HELD until the hang ends** (round 3, the wile e coyote hang). Round 2 timed the snap from the blow, and the slide into the hole used most of that clock up, so the body arrived and dropped with no beat of its own. Now:
  - `foretell_removal` returns whether a tether broke, and marks its breaks `held_by` the attack with `snap` at INF. The executor sets `AttackAction.tether_held`.
  - After the slide, a held body **hangs** for `Pacing.VOID_HANG` (`Pacing.beat`), THEN stamps `tether_snap_msec`, then **stays up** for `Pacing.VOID_SNAP_HOLD` while the snap plays, THEN plummets. The stamp is written as the hang ENDS, so a pause mid-hang holds the tether too.
  - **The hold after the snap is #1171's fix.** Round 3 plummeted in the frame it stamped, and the plummet is what the camera rides (`plummeting`/`plummet_depth` → `battle3d._fall_below`), so the camera dived just as the snap's sparks and shatter began at the lip. Lengthening `VOID_HANG` moved the snap and the fall together, so no setting opened a gap. The hold is its own knob rather than the break's tail length, because tying it to `BREAK_SHATTER_SECONDS` would couple two values again, one knob over.
  - `OverlayManager._await_the_snap` reads that stamp every frame and adopts it as the entry's `snap`. An attack that is gone snaps it at once, so a break can never hold the clock open for ever.
  - **A break's snap time is the entry's own fact**: `SquadLines2D.snap_seconds`, defaulting to the strain's end, so every ordinary break is unchanged. `moment_at`, `moment_drawing` and `_break_drawing` read it, and the dash freeze and "done" key off it. Past its strain a held break stays whole at full strain red and keeps shivering at the strain's full swing; #217 stills that like the strain's own shake.
  - **Only a tethered body hangs.** The hang exists to show the snap, so a unit with no tether falls as it always did.
- **The dead end RIDES THE BODY**: until the break snaps, `OverlayManager._follow` moves the victim's chord end to the body's live position. It reads `UnitMirror.board_xz`, the one conversion that places the sprite, extracted for this. At the snap it lets go, and the pieces fall from where the body hung. The height stays the struck cell's, which is the lip's, and that is the height `UnitMirror.stand_height` holds an airborne body at.

**The survivor's flash** fires off the moments' own clock. `OverlayManager._process` calls `UnitVisuals.play_loss_flash()` once, when a Pulse's run ends; a tween delay would drift out of step with the light under the modal lock and the kill's hitstop. **It is the lowest tier on `sprite.modulate`**: it yields to an aim pulse, to a pin flash (a pinned survivor is already white), and to a running one-shot, since that tween also drives the lunge and the shake.

**The light in 3D** is its own LINE layer, `TETHER_GLOW`, on a `"glow"` beam set: uncased, undashed, no bead, with its own width, intensity and softness (three Game-tab rows). The probe found that a solid ribbon read as a lit dash. So `OverlayMirror` samples the stroke at nine points and tapers it to nothing at both ends (`GLOW_TAPER`, as per-point widths), with a softer falloff than the laser's. The flat view draws soft rings.

**#217.** The light and the flash are stilled; the grey, the fall and the fade still play.

**Tests.**
- `test_squad_lines`: each look against its knobs, and the pick. A break that snaps late holds whole, red and shivering (still under #217) until its snap, then falls exactly as an ordinary one only later; a held one never ends on its own.
- `test_squad_tether_presenter`: the capture, the precedence, the pacing, the flash and its tier, a down at the settle and at the blow, a downed leader's dropped member, down-then-kill, the ledge break (held, by its attack), the ride through the hold until the attack stamps the snap, and a break whose attack is freed snapping at once.
- `test_overlay_mirror`: both layers, and their clearing.
- `test_split_break_in_play`: a real kill, the pacing wire through `Unit.die`, a real down (its look already playing when the settle ejects it, and no snap), and a real shove into a hole (one break from the struck cell, no death look, the body held, the snap stamped no earlier than the body's ARRIVAL, and the break hearing it).
- 36 mutants across the three rounds, each red on its case except the declared relink-cell one above. Round 3's ten are the hang: the snap stamped at the blow or never, the overlay not adopting it, either snap reader ignoring it, the follow letting go at the strain, a freed attack holding for ever, the held shiver removed, the attack never marked held, and the links never held. One of them found a real hole: a down that reached `foretell` without its victim was ledgered before it played, and swallowed. The ledger now takes only what played.

**Declared residuals:**
- **Motes are cased specks in 3D.** They ride `TETHER_SHARDS`, which wears the casing; moving them to the glow layer is the fix if they read wrong.
- **The first instant plays through the kill's hitstop.** The moments run on the wall clock.
- **The flat view has no height.** Slack reads there as its grey and fade, and the motes as their drift (#292).
- **Pulse's closing fade has nothing left to fade.** The light has emptied the tether by then, so the fade is a short hold while the survivor flashes.
- **The hang's LENGTH is a play-check, and so is the hold after the snap (#1171).** `Pacing.beat` collapses headless, so no suite sees how long the body hangs or how long it stays up once the tether has snapped; that the snap comes after the arrival is pinned. The hold cannot be pinned even as an ORDER: the stamp already came before the plummet, so a case asking that passes with the hold deleted.
- **A void-killed leader's heir draws in while the camera is down the pit.** Its draw-in still waits a fixed break's length from the blow, so with a long hang or a long slide it can begin before the held break snaps.
- **On a raised board the body can drop before it hangs.** A hole lower than the lip gets #602's step-off fall to the hole's own height first, then the hang, then the plummet. The Causeway is flat, so this is untested in play.
- **What blocks the zoom's view** (units, terrain) is #1132, not this.

## A refused Execute says why ([#1121](https://github.com/Phaazoid/Godoiosis/issues/1121), BUILT 2026-09-28)

The dev's playtest note:

> Trying to click execute orders while invalid orders should shake the invalid order rows, and give an short explanation of why the orders cannot yet be executed.

**The press never arrived.** `set_execute_state(DISABLED)` set `execute_button.disabled`, and a disabled Button emits no `pressed`. So `OrderExecutor.execute_orders`' human refusal branch, which flashes each refused unit and hands the plan back, had never been reachable by a click. The reasons already existed as data (`BaseAction.validation_errors`, written by `SquadPlanValidator`); nothing under `Classes/ui/` read them.

**This is the Execute ATTEMPT, not queue authoring.** The 2026-07-31 ruling that queue-time refusals stay silent is unchanged. What speaks here is the press on a plan that has gone red since it was authored.

### Rulings (grill, 2026-09-28, off rendered mockups on the real dock and sprites)

| Question | Ruling |
|---|---|
| Where the reason goes | Between the list and Execute (candidate A, over a per-row line or a tooltip) |
| Its look | A box of its own, in the refused ROW's fill and border, one line per refused order: `Name:` then the validator's reasons |
| A title strip | None for now |
| When it shows | After a refused press; it re-reads the refusals on every refresh and goes when nothing is red |
| Board units | Flash too (the existing `play_invalid_flash`) |
| A red row below the fold | The press scrolls the first one into view |
| A refusal sound | Not built; noted on #934 |

### How it is built

- **`ExecuteState.REFUSED`**: the DISABLED look, but pressable. `game.refresh_action_queue` splits the old `can_execute` into *offered* (active squad, not hold-only, board not locked) and *refused* (`squad_has_invalid_actions`). Not offered wins and stays truly disabled, so a hold-only squad's press can never run its hold-only plan.
- **`execute_orders` stays the authority.** The press takes the ordinary path, re-validates, and refuses in the branch that was already there. The button's look is only a preview of that answer.
- **`SquadManager.refused_orders`** is the one list of refused orders. `squad_has_invalid_actions` and the AI concede log read it; the Play API's twin (`play_session.gd`) still walks the queue itself.
- **`play_refusal` runs AFTER the branch's own refresh**, because that refresh frees and rebuilds every row. A shake started before it plays on freed rows.
- **`_execute` hides the button only when the press was not refused.** The hide comes after the emit (the refresh inside re-shows the button) and stops a second press during a pass, so it cannot simply go.
- **The shake is the tether pluck's envelope** (`SquadLines2D.shake_envelope`, split out of `shake_offset`) at the queue's own size (`QueueStyle.REFUSAL_SHAKE_PX`, a Game-tab row). It runs through the row wrapper's margins, so the container's layout moves the row and a refresh that frees the row ends the shake. #217 stills it; the box and the red rows still carry the refusal.
- **The box is built in code**, not added to the `.tscn`, so no hand-authored scene node goes stale under an editor save.
- **This is now the second refusal that answers back**, beside #1070's grey tile. Both are scoped the same way: the reason is already on screen as red.

### Declared residuals

- ~~**A unit hidden behind its move ghost flashes invisibly**~~ — **FIXED by [#1150](https://github.com/Phaazoid/Godoiosis/issues/1150) (2026-09-29).** The refusal loop forks the way the queue-row hover does (`HoverPresenter._highlight_unit`): a unit with a ghost standing in for it (`OverlayManager.has_projected_unit`, a move ghost or a knockback ghost) flashes that ghost through `play_projected_unit_invalid_flash`, and only a unit on its own sprite plays `UnitVisuals.play_invalid_flash`. Both play one flash, `UnitVisuals.tween_invalid_flash`, back to their own rest (the ghost to `PROJECTED_MODULATE`). No 3D code: `OverlayMirror` already copies each 2D ghost's modulate and position into its diorama ghost every frame. The flash still ignores the photosensitivity setting, as it did before.
- **The validator's strings become player-visible for the first time.** Several were written as internal messages; their wording is the dev's to change.
- **Many refusals make a tall box.** It takes its height from the list, which scrolls; nothing caps it.
- **What only the dev can judge:** the shake's size and feel, and whether the box reads as the reasons for the red rows.

## Fast-forward, skip and a playback speed ([#545](https://github.com/Phaazoid/Godoiosis/issues/545), BUILT 2026-10-07)

### Rulings (dev, 2026-10-07)

| Fork | Ruling |
|---|---|
| Fast-forward or jump to the end | **Both.** A held fast-forward, and a skip |
| What a hold covers | Any playback: your Execute, the enemy turn, the burn pass. Let go and it is back to normal at once |
| What one skip covers | The rest of playback, until the board is the player's again: the whole rest of an enemy turn, or the rest of your own pass |
| How a skip gets to the end | Resolve under a fade: black, the real pass at maximum speed, then back in on the settled board with the camera home |
| Button, key or both | Keys only. Hold **Shift** to fast-forward, tap **Space** to skip |
| Per press or a setting | Both. **Playback speed** (1x / 2x / 3x) is the base for all playback; holding Shift takes whichever is faster, never both multiplied |
| An on-screen hint (round 2, off three mockups on a real frame) | Yes: each key, an arrow, what it does. In **End Turn's corner** (bottom right), styled like the objectives panel, shown during **any playback** for **the whole of it** |

### How it is built

- **A skip changes how fast a pass runs and whether anyone sees it, never which code runs.** That is the whole design, and it is why the four things this ticket said a skip must not break (the pass reaching `_end_squad_turn`, the camera coming home, the headless escape, the two-window key trap) hold by construction rather than by care. Nothing returns early from `execute_orders`.
- **`Pacing.unwatched()` is the one spelling of *nobody is watching playback*: headless, or a skip resolving.** Nine playback escapes asked `DisplayServer.get_name() == "headless"` by hand (`Pacing.beat` and `hitstop`, `CameraController`'s lerp and `pan_to_position`, `CameraRig3D`'s glide, recover and flourish clocks, `MovementComponent`'s shove fall and plummet). They ask the predicate now, so a skip collapses exactly what the suite already collapses, through paths every suite already runs. `tests/law/test_playback_escapes_ask_unwatched.gd` refuses a tenth spelling in those files, because no headless case can tell the two apart.
- **`Pacing._apply_time_scale` is the one writer of `Engine.time_scale`.** A hitstop's freeze outranks the playback speed and its release comes back to that speed. Before #545 the release wrote `1.0` literally, correct only while nothing else wrote the scale. The freeze is also divided by the speed, so it lasts the same share of a pass at any speed.
- **`PlaybackControl` (`Classes/flow/`) decides; it is a per-frame reconcile, MusicDirector's idiom.** Its gate is `game.playback_owns_board()`, the existing answer to *is playback running*. A menu or a card drops the speed to 1x without ending a skip, so the pause menu never animates at skip speed and closing it carries on. Both keys are read off the global `Input` state rather than one window's event stream, which is the two-window trap answered by polling instead of forwarding. `PROCESS_MODE_ALWAYS`, because `ModalLock` disables the Game node.
- **The skip waits for FULL black before anything runs unwatched**, so the snapping never shows through the fade. The fade runs on real time, so a hitstop cannot stall it. Going dark is not a flash, so #217's cap does not apply.
- **The fade lives in the GAME's HUD layer, at `UiLayers.PLAYBACK_FADE`, and that placement is the fix for a bug the first build shipped.** It began as a rect in `battle3d`'s own `$UI` CanvasLayer, which is in the ROOT viewport and draws over the whole game viewport, so the pause menu (a card inside that viewport) opened UNDER the black and Esc mid-skip looked like nothing happened. A layer number only orders layers inside ONE viewport, which is why `test_the_fade_sits_under_the_dialogue_and_every_card` asserts the same viewport as the cards before it compares layers. Now the dialogue, the wheel and every card draw over the dark, and the flat 2D dev view gets the fade too.
- **The key hint (`Classes/ui/PlaybackHint.gd`) sits in End Turn's slot during playback**, in the objectives panel's own box (`MissionStatusPanel.panel_style()`, read rather than copied). Its keys come from `Controls.key_for_action`, the F3 sign's idiom, so it cannot name a key the Input Map lacks; Shift's reads "Shift (hold)" because that is how the registry spells it. Speed up lights while Shift is down. `PlaybackControl` owns the hint and the fade and pushes both every tick. **One slot, one occupant:** the hint yields to End Turn wherever that is still up, which is your own end-of-turn burn.
- **Two more keys are named on the board, in the top-right strip** (#1319 slice 10): the ranges key while an enemy stands on the board, the gas key while gas lies on it in the 3D view. Same registry reads as the hint above; the rule and the wiring are in `deep-alchemy.md` → *What is built*.
- **Space advances dialog too**, so a skip is refused while a timeline plays and on the frame after one ends: the press that ends a last line has already ended it by the time the frame asks. `ScenarioDirector.is_talking()` is the one answer to that question; it replaced two inline copies.
- **The effects go quiet while a skip resolves** (`AudioDirector`'s bus pass folds the skip into the SFX level). Music plays on.
- **Knobs:** *Fast-forward speed*, *Skip speed* and *Skip fade*, a "Fast-forward and skip" group on the Playback page. The setting's multipliers are a const beside its labels, because a knob could make "2x" lie; `test_player_settings` pins each label to its number.

### What the suite cannot see

Headless is already unwatched, so no case can watch a skip collapse a pause or a pan. The suite pins the speed each state asks for, the latch's edges, the fade, the mute, and that a skipped real pass still spends its squad and hands the borrowed view back (#520's *"restored after, including on skip"*). How long the screen stays dark is a play-check; `SKIP_SPEED` is the dial.

### Declared residuals

- The tether snap and pluck and the squad lines' dash run on wall clock, so they play at 1x during a fast-forward.
- The 1 s hand-off beat before the player's turn sits outside `playback_owns_board` and plays at 1x.
- A dialog that fires mid-skip plays on top of the dark screen.
- Typing Shift or Space into a dev-tools text field during playback fast-forwards or skips (dev-only).
- The hint does not show during your own end-of-turn burn, because End Turn holds the slot there.
- The tear-out's white flash lives in `battle3d`'s own layer, so a flash already running as a skip begins draws over the fade until the skip collapses it.

## Queued attacks wear the queue's icon ([#1247](https://github.com/Phaazoid/Godoiosis/issues/1247), BUILT 2026-10-07)

A queued move had its ghost and its arrow. A queued attack left nothing of its own: everything the aim draws is torn down the moment the click commits, and only the consequences stayed (the shove ghost, deposit icons, the health cubes). Each queue ROW of hits now leaves a mark.

### Rulings (grill, 2026-10-07, two rounds of mockups painted onto the dev's own report frame)

- **The queue's own icon, not a line.** Round 1 offered a dashed line, a footprint, or both. The dev: the line *"looks decent from a range, but is too squished when next to targets"* -- use the queue's attack icon, *"with some way to indicate which unit is attacking which"*.
- **On a badge, standing.** The bare swords did not read on grass, so the icon sits on a dark disc ringed in the mark's colour, camera-facing at body height between the two units -- the reach marks' height (#1059). A pointer, the reach mark's cone made short, runs from the rim at the target. At range a dashed line runs attacker to target under the badge.
- **The row's OWN icon**: the swords, or the lethality rung that row shows. A folded volley shows the plain swords, as its folded row does.
- **Colour is whose side**: yours the aim's reach colour (so a player palette reaches it), theirs the reach marks' pink, a heal the heal green, a watch shot the watch tint.
- **Counters draw too**, in the same style.
- **Lanes**: every mark keeps to its right-hand side, so a blow and the counter answering it -- the same two cells, opposite ways -- sit side by side instead of stacked.
- **Always on while queued; gone when it plays or is cancelled.**
- **Hover, both ends**: the hovered unit's marks, its own and those aimed at it, draw over everything, units and readouts included. Its own sit over those aimed at it since #1251. In a tight north-south melee the health bars cover the gap between the units whatever is drawn there, and this is the answer to it.
- **The footprint only past one tile**, in the aim footprint's colour at a queued mark's half strength.

### How it is built

- **`StrikeMarks2D`** (`board/`) is the derivation -- `from_plan`, one entry per queue row (`plan.attacks`, live counters, live watch shots), grouped by `AttackAction.same_volley`, a payload folding into the hit that dropped it -- the geometry (`lane_chord`, `badge_point`, `line_work`, in `ThreatLines2D`'s trace space), the badge art (baked per icon and colour, since a tint would colour the icon too) and the flat draw. `OverlayManager` holds the store, `OverlayMirror._queued_strikes` lifts it.
- **Two rules extracted so the board and the panel cannot disagree**: `AttackAction.same_volley` (the panel's fold) and `AttackAction.group_icon` (its volley icon).
- **Four layers**: `QUEUED_FOOTPRINT` (FILL, -4), `QUEUED_STRIKES` (LINE, 11; beam set `"strike"` = the mark's width with the squad lines' dash), `QUEUED_STRIKES_FOCUS` (LINE, 14) and `QUEUED_BADGES` (BILLBOARD, 15, `"face": "camera"` -- FIXED_Y would squash the disc). The line layers carry the SHAFTS; the POINTER rides its badge since #1253 (below). Each mark's colour rides its vertex tint, which is why the pointer is the see-through cone: the solid one reads only the baked shade.
- **`BoardOverlays.FOCUS_RENDER_PRIORITY` is a band above the readout's**, used only by an `on_top` marker -- a badge, its pointer with it (`no_depth_test`, and a fifth cone file, `reach_cone_on_top.gdshader`). It is not a `LAYERS` sort, so every law keeping a layer under the units still stands; its own law keeps it above the readout. The focused SHAFT stays depth-tested at 14 -- a beam drawn over the world would need a second `sight_beam` file.
- **A mark retires at its own blow** (`volley_struck` -> `retire_strike`), and the pass RE-DERIVES the marks off the plan it plays: `execute_orders` resolves afresh, so the hits that strike are its objects and not the preview's. Matching the preview's by identity found nothing; a mutant pins the re-derive.
- **The hovered unit is held by instance ID**, the squad count's precedent: the shared-board suite freed a hovered unit under a typed slot, and the next redraw died on it (#149's shape).
- Knobs, Game tab -> Markup -> *Queued attacks*: badge size, lane, pointer length, badge ground. The line borrows the reach mark's width and the squad lines' dash.

### Declared limits

- At rest a tight north-south melee still hides most of a badge behind the bodies and their bars; hover is the answer, by ruling.
- The focused shaft is depth-tested (above).
- A mark's height is read off the board when the plan is drawn, so turning `MARK_HEIGHT` moves standing marks at the next plan change.
- During a battle zoom the marks of fights not yet played stay on the board beneath the stage.
- The flat view draws the same marks, under the units and without the over-everything lift (#292, declared).
- An area COUNTER's line points at its first victim.

## The hovered unit's own marks on top, and the hovered unit flashes ([#1251](https://github.com/Phaazoid/Godoiosis/issues/1251), BUILT 2026-10-07)

Two asks from the dev's play-check of #1247, and a finding the second one turned up.

### Rulings

- **Inside the lifted band, the hovered unit's OWN attacks sit over the ones aimed at it.** His report: hovering an enemy who was both attacked and countering left the counter behind the attack on him. #1247's hover lifted both ends into one band, where two badges at one priority sort by camera distance.
- **The hovered unit FLASHES WHITE, at full alpha, on its body or on the ghost standing in for it** -- any hovered unit, marks or not. Two preview rounds: the first offered a steady highlight and warm, white and side-coloured breathes; his answer was *"None of these pop enough. I want it a white flash, but a bit steadier, and more white/bright."* He took W1: 2.4x white, 0.4 s up, held at white 0.4 s, 0.4 s down. #1253 moved the hold to the other end (below).
- **Every bright tint reaches the 3D view**, not only the new flash (below).

### The finding: the 3D view clamped every tint at 1.0

The first round's flashes barely moved because they could not: the engine sprite carries its tint as a vertex colour, which cannot go past 1.0. Measured on a real sprite, 2.2x rendered pixel-identical to 1.0x, while 0.5x darkened normally. So every cue that BRIGHTENS a unit -- the pin flash (2.2x, which #1069 had just turned from a dark dip into a white snap), the aim-target pulse (1.6x), the queue-row highlight (1.4x) and its ghost twin -- showed in the flat view and drew nothing in the shipped one. Fixed for all of them at once: `UnitSprite3D.set_tint` keeps what the vertex colour can hold and hands the rest to the #358 status material, which applies it the way the flat view does (`presentation-effects.md` -> *A unit WEARS its element state*). The three older cues therefore appear in 3D for the first time at values tuned while they were invisible; each has a Game-tab row.

### How it is built

- **A focus RANK, not a flag**: `StrikeMarks2D.focus_rank` answers 2 for the hovered unit's own mark, 1 for one aimed at it, 0 otherwise. `BoardOverlays`' `on_top` is a TIER drawn at `focus_priority(tier)` (64, 65), carried by the badge and so by its pointer. #1251 gave the own tier its own LINE layer, `QUEUED_STRIKES_OWN`, because a layer's cones were one mesh with one priority; #1253 retired it once the pointers moved onto the badges. The shafts of both tiers share `QUEUED_STRIKES_FOCUS` at sort 14 and stay depth-tested, as #1247 declared. The flat view draws by rank, 0 then 1 then 2.
- **One precedence ladder on a unit's sprite**, `UnitVisuals.sync_flashes`, strongest first: a one-shot alarm (the refusal flash), the aim pulse, the hover flash, the pin flash, the steady row highlight. A hovered pinned enemy shows the hover flash, and the pin comes back when the pointer leaves. The ghost's twin is `OverlayManager.set_projected_unit_flashing`, resting at full alpha.
- **A RECONCILE, not an event**: `HoverPresenter._sync_hover_flash` asks every frame which unit is under the pointer and tells both doors, ghost and body. Measured while building: an ordinary hover REBUILDS the ghosts, so a flash started on hover alone died with the old node. Never while the board is not the player's (an AI turn, playback, a menu up).
- **`OverlayManager.projected_highlight()`** derives the ghost's row highlight from `UnitVisuals.HIGHLIGHT_MODULATE`, which retired the `PROJECTED_HIGHLIGHT` const that duplicated it.
- Knobs, Game tab -> Markup -> *Unit highlights*: the hover flash's brightness, ramp, hold and rest (#1253); the aim target pulse; the queue row highlight. The look-dev scene's selection tint reads the row highlight too, through `set_tint`.

### Declared limits

- The hover flash runs while you aim, on every unit but the targets, whose aim pulse outranks it (the dev's "any hovered unit").
- The aim pulse and row highlight pick up a turned knob at the next aim or row hover; the flashes rebuild at once.

## A queued attack's pointer rides its badge, and the hover flash rests ([#1253](https://github.com/Phaazoid/Godoiosis/issues/1253), BUILT 2026-10-07)

Two notes from the dev's play-check of #1251.

### Rulings

- **The arrow is one with its circle.** His report: at rest, a near attack's badge drew in front of the counter badge behind it while its arrow hid behind that same counter badge; hovering the unit brought the arrow forward. *"The arrow should always be one with the circle."*
- **The hover flash rests at normal rather than holding at white** (*"inverse the timing on how long it is glowing vs normal"*). W1 sat at white and went straight back up, so a hovered unit read as a white shape that sometimes dimmed. It now ramps up, touches white, ramps down and rests at its own colour.

### Why it split

At rest every pointer drew at the strike line layer's priority (11) and every badge at 15. A see-through draw sorts by priority before depth and neither writes depth, so EVERY badge painted over EVERY arrow, a far badge over a near arrow. Hover lifted both into one band, which is why hovering hid the bug. Inside a band a layer's cones were still one mesh sorted as one object, so two marks of one tier could split too.

### How it is built

- **A badge carries its pointer**: a billboard marker may hold `"pointer"` and `BoardOverlays._apply_pointer` hangs the see-through cone ON the badge's sprite, at the sprite's own render priority and depth test (the on-top cone file when lifted), sorting at the sprite's own point (`sorting_use_aabb_center` off) a `POINTER_SORT_NUDGE` UNDER it. Back-to-front then keeps each pair together, nearer pair over farther, at every tier. Under rather than over because the flat view draws a pointer before its badge. `BoardOverlays.pointer_of` answers which node it is.
- **The cone knobs reach it**: shading and facets re-hang every pointer from its marker (`_reapply_pointers`, from `_rebuild_cones`), intensity restyles its material.
- **Retired**: `QUEUED_STRIKES_OWN` and the strike line layers' `cone_alpha` / `on_top`, so `_cone_for` lost its on-top branch. The flat view needed nothing: it already draws each entry's pointer and badge together.
- **`Pulse.start` gained `rest`**, time held at the base, the twin of `hold` (`in_step_with` counts it in the cycle). The hover flash's hold is 0 and its rest 0.4 s; both are Game-tab rows.
- Measured in a real window on his 22:03 board, at his camera: `main` hides the front arrow behind the counter badge, the branch draws it whole.

### Declared limits

- At range a mark's dashed SHAFT still draws under every badge: a long line spans many depths and cannot sort with one badge.
- Two badges within `POINTER_SORT_NUDGE` of one camera depth could interleave their pairs; they would be side by side.

## A finished unit wears a tick ([#1776](https://github.com/Phaazoid/Godoiosis/issues/1776), BUILT 2026-12-28)

Nothing on the board said which of your units were done for the turn. The dev, from eight mocks in the
running game: *"let's add the check marks for finished units. I think the check marks are a little ugly,
but they're perfect for a stand in."* So the picture is a stand-in (`FinishedIcon.png`), nobody is
greyed, and an order that is only planned wears nothing.

- **Who wears it is DERIVED, never stored**: `game.finished_units()`, every standing unit of the active
  faction whose squad has spent its turn (`Squad.has_acted`). Nobody on an AI faction's turn, so an enemy
  squad never does.
- **It is the crown's kind of mark** (`OverlayIcon.IconType.FINISHED`), drawn by both views. In 3D it
  stands on the unit's head and lifts over its health readout as the crown does, and on a leader wearing
  both it stands above the crown. Hovering or selecting another squad does not touch it.
- **It is down while a pass plays**, as the crown is, so none hangs over a fight.
- **It is redrawn from `game.refresh_end_turn_button()`**, which already runs wherever a turn is spent,
  handed over or loaded: the button's flash and the ticks are one fact. Four more moments needed a call of
  their own: a pass starting, a pass that lost its whole squad, a unit going down (before the sweep that
  ejects it), and a turn start that ends the mission or skips a faction.
- `RescueAction`, `SquadManager.settle_downed` and `eject` write `has_acted` and redraw nothing. All
  three run inside a pass, whose end redraws the ticks (or in a turn start, which does too).

Unlike the outline every unit wears (`docs/design/presentation-effects.md` → *Every unit wears a pale
outline, with a dark band climbing it*), this one is about whose turn is spent.

## A VIP wears one mark, in one gold ([#1456](https://github.com/Phaazoid/Godoiosis/issues/1456), BUILT 2026-10-24)

A roster VIP is forced into the force (see `docs/design/missions.md` → *The pre-mission draw*), so the pre-mission screen has to say who they are at a glance (dev: *"We need to show in the pre mission display very clearly if a unit is a VIP"*). Every mark was picked from drawn mocks, and the dev shipped all of them:

- **The card**: a gold frame band (`QueueStyle.vip_section_box`), a star seal on the aura ring's top-left shoulder, and a **VIP** pill on the name line (dev: *"instead of MUST SURVIVE, we simply put VIP"*).
- **The deploy toggle**: a disabled gold **✓ Required**, its tooltip the phase's refusal.
- **The Deployed force strip**: a gold ring with a star on its shoulder, and the name in gold.
- **The contract and the HUD**: the Protect row in `FRAME_VIP_TEXT`, with the star in the row's own left margin so its text (which the Play API prints) is unchanged.

**VIPs take the first slots**, of the card grid and the strip, through every toggle and Reset order (dev: *"VIP units should auto lock to the first slots"*).

**One meaning, one colour, in both palettes**, `EMPHASIS_TEXT`'s argument. Gold stays on slate (dev: *"Definitely keep gold on Slate, it looks good"*). On parchment the adapted ochre read as one more brown and the plain gold sat too close to the cream; blue and purple were drawn too, and the dev picked **slate's gold with a black outline**. `VIP_OUTLINE` is that outline, fully transparent on slate, so one piece of drawing code serves both palettes and slate draws exactly the gold it was shown. Text takes the font's own outline (`outline_size` + `font_outline_color`). A band's outline is drawn beside it by `VipStar.draw_band_outline`, because the band itself must stay the `StyleBoxFlat` border every reader of the card's chrome already reads; the card frame's outline is drawn on its INNER edge only, since the outer edge sits on the dark frame in both palettes.

**The pill rides the name line, never a row of its own**: a row of its own grew a VIP's card past its neighbours once a job picker sat under it (`test_a_vip_card_is_as_tall_as_its_neighbours`).

**The contrast walker learned two things** (`tests/support/palette_contrast.gd`): an outlined glyph is read against its outline, and a disabled button in the one state it draws, its disabled ink over its disabled box. Without the second, the Required toggle's gold was never measured at all.
