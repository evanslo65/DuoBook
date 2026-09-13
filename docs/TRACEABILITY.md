# Requirements traceability
DuoBook specification v1.0 · Generated from [requirements.json](requirements.json) with [generate.py](generate.py).

Milestones are planning assignments for the first applicable work. See [release scope](ROADMAP.md) for partial deliveries. Evidence stays empty until verified.


## Product identity · Q1–Q7

| Decision | Target | Owner | Verification | State | Evidence |
|---|---|---|---|---|---|
| [Q1](REQUIREMENTS.md#q1) | V0.1 | Application | Workflow or design review | Pending verification | — |
| [Q2](REQUIREMENTS.md#q2) | V0.4 | SwiftUI | Preview and journey review | Pending verification | — |
| [Q3](REQUIREMENTS.md#q3) | V0.1 | LedgerDomain | Posting and invariant tests | Pending verification | — |
| [Q4](REQUIREMENTS.md#q4) | V0.1 | LedgerDomain | Posting and invariant tests | Pending verification | — |
| [Q5](REQUIREMENTS.md#q5) | V0.3 | Persistence | Disk round trip and fault injection | Pending verification | — |
| [Q6](REQUIREMENTS.md#q6) | V1.0 | Application | Workflow or design review | Local 1.0.0 preparation underway. Signed TestFlight, production migration and physical accessibility gates open | PROGRESS.md#v10--public-release-preparation--2026-12-24 |
| [Q7](REQUIREMENTS.md#q7) | V0.6 | FinancialCore | Exact numeric unit cases | Pending verification | — |

## Accounting scope · Q8–Q20

| Decision | Target | Owner | Verification | State | Evidence |
|---|---|---|---|---|---|
| [Q8](REQUIREMENTS.md#q8) | V0.1 | LedgerDomain | Posting and invariant tests | Pending verification | — |
| [Q9](REQUIREMENTS.md#q9) | V0.1 | LedgerDomain | Posting and invariant tests | Five types tested | PROGRESS.md, ../Packages/DuoBookKit/Tests/LedgerDomainTests/AccountClassificationTests.swift |
| [Q10](REQUIREMENTS.md#q10) | V0.1 | LedgerDomain | Posting and invariant tests | Nested account aggregation tested. Starter chart pending | PROGRESS.md, ../Packages/DuoBookKit/Tests/FinancialReportingTests/BalanceAggregationTests.swift |
| [Q11](REQUIREMENTS.md#q11) | V0.1 | LedgerDomain | Posting and invariant tests | Pending verification | — |
| [Q12](REQUIREMENTS.md#q12) | V0.1 | FinancialCore | Exact numeric unit cases | Pending verification | — |
| [Q13](REQUIREMENTS.md#q13) | V0.1 | LedgerDomain | Posting and invariant tests | Pending verification | — |
| [Q14](REQUIREMENTS.md#q14) | V0.6 | Foreign exchange | D/E cross-period replay | Offline exchange retains exact native and book amounts, a manual rate, and separate fees | PROGRESS.md, ../DuoBookTests/WorkspaceWorkflowTests.swift, ../Packages/DuoBookKit/Tests/DuoBookPersistenceTests/OfflineFXTests.swift |
| [Q15](REQUIREMENTS.md#q15) | V0.2 | FinancialReporting | Independent statements A/B | Pending verification | — |
| [Q16](REQUIREMENTS.md#q16) | V0.2 | FinancialReporting | Independent statements A/B | Pending verification | — |
| [Q17](REQUIREMENTS.md#q17) | V0.7 | Planning | M plan isolation | Monthly and annual category consumption from actual expenses verified | PROGRESS.md, ../Packages/DuoBookKit/Tests/DuoBookPersistenceTests/SpecializedWorkflowTests.swift |
| [Q18](REQUIREMENTS.md#q18) | V0.7 | Investments | F/G lot reconciliation | Book-currency holdings, transactions, dividends and manual prices available | PROGRESS.md, ../Packages/DuoBookKit/Tests/DuoBookPersistenceTests/SpecializedWorkflowTests.swift |
| [Q19](REQUIREMENTS.md#q19) | V0.7 | Planning | M plan isolation | Due occurrences require confirmation and deduplicate on repeat. Notifications pending | PROGRESS.md, ../Packages/DuoBookKit/Tests/DuoBookPersistenceTests/SpecializedWorkflowTests.swift |
| [Q20](REQUIREMENTS.md#q20) | V0.4 | SwiftUI | Preview and journey review | Guided and manual posting share the ledger validator and SwiftData repository | PROGRESS.md, ../DuoBookTests/WorkspaceWorkflowTests.swift |

## Transaction integrity · Q21–Q37

| Decision | Target | Owner | Verification | State | Evidence |
|---|---|---|---|---|---|
| [Q21](REQUIREMENTS.md#q21) | V0.1 | LedgerDomain | Posting and invariant tests | Entry validation and atomic in-memory application tested | PROGRESS.md, ../Packages/DuoBookKit/Tests/LedgerDomainTests/PostingTests.swift, ../Packages/DuoBookKit/Tests/LedgerDomainTests/JournalEntryTests.swift, ../Packages/DuoBookKit/Tests/LedgerDomainTests/InMemoryLedgerTests.swift |
| [Q22](REQUIREMENTS.md#q22) | V0.1 | FinancialCore | Exact numeric unit cases | Checked money and Decimal rate primitives tested | PROGRESS.md, ../Packages/DuoBookKit/Tests/FinancialCoreTests/MoneyTests.swift |
| [Q23](REQUIREMENTS.md#q23) | V0.1 | LedgerDomain | Posting and invariant tests | Draft isolation and linked reversal history tested | PROGRESS.md, ../DuoBookTests/JournalDraftBalanceTests.swift, ../Packages/DuoBookKit/Tests/LedgerDomainTests/JournalCorrectionTests.swift |
| [Q24](REQUIREMENTS.md#q24) | V0.7 | Planning | M plan isolation | Future specialized journal activity and recurring confirmation rejected. Upcoming templates are projections | PROGRESS.md, ../Packages/DuoBookKit/Tests/DuoBookPersistenceTests/SpecializedWorkflowTests.swift |
| [Q25](REQUIREMENTS.md#q25) | V0.1 | LedgerDomain | Posting and invariant tests | Posting eligibility and descendant rollups tested | PROGRESS.md, ../Packages/DuoBookKit/Tests/LedgerDomainTests/ChartOfAccountsTests.swift, ../Packages/DuoBookKit/Tests/FinancialReportingTests/BalanceAggregationTests.swift |
| [Q26](REQUIREMENTS.md#q26) | V0.1 | LedgerDomain | Posting and invariant tests | Pending verification | — |
| [Q27](REQUIREMENTS.md#q27) | V0.1 | LedgerDomain | Posting and invariant tests | Opening equity offsets tested | PROGRESS.md, ../Packages/DuoBookKit/Tests/LedgerDomainTests/OpeningPositionsTests.swift |
| [Q28](REQUIREMENTS.md#q28) | V0.1 | LedgerDomain | Posting and invariant tests | Pending verification | — |
| [Q29](REQUIREMENTS.md#q29) | V0.1 | LedgerDomain | Posting and invariant tests | Contra sides and signed rollups tested | PROGRESS.md, ../Packages/DuoBookKit/Tests/LedgerDomainTests/AccountClassificationTests.swift, ../Packages/DuoBookKit/Tests/FinancialReportingTests/BalanceAggregationTests.swift |
| [Q30](REQUIREMENTS.md#q30) | V0.6 | Foreign exchange | D/E cross-period replay | Native amount, carrying amount and source transaction rate survive disk replay | PROGRESS.md, ../Packages/DuoBookKit/Tests/DuoBookPersistenceTests/OfflineFXTests.swift |
| [Q31](REQUIREMENTS.md#q31) | V0.6 | Foreign exchange | D/E cross-period replay | Actual and manual dated rates available offline. Online sources pending | PROGRESS.md, ../Packages/DuoBookKit/Tests/DuoBookPersistenceTests/OfflineFXTests.swift |
| [Q32](REQUIREMENTS.md#q32) | V0.6 | Foreign exchange | D/E cross-period replay | Realized FX on sales, spending and debt settlement | PROGRESS.md, ../Packages/DuoBookKit/Tests/DuoBookPersistenceTests/OfflineFXTests.swift |
| [Q33](REQUIREMENTS.md#q33) | V0.6 | Foreign exchange | D/E cross-period replay | Dated monetary valuation available without posting revaluation entries | PROGRESS.md, ../Packages/DuoBookKit/Tests/DuoBookPersistenceTests/OfflineFXTests.swift |
| [Q34](REQUIREMENTS.md#q34) | V0.1 | LedgerDomain | Posting and invariant tests | Pending verification | — |
| [Q35](REQUIREMENTS.md#q35) | V0.3 | Application | Workflow or design review | Pending verification | — |
| [Q36](REQUIREMENTS.md#q36) | V0.2 | FinancialReporting | Independent statements A/B | Fiscal calendar primitive tested | PROGRESS.md, ../Packages/DuoBookKit/Tests/FinancialCoreTests/AccountingDateTests.swift |
| [Q37](REQUIREMENTS.md#q37) | V0.3 | Persistence | Disk round trip and fault injection | Pending verification | — |

## Statements and FX · Q38–Q55

| Decision | Target | Owner | Verification | State | Evidence |
|---|---|---|---|---|---|
| [Q38](REQUIREMENTS.md#q38) | V0.2 | FinancialReporting | Independent statements A/B | Inclusive single-currency balance sheets tested | PROGRESS.md, ../Packages/DuoBookKit/Tests/FinancialReportingTests/V02ReportingTests.swift |
| [Q39](REQUIREMENTS.md#q39) | V0.2 | FinancialReporting | Independent statements A/B | Current and noncurrent portions and card overpayment reclassification tested | PROGRESS.md, ../Packages/DuoBookKit/Tests/FinancialReportingTests/V02ReportingTests.swift |
| [Q40](REQUIREMENTS.md#q40) | V0.2 | FinancialReporting | Independent statements A/B | Fiscal prior and current earnings tested without closing entries | PROGRESS.md, ../Packages/DuoBookKit/Tests/FinancialReportingTests/V02ReportingTests.swift |
| [Q41](REQUIREMENTS.md#q41) | V0.4 | SwiftUI | Preview and journey review | Pending verification | — |
| [Q42](REQUIREMENTS.md#q42) | V0.2 | FinancialReporting | Independent statements A/B | Configurable regular, investment and other results tested | PROGRESS.md, ../Packages/DuoBookKit/Tests/FinancialReportingTests/V02ReportingTests.swift |
| [Q43](REQUIREMENTS.md#q43) | V0.2 | FinancialReporting | Independent statements A/B | Regular savings rate and unavailable denominator tested | PROGRESS.md, ../Packages/DuoBookKit/Tests/FinancialReportingTests/V02ReportingTests.swift |
| [Q44](REQUIREMENTS.md#q44) | V0.2 | FinancialReporting | Independent statements A/B | Direct cash receipts and payments tested by activity | PROGRESS.md, ../Packages/DuoBookKit/Tests/FinancialReportingTests/V02ReportingTests.swift |
| [Q45](REQUIREMENTS.md#q45) | V0.2 | FinancialReporting | Independent statements A/B | Cash-equivalent inclusion follows chart eligibility. Setup defaults remain pending | PROGRESS.md, ../Packages/DuoBookKit/Tests/LedgerDomainTests/OpeningPositionsTests.swift, ../Packages/DuoBookKit/Tests/FinancialReportingTests/V02ReportingTests.swift |
| [Q46](REQUIREMENTS.md#q46) | V0.2 | FinancialReporting | Independent statements A/B | Internal transfer elimination and fee retention tested | PROGRESS.md, ../Packages/DuoBookKit/Tests/FinancialReportingTests/V02ReportingTests.swift |
| [Q47](REQUIREMENTS.md#q47) | V0.2 | FinancialReporting | Independent statements A/B | In-memory posting classification and reversal preservation tested | PROGRESS.md, ../Packages/DuoBookKit/Tests/FinancialReportingTests/V02ReportingTests.swift |
| [Q48](REQUIREMENTS.md#q48) | V0.2 | FinancialReporting | Independent statements A/B | Compound cash allocations and noncash disclosures tested | PROGRESS.md, ../Packages/DuoBookKit/Tests/FinancialReportingTests/V02ReportingTests.swift |
| [Q49](REQUIREMENTS.md#q49) | V0.6 | Foreign exchange | D/E cross-period replay | Weighted native quantity and book basis replayed in effective date order | PROGRESS.md, ../Packages/DuoBookKit/Tests/DuoBookPersistenceTests/OfflineFXTests.swift |
| [Q50](REQUIREMENTS.md#q50) | V0.6 | Foreign exchange | D/E cross-period replay | Cross-year realization and release of prior valuation verified | PROGRESS.md, ../Packages/DuoBookKit/Tests/DuoBookPersistenceTests/OfflineFXTests.swift |
| [Q51](REQUIREMENTS.md#q51) | V0.6 | Foreign exchange | D/E cross-period replay | Latest eligible rate selected by reporting date. Earlier quote identified in valuation | PROGRESS.md, ../Packages/DuoBookKit/Tests/DuoBookPersistenceTests/OfflineFXTests.swift |
| [Q52](REQUIREMENTS.md#q52) | V0.6 | Foreign exchange | D/E cross-period replay | Exact rounded conversion required. Zero unexplained residual and fees posted separately | PROGRESS.md, ../DuoBookTests/WorkspaceWorkflowTests.swift, ../Packages/DuoBookKit/Tests/DuoBookPersistenceTests/OfflineFXTests.swift |
| [Q53](REQUIREMENTS.md#q53) | V0.2 | FinancialReporting | Independent statements A/B | Dataset A reconciled across statements, trial balance and account ledger | PROGRESS.md, ../Packages/DuoBookKit/Tests/FinancialReportingTests/V02ReportingTests.swift |
| [Q54](REQUIREMENTS.md#q54) | V0.2 | FinancialReporting | Independent statements A/B | Journal, account ledger and trial balance APIs tested | PROGRESS.md, ../Packages/DuoBookKit/Tests/FinancialReportingTests/V02ReportingTests.swift |
| [Q55](REQUIREMENTS.md#q55) | V0.4 | SwiftUI | Preview and journey review | Pending verification | — |

## Investments and assets · Q56–Q75

| Decision | Target | Owner | Verification | State | Evidence |
|---|---|---|---|---|---|
| [Q56](REQUIREMENTS.md#q56) | V0.7 | Investments | F/G lot reconciliation | Stocks and ETFs in the book currency supported | PROGRESS.md, ../Packages/DuoBookKit/Tests/DuoBookPersistenceTests/SpecializedWorkflowTests.swift |
| [Q57](REQUIREMENTS.md#q57) | V0.7 | Investments | F/G lot reconciliation | Holdings identify broker and dedicated asset account | PROGRESS.md, ../Packages/DuoBookKit/Tests/DuoBookPersistenceTests/SpecializedWorkflowTests.swift |
| [Q58](REQUIREMENTS.md#q58) | V0.7 | Investments | F/G lot reconciliation | Exchange and symbol identify an instrument across brokers. Six fractional share digits supported | PROGRESS.md, ../Packages/DuoBookKit/Tests/DuoBookPersistenceTests/SpecializedWorkflowTests.swift |
| [Q59](REQUIREMENTS.md#q59) | V0.7 | Investments | F/G lot reconciliation | Atomic specialized records and journal posting verified with rollback and recovery | PROGRESS.md, ../Packages/DuoBookKit/Tests/DuoBookPersistenceTests/SpecializedWorkflowTests.swift |
| [Q60](REQUIREMENTS.md#q60) | V0.7 | Investments | F/G lot reconciliation | Moving-average cost verified. Acquisition-lot audit pending | PROGRESS.md, ../Packages/DuoBookKit/Tests/DuoBookPersistenceTests/SpecializedWorkflowTests.swift |
| [Q61](REQUIREMENTS.md#q61) | V0.7 | Investments | F/G lot reconciliation | Buy fees capitalized in the position basis | PROGRESS.md, ../Packages/DuoBookKit/Tests/DuoBookPersistenceTests/SpecializedWorkflowTests.swift |
| [Q62](REQUIREMENTS.md#q62) | V0.7 | Investments | F/G lot reconciliation | Net sale proceeds and realized gains verified | PROGRESS.md, ../Packages/DuoBookKit/Tests/DuoBookPersistenceTests/SpecializedWorkflowTests.swift |
| [Q63](REQUIREMENTS.md#q63) | V0.7 | Investments | F/G lot reconciliation | Immediate settlement available. Delayed settlement pending | PROGRESS.md, ../Packages/DuoBookKit/Tests/DuoBookPersistenceTests/SpecializedWorkflowTests.swift |
| [Q64](REQUIREMENTS.md#q64) | V0.7 | Investments | F/G lot reconciliation | Gross dividend, posted cash and tax withholding verified | PROGRESS.md, ../Packages/DuoBookKit/Tests/DuoBookPersistenceTests/SpecializedWorkflowTests.swift |
| [Q65](REQUIREMENTS.md#q65) | V0.7 | Investments | F/G lot reconciliation | Forward splits preserve carrying cost. Other corporate actions pending | PROGRESS.md, ../Packages/DuoBookKit/Tests/DuoBookPersistenceTests/SpecializedWorkflowTests.swift |
| [Q66](REQUIREMENTS.md#q66) | V0.7 | Investments | F/G lot reconciliation | Fractional share trades and transfers supported with Decimal inputs | PROGRESS.md, ../Packages/DuoBookKit/Tests/DuoBookPersistenceTests/SpecializedWorkflowTests.swift |
| [Q67](REQUIREMENTS.md#q67) | V0.7 | Investments | F/G lot reconciliation | Manual dated prices shown alongside carrying cost | PROGRESS.md, ../Packages/DuoBookKit/Tests/DuoBookPersistenceTests/SpecializedWorkflowTests.swift |
| [Q68](REQUIREMENTS.md#q68) | V0.7 | Investments | F/G lot reconciliation | Manual quotes available. Import and provider integration pending | PROGRESS.md, ../Packages/DuoBookKit/Tests/DuoBookPersistenceTests/SpecializedWorkflowTests.swift |
| [Q69](REQUIREMENTS.md#q69) | V0.7 | Investments | F/G lot reconciliation | Pending verification | — |
| [Q70](REQUIREMENTS.md#q70) | V0.7 | Investments | F/G lot reconciliation | Basis, market value, realized and unrealized amounts, and dividends shown. Portfolio return and allocation pending | PROGRESS.md, ../Packages/DuoBookKit/Tests/DuoBookPersistenceTests/SpecializedWorkflowTests.swift |
| [Q71](REQUIREMENTS.md#q71) | V0.7 | Investments | F/G lot reconciliation | Transferred cost preserved between broker positions. Separate transfer-fee workflow pending | PROGRESS.md, ../Packages/DuoBookKit/Tests/DuoBookPersistenceTests/SpecializedWorkflowTests.swift |
| [Q72](REQUIREMENTS.md#q72) | Unscheduled | Fixed assets | I asset schedule | Pending verification | — |
| [Q73](REQUIREMENTS.md#q73) | Unscheduled | Fixed assets | I asset schedule | Pending verification | — |
| [Q74](REQUIREMENTS.md#q74) | Unscheduled | Fixed assets | I asset schedule | Pending verification | — |
| [Q75](REQUIREMENTS.md#q75) | V0.7 | FinancialReporting | Independent statements A/B | Pending verification | — |

## Debt · Q76–Q100

| Decision | Target | Owner | Verification | State | Evidence |
|---|---|---|---|---|---|
| [Q76](REQUIREMENTS.md#q76) | V0.7 | Liabilities | C/H payment fixtures | Ordinary card liabilities and basic fixed-payment loans available | PROGRESS.md, ../Packages/DuoBookKit/Tests/DuoBookPersistenceTests/SpecializedWorkflowTests.swift |
| [Q77](REQUIREMENTS.md#q77) | V0.7 | Liabilities | C/H payment fixtures | Loan agreement and journal-derived principal stored separately | PROGRESS.md, ../Packages/DuoBookKit/Tests/DuoBookPersistenceTests/SpecializedWorkflowTests.swift |
| [Q78](REQUIREMENTS.md#q78) | V0.7 | Liabilities | C/H payment fixtures | Projected schedule and actual principal, interest and penalty available | PROGRESS.md, ../Packages/DuoBookKit/Tests/DuoBookPersistenceTests/SpecializedWorkflowTests.swift |
| [Q79](REQUIREMENTS.md#q79) | V0.7 | Liabilities | C/H payment fixtures | Pending verification | — |
| [Q80](REQUIREMENTS.md#q80) | V0.7 | Liabilities | C/H payment fixtures | Manual limits, statement dates, minimums, due dates and balances available. Issuer matching pending | PROGRESS.md, ../Packages/DuoBookKit/Tests/DuoBookPersistenceTests/SpecializedWorkflowTests.swift |
| [Q81](REQUIREMENTS.md#q81) | V0.7 | Liabilities | C/H payment fixtures | Pending verification | — |
| [Q82](REQUIREMENTS.md#q82) | V0.7 | Liabilities | C/H payment fixtures | Pending verification | — |
| [Q83](REQUIREMENTS.md#q83) | V0.7 | Liabilities | C/H payment fixtures | Card payment allocates operating and investing activity without expensing it again | PROGRESS.md, ../Packages/DuoBookKit/Tests/DuoBookPersistenceTests/SpecializedWorkflowTests.swift |
| [Q84](REQUIREMENTS.md#q84) | V0.7 | Liabilities | C/H payment fixtures | Partial refunds link to the original card charge and use the refund date | PROGRESS.md, ../Packages/DuoBookKit/Tests/DuoBookPersistenceTests/SpecializedWorkflowTests.swift |
| [Q85](REQUIREMENTS.md#q85) | Unscheduled | Liabilities | C/H payment fixtures | Pending verification | — |
| [Q86](REQUIREMENTS.md#q86) | V0.7 | Liabilities | C/H payment fixtures | Pending verification | — |
| [Q87](REQUIREMENTS.md#q87) | After V1 | Liabilities | C/H payment fixtures | Pending verification | — |
| [Q88](REQUIREMENTS.md#q88) | V0.7 | Liabilities | C/H payment fixtures | Fixed-payment loan projections implemented | PROGRESS.md, ../Packages/DuoBookKit/Tests/DuoBookPersistenceTests/SpecializedWorkflowTests.swift |
| [Q89](REQUIREMENTS.md#q89) | V0.7 | Liabilities | C/H payment fixtures | Zero-rate and final residual handling verified. Actual components remain separate | PROGRESS.md, ../Packages/DuoBookKit/Tests/DuoBookPersistenceTests/SpecializedWorkflowTests.swift |
| [Q90](REQUIREMENTS.md#q90) | After V1 | Liabilities | C/H payment fixtures | Pending verification | — |
| [Q91](REQUIREMENTS.md#q91) | After V1 | Liabilities | C/H payment fixtures | Pending verification | — |
| [Q92](REQUIREMENTS.md#q92) | Unscheduled | Liabilities | C/H payment fixtures | Pending verification | — |
| [Q93](REQUIREMENTS.md#q93) | V0.7 | Liabilities | C/H payment fixtures | Pending verification | — |
| [Q94](REQUIREMENTS.md#q94) | After V1 | Liabilities | C/H payment fixtures | Pending verification | — |
| [Q95](REQUIREMENTS.md#q95) | Unscheduled | Liabilities | C/H payment fixtures | Pending verification | — |
| [Q96](REQUIREMENTS.md#q96) | V0.7 | FinancialReporting | Independent statements A/B | Pending verification | — |
| [Q97](REQUIREMENTS.md#q97) | Unscheduled | Liabilities | C/H payment fixtures | Pending verification | — |
| [Q98](REQUIREMENTS.md#q98) | After V1 | Liabilities | C/H payment fixtures | Pending verification | — |
| [Q99](REQUIREMENTS.md#q99) | V0.7 | Planning | M plan isolation | Pending verification | — |
| [Q100](REQUIREMENTS.md#q100) | V0.7 | Liabilities | C/H payment fixtures | Pending verification | — |

## Planning · Q101–Q125

| Decision | Target | Owner | Verification | State | Evidence |
|---|---|---|---|---|---|
| [Q101](REQUIREMENTS.md#q101) | V0.7 | Planning | M plan isolation | Category spending limits and visual usage warnings delivered | PROGRESS.md, ../Packages/DuoBookKit/Tests/DuoBookPersistenceTests/SpecializedWorkflowTests.swift |
| [Q102](REQUIREMENTS.md#q102) | V0.7 | Planning | M plan isolation | Budget links to an expense or expense-group account | PROGRESS.md, ../Packages/DuoBookKit/Tests/DuoBookPersistenceTests/SpecializedWorkflowTests.swift |
| [Q103](REQUIREMENTS.md#q103) | V0.7 | Planning | M plan isolation | Parent and child budgets are measured independently without adding their caps | PROGRESS.md, ../Packages/DuoBookKit/Tests/DuoBookPersistenceTests/SpecializedWorkflowTests.swift |
| [Q104](REQUIREMENTS.md#q104) | V0.7 | Planning | M plan isolation | Monthly and annual category limits available. Distribution pending | PROGRESS.md, ../Packages/DuoBookKit/Tests/DuoBookPersistenceTests/SpecializedWorkflowTests.swift |
| [Q105](REQUIREMENTS.md#q105) | V0.7 | Planning | M plan isolation | Budget actuals follow expense recognition and dated refunds | PROGRESS.md, ../Packages/DuoBookKit/Tests/DuoBookPersistenceTests/SpecializedWorkflowTests.swift |
| [Q106](REQUIREMENTS.md#q106) | V0.7 | Planning | M plan isolation | Pending verification | — |
| [Q107](REQUIREMENTS.md#q107) | V0.7 | Planning | M plan isolation | Pending verification | — |
| [Q108](REQUIREMENTS.md#q108) | After V1 | Planning | M plan isolation | Pending verification | — |
| [Q109](REQUIREMENTS.md#q109) | V0.7 | Planning | M plan isolation | Budget used and remaining amounts available. Projection pending | PROGRESS.md, ../Packages/DuoBookKit/Tests/DuoBookPersistenceTests/SpecializedWorkflowTests.swift |
| [Q110](REQUIREMENTS.md#q110) | V0.7 | Planning | M plan isolation | In-app usage warnings at 80 percent and over budget. Notifications pending | PROGRESS.md, ../Packages/DuoBookKit/Tests/DuoBookPersistenceTests/SpecializedWorkflowTests.swift |
| [Q111](REQUIREMENTS.md#q111) | V0.7 | Planning | M plan isolation | Pending verification | — |
| [Q112](REQUIREMENTS.md#q112) | V0.7 | Planning | M plan isolation | Independent targets, dates and contribution progress available. Priority pending | PROGRESS.md, ../Packages/DuoBookKit/Tests/DuoBookPersistenceTests/SpecializedWorkflowTests.swift |
| [Q113](REQUIREMENTS.md#q113) | V0.7 | Planning | M plan isolation | Virtual reservations preserve the posted balance | PROGRESS.md, ../Packages/DuoBookKit/Tests/DuoBookPersistenceTests/SpecializedWorkflowTests.swift |
| [Q114](REQUIREMENTS.md#q114) | V0.7 | Planning | M plan isolation | New overallocations rejected. Actual withdrawals remain allowed and expose shortfalls | PROGRESS.md, ../Packages/DuoBookKit/Tests/DuoBookPersistenceTests/SpecializedWorkflowTests.swift |
| [Q115](REQUIREMENTS.md#q115) | V0.7 | Planning | M plan isolation | Remaining monthly contribution and overdue status available | PROGRESS.md, ../Packages/DuoBookKit/Tests/DuoBookPersistenceTests/SpecializedWorkflowTests.swift |
| [Q116](REQUIREMENTS.md#q116) | Unscheduled | Planning | M plan isolation | Pending verification | — |
| [Q117](REQUIREMENTS.md#q117) | After V1 | Planning | M plan isolation | Pending verification | — |
| [Q118](REQUIREMENTS.md#q118) | After V1 | Planning | M plan isolation | Pending verification | — |
| [Q119](REQUIREMENTS.md#q119) | After V1 | Planning | M plan isolation | Pending verification | — |
| [Q120](REQUIREMENTS.md#q120) | After V1 | Planning | M plan isolation | Pending verification | — |
| [Q121](REQUIREMENTS.md#q121) | After V1 | Planning | M plan isolation | Pending verification | — |
| [Q122](REQUIREMENTS.md#q122) | Unscheduled | Planning | M plan isolation | Pending verification | — |
| [Q123](REQUIREMENTS.md#q123) | Unscheduled | Planning | M plan isolation | Pending verification | — |
| [Q124](REQUIREMENTS.md#q124) | After V1 | Planning | M plan isolation | Pending verification | — |
| [Q125](REQUIREMENTS.md#q125) | After V1 | Planning | M plan isolation | Pending verification | — |

## Import and portability · Q126–Q150

| Decision | Target | Owner | Verification | State | Evidence |
|---|---|---|---|---|---|
| [Q126](REQUIREMENTS.md#q126) | V0.8 | Import and reconciliation | L/N statement comparison | CSV and TSV stage through mapping; verified native JSON restores the full current ledger | PROGRESS.md#v08--portability--2026-12-23, ../Packages/DuoBookKit/Tests/DuoBookPersistenceTests/PortabilityTests.swift |
| [Q127](REQUIREMENTS.md#q127) | After V1 | Import and reconciliation | L/N statement comparison | Pending verification | — |
| [Q128](REQUIREMENTS.md#q128) | V0.8 | Import and reconciliation | L/N statement comparison | Named column, date, sign, encoding, delimiter and decimal conventions verified for supported formats | PROGRESS.md#v08--portability--2026-12-23, ../Packages/DuoBookKit/Tests/DuoBookPersistenceTests/PortabilityTests.swift |
| [Q129](REQUIREMENTS.md#q129) | V0.8 | Import and reconciliation | L/N statement comparison | Saved profiles preserve mapping and rules; missing source headings require a mapping update | PROGRESS.md#v08--portability--2026-12-23, ../Packages/DuoBookKit/Tests/DuoBookPersistenceTests/PortabilityTests.swift |
| [Q130](REQUIREMENTS.md#q130) | V0.8 | Import and reconciliation | L/N statement comparison | Staging, preview and explicit reviewed posting verified | PROGRESS.md#v08--portability--2026-12-23, ../Packages/DuoBookKit/Tests/DuoBookPersistenceTests/PortabilityTests.swift |
| [Q131](REQUIREMENTS.md#q131) | V0.8 | Import and reconciliation | L/N statement comparison | Approved subsets commit atomically; invalid records and unreviewed rows remain in staging | PROGRESS.md#v08--portability--2026-12-23, ../Packages/DuoBookKit/Tests/DuoBookPersistenceTests/PortabilityTests.swift |
| [Q132](REQUIREMENTS.md#q132) | V0.8 | Import and reconciliation | L/N statement comparison | Stable batch and row identities, linked reversals and reconciliation protection verified | PROGRESS.md#v08--portability--2026-12-23, ../Packages/DuoBookKit/Tests/DuoBookPersistenceTests/PortabilityTests.swift |
| [Q133](REQUIREMENTS.md#q133) | V0.8 | Import and reconciliation | L/N statement comparison | Ambiguous repeats stay in review; exclusion requires an explicit decision | PROGRESS.md#v08--portability--2026-12-23, ../Packages/DuoBookKit/Tests/DuoBookPersistenceTests/PortabilityTests.swift |
| [Q134](REQUIREMENTS.md#q134) | V0.8 | Import and reconciliation | L/N statement comparison | Scoped posting candidates link without replacing the existing journal or source evidence | PROGRESS.md#v08--portability--2026-12-23, ../Packages/DuoBookKit/Tests/DuoBookPersistenceTests/PortabilityTests.swift |
| [Q135](REQUIREMENTS.md#q135) | V0.8 | Import and reconciliation | L/N statement comparison | Same-account posting matches across three days verified. Automated cross-currency and fee-aware pairing pending | PROGRESS.md#v08--portability--2026-12-23, ../Packages/DuoBookKit/Tests/DuoBookPersistenceTests/PortabilityTests.swift |
| [Q136](REQUIREMENTS.md#q136) | V0.8 | Import and reconciliation | L/N statement comparison | Existing card or bank-side payments can be linked by date and amount. Issuer-specific matching pending | PROGRESS.md#v08--portability--2026-12-23, ../Packages/DuoBookKit/Tests/DuoBookPersistenceTests/PortabilityTests.swift |
| [Q137](REQUIREMENTS.md#q137) | V0.8 | Import and reconciliation | L/N statement comparison | Editable ordered per-profile rules can override the offset account | PROGRESS.md#v08--portability--2026-12-23, ../Packages/DuoBookKit/Tests/DuoBookPersistenceTests/PortabilityTests.swift |
| [Q138](REQUIREMENTS.md#q138) | V0.8 | Import and reconciliation | L/N statement comparison | First matching merchant alias applies while raw source fields are retained | PROGRESS.md#v08--portability--2026-12-23, ../Packages/DuoBookKit/Tests/DuoBookPersistenceTests/PortabilityTests.swift |
| [Q139](REQUIREMENTS.md#q139) | V0.8 | Import and reconciliation | L/N statement comparison | Rules only change through explicit profile editing. Learning from corrections remains pending | PROGRESS.md#v08--portability--2026-12-23, ../Packages/DuoBookKit/Tests/DuoBookPersistenceTests/PortabilityTests.swift |
| [Q140](REQUIREMENTS.md#q140) | After V1 | Import and reconciliation | L/N statement comparison | Pending verification | — |
| [Q141](REQUIREMENTS.md#q141) | V0.8 | Import and reconciliation | L/N statement comparison | Native-currency asset and liability accounts support monetary statements with explicit posting selection | PROGRESS.md#v08--portability--2026-12-23, ../Packages/DuoBookKit/Tests/DuoBookPersistenceTests/PortabilityTests.swift |
| [Q142](REQUIREMENTS.md#q142) | V0.8 | Import and reconciliation | L/N statement comparison | Uncleared, cleared and reconciled are derived separately from immutable amounts | PROGRESS.md#v08--portability--2026-12-23, ../Packages/DuoBookKit/Tests/DuoBookPersistenceTests/PortabilityTests.swift |
| [Q143](REQUIREMENTS.md#q143) | V0.8 | Import and reconciliation | L/N statement comparison | Reconciliation requires zero residual in native minor units | PROGRESS.md#v08--portability--2026-12-23, ../Packages/DuoBookKit/Tests/DuoBookPersistenceTests/PortabilityTests.swift |
| [Q144](REQUIREMENTS.md#q144) | V0.8 | Import and reconciliation | L/N statement comparison | Completed statements protect selected postings, and reopening retains their review evidence | PROGRESS.md#v08--portability--2026-12-23, ../Packages/DuoBookKit/Tests/DuoBookPersistenceTests/PortabilityTests.swift |
| [Q145](REQUIREMENTS.md#q145) | V0.8 | Import and reconciliation | L/N statement comparison | Security quantity and cost are reviewed separately from brokerage cash. Documented cost-method differences are retained | PROGRESS.md#v08--portability--2026-12-23, ../Packages/DuoBookKit/Tests/DuoBookPersistenceTests/PortabilityTests.swift |
| [Q146](REQUIREMENTS.md#q146) | V0.8 | Import and reconciliation | L/N statement comparison | Complete current-ledger JSON and stable posted-journal CSV delivered. Other record classes in CSV pending | PROGRESS.md#v08--portability--2026-12-23, ../Packages/DuoBookKit/Tests/DuoBookPersistenceTests/PortabilityTests.swift |
| [Q147](REQUIREMENTS.md#q147) | V0.8 | Import and reconciliation | L/N statement comparison | Date-scoped reports share one result model across PDF, CSV and JSON | PROGRESS.md#v08--portability--2026-12-23, ../Packages/DuoBookKit/Tests/DuoBookPersistenceTests/PortabilityTests.swift |
| [Q148](REQUIREMENTS.md#q148) | V0.5 | Security and recovery | O restore and device checks | Portable current-ledger records and audit recovered in a fresh store. Later data types pending | PROGRESS.md, ../Packages/DuoBookKit/Tests/DuoBookPersistenceTests/LedgerRecoveryTests.swift |
| [Q149](REQUIREMENTS.md#q149) | V0.5 | Security and recovery | O restore and device checks | Isolated replay, stale preview rejection, encrypted recovery copy and atomic replacement verified | PROGRESS.md, ../Packages/DuoBookKit/Tests/DuoBookPersistenceTests/LedgerRecoveryTests.swift |
| [Q150](REQUIREMENTS.md#q150) | V0.5 | Security and recovery | O restore and device checks | Offline export and restore workflows delivered. Scoped erasure pending | PROGRESS.md, ../Packages/DuoBookKit/Tests/DuoBookPersistenceTests/LedgerRecoveryTests.swift |

## Architecture · Q151–Q175

| Decision | Target | Owner | Verification | State | Evidence |
|---|---|---|---|---|---|
| [Q151](REQUIREMENTS.md#q151) | V0.1 | Application | Workflow or design review | Pending verification | — |
| [Q152](REQUIREMENTS.md#q152) | V0.1 | LedgerDomain | Posting and invariant tests | Pending verification | — |
| [Q153](REQUIREMENTS.md#q153) | V0.1 | LedgerDomain | Posting and invariant tests | Pending verification | — |
| [Q154](REQUIREMENTS.md#q154) | V0.1 | Application | Workflow or design review | Pending verification | — |
| [Q155](REQUIREMENTS.md#q155) | V0.1 | Application | Workflow or design review | Pending verification | — |
| [Q156](REQUIREMENTS.md#q156) | V0.1 | LedgerDomain | Posting and invariant tests | Pending verification | — |
| [Q157](REQUIREMENTS.md#q157) | V0.1 | FinancialCore | Exact numeric unit cases | Currency implemented | PROGRESS.md |
| [Q158](REQUIREMENTS.md#q158) | V0.1 | FinancialCore | Exact numeric unit cases | Pending verification | — |
| [Q159](REQUIREMENTS.md#q159) | V0.1 | FinancialCore | Identity and UUID serialization tests | Typed UUIDs tested | PROGRESS.md, ../Packages/DuoBookKit/Tests/FinancialCoreTests/EntityIDTests.swift |
| [Q160](REQUIREMENTS.md#q160) | V0.1 | LedgerDomain | Posting and invariant tests | Ordered entries and commit-time chart validation tested in memory | PROGRESS.md, ../Packages/DuoBookKit/Tests/LedgerDomainTests/PostingTests.swift, ../Packages/DuoBookKit/Tests/LedgerDomainTests/JournalEntryTests.swift, ../Packages/DuoBookKit/Tests/LedgerDomainTests/InMemoryLedgerTests.swift |
| [Q161](REQUIREMENTS.md#q161) | V0.1 | LedgerDomain | Posting and invariant tests | Incomplete drafts and posting type separation verified | PROGRESS.md, ../Packages/DuoBookKit/Tests/LedgerDomainTests/JournalDraftTests.swift |
| [Q162](REQUIREMENTS.md#q162) | V0.1 | FinancialCore | Exact numeric unit cases | Pending verification | — |
| [Q163](REQUIREMENTS.md#q163) | V0.3 | Application | Workflow or design review | Pending verification | — |
| [Q164](REQUIREMENTS.md#q164) | V0.3 | Application | Workflow or design review | Pending verification | — |
| [Q165](REQUIREMENTS.md#q165) | V0.1 | LedgerDomain | Posting and invariant tests | Pending verification | — |
| [Q166](REQUIREMENTS.md#q166) | V0.3 | Persistence | Disk round trip and fault injection | Package repository and fault injection verified. Large-ledger performance pending | PROGRESS.md, ../Packages/DuoBookKit/Tests/DuoBookPersistenceTests/SwiftDataLedgerRepositoryTests.swift |
| [Q167](REQUIREMENTS.md#q167) | V0.3 | Persistence | Disk round trip and fault injection | Domain mapping and disk reopen verified | PROGRESS.md, ../Packages/DuoBookKit/Tests/DuoBookPersistenceTests/SwiftDataLedgerRepositoryTests.swift |
| [Q168](REQUIREMENTS.md#q168) | V0.3 | Persistence | Disk round trip and fault injection | Pending verification | — |
| [Q169](REQUIREMENTS.md#q169) | V0.3 | Persistence | Disk round trip and fault injection | Journal and balances applied atomically in memory. Durable audit and subledger work pending | PROGRESS.md, ../Packages/DuoBookKit/Tests/LedgerDomainTests/InMemoryLedgerTests.swift |
| [Q170](REQUIREMENTS.md#q170) | V0.2 | FinancialReporting | Independent statements A/B | Pending verification | — |
| [Q171](REQUIREMENTS.md#q171) | V0.1 | Application | Workflow or design review | Pending verification | — |
| [Q172](REQUIREMENTS.md#q172) | V0.3 | Application | Workflow or design review | Pending verification | — |
| [Q173](REQUIREMENTS.md#q173) | V0.1 | Application | Workflow or design review | Pending verification | — |
| [Q174](REQUIREMENTS.md#q174) | V0.1 | Application | Workflow or design review | Package structure verified | PROGRESS.md |
| [Q175](REQUIREMENTS.md#q175) | V0.1 | Application | Workflow or design review | Pending verification | — |

## Schema · Q176–Q200

| Decision | Target | Owner | Verification | State | Evidence |
|---|---|---|---|---|---|
| [Q176](REQUIREMENTS.md#q176) | V0.3 | Persistence | Disk round trip and fault injection | Pending verification | — |
| [Q177](REQUIREMENTS.md#q177) | V0.3 | Persistence | Disk round trip and fault injection | Domain ledger scope tested. Persistence pending | PROGRESS.md, ../Packages/DuoBookKit/Tests/LedgerDomainTests/ChartOfAccountsTests.swift |
| [Q178](REQUIREMENTS.md#q178) | V0.3 | Persistence | Disk round trip and fault injection | Domain chart structure tested. Lifecycle and persistence pending | PROGRESS.md, ../Packages/DuoBookKit/Tests/LedgerDomainTests/ChartOfAccountsTests.swift |
| [Q179](REQUIREMENTS.md#q179) | V0.3 | Persistence | Disk round trip and fault injection | Pending verification | — |
| [Q180](REQUIREMENTS.md#q180) | V0.3 | Persistence | Disk round trip and fault injection | Pending verification | — |
| [Q181](REQUIREMENTS.md#q181) | V0.3 | Persistence | Disk round trip and fault injection | Pending verification | — |
| [Q182](REQUIREMENTS.md#q182) | V0.3 | Persistence | Disk round trip and fault injection | Pending verification | — |
| [Q183](REQUIREMENTS.md#q183) | V0.3 | Persistence | Disk round trip and fault injection | Pending verification | — |
| [Q184](REQUIREMENTS.md#q184) | V0.3 | Persistence | Disk round trip and fault injection | Ordered posting lines and amounts tested. Persistence and FX metadata pending | PROGRESS.md, ../Packages/DuoBookKit/Tests/LedgerDomainTests/JournalEntryTests.swift |
| [Q185](REQUIREMENTS.md#q185) | V0.3 | Persistence | Disk round trip and fault injection | Positive amounts and explicit side tested | PROGRESS.md, ../Packages/DuoBookKit/Tests/LedgerDomainTests/PostingTests.swift |
| [Q186](REQUIREMENTS.md#q186) | V0.3 | Persistence | Disk round trip and fault injection | Durable drafts and atomic promotion verified | PROGRESS.md, ../Packages/DuoBookKit/Tests/DuoBookPersistenceTests/SwiftDataLedgerRepositoryTests.swift |
| [Q187](REQUIREMENTS.md#q187) | V0.1 | FinancialCore | Exact numeric unit cases | Catalog v1, persistence pending | PROGRESS.md |
| [Q188](REQUIREMENTS.md#q188) | V0.1 | FinancialCore | Exact numeric unit cases | Directional rates tested | PROGRESS.md, ../Packages/DuoBookKit/Tests/FinancialCoreTests/RoundingTests.swift |
| [Q189](REQUIREMENTS.md#q189) | V0.3 | Persistence | Disk round trip and fault injection | Pending verification | — |
| [Q190](REQUIREMENTS.md#q190) | V0.6 | Foreign exchange | D/E cross-period replay | Transaction observations and manual dated rates retained locally. Provider timestamps pending | PROGRESS.md, ../Packages/DuoBookKit/Tests/DuoBookPersistenceTests/OfflineFXTests.swift |
| [Q191](REQUIREMENTS.md#q191) | V0.1 | FinancialCore | Exact numeric unit cases | Gregorian day keys tested | PROGRESS.md, ../Packages/DuoBookKit/Tests/FinancialCoreTests/AccountingDateTests.swift |
| [Q192](REQUIREMENTS.md#q192) | V0.3 | Persistence | Disk round trip and fault injection | Pending verification | — |
| [Q193](REQUIREMENTS.md#q193) | V0.3 | Persistence | Disk round trip and fault injection | Pending verification | — |
| [Q194](REQUIREMENTS.md#q194) | V0.3 | Persistence | Disk round trip and fault injection | Pending verification | — |
| [Q195](REQUIREMENTS.md#q195) | V0.3 | Persistence | Disk round trip and fault injection | Ledger record identities and references checked in memory. Persistence pending | PROGRESS.md, ../Packages/DuoBookKit/Tests/LedgerDomainTests/LedgerIntegrityTests.swift |
| [Q196](REQUIREMENTS.md#q196) | V0.3 | Persistence | Disk round trip and fault injection | Pending verification | — |
| [Q197](REQUIREMENTS.md#q197) | V0.3 | Persistence | Disk round trip and fault injection | Journal operation and audit commit verified. Administrative changes pending | PROGRESS.md, ../Packages/DuoBookKit/Tests/DuoBookPersistenceTests/SwiftDataLedgerRepositoryTests.swift |
| [Q198](REQUIREMENTS.md#q198) | V0.3 | Persistence | Disk round trip and fault injection | Synthetic package upgrade, snapshot equality and ending cash verified. App activation pending | PROGRESS.md, ../Packages/DuoBookKit/Tests/DuoBookPersistenceTests/SwiftDataLedgerRepositoryTests.swift |
| [Q199](REQUIREMENTS.md#q199) | V0.3 | Persistence | Disk round trip and fault injection | Pending verification | — |
| [Q200](REQUIREMENTS.md#q200) | V0.3 | Persistence | Disk round trip and fault injection | Pending verification | — |

## Consistency and sync · Q201–Q225

| Decision | Target | Owner | Verification | State | Evidence |
|---|---|---|---|---|---|
| [Q201](REQUIREMENTS.md#q201) | V0.3 | Persistence | Disk round trip and fault injection | Rollback before save and retry after save verified. Forced interruption pending | PROGRESS.md, ../Packages/DuoBookKit/Tests/DuoBookPersistenceTests/SwiftDataLedgerRepositoryTests.swift |
| [Q202](REQUIREMENTS.md#q202) | V0.3 | Persistence | Disk round trip and fault injection | Pending verification | — |
| [Q203](REQUIREMENTS.md#q203) | V0.3 | Persistence | Disk round trip and fault injection | Process-local SwiftData final revision check and save serialized | PROGRESS.md, ../Packages/DuoBookKit/Tests/LedgerDomainTests/InMemoryLedgerTests.swift, ../Packages/DuoBookKit/Tests/DuoBookPersistenceTests/SwiftDataLedgerRepositoryTests.swift |
| [Q204](REQUIREMENTS.md#q204) | V0.3 | Persistence | Disk round trip and fault injection | Durable identical retry and concurrent deduplication verified | PROGRESS.md, ../Packages/DuoBookKit/Tests/LedgerDomainTests/InMemoryLedgerTests.swift, ../Packages/DuoBookKit/Tests/LedgerDomainTests/JournalCorrectionTests.swift, ../Packages/DuoBookKit/Tests/DuoBookPersistenceTests/SwiftDataLedgerRepositoryTests.swift |
| [Q205](REQUIREMENTS.md#q205) | V0.3 | Persistence | Disk round trip and fault injection | Pending verification | — |
| [Q206](REQUIREMENTS.md#q206) | V0.3 | Persistence | Disk round trip and fault injection | Actor-isolated durable save and fresh revision check verified | PROGRESS.md, ../Packages/DuoBookKit/Tests/LedgerDomainTests/InMemoryLedgerTests.swift, ../Packages/DuoBookKit/Tests/DuoBookPersistenceTests/SwiftDataLedgerRepositoryTests.swift |
| [Q207](REQUIREMENTS.md#q207) | V0.2 | FinancialReporting | Independent statements A/B | Pending verification | — |
| [Q208](REQUIREMENTS.md#q208) | V0.3 | Persistence | Disk round trip and fault injection | Pending verification | — |
| [Q209](REQUIREMENTS.md#q209) | V0.4 | Application | Workflow or design review | Pending verification | — |
| [Q210](REQUIREMENTS.md#q210) | Unscheduled | FinancialReporting | Independent statements A/B | Pending verification | — |
| [Q211](REQUIREMENTS.md#q211) | After V1 | Sync | P multi-store simulation | Pending verification | — |
| [Q212](REQUIREMENTS.md#q212) | After V1 | Sync | P multi-store simulation | Pending verification | — |
| [Q213](REQUIREMENTS.md#q213) | After V1 | Sync | P multi-store simulation | Pending verification | — |
| [Q214](REQUIREMENTS.md#q214) | After V1 | Sync | P multi-store simulation | Pending verification | — |
| [Q215](REQUIREMENTS.md#q215) | After V1 | Sync | P multi-store simulation | Pending verification | — |
| [Q216](REQUIREMENTS.md#q216) | After V1 | Sync | P multi-store simulation | Pending verification | — |
| [Q217](REQUIREMENTS.md#q217) | After V1 | Sync | P multi-store simulation | Competing reversals rejected in memory | PROGRESS.md, ../Packages/DuoBookKit/Tests/LedgerDomainTests/JournalCorrectionTests.swift |
| [Q218](REQUIREMENTS.md#q218) | After V1 | Sync | P multi-store simulation | Pending verification | — |
| [Q219](REQUIREMENTS.md#q219) | After V1 | Sync | P multi-store simulation | Pending verification | — |
| [Q220](REQUIREMENTS.md#q220) | After V1 | Sync | P multi-store simulation | Pending verification | — |
| [Q221](REQUIREMENTS.md#q221) | After V1 | Sync | P multi-store simulation | Pending verification | — |
| [Q222](REQUIREMENTS.md#q222) | V0.5 | Quality engineering | Release evidence review | Restore validates ledger replay, audit and statement generation. Specialized subledger checks pending | PROGRESS.md, ../Packages/DuoBookKit/Tests/LedgerDomainTests/LedgerIntegrityTests.swift, ../Packages/DuoBookKit/Tests/DuoBookPersistenceTests/LedgerRecoveryTests.swift |
| [Q223](REQUIREMENTS.md#q223) | V0.5 | Security and recovery | O restore and device checks | Pending verification | — |
| [Q224](REQUIREMENTS.md#q224) | V0.5 | Security and recovery | O restore and device checks | Pending verification | — |
| [Q225](REQUIREMENTS.md#q225) | V0.5 | SwiftUI | Preview and journey review | Pending verification | — |

## Privacy · Q226–Q250

| Decision | Target | Owner | Verification | State | Evidence |
|---|---|---|---|---|---|
| [Q226](REQUIREMENTS.md#q226) | V0.5 | Security and recovery | O restore and device checks | Required app lock with four background intervals. Default is immediate | PROGRESS.md, ../DuoBookTests/LedgerAccessTests.swift |
| [Q227](REQUIREMENTS.md#q227) | V0.5 | Security and recovery | O restore and device checks | Device-owner policy wired. Physical biometric and passcode verification pending | PROGRESS.md, ../DuoBookTests/LedgerAccessTests.swift |
| [Q228](REQUIREMENTS.md#q228) | V0.5 | Security and recovery | O restore and device checks | Fresh authentication and explicit restore confirmation delivered | PROGRESS.md, ../DuoBookTests/LedgerAccessTests.swift |
| [Q229](REQUIREMENTS.md#q229) | V0.5 | Security and recovery | O restore and device checks | Denied unlock and independent sensitive-action authentication tested | PROGRESS.md, ../DuoBookTests/LedgerAccessTests.swift |
| [Q230](REQUIREMENTS.md#q230) | V0.5 | SwiftUI | Preview and journey review | Backgrounding with the restore screen open conceals it until reauthentication in the simulator | PROGRESS.md, ../DuoBookUITests/DuoBookUITests.swift |
| [Q231](REQUIREMENTS.md#q231) | V0.5 | SwiftUI | Preview and journey review | Pending verification | — |
| [Q232](REQUIREMENTS.md#q232) | V0.5 | SwiftUI | Preview and journey review | Pending verification | — |
| [Q233](REQUIREMENTS.md#q233) | V0.5 | SwiftUI | Preview and journey review | Pending verification | — |
| [Q234](REQUIREMENTS.md#q234) | Unscheduled | Security and recovery | O restore and device checks | Pending verification | — |
| [Q235](REQUIREMENTS.md#q235) | V0.5 | Security and recovery | O restore and device checks | Active store and present sidecar backup exclusion verified in simulator. Locked-device file access pending | PROGRESS.md, ../DuoBookTests/WorkspaceWorkflowTests.swift |
| [Q236](REQUIREMENTS.md#q236) | V0.5 | Security and recovery | O restore and device checks | Pending verification | — |
| [Q237](REQUIREMENTS.md#q237) | V0.5 | Security and recovery | O restore and device checks | Complete Protection configured for the active store and recovery copy. Physical validation pending | PROGRESS.md, ../DuoBookTests/WorkspaceWorkflowTests.swift |
| [Q238](REQUIREMENTS.md#q238) | V0.5 | Security and recovery | O restore and device checks | Pending verification | — |
| [Q239](REQUIREMENTS.md#q239) | V0.8 | Import and reconciliation | L/N statement comparison | Import and export use in-memory file contents; protected storage retains staged evidence and decisions | PROGRESS.md#v08--portability--2026-12-23, ../Packages/DuoBookKit/Tests/DuoBookPersistenceTests/PortabilityTests.swift |
| [Q240](REQUIREMENTS.md#q240) | Unscheduled | Security and recovery | O restore and device checks | Pending verification | — |
| [Q241](REQUIREMENTS.md#q241) | V0.5 | Security and recovery | O restore and device checks | Authenticated encrypted backups, tamper rejection and plaintext CSV warning delivered | PROGRESS.md, ../Packages/DuoBookKit/Tests/DuoBookPersistenceTests/LedgerRecoveryTests.swift |
| [Q242](REQUIREMENTS.md#q242) | V0.5 | Security and recovery | O restore and device checks | Password recovery into an independent store verified. Replacement device verification pending | PROGRESS.md, ../Packages/DuoBookKit/Tests/DuoBookPersistenceTests/LedgerRecoveryTests.swift |
| [Q243](REQUIREMENTS.md#q243) | V0.5 | Security and recovery | O restore and device checks | Password loss disclosed. Independent recovery key pending | PROGRESS.md, SECURITY.md |
| [Q244](REQUIREMENTS.md#q244) | V0.5 | Security and recovery | O restore and device checks | Rolling local recovery copy is distinguished from portable backup. Freshness reminders pending | PROGRESS.md, SECURITY.md |
| [Q245](REQUIREMENTS.md#q245) | V0.5 | Security and recovery | O restore and device checks | Active ledger and local recovery files excluded from system backup. Portable Files export is explicit | PROGRESS.md, ../DuoBookTests/WorkspaceWorkflowTests.swift |
| [Q246](REQUIREMENTS.md#q246) | V0.5 | Security and recovery | O restore and device checks | Pending verification | — |
| [Q247](REQUIREMENTS.md#q247) | V0.5 | Security and recovery | O restore and device checks | Pending verification | — |
| [Q248](REQUIREMENTS.md#q248) | After V1 | Security and recovery | O restore and device checks | Pending verification | — |
| [Q249](REQUIREMENTS.md#q249) | V0.5 | Security and recovery | O restore and device checks | Full journal CSV warning and fresh authentication delivered. Export handed to system file exporter | PROGRESS.md, SECURITY.md |
| [Q250](REQUIREMENTS.md#q250) | V0.5 | Security and recovery | O restore and device checks | Pending verification | — |

## Navigation · Q251–Q275

| Decision | Target | Owner | Verification | State | Evidence |
|---|---|---|---|---|---|
| [Q251](REQUIREMENTS.md#q251) | V1.0 | SwiftUI | Preview and journey review | Pending verification | — |
| [Q252](REQUIREMENTS.md#q252) | V0.4 | SwiftUI | Preview and journey review | Pending verification | — |
| [Q253](REQUIREMENTS.md#q253) | V0.4 | SwiftUI | Preview and journey review | Pending verification | — |
| [Q254](REQUIREMENTS.md#q254) | V0.4 | SwiftUI | Preview and journey review | Pending verification | — |
| [Q255](REQUIREMENTS.md#q255) | V0.7 | SwiftUI | Preview and journey review | Pending verification | — |
| [Q256](REQUIREMENTS.md#q256) | V0.4 | SwiftUI | Preview and journey review | Pending verification | — |
| [Q257](REQUIREMENTS.md#q257) | After V1 | SwiftUI | Preview and journey review | Pending verification | — |
| [Q258](REQUIREMENTS.md#q258) | V0.4 | SwiftUI | Preview and journey review | Pending verification | — |
| [Q259](REQUIREMENTS.md#q259) | V0.4 | SwiftUI | Preview and journey review | Guided expense includes amount, expense category and payment account | PROGRESS.md, ../DuoBookTests/WorkspaceWorkflowTests.swift |
| [Q260](REQUIREMENTS.md#q260) | After V1 | SwiftUI | Preview and journey review | Pending verification | — |
| [Q261](REQUIREMENTS.md#q261) | V0.4 | SwiftUI | Preview and journey review | Pending verification | — |
| [Q262](REQUIREMENTS.md#q262) | V0.7 | SwiftUI | Preview and journey review | Pending verification | — |
| [Q263](REQUIREMENTS.md#q263) | V0.4 | SwiftUI | Preview and journey review | Pending verification | — |
| [Q264](REQUIREMENTS.md#q264) | V0.4 | SwiftUI | Preview and journey review | Compound entry validation and durable draft promotion verified | PROGRESS.md, ../DuoBookTests/WorkspaceWorkflowTests.swift |
| [Q265](REQUIREMENTS.md#q265) | V0.4 | SwiftUI | Preview and journey review | Atomic linked reversal and replacement verified. Detailed impact preview pending | PROGRESS.md, ../Packages/DuoBookKit/Tests/LedgerDomainTests/JournalCorrectionTests.swift, ../DuoBookTests/WorkspaceWorkflowTests.swift |
| [Q266](REQUIREMENTS.md#q266) | V0.4 | SwiftUI | Preview and journey review | Account type groups, custom groups and subaccount navigation available | PROGRESS.md, ../DuoBookUITests/DuoBookUITests.swift |
| [Q267](REQUIREMENTS.md#q267) | V0.4 | SwiftUI | Preview and journey review | Account balances and account ledger offered. Specialized account details pending | PROGRESS.md, ../DuoBookUITests/DuoBookUITests.swift |
| [Q268](REQUIREMENTS.md#q268) | V0.6 | SwiftUI | Preview and journey review | Transaction detail and the FX valuation view show native and historical amounts and the rate date | PROGRESS.md |
| [Q269](REQUIREMENTS.md#q269) | V0.4 | SwiftUI | Preview and journey review | Journal grouped by accounting day with each transfer shown once | PROGRESS.md, ../DuoBookTests/WorkspaceWorkflowTests.swift |
| [Q270](REQUIREMENTS.md#q270) | V0.4 | SwiftUI | Preview and journey review | Memo and account search and account filtering available | PROGRESS.md, ../DuoBookUITests/DuoBookUITests.swift |
| [Q271](REQUIREMENTS.md#q271) | V0.4 | SwiftUI | Preview and journey review | Three date-scoped statements and trial balance available with account drill-down where applicable | PROGRESS.md, ../DuoBookUITests/DuoBookUITests.swift |
| [Q272](REQUIREMENTS.md#q272) | V0.7 | SwiftUI | Preview and journey review | Planning tab presents upcoming payments separately from actual reports | PROGRESS.md, ../DuoBookUITests/DuoBookUITests.swift |
| [Q273](REQUIREMENTS.md#q273) | V0.4 | SwiftUI | Preview and journey review | Pending verification | — |
| [Q274](REQUIREMENTS.md#q274) | V1.0 | SwiftUI | Preview and journey review | Traditional Chinese covers all compiler-extracted keys and localized PDF labels. Generated symbol conversion and complete localization acceptance remain open | PROGRESS.md#v10--import-memory-prototype-migration-and-accessibility--2026-12-24, ../DuoBook/Localizable.xcstrings |
| [Q275](REQUIREMENTS.md#q275) | V0.4 | SwiftUI | Preview and journey review | Simulator checks cover unlock reachability, accessible descriptions and text clipping on the lock screen and Traditional Chinese report menu. Physical VoiceOver and the complete adaptive matrix remain open | PROGRESS.md#v10--import-memory-prototype-migration-and-accessibility--2026-12-24, ../DuoBookUITests/DuoBookUITests.swift |

## Design system · Q276–Q300

| Decision | Target | Owner | Verification | State | Evidence |
|---|---|---|---|---|---|
| [Q276](REQUIREMENTS.md#q276) | V0.4 | SwiftUI | Preview and journey review | Pending verification | — |
| [Q277](REQUIREMENTS.md#q277) | V0.4 | SwiftUI | Preview and journey review | Pending verification | — |
| [Q278](REQUIREMENTS.md#q278) | V0.9 | SwiftUI | Preview and journey review | Original ledger-page D bundled and reviewed at small size | PROGRESS.md#v09--release-candidate--2026-12-23, ../DuoBook/Assets.xcassets/AppIcon.appiconset/DuoBook.png |
| [Q279](REQUIREMENTS.md#q279) | V0.4 | SwiftUI | Preview and journey review | Pending verification | — |
| [Q280](REQUIREMENTS.md#q280) | V0.4 | SwiftUI | Preview and journey review | Pending verification | — |
| [Q281](REQUIREMENTS.md#q281) | V0.7 | SwiftUI | Preview and journey review | Pending verification | — |
| [Q282](REQUIREMENTS.md#q282) | V0.4 | SwiftUI | Preview and journey review | Pending verification | — |
| [Q283](REQUIREMENTS.md#q283) | V0.4 | SwiftUI | Preview and journey review | Pending verification | — |
| [Q284](REQUIREMENTS.md#q284) | V0.4 | SwiftUI | Preview and journey review | Pending verification | — |
| [Q285](REQUIREMENTS.md#q285) | V0.4 | SwiftUI | Preview and journey review | Pending verification | — |
| [Q286](REQUIREMENTS.md#q286) | V0.4 | SwiftUI | Preview and journey review | Pending verification | — |
| [Q287](REQUIREMENTS.md#q287) | V0.4 | SwiftUI | Preview and journey review | Pending verification | — |
| [Q288](REQUIREMENTS.md#q288) | V0.4 | SwiftUI | Preview and journey review | Pending verification | — |
| [Q289](REQUIREMENTS.md#q289) | V0.4 | SwiftUI | Preview and journey review | Pending verification | — |
| [Q290](REQUIREMENTS.md#q290) | V0.4 | SwiftUI | Preview and journey review | Pending verification | — |
| [Q291](REQUIREMENTS.md#q291) | V0.4 | SwiftUI | Preview and journey review | Pending verification | — |
| [Q292](REQUIREMENTS.md#q292) | V0.7 | SwiftUI | Preview and journey review | Pending verification | — |
| [Q293](REQUIREMENTS.md#q293) | After V1 | SwiftUI | Preview and journey review | Pending verification | — |
| [Q294](REQUIREMENTS.md#q294) | V0.4 | SwiftUI | Preview and journey review | Pending verification | — |
| [Q295](REQUIREMENTS.md#q295) | V0.4 | SwiftUI | Preview and journey review | Pending verification | — |
| [Q296](REQUIREMENTS.md#q296) | V0.4 | SwiftUI | Preview and journey review | Pending verification | — |
| [Q297](REQUIREMENTS.md#q297) | V0.4 | SwiftUI | Preview and journey review | Pending verification | — |
| [Q298](REQUIREMENTS.md#q298) | V0.4 | SwiftUI | Preview and journey review | Pending verification | — |
| [Q299](REQUIREMENTS.md#q299) | V0.4 | SwiftUI | Preview and journey review | Pending verification | — |
| [Q300](REQUIREMENTS.md#q300) | V0.4 | SwiftUI | Preview and journey review | Pending verification | — |

## Onboarding · Q301–Q325

| Decision | Target | Owner | Verification | State | Evidence |
|---|---|---|---|---|---|
| [Q301](REQUIREMENTS.md#q301) | V0.4 | SwiftUI | Preview and journey review | Pending verification | — |
| [Q302](REQUIREMENTS.md#q302) | V0.4 | SwiftUI | Preview and journey review | Welcome and single-currency setup verified through relaunch | PROGRESS.md, ../DuoBookUITests/DuoBookUITests.swift |
| [Q303](REQUIREMENTS.md#q303) | V0.5 | SwiftUI | Preview and journey review | Pending verification | — |
| [Q304](REQUIREMENTS.md#q304) | V0.4 | SwiftUI | Preview and journey review | Pending verification | — |
| [Q305](REQUIREMENTS.md#q305) | V0.4 | SwiftUI | Preview and journey review | Pending verification | — |
| [Q306](REQUIREMENTS.md#q306) | V0.4 | SwiftUI | Preview and journey review | Pending verification | — |
| [Q307](REQUIREMENTS.md#q307) | V0.4 | LedgerDomain | Posting and invariant tests | Opening boundary and same-day activity tested in memory | PROGRESS.md, ../Packages/DuoBookKit/Tests/LedgerDomainTests/OpeningPositionsTests.swift |
| [Q308](REQUIREMENTS.md#q308) | V0.4 | LedgerDomain | Posting and invariant tests | Pending verification | — |
| [Q309](REQUIREMENTS.md#q309) | V0.4 | SwiftUI | Preview and journey review | Pending verification | — |
| [Q310](REQUIREMENTS.md#q310) | V0.4 | SwiftUI | Preview and journey review | Pending verification | — |
| [Q311](REQUIREMENTS.md#q311) | V0.4 | SwiftUI | Preview and journey review | Single opening cash position and automatic equity offset verified. Multi-position worksheet pending | PROGRESS.md, ../Packages/DuoBookKit/Tests/LedgerDomainTests/OpeningPositionsTests.swift, ../DuoBookTests/WorkspaceWorkflowTests.swift |
| [Q312](REQUIREMENTS.md#q312) | V0.4 | LedgerDomain | Posting and invariant tests | Consolidated opening entry tested. Subledger initialization pending | PROGRESS.md, ../Packages/DuoBookKit/Tests/LedgerDomainTests/OpeningPositionsTests.swift |
| [Q313](REQUIREMENTS.md#q313) | V0.2 | FinancialReporting | Independent statements A/B | Beginning cash and ordinary activity separation tested | PROGRESS.md, ../Packages/DuoBookKit/Tests/LedgerDomainTests/OpeningPositionsTests.swift |
| [Q314](REQUIREMENTS.md#q314) | V0.6 | Foreign exchange | D/E cross-period replay | Pending verification | — |
| [Q315](REQUIREMENTS.md#q315) | V0.7 | Investments | F/G lot reconciliation | Pending verification | — |
| [Q316](REQUIREMENTS.md#q316) | V0.7 | Liabilities | C/H payment fixtures | Pending verification | — |
| [Q317](REQUIREMENTS.md#q317) | V0.4 | LedgerDomain | Posting and invariant tests | Pending verification | — |
| [Q318](REQUIREMENTS.md#q318) | V0.4 | SwiftUI | Preview and journey review | Pending verification | — |
| [Q319](REQUIREMENTS.md#q319) | V0.4 | SwiftUI | Preview and journey review | Pending verification | — |
| [Q320](REQUIREMENTS.md#q320) | V0.4 | SwiftUI | Preview and journey review | Linked reversal preserves original entry and updates reports | PROGRESS.md, ../Packages/DuoBookKit/Tests/LedgerDomainTests/JournalCorrectionTests.swift, ../DuoBookTests/WorkspaceWorkflowTests.swift |
| [Q321](REQUIREMENTS.md#q321) | V0.5 | SwiftUI | Preview and journey review | Pending verification | — |
| [Q322](REQUIREMENTS.md#q322) | V0.8 | Import and reconciliation | L/N statement comparison | A dedicated read-only prototype preview converts supported USD activity into an empty workspace. Representative device-data migration remains open | PROGRESS.md#v10--import-memory-prototype-migration-and-accessibility--2026-12-24, DATA_MODEL.md#prototype-migration-contract, ../DuoBookTests/WorkspaceWorkflowTests.swift |
| [Q323](REQUIREMENTS.md#q323) | V0.8 | Import and reconciliation | L/N statement comparison | Prototype activation requires acknowledgment of source assumptions and rejects invalid, stale or overlapping history. Unsupported legacy records are blocked | PROGRESS.md#v10--import-memory-prototype-migration-and-accessibility--2026-12-24, DATA_MODEL.md#prototype-migration-contract, ../DuoBookTests/WorkspaceWorkflowTests.swift |
| [Q324](REQUIREMENTS.md#q324) | V0.4 | SwiftUI | Preview and journey review | Pending verification | — |
| [Q325](REQUIREMENTS.md#q325) | V0.4 | SwiftUI | Preview and journey review | Pending verification | — |

## Stress cases · Q326–Q350

| Decision | Target | Owner | Verification | State | Evidence |
|---|---|---|---|---|---|
| [Q326](REQUIREMENTS.md#q326) | V0.7 | Liabilities | C/H payment fixtures | Explicit issuer allocation overrides proportional operating and investing allocation | PROGRESS.md, ../Packages/DuoBookKit/Tests/DuoBookPersistenceTests/SpecializedWorkflowTests.swift |
| [Q327](REQUIREMENTS.md#q327) | V0.7 | Liabilities | C/H payment fixtures | Card credit balance preserved and identified in the balance-sheet presentation | PROGRESS.md, ../Packages/DuoBookKit/Tests/DuoBookPersistenceTests/SpecializedWorkflowTests.swift |
| [Q328](REQUIREMENTS.md#q328) | V0.7 | Liabilities | C/H payment fixtures | Refund period and receipt link verified. Separate budget disclosure pending | PROGRESS.md, ../Packages/DuoBookKit/Tests/DuoBookPersistenceTests/SpecializedWorkflowTests.swift |
| [Q329](REQUIREMENTS.md#q329) | V0.6 | Foreign exchange | D/E cross-period replay | Same-currency foreign transfer carries allocated cost without realization | PROGRESS.md, ../Packages/DuoBookKit/Tests/DuoBookPersistenceTests/OfflineFXTests.swift |
| [Q330](REQUIREMENTS.md#q330) | V0.6 | Foreign exchange | D/E cross-period replay | Foreign spending uses transaction-rate expense and weighted cash cost | PROGRESS.md |
| [Q331](REQUIREMENTS.md#q331) | V0.6 | Foreign exchange | D/E cross-period replay | Partial and final disposals exhaust the remaining carrying cost | PROGRESS.md, ../Packages/DuoBookKit/Tests/DuoBookPersistenceTests/OfflineFXTests.swift |
| [Q332](REQUIREMENTS.md#q332) | V0.6 | Foreign exchange | D/E cross-period replay | Linked correction replay, stale review protection and invalid-history rejection verified. Period locks pending | PROGRESS.md, ../Packages/DuoBookKit/Tests/DuoBookPersistenceTests/OfflineFXTests.swift |
| [Q333](REQUIREMENTS.md#q333) | V0.6 | Foreign exchange | D/E cross-period replay | Opposite liability valuation and base or native cash settlement supported | PROGRESS.md, ../Packages/DuoBookKit/Tests/DuoBookPersistenceTests/OfflineFXTests.swift |
| [Q334](REQUIREMENTS.md#q334) | V0.6 | Foreign exchange | D/E cross-period replay | Realized gains and change in outstanding adjustment combined over reporting boundaries | PROGRESS.md, ../Packages/DuoBookKit/Tests/DuoBookPersistenceTests/OfflineFXTests.swift |
| [Q335](REQUIREMENTS.md#q335) | V0.7 | Investments | F/G lot reconciliation | Pending verification | — |
| [Q336](REQUIREMENTS.md#q336) | V0.7 | FinancialReporting | Independent statements A/B | Pending verification | — |
| [Q337](REQUIREMENTS.md#q337) | V0.7 | Investments | F/G lot reconciliation | Missing and earlier investment quotes are identified in the position view | PROGRESS.md, ../Packages/DuoBookKit/Tests/DuoBookPersistenceTests/SpecializedWorkflowTests.swift |
| [Q338](REQUIREMENTS.md#q338) | V0.7 | Investments | F/G lot reconciliation | Overselling rejected atomically | PROGRESS.md, ../Packages/DuoBookKit/Tests/DuoBookPersistenceTests/SpecializedWorkflowTests.swift |
| [Q339](REQUIREMENTS.md#q339) | V0.7 | Liabilities | C/H payment fixtures | Pending verification | — |
| [Q340](REQUIREMENTS.md#q340) | Unscheduled | Liabilities | C/H payment fixtures | Pending verification | — |
| [Q341](REQUIREMENTS.md#q341) | V0.1 | LedgerDomain | Posting and invariant tests | Pending verification | — |
| [Q342](REQUIREMENTS.md#q342) | V0.3 | LedgerDomain | Posting and invariant tests | Pending verification | — |
| [Q343](REQUIREMENTS.md#q343) | V0.1 | LedgerDomain | Posting and invariant tests | Correction chains checked during application and read-only auditing | PROGRESS.md, ../Packages/DuoBookKit/Tests/LedgerDomainTests/JournalCorrectionTests.swift, ../Packages/DuoBookKit/Tests/LedgerDomainTests/LedgerIntegrityTests.swift |
| [Q344](REQUIREMENTS.md#q344) | Unscheduled | FinancialReporting | Independent statements A/B | Pending verification | — |
| [Q345](REQUIREMENTS.md#q345) | V0.2 | FinancialReporting | Independent statements A/B | Noncash investing and financing portions excluded and disclosed | PROGRESS.md, ../Packages/DuoBookKit/Tests/FinancialReportingTests/V02ReportingTests.swift |
| [Q346](REQUIREMENTS.md#q346) | V0.2 | FinancialReporting | Independent statements A/B | Mixed cash and direct financing allocation and gross cash paths tested | PROGRESS.md, ../Packages/DuoBookKit/Tests/FinancialReportingTests/V02ReportingTests.swift |
| [Q347](REQUIREMENTS.md#q347) | V0.6 | FinancialReporting | Independent statements A/B | Currency effect on cash is reported separately and reconciled across the year boundary | PROGRESS.md, ../Packages/DuoBookKit/Tests/DuoBookPersistenceTests/OfflineFXTests.swift |
| [Q348](REQUIREMENTS.md#q348) | V0.1 | FinancialCore | Exact numeric unit cases | Stable minor-unit allocation tested | PROGRESS.md, ../Packages/DuoBookKit/Tests/FinancialCoreTests/RoundingTests.swift |
| [Q349](REQUIREMENTS.md#q349) | V0.1 | FinancialCore | Exact numeric unit cases | Journal total overflow tested. Other checks pending | PROGRESS.md, ../Packages/DuoBookKit/Tests/LedgerDomainTests/JournalEntryTests.swift |
| [Q350](REQUIREMENTS.md#q350) | V0.1 | Quality engineering | Release evidence review | Mandatory V0.1 ledger invariant suite passed | PROGRESS.md, ../Packages/DuoBookKit/Tests/FinancialReportingTests/V01AcceptanceTests.swift |

## Testing · Q351–Q375

| Decision | Target | Owner | Verification | State | Evidence |
|---|---|---|---|---|---|
| [Q351](REQUIREMENTS.md#q351) | V0.1 | Quality engineering | Release evidence review | Pending verification | — |
| [Q352](REQUIREMENTS.md#q352) | V0.1 | Quality engineering | Release evidence review | Pending verification | — |
| [Q353](REQUIREMENTS.md#q353) | V0.1 | Quality engineering | Release evidence review | Pending verification | — |
| [Q354](REQUIREMENTS.md#q354) | V0.2 | Quality engineering | Release evidence review | Dataset A exact ledger balances and statement totals verified | PROGRESS.md, ../Packages/DuoBookKit/Tests/FinancialReportingTests/V01AcceptanceTests.swift, ../Packages/DuoBookKit/Tests/FinancialReportingTests/V02ReportingTests.swift |
| [Q355](REQUIREMENTS.md#q355) | V0.2 | Quality engineering | Release evidence review | Pending verification | — |
| [Q356](REQUIREMENTS.md#q356) | V0.1 | Quality engineering | Release evidence review | Pending verification | — |
| [Q357](REQUIREMENTS.md#q357) | V0.1 | Quality engineering | Release evidence review | Cash and integrity verified after each Dataset A commit | PROGRESS.md, ../Packages/DuoBookKit/Tests/FinancialReportingTests/V01AcceptanceTests.swift |
| [Q358](REQUIREMENTS.md#q358) | V0.1 | Quality engineering | Release evidence review | Pending verification | — |
| [Q359](REQUIREMENTS.md#q359) | V0.1 | Quality engineering | Release evidence review | Pending verification | — |
| [Q360](REQUIREMENTS.md#q360) | V0.1 | Quality engineering | Release evidence review | Pending verification | — |
| [Q361](REQUIREMENTS.md#q361) | V0.1 | Quality engineering | Release evidence review | Pending verification | — |
| [Q362](REQUIREMENTS.md#q362) | V0.1 | Quality engineering | Release evidence review | Precision matrix passed | PROGRESS.md |
| [Q363](REQUIREMENTS.md#q363) | V0.1 | Quality engineering | Release evidence review | Pending verification | — |
| [Q364](REQUIREMENTS.md#q364) | V0.3 | Quality engineering | Release evidence review | Pending verification | — |
| [Q365](REQUIREMENTS.md#q365) | V0.3 | Quality engineering | Release evidence review | Disk journal, audit, balances and sample reports verified after reopen | PROGRESS.md, ../Packages/DuoBookKit/Tests/DuoBookPersistenceTests/SwiftDataLedgerRepositoryTests.swift |
| [Q366](REQUIREMENTS.md#q366) | V0.3 | Quality engineering | Release evidence review | Before-save rollback and after-save acknowledgment failure verified | PROGRESS.md, ../Packages/DuoBookKit/Tests/DuoBookPersistenceTests/SwiftDataLedgerRepositoryTests.swift |
| [Q367](REQUIREMENTS.md#q367) | V0.3 | Quality engineering | Release evidence review | Synthetic package V1 to V2 fixtures verified. Prototype migration fixture pending | PROGRESS.md, ../Packages/DuoBookKit/Tests/DuoBookPersistenceTests/SwiftDataLedgerRepositoryTests.swift |
| [Q368](REQUIREMENTS.md#q368) | V0.6 | Quality engineering | Release evidence review | Pending verification | — |
| [Q369](REQUIREMENTS.md#q369) | After V1 | Quality engineering | Release evidence review | Pending verification | — |
| [Q370](REQUIREMENTS.md#q370) | V0.5 | Quality engineering | Release evidence review | Pending verification | — |
| [Q371](REQUIREMENTS.md#q371) | V0.4 | Quality engineering | Release evidence review | Simulator journey covers setup, accounts, drafts, reports and relaunch | PROGRESS.md, ../DuoBookUITests/DuoBookUITests.swift |
| [Q372](REQUIREMENTS.md#q372) | V0.4 | Quality engineering | Release evidence review | Pending verification | — |
| [Q373](REQUIREMENTS.md#q373) | V0.1 | Quality engineering | Release evidence review | Pending verification | — |
| [Q374](REQUIREMENTS.md#q374) | V0.1 | Quality engineering | Release evidence review | Pending verification | — |
| [Q375](REQUIREMENTS.md#q375) | V0.1 | Quality engineering | Release evidence review | Pending verification | — |

## Performance · Q376–Q400

| Decision | Target | Owner | Verification | State | Evidence |
|---|---|---|---|---|---|
| [Q376](REQUIREMENTS.md#q376) | V0.9 | Quality engineering | Release evidence review | Synthetic approximately 30-year journal used for statement scale checks. Long-term durable usage pending | PROGRESS.md#v09--release-candidate--2026-12-23, ../Packages/DuoBookKit/Tests/DuoBookPersistenceTests/ReleaseCandidateBenchmarks.swift |
| [Q377](REQUIREMENTS.md#q377) | V0.9 | Quality engineering | Release evidence review | Exact statements verified for 1k, 25k, 100k and 500k entries on an optimized Mac host | PROGRESS.md#v09--release-candidate--2026-12-23, ../Packages/DuoBookKit/Tests/DuoBookPersistenceTests/ReleaseCandidateBenchmarks.swift |
| [Q378](REQUIREMENTS.md#q378) | V0.9 | Quality engineering | Release evidence review | Pending verification | — |
| [Q379](REQUIREMENTS.md#q379) | V0.9 | Quality engineering | Release evidence review | Pending verification | — |
| [Q380](REQUIREMENTS.md#q380) | V0.9 | Quality engineering | Release evidence review | First and repeat host statement timings recorded. Physical timings remain open | PROGRESS.md#v09--release-candidate--2026-12-23, ../Packages/DuoBookKit/Tests/DuoBookPersistenceTests/ReleaseCandidateBenchmarks.swift |
| [Q381](REQUIREMENTS.md#q381) | V0.4 | Application | Workflow or design review | Pending verification | — |
| [Q382](REQUIREMENTS.md#q382) | V0.4 | Persistence | Disk round trip and fault injection | Pending verification | — |
| [Q383](REQUIREMENTS.md#q383) | V0.4 | Persistence | Disk round trip and fault injection | Pending verification | — |
| [Q384](REQUIREMENTS.md#q384) | V0.1 | LedgerDomain | Posting and invariant tests | Single journal pass and child-first rollups tested | PROGRESS.md, ../Packages/DuoBookKit/Tests/FinancialReportingTests/BalanceAggregationTests.swift |
| [Q385](REQUIREMENTS.md#q385) | V0.3 | Persistence | Disk round trip and fault injection | Pending verification | — |
| [Q386](REQUIREMENTS.md#q386) | V0.3 | Persistence | Disk round trip and fault injection | Pending verification | — |
| [Q387](REQUIREMENTS.md#q387) | Unscheduled | Persistence | Disk round trip and fault injection | Pending verification | — |
| [Q388](REQUIREMENTS.md#q388) | Unscheduled | Persistence | Disk round trip and fault injection | Pending verification | — |
| [Q389](REQUIREMENTS.md#q389) | Unscheduled | Persistence | Disk round trip and fault injection | Pending verification | — |
| [Q390](REQUIREMENTS.md#q390) | Unscheduled | Persistence | Disk round trip and fault injection | Pending verification | — |
| [Q391](REQUIREMENTS.md#q391) | V0.8 | Import and reconciliation | L/N statement comparison | The file-picker import streams the source in 64 KiB chunks. The optimized 100k host fixture passes the 250 MB end-to-end peak RSS gate. Physical-device acceptance remains open | PROGRESS.md#v10--streamed-statement-imports--2026-12-25, ../Packages/DuoBookKit/Tests/DuoBookPersistenceTests/ReleaseCandidateBenchmarks.swift |
| [Q392](REQUIREMENTS.md#q392) | V0.8 | Import and reconciliation | L/N statement comparison | Approved commits limited to 500 decisions with atomic rollback. Device tuning pending | PROGRESS.md#v08--portability--2026-12-23, ../Packages/DuoBookKit/Tests/DuoBookPersistenceTests/PortabilityTests.swift |
| [Q393](REQUIREMENTS.md#q393) | V0.8 | Import and reconciliation | L/N statement comparison | Pending sessions, mapping snapshots and stable row identities survive disk reopen and full recovery | PROGRESS.md#v08--portability--2026-12-23, ../Packages/DuoBookKit/Tests/DuoBookPersistenceTests/PortabilityTests.swift |
| [Q394](REQUIREMENTS.md#q394) | V0.9 | Quality engineering | Release evidence review | The isolated optimized 100k benchmark enforces a 250 MB host peak RSS budget through reopen. Physical-device peak and retained memory remain open | PROGRESS.md#v10--streamed-statement-imports--2026-12-25, ../Packages/DuoBookKit/Tests/DuoBookPersistenceTests/ReleaseCandidateBenchmarks.swift |
| [Q395](REQUIREMENTS.md#q395) | Unscheduled | Persistence | Disk round trip and fault injection | Pending verification | — |
| [Q396](REQUIREMENTS.md#q396) | V0.5 | Persistence | Disk round trip and fault injection | Pending verification | — |
| [Q397](REQUIREMENTS.md#q397) | V0.5 | Persistence | Disk round trip and fault injection | Pending verification | — |
| [Q398](REQUIREMENTS.md#q398) | V0.5 | Persistence | Disk round trip and fault injection | Pending verification | — |
| [Q399](REQUIREMENTS.md#q399) | V0.9 | Quality engineering | Release evidence review | Opt-in harness reports synthetic timing, row counts and integrity assertions. Production instrumentation pending | PROGRESS.md#v09--release-candidate--2026-12-23, ../Packages/DuoBookKit/Tests/DuoBookPersistenceTests/ReleaseCandidateBenchmarks.swift |
| [Q400](REQUIREMENTS.md#q400) | V0.9 | Quality engineering | Release evidence review | Pending verification | — |

## Release scope · Q401–Q425

| Decision | Target | Owner | Verification | State | Evidence |
|---|---|---|---|---|---|
| [Q401](REQUIREMENTS.md#q401) | V0.1 | Application | Workflow or design review | Pending verification | — |
| [Q402](REQUIREMENTS.md#q402) | V0.1 | Application | Workflow or design review | Pending verification | — |
| [Q403](REQUIREMENTS.md#q403) | V0.4 | Application | Workflow or design review | Pending verification | — |
| [Q404](REQUIREMENTS.md#q404) | V0.1 | FinancialCore | Exact numeric unit cases | FinancialCore primitives tested | PROGRESS.md |
| [Q405](REQUIREMENTS.md#q405) | V0.1 | LedgerDomain | Posting and invariant tests | V0.1 in-memory ledger and integrity accepted | PROGRESS.md, ../Packages/DuoBookKit/Tests/LedgerDomainTests/InMemoryLedgerTests.swift, ../Packages/DuoBookKit/Tests/LedgerDomainTests/LedgerIntegrityTests.swift, ../Packages/DuoBookKit/Tests/FinancialReportingTests/V01AcceptanceTests.swift |
| [Q406](REQUIREMENTS.md#q406) | V0.1 | LedgerDomain | Posting and invariant tests | Separate USD and TWD books accepted. Mixed-currency activity rejected in both | PROGRESS.md, ../Packages/DuoBookKit/Tests/LedgerDomainTests/PostingTests.swift, ../Packages/DuoBookKit/Tests/FinancialReportingTests/V01AcceptanceTests.swift |
| [Q407](REQUIREMENTS.md#q407) | V0.2 | FinancialReporting | Independent statements A/B | Three single-currency statements verified in DuoBookKit | PROGRESS.md, ../Packages/DuoBookKit/Tests/FinancialReportingTests/V02ReportingTests.swift |
| [Q408](REQUIREMENTS.md#q408) | V0.2 | FinancialReporting | Independent statements A/B | Journal, account ledger and trial balance APIs verified | PROGRESS.md, ../Packages/DuoBookKit/Tests/FinancialReportingTests/V02ReportingTests.swift |
| [Q409](REQUIREMENTS.md#q409) | V0.2 | Quality engineering | Release evidence review | Dataset A, compound activity and invalid reporting cases passed | PROGRESS.md, ../Packages/DuoBookKit/Tests/FinancialReportingTests/V02ReportingTests.swift |
| [Q410](REQUIREMENTS.md#q410) | V0.3 | Persistence | Disk round trip and fault injection | Package local atomic storage and synthetic migration verified with sync disabled | PROGRESS.md, ../Packages/DuoBookKit/Tests/DuoBookPersistenceTests/SwiftDataLedgerRepositoryTests.swift |
| [Q411](REQUIREMENTS.md#q411) | V0.3 | Persistence | Disk round trip and fault injection | Prototype remains accessible alongside the new store. Prototype conversion pending | PROGRESS.md |
| [Q412](REQUIREMENTS.md#q412) | V0.4 | SwiftUI | Preview and journey review | Local workspace screens, journal and report journey verified | PROGRESS.md, ../DuoBookUITests/DuoBookUITests.swift |
| [Q413](REQUIREMENTS.md#q413) | V0.4 | SwiftUI | Preview and journey review | Home, Accounts, Transactions and Reports tabs available | PROGRESS.md, ../DuoBookUITests/DuoBookUITests.swift |
| [Q414](REQUIREMENTS.md#q414) | V0.4 | SwiftUI | Preview and journey review | Native controls and basic income chart delivered. Accessibility acceptance pending | PROGRESS.md |
| [Q415](REQUIREMENTS.md#q415) | V0.5 | Security and recovery | O restore and device checks | Implementation and automated recovery verified. Physical checks before personal beta pending | PROGRESS.md, ../Packages/DuoBookKit/Tests/DuoBookPersistenceTests/LedgerRecoveryTests.swift |
| [Q416](REQUIREMENTS.md#q416) | V0.5 | Quality engineering | Release evidence review | Pending verification | — |
| [Q417](REQUIREMENTS.md#q417) | V0.6 | Foreign exchange | D/E cross-period replay | Offline USD and TWD cash and foreign principal delivered. Later debt schedules and external rates pending | PROGRESS.md, ../Packages/DuoBookKit/Tests/DuoBookPersistenceTests/OfflineFXTests.swift |
| [Q418](REQUIREMENTS.md#q418) | V0.6 | Quality engineering | Release evidence review | 2,000 then 1,000 TWD FX and cash effects, 3,000 cumulative, and zero remaining basis verified | PROGRESS.md, ../Packages/DuoBookKit/Tests/DuoBookPersistenceTests/OfflineFXTests.swift |
| [Q419](REQUIREMENTS.md#q419) | V0.7 | Investments | F/G lot reconciliation | Book-currency stocks, ETFs, splits, trades, transfers, dividends and manual quotes verified | PROGRESS.md, ../Packages/DuoBookKit/Tests/DuoBookPersistenceTests/SpecializedWorkflowTests.swift |
| [Q420](REQUIREMENTS.md#q420) | V0.7 | Liabilities | C/H payment fixtures | Basic card and fixed-payment loan workflows verified. Advanced schedules and matching pending | PROGRESS.md, ../Packages/DuoBookKit/Tests/DuoBookPersistenceTests/SpecializedWorkflowTests.swift |
| [Q421](REQUIREMENTS.md#q421) | V0.7 | Planning | M plan isolation | Category budgets, virtual goals, explicit recurrence and Planning delivered. Notifications pending | PROGRESS.md, ../Packages/DuoBookKit/Tests/DuoBookPersistenceTests/SpecializedWorkflowTests.swift |
| [Q422](REQUIREMENTS.md#q422) | V0.8 | Import and reconciliation | L/N statement comparison | Core portability workflows have automated coverage. See scale, matching and migration limits in milestone log | PROGRESS.md#v08--portability--2026-12-23, ../Packages/DuoBookKit/Tests/DuoBookPersistenceTests/PortabilityTests.swift |
| [Q423](REQUIREMENTS.md#q423) | V1.0 | Sync | P multi-store simulation | Local-only candidate supports portable ledger recovery. Independent physical recovery and prototype migration remain open | PROGRESS.md#v10--public-release-preparation--2026-12-24 |
| [Q424](REQUIREMENTS.md#q424) | V0.9 | Quality engineering | Release evidence review | Local 1.0.0 archive, simulator accessibility audits and synthetic migration evidence are available. Signing, physical evidence and complete bilingual accessibility acceptance remain open | PROGRESS.md#v10--import-memory-prototype-migration-and-accessibility--2026-12-24, PROGRESS.md#v10--public-release-preparation--2026-12-24 |
| [Q425](REQUIREMENTS.md#q425) | V0.1 | Application | Workflow or design review | Pending verification | — |

## Engineering practice · Q426–Q450

| Decision | Target | Owner | Verification | State | Evidence |
|---|---|---|---|---|---|
| [Q426](REQUIREMENTS.md#q426) | V0.1 | Application | Workflow or design review | Pending verification | — |
| [Q427](REQUIREMENTS.md#q427) | V0.1 | Application | Workflow or design review | App, tests and package aligned | PROGRESS.md |
| [Q428](REQUIREMENTS.md#q428) | V0.1 | Application | Workflow or design review | Simulator baseline verified | PROGRESS.md |
| [Q429](REQUIREMENTS.md#q429) | V0.1 | Application | Workflow or design review | Package structure verified | PROGRESS.md |
| [Q430](REQUIREMENTS.md#q430) | V0.1 | Application | Workflow or design review | Direct dependency build passed | PROGRESS.md |
| [Q431](REQUIREMENTS.md#q431) | V0.1 | Application | Workflow or design review | Pending verification | — |
| [Q432](REQUIREMENTS.md#q432) | V0.1 | Application | Workflow or design review | Pending verification | — |
| [Q433](REQUIREMENTS.md#q433) | V0.1 | Application | Workflow or design review | Pending verification | — |
| [Q434](REQUIREMENTS.md#q434) | V0.1 | Application | Workflow or design review | Pending verification | — |
| [Q435](REQUIREMENTS.md#q435) | V0.1 | Application | Workflow or design review | Pending verification | — |
| [Q436](REQUIREMENTS.md#q436) | V0.1 | Quality engineering | Release evidence review | V0.1 build and regression evidence recorded | PROGRESS.md |
| [Q437](REQUIREMENTS.md#q437) | V0.1 | Application | Workflow or design review | Pending verification | — |
| [Q438](REQUIREMENTS.md#q438) | V0.1 | Application | Workflow or design review | Pending verification | — |
| [Q439](REQUIREMENTS.md#q439) | V0.1 | Application | Workflow or design review | Pending verification | — |
| [Q440](REQUIREMENTS.md#q440) | V0.1 | Application | Workflow or design review | Pending verification | — |
| [Q441](REQUIREMENTS.md#q441) | Spec v1.0 | Application | Document review | Documented | ../README.md |
| [Q442](REQUIREMENTS.md#q442) | Spec v1.0 | Application | Document review | Documented | requirements.json |
| [Q443](REQUIREMENTS.md#q443) | Spec v1.0 | Application | Document review | Documented | adr/README.md |
| [Q444](REQUIREMENTS.md#q444) | Spec v1.0 | SwiftUI | Document review | English and Taiwan Traditional Chinese guides and application catalog delivered. Localization review remains open | PROGRESS.md#v10--public-release-preparation--2026-12-24, USER_GUIDE.md, USER_GUIDE.zh-Hant.md |
| [Q445](REQUIREMENTS.md#q445) | Spec v1.0 | Application | Document review | Documented | ../AGENTS.md |
| [Q446](REQUIREMENTS.md#q446) | Spec v1.0 | Application | Document review | M01–M18 engineering acceptance recorded | ROADMAP.md, PROGRESS.md |
| [Q447](REQUIREMENTS.md#q447) | V0.1 | Application | Workflow or design review | Pending verification | — |
| [Q448](REQUIREMENTS.md#q448) | V0.1 | Quality engineering | Release evidence review | V0.1 engineering sign-off recorded. V0.2 gates remain pending | PROGRESS.md |
| [Q449](REQUIREMENTS.md#q449) | Spec v1.0 | Application | Document review | Documented | ../AGENTS.md |
| [Q450](REQUIREMENTS.md#q450) | Spec v1.0 | Application | Document review | Documented | PROGRESS.md |

## Final amendments · Q451–Q455

| Decision | Target | Owner | Verification | State | Evidence |
|---|---|---|---|---|---|
| [Q451](REQUIREMENTS.md#q451) | V0.1 | Application | Workflow or design review | Simulator baseline verified | PROGRESS.md |
| [Q452](REQUIREMENTS.md#q452) | Spec v1.0 | Application | Document review | Documented | generate.py |
| [Q453](REQUIREMENTS.md#q453) | Spec v1.0 | Application | Document review | Documented | PRODUCT.md |
| [Q454](REQUIREMENTS.md#q454) | Spec v1.0 | LedgerDomain | Document review | Documented | ACCOUNTING.md |
| [Q455](REQUIREMENTS.md#q455) | Spec v1.0 | Application | Document review | Documented | PROGRESS.md |
