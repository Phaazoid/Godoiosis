---
paths:
  - "**/Resources/**"
  - "**/Scenarios/**"
  - "**/*.tres"
  - "**/Classes/core/ContentRepair.gd"
  - "**/Classes/core/ForeignResource.gd"
  - "**/Classes/core/ResourceCatalog.gd"
---
# Authored content: resources and boards

Long version: [`docs/workflow.md`](../../docs/workflow.md). Read the section an entry points at before editing that code.

- **Content that lost a reference loads DEGRADED rather than refusing (#608).** The dev tools live inside the game; his words: *"I can't go in and author the fix myself in dev mode."* A dangling `ext_resource` is a hard PARSE error, so **`ContentRepair.load_tolerant` is the ONE answer**: it strips the dangling reference, loads the repaired text and `take_over_path`s back to the real file, children first, HOLDING each repaired child across the parent's retry. It refuses a missing SCRIPT (a code fault). It is wired at `ScenarioManager.load_scenario` (and its headless twin `BoardBuilder.load_scenario`, #1365), `ResourceCatalog`, `RosterCatalog.resolve`, `Campaign.resolve` (#1730: an interlude is a reference), `SubstanceCatalog` and `ReplayRun.load_run`; ordinary runtime `load()` stays strict. For the diagnosis only, ask `ContentRepair.missing_references(path)`, which reports what a file *references* and cannot load. `DevWidgets.save_over` refuses to save a degraded resource while the gap is open. → `docs/workflow.md` → *Content that lost a reference loads degraded*
- **A file from OUTSIDE the project is READ before Godot may load it (#1555)**: the text loader runs code while it parses. **`ForeignResource.refusal(path)` is the one answer** (fail closed; anything but a plain `res://` path is foreign), asked by `ContentRepair.load_tolerant`, `ScenarioManager.load_slot` and `LookKnobs.resolve`. A new door that loads a path from a player, a run or a board asks it too; re-check it after a Godot upgrade. → `docs/architecture/core.md` → *ForeignResource*

## Sharp edges

- `.tres` files omit properties at default values — an "empty-looking" resource may just be unsaved-at-defaults.
