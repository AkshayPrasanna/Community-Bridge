# Requirements to code and tests

Code is in `lib/community_bridge/` unless a path is given. Tests are in `test/`, and one named `test_acN_…`
covers acceptance criterion AC-N.

| Requirements | Code | Criteria | Main tests |
|---|---|---|---|
| FR-1–4, BR-1–3 | `service.rb` | AC-1, 2, 3, 7, 10 | `test_ac1_create_approve_pay_follows_the_balance_table`<br>`test_ac2_rejecting_changes_no_funding`<br>`test_ac10_transitions_that_are_not_allowed` |
| FR-5–7 | `queries.rb` | AC-1, 12 | `test_requests_are_listed_oldest_first_and_filtered_by_status`<br>`test_ac1_summary_totals_cover_the_nonprofits_funds`<br>`test_ac12_northside_lists_and_totals_show_nothing_of_bridge` |
| BR-4, BR-7 | `service.rb`, `db/schema.rb` | AC-3–9 | `test_ac5_competing_approvals_cannot_overspend_a_fund`<br>`test_ac7_repeating_a_decision_or_payment_has_no_second_effect`<br>`test_ac9_retrying_a_create_returns_the_same_request` |
| BR-5 | `money.rb` | AC-4, 14 | `test_reads_decimal_text_as_exact_cents`<br>`test_ac4_the_whole_fund_can_be_approved_and_not_a_cent_more` |
| BR-6, NFR-1 | `tools.rb`, `schemas.rb`, `mcp_server.rb` | AC-10, 14, 16 | `test_ac16_tools_are_discoverable_with_both_schemas_and_no_way_to_edit_a_request`<br>`test_ac14_missing_mistyped_and_unexpected_arguments_use_the_one_error_shape` |
| BR-8 | `service.rb` | AC-10, 11, 14 | `test_br8_a_write_that_fails_halfway_leaves_the_fund_as_it_was` |
| SEC-1–4 | `policy.rb`, `service.rb`, `bin/server` | AC-11–15 | `test_ac13_a_missing_or_unknown_identity_stops_the_server`<br>`test_ac11_who_may_approve_request`<br>`test_ac12_another_nonprofits_ids_look_like_ids_that_do_not_exist`<br>`test_ac15_stored_text_grants_nothing` |
| NFR-2, NFR-3 | `db.rb`, `db/seeds.rb`, `Rakefile` | AC-17 | `test_ac17_data_survives_a_server_restart_and_reset_restores_the_seed`<br>`test_reset_restores_exactly_the_seed_data` |
| NFR-4 | `bin/server`, `mcp_server.rb` | AC-16 | `test_ac16_stdout_carries_only_json_rpc_and_the_log_goes_to_stderr` |
| NFR-5 | `Gemfile`, `Gemfile.lock` | AC-17 | no automated test: install on a clean clone (below) |

## Competing approvals

Each client runs its own server, so the guard is in the database: a write takes SQLite's write lock before
reading (`BEGIN IMMEDIATE`). Two more guards back it up: the fund is updated only if enough is still
available, and a database CHECK refuses an overspent fund. `concurrency_test.rb` sends every call while
holding the write lock, so all are in flight together. Weakened copies show the tests can fail:

```
guards left          six race tests
all                  pass
lock + CHECK         pass
CHECK only           6 fail: one request reserved 8 times ($2,400)
none                 6 fail: $500 and $1,000 funds end at -$500 available
lock taken late      6 fail: a call finishes while the database is locked; the write-lock test fails too
```

```
19 December 2026, Ruby 3.3.0
bundle exec rake test   69 runs, 490 assertions, 0 failures, 0 errors, 0 skips
bundle exec rubocop     27 files inspected, no offenses detected
bin/demo after reset    Total: committed 0.00, paid 300.00, available 10200.00
race tests, repeated    10 of 10 runs passed
claude mcp get          .mcp.json servers: Connected
clean clone (AC-17)     bundle install, db:reset, test, rubocop, demo: all passed
SPEC §5 and tools/list  9 tools, no differences
acceptance criteria     all 17 run; none failed or skipped
```
