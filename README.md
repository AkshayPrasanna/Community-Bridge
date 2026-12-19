# Community Bridge

A headless MCP server for a nonprofit's assistance requests. Case workers submit them, program managers
approve or reject, finance records simulated payments, and all three can see requests and what each fund
has committed, paid and available. No UI and no real money.

## Setup and commands

Needs Ruby 3.3 and Bundler.

```sh
bundle install
bundle exec rake db:reset   # deletes and rebuilds db/community_bridge.sqlite3 with the seed data
```

| Task | Command |
|---|---|
| Demo: discover tools, create, approve, pay, summarise | `bin/demo` (after a reset) |
| Tests (about a minute; they start real server processes) | `bundle exec rake test` |
| Lint | `bundle exec rubocop` |
| Server on stdio; logs go to stderr | `CB_IDENTITY=bridge-manager bin/server` |

The server never creates a database. `CB_DATABASE` points the server, demo and reset at another file.

## Identities and client configuration

`CB_IDENTITY` decides who a server acts as; role and nonprofit come from the database.

| Role | Community Bridge | Northside Relief |
|---|---|---|
| Case worker | `bridge-caseworker` | `northside-caseworker` |
| Program manager | `bridge-manager` | `northside-manager` |
| Finance | `bridge-finance` | `northside-finance` |

[.mcp.json](.mcp.json) defines one server per Community Bridge role, and Claude Code picks it up when
started in this folder (approve the servers if asked). In other clients use full paths: `command` is your
`ruby` and `args` is `bin/server`, because a desktop app may not have your Ruby on its `PATH`.

That file gives one assistant all three roles so the workflow can be tried. A real staff member's
configuration should hold only their own entry.

## Dependencies

Pinned in `Gemfile` and `Gemfile.lock`: `mcp` 1.14.0 (official MCP Ruby SDK), `activerecord` 8.1.4.1
(models, transactions), `sqlite3` 2.10.2 (storage), `rake` 13.4.2 (tasks); for development, `minitest`
6.1.0 and `rubocop` 1.93.0.

## Documents

[Specification](docs/SPEC.md) (written before the code; changes in §9) · [Plan](docs/PLAN.md) ·
[Decisions](docs/DECISIONS.md) · [Assumptions](docs/ASSUMPTIONS.md) ·
[Requirements to code and tests](docs/TRACEABILITY.md) · [How AI was used](docs/AI_USAGE.md)

## Limitations

- A reset deletes the database file, so restart running servers and MCP clients afterwards. One left
  running keeps using the deleted file: its calls report success and the data is lost.
- A create retried with a new `idempotency_key` makes a second request.
- An approved request that will never be paid stays committed, because there is no cancellation.
- Identity is whatever the launcher says: whoever can edit the configuration can act as any staff member.
  The production design is in SPEC §8.
- A request's purpose could try to persuade an assistant that holds a manager's permissions, so clients
  should ask a person before write calls.
- One machine and one SQLite file. Writes take turns, and after 5 seconds of waiting a caller gets `BUSY`.
- Lists are not paginated. A server takes about 1.6 seconds to start.

**Deferred:** HTTP transport with OAuth, cancellations, refunds and partial payments, pagination and
search, managing participants, funds and staff, and a full audit log.

**Time spent:** about 3 hours.
