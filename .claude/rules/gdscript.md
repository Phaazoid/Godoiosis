---
paths:
  - "**/*.gd"
---
# Godot and GDScript traps, for any script

Long version: [`docs/sharp-edges.md`](../../docs/sharp-edges.md). Read the section an entry points at before editing that code.

Most scripts are reached by `class_name` (global), so folders are for humans navigating. `game.gd` stays at the repo root (entry coordinator). Each folder's long version → `docs/architecture/` (see its README).

## Sharp edges

- **`get_tree().paused` breaks every click in this project, because the game lives in a SubViewport.** Freeze `game.process_mode = PROCESS_MODE_DISABLED` instead (`ModalLock`).
- **`await RenderingServer.frame_post_draw` never resumes in a headless run.** Code awaiting it needs a `DisplayServer.get_name() == "headless"` escape (`BugReporter.capture_frame`).
- **A bare `[]` literal passed to a typed `Array[T]` parameter through an untyped (Variant) call fails at RUNTIME, not parse time.** Use a typed local (`OverlayManager.clear_target_pulse`) or a no-argument wrapper on the typed side (`game.clear_selection_icons()`). → `docs/architecture/board.md` → *game.gd*
- **`load()` serves the resource CACHE.** A runtime save must do all four: **write through to the object that owns the path** (#589; that object is what every holder still references), **claim the path** (`take_over_path`), **preserve its uids** (#481), and **keep its `[sub_resource]` ids** (#1343: the saver draws a missing id from a generator seeded by the save PATH, so one new reference renumbered the file; `DevWidgets.carry_sub_ids`). `DevWidgets.save_over` does all four; a new save route must not do fewer. An ext_resource uid follows the `path=`, never the line's `id=` (#996).
- **`DirAccess.get_files()` on `res://` returns PACKED names in an exported build** (`Foo.tres.remap`, `Mage.png.import`). **Every folder scan goes through `ResourceDir`**; never re-derive a listing beside it. Only `tests/export/test_export_smoke.gd` (a real pack, launched from OUTSIDE the project dir, or `res://` silently mounts the source tree) can see this class. Ask `ResourceLoader.exists`, never `FileAccess.file_exists`, about a packed resource. When a new ADDON lands, decide whether the running game needs it (`exclude_filter`).
- **AN INSTANCE OVERRIDE IN A PARENT SCENE SHADOWS THE VALUE EVERYONE EDITS (#403).** A value with a scene default: ask *which* file the running game reads. `clampi(v, lo, hi)` answers with the bound it tests LAST when `hi < lo`.
- **A `Packed*Array` IS A VALUE TYPE.** Appending to one reached through a Dictionary changes a copy. Use `Array[String]` for anything handed out for appending, and assert on `.size()` of a TYPED local, because `assert_array()` on the Variant chain reads it empty.
- **`set_process(false)` IN `_init` DOES NOT SURVIVE ENTERING THE TREE**, so `_process` ticks once anyway. `_process` hands `texture` back only if it BORROWED it, and a pooled ghost writes through `show_still()`. Ask `VisualInstance3D.get_base()` whether it is drawn.
- **A CHANNEL POLLED BELOW A GATE NEEDS A DOOR ON EVERY PATH THAT ENDS THE GATE**, and the obvious door can early-return. Enumerate the paths that clear the gate, not the ones that clear the channel.
- **A LATCH MAKES EVERY CHOICE BEHIND IT UNOBSERVABLE.** Ask what state exists at the instant the latched value is computed. Test the property the latch really has, and declare (don't delete) a choice that is correct but unobservable.
- **ONE SPELLING CAN STILL BE TWO BASES.** A shared formula fed from two different bases agrees with itself and is still wrong. When the bases can differ, pass the composed FACT, not the recipe.
- Godot ternary exists (`x if cond else y`); typed dictionaries (`Dictionary[String, int]`) are used throughout — keep chains typed end-to-end.
- **Retyping a persisted `@export` field from String to an enum is a *data* migration, not just a code change.** Godot silently drops type-mismatched values on load and strips them on resave. Migrate every saved `.tres` from git HEAD. This is the retyping trap.
- **Dev tools = separate OS window; the game is wrapped in a SubViewport.** `Battle3D.tscn` is the main scene and hosts `Main.tscn` at `/root/Battle3D/Main`: **never put an absolute `/root/...` path anywhere in the game subtree.** `Main` → `GameContainer` → `GameView` (SubViewport) → `Game`; `DevOverlay` is a sibling `Window`, a real OS window because project `embed_subwindows` is OFF, while `GameView` embeds. Gotchas, already handled, **do not undo**:
  1. SubViewports default to LINEAR filtering; `game._ready` sets the viewport default to Nearest.
  2. Embedded popups don't dismiss on outside-click, which is why the action menu is Control-based and a settings choice row is never an `OptionButton`.
  3. The UI lays out in a fixed 1280x720 design space stretched to the window (`GameSurface`). An authored pixel is a design unit; `get_viewport_rect()` inside the game is the design space, while `GameView.size` is physical. A Control's screen position is `get_final_transform() * get_global_transform_with_canvas()`, never `get_screen_transform()`. Never hardcode pixel POSITIONS.
  4. Any new subwindow UI inherits these quirks, so prefer Control-based menus.
