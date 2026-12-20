# How AI was used

Built with Claude Code. Below, "I" is me and "Claude" is the assistant. The three parts are the ones the
brief asks for. Each example gives the context or prompt, what came out of it and how it was checked.

## 1. Requirements analysis or specification

### 1.1 Turning the brief into choices

**Context and prompt:** the assessment brief, and a `CLAUDE.md` rule that for any non-trivial choice Claude
gives 2–3 options with trade-offs and waits for my decision.

**Suggested:** options for the stack, retry behaviour, how balances are stored and how amounts appear in
tools, then a specification with requirement IDs and acceptance criteria.

**What I decided or corrected:**
- Asked whether Ruby on Rails would be hard. I chose plain Ruby with ActiveRecord.
- Chose safe replay, fund counters with a database check, and decimal-string amounts.

**Independent checks:** the Ruby SDK's published source was read for structured results and error flags
before the stack was settled; the security section was checked against the overview page of the MCP
authorization specification dated 2026-07-28.

### 1.2 How much documentation

**Context and prompt:** the brief's "approximately three pages", then: "cover what is important and required
considering the above as well."

**What happened:** at the first commit Claude warned that the documents would run to about five pages. Later
it cut them to about four.

**What I decided or corrected:** I found that information had gone from the AI usage, assumptions and
decisions files and had the full versions restored from git. I asked for one PDF, then had it removed as
too long (D-15).

**Independent checks:** requirement, criterion and decision IDs checked by script; before the PDF was
removed, its text was compared with the Markdown word for word.

## 2. Implementation planning or coding

### 2.1 Planning the build

**Context and prompts:** the brief and `CLAUDE.md` ("Smallest solution that fully meets the brief wins").
Before any code Claude proposed a plan, and I sent it back until it matched the brief. My comments included:
- On "3 staff each": "Does this include case worker, program manager, finance staff?"
- On the worked example: "When a request for 300 dollars is approved: Committed - 300 dollars, paid - 0
  dollars and available - 9700 dollars. When an approved request for 300 dollars is paid: Committed - 0
  dollars, paid - 300 dollars and available - 9700 dollars."
- "Staff retrieve requests, statuses and funding summaries", with the brief's four workflows to set the
  permissions.
- On an AI co-author line in commits: "Leave it off. I don't want this in my commits"

**Suggested:** ordered steps, each with a "done when" check and its own commit ([PLAN](PLAN.md)):
specification before code; try the libraries before building on them; then data, rules, competing
approvals, the MCP layer and the demo. It set how work is handed to an AI agent: one step
at a time, naming spec IDs, the files it may change, the command that must pass and what is out of scope.
For competing approvals it proposed a database write lock with conditional updates, because every stdio
client runs its own server, so a lock inside one process protects nothing.

**What I decided or corrected:** the three staff roles are named; committed, paid and available are shown
separately after approval and after payment; all staff can retrieve records; permissions follow the brief's
four workflows; no co-author line. I approved the plan, then started each step myself. Later I asked for
[PLAN](PLAN.md) to be written out in full again, because shortening it had cut the dependencies and most of
the section on delegating work.

**Independent checks:** the git history has the specification committed before the first application code
(`6e53ce8`, then `935a9ac`) and a commit for each step.

### 2.2 Checking the plan's assumptions before coding

**Context and prompt:** "Go ahead with step 2": pin the gems and check the spec's assumptions against the
installed `mcp` 1.14.0 and ActiveRecord 8.1 before writing code.

**What happened:** Claude's spec used `^…$` patterns to restrict amounts and keys. Claude ran a throwaway
server and sent raw JSON-RPC to it. The amount `"300.00\nanything"` was **accepted**, because the SDK's
validator uses Ruby regex, where those anchors match at line breaks.

**Change:** the spec and decisions were changed to call for ECMA regex mode in the validator plus `\A…\z`
checks in the business layer (D-8), to be coded in later steps. The same run showed that result validation
is off by default and that exceptions become protocol errors (D-9).

**What I decided:** the SDK also answers bad arguments with its own plain text. Offered one error shape or
two, I chose one, accepting an override of a private SDK method (D-10).

**Independent checks:** the same value tested with and without the setting (accepted, then rejected);
`json_schemer` and server source read in the installed gems; a second process showed that a held write
lock makes others wait, and raise `StatementTimeout` if the wait is too long.

### 2.3 Coding the schema and seed data

**Context and prompt:** "Start step 3: the database schema, the seed data for both nonprofits, and the rake
db:reset command."

**Result:** Claude wrote the schema with database-level guards (a fund cannot be overspent; a request
cannot point outside its nonprofit), the seed data, the reset task and their tests.

**Independent checks:** 10 tests against a real SQLite file passed and lint was clean; `rake db:reset` run
twice gave the same 16 rows, with a fund balance changed in between.

## 3. Debugging or verification

### 3.1 A contradiction in the specification

**Context and prompt:** "start step 4", with tests written from the spec's acceptance criteria.

**What happened:** one of 49 tests failed. The spec contradicted itself: §3 applied the 500-character limit
on `purpose` after trimming, while the §5 schema applied it to the text as sent. Claude had written the
code from one and the test from the other.

**Change:** the limit counts the text as sent; spec §3 and §9 updated.

**Independent checks:** to show the safety tests can fail, two rules were broken in a scratch copy.
Removing the nonprofit scoping failed 4 tests; letting case workers approve failed 3.

### 3.2 Competing approvals

**Context and prompt:** "Start step 5, the competing-approval tests across separate processes."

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
different keys create two requests; now a stated limitation (D-11). I also asked "Where is the write lock
enforced?" The answer showed that the code relied on ActiveRecord to lock at the start of a transaction
and that no test checked it, so one was added.

**Once the MCP server existed** I asked for AC-5 to be validated again. The race tests now drive real
`bin/server` processes and passed 10 runs out of 10. With the guards removed, both the $500 and $1,000
funds still went to -$500, so the tests can still fail. Later the lock was made to come late in a scratch
copy: the lock test and all six race tests failed. A first attempt, through a connection setting, changed
nothing and so proved nothing.

### 3.3 A failure nobody had tested, and the reset bug

**Context and prompt:** "Start step 7: bin/demo, the MCP client configuration, the README, the
requirement-to-test table and traceability. I spent around 3 hours in total."

**What happened:** filling in the table showed that "a failed call changes nothing" was tested for refused
calls, but not for a write that fails halfway. Claude added that test. Checking a claim for the README also
showed that a server left running through `rake db:reset` kept writing to the deleted file.

**Independent checks:** the new test fails when the transaction is removed in a scratch copy; the reset
behaviour was reproduced with a live server and first recorded as a limitation.

**What I decided:** the reset rebuilds the tables inside the same file (D-14). Both new reset tests fail
against weakened code.

### 3.4 Checking the work against the brief

**Context and prompt:** "check the brief and make sure we align with it totally."

**What happened:** the fresh install in AC-17 had never been run; condensing had dropped rules from the
specification (payment references are case-sensitive, when a retried create counts as the same request,
what committed and paid mean); one tool description differed from the specification; the reset task still
said it deleted the database; the README did not say which Ruby version is needed.

**What I decided or corrected:** I asked for this file to follow the brief's three headings, because the
planning part said too little.

**Change:** those gaps are fixed, with a new test for the case-sensitive references.

**Independent checks:** a clean clone ran install, reset, tests, lint and demo; a script compared SPEC §5
with what a running server lists; the first specification was read from git next to the current one.

### 3.5 The setup instructions

**Context and prompt:** "Is read me clear enough for a new user to understand the setup instructions?"

**What happened:** pasted into zsh, the macOS default, four of the README's six commands failed, because
Claude had put `#` comments after them. Its earlier clean-clone checks had not pasted the lines as written.

**What I decided:** numbered steps with the explanations outside the code blocks, rather than only moving
the comments.

**Independent checks:** each command pasted into zsh on a fresh clone, ending without errors and with the
output the README describes.
