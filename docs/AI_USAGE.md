# How AI was used

Built with Claude Code. Below, "I" is me and "Claude" is the assistant.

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

**Context given:** "Go ahead with step 2": pin the gems and check the spec's assumptions against the
installed `mcp` 1.14.0 and ActiveRecord 8.1 before writing code.

**What happened:** Claude's spec used `^…$` patterns to restrict amounts and keys. Claude ran a throwaway
server and sent raw JSON-RPC to it. The amount `"300.00\nanything"` was **accepted**, because the SDK's
validator uses Ruby regex, where those anchors match at line breaks.

**Change:** the spec and decisions now call for ECMA regex mode in the validator plus `\A…\z` checks in
the business layer (D-8); the code comes in later steps. The same run showed that result validation is off
by default and that exceptions become protocol errors (D-9).

**What I decided:** the SDK also answers bad arguments with its own plain text. Offered one error shape or
two, I chose one, accepting an override of a private SDK method (D-10).

**Independent checks:** the same value tested with and without the setting (accepted, then rejected);
`json_schemer` and server source read in the installed gems; a second process showed that a held write
lock makes others wait, and raise `StatementTimeout` if the wait is too long.

## 3. Coding the schema and seed data

**Context given:** "Start step 3: the database schema, the seed data for both nonprofits, and the rake
db:reset command."

**Result:** Claude wrote the schema with database-level guards (a fund cannot be overspent; a request
cannot point outside its nonprofit), the seed data, the reset task and their tests.

**Independent checks:** 10 tests against a real SQLite file passed and lint was clean; `rake db:reset` run
twice gave the same 16 rows, with a fund balance changed in between.

## 4. Debugging and verification

**Context given:** "start step 4", with tests written from the spec's acceptance criteria.

**What happened:** one of 49 tests failed. The spec contradicted itself: §3 applied the 500-character limit
on `purpose` after trimming, while the §5 schema applied it to the text as sent. Claude had written the
code from one and the test from the other.

**Change:** the limit counts the text as sent; spec §3 and §9 updated.

**Independent checks:** to show the safety tests can fail, two rules were broken in a scratch copy.
Removing the nonprofit scoping failed 4 tests; letting case workers approve failed 3.

## 5. Verifying competing approvals

**Context given:** "Start step 5, the competing-approval tests across separate processes."

**Result:** Claude wrote tests in which every process is mid-approval at once (the test holds the write
lock, then releases it), and ran them against weakened copies of the code.

| Guards left | 10 approvals of $100 on a $500 fund | One $300 request, 8 approvers |
|---|---|---|
| All | 5 approved, $500 committed | reserved once |
| Lock and CHECK (conditional update removed) | same | same |
| CHECK only | $500 committed; extra callers get a database error | reserved 8 times ($2,400) |
| None | $1,000 committed, -$500 available | reserved 8 times ($2,400) |

**What it showed:** the database CHECK is not enough on its own. The write-locking transaction is what
stops double reservation. The conditional update is a spare guard that these tests cannot isolate.

**Independent checks:** the tests on the real code passed 20 runs out of 20.

**Questions I raised:** what 15 parallel $100 approvals do to a $1,000 fund (10 pass, never below zero),
and what happens when the same request arrives twice. The second showed that identical details with two
different keys create two requests; now a stated limitation (D-11).

**Once the MCP server existed** I asked for AC-5 to be validated again. The race tests now drive real
`bin/server` processes and passed 10 runs out of 10. With the guards removed, both the $500 and $1,000
funds still went to -$500, so the tests can still fail.

## 6. Demo, README and traceability

**Context given:** "Start step 7: bin/demo, the MCP client configuration, the README, the
requirement-to-test table and traceability. I spent around 3 hours in total."

**What happened:** filling in the table showed that "a failed call changes nothing" was tested for refused
calls, but not for a write that fails halfway. Claude added that test. Checking a claim for the README also
showed that a server left running through `rake db:reset` keeps writing to the deleted file.

**Independent checks:** the new test fails when the transaction is removed in a scratch copy; the reset
behaviour was reproduced with a live server and is now a stated limitation.

**Later:** I chose to have the reset rebuild the tables inside the same file (D-14). Both new reset tests
fail against weakened code.

## 7. Documentation length and a single file

**Context given:** the brief's "approximately three pages", then: "cover what is important and required
considering the above as well."

**What happened:** Claude cut the documents to about four pages. I found that information had gone from the
AI usage, assumptions and decisions files, had the full versions restored from git, and asked for one PDF
(D-15).

**Independent checks:** requirement, criterion and decision IDs checked by script; the text of the PDF
source compared with the Markdown, word for word.
