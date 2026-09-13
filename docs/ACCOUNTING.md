# Accounting policies · Specification v1.0

This is DuoBook’s authoritative financial algorithm reference (Q454). These are personal reporting conventions. All examples omit fees unless shown. Preserve stable inputs and calculation versions for replay.

## Posting contract · Q21–Q30, Q160–Q162, Q181–Q197

1. Resolve the active ledger, operation ID, open date, ordered lines and account references. Reject archived, group, foreign-ledger or nonexistent accounts. A draft may be incomplete. Future instructions remain pending.
2. Require at least two lines and distinct accounts. Each line has a side and positive original and base Int64 amounts. Use checked arithmetic, including aggregation and conversion. Reject overflow and unsupported precision. Never infer a missing foreign rate as parity.
3. Require exact equality of base debit and credit totals. Ordinary same-currency movements conserve native units. FX disposals can have separate base-only gain or loss lines. Validate the entire economic event and related subledgers before committing.
4. Compute debit-positive movement as debits less credits. Assets and expenses normally display it as-is. Liabilities, equity and income normally negate it. A contra account reverses normal side but reduces its parent type total. Aggregate group descendants once. Permit opposite balances, with warnings.
5. Persist immutable entries, linked auxiliary records, audit, idempotency result and revision together. Equal retry returns the previous result. Reject different content under the same ID. Verify rollback after reopening the store.

## Calendar and corrections · Q35–Q36, Q307–Q317, Q341–Q344

Use the Gregorian ledger day independent of device travel. Opening is immediately before normal activity on the chosen day. Sort by effective day, business sequence and stable ID. Preserve broker execution order and recording timestamps separately. Include both interval endpoints in day-based reports. Use calendar successors for exclusive upper bounds.

Debit assets and credit debts at opening, offset the difference to opening equity on the appropriate side, omitting a zero line. Seed holdings, loan principal and FX basis together. Opening cash belongs in beginning cash. Exclude opening positions from income and period cash activities. Document omitted preexisting assets separately from new income.

Edit and Undo post linked counterentries with swapped sides, preserving the corresponding historical amounts. Add a replacement for edits. Only one effective reversal per original. Reject cycles and surface competing proposals. Reconstruct affected later basis and report changes in effective order before committing corrections. Reopen locked periods explicitly or approve a documented current adjustment. Preserve issued snapshots, including source revisions, policy and valuation inputs.

## Reporting · Q38–Q55, Q75, Q345–Q347

| Result | Calculation and checks |
|---|---|
| Trial balance | Sum positive net debit balances and absolute net credit balances over posting accounts. Require exact equality. |
| Financial position | Through the inclusive date, assets equal liabilities plus equity. Virtually close prior earnings and show current fiscal earnings. Reclassify card overpayments as receivables and principal due within twelve months as current. |
| Income | Period income less expenses including period FX changes. Separate regular results from investment gains and losses. |
| Equity movement | Beginning equity plus net income plus direct equity changes equals ending equity. Never include earnings twice. |
| Net worth | Accounting equity plus incremental market differences relative to carrying amounts. Never add an FX adjustment already reflected in equity. Disclose missing prices. |
| Savings rate | (Regular income − living costs) / regular income. Require positive denominator. Exclude investment returns. |
| Cash | Beginning cash + operating + investing + financing + FX effect on cash = ending cash. Compare with independently valued eligible balances. |

Default cash includes cash wallets, checking and demand deposits, including foreign demand cash. Fixed-term deposits require explicit eligibility. Allocate at line level. Exclude internal transfers, classify fees separately and disclose noncash investing and financing outside cash totals.

| Activity | Examples |
|---|---|
| Operating | Salary, living costs, rent, interest paid or received, dividends received |
| Investing | Securities and property purchases or disposals, equipment |
| Financing | Borrowing and principal repayments |

Preserve the classification applied to each event. A 20,000 mortgage payment with 5,000 interest produces operating −5,000 and financing −15,000. For a 1,000,000 vehicle with 200,000 down and 800,000 paid directly by the lender, show −200,000 investing and disclose 800,000 noncash. When the loan first enters cash, show +800,000 financing and −1,000,000 investing.

## Currency and allocation · Q49–Q52, Q187–Q190, Q329–Q335, Q348–Q349

- Store minor units using historical currency exponent. JPY uses 0, USD and TWD 2, KWD 3. Use Decimal rates in destination per source units. Convert major amount × rate, quantize once to destination units and preserve both posted amounts. Round midpoint ties to even, including negative amounts. V0.6 requires zero unexplained residual in book minor units. If an actual book amount is supplied, it must match the rounded conversion. Record disclosed fees separately.
- For proportional allocations, floor each nonnegative minor-unit share, distribute the residual one unit at a time in descending fractional remainder order, breaking ties by stable order. Reject invalid weights. Allocate 10,000 equally as 3,334 + 3,333 + 3,333.
- Maintain original quantity Q and total historical base cost C per monetary account. On partial disposal q allocate rounded C × q / Q. Subtract actual allocation from C and q from Q. On full disposal consume the entire remainder. Do not repeatedly multiply by a rounded displayed average. Same-currency transfers carry this allocated cost without a gain.
- For 3,000 USD with TWD 95,000 cost, the earlier illustrative three amounts in Q331 demonstrate total conservation. The exact placement of the last cent depends on the approved rounding policy and remaining basis. Test the sum and zero closing cost.
- Spending USD 100 carried at 30 when spot is 32 debits dining 3,200, credits bank 3,000 and credits realized FX 200 in TWD. Reverse the economic FX effect for debts. Use the actual transaction rate and latest available historical observation at or before a reporting date. Flag stale data and incomplete reports.
- Outstanding monetary FX adjustment = market base value − carrying cost for assets, opposite for liabilities. Period FX income = historical realized gain + closing adjustment − opening adjustment. Buying USD 1,000 at 30, marking to 32, then selling at 33 yields +2,000 followed by +1,000. Releasing the prior adjustment prevents duplicate recognition. Calculate cash translation from changes in valued native cash relative to transaction-date flows, independently of total portfolio FX.

## Securities and property · Q56–Q75, Q335–Q338

Maintain lots and moving cost per broker and security. Add directly attributable acquisition fees. On disposal deduct selling fees and transaction taxes from proceeds, then subtract allocated basis. A purchase costing 50,070 sold for 60,000 with charges of 80 and 60 realizes 9,790. Preserve transferred basis and split cost across adjusted quantities. Reject unsupported shorts. Separate trade settlement receivables or payables from cash until settlement. Record gross dividends with net receipts and withholding expense or receivable.

For quantity n at prices P0 and P1 and FX rates R0 and R1, attribute price change to n × (P1 − P0) × R0 and currency change to n × P1 × (R1 − R0). At 100 shares, USD 100 to 110 and rates 30 to 32, the TWD components are 30,000 and 22,000. Start the USD 11,000 proceeds at TWD 352,000. Keep incremental market wealth separate from accounting gains. Straight-line annual depreciation = (cost − residual) / useful years. Credit accumulated depreciation and respect residual value.

## Cards, debt and plans · Q76–Q125, Q326–Q328, Q339–Q340

Recognize ordinary purchases at acquisition and liabilities at the full obligation. Pending holds remain outside postings. Card settlement reduces debt without repeating the expense. Follow issuer allocation first, otherwise allocate proportionally across ordinary outstanding statement items. A 6,000 payment against 7,000 operating and 3,000 investing gives 4,200 operating and 1,800 investing. Preserve allocation links. Record linked refunds on their effective dates even if category totals become negative.

Fixed installment payment = P × r / (1 − (1 + r)^−n) for positive periodic r and n payments. At zero rate use P / n. Interest = opening principal × periodic rate. Principal = payment − interest. Clear residual rounding in the final payment. Treat actual lender allocations as controlling. Clear prior accruals before expensing differences. Keep prepayment penalties separate. Version revised schedules.

Expense budgets use eligible recognized costs. Keep parent limits separate from child limits. Never count both as additional planned spending. A goal needs max(0, target − allocated) / remaining months for positive remaining time. Show overdue status otherwise. Prevent new double allocation, flag later shortfalls and never block actual withdrawals. Project cash from confirmed opening balances plus future inflows less outflows, replacing matched expectations once. Exclude simulations from actuals.

See [independent fixtures](TESTING.md) and [open policy details](PROGRESS.md).
