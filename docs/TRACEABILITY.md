# Requirements to code and tests

Tests named `test_acN_…` cover AC-N. Code is in `lib/community_bridge/` unless a path is given.

| Requirements | Code | Tests |
|---|---|---|
| FR-1–4, BR-1–3 | `service.rb` | AC-1, 2, 3, 7, 10 |
| FR-5–7 | `queries.rb` | AC-1, 12 |
| BR-4, BR-7 | `service.rb`, `db/schema.rb` | AC-3–9 |
| BR-5 | `money.rb` | AC-4, 14, `money_test.rb` |
| BR-6, NFR-1 | `tools.rb`, `schemas.rb`, `mcp_server.rb` | AC-10, 14, 16 |
| BR-8 | `service.rb` | AC-10, 11, 14, `test_br8_a_write_that_fails_halfway_leaves_the_fund_as_it_was` |
| SEC-1–4 | `policy.rb`, `service.rb`, `bin/server` | AC-11, 12, 13, 14, 15 |
| NFR-2, NFR-3 | `db.rb`, `db/seeds.rb`, `Rakefile` | AC-17, `database_test.rb` |
| NFR-4 | `bin/server`, `mcp_server.rb` | AC-16 |
| NFR-5 | `Gemfile`, `Gemfile.lock` | install on a clean clone (below) |

## Competing approvals

Each client runs its own server, so the guard is in the database: a write takes SQLite's write lock before
reading (`BEGIN IMMEDIATE`). `concurrency_test.rb` sends every call while holding that lock, so all are in
flight together. Weakened copies show the tests can fail:

```
guards left          six race tests
all                  pass
lock + CHECK         pass
CHECK only           6 fail: one request reserved 8 times ($2,400)
none                 6 fail: $500 and $1,000 funds end at -$500 available
lock taken late      6 fail: a call finishes while the database is locked; the write-lock test fails too
```

```
19 December 2026, macOS, Ruby 3.3.0
bundle exec rake test   69 runs, 490 assertions, 0 failures, 0 errors, 0 skips
bundle exec rubocop     27 files inspected, no offenses detected
bin/demo after reset    Total: committed 0.00, paid 300.00, available 10200.00
race tests, repeated    10 of 10 runs passed
claude mcp get          .mcp.json servers: Connected
clean clone (AC-17)     bundle install, db:reset, test, rubocop, demo: all passed
SPEC §5 and tools/list  9 tools, no differences
acceptance criteria     all 17 run; none failed or skipped
```
