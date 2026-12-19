# Implementation plan

Each task ends at a gate and a commit; the next starts only when the gate passes.

| # | Task | Needs | Done when |
|---|---|---|---|
| 1 | Spec, assumptions, decisions, plan | | Reviewed and committed before code |
| 2 | Pin dependencies; spike `mcp` and SQLite locking | 1 | Behaviour printed; spec revised if it differs |
| 3 | Schema, seed, `rake db:reset` | 2 | Reset twice gives the same data; bad rows rejected |
| 4 | Money, identity, permissions, rules, tests | 3 | AC-1 to 4, 7 to 12, 14, 15 pass |
| 5 | Competing approvals across processes | 4 | AC-5, 6 pass, and fail without the guards |
| 6 | MCP tools, stdio server, end-to-end test | 4 | AC-13, 16, 17 and the full workflow pass through MCP |
| 7 | Demo, client config, README, traceability | 5, 6 | Demo runs after a reset; every requirement maps to code and a test |
| 8 | Clean-copy run; review against spec | 7 | Install, reset, test, lint, demo pass in a fresh copy |

## Delegating work to an AI coding agent

**Scope:** one gate at a time, naming the spec IDs, files that may change, the command that must pass and
what is out of scope. No new dependencies, behaviour changes or weakened tests; if the spec is unclear, ask.

**Review:** read the diff against the IDs; run the gate command myself; check tests assert statuses and
balances, not internals; remove each safety guard and watch a test fail; check library calls against the
installed source.

**Kept by a person:** business behaviour, permissions, final review of money and concurrency code.
