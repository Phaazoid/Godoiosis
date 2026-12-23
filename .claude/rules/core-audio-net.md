---
paths:
  - "**/Classes/core/**"
  - "**/Classes/audio/**"
  - "**/Classes/net/**"
  - "**/Classes/telemetry/**"
  - "**/project.godot"
  - "**/tests/core/**"
  - "**/tests/audio/**"
  - "**/tests/net/**"
  - "**/tests/telemetry/**"
---
# Core vocabulary, audio, network, telemetry

Long version: [`docs/architecture/core.md`](../../docs/architecture/core.md), [`docs/architecture/audio.md`](../../docs/architecture/audio.md), [`docs/architecture/net-and-telemetry.md`](../../docs/architecture/net-and-telemetry.md). Read the section an entry points at before editing that code.

- **Registries:** `Classes/core/Stats.gd` (`STAT_DEFAULTS` is the canonical stat list; missing keys read defaults, never 0; also `SCALING_STATS`, `BLEND_TOTAL`, `blend_text`), the content catalogs (`WeaponCatalog`, `ArmorCatalog`, `UnitCatalog`, `JobCatalog`, …), and `Abilities`. **Catalogs load through `ResourceCatalog`, which wraps `ResourceDir`**; never hand-roll a folder loop. `JobCatalog`, `ReactionCatalog` and `TerrainReactionCatalog` are cached per session, so a runtime writer must call `refresh()`. Game content lists → a domain-named registry; single-system config stays local. → `docs/architecture/core.md` → *Registries*
- `core/` — cross-cutting vocabulary: `Stats`, `GridUtils`, `UiLayers`, `ResourceDir`, `ResourceCatalog`, and:
  - **`Glossary`**, the ONE term registry; its numbers and interaction lines are derived from the code, never hand-written.
  - **`Pacing`**, the one table of playback pauses; `beat()` is THE pause point and `_apply_time_scale` the one writer of `Engine.time_scale`. **Its headless escape is a safety property**: every playback escape asks `Pacing.unwatched()`, and no test asserts what a value is.
  - **`PlayerSettings`**, the ONE store for a person's preferences (`DEFS`, `user://settings.cfg`). **A headless process honours nobody's preferences.** Its four row kinds are derived from the table, each typed façade REFUSES the other kinds' rows, and a row at its default is never stored. `DEFS` rows stay FLAT (`min`/`max`/`step`), never nested dicts. A settings choice row is a strip of toggle Buttons, **never an `OptionButton`**.
  - **`Controls`**, the ONE binding registry, law-tested against the live Input Map both ways.

  → `docs/architecture/core.md`
- `audio/` — **the only place a sound is played.** `AudioDirector` owns no rule (it consumes `volley_struck` and reads `AttackData.sound`) and is `PROCESS_MODE_ALWAYS`, because a DISABLED parent stops a stream. **`MusicDirector` is a sibling, never an extension:** a per-frame RECONCILE that picks the track by **whose side the active faction is on, never who is in control**, with one player per track, never a pool. A looping MP3 needs `loop=true` in its `.import`. → `docs/architecture/audio.md`
- `net/` — the only outbound-network code. **`Uploader` is the one pipe for what the game SENDS**, and a subclass's `_ready` must call `super()`; `VersionCheck` is a deliberately separate GET sharing only `ENDPOINT`, with its own headless guard. **`is_configured()` refuses a headless run outright**, a safety property: `ENDPOINT` is a live Worker. A `MultipartForm` body must be a `PackedByteArray`. The server half is `tools/intake-worker/`. → `docs/architecture/net-and-telemetry.md` → *The net/ folder*
- `telemetry/` — the playtest record (#53; canon [`docs/design/playtest-telemetry.md`](../../docs/design/playtest-telemetry.md), read it before touching a recorder, metric, replay or the intake). **An unsealed run file IS the quit record.** **A new question must be a query, never a new build:** the dev's play is FLAGGED, not dropped; the one refusal is defined in #851, and a `CRASHED` run is never refused. **An id written down for a later process must be a stable VALUE, never a runtime handle.** → `docs/architecture/net-and-telemetry.md` → *The telemetry/ folder*

## Sharp edges

- **A LEGACY `device` ON AN INPUT BINDING IS REWRITTEN AT EVERY LOAD.** 4.7 migrates key 0 → 16 and mouse 0 → 32, and `device` gates matching. Normalize by round-tripping through `ProjectSettings.save()`, never by hand.
