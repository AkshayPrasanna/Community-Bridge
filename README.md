# Community Bridge

A headless MCP server for a nonprofit's assistance requests and grant funds: Ruby 3.3, SQLite, stdio.

## 1. Set up

You need Ruby 3.3.0 and Bundler 2.5, which ships with it. With rvm or rbenv, `.ruby-version` selects the
version. Run every command from the project folder.

```sh
bundle install
bundle exec rake db:reset
```

The second command creates the database with seed data and prints `Database reset:` and its path. Run it
again whenever you want to start over.

## 2. Check that it works

```sh
bin/demo
bundle exec rake test
bundle exec rubocop
```

- `bin/demo` is an MCP client that lists the tools, then creates, approves and pays a $300 request. Right
  after a reset it ends with $300.00 paid and $10,200.00 available.
- The tests take about a minute and end with `0 failures`.
- The lint check ends with `no offenses detected`.

## 3. Run the server

```sh
CB_IDENTITY=bridge-manager bin/server
```

It prints `community-bridge: serving bridge-manager (program_manager, np_bridge) on stdio` and then waits
for an MCP client. It is not stuck. Press Ctrl-D to stop it.

`CB_IDENTITY` is the staff member you act as: `bridge-` or `northside-` followed by `caseworker`, `manager`
or `finance`. To use another database file, set `CB_DATABASE` for both the reset and the server.

## 4. Connect Claude Code

[.mcp.json](.mcp.json) already defines the case worker, program manager and finance staff of Community
Bridge.

1. After step 1, start `claude` in the project folder.
2. Approve the three `community-bridge-` servers when asked.
3. Type `/mcp` to check they are connected, then ask, for example, "Show the funding summary."

Other clients need full paths to `ruby` and `bin/server`, with `CB_IDENTITY` set. A real user's
configuration should hold only their own role.

## Project notes

**Pinned dependencies** (`Gemfile.lock`): `mcp` 1.14.0, `activerecord` 8.1.4.1, `sqlite3` 2.10.2, `rake`
13.4.2, `minitest` 6.1.0, `rubocop` 1.93.0.

**Documents:** [specification](docs/SPEC.md), [plan](docs/PLAN.md), [decisions](docs/DECISIONS.md),
[assumptions](docs/ASSUMPTIONS.md), [traceability and results](docs/TRACEABILITY.md),
[AI use](docs/AI_USAGE.md).

**Limitations:** a new `idempotency_key` makes a second request. With no cancellation, an unpaid approval
stays committed. Anyone who can edit the configuration can act as any staff member (production design:
SPEC §8). Reset cannot repair a damaged file: delete `db/community_bridge.sqlite3*` first. One machine,
unpaginated lists, about 1.6 seconds of server startup. Tried on macOS only, and not with a desktop MCP
client.

**Deferred:** HTTP with OAuth, cancellations, refunds, partial payments, pagination, administration of
participants, funds and staff, a full audit log.

**Time spent:** about 3 hours.
