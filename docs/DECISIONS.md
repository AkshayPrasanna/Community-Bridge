# Decisions

| # | Decision | Alternatives | Why |
|---|---|---|---|
| D-1 | Plain Ruby, official `mcp` gem, ActiveRecord, SQLite | Minimal Rails 8.1 app; Python; TypeScript | Keeps familiar models and transactions without an unused web stack |
| D-2 | Safe replay: create key, payment reference, repeat decisions succeed | Error on every repeat; idempotency keys on all writes | A client that lost a response can retry without guessing, with little extra code |
| D-3 | `committed`/`paid` counters on the fund with a database CHECK | Sum requests on read; ledger table | The database itself refuses overspending. Tests reconcile counters with requests |
| D-4 | Decimal strings in tools, integer cents in storage | Integer cents in tools | An assistant passing `300` for $300 cannot silently create a $3.00 request |
| D-5 | Write-locking transaction plus conditional updates | Optimistic lock column with retries; in-process mutex | Each stdio client is its own process, so a mutex protects nothing. Tests show the CHECK alone would still let one request be reserved eight times |
| D-6 | Identity resolved once at startup from `CB_IDENTITY` | Check on every call | Smallest fail-closed option. Production resolves per request (SPEC §8) |
| D-7 | Errors as JSON text with `isError`, no structured content | Error shape inside each output schema | Some clients validate structured content against the success schema |
| D-8 | Schema validator set to ECMA regex, and the business layer re-checks with `\A…\z` | Business layer only | The published schema should mean what it says; business rules are also used without MCP |
| D-9 | Turn on result validation; rescue errors inside each tool | SDK defaults | By default results are not checked and exceptions become protocol errors |
| D-10 | Argument errors use the same `{code, message}` shape, by overriding the SDK's private `error_tool_response` | Keep the SDK's plain text and document two shapes | Clients handle one shape. The SDK version is pinned and AC-14 tests it |
| D-11 | A duplicate is recognised only by its `idempotency_key`; the tool description says to reuse it | Refuse a create that matches an open request; accept it and flag the match | Never blocks a genuine repeat. Limitation: a new key creates a second request |
| D-12 | `bin/demo` uses the local database after a reset, with a fixed key and payment reference | A temporary database per run; a new key each run | What it wrote can be inspected, and a second run only replays |
| D-13 | `.mcp.json` defines one server per role | One identity; an example file with placeholder paths | The workflow needs three roles, and it works in Claude Code unedited |
| D-14 | Reset drops and rebuilds the tables inside the same file, in one transaction | Delete the file and ask for restarts; servers detect a replaced file | Running servers see the new data; with a deleted file they wrote into it and reported success. A damaged file must be deleted by hand |
| D-15 | Keep the full AI-usage, assumption and decision records in the repository, with no separate PDF | One combined PDF (built, then removed as too long); condense everything to about three pages | Nothing recorded is lost; the documentation is longer than the brief's three pages |
