# Requirements to code and tests

IDs come from [SPEC.md](SPEC.md). Code is in `lib/community_bridge/` unless a path is given. A test named
`test_acN_…` covers acceptance criterion AC-N; the second table says which files hold it.

| ID | Requirement | Implemented in | Tested by |
|---|---|---|---|
| FR-1 | Submit a request | `service.rb` `create_request` | AC-1, AC-11 |
| FR-2 | Approve | `service.rb` `approve_request` | AC-1, AC-11 |
| FR-3 | Reject | `service.rb` `reject_request` | AC-2, AC-11 |
| FR-4 | Record a payment | `service.rb` `record_payment` | AC-1, AC-7, AC-11 |
| FR-5 | Retrieve requests and statuses | `queries.rb` `get_request`, `list_requests` | AC-1, AC-11, `test_requests_are_listed_oldest_first_and_filtered_by_status` |
| FR-6 | Funding summaries | `queries.rb` `get_funding_summary` | AC-1, AC-12 |
| FR-7 | Look up participants and funds | `queries.rb` `list_participants`, `list_funds` | AC-1, AC-11, AC-12 |
| BR-1 | Only the allowed transitions | `service.rb`, the status `case` in each write | AC-1, AC-10 |
| BR-2 | Approval reserves; submit and reject change no funding | `service.rb` `approve` | AC-2, AC-3, `test_a_request_larger_than_the_fund_can_be_submitted_but_not_approved` |
| BR-3 | Full payment, once, committed to paid | `service.rb` `pay` | AC-1, AC-7, `test_paid_money_stays_unavailable` |
| BR-4 | Never overspent | `service.rb` `write`, `approve`; `db/schema.rb` `fund_not_overspent` | AC-3, AC-4, AC-5, AC-6, `test_database_refuses_to_overspend_a_fund` |
| BR-5 | Positive USD, exact to the cent | `money.rb` | AC-4, AC-14, `test_reads_decimal_text_as_exact_cents`, `test_fund_counters_match_the_requests` |
| BR-6 | No edits after submission | no edit method or tool exists | `test_ac16_tools_are_discoverable_with_both_schemas_and_no_way_to_edit_a_request` |
| BR-7 | Retries never duplicate | `service.rb` `replay_create`, `replay_payment`; unique indexes | AC-6, AC-7, AC-8, AC-9, `test_database_refuses_a_reused_idempotency_key_or_payment_reference` |
| BR-8 | A refused or failed call changes nothing | `service.rb` `write`, one transaction | AC-10, AC-11, AC-14, `test_br8_a_write_that_fails_halfway_leaves_the_fund_as_it_was`, `test_a_write_lock_held_elsewhere_gives_busy_and_changes_nothing` |
| SEC-1 | Identity from configuration | `policy.rb` `resolve`; `bin/server` | AC-13 |
| SEC-2 | Actions limited by role | `policy.rb` `PERMISSIONS` | AC-11 (every role against every tool), `test_role_is_checked_before_the_record_is_looked_up` |
| SEC-3 | Own nonprofit only | `service.rb` `own`, `find`; `db/schema.rb` composite keys | AC-12, `test_database_refuses_another_nonprofits_participant_or_fund` |
| SEC-4 | Input grants nothing | `tools.rb`, no identity arguments | AC-14 (extra `nonprofit_id`), AC-15 |
| NFR-1 | Tools with schemas and structured results | `tools.rb`, `schemas.rb`, `mcp_server.rb` | AC-14, AC-16, `test_business_refusals_reach_the_client_with_their_codes` |
| NFR-2 | Data persists | `db.rb` | AC-17, `test_data_survives_reconnecting` |
| NFR-3 | Separate setup; two nonprofits | `Rakefile` `db:reset`; `db/seeds.rb` | AC-17, `test_reset_restores_exactly_the_seed_data`, `test_a_reader_sees_the_old_data_until_the_reset_is_complete`, `test_seed_funds_and_participants_match_the_spec`, `test_the_server_never_creates_a_database` |
| NFR-4 | stdio; no logs on stdout | `bin/server`; `mcp_server.rb` `log` | AC-16 |
| NFR-5 | Dependencies pinned and documented | `Gemfile`, `Gemfile.lock`, README | no test (see "Not run") |

| Criteria | Test files in `test/` |
|---|---|
| AC-1, 14 | `service_test.rb`, `mcp_e2e_test.rb` |
| AC-2, 3, 4, 10 | `service_test.rb` |
| AC-5, 6 | `concurrency_test.rb` |
| AC-7, 8, 9 | `service_test.rb`, `concurrency_test.rb` |
| AC-11, 12, 15 | `permissions_test.rb` |
| AC-13 | `permissions_test.rb`, `mcp_e2e_test.rb` |
| AC-16, 17 | `mcp_e2e_test.rb` |

## Competing approvals

Each stdio client runs its own server process, so the guard has to be in the database. Every write is one
transaction that takes SQLite's write lock before reading (`BEGIN IMMEDIATE`). A second caller waits,
then reads the new state and gets a replay or a refusal. Inside the transaction the fund is updated only
if enough is available, and a CHECK constraint is the last resort.

`concurrency_test.rb` starts one `bin/server` per call and sends every call while the test holds the write
lock, so all are in flight when it is released. To show the tests can fail, guards were removed in a
scratch copy:

| Guards left | Six race tests |
|---|---|
| All | pass: 10 × $100 on $500 approves 5; 15 × $100 on $1,000 approves 10; both end at $0 available |
| Lock and CHECK (conditional update removed) | pass |
| CHECK only | 6 fail: extra callers get `INTERNAL`; one request is reserved 8 times ($2,400) |
| None | 6 fail: the $500 and $1,000 funds both end at -$500 available |

The write lock does the work. The conditional update is a spare that these tests cannot isolate.

## Results

19 December 2026, macOS, Ruby 3.3.0:

```
$ bundle exec rake test
68 runs, 486 assertions, 0 failures, 0 errors, 0 skips
$ bundle exec rubocop
27 files inspected, no offenses detected
$ bundle exec rake db:reset && bin/demo      # last line
Total   allocation 10500.00  committed 0.00  paid 300.00  available 10200.00
```

The race tests also passed 10 runs out of 10 when the server was built, and the three servers in
`.mcp.json` report "Connected" to Claude Code's `claude mcp get`.

**Not run:** install from the lock file in a fresh copy (the first part of AC-17); Linux; a desktop MCP
client; more than 15 competing calls; killing a server mid-write (this relies on SQLite's transaction
guarantees). HTTP and OAuth are out of scope.
