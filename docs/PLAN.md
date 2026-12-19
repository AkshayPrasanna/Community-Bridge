# Implementation plan

The work is eight ordered tasks. Each ends at a verification gate and a commit, and the next one starts
only when the gate passes. This is the full version, written out after the work so that it also records the
results. The plan as it stood before any code is in commit `6e53ce8`. Requirement IDs (FR, BR, SEC, NFR)
and acceptance criteria (AC) are defined in [SPEC.md](SPEC.md).

## Approach

- **Specification first**, so that business behaviour is decided before coding and not invented during it.
- **Check the libraries before building on them.** The two likeliest surprises were how the MCP SDK
  validates input and reports errors, and how SQLite locks under ActiveRecord.
- **Business rules sit below the MCP layer**, so they can be tested without a server and the tools stay thin.
- **Money and concurrency early**, with tests that are shown to fail when a safety guard is removed.
- **Smallest solution:** nothing is built without a requirement ID behind it.

## Order and dependencies

```
1 spec -> 2 spike -> 3 data -> 4 rules -> 5 competing approvals --+-> 7 demo and docs -> 8 clean copy
                                    \---> 6 MCP server -----------+
```

| # | Task | Needs | Done when |
|---|---|---|---|
| 1 | Specification and plan | | Committed before any code and reviewed |
| 2 | Pin dependencies; spike the SDK and locking | 1 | Behaviour printed from the installed gems; spec revised if it differs |
| 3 | Schema, seed data, reset | 2 | Reset twice gives the same data; constraints reject bad rows |
| 4 | Business rules and permissions, with tests | 3 | AC-1 to 4, 7 to 12, 14 and 15 pass |
| 5 | Competing approvals | 4 | AC-5 and 6 pass, and fail when the guards are removed |
| 6 | MCP server and end-to-end tests | 4 | AC-13, 16 and 17 pass; the whole workflow passes through MCP |
| 7 | Demo, client config, README, traceability | 5, 6 | Demo runs after a reset; every requirement maps to code and a test |
| 8 | Clean-copy run and review | 7 | Install, reset, test, lint and demo pass from a fresh copy |

## Tasks

### 1. Specification and plan

- **Work:** requirements with IDs, request states, budget rules, validation and retries, data model, tool
  definitions, permissions, acceptance criteria, production security, open questions and this plan.
- **Produces:** `docs/SPEC.md`, `PLAN.md`, `ASSUMPTIONS.md`, `DECISIONS.md`.
- **Gate:** review of the documents; `git log` shows them committed before the first code.
- **Result:** `6e53ce8`.

### 2. Dependencies and spike

- **Work:** pin the gems; try the installed `mcp` gem with a throwaway server (input validation, schema
  listing, error reporting); check how ActiveRecord starts a SQLite transaction and what a second process
  sees while the lock is held.
- **Produces:** `Gemfile`, `Gemfile.lock`, `.ruby-version` and revisions to the specification.
- **Gate:** raw JSON-RPC sent to the throwaway server, and its replies read.
- **Result:** `e8f0d33`. `^…$` patterns let `"300.00\nanything"` through; results were not validated;
  exceptions became protocol errors; read tools were marked destructive. All were written into the
  specification and decisions before the code they affect.

### 3. Schema, seed data and reset

- **Work:** five tables with database-level guards (amounts not negative, no overspending, no pointing
  across nonprofits, unique retry keys and payment references); synthetic data for two nonprofits;
  `rake db:reset`, separate from server startup.
- **Produces:** `db/schema.rb`, `db/seeds.rb`, `db.rb`, `models.rb`, `Rakefile`, `database_test.rb`.
- **Covers:** NFR-2, NFR-3.
- **Gate:** `bundle exec rake test`; `bundle exec rake db:reset` twice, comparing the data.
- **Result:** `935a9ac`. 10 tests passed; both resets gave the same 16 rows, with a balance changed in between.

### 4. Business rules and permissions

- **Work:** amount parsing without floating point, identity lookup, the role table, the nine actions and
  their retry behaviour, scoped to the caller's nonprofit.
- **Produces:** `errors.rb`, `input.rb`, `money.rb`, `policy.rb`, `present.rb`, `queries.rb`, `service.rb`
  and the money, service and permission tests.
- **Covers:** FR-1 to 7, BR-1 to 3, BR-5 to 8, SEC-1 to 4.
- **Gate:** `bundle exec rake test`; then break a safety rule in a scratch copy and watch tests fail.
- **Result:** `98213b7`. 49 tests passed. Removing nonprofit scoping failed 4 tests and letting case workers
  approve failed 3. A test exposed two sections of the specification disagreeing on the purpose limit.

### 5. Competing approvals

- **Work:** tests in which every process is in the middle of an approval at once. The test takes the write
  lock, sends every call, then releases it, so the processes cannot simply take turns.
- **Produces:** `test/concurrency_test.rb`.
- **Covers:** BR-4, BR-7; AC-5, AC-6.
- **Gate:** the real code passes repeatedly; copies with guards removed fail.
- **Result:** `5ef4372`. 20 runs out of 20 passed. With only the database CHECK left, one request was
  reserved 8 times. These tests called the business rules directly, as the server did not exist yet.

### 6. MCP server and end-to-end tests

- **Work:** nine tools with input and output schemas, `bin/server` over stdio, one error shape, logs on
  stderr, identity from `CB_IDENTITY`.
- **Produces:** `schemas.rb`, `tools.rb`, `mcp_server.rb`, `bin/server`, `mcp_e2e_test.rb`, `mcp_session.rb`.
- **Covers:** NFR-1, NFR-4; AC-13, 16, 17.
- **Gate:** `bundle exec rake test`; competing approvals run again through real server processes.
- **Result:** `043c296`. 65 tests passed and the race tests 10 runs out of 10. A test that every write takes
  the lock before reading was added.

### 7. Demo, client configuration, README and traceability

- **Work:** `bin/demo`, an MCP client using three identities; `.mcp.json` with one server per role; setup,
  run and test commands, limitations and time spent; the requirement-to-code-to-test table.
- **Produces:** `bin/demo`, `.mcp.json`, `README.md`, `docs/TRACEABILITY.md`.
- **Covers:** NFR-5.
- **Gate:** reset and run the demo twice (the second run only replays); check every requirement ID is in
  the table; check the client configuration connects.
- **Result:** `61b1bfc`. 66 tests passed. Found that a write failing halfway was untested (test added), and
  that a server left running through a reset kept writing to the deleted file (fixed in `edff290`).

### 8. Clean-copy run and review

- **Work:** clone into an empty folder and follow the README; compare the specification with the live tool
  list and with its first version; check the assessment brief line by line.
- **Gate:** `bundle install && bundle exec rake db:reset && bundle exec rake test && bundle exec rubocop && bin/demo`
- **Result:** `44761e9`. 69 tests passed. Found business rules dropped from the specification when it was
  shortened, one tool description that differed, and a missing Ruby version in the README.

## Delegating work to an AI coding agent

### What a hand-off contains

1. One task from this plan, never several.
2. The specification sections and requirement IDs it must satisfy.
3. The files it may create or change.
4. The command that must pass.
5. What is out of scope.
6. When to stop and ask: the specification is unclear, a new dependency seems needed, or a test would have
   to change for the code to pass.

An example for task 5:

```
Task 5, competing approvals. Satisfy BR-4 and BR-7 (SPEC §3 and §4, AC-5 and AC-6).
May change: test/concurrency_test.rb and test/support/. Ask before changing lib/.
Must pass: bundle exec rake test and bundle exec rubocop.
Every approval must be in flight at the same time. A test that passes because the processes took turns
does not count.
Out of scope: MCP tools, new dependencies, changes to business behaviour.
Report the commands you ran and their output, including failures.
```

My real prompts were shorter, such as "Start step 5, the competing-approval tests across separate
processes", because this plan and `CLAUDE.md` already carried the rest.

### Standing rules for the agent

These are in `CLAUDE.md`: give 2 or 3 options with trade-offs for any non-trivial choice and wait; ask or
record an assumption when something is ambiguous; write tests with the code, about behaviour and without
mocking what can run for real; never say something works without running it; name any new dependency and
why; record decisions and AI use as the work goes.

### How the work is reviewed

- Read the diff against the requirement IDs that were handed over.
- Run the gate command, rather than accept a report that it passed.
- Check that tests assert results (statuses, balances, error codes) and not internals.
- For each safety rule, remove the guard and watch a test fail.
- Check library calls against the installed source, not against the agent's memory.
- Check claims in the documents against a run.

### What stays with a person

Business behaviour, permissions, the final review of money and concurrency code, new dependencies, and
anything that leaves the machine.

## Risks and how each is checked

| Risk | Guard | Checked by |
|---|---|---|
| Competing approvals overspend a fund | Write lock, conditional update, database CHECK | `concurrency_test.rb`, AC-5 |
| The SDK behaves differently from its documentation | Spike on the installed gem; pinned versions | End-to-end tests |
| A retried call pays or creates twice | Retry keys and payment references | AC-7, 8, 9 |
| A caller reaches another nonprofit's records | Every lookup scoped to the caller's nonprofit | AC-12 |
| Rounding errors | Integer cents, amounts parsed as text | `money_test.rb`, AC-4 |
| A write fails halfway | One transaction for each write | BR-8 test with a database trigger |
| A reset leaves servers on old or partial data | Tables rebuilt in one transaction, same file | AC-17, `database_test.rb` |

## Changes to the plan

- Task 5 first tested the business rules directly. Task 6 moved the race tests to real `bin/server`
  processes and removed the stand-in worker.
- Task 6 grew after the spike and my questions: one error shape (D-10), the write-lock test, 15 requests
  against $1,000, and repeated creates and payments sent at once.
- The reset was changed after task 7 (D-14).
- The documents were shortened, restored in full, and a combined PDF was built and then removed (D-15).
- Task 8 also checks the whole brief and compares the specification with the live tool list.
