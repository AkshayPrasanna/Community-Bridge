# How AI was used

Claude Code; "I" is me, "Claude" the assistant.

**1. Requirements and specification.** Context: the brief, and a `CLAUDE.md` rule to offer options and wait for my decision.
Result: I chose plain Ruby with ActiveRecord, safe replay, fund counters and decimal strings, and sent
the plan back until it named the three roles, showed balances after approval and after payment, and tied
permissions to the four workflows.
Checked: the SDK's published source; the security section against the MCP authorization overview.

**2. Implementation planning.** Context: "Go ahead with step 2": check the spec against the installed gems.
*Correction:* Claude's `^…$` patterns **accepted** `"300.00\nanything"`. Changed to ECMA regex mode plus
`\A…\z` checks.
Checked: the same value accepted without the setting, rejected with it.

**3. Verification.** Context: "Start step 5, the competing-approval tests across separate processes."
Result: race tests across real processes. I asked about 15 approvals of $100 on $1,000 (10 pass) and
repeated requests (two keys make two requests, now a stated limitation).
*Corrections:* a failing test showed the spec counted the purpose limit two ways. Reset deleted the
database file, so a running server kept writing to it; I chose to rebuild the tables in place.
Checked: race and reset tests fail when their guards are removed.
