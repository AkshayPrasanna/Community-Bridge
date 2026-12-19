# Implementation plan

Each task ends with a gate and a commit.

| # | Task (after) | Done when |
|---|---|---|
| 1 | Spec, plan | committed before code |
| 2 | Pin gems, spike SDK and locking (1) | behaviour printed; spec revised |
| 3 | Schema, seed, reset (2) | reset is repeatable; bad rows rejected |
| 4 | Business rules and permissions (3) | AC-1–4, 7–12, 14, 15 pass |
| 5 | Competing approvals (4) | AC-5, 6 pass, and fail without guards |
| 6 | MCP server (4) | AC-13, 16, 17 and the workflow pass |
| 7 | Demo, config, README, traceability (5, 6) | demo runs; every requirement mapped |
| 8 | Clean-copy run, review (7) | install, reset, test, lint, demo pass |

**Delegating to an AI agent:** one task at a time, naming spec IDs, editable files, the command that must
pass and what is out of scope. No new dependencies or weakened tests; ask when unclear. I review the diff,
run the gate, remove safety guards to see tests fail, check library calls against installed source, and
keep final say on behaviour, permissions, money and concurrency.
