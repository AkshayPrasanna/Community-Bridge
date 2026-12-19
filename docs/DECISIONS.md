# Decisions

| # | Decision | Alternatives | Why |
|---|---|---|---|
| D-1 | Plain Ruby, official `mcp` gem, ActiveRecord, SQLite | Rails 8.1; Python; TypeScript | Familiar models and transactions, no unused web stack |
| D-2 | Safe replay | Error on repeats; idempotency keys on all writes | A client that lost a response can simply retry |
| D-3 | `committed`/`paid` counters on the fund, with a CHECK | Sum requests on read; ledger | The database itself refuses overspending |
| D-4 | Decimal strings in tools, cents in storage | Integer cents in tools | `300` meaning $300 cannot silently become $3.00 |
| D-5 | Write-locking transaction plus conditional updates | Optimistic locking; in-process mutex | Each stdio client is its own process. The CHECK alone allows double reservation |
| D-6 | Identity resolved at startup from `CB_IDENTITY` | Check every call | Smallest fail-closed option; production resolves per request (SPEC §8) |
| D-7 | Errors as JSON text with `isError` | Error shape in each output schema | Clients may validate structured content against the success schema |
| D-8 | Validator in ECMA regex mode; business layer re-checks with `\A…\z` | Business layer only | The published schema should mean what it says |
| D-9 | Validate results; rescue inside each tool | SDK defaults | Defaults skip result checks and turn exceptions into protocol errors |
| D-10 | Override the SDK's private `error_tool_response` for one `{code, message}` error shape | Keep its plain text | Clients handle one shape; version pinned, AC-14 tests it |
| D-11 | Duplicates recognised only by `idempotency_key` | Refuse or flag matching requests | Never blocks a genuine repeat; a new key creates a second request |
| D-12 | `bin/demo` uses the local database with a fixed key and reference | Temporary database; new key each run | Results can be inspected; a second run only replays |
| D-13 | `.mcp.json` has one server per role | One identity; placeholder paths | The workflow needs three roles; works in Claude Code unedited |
| D-14 | Reset rebuilds tables in the same file, in one transaction | Delete the file; detect a replaced file | Running servers see new data instead of writing to a deleted file. A damaged file is deleted by hand |
