---
paths:
  - "**/Classes/ui/**"
  - "**/Classes/dev/**"
  - "**/Scenes/**/*.tscn"
  - "**/tests/ui/**"
---
# UI: cards, the modal lock, layout traps

Long version: [`docs/architecture/ui.md`](../../docs/architecture/ui.md). Read the section an entry points at before editing that code.

- **`ModalLock` (`ui/`) is the whole input lock. It freezes the GAME SUBTREE (`game.process_mode = PROCESS_MODE_DISABLED`) and must never go back to `get_tree().paused`**: a paused tree severs the click path into the SubViewport (see Sharp edges). It is claimed only from `ModalCard._build_chrome`, gated on `claims_modal_lock` (`MissionSelectScreen` and `PreMissionScreen` deliberately opt out). The lock is DERIVED from membership of the `modal` group, which makes hand-offs gapless, and it pauses Dialogic too. **Anything under Game that must outlive the freeze sets `PROCESS_MODE_ALWAYS`**: the locking cards, `BugReporter` and `ReportUploader` (an in-flight upload would otherwise never finish). **Dev keys live in `DevController`, which is ALWAYS; a dev key added back to `game.gd._input` dies whenever a modal is up.** → `docs/architecture/ui.md` → *ModalLock*
- **`ModalCard` (`ui/`) is the one scaffold for every full-screen surface over the board.** Every card takes the Game node and mounts on `card_layer`. `MissionSelectScreen`'s fully opaque backdrop is load-bearing. **Esc belongs to the card**: its `_on_cancel() -> bool` returns true when it took the key, and the default takes nothing. A card that does not answer SWALLOWS Esc. **A card whose content can grow must bound its own body.** Measure that against the viewport height (the UI's design space is always 1280×720), on the outermost CONTAINER, since a plain Control's minimum is `(0, 0)`. → `docs/architecture/ui.md` → *ModalCard*
- **`UiLayers` (`core/`) is the one declared UI stacking order, with two axes named apart.** The `LAYER_*` constants are `CanvasLayer.layer` values: HUD 0 → dialogue 1 → action menu 20 → cards 100. The rest are `z_index` values *within* a layer. **A `z_index` never crosses a `CanvasLayer`**, for the eye or the mouse. This is the UI axis only; board z stays separate. `tests/law/test_ui_layers_one_axis_each.gd` refuses a mixed write. → `docs/architecture/ui.md` → *UiLayers*
- `ui/` — all player-facing HUD: the ring, the cards, `ui/queue/`, `ui/panels/`. **The info card is asked for by a CLICK, never by hover (#1105; dev: *"Nothing on hover, at all"*)**, and `board/TileReadout` is the ONE tile-facts builder. The pre-mission widgets judge through `Loadout`; a drag never decides for itself. **`RosterScreen` is the base of both gear screens** (`PreMissionScreen`, `CampRosterScreen`): shared gear behaviour goes there, and a `PreMissionCard` with no controller has no mission half. `ItemText` generates gear's mechanical lines; never write mechanics into an item's `description`, which is the dev's flavour. → `docs/architecture/ui.md` → *The ui/ folder*
  **A right-click on a queued attack opens `MatchupCard` (#1629)**, which reads only the plan the queue holds; any right-click closes it first, before every other rung of `game._on_right_click`. **`OutcomeFacts` is the one list of what a hit did**: the row draws its badges, the card its pills. → `docs/architecture/ui.md` → *The matchup card*

## Sharp edges

- **A HUD SURFACE MUST CATCH ITS OWN CLICKS, or the click lands on the board (#929).** A box (or an ancestor up to its full-rect host) is `MOUSE_FILTER_STOP`; the full-rect host stays `IGNORE`; `PASS` falls through exactly like `IGNORE`. `tests/law/test_hud_catches_its_clicks.gd` walks every CanvasLayer and cannot see a surface its fixture never builds.
- **`OptionButton.add_item` auto-selects the first entry**, so a rebuild that re-selects by name **must `select(-1)` before its match loop**. This is load-bearing wherever a dropdown names a write target.
- **A code-built full-screen Control needs `set_anchors_and_offsets_preset`, never `set_anchors_preset`.** Anchors alone leave it at 0x0.
- **A tooltip on a code-built row must be set on EVERY control in it, not the row** (`DevWidgets.apply_tooltip`). A plain `Label` is `MOUSE_FILTER_IGNORE`, so its tooltip is dead unless set to `STOP`; `Control.get_tooltip(point)` cannot see either failure. A reflective editor reads field text from static `property_tips()` and layout from `property_sections()` (functions merged down the chain, never consts); a new `@export` needs a section home.
- UI rule: **scene for static, code for dynamic.** Fixed controls live in `.tscn`; data-shaped UI (editor fields, stat rows) is generated.
- **A plain `Panel` lays out nothing.** It reports 0×0 for children inside containers, so give a plate with children a `PanelContainer` and keep `Panel.new()` for childless rectangles.
- **AN `HFlowContainer`'S MINIMUM WIDTH IS ITS WIDEST CHILD, AND A `Panel` IMPOSES NO CEILING.** Assert against a reference the `.tscn` ANCHORS: a budget that grows with what it measures is no budget.
- **A `clip_text` LABEL DECLARES A MINIMUM WIDTH OF ONE**, so in an HBox or HFlow it draws as a sliver unless it carries `SIZE_EXPAND` or `UiText.fit_width(label, floor, ceiling)`, with the bounds kept at the caller.
- **A surface that rebuilds itself from its own child's signal must DEFER the rebuild**, or it frees the emitting node. Act on a click's RELEASE, never its PRESS, or dragging is impossible. Type-check drag data; `data as Dictionary` is a hard cast that throws. → `docs/architecture/pre-mission.md` → *The pre-mission phase*
- **`get_theme_stylebox()` ANSWERS FOR A CONTROL THAT OVERRIDES NOTHING.** Ask `has_theme_stylebox_override(name)` when the point is that the control brings its own.
