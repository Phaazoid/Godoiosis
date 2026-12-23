---
paths:
  - "**/Classes/squads/**"
  - "**/tests/squad/**"
---
# Squads

Long version: [`docs/architecture/squads.md`](../../docs/architecture/squads.md). Read the section an entry points at before editing that code.

- `SquadManager` (`squads/`) — **the only owner of squad lifecycle** (create/destroy/join/leave), and home of order queueing (the Law #3 chokepoint, `try_queue_action`, with `queue_action` its bool wrapper), activation state, plan resolution and counter resolution. Member removal funnels through `Squad._erase_member()`, the sole `members.erase` caller (#367). **Queueing is STRICT and validity is one-way:** you cannot AUTHOR an invalid order, but a queued one can BECOME invalid and stays queued **in red**, never deleted. The gate reads **the candidate's own `is_valid`, never `validate`'s return value** (whole-plan validity). Its fizzle, whiff, watch-aim (#1433), rescue and Guard-range halves are CANDIDATE-only questions: a stored aim's whiff, and a stored Guard's range (#1354), come from the resolved plan, never from `aim_finds_a_target` or the projection. The rescue rule is ONE seam, `RulesService.rescue_block_reason(target, plan, rescuer)` (`is_rescueable` its bool wrapper), and it allows ONE rescue per body: the pass claims each body for the first rescuer in queue order it leaves able to act (`ResolvedPlan.rescued_by`, #1567). **Batched orders skip the gate** (`queue_group_move` judges a formation whole), and `SquadManager.batching` is safe only while a batch stays synchronous. **Leaving a squad never refreshes a turn (#1556):** a squad is spent from the moment its pass begins (`spend_turn`, both hosts), and `eject` carries `has_acted` into the solo squad. → `docs/architecture/squads.md` → *SquadManager*
- `Squad` — member list + `action_queue` (player-authored orders only). **`Squad.displaces()` is the one displacement rule** (one order per action type and one MAIN action per unit; volley siblings exempt); hypothetical lists reuse it.
- `squads/` — `Squad`, `SquadManager`, `Team`, and:
  - **`SquadPlanValidator`**: it projects the ACTOR with `projected_cell_for`'s two load-bearing falses but a rescue TARGET with `get_projected_destination()`, deliberately; don't unify them. `_revalidate_unit_attacks` runs OUTSIDE the fixed point, only when handed a `ResolvedPlan`.
  - **`SquadCohesion`**, the one cohesion rule: PATH distance over terrain the member can traverse (#151), occupancy-blind, on a FRESH board from `SquadManager.board_source` per query. **Cohesion is strict for every MEMBER move, whatever authored it**; a LEADER move that strands members is refused only at the player UI (#1069), and `SquadManager.enforce_contact()` ejects out-of-contact members at the settle points.
  - **`GroupMoveSolver`**, pure and static; **placement is most-constrained-first**, which is load-bearing.

  → `docs/architecture/squads.md` → *The squads/ folder*

## Sharp edges

- `Unit.has_squad()` means "has squad*mates*" (members > 1). Every unit always belongs to exactly one managed squad, even solo.
