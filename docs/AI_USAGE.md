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
