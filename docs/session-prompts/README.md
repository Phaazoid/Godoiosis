# Session prompts — the post-grill build-out (v2, 2026-07-07)

Copy-paste prompts for fresh Claude sessions, each **actionable cold**: a new session auto-loads only `CLAUDE.md` + memory, so every prompt names what to read first. Launch sessions from `C:\Iosis` (the junction — relaunching from the repo root orphans memory).

**v1 (prompts 1–4) is DONE** — test harness, elemental v1, Will/downed lifecycle, GitHub migration all landed. The files stay as history.

**v2 is the coding build-out of the 2026-07-04→06 grill decisions** (jobs · CON+bands · weapon parts · limb-slot maims · AI Crisis stances · transmutation doctrine · audit A1–A8). All design is **canon in `docs/design/`** — these sessions *implement*, they do not redesign. **Co-dev ratification COMPLETE 2026-07-14, zero vetoes — the spine is cleared to build** (verdict records: [co-dev-agenda-2026-07-11.md](../design/co-dev-agenda-2026-07-11.md); note the 2026-07-11 amendments already swept into prompts 6/12: 0-damage floor replaced min-1 chip). Tracked context: [grill-queue.md](../design/grill-queue.md) → Done.

## Ground rules for the driving model (Sonnet-ready)

Every prompt embeds these, but they bear stating once:

1. **Docs are canon.** If code and a design doc disagree, the doc wins. If the doc is *silent*, STOP and ask the user — never invent design. Parked topics (between-battle recovery, temperament, LDR budget numbers, content/naming passes) are **off-limits**: leave a `TODO` pointing at [grill-queue.md](../design/grill-queue.md) and move on.
2. **The collaboration contract is absolute — and it lives in CLAUDE.md, not here.** Read that section; this file no longer restates it. **It changed on 2026-08-05**: Claude writes gameplay code directly, plans first for a new feature or an invasive core-gameplay change, and posts a writeup for small bugfixes. The hand-typed-walkthrough rules these prompts were written under are retired. **The `(user types)` marker in each prompt's header is therefore stale** — read it as a size/scope signal only.
3. **All doc numbers are placeholders.** Implement each as a named constant with a terse `# playtest-tunable` comment. Terse comments generally — no walkthrough prose in source.
4. **Laws:** #1 no randomness in combat · #2 the queue never lies (every new outcome must be previewed) · #3 AI uses the player's API. Read `.claude/rules/gdscript.md` and `content.md` before touching enums or `.tres` (append-only, data-migration trap).
5. **Tests:** every session adds gdUnit4 coverage under `tests/`. Read `tests/README.md` first — explicit types (no `:=` on `auto_free`/spawn helpers), never instantiate full UI scenes headless. If Godot isn't on PATH in the session's environment, hand the run back to the user.
6. **Wrap-up:** update the area's file in `.claude/rules/` if the session added a subsystem, note follow-ups as GitHub issues (existing label scheme), commit.

## The dependency spine

```
5 drift sweep ──────────────┐ (independent, mostly Claude-direct)
6 CON + bands + dmg floor ──┴─→ 7 limb slots + effective-stat spine + MOV
                                   │
        ┌──────────────────────────┼───────────────────────┐
        8 AI Crisis stances        9 jobs data model        11 transmutation doctrine (#30)
        (anytime after 6)          │                        (needs 7's aura-tax hook only)
                                   ├─→ 10 weapon parts
                                   └─→ 12 ability chassis ─→ 13 training goals
```

**Default serial order (single typist): ~~5~~ (done) → 6 → 7 → 8 → 9 → 10 → 11 → 12 → 13.**
Legal swap: 11 may jump ahead of 9 any time after 7 — it advances [#30](https://github.com/Phaazoid/Godoiosis/issues/30), the open P1 issue. 8 is a small palate-cleanser; slot it wherever a short session fits.

| # | Prompt | Size | Issue | Builds |
|---|--------|------|-------|--------|
| 5 | ~~[drift sweep](5-drift-sweep.md)~~ | ✅ DONE 2026-07-07 | — | Executed by Fable 5 in-session: AIR ruled canonical (wind = attack names only), SPD ghost swept (fixture; `.tres` were already clean), stale claims fixed across 12 docs — see [grill-queue.md](../design/grill-queue.md) Drift fixes |
| 6 | [CON + stat bands](6-con-and-stat-bands.md) | M | [#55](https://github.com/Phaazoid/Godoiosis/issues/55) | CON stat, 0-damage floor, CON→MHP & PER→LDR bands, Weight readout, DEF×CON seam |
| 7 | [limb slots + effective stats](7-limb-slots-and-effective-stats.md) | L | [#56](https://github.com/Phaazoid/Godoiosis/issues/56) | the effective-stat pipeline, 4-slot limb model, maim rotation, verb locks, MOV derivation, aura limb tax |
| 8 | [AI Crisis stances + preview](8-ai-crisis-and-preview.md) | S | [#57](https://github.com/Phaazoid/Godoiosis/issues/57) | per-archetype Crisis stances, CRISIS lethality preview, AI deprioritizes downed |
| 9 | [jobs data model](9-jobs-data-model.md) | L | [#58](https://github.com/Phaazoid/Godoiosis/issues/58) | JobData/JobCatalog, certification + slots, ceilings, job MOV base, dev-editor + enemy jobs |
| 10 | [weapon parts](10-weapon-parts.md) | L | [#59](https://github.com/Phaazoid/Godoiosis/issues/59) | WeaponModData, 3-space fitting, proficiency stub, prototypes, module Weight |
| 11 | [transmutation doctrine catch-up](11-transmutation-doctrine.md) | L | [#60](https://github.com/Phaazoid/Godoiosis/issues/60) | affinity set, two-knob rune sizes, temper/leeway/strain, fizzle preview (A7) — the #30 lane |
| 12 | [ability chassis](12-ability-chassis.md) | L | [#61](https://github.com/Phaazoid/Godoiosis/issues/61) | taxonomy, live-kit computation, seed abilities, reactions-as-policies |
| 13 | [training goals](13-training-goals.md) | M | [#62](https://github.com/Phaazoid/Godoiosis/issues/62) | the anti-grind learning machinery growing proficiency + job abilities |

Each spine issue carries native **blocked-by** edges mirroring the dependency diagram above (wired 2026-07-14); close each as its session commits.

## What is deliberately NOT here

- **Between-battle recovery, temperament, affinity expansion, LDR budget, story canon conflicts** — parked grills ([grill-queue.md](../design/grill-queue.md)); no code until grilled. *(The **materia pass** left this list 2026-08-29 — it is grilled, canon is [alchemy-kit.md](../design/alchemy-kit.md) → *Materia*, and it has build tickets: [#694](https://github.com/Phaazoid/Godoiosis/issues/694)/[#695](https://github.com/Phaazoid/Godoiosis/issues/695)/[#696](https://github.com/Phaazoid/Godoiosis/issues/696)/[#697](https://github.com/Phaazoid/Godoiosis/issues/697). The **exotic reagent gate** is the one piece still ungrilled, [#698](https://github.com/Phaazoid/Godoiosis/issues/698).)*
- **Campaign store (A8)** — a named persistence seam, not a build item; it lands with campaign save/load.
- **BREAK banner / visual-clarity work** — ~~rides umbrella [#44](https://github.com/Phaazoid/Godoiosis/issues/44)~~ **dead 2026-08-09: the BREAK doctrine was repealed before the banner was ever built** ([resolution-pipeline.md](../design/resolution-pipeline.md) repeal record); the previewed-fizzle substrate the prompts built serves Law #2 directly.
- **Milestone-A demo blockers that predate the grills** — Balanced archetype, Play-API AI integration (#29 leftovers). Interleave these by taste; 8 covers the AI-ignores-downed piece. *(The #50 fire/ice feel-test passed 2026-07-08 — cleared. **Win/loss detection cleared 2026-07-28** — [#96](https://github.com/Phaazoid/Godoiosis/issues/96) in full (loop, mission select, capture, extraction), canon in [missions.md](../design/missions.md); lose conditions are [#101](https://github.com/Phaazoid/Godoiosis/issues/101).)*
- **Play-API parity catch-up (#46)** — deliberately AFTER the spine: one "prompt 14" pass (terrain states, Will/Rally/Crisis, carving commands, frame persistence, inspect parity + whatever 6–13 added), then the Play API becomes the verification lane for the new systems. Status + gap list: the 2026-07-08 comment on [#46](https://github.com/Phaazoid/Godoiosis/issues/46).

## Environment note (unchanged from v1)

In at least one dev environment **Godot is not on PATH** (only git). A session needing an engine run (tests, import) must be launched where Godot is available, or hand that step to the dev.
