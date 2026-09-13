# Logical data model and migration

The domain enforces required links even when storage navigation properties are optional. Each significant record has a stable UUID and ledger scope. Use entity-specific UUID wrappers in domain code. Reject mismatched IDs, orphaned lines, cross-ledger links, cycles and conflicting role assignments.

| Record | Principal fields and rules |
|---|---|
| LedgerRecord | id, name, baseCurrencyCode, fiscalYearStartMonth, timeZoneIdentifier, timestamps, archive flag and local revision |
| AccountRecord | id, ledgerID, optional code, name, type, normal side, parent ID, group/posting role, denomination, cash and liquidity classifications, system role, archive state, sort order and timestamps |
| AccountClassificationRecord | account ID, effective interval and classification. Protect type and denomination after posting. |
| JournalEntryRecord | id, ledgerID, human reference, accountingDateKey, effective sequence, memo, kind, source type and ID, reversalOfID, base currency, createdAt, postedAt and operationID |
| PostingRecord | id, ledgerID, journalEntryID, accountID, sequence, side, currency code, positive original and base Int64 minor units, applied rate and line memo |
| JournalDraftRecord and PostingDraftRecord | Editable incomplete input. Promote atomically after validation. |
| AccountingPeriodRecord | Ledger dates, fiscal boundary, lock and reopening audit |
| CurrencyDefinitionRecord | Code, exponent and historical definition version |
| ExchangeRateRecord | Source and destination codes, exact rate, effective day, observation instant, source and purpose |
| ReconciliationRecord and ReconciliationLinkRecord | External closing evidence, period and links per posting. Preserve prior reconciliations. |
| AuditEventRecord | ID, ledger, operation, entity ID and type, action, instant, source, reason and change summary |

All entries own at least two ordered lines. Numbers can have gaps. Distinguish instants from validated YYYYMMDD keys. Preserve trade, posting and settlement days on their originating records. Encode decimals canonically and compare native storage through round-trip and query tests. Avoid lexicographic numeric range comparisons.

Reserve specialized records for broker positions, lots, trades, quotes, loan agreements, schedules, assets, valuations, budgets, allocations, import provenance and attachments. Keep derived caches separate from issued snapshots. A synchronized schema uses defaults or optional values, optional relationships and no unique attributes. Validate identity explicitly. Never cascade away posted history.

## Prototype migration contract

| Source | Destination | Failure requiring review |
|---|---|---|
| Account | AccountRecord | Unknown type, missing classification or uncertain denomination |
| LedgerTransaction | JournalEntryRecord | Uncertain day, base currency or opening boundary |
| JournalEntry line | PostingRecord | Missing account, invalid side, missing conversion evidence or mismatched totals |

Inventory and back up a recoverable source before migration. Test on synthetic data first. Copy into a temporary store preserving UUIDs, monetary integers and dates. Obtain explicit time-zone and opening decisions where ambiguous. Never infer parity, identify sample rows by memo alone or silently delete records. Validate counts, unique logical IDs, full ledger integrity, statement equivalence and reopening. Activate only after review. Keep the prior store intact on failure.

### Supported V1.0 prototype preview

With an empty workspace, open Settings and choose Preview Prototype Migration. Enter the original ledger time zone and confirm that the recorded rows should carry forward as historical activity. Review the validated account and entry counts before authenticating to activate the copy. The original model remains separate. The activation transaction checks that the destination is still empty.

This path supports USD source books with matching original and base minor units and valid accounts, dates and posting links. It carries forward account, transaction and posting UUIDs, names, cash flags, amounts and memos. Dates convert using the explicitly selected time zone. The original transaction instant is retained in the imported audit history. Rows dated as opening activity in the prototype need review if opening treatment matters, since the prototype lacks a reliable opening marker. Foreign or inconsistent amounts, dangling or orphaned postings, and cash movements against noncash assets or liabilities that require classification block the preview.

For each schema change, retain a synthetic prior-version fixture, transformation rules, expected balances and failure cases. See [test strategy](TESTING.md).
