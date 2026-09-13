# Architecture

DuoBook is a modular monolith. [DuoBookKit](../Packages/DuoBookKit/Package.swift) defines five library targets and matching test targets. The app links FinancialCore, DuoBookApplication and DuoBookPersistence. At M03 only FinancialCore provides production behavior. The table describes the intended responsibilities as implementation progresses.

| Consumer | Permitted dependencies | Test boundary |
|---|---|---|
| FinancialCore | Swift and Foundation | Money, dates, IDs, quantities, rates |
| LedgerDomain | FinancialCore | Account tree, posting and correction invariants |
| FinancialReporting | LedgerDomain and imported primitives | Independent expected statements |
| DuoBookApplication | Domain and reporting libraries | Commands, queries, repository interfaces |
| DuoBookPersistence | Application contracts, necessary domain libraries, SwiftData | Store reopen, rollback and migration |
| DuoBook app | Application, persistence at startup and exposed value types | SwiftUI journeys and accessibility |

Declare every directly imported package module. Keep UI and persistence imports out of financial domain targets. Add specialized modules only when dependencies warrant extraction. Keep application startup and dependency assembly under DuoBook/App, feature views under Features, visual components under DesignSystem and assets under Resources. Mirror library targets in package Tests. Keep app integration and UI tests in DuoBookTests and DuoBookUITests.

## Write path

1. Inject clocks, operation IDs and repositories at the composition root. UI submits intent via a typed command. Never pass live SwiftData objects across isolation boundaries.
2. Prepare a draft and any specialized effects. An actor coordinates one ledger. Within the final serialized transaction check the operation ID, current revision, effective order, account eligibility and locks again. Do not rely on actor isolation across suspension points.
3. Atomically save validated amounts, subledger effects, operation result, audit and revision. Include outbox work only when enabled. On failure discard pending mutations and verify durable state before retry.
4. Invalidate affected summaries. Publish immutable results to main-actor observable feature models. Use State for ownership and Environment or Bindable to pass shared state.

## Read path

Group report requests by ledger revision, date interval, valuation inputs and policy version. Read immutable snapshots. Cancel stale calculations and check revision before publishing. Fetch bounded pages for UI. Journal replay is the fallback for disposable caches. Preserve issued report snapshots independently of caches.

## Future synchronization

Single-device V1 has no transport. Later, simulate delivery before adopting private CloudKit. Version complete operation envelopes, retry outbox idempotently and stage dependencies before publication. Apply accepted remote effects through the same coordinator without re-enqueueing. Acknowledge identical repeats. Review economic duplicates, competing corrections, closed periods and overselling. Preserve conflicting drafts. Quarantine incomplete records and disclose limited reports until resolved. Local counters cannot order concurrent offline writers. Decide causal metadata and deterministic convergence before enabling sync.

See [decision records](adr/README.md) and [storage contract](DATA_MODEL.md).
