# How AI was used

Built with Claude Code. "I" is me and "Claude" the assistant. Three examples; git history has longer notes.

## 1. Requirements and specification

**Context given:** the assessment brief, and a `CLAUDE.md` rule that for any non-trivial choice Claude
gives 2–3 options with trade-offs and waits for my decision.

**Suggested:** options for the stack, retry behaviour, how balances are stored and how amounts appear in
tools, then a plan.

**What I decided or corrected:**
- Asked whether Ruby on Rails would be hard. I chose plain Ruby with ActiveRecord.
- Chose safe replay, fund counters with a database check, and decimal-string amounts.
- Sent the plan back several times: name the three staff roles; show committed, paid and available after
  approval and after payment separately; state that all staff can retrieve records; tie permissions to the
  brief's four workflows; no AI co-author line in commits.

**Independent checks:** the Ruby SDK's published source was read for structured results and error flags
before the stack was settled; the security section was checked against the overview page of the MCP
authorization specification dated 2026-07-28.

## 2. Planning the implementation

**Context given:** "Go ahead with step 2": check the spec's assumptions against the installed gems first.

**What happened:** Claude's spec limited amounts and keys with `^…$` patterns. A throwaway server showed
`"300.00\nanything"` was **accepted**, because the SDK's validator reads those anchors as line breaks.

**Change:** ECMA regex mode in the validator plus `\A…\z` checks in the business layer (D-8). The SDK also
answered bad arguments in its own plain text; offered one error shape or two, I chose one (D-10).

**Independent checks:** the same value accepted without the setting and rejected with it; the validator's
source read in the installed gem.

## 3. Debugging and verification

**Context given:** "Start step 5, the competing-approval tests across separate processes."

**Result:** tests that send every call while the database is write-locked, so all are in flight together.

**Questions I raised:** what 15 parallel $100 approvals do to a $1,000 fund (10 pass, never below zero), and
what happens when the same request arrives twice. The second showed that identical details with two keys
create two requests, now a stated limitation (D-11).

**Corrections along the way:** a failing test showed the spec applied the purpose length limit two ways. A
live server showed that a reset which deleted the database left it writing to the deleted file; I chose to
rebuild the tables in place (D-14).

**Independent checks:** with guards removed, the race tests fail
([results](TRACEABILITY.md#competing-approvals)); removing nonprofit scoping failed 4 tests and letting case
workers approve failed 3; both reset tests fail against weakened code.
