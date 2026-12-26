---
paths:
  - "**/Classes/dev/**"
  - "**/Classes/presentation/**"
  - "**/Classes/core/PlayerSettings.gd"
  - "**/*.gdshader"
  - "**/*.gdshaderinc"
  - "**/Resources/*Looks/**"
---
# Which knob a tuning value gets

Long version: [`docs/workflow.md`](../../docs/workflow.md). Read the section an entry points at before editing that code.

The rule itself (a value that is a matter of taste gets a knob, not a guess) is in `CLAUDE.md`. Which knob depends on **who may disagree about the value**:

  - **one board vs another:** a **Look** knob (`LookKnobs`). Every Look knob joins presets.
  - **nobody, ever:** a **`GameKnobs`** row, written back into the declaration that authors it. `GameKnobs` is dev-only: shipping code never reads it.
  - **one tile vs another:** an **`ObjectKnobs.FIELDS`** row (a TileSet custom-data column); the Tiles page also draws the globals those rows fall back to (#902).
  - **one weather vs another:** its `WeatherLook`/`WeatherRules` file, on the Weather page (#1260); a wind strength's `WindLook`/`WindRules` likewise (#1660).
  - **the air and its gases** (the air's baseline, one gas vs another, a paired state's stat change): their rules files (`AtmosphereRules`, `GasRules`, `StateRules`), and a film gas's `GasLook` (#1460), on the Air & gas page (#1534). The baseline is game-wide, but it lives beside the gases' air, the same shape. → `docs/architecture/dev-tools.md` → *The Air & gas page*
  - **one authored attack vs another,** for an effect that attack plays: a shared **`EffectLook`** (#900), partial, falling through to the `GameKnobs` row. Only an effect's LOOK goes here, never its RULE, and an effect that outlives its attack (a burning tile) belongs to the ground.
  - **anyone (the player):** a **`PlayerSettings`** row (#394). *By degree*, a `PlayerSettings.Scale` multiplier over the dev's value, so no slider is ever inert. *On the same axis*, the value moves to `PlayerSettings`. *Between authored sets*, a palette (only a ROLE colour needs re-authoring per palette, #685).

  Never put a game-wide value in Look. **A knob may only name a property that is authored and READ**: anything the game writes back per frame gives a slider that silently reverts (`tests/dev/test_moods_tool.gd`). An `@export` is still right for a value tuned in the editor rather than in play. → `docs/workflow.md` → *Aesthetic tuning values get a knob, not a guess*; `docs/design/presentation-effects.md` → *Where a presentation value is authored*
