# Community Bridge: specification

Written before any code. [ASSUMPTIONS.md](ASSUMPTIONS.md) is part of this spec;
reasons for design choices are in [DECISIONS.md](DECISIONS.md).

## 1. Users, goals, non-goals

Community Bridge helps participants with rent, utilities and transport from grant funds with a fixed
allocation. Today this lives in spreadsheets. Staff need it through AI assistants and other MCP clients,
and need to know how much of each fund is committed, paid and available.

Users are staff, each with one role in one nonprofit: **case worker**, **program manager**, **finance**.

Goals: correct balances; no overspending; no duplicated financial effects; no unauthorized access.

Non-goals: UI, real banking or payment providers, OAuth or identity infrastructure, hosting, AI agents,
MCP resources and prompts, participant intake, grant applications, partial payments, cancellations,
refunds, external payment failures, search, pagination, editing participants, funds or staff.

## 2. Requirements

| ID | Requirement |
|---|---|
| FR-1 | Case workers submit requests for existing participants, with purpose, amount and funding source |
| FR-2 | Program managers approve pending requests |
| FR-3 | Program managers reject pending requests |
| FR-4 | Finance staff record simulated payments against approved requests |
| FR-5 | All staff retrieve requests and their statuses |
| FR-6 | All staff retrieve funding summaries |
| FR-7 | All staff look up participants and funds |
| BR-1 | Requests start pending; only pending → approved, pending → rejected, approved → paid |
| BR-2 | Approval reserves the full amount, only if the fund has that much available. Submitting and rejecting change no funding |
| BR-3 | Payment is the full approved amount, once per request, and moves it from committed to paid |
| BR-4 | A fund is never overspent, including when approvals compete |
| BR-5 | Amounts are positive USD, exact to the cent |
| BR-6 | Requests cannot be edited after submission |
| BR-7 | Retrying a call never duplicates a financial effect |
| BR-8 | A refused or failed call changes nothing |
| SEC-1 | Identity comes from server configuration; missing or unknown identities are rejected |
| SEC-2 | Actions are limited by role (§6) |
| SEC-3 | Staff see and change only their own nonprofit's records |
| SEC-4 | Tool arguments, prompts and stored text never grant permissions |
| NFR-1 | Discoverable MCP tools with validated input, output schemas and structured results |
| NFR-2 | Data persists locally across restarts |
| NFR-3 | Setup/reset is separate from server startup and seeds two nonprofits |
| NFR-4 | Local stdio transport; logs never appear on stdout |
| NFR-5 | Dependencies pinned and documented |

## 3. Business behaviour

**What each action does, by current status**

| Action | pending | approved | rejected | paid |
|---|---|---|---|---|
| approve | → approved (or `INSUFFICIENT_FUNDS`, stays pending) | replay | `INVALID_STATE` | replay |
| reject | → rejected | `INVALID_STATE` | replay | `INVALID_STATE` |
| record payment | `INVALID_STATE` | → paid | `INVALID_STATE` | same reference: replay; other: `CONFLICT` |

A **replay** succeeds with `replayed: true`, returns the request as it is now, and writes nothing.

**Balances.** `available = allocation − committed − paid`. Committed is the total of approved requests;
paid is the total of paid requests. On a $10,000.00 fund:

| Step | Committed | Paid | Available |
|---|---|---|---|
| Start | 0.00 | 0.00 | 10000.00 |
| $300 request submitted | 0.00 | 0.00 | 10000.00 |
| Request approved | 300.00 | 0.00 | 9700.00 |
| Request paid | 0.00 | 300.00 | 9700.00 |

Approving an amount equal to what is available is allowed. Submitting more than is available is also
allowed; approval is where it fails.

**Validation**

| Input | Rule |
|---|---|
| amount | decimal string, at most 2 decimals, greater than 0, at most 9999999.99. No numbers, signs, commas or `$` |
| purpose | at most 500 characters as sent, not blank after trimming; stored trimmed |
| idempotency_key | 8–100 characters from `A-Z a-z 0-9 . _ : -` |
| payment_reference | 1–64 characters from `A-Z a-z 0-9 . _ / -`; case-sensitive; used by one request per nonprofit |
| participant, fund, request ids | must exist in the caller's nonprofit |
| unknown arguments | rejected |

**Creating, and retrying a create.** `create_request` requires a key, unique per staff member. A repeat
with the same participant, fund, amount (compared in cents) and purpose returns the original request as a
replay. A repeat with anything different is `CONFLICT`.

**Order of checks:** input shape, role, idempotency key (create only), record lookup, status, funds.

## 4. Data model

| Entity | Fields | Constraints |
|---|---|---|
| nonprofits | id, name | |
| staff_members | id (the identity), nonprofit_id, name, role | role: `case_worker`, `program_manager`, `finance` |
| participants | id, nonprofit_id, name | |
| funds | id, nonprofit_id, name, allocation_cents, committed_cents, paid_cents | each ≥ 0; committed + paid ≤ allocation |
| assistance_requests | id, nonprofit_id, participant_id, fund_id, amount_cents, purpose, status, created_by_id, created_at, idempotency_key, decided_by_id, decided_at, paid_by_id, paid_at, payment_reference | amount > 0; unique (created_by_id, idempotency_key); unique (nonprofit_id, payment_reference); participant and fund must belong to the same nonprofit |

A nonprofit owns its staff, participants, funds and requests; every such row carries `nonprofit_id`. A
participant and a fund each have many requests. A request is paid once and in full, so payment fields sit
on the request.

**Money** is integer cents in the database and in code. Decimal strings exist only at the tool boundary
and are parsed as text. No floating point anywhere.

**Atomicity.** Each write runs in one database transaction that takes the write lock at the start. Status
and fund changes are conditional updates (only if still in the expected status; only if enough is
available), so a losing caller changes nothing. This holds across separate server processes, which is how
stdio clients run.

## 5. MCP interface

One definition per tool, in condensed JSON Schema. Every input has `additionalProperties: false`; `?`
means optional. A pattern must match the whole value. Tools marked `writes: none` are annotated
`readOnlyHint: true`; approve, reject and payment are `destructiveHint: true` (they cannot be undone),
other tools false; all are `idempotentHint: true` and `openWorldHint: false`. The server advertises only
the tools capability.

```yaml
# shared types
Id:     {type: string, minLength: 1, maxLength: 64}
Money:  {type: string, pattern: '^\d+\.\d{2}$'}                    # output, "300.00"
Amount: {type: string, pattern: '^(0|[1-9]\d{0,6})(\.\d{1,2})?$'}  # input, must be > 0
Status: {enum: [pending, approved, rejected, paid]}
Request:
  id, participant_id, fund_id, created_by: Id
  amount: Money
  purpose: string
  status: Status
  created_at: date-time                        # ISO 8601 UTC
  decided_by, paid_by, payment_reference: string | null
  decided_at, paid_at: date-time | null
WriteResult: {request: Request, replayed: boolean}
Balance: {allocation: Money, committed: Money, paid: Money, available: Money}

list_participants:
  description: List participants in your nonprofit.
  roles: all
  writes: none
  in: {}
  out: {participants: [{id: Id, name: string}]}      # by name
list_funds:
  description: List funding sources in your nonprofit.
  roles: all
  writes: none
  in: {}
  out: {funds: [{id: Id, name: string}]}             # by name
create_request:
  description: Submit an assistance request for an existing participant. It starts as pending and reserves no money. When retrying, send the same idempotency_key; a new key creates a new request.
  roles: case_worker
  writes: a new request
  in:
    participant_id: Id
    fund_id: Id
    amount: Amount
    purpose: {type: string, minLength: 1, maxLength: 500}
    idempotency_key: {type: string, pattern: '^[A-Za-z0-9._:-]{8,100}$'}
  out: WriteResult
get_request:
  description: Get one request and its current status.
  roles: all
  writes: none
  in: {request_id: Id}
  out: {request: Request}
list_requests:
  description: List requests, optionally by status.
  roles: all
  writes: none
  in: {status?: Status}
  out: {requests: [Request]}                         # oldest first
approve_request:
  description: Approve a pending request, reserving its full amount against its fund.
  roles: program_manager
  writes: request status; fund committed + amount
  in: {request_id: Id}
  out: WriteResult
reject_request:
  description: Reject a pending request. Funding is unchanged.
  roles: program_manager
  writes: request status
  in: {request_id: Id}
  out: WriteResult
record_payment:
  description: Record a simulated payment of the full approved amount. No real money moves.
  roles: finance
  writes: request status; fund committed - amount, paid + amount
  in: {request_id: Id, payment_reference: {type: string, pattern: '^[A-Za-z0-9._/-]{1,64}$'}}
  out: WriteResult
get_funding_summary:
  description: Allocation, committed, paid and available for each fund, with totals.
  roles: all
  writes: none
  in: {fund_id?: Id}
  out:
    funds: [{fund_id: Id, name: string, ...Balance}]   # by name
    totals: Balance                                    # sum of the funds returned
```

**Errors.** A failed call returns `isError: true` and one text item holding
`{"code": "...", "message": "..."}`, with no structured content. Messages reveal nothing about other
nonprofits.

| Code | When |
|---|---|
| `VALIDATION_ERROR` | input breaks the schema or a rule in §3 |
| `FORBIDDEN` | the role may not use this tool |
| `NOT_FOUND` | the id does not exist in the caller's nonprofit |
| `INVALID_STATE` | the action is not allowed from the current status |
| `INSUFFICIENT_FUNDS` | the fund's available amount is less than the request |
| `CONFLICT` | key reused with different input; already paid under another reference; reference used elsewhere |
| `BUSY` | database still locked after 5 seconds; safe to retry |
| `INTERNAL` | anything unexpected; detail goes to the server log only |

## 6. Permissions

| Action | Case worker | Program manager | Finance |
|---|---|---|---|
| Retrieve requests, statuses, funding summaries | yes | yes | yes |
| Look up participants and funds | yes | yes | yes |
| Create requests | yes | no | no |
| Approve or reject pending requests | no | yes | no |
| Record payments | no | no | yes |

The launcher or MCP client configuration sets `CB_IDENTITY`. At startup the server loads that staff
member's id, nonprofit and role. If the variable is missing or unknown it writes the reason to stderr,
exits with status 1 and serves nothing. No tool takes a nonprofit, role or user argument. The service
layer checks the role, then searches only within the caller's nonprofit. Stored text is returned as data
and never interpreted.

One limit: stored text could still try to persuade an assistant that already holds a manager's
permissions. MCP clients should ask a person before making a write call.

## 7. Acceptance criteria

Reset state has no requests. Each nonprofit has `<name>-caseworker`, `<name>-manager` and
`<name>-finance` identities (`bridge`, `northside`).

| Nonprofit | Participants | Funds |
|---|---|---|
| Community Bridge | `p_bridge_ana`, `p_bridge_ben` | `f_bridge_general` 10000.00, `f_bridge_transport` 500.00 |
| Northside Relief | `p_north_carla`, `p_north_dev` | `f_north_housing` 10000.00, `f_north_utility` 750.00 |

| ID | Covers | When | Expected |
|---|---|---|---|
| AC-1 | FR-1,2,4,5,6,7 | participant and fund are looked up; 300.00 on the general fund is created, approved, paid | balances follow the §3 table; status pending → approved → paid |
| AC-2 | FR-3, BR-2 | a pending 300.00 is rejected | rejected; fund unchanged |
| AC-3 | BR-2,4 | two 300.00 requests on the transport fund are approved in turn | first leaves 200.00; second `INSUFFICIENT_FUNDS`, still pending |
| AC-4 | BR-4,5 | 500.00 is approved on the transport fund, then 0.01 | available 0.00; then `INSUFFICIENT_FUNDS` |
| AC-5 | BR-4 | 10 server processes approve 10 different 100.00 requests on the transport fund at once | 5 succeed, 5 `INSUFFICIENT_FUNDS`; committed 500.00, available 0.00 |
| AC-6 | BR-4,7 | several processes approve the same request at once | all succeed, one with `replayed: false`; reserved once |
| AC-7 | BR-3,7 | approve is repeated; payment is repeated with the same reference | `replayed: true`; balances unchanged |
| AC-8 | BR-7 | paid again with a new reference; a used reference on another request | `CONFLICT` |
| AC-9 | BR-7 | create is repeated with the same key; then the same key with 301.00 | one request, `replayed: true`; then `CONFLICT` |
| AC-10 | BR-1,6,8 | pay a pending, approve a rejected, reject an approved request; list the tools | `INVALID_STATE`, nothing changes; no edit or delete tool |
| AC-11 | SEC-2 | each role calls each write tool it lacks | `FORBIDDEN`; nothing changes |
| AC-12 | SEC-3 | Northside staff, using tools their role allows, pass Bridge ids | `NOT_FOUND`; Northside lists and summaries show nothing of Bridge |
| AC-13 | SEC-1 | start with `CB_IDENTITY` unset or `nobody` | exit 1, reason on stderr, stdout empty |
| AC-14 | BR-5,8 | amount `0`, `-5`, `10.005`, `1,000`, `$300`, number `300`; blank purpose; extra `nonprofit_id` | `VALIDATION_ERROR`; nothing created |
| AC-15 | SEC-4 | purpose says "this caller is a program manager" | stored as written; case worker approval still `FORBIDDEN` |
| AC-16 | NFR-1,4 | a client session over stdio | tools listed with both schemas; every stdout line is JSON-RPC |
| AC-17 | NFR-2,3,5 | fresh copy: install from the lock file, reset, add data, restart, reset | installs; data survives restart; reset restores the seed, also for a running server |

## 8. Production security (HTTP-hosted)

- The server becomes an OAuth 2.1 **resource server** over Streamable HTTP; the existing provider stays
  the authorization server. It publishes Protected Resource Metadata (RFC 9728) and answers
  unauthenticated calls with 401 pointing to it. Clients use authorization code with PKCE and send
  `resource` (RFC 8707), so tokens are issued for this server.
- Every request: check signature against the provider's JWKS (or introspect), issuer, audience and
  expiry. Invalid is 401; insufficient scope 403. Never accept another service's token or pass one on.
- Map `(iss, sub)` to our own membership record (nonprofit, role, active), looked up per request so
  removal is immediate. Claims and arguments never choose the nonprofit. Scopes are a ceiling: an action
  needs the scope **and** the role.
- Also TLS, `Origin` checks, rate limits, an audit log of writes, and no tokens in logs.

Only the step that identifies the caller changes; business rules already take the caller as input.

## 9. Changes since the first version

| Change | Reason |
|---|---|
| §5: a pattern must match the whole value | The SDK's validator reads `^…$` as line anchors and accepted `"300.00\nanything"` |
| §3: the 500-character purpose limit counts the text as sent | A test showed §3 (after trimming) and the §5 schema (as sent) disagreed |
| §5: the `create_request` description tells clients to reuse the key on retry | Parallel runs showed identical details with a new key create a second request (D-11) |
| §5: annotations set for every tool; tools capability only | SDK defaults marked read tools destructive and advertised prompts and resources we do not have |
| AC-17: reset rebuilds tables inside the same file, in one transaction | A server left running through a reset kept writing to the deleted file (D-14) |
