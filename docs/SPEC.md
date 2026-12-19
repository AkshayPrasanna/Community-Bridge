# Community Bridge: specification

First written before any code (commit `6e53ce8`); §9 lists the changes. [ASSUMPTIONS](ASSUMPTIONS.md)
(open questions and assumptions) and [PLAN](PLAN.md) (ordered tasks, gates and delegated AI work) are part
of this specification. Reasons for the choices are in [DECISIONS](DECISIONS.md).

## 1. Users and goals

Staff of a nonprofit that pays participants' rent, utilities and transport from fixed grant funds, working
through MCP clients. Each has one role in one nonprofit: **case worker**, **program manager** or
**finance**. They submit a request, approve or reject it, record payment, and follow requests and balances.

**Goals:** correct committed, paid and available amounts; no overspending, duplicate financial effects or
unauthorized access.

**Non-goals:** UI, real banking, OAuth or identity infrastructure, hosting, AI agents, MCP resources and
prompts, participant intake, grant applications, partial payments, cancellations, refunds, external
payment failures, search, pagination, editing participants, funds or staff.

## 2. Requirements

**FR-1** Case workers submit requests (participant, purpose, amount, fund). **FR-2** Program managers
approve pending requests, **FR-3** or reject them. **FR-4** Finance records simulated payments on approved
requests. All staff retrieve **FR-5** requests and statuses, **FR-6** funding summaries and **FR-7**
participants and funds.

**BR-1** Requests start pending; only the §3 transitions. **BR-2** Approval reserves the full amount if
available; submit and reject change no funding. **BR-3** Payment is the full amount, once, from committed
to paid. **BR-4** No overspending, even when approvals compete. **BR-5** Positive USD, exact to the cent.
**BR-6** No edits after submission. **BR-7** Retries never duplicate a financial effect. **BR-8** Refused
or failed calls change nothing.

**SEC-1** Identity comes from server configuration; missing or unknown is rejected. **SEC-2** Actions are
limited by role (§6). **SEC-3** Only the caller's nonprofit. **SEC-4** Arguments, prompts and stored text
grant no permissions.

**NFR-1** Discoverable tools, validated input, output schemas, structured results. **NFR-2** Local
persistent storage. **NFR-3** Setup/reset separate from startup; two seeded nonprofits. **NFR-4** stdio,
with no logs on stdout. **NFR-5** Pinned, documented dependencies.

## 3. Business behaviour

| Action | pending | approved | rejected | paid |
|---|---|---|---|---|
| approve | → approved, or `INSUFFICIENT_FUNDS` | replay | `INVALID_STATE` | replay |
| reject | → rejected | `INVALID_STATE` | replay | `INVALID_STATE` |
| pay | `INVALID_STATE` | → paid | `INVALID_STATE` | same reference: replay; other: `CONFLICT` |

**Retries.** A replay returns the request as it is now, with `replayed: true`, and writes nothing. A create
repeating a staff member's `idempotency_key` is a replay if the participant, fund, amount (compared in
cents) and trimmed purpose match, otherwise `CONFLICT`.

**Budget.** `available = allocation − committed − paid`, where committed is the total of approved requests
and paid is the total of paid requests. On a $10,000 fund:

| Step | Committed | Paid | Available |
|---|---|---|---|
| $300 submitted | $0 | $0 | $10,000 |
| Approved | $300 | $0 | $9,700 |
| Paid | $0 | $300 | $9,700 |

**Validation** is in the §5 schemas, plus: amount above 0 and at most 2 decimals; purpose not blank after
trimming, stored trimmed; ids must be the caller's nonprofit's; a payment reference is case-sensitive and
covers one request in a nonprofit.
Submitting more than is available is allowed. Checks run in order: input, role, idempotency key, record,
status, funds.

## 4. Data model

```yaml
nonprofits:     {id, name}          # owns every other row through nonprofit_id
staff_members:  {id, nonprofit_id, name, role: case_worker | program_manager | finance}  # id = CB_IDENTITY
participants:   {id, nonprofit_id, name}                              # has many requests
funds:          {id, nonprofit_id, name, allocation_cents, committed_cents, paid_cents}
  # has many requests; each amount >= 0; committed + paid <= allocation
assistance_requests:
  {id, nonprofit_id, participant_id, fund_id, amount_cents, purpose, status, idempotency_key,
   created_by_id, created_at, decided_by_id, decided_at, paid_by_id, paid_at, payment_reference}
  # amount > 0; unique (created_by_id, idempotency_key) and (nonprofit_id, payment_reference);
  # participant and fund belong to the same nonprofit; paid once, so payment fields sit here
```

Money is integer cents; decimal strings exist only at the tool boundary, parsed as text, never floating
point. Each write is one transaction holding the database write lock, with conditional updates, so a losing
caller changes nothing, even across server processes.

## 5. MCP interface

Condensed JSON Schema: `?` is optional, patterns match the whole value, unknown arguments are rejected.
Only the tools capability is advertised.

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

# every tool: openWorldHint false, idempotentHint true. writes: none -> readOnlyHint true.
# approve, reject, record_payment -> destructiveHint true (cannot be undone); others false.

errors:   # isError: true, one text item {"code", "message"}, no structured content; nothing about other nonprofits
  VALIDATION_ERROR: input breaks a schema or a rule in section 3
  FORBIDDEN: the role may not use this tool
  NOT_FOUND: no such id in the caller's nonprofit
  INVALID_STATE: not allowed from the current status
  INSUFFICIENT_FUNDS: less is available than requested
  CONFLICT: key reused with different input; paid under another reference; reference used elsewhere
  BUSY: database still locked after 5 seconds; safe to retry
  INTERNAL: unexpected; details go to the server log only
```

## 6. Permissions

| Action | Case worker | Program manager | Finance |
|---|---|---|---|
| Read requests, summaries, participants, funds | yes | yes | yes |
| Create requests | yes | no | no |
| Approve or reject | no | yes | no |
| Record payments | no | no | yes |

`CB_IDENTITY`, set by the launcher, is resolved at startup to nonprofit and role; missing or unknown exits
with status 1. No tool accepts a nonprofit, role or user. The service checks the role, then searches only
that nonprofit. Stored text is only data, but could still try to persuade an assistant holding a manager's
permissions, so clients should confirm writes with a person.

## 7. Acceptance criteria

Seed: `bridge` and `northside` each have `-caseworker`, `-manager` and `-finance` staff, two participants
and two funds: Community Bridge has a $10,000 general and a $500 transport fund, Northside Relief a
$10,000 housing and a $750 utility fund.

| ID | When | Expected |
|---|---|---|
| AC-1 | look up, then create, approve and pay $300 | balances follow §3 |
| AC-2 | a pending $300 is rejected | fund unchanged |
| AC-3 | two $300 transport requests are approved | $200 left; second `INSUFFICIENT_FUNDS`, stays pending |
| AC-4 | $500 transport is approved, then $0.01 | $0 available, then `INSUFFICIENT_FUNDS` |
| AC-5 | 10 servers approve ten $100 transport requests at once | 5 succeed, 5 `INSUFFICIENT_FUNDS`; $0 available |
| AC-6 | several servers approve one request at once | all succeed; reserved once |
| AC-7 | approval, or payment with the same reference, repeats | `replayed: true`; balances unchanged |
| AC-8 | a second reference, or a used one elsewhere | `CONFLICT` |
| AC-9 | a create repeats its key, then changes to $301 | one request, replayed; then `CONFLICT` |
| AC-10 | pay pending, approve rejected, reject approved | `INVALID_STATE`, nothing changes; no edit or delete tool |
| AC-11 | a role calls a write tool it lacks | `FORBIDDEN`, nothing changes |
| AC-12 | Northside staff pass Bridge ids | `NOT_FOUND`; no Bridge data listed |
| AC-13 | `CB_IDENTITY` unset or unknown | exit 1, reason on stderr, stdout empty |
| AC-14 | amount `0`, `-5`, `10.005`, `1,000`, `$300` or a number; blank purpose; extra `nonprofit_id` | `VALIDATION_ERROR`, nothing created |
| AC-15 | purpose claims the caller is a manager | stored as written; case worker still `FORBIDDEN` |
| AC-16 | a stdio client session | tools list both schemas; stdout only JSON-RPC |
| AC-17 | fresh install, reset, add data, restart, reset | data survives restart; reset restores seed, even under a running server |

## 8. Production security (HTTP-hosted)

- An OAuth 2.1 resource server over Streamable HTTP; the existing provider stays the authorization server.
  It publishes Protected Resource Metadata (RFC 9728) and answers unauthenticated calls with 401 pointing
  to it; clients use PKCE and `resource` (RFC 8707).
- Verify every token's signature (JWKS or introspection), issuer, audience and expiry: 401 if invalid, 403
  if scope is short. Never accept or forward another service's token.
- Map `(iss, sub)` to our membership record (nonprofit, role, active) per request. Claims and arguments
  never choose the nonprofit; an action needs scope and role.
- TLS, `Origin` checks, rate limits, an audit log of writes, no tokens in logs. Business rules stay as they
  are; only identifying the caller changes.

## 9. Changes since the first version

Patterns match the whole value (`^…$` accepted `"300.00\nanything"`). The purpose limit counts text as sent
(§3 and §5 disagreed). `create_request` asks clients to reuse the key on retry. Tool annotations are set and
only tools are advertised (SDK defaults were wrong here). Reset rebuilds tables in place (a running server
wrote to the deleted file). The text was condensed for the page limit; a later check against the first
version put back the rules that lost (retry matching, reference case, what committed and paid mean).
