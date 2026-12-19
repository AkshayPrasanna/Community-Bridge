# Implementation plan

Each task ends at a gate and a commit. The next task starts only when the gate passes.

| # | Task | Needs | Done when |
|---|---|---|---|
| 1 | Spec, assumptions, decisions, plan | | Committed before any code and reviewed |
| 2 | Pin dependencies; spike the `mcp` gem and SQLite locking | 1 | Behaviour printed from the installed gems; spec revised if it differs |
| 3 | Schema, seed data, `rake db:reset` | 2 | Reset twice gives the same data; constraints reject bad rows |
| 4 | Money, identity, permissions, business rules, with tests | 3 | AC-1 to 4 and 7 to 12, 14, 15 pass |
| 5 | Competing approvals across processes | 4 | AC-5 and 6 pass, and fail when the guards are removed |
| 6 | MCP tools and stdio server, end-to-end test | 4 | AC-13, 16, 17 pass; full workflow passes through MCP |
| 7 | Demo script, client config, README, traceability | 5, 6 | Demo runs after a reset; every requirement maps to code and a test |
| 8 | Clean-copy run and review against this spec | 7 | Install, reset, test, lint and demo pass from a fresh copy |

## Delegating work to an AI coding agent

**Scope:** one gate at a time. The brief names the spec sections and IDs, the files that may change, the
command that must pass and what is out of scope. The agent may not add dependencies, change business
behaviour or weaken a test to make it pass; if the spec is unclear it asks.

**Review:** read the diff against the listed IDs; run the gate command myself; check tests assert results
(statuses and balances) rather than internals; for safety rules, remove the guard and watch a test fail;
check library calls against the installed source, not the agent's memory.

**Kept by a person:** business behaviour, permissions, and final review of money and concurrency code.
