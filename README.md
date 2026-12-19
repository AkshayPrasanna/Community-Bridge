# Community Bridge

A headless MCP server for a nonprofit's assistance requests and grant funds: Ruby 3.3, SQLite, stdio.

Needs Ruby 3.3.0 and Bundler 2.5.

```sh
bundle install
bundle exec rake db:reset                  # creates or rebuilds the database with seed data
bin/demo                                   # MCP client: discover, create, approve, pay, summarise
bundle exec rake test                      # about a minute
bundle exec rubocop                        # lint
CB_IDENTITY=bridge-manager bin/server      # logs on stderr; CB_DATABASE picks another file
```

**Identities:** `bridge-` or `northside-` followed by `caseworker`, `manager` or `finance`.

**Client configuration:** [.mcp.json](.mcp.json) defines the three Community Bridge roles for Claude Code.
Other clients need full paths to `ruby` and `bin/server`. A real user's configuration should hold only
their own role.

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
