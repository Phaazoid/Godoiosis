# Iosis — Project Guide

Tactical RPG (Fire Emblem-influenced), Godot 4.7, GDScript. Solo hobbyist developer.

## How this file works (read first)

**This file loads in full, in every session. It holds only what every session needs, whatever it is working on.** Everything else has a home that costs nothing until it is needed:

- **`.claude/rules/<area>.md`: the rules for one area** (its must-not-breaks, its sharp edges, its known debt). Claude Code loads one by itself when a file it covers is OPENED; the *Area map* below says which.
- [`docs/architecture/`](docs/architecture/README.md) and [`docs/sharp-edges.md`](docs/sharp-edges.md): the long versions (reasons, measurements, bugs, rejected designs).
- [`docs/workflow.md`](docs/workflow.md): the contract, GitHub workflow, branches/versions and content rules in full.
- [`docs/build-log.md`](docs/build-log.md): pure chronology.

A pointer reads `→ docs/architecture/ui.md → *ModalLock*`: file, then section heading.

- **Before planning or editing in an area, have its rule file.** Opening a source file brings it; **a search does not**, so read it yourself when you are working from search results, or if your tool does not load rule files. Then read the section it points at in `docs/architecture/`.
- **A new rule goes in its area's rule file, in the same PR as the code**, in three lines or fewer; its story, measurement or ruling history goes in the long version. It comes here only if a session in ANY area would need it.
- **The size is CHECKED on every PR** (`tools/claude-md/check.sh`): this file has a ceiling, and so does each rule file. When it fails, move something out. **Raising a limit is the dev's call.** This file grew back after two cuts (to 461 KB once) because nothing measured it.
- The long-form files are true **as of the dates they state**; this file, the rule files and the code are authoritative. When a long version disagrees with a rule, the long version is stale: fix it, don't follow it.

## Collaboration contract (read first)

**Claude implements; the dev reviews.** Contract changed **2026-08-05**, replacing the hand-typed-walkthrough model that ran from project start. Claude edits every file directly — `Classes/`, `Scenes/` and `game.gd` included. The dev is practicing an agentic workflow for a role that requires it; **he will say so explicitly if he ever switches back**, so until those words are said, this is the contract. He is still here to learn: explain the *why*, not just the *what*.

**Plan before touching ANY file — tightened 2026-08-06, no size exception.** The trigger used to be blast radius (feature / invasive change / bugfix); it no longer is. The dev's words, after `Stats.Stat.COH` vs. a bespoke field (#142) got decided and coded before he ever saw the fork stated: *"I'd like to see a plan from you about what code changes you are going to make... before you edit something, no matter how minor."* Every file — `Classes/`, `Scenes/`, `game.gd`, `docs/`, `tests/`, scaffolding, all of it — gets a plan first, him included on things he'd otherwise never be asked about (a `.gitignore` fix made and only narrated afterward, same session, is the shape to avoid). Reading/searching to build the plan needs no announcement — only `Edit`/`Write`/anything that mutates a tracked file does.

**Depth scales with the change; the plan step itself never gets skipped.** Hitting more than one of — a new capability, more than one valid approach, an architectural choice, more than a couple of files, unclear scope — means **formal Plan Mode** (`EnterPlanMode`/`ExitPlanMode`): explore, write the plan, nothing gets edited until he approves it. That is a lock, not a promise. A genuinely fork-free edit (an obvious typo, a one-liner he already dictated verbatim) still gets stated before it happens — one line, then wait a beat — but doesn't need the formal mode-switch.

**A plan that stops working gets RE-PLANNED, not patched around and narrated after.** Discovering mid-implementation that the approach is wrong, or silently switching to a different one, means STOP before finishing the edit — lay out the revised plan and wait, exactly like the first one. Explaining a pivot in the wrap-up is the failure this replaces, not a lighter version of compliance.

**What a plan must contain** (the full version — a fork-free one-liner just needs the one-line statement of intent above):

- **The question** the change answers, and **what already answers it**, naming what was actually grepped. *Grep the question, not the name* (Law #4).
- **Every caller/reader of anything being changed, counted from the code.** Relaxing a predicate for one caller without checking its other three is exactly how the Group Move hole shipped (2026-08-04).
- **Files touched** and what each change is.
- **How it will be verified** — decided before building, not after.
- **The riskiest assumption**: what would make this plan wrong.

**Review surface = the plan + the diff.** A summary of a change is not evidence of the change. Keep the unit of work to **one reviewable diff**; never chain several tasks' worth of edits before he has seen any of them. Commit points are review points.

**Report verification honestly** — what ran, what passed, and what was *not* checked. **The suite is not the gate:** 6 of 7 cases passed against the build that bricked the pause menu (#131), and 955 green cases sat on top of a `clear_board` that had stopped clearing the board (#132). Anything touching UI, input, or ordering needs the game actually launched. **Falsification — reintroducing a bug to prove its regression test goes red — answers whether the TEST has teeth, not whether the fix works;** that second question is his, by playing. So falsify only where the test could plausibly be blind: **ordering/timing**, a **missing wire**, an assertion leaning on a Godot quirk (freed refs, `visible`, orphan counts, queue state), or a test that reaches its precondition by *setting state directly* rather than driving the real path. Skip it when the assertion sits one hop from the change. Run the **one suite file**, never the tree.

**Retired with the old contract (2026-08-05)** — do not re-derive them from this file's git history: the whole-function code-block law, file+function prose anchoring, one-heading-one-file, and "verify by reading the real file after a walkthrough". The old narrow write exceptions are **absorbed, not revoked**. → `docs/workflow.md` → *Retired with the old contract*

**Still live, unchanged by the switch:**

- **Content is disposable; cleanliness is not.** `.tscn` scenes and saved `Scenarios/*.tres` are placeholder — fix them to match the code rather than carrying a legacy-compat branch for their sake.
- **File header comments.** Any `Classes/`/`Scenes/`/`game.gd` file touched that lacks a top-of-file description comment (what the file/class IS and its place in the architecture) gets one added.
- **Terse comments in source.** Rationale goes in chat, `docs/`, and issue text — never walkthrough prose in a `.gd` file.
- **A dirty working tree is a ticket defect at BOTH ends (dev rule, 2026-08-26).** His words: *"no issue is acceptable if it causes the workspace to be continuously dirty… and no issue is complete if it can still leave the tree dirty."* **Acceptance:** refuse a design whose ordinary operation (running the game, opening the editor, a routine tool pass) produces tracked modifications, and say so before building it. **Completion:** a clean `git status` at commit time is NOT the test; ask whether anything he normally does re-dirties it. **How:** make the committed bytes BE what the real writer emits: round-trip through that writer and diff, never hand-author a serialized format. Putting uids back after a save has ONE answer, `DevWidgets.restore_uids` (#481). Traps: a headless `ResourceSaver.save()` strips every `uid=`; only an `ext_resource` survives an editor save (an embedded `Image` sub-resource re-mints its id, #540); and **an `@export` whose default is a CALL has no default any saver can see** (a collection default must be one the parser can FOLD, #1185). → `docs/workflow.md` → *A dirty working tree is a ticket defect at both ends*
- **Aesthetic tuning values get a knob, not a guess (dev rule, 2026-08-12).** When a shader/lighting/post/animation value is a matter of taste, expose it and hand it to the dev: *"I can find the values that work, and we can save a lot of time."* The usual answer is one row in an existing knob table, not a new panel. The dev-tools window has three knob tabs (Moods, Game, Tiles), plus the Weather and Air & gas pages and two homes outside the window. The fork is **who may disagree about this value**: which knob each answer gets → `.claude/rules/tuning-knobs.md`.
- **Probes run on Sonnet 5.5 (dev rule, 2026-10-22).** A probe is any non-fork subagent (research, search, review, Explore, Plan); forks and full sessions keep the main model. His user settings default every probe to Sonnet (`CLAUDE_CODE_SUBAGENT_MODEL`), but Explore and Plan ignore that default, so pass them `model: "sonnet"`. **A stronger probe needs his OK first:** ask, with the reason. → `docs/workflow.md` → *Probes run on Sonnet 5.5*

## GitHub issue workflow (Claude ↔ human handoff)

Open work lives in [GitHub Issues](https://github.com/Phaazoid/Godoiosis/issues).

**Whose turn it is is DERIVED FROM THE THREAD, never labelled (dev ruling, 2026-08-25).** The last thing said on an issue is the answer: if the newest comment leads with `🤖 Claude says:`, Claude spoke last and it is waiting on the dev; otherwise it is Claude's. An issue with no comments is judged by its **body** the same way. Run **`/agent-queue`** to walk everything that is Claude's turn (highest priority label first) and advance each one step. The `agent/*` labels this replaced drifted from the thread; do not bring a hand-maintained turn field back (→ `docs/build-log.md` → *Why the agent/\* labels went*).

**CLAIM AN ISSUE BY ASSIGNING IT BEFORE STARTING WORK (dev rule, 2026-09-06).** His words: *"when we start working on an issue/series of issues, we use the assignees feature in github to mark it… now that codev is starting to more actively use the github, we don't want to accidentally overlap work."* `c3potheds` (codev) works this tracker too. So `gh issue edit <n> --add-assignee @me` before advancing an issue. **An issue already assigned to someone else is theirs**: leave it, take another, and say which ones you skipped. Two dev rulings, both 2026-09-06:

1. **An assignment means "this side OWNS this thread"**, not "hands on it right now": held through plan → build → review → merge, left on the closed issue, released only when we walk away (re-scoped, deferred, blocked).
2. **Claim only what is ACTUALLY being worked.** An umbrella is claimed when the whole arc is in flight, never as a reservation over children you are not building yet.

**Assignment is NOT turn.** Turn is derived from the thread; assignment is claimed; an issue assigned to us while waiting on the dev is the normal mid-arc state. An issue assigned to us **and** someone else is not ours either (`/agent-queue` drops it). An unassigned issue is **not** proof codev is not on it, and `gh` is authed as **Phaazoid**, so the line this draws is *this side vs codev*, never *Claude vs the dev*. → `docs/workflow.md` → *Claim an issue…*, *Assignment is not turn*

**The slash commands** live as files in `.claude/commands/` (the filename IS the command name; anything typed after it scopes the run). They are typed into the Claude Code chat, not into the game (#690).

| Command | What it does |
|---------|--------------|
| `/agent-queue` | Advance every open issue whose **last word was the dev's**, highest priority first: post a plan, fix and write it up, or flag a decision. The comment IS the hand-back. `/agent-queue 23 25` works only those. |
| `/scratchpad-sweep` | File each **Inbox** idea in `docs/SCRATCHPAD.md` into a design doc / a proposed issue / the defer pile, log where it went, and leave the Inbox empty. `/scratchpad-sweep weapons` sweeps one area. |

- **When it's Claude's turn:** post a plan (for a feature or a core-gameplay change), or just do the work and post a writeup (small bugfix, `tests/`, `docs/`). **Standing exception to the 2026-08-06 plan-first tightening, pending the dev's confirmation:** a queue run is unattended, so small `tests/`/`docs/` work in the queue goes straight to a diff + writeup rather than a posted-plan-and-wait.
- **Handing back is just commenting.** The comment *is* the hand-off. The dev replying — including "this needs rework" — hands it back to Claude by the same rule.

**This makes the comment convention load-bearing rather than decorative.** Every comment Claude posts under the user's account **leads with `🤖 Claude says:`** and **ends with** `— Claude (<model>) · <date>` (name the model actually running — the signature is provenance), authored via the Write tool → `gh issue comment --body-file` (never an inline non-ASCII arg: Windows PowerShell 5.1 mojibakes it before upload). **Drop the lead-in and the queue will hand that issue back to Claude forever.**

**Every PR body carries a `## How to check this` section (dev rule, 2026-09-02):** what to do, what you should see, what a failure looks like, and what the tests already cover. His words: *"a question I've been asking you a lot lately is 'What can I do to test this'… it's fine if the answer is just 'this is a docs-only change, nothing to see', but I'd still like an easy place to see and know."* The fourth line is load-bearing: it states **the suite's blind spots** out loud.

## Branches, PRs and versions

**Every merge bumps the version — each build must be distinguishable (dev rule 2026-08-11; the mechanism moved to merge time 2026-08-14).** The one store is `project.godot`'s `application/config/version` (`Build.version()` is the one reader, #134). A **feature** bumps the middle digit (`0.1.0` → `0.2.0`); a **bugfix or docs-only** change bumps the last (docs ruled equivalent to a bugfix 2026-08-12, PR #206).

**Do NOT bump it in a PR's diff.** `.github/workflows/version-bump.yml` does it on main after a merge, reading the merged PR's **labels** (`type/feature` → middle digit, anything else → last). So the label is load-bearing (a feature PR shipped unlabelled silently gets a patch bump), and a branch's version is always *behind* main by design; never "fix" it by hand. (Bumping in-PR made every concurrent pair of PRs conflict on `project.godot`.) A red `bump` run is repaired by **re-running that job**, which re-reads main (#1398); the workflow has no `concurrency` group on purpose. → `docs/workflow.md` → *Do not bump the version in a PR's diff*

**A build that goes OUT is made by `tools/archive-build.ps1`**, never exported by hand. → `.claude/rules/release.md`

**PRs are SQUASH-merged, on his word and with CI green** (a docs-only PR runs only the size check). Bring a branch up to date by merging main into it, never by a force-push, and give a stacked PR base `main` before relying on its CI. → `docs/workflow.md` → *Merging a PR*

**LEAVE THE WORKING TREE ON THE BRANCH HE HAS TO TEST, and say which branch that is (dev rule, 2026-08-14).** His words: *"I don't like having to merge to see the changes you made. That makes it so I have to merge before testing things."* Merging is what a review EARNS; it must never be the way he obtains the code to review. So the last act of any PR that needs his eyes is to check that branch out and say plainly *"you are on `<branch>` — launch it."* Corollaries:

- **Never move his working tree silently.** His Godot session is open on `C:\Iosis\Godoiosis` and renders whatever is checked out. The running build names its checkout (`Checkout.describe()`, #295 — dev-only, and never `Build.version()`, which is behind main on any branch). That catches a wrong build; it does not prevent one.
- **ONLY switch his tree when it is on `main` — HARD RULE (dev, 2026-08-25).** His words: *"you're only allowed to switch my work tree if I'm on main. Otherwise, it means I'm looking at another agent's session, and don't want to be moved."* Check `git branch --show-current` BEFORE `git switch`; if it is not `main`, leave it and say which branch your work is on. **ONE CARVE-OUT (dev, 2026-08-28):** a branch YOU put him on this session, and are about to work on, may be taken back to `main` first (git refuses a second worktree on a checked-out branch). It is rarely needed: work detached at the branch's tip and push `HEAD:<branch>` (→ *Working on a branch he has checked out*). **The tell is ownership, not the branch name.** Both preconditions are required: `git status --short` is **CLEAN** (dirt may be his own edits: stop and ask), and the move is **announced**. Put him back on the branch at hand-off. Keep ONE long-lived agent worktree and `git switch` inside it.
- **Never leave him on `main` or an unrelated branch after doing work.** That forces a merge-to-test — *subject to the hard rule above, which outranks it: an occupied tree stays put.*
- **Prefer ONE open PR at a time** when the work needs feel-checks, so "the branch you're on" is unambiguous.
- Getting back: `git switch main`, then `git pull`. Testing a different open PR: `gh pr checkout <n>`. Give him one command per block: his PowerShell 5.1 cannot parse `&&`.

→ `docs/workflow.md` → *Leave the working tree…*, *Only switch his tree when it is on main*

**DELETE A BRANCH WHEN ITS PR MERGES — remote AND local (dev rule, 2026-08-14).** GitHub auto-deletes the head branch, so the copy that rots is the **local** one: deleting it is the last step of landing work. **Sweep discipline:** delete only what is **merged into main**. A squash merge makes `-d` refuse, so **`git branch -D` is allowed once the PR is MERGED and the local tip is its head commit** (`gh pr view <n> --json state,headRefOid`; dev, 2026-12-23); report each one. Anything else `-d` refuses: check the CONTENT, and ask before `-D`. **Unmerged by SHA is not unlanded by content.** → `docs/workflow.md` → *Branch sweep discipline*

## Content and docs discipline

- **Canon-sweep discipline.** "Canon swept" means a grep-verified pass over the *whole* `docs/design/` tree (plus this file and its long-form docs) for the issue's number and every renamed or removed symbol or term it touched. Staleness hides in a status banner elsewhere in the same file, in a sibling file stating the same fact, and in a "living list" tracker (`docs/design/grill-queue.md`). Sweep a multi-session issue against its *final* state. → `docs/workflow.md` → *Canon-sweep discipline*
- **Nothing waits only in a chat (2026-12-26).** End a session with a question, mock or plan unanswered, or close an issue that still holds one, and it gets a line in `docs/design/grill-queue.md` → *Waiting on a pick*. Delete the line when it is answered.
- **Staleness marker.** Every living design doc (all of `docs/design/` except the three frozen historical records: the coherence audit, the co-dev agenda, the wiki triage ledger) carries a `**Canon checked through #NN (date).**` line in its opening banner. When a sweep re-verifies a doc, bump the marker to the current highest issue number and that day's date.
- **Embedded-content sweep (dev rule, 2026-08-20, from #258's fireball).** `.tres` files omit default values, so every committed resource that EMBEDS a content type silently loads the default of any field added later (snapshot scenarios under `Scenarios/`, fixtures included, above all). A diff adding an authored field to an embeddable type (`AttackData`, `WeaponData`, anything a snapshot copies) must, in the SAME diff, (1) sweep the committed `.tres` files that embed it and re-author those whose defaults are now wrong, and (2) say in the PR which were swept, or that nothing embeds the type. The statement is owed even when no file needed rewriting. His words: *"if something like this fireball issue ever happens in the future, I'd like it called out, so that I know not to rely on stale tests."* → `docs/workflow.md` → *Embedded-content sweep*
- **A DELETED or RENAMED content file sweeps its `ext_resource` REFERRERS in the SAME diff (#596).** Grep for the OLD basename and repoint every referrer. **A green local run is not evidence**: the editor holds the old resource in memory. `tests/law/test_resource_uid_references.gd` grades both halves (`uid=`, #240; `path=`, #596). **Which file a referrer should point at afterwards is a CONTENT call: ask.** → `docs/workflow.md` → *A deleted or renamed content file sweeps its referrers*
- **Loading content that lost a reference, and loading a file from outside the project, each go through ONE door.** → `.claude/rules/content.md`

## Design laws (non-negotiable)

1. **No randomness in combat.** No hit/miss rolls, no crit chance, nothing. The player can always know how a battle will play out. Randomness elsewhere is fine as long as it never breaks that, like a mission drawing its weather before the battle starts (dev, 2026-12-29). (Old design docs mentioning crits predate this law.)
2. **The action queue never lies.** Planned actions must preview exactly what execution does. Queue/cancel/requeue must be idempotent. Derived actions (counter-attacks) are *computed* from the plan, never stored as player orders. **Absolute as of 2026-08-09 (dev + co-dev, out of #124/#155):** the BREAK doctrine (resolution-pipeline R9, 2026-07-05) that sanctioned divergence classes is REPEALED before anything of it was built — plans do not break, execution never re-enters the resolver, and a mechanism that would diverge is redesigned until the resolver can predict it (Crisis → an equipped ability, [#158](https://github.com/Phaazoid/Godoiosis/issues/158)) or doesn't ship. See [`docs/design/resolution-pipeline.md`](docs/design/resolution-pipeline.md)'s repeal record.
3. **Future AI uses the player's API.** AI issues orders exclusively through `SquadManager.queue_action` — no side channels. This protects law #2 forever.
4. **One question, one answer — never build a second seam for a fact the code already holds.** (Added 2026-07-28 after #102; elevated to a law because it has already bitten five times.) Before adding a field, flag, predicate, method, or *content convention*, find what already answers the question it would answer, and either extend that or explicitly retire it. **Grep the question, not the name** — the duplicate almost never shares a token with the original, which is exactly why it slips through (`requires_readiness` vs `knockback > 0`). **Suspect anything with an honest local motive**: the second seam always looks like it solves a different problem, and that motive is the disguise. **Prefer passing over looking up** — and its sharper form, learned from the #104 sweep: *if you can't reach the existing answer from where you're standing, take it as a parameter; don't rebuild it locally.* A looked-up fact can silently diverge from a passed one; a parameter makes divergence unrepresentable (`Reach.get_affected_cells_from(…, attack)`, `WeaponInstance.base_damage(wielder, attack)`). This applies to authored content as much as to code — the content layer is where it's easiest to do accidentally, because it doesn't feel like architecture. If a second representation is genuinely warranted, **declare it out loud**: name both sides and state which is authoritative (the `objectives` vs painted `zones` guard under *Missions* is the model). The undeclared second source is the hazard; a declared one is a design. Why it's a law and not a sharp edge: these fail *late*, once both answers have callers, and the divergence can go **load-bearing** — #102's stale pick was the only reason secondary AoE resolved correctly, so the obvious cleanup would have broken more than it fixed. When fixing one, **close the expressive gap, not just delete the duplicate** (#108): a seam that can't say what content needs will grow another one. A duplicate also propagates into FIXTURES. Enumerate by re-deriving from the code, never from the issue's own table. → `docs/build-log.md` → *Law #4 as it was written, with its past instances*

## Area map

`Classes/` is sorted by game domain, not by Godot type; most scripts are reached by `class_name`. `game.gd` is the entry coordinator, at the repo root. **Each rule file's `paths:` header is the authority on what loads it**; this table is for finding one by hand.

| Working on | Rule file in `.claude/rules/` |
|---|---|
| any `.gd` file: Godot and GDScript traps, the two OS windows | `gdscript.md` |
| squads, order queueing, cohesion, group moves (`squads/`) | `squads.md` |
| order verbs, the new-action checklist, the action ring, execution order (`actions/`, `play/`) | `actions.md` |
| units, the `Unit`/`UnitInstance` seam, what a save holds (`units/`, the scenario and save files) | `units-and-saves.md` |
| weapons, `Reach`, targeting, items, alchemy, jobs, elements | `weapons-and-items.md` |
| the board, terrain, tile states, overlays, `game.gd` | `board.md` |
| turns, scenarios, dialogue, missions, campaigns, the pre-mission phase (`flow/`) | `flow.md` |
| the AI and the threat field (`ai/`) | `ai.md` |
| the 3D view, effects, weather, the camera (`presentation/`, `Scenes/LookDev/`) | `presentation.md` |
| the HUD, cards, the modal lock, UI layout traps (`ui/`) | `ui.md` |
| the dev-tools window, bug reports (`dev/`) | `dev-tools.md` |
| registries, settings, pacing, audio, network, telemetry (`core/`, `audio/`, `net/`, `telemetry/`) | `core-audio-net.md` |
| authored content: `Resources/`, `Scenarios/`, any `.tres` | `content.md` |
| choosing where a tuning value's knob goes | `tuning-knobs.md` |
| writing or running tests | `tests.md` |
| making a build that goes out | `release.md` |

**Known debt** sits at the foot of its area's rule file, and only what is OPEN: delete an entry when you close it, don't turn it into a build note. Long versions → `docs/build-log.md` → *Known debt as it stood on 2026-10-20*.

## Sharp edges that apply everywhere

The rest are in the area rule files. Each one's story → `docs/sharp-edges.md`, under the same name, unless the entry points elsewhere.

- **NEVER run the full test suite locally. CI owns it (dev rule, 2026-08-15).** `.github/workflows/tests.yml` runs the whole tree on every push to `main` and every PR against it (a docs-only change skips the run; `CHANGELOG.md` counts as code), with the same guards as `run_tests.ps1`. **Locally: area folders only** (`run_tests.ps1 rules`, `presentation`, …); a bare `run_tests.ps1` defaults to the `fast` tier. For something cross-cutting, run the narrowest area that loads the surface you touched. A job queued past six minutes is GitHub's outage (`tools/ci-failover/`). **This rule is unconditional on purpose:** the conditional version was misapplied three times, once because it was *paraphrased into an approved plan* with the timing inverted. Cite this line; do not restate it.
- **NEVER pin AUTHORED CONTENT in a test (dev rule, 2026-08-15; the content razor, `tests/README.md` #9).** His words: *"authored content shouldn't be pinned, and level geometry, not to mention contents, units, objectives, all of it is authored."* A test may LOAD a real mission but never ASSERT what it contains. Derive every expectation from the seam under test (e.g. `BoardSpace.surface_point`, `game.get_move_range`), and make a content precondition a non-vacuity MESSAGE, never a threshold. On a non-flat board, click through the real picker (a tall column shadows the cell behind it) and search for a unit that can move.

## Design wiki

`C:\Iosis\Drive Wiki` — exported Google Drive wiki. **Partially ancient**: anything mentioning crits/hit-miss/action-points, plus all of `Code/Headers/`, is from a GameMaker-era version. The export has **no recoverable dates** (verified; don't re-investigate) — judge era by content and confirm with the user. Distill surviving material into `docs/design/` with user sign-off. **Triage complete (2026-06-17, #32) — see [`docs/design/wiki-triage.md`](docs/design/wiki-triage.md): the design-session systems plus weapons/terrain/philosophy are distilled; everything else is logged distilled / discard (GameMaker-era) / defer. Don't re-triage from scratch.**

## Milestones

- **P — rapid prototyping sandbox** (COMPLETE 2026-06-13): scenario save/load, one-key reset, in-game unit editor, tile brush, weapon authoring, persist-tweak-to-disk.
- **A — artist-attractor demo**: placeholder art, squad combat, ~3 weapon pattern types, small elemental sample, archetype AI (hold-position / rushdown / balanced), 1–2 handcrafted levels with win/loss. *(Win/loss machinery DONE 2026-07-28, #96 — what's left on this line is authored levels; the Balanced archetype landed with #1220.)*
- **B — vertical slice** (post-artist): story, audio, economy, progression/customization (NOT leveling — see `docs/design/progression.md`).

Certainty map: **squads are settled** (`docs/design/squad-system.md`). **Progression (no leveling) and death/limb loss have an agreed direction** (`docs/design/progression.md`, `docs/design/will-and-death.md`) — firmer than fluid, with open forks. Genuinely fluid: runes, weapon specifics, elemental — build *architecture + experiments*, not final specs.
