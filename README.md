# Community Bridge

A headless MCP server for a nonprofit's assistance requests. Case workers submit them, program managers
approve or reject, finance records simulated payments, and all three see requests and each fund's
committed, paid and available amounts. No UI, no real money.

## Setup and commands

Needs Ruby 3.3 and Bundler.

```sh
bundle install
bundle exec rake db:reset   # creates or rebuilds db/community_bridge.sqlite3 with the seed data
```

| Task | Command |
|---|---|
| Demo: discover tools, create, approve, pay, summarise | `bin/demo` (after a reset) |
| Tests, about a minute | `bundle exec rake test` |
| Lint | `bundle exec rubocop` |
| Server on stdio, logs on stderr | `CB_IDENTITY=bridge-manager bin/server` |

`CB_DATABASE` points the server, demo and reset at another file. The server never creates one.

## Identities and client configuration

`CB_IDENTITY` picks the staff member a server acts as.

| Role | Community Bridge | Northside Relief |
|---|---|---|
| Case worker | `bridge-caseworker` | `northside-caseworker` |
| Program manager | `bridge-manager` | `northside-manager` |
| Finance | `bridge-finance` | `northside-finance` |

[.mcp.json](.mcp.json) defines one server per Community Bridge role; Claude Code picks it up in this folder
(approve the servers if asked). Other clients need full paths, `command` your `ruby` and `args`
`bin/server`, as a desktop app may not have your Ruby on its `PATH`. The file gives one assistant all three roles to try the workflow; a real staff member's
configuration holds only their own.

## Dependencies and documents

Pinned in `Gemfile` and `Gemfile.lock`: `mcp` 1.14.0 (MCP SDK), `activerecord` 8.1.4.1, `sqlite3` 2.10.2, `rake` 13.4.2; for development,
`minitest` 6.1.0 and `rubocop` 1.93.0.

[Specification](docs/SPEC.md) (changes in §9) · [Plan](docs/PLAN.md) · [Decisions](docs/DECISIONS.md) ·
[Assumptions](docs/ASSUMPTIONS.md) · [Traceability](docs/TRACEABILITY.md) · [AI use](docs/AI_USAGE.md)

## Limitations

- A reset cannot repair a damaged database file: stop servers, delete `db/community_bridge.sqlite3*`, reset.
- A create retried with a new `idempotency_key` makes a second request.
- With no cancellation, an approved request that is never paid stays committed.
- Whoever can edit the configuration can act as any staff member. Production design: SPEC §8.
- A request's purpose could try to persuade an assistant holding a manager's permissions.
- One machine, one SQLite file. A write waiting over 5 seconds gets `BUSY`.
- Lists are not paginated. A server takes about 1.6 seconds to start.

**Deferred:** HTTP with OAuth, cancellations, refunds, partial payments, pagination, search, managing
participants, funds and staff, and a full audit log.

**Time spent:** about 3 hours.
