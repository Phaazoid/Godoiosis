---
paths:
  - "**/tests/**"
---
# Writing and running tests

Long version: [`tests/README.md`](../../tests/README.md). Read the section an entry points at before editing that code.

## Sharp edges

- **Missions talk now (#182) — a test fixture that boots one through `begin_mission` must hang up.** End with `DialogFixtures.end_all_dialog(self)`, and call `scenario_director.disarm()` in `before_test` when the suite synthesizes clicks.
- **gdUnit4's `Total execution time` line is not wall clock.** Trust `run_tests.ps1`'s own `Elapsed` line. If a run is slow, try an `--import` pass first; the cause is unconfirmed.
- **gdUnit4's `await_millis` HANGS THE WHOLE RUN if the tree is paused.** Count frames on `process_frame` instead. A failing case also aborts the rest of its suite.
- **A POST-PHASE ASSERTION IS WORTHLESS WHEN A LATER PHASE TIDIES UP REGARDLESS.** Drive the phase that owns the property, alone.

## Known debt

- **[#93](https://github.com/Phaazoid/Godoiosis/issues/93): the engine can segfault on SHUTDOWN after a clean pass.** It is a gdUnit4 teardown bug, not ours, and no test result is affected; `run_tests.ps1` reports gdUnit4's own verdict. Write-up in `tests/README.md`.
