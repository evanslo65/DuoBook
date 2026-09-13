# Delivery plan

Use acceptance evidence to advance. These are milestones without calendar deadlines. The [decision register](requirements.json) assigns the earliest applicable work where practical. Owners and timing inferred from scope are planning aids. Unscheduled items need prioritization. Deferred behavior never silently substitutes an inaccurate result.

| Version | Outcome | Acceptance gate |
|---|---|---|
| V0.1 | Single-currency ledger per USD or TWD book | M01–M18 below, reject mixed activity |
| V0.2 | Three statements, journal, ledger, trial balance | Dataset A, malformed entries and cross-statement reconciliation |
| V0.3 | Versioned local SwiftData | Synthetic migration, rollback, audit, close and reopen |
| V0.4 | Engineering MVP | Four working tabs, guided and compound entries, corrections, reports |
| V0.5 | Personal beta | Authentication, protected storage, CSV export, encrypted recovery and integrity checks. Begin two monthly parallel reconciliations. |
| V0.6 | Offline FX | USD/TWD exchange, foreign debts, historical corrections and cross-year release test |
| V0.7 | Specialized workflows | Stocks and ETFs, splits, fees, transfers, dividends, manual quotes, cards and basic loans, goals, budgets, recurrence and Planning |
| V0.8 | Portability | CSV/TSV staging, profiles, review, duplicates, reconciliation, native JSON, PDF and complete export and restore |
| V0.9 | Candidate | Run release gates on supported devices and account for every open issue |
| V1.0 | Public single-device app | All supported fixtures, verified restoration and migration, security, en-US and zh-Hant, adaptive UI, accessibility and physical benchmark evidence |

Q419–Q423 defer specialized bond and mutual fund flows, advanced actions and XIRR, advanced loan schedules and refinancing assistant, long-term planning, online feeds and production sync. Provisional sequence after launch is investments, loans, planning, rates, sync, imports and retirement. Keep funds and bonds distinct from stock/ETF acceptance. Never use the engineering MVP as the only copy of real records.

## V0.1 work packages · Q446

| Task | Deliverable | Evidence |
|---|---|---|
| M01 | Baseline first, stabilize build, then controlled Q451 rename and Q427 alignment | Compare pre/post targets, signed identity, fixtures and test results |
| M02 | Local DuoBookKit | Independent package build |
| M03 | Currency | Validate precision matrix |
| M04 | Money | Exact checked arithmetic, mismatches and overflow |
| M05 | Rounding and allocation | Resolve ties, test conservation and stable residuals |
| M06 | Accounting dates and periods | Leap days, fiscal cutoffs, travel and inclusive ranges |
| M07 | Typed identities | Serialization and identity checks |
| M08 | Types and normal sides | Debit, credit and contra matrix |
| M09 | Accounts | Reject cycles, wrong-ledger links and group postings |
| M10 | Posting | Reject invalid amount, currency and side |
| M11 | Draft | Allow incomplete input without affecting balances |
| M12 | Validated entries | Reject unbalanced and single-account journals |
| M13 | In-memory ledger | Atomic application and repeat operation handling |
| M14 | Opening positions | Offsets and original cash baseline |
| M15 | Corrections | Linked reversal conservation and chain safety |
| M16 | Aggregation | Single pass and correct parent rollups |
| M17 | Integrity checks | Detect malformed fixtures without mutating state |
| M18 | Acceptance | Full suite, error cases, limitations and sign-off |

Q404 includes ExchangeRate as a primitive. Test direction and decimal handling with M03–M05. Cross-currency posting waits for V0.6. The placement of the rename within M01 is a sequencing proposal.

## Delivery practice

Preserve staged, unstaged and untracked work separately. Use short-lived branches when authorized. Examples include feature/financial-core and fix/fx-rounding. Use scoped Conventional Commits such as `test(ledger): verify rejected entries preserve balances`. Tag only after acceptance, for example v0.1.0, v0.5.0-beta.1 and v0.9.0-rc.1.

For each task record Q IDs, changed files, acceptance criteria and failing cases first. Implement, run relevant tests, refactor and rerun regressions. Check build, new warnings and applicable lint. Record evidence, gaps, departures and next step. Update the register and progress without claiming unmeasured results.
