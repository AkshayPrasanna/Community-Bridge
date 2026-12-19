# Decisions

| # | Decision | Instead of | Why |
|---|---|---|---|
| D-1 | Ruby, `mcp`, ActiveRecord, SQLite | Rails, Python | no unused web stack |
| D-2 | Safe replay | errors on repeats | lost responses can be retried |
| D-3 | Fund counters with a CHECK | summing requests | the database refuses overspending |
| D-4 | Decimal strings in tools | integer cents | `300` cannot mean $3.00 |
| D-5 | Write lock and conditional updates | mutex, optimistic lock | clients are separate processes |
| D-6 | Identity resolved at startup | per call | fails closed; simplest |
| D-7 | Errors as JSON text | in output schemas | clients validate success schemas |
| D-8 | ECMA regex, rechecked with `\A…\z` | business check only | published schema stays true |
| D-9 | Validate results, rescue in tools | SDK defaults | no unchecked results or protocol errors |
| D-10 | One error shape, via a private SDK method | SDK plain text | simpler for clients; AC-14 guards it |
| D-11 | Only the key identifies duplicates | matching content | genuine repeats are allowed |
| D-12 | Reset rebuilds tables in one transaction | deleting the file | running servers see new data |
