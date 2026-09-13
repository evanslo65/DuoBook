# Requirements
DuoBook specification v1.0 · Generated from [requirements.json](requirements.json) with [generate.py](generate.py).

Each line is an approved design criterion. Later decisions govern delivery timing. See [traceability](TRACEABILITY.md) for ownership and verification.


## Product identity · Q1–Q7

### Q1

Make financial health the primary purpose of daily bookkeeping. Confirmed

### Q2

Let beginners record purchases and experts inspect the underlying postings. Confirmed

### Q3

Limit ownership to one individual with multiple accounts. Confirmed

### Q4

Require double entry for every posted event. Confirmed

### Q5

Keep the core fully functional offline without registration. Confirmed

### Q6

Prepare a public App Store product with migration, privacy and accessibility checks. Confirmed

### Q7

Support at least USD and TWD, en-US and zh-Hant independently of region with no Taiwan-specific engine assumptions. Confirmed · See [Q274](#q274), [Q417](#q417)


## Accounting scope · Q8–Q20

### Q8

Recognize expenses and income on accrual, including purchases before card payment. Confirmed

### Q9

Fix the five fundamental types as assets, liabilities, equity, income and expenses. Confirmed

### Q10

Aggregate customizable nested accounts under a starter chart. Confirmed

### Q11

Allow multiple debit and credit lines, including fees and split purchases. Confirmed

### Q12

Require one selected base currency per ledger. Confirmed

### Q13

Denominate each monetary account in one currency. Confirmed

### Q14

Record cross-currency transfers with original amounts, actual rate and explicit fees. Confirmed

### Q15

Ship balance sheet, income statement and cash flow statement together. Confirmed

### Q16

Query historical dates, arbitrary intervals and comparative periods. Confirmed

### Q17

Compare monthly category budgets with actual expenses. Confirmed · See [Q421](#q421)

### Q18

Record purchases, sales, dividends and realized results before adding live pricing. Confirmed · See [Q419](#q419)

### Q19

Remind users about recurring templates and require confirmation to post. Confirmed

### Q20

Offer guided and manual journal workflows through the same engine. Confirmed · See [Q254](#q254)


## Transaction integrity · Q21–Q37

### Q21

Reject atomically unless at least two distinct active accounts, positive directed lines and equal base totals. Confirmed

### Q22

Store money in checked Int64 minor units and calculate rates and quantities in Decimal. Confirmed

### Q23

Exclude drafts, preserve posted entries and include both original and reversal in history. Confirmed

### Q24

Keep future transactions pending until effective, available for projections only. Confirmed

### Q25

Allow postings only on posting accounts and aggregate groups from descendants. Confirmed

### Q26

Delete unused accounts only, archive settled accounts with history and support restoration. Confirmed

### Q27

Offset opening positions with opening balance equity. Confirmed

### Q28

Permit reverse normal balances with contextual warnings. Confirmed

### Q29

Separate normal side from type for contra accounts. Confirmed

### Q30

Retain posted original amount, base amount and applied FX rate. Confirmed

### Q31

Prioritize actual rates, support manual and cached sources offline and add optional online rates later. Confirmed · See [Q417](#q417)

### Q32

Recognize gains and losses on disposal of foreign money. Confirmed

### Q33

Revalue monetary assets and liabilities at report dates without rewriting transactions. Confirmed

### Q34

Lock base currency after first posting and require controlled migration to change it. Confirmed

### Q35

Offer period locks with explicit audited reopening. Confirmed

### Q36

Support fiscal years starting in any month, default January. Confirmed

### Q37

Audit posting, reversal, account and rate changes, imports and period administration. Confirmed


## Statements and FX · Q38–Q55

### Q38

Rebuild the balance sheet through the inclusive reporting date from posted activity. Confirmed

### Q39

Distinguish current and noncurrent assets and liabilities including split obligations. Confirmed

### Q40

Virtually close prior earnings and show current earnings without manual closing. Confirmed

### Q41

Explain net worth history, composition and changes. Confirmed

### Q42

Separate regular income and living costs from investment returns and other results with configurable classification. Confirmed

### Q43

Compute regular surplus over positive regular income and show unavailable otherwise. Confirmed

### Q44

Present direct cash receipts and payments by activity. Confirmed

### Q45

Configure eligible cash equivalents, including demand deposits by default and excluding fixed deposits by default. Confirmed

### Q46

Eliminate internal cash transfers and retain associated fees. Confirmed

### Q47

Preserve applied cash classifications using the default policy in ACCOUNTING.md. Confirmed

### Q48

Split one cash movement across activities such as loan principal and interest. Confirmed

### Q49

Maintain moving average FX cost per monetary account and preserve same-currency transfer basis. Confirmed

### Q50

Compute reproducible reporting adjustments and release them upon disposal. Confirmed

### Q51

Use the latest quote on or before the date, flag stale or missing data. Confirmed

### Q52

Permit only bounded, explainable conversion residuals through a rounding account. Confirmed

### Q53

Reconcile trial balance, financial position, cash and equity and flag any unresolved difference. Confirmed

### Q54

Start with journal, ledger and trial balance, include equity changes and account history by V1. Confirmed · See [Q408](#q408)

### Q55

Trace report values to records, quotes or formulas. Confirmed


## Investments and assets · Q56–Q75

### Q56

Start with stocks and ETFs, defer specialized funds and bonds, crypto and derivatives. Rephased · See [Q419](#q419)

### Q57

Group settlement accounts and security holdings by broker. Confirmed

### Q58

Share security definitions across brokers with exchange, symbol, currency and precision. Confirmed

### Q59

Commit investment subledger and monetary effects together and reconcile them. Confirmed

### Q60

Use moving average cost per broker and security while retaining acquisition lots. Confirmed

### Q61

Capitalize attributable purchase fees and preserve separate amounts. Confirmed

### Q62

Deduct disposal fees and transaction taxes from proceeds before computing gain. Confirmed

### Q63

Track trade and settlement separately, default to immediate settlement. Confirmed

### Q64

Separate gross dividends, net receipts and tax expense or receivable. Confirmed

### Q65

Handle splits first, schedule reverse splits, stock dividends, reinvestment and capital returns separately. Rephased · See [Q419](#q419)

### Q66

Support fractional Decimal quantities and prices with instrument precision. Confirmed

### Q67

Preserve historical cost alongside dated market values. Confirmed

### Q68

Support manual and imported quotes with optional online providers later. Confirmed · See [Q419](#q419)

### Q69

Attribute price change at original FX and currency change at final price. Confirmed

### Q70

Show costs, value, realized and unrealized gains, dividends, total return and allocation, defer XIRR and TWR. Rephased · See [Q419](#q419)

### Q71

Preserve basis and acquisition history across broker transfers and separate fees. Confirmed

### Q72

Track major personal assets, ownership, acquisition, dates, estimates and linked debt. Confirmed

### Q73

Support optional straight-line depreciation with residual value and accumulated depreciation. Confirmed

### Q74

Preserve valuation history with source and notes for historical queries. Confirmed

### Q75

Reconcile accounting equity to estimated market wealth through incremental valuation adjustments. Confirmed


## Debt · Q76–Q100

### Q76

Support common card and loan liabilities, payables and personal borrowing before margin debt. Confirmed

### Q77

Separate contractual loan terms from ledger-derived actual principal. Confirmed

### Q78

Track scheduled and actual allocations in a reconciled liability subledger. Confirmed

### Q79

Group multiple physical and virtual cards under one billing liability. Confirmed

### Q80

Track limits, closing dates, due dates, statement and unbilled balances, payments and issuer minimums. Confirmed

### Q81

Recognize purchases by transaction date and reconcile issuer posting, statement and payment dates. Confirmed

### Q82

Keep authorizations pending and replace or release them on finalization. Confirmed

### Q83

Classify ordinary card payments by underlying purchases and distinguish financing advances. Confirmed

### Q84

Link partial refunds and chargebacks to originals at their own effective dates. Confirmed

### Q85

Classify purchase cash back as expense reduction and general bonuses as income, track points without speculative value. Confirmed

### Q86

Recognize acquired value and full installment liability on acquisition. Confirmed

### Q87

Track individual plans and prevent double-counting within card bills. Confirmed

### Q88

Start with fixed repayment schedules, extend to equal principal, interest-only, bullet and custom schedules. Rephased · See [Q420](#q420)

### Q89

Project amortization with zero-rate handling, final rounding cleanup and actual schedule reconciliation. Confirmed

### Q90

Preserve rate history and regenerate future projections when rates change. Confirmed

### Q91

Configure periodic, actual/365 fixed, actual/360, specified 30/360 and lender-provided interest. Rephased · See [Q420](#q420)

### Q92

Allow optional accrual with later settlement without duplicate interest. Confirmed

### Q93

Record extra principal and penalties separately, support shorter term, lower payment or revised lender schedule. Confirmed

### Q94

Link settled and new refinancing agreements and distinguish direct settlement from cash received. Confirmed

### Q95

Associate secured obligations with assets while valuing each independently. Confirmed

### Q96

Derive current principal due within twelve months at reporting date without reclassification postings. Confirmed

### Q97

Explain debt ratios, credit utilization, burden, balances and payoff estimates without universal thresholds. Confirmed

### Q98

Isolate debt simulations including extra payments, avalanche, snowball and refinancing comparisons. Rephased · See [Q420](#q420)

### Q99

Separate agreements, projections, simulations and posted results. Confirmed

### Q100

Reconcile actual payment components with projections and preserve discrepancies. Confirmed


## Planning · Q101–Q125

### Q101

Start with category limits and leave room for other budgeting methods. Confirmed

### Q102

Link plans to existing expense accounts using separate budget records. Confirmed

### Q103

Support parent caps and child limits without summing both into budget totals. Confirmed

### Q104

Support monthly and annual budgets with optional monthly distribution, defer other intervals. Confirmed · See [Q421](#q421)

### Q105

Consume budget on expense recognition and forecast settlement separately. Confirmed

### Q106

Configure eligible household expenses, exclude principal, transfers, acquisitions and valuation effects by default. Confirmed

### Q107

Copy reusable templates into independent monthly plans. Confirmed

### Q108

Offer optional category rollover, off by default. Confirmed

### Q109

Show consumption, remainder, variance, elapsed time and suitable projections. Confirmed

### Q110

Configure alerts at 80%, 100%, excess, projected excess and period end without repeated crossings. Confirmed

### Q111

Preserve original and revised limits with adjustment history. Confirmed

### Q112

Track independent goals with amounts, dates, priorities and progress. Confirmed

### Q113

Allocate money virtually without changing financial balances. Confirmed

### Q114

Block new overallocations and flag withdrawal shortfalls without blocking real transactions. Confirmed

### Q115

Compute required monthly contributions from remaining shortfall and time. Confirmed

### Q116

Suggest priority and proportional goal funding with confirmation. Confirmed

### Q117

Project opening cash plus expected inflows less outflows using explicit assumptions. Rephased · See [Q421](#q421)

### Q118

Start with daily 90-day and monthly 12-month horizons before long-term scenarios. Confirmed

### Q119

Identify account-level shortages even with positive consolidated cash. Confirmed

### Q120

Label confirmed, contractual, expected, estimated and hypothetical inputs. Confirmed

### Q121

Link actuals to explicit schedules, confirm uncertain matches and avoid overlapping forecast inputs. Confirmed

### Q122

Divide eligible liquid assets by average essential costs with a user-selected target. Confirmed

### Q123

Display transparent financial indicators and trends without an opaque composite score. Confirmed

### Q124

Compare independent planning scenarios without journal changes. Confirmed

### Q125

Model retirement deterministically with inflation and sensitivity before probabilistic simulations. Confirmed


## Import and portability · Q126–Q150

### Q126

Start with CSV, TSV and native JSON, defer spreadsheet, bank-specific, PDF and image adapters. Confirmed · See [Q422](#q422)

### Q127

Defer direct financial institution connectivity and preserve offline alternatives. Confirmed

### Q128

Map arbitrary columns, dates, signs, delimiters, encodings and numeric conventions. Confirmed

### Q129

Reuse institution profiles and detect source format changes. Confirmed

### Q130

Stage, normalize, validate, match, review and post through ledger rules. Confirmed

### Q131

Allow valid subsets with atomic approved batches and retained errors. Confirmed

### Q132

Retain import batch identity, history and linked reversal respecting locks and reconciliation. Confirmed

### Q133

Exclude only confirmed duplicates and retain ambiguous identical-looking purchases for review. Confirmed

### Q134

Link statements to existing manual records while retaining notes, category and issuer date. Confirmed

### Q135

Suggest transfers across accounts including different dates, FX and fees. Confirmed

### Q136

Match both sides of a card payment as one settlement. Confirmed

### Q137

Apply editable prioritized local categorization rules. Confirmed

### Q138

Normalize merchant aliases while retaining raw descriptions. Confirmed

### Q139

Require acceptance before learning a rule from corrections. Confirmed

### Q140

Prefer local assistance and require explicit consent for external AI and confirmation of classifications. Confirmed

### Q141

Reconcile bank, card, brokerage cash and loan balances against statements. Confirmed

### Q142

Maintain uncleared, cleared and reconciled states per posting outside immutable amounts. Confirmed

### Q143

Require zero unexplained difference in native minor units without silent adjustments. Confirmed

### Q144

Protect completed reconciliations and preserve reopening history independent of locks. Confirmed

### Q145

Reconcile security quantities, costs and cash separately with documented method differences. Confirmed

### Q146

Export all financial records with stable identifiers and documented relationships in CSV and JSON. Confirmed

### Q147

Export PDF, CSV and JSON reports from the same calculation results with configurable scope. Confirmed

### Q148

Restore a versioned encrypted backup including settings, attachments, audit and related records. Confirmed

### Q149

Validate in an isolated store, create recovery snapshot and confirm before switching. Confirmed

### Q150

Keep access, export, backup, restore and deletion independent of an online account or subscription. Confirmed


## Architecture · Q151–Q175

### Q151

Compile independently testable modules into one local-first application. Confirmed

### Q152

Express financial concepts and rules through explicit Swift domain types. Confirmed

### Q153

Limit domain dependencies to Swift and appropriate Foundation types. Confirmed

### Q154

Enforce inward dependencies using access control and target boundaries. Confirmed

### Q155

Separate ledger, reporting, FX, investments, assets, debt, budgets, planning, import and reconciliation logically. Confirmed

### Q156

Validate all financial effects through the general ledger. Confirmed

### Q157

Share only stable primitives for money, currency, rates, quantities, dates and rounding. Confirmed

### Q158

Prefer immutable value semantics and explicit identity, isolate mutable state. Confirmed

### Q159

Wrap UUIDs in entity-specific identifier types. Confirmed

### Q160

Make journal entries own their lines and validate external state at posting. Confirmed

### Q161

Separate incomplete drafts from validated entries. Confirmed

### Q162

Encapsulate checked money arithmetic and reject incompatible currencies. Confirmed

### Q163

Expose intentional use cases for recording, reversing, reporting and reconciliation. Confirmed

### Q164

Separate commands and queries against the same store. Confirmed

### Q165

Return typed domain errors with localization at the UI boundary. Confirmed

### Q166

Prototype SwiftData behind interfaces and prove atomicity, migration, performance and recovery. Confirmed

### Q167

Map domain values separately to SwiftData records. Confirmed

### Q168

Use aggregate repositories and dedicated report queries. Confirmed

### Q169

Commit journal, specialized records and audit through one unit of work. Confirmed

### Q170

Rebuild derived balances from posted entries and cache only after measurement. Confirmed

### Q171

Enforce strict concurrency with main-actor UI, isolated storage and Sendable values. Confirmed

### Q172

Assemble dependencies at startup through constructors without global locators. Confirmed

### Q173

Inject clocks and ID providers where required for repeatable behavior. Confirmed

### Q174

Add cohesive targets incrementally inside one local package. Confirmed · See [Q429](#q429)

### Q175

Preserve current work and data through independently verified migration increments. Confirmed


## Schema · Q176–Q200

### Q176

Introduce an explicit ledger root with one active personal ledger. Confirmed

### Q177

Scope independently queried financial records by ledger and reject cross-ledger references. Confirmed

### Q178

Store chart hierarchy, accounting classifications and lifecycle separately from appearance. Confirmed

### Q179

Offer editable optional account codes independent of identity and hierarchy. Confirmed

### Q180

Use stable system roles with ledger-scoped cardinality independent of display names. Confirmed

### Q181

Map old transaction headers and lines to JournalEntryRecord and PostingRecord preserving IDs. Confirmed

### Q182

Record effective date, number, memo, kind, source, reversal, currency, timestamps and operation. Confirmed

### Q183

Support readable references separate from UUIDs, allowing gaps and offline collision handling. Confirmed

### Q184

Store ordered postings with account, side, original and base amounts, applied rate and memo. Confirmed

### Q185

Store positive amounts and explicit debit or credit direction. Confirmed

### Q186

Persist drafts separately and promote them atomically. Confirmed

### Q187

Version currency precision independently from display formatting. Confirmed

### Q188

Define rates as destination units per source unit. Confirmed

### Q189

Prototype canonical decimal strings with exact round-trip tests and compare native Decimal queries. Provisional target

### Q190

Preserve multiple sourced and timestamped observations per currency pair and date. Confirmed

### Q191

Validate Gregorian calendar dates and persist YYYYMMDD keys separate from instants. Confirmed

### Q192

Use ledger time zone for defaults and cutoffs regardless of travel. Confirmed

### Q193

Keep trade, settlement, bank and due dates in appropriate specialized records. Confirmed

### Q194

Reproduce classifications by effective date and protect posted type and currency. Confirmed

### Q195

Use stable authoritative identifiers and verify optional navigation relationships. Confirmed

### Q196

Restrict removal of authoritative history and cascade only disposable records such as drafts. Confirmed

### Q197

Append audit events atomically with financial and administrative changes. Confirmed

### Q198

Version schema migrations, compare statements and retain a recovery source before activation. Confirmed

### Q199

Prepare defaulted or optional fields and optional relationships without unique constraints, keep sync disabled. Confirmed · See [Q213](#q213), [Q423](#q423)

### Q200

Index observed query patterns after profiling reads and writes. Confirmed


## Consistency and sync · Q201–Q225

### Q201

Verify local ACID guarantees under interruption and failure. Confirmed

### Q202

Route all financial changes through one coordinator per active ledger. Confirmed

### Q203

Serialize final validation and commitment while permitting independent reads. Confirmed

### Q204

Store operation identity with result, replay identical requests and reject changed payloads. Confirmed

### Q205

Check local revisions for stale edits and add causality for distributed conflicts. Confirmed

### Q206

Use actor isolation and guard against interleaving during final validation and save. Confirmed

### Q207

Generate related reports from one immutable financial and valuation snapshot. Confirmed

### Q208

Increment local revision after successful changes independent of distributed identity. Confirmed

### Q209

Run expensive cancellable computations outside UI isolation and discard obsolete results. Confirmed

### Q210

Associate cached results with all source revisions, assumptions and policy versions. Confirmed

### Q211

Offer private iCloud sync after recovery verification with local-only operation preserved. Confirmed · See [Q423](#q423)

### Q212

Accept valid offline changes and reconcile conflicts after reconnect. Confirmed

### Q213

Prototype application-managed CloudKit transport with explicit aggregate validation. Confirmed

### Q214

Stage complete versioned operation envelopes before committing remote changes. Confirmed

### Q215

Enqueue enabled sync work atomically and retry idempotently without echoing remote operations. Confirmed

### Q216

Resolve conflicts by entity semantics and preserve competing drafts. Confirmed

### Q217

Detect competing effective reversals of one original. Confirmed

### Q218

Quarantine conflicting sales and converge deterministically without unsupported shorts. Confirmed

### Q219

Require review of delayed entries affecting locked periods. Confirmed

### Q220

Review economic duplicates across devices even when IDs differ. Confirmed

### Q221

Quarantine incomplete, invalid or incompatible operations and flag report incompleteness. Confirmed

### Q222

Verify structural, accounting, subledger and operational integrity. Confirmed

### Q223

Restrict writes and uploads during corruption recovery while preserving diagnostic, export and restore access. Confirmed

### Q224

Protect encrypted recovery snapshots before high-impact operations with retention limits. Confirmed

### Q225

Show integrity, backup and later sync diagnostics separately. Confirmed


## Privacy · Q226–Q250

### Q226

Offer optional app lock with immediate, one, five or fifteen minute background timeout. Confirmed

### Q227

Use device-owner biometrics with system passcode fallback offline. Confirmed

### Q228

Require fresh authentication for sensitive operations and confirm destructive changes. Confirmed

### Q229

Keep records intact and locked after authentication failure. Confirmed

### Q230

Cover all inactive app windows with a neutral privacy screen. Confirmed

### Q231

Mask monetary values including charts and accessible descriptions. Confirmed

### Q232

Offer detected sharing and capture protection without promising screenshot prevention. Confirmed

### Q233

Hide financial notification details by default. Confirmed

### Q234

Require explicit opt-in per external display surface. Confirmed

### Q235

Verify complete protection for store, sidecars, statements, attachments and temporary exports. Confirmed

### Q236

Store secrets in Keychain with accessibility matched to recovery needs. Confirmed

### Q237

Start with native file protection and evaluate extra encryption against a threat model. Confirmed

### Q238

Minimize account details to nicknames and optional last four digits, exclude credentials. Confirmed

### Q239

Remove temporary statement copies after processing unless protected archival is requested. Confirmed

### Q240

Store protected attachment files with linked metadata and include originals in backups. Confirmed

### Q241

Require authenticated encryption for versioned portable backups and warn on plaintext export. Confirmed

### Q242

Support portable password-based recovery without the original device. Confirmed

### Q243

Offer independent recovery key and explain lost-secret consequences without developer escrow. Confirmed

### Q244

Report backup freshness and distinguish device-local snapshots from independent recovery. Confirmed

### Q245

Separate system backup, portable backup and sync with explicit strict local-only exclusions. Confirmed

### Q246

Exclude financial data and secrets from analytics and diagnostics. Confirmed

### Q247

Launch without advertising or behavioral tracking. Confirmed

### Q248

Require explicit online provider activation and disclose minimal requested symbols or currency pairs. Confirmed

### Q249

Preview sensitive export scope, authenticate, warn and clean temporary files. Confirmed

### Q250

Confirm and verify scoped erasure, distinguish external backups and prevent unintended cloud resurrection. Confirmed


## Navigation · Q251–Q275

### Q251

Present Home, Accounts, Transactions, Reports and Planning with separate creation action. Confirmed · See [Q413](#q413)

### Q252

Offer Add Transaction across major sections and Home shortcuts. Confirmed

### Q253

Preserve separate navigation history per tab. Confirmed

### Q254

Progressively disclose accounting detail with optional expanded defaults. Confirmed

### Q255

Lead with market net worth when sufficiently valued and disclose gaps. Confirmed

### Q256

Prioritize urgent issues, wealth, quick actions, monthly summary, cash, payments, budgets and recent activity. Confirmed

### Q257

Allow section ordering, visibility, favorites and reset after the basic experience. Confirmed

### Q258

Provide historical trend charts with accessible summaries and eventual interactive comparison. Confirmed · See [Q414](#q414)

### Q259

Start expense entry with amount, category and account. Confirmed

### Q260

Start with native input before accessible calculator expressions. Confirmed

### Q261

Suggest transparent dates, currencies, accounts and merchants with visible confirmation. Confirmed

### Q262

Support favorite templates and duplication separate from scheduled recurrence. Confirmed

### Q263

Display allocated and remaining totals in a guided split editor. Confirmed

### Q264

Offer manual lines with live balance checks, drafts and review. Confirmed

### Q265

Show Edit as a traceable reversal and replacement with impact review. Confirmed

### Q266

Group familiar financial accounts and expose full chart in advanced view. Confirmed

### Q267

Show balances, activity and history with specialized account details when available. Confirmed

### Q268

Show native amounts first and consolidated equivalents with rate dates. Confirmed

### Q269

Group events by accounting day and show transfers once. Confirmed

### Q270

Begin with keyword and common filters and extend to saved combined searches. Confirmed

### Q271

Prioritize statements with consistent period selection and source drill-down. Confirmed

### Q272

Separate planning from actuals with clear forecast and scenario labels. Confirmed

### Q273

Adapt stacks, sidebars, split views and keyboard flows for iPhone and iPad. Confirmed

### Q274

Use independent locale, currency and language, generated symbols and confirmed 支出 and 平衡試算表. Confirmed · See [Q444](#q444)

### Q275

Verify Dynamic Type, VoiceOver, contrast, reduced motion, keyboard, privacy and large amounts. Confirmed


## Design system · Q276–Q300

### Q276

Use professional minimalist visual hierarchy. Confirmed

### Q277

Prototype deep teal with navy, adaptive neutrals and verified contrast. Provisional target

### Q278

Prototype an original D with complementary ledger pages at small sizes. Provisional target

### Q279

Keep DuoBook in both languages and localize supporting descriptions. Confirmed

### Q280

Distinguish income green, expense orange, transfer blue, investment purple, loan indigo, adjustment gray and exchange teal. Confirmed

### Q281

Offer US, Taiwan, neutral and monochrome investment conventions with explicit signs. Confirmed

### Q282

Present debits and credits neutrally by column. Confirmed

### Q283

Separate operational status icons and colors from investment preferences. Confirmed

### Q284

Use semantic system typography in English and Traditional Chinese. Confirmed

### Q285

Align monetary columns on the trailing edge with monospaced digits. Confirmed

### Q286

Allow precision, currency and negative presentation choices without losing exact access. Confirmed

### Q287

Restrict localized compact numbers to summaries and chart axes. Confirmed

### Q288

Limit native glass primarily to controls and navigation over stable financial surfaces. Confirmed

### Q289

Prefer native SwiftUI controls and specialize for financial behavior. Confirmed

### Q290

Group related summaries in restrained cards and details in lists or tables. Confirmed

### Q291

Select consistent chart types by financial question. Confirmed

### Q292

Distinguish actual, estimated, projected and missing values with styles and labels. Confirmed

### Q293

Extend charts with precise inspection, drill-down and accessible alternatives. Confirmed

### Q294

Present hierarchical statements with subtotals, comparisons, dates and reconciliation status. Confirmed

### Q295

Default to system appearance with explicit Light and Dark options. Confirmed

### Q296

Respect Reduce Motion and reserve animation for meaningful changes. Confirmed

### Q297

Offer restrained optional sensory feedback. Confirmed

### Q298

Distinguish empty, loading, partial, error, stale and restricted states without false zeros. Confirmed

### Q299

Centralize semantic colors, typography and financial formatting. Confirmed

### Q300

Maintain a preview gallery across language, size, privacy, contrast and financial states. Confirmed


## Onboarding · Q301–Q325

### Q301

Start with creation and add import, restore and isolated exploration as available. Confirmed

### Q302

Use one welcome screen with contextual help. Confirmed

### Q303

Isolate resettable fictional demo data from real accounts, backups and sync. Confirmed

### Q304

Guide setup through essentials, opening positions and review. Confirmed

### Q305

Suggest defaults from device settings with independent confirmation of currency and start date. Confirmed

### Q306

Explain base lock before first posting. Confirmed

### Q307

Establish opening immediately before normal activity on the chosen start day. Confirmed

### Q308

Seed an editable bilingual personal chart with required system roles. Confirmed

### Q309

Map familiar account choices to accounting properties and advanced options. Confirmed

### Q310

Allow one initial account with incomplete position disclosure. Confirmed

### Q311

Collect opening balances as assets and amounts owed with automatic equity. Confirmed

### Q312

Consolidate initial opening lines and link subledger initialization. Confirmed

### Q313

Treat opening balances as beginning positions excluded from ordinary activity. Confirmed

### Q314

Track historical or labeled estimated opening FX cost with initial valuation baseline. Confirmed

### Q315

Accept opening investment lots or summarized positions and flag estimated history. Confirmed

### Q316

Initialize outstanding principal and remaining schedule without historical reconstruction. Confirmed

### Q317

Support omitted accounts through historical opening, documented later adjustment or controlled correction. Confirmed

### Q318

Offer a guided first expense with an accounting explanation and distinct practice mode. Confirmed

### Q319

Save ordinary entries promptly and review complex, historical or bulk effects. Confirmed

### Q320

Undo eligible recent entries through linked reversals. Confirmed

### Q321

Preserve meaningful protected drafts across interruption and offer resume or discard. Confirmed

### Q322

Separate historical migration from routine statement imports to avoid overlapping openings. Confirmed

### Q323

Block invalid activation and explicitly acknowledge incomplete migration information. Confirmed

### Q324

Offer dismissible contextual explanations including 平衡試算表. Confirmed

### Q325

Offer an optional setup checklist without forcing irrelevant products. Confirmed


## Stress cases · Q326–Q350

### Q326

Prefer actual issuer allocations then proportionally allocate ordinary statement balances with deterministic residuals. Confirmed

### Q327

Keep card debit balance and reclassify excess as receivable for presentation. Confirmed

### Q328

Recognize linked refunds in refund period with separate budget disclosure. Confirmed

### Q329

Move allocated historical basis between same-currency accounts without realization. Confirmed

### Q330

Realize FX on foreign spending and value purchase at the transaction rate. Confirmed

### Q331

Consume exact remaining cost on final disposal. Confirmed

### Q332

Recalculate dependent FX history and review linked corrections with lock checks. Confirmed

### Q333

Reverse asset FX effects for foreign liabilities and realize upon settlement. Confirmed

### Q334

Combine historical realized gains with change in outstanding valuation adjustments. Confirmed

### Q335

Attribute foreign security returns separately and initialize proceeds at recognized disposal value. Confirmed

### Q336

Exclude investment gains from regular savings rate. Confirmed

### Q337

Show historical price age and flag missing values without inventing zero. Confirmed

### Q338

Reject sales beyond holdings while short selling is unsupported. Confirmed

### Q339

Distinguish confirmed extra principal and recalculate future obligations. Confirmed

### Q340

Settle accrued interest, distinguish estimate variance from historical error. Confirmed

### Q341

Use stable effective order within day, preserve execution order and audit reordering. Confirmed

### Q342

Offer explicit reopening or authorized current adjustment with impact preview. Confirmed

### Q343

Preserve correction chains and prevent duplicate reversals, cycles and ambiguity. Confirmed

### Q344

Preserve issued report snapshots and inputs separately from recalculated history. Confirmed

### Q345

Exclude direct noncash acquisitions from cash totals and disclose separately. Confirmed

### Q346

Trace actual cash path for mixed direct financing and cash payments. Confirmed

### Q347

Show currency effects on cash separately from the three activities. Confirmed

### Q348

Allocate minor units by largest remainder with stable tie-breaking. Confirmed

### Q349

Reject overflow, invalid rates and unsupported precision, mark invalid ratios unavailable. Confirmed

### Q350

Block release on failed mandatory accounting invariants. Confirmed


## Testing · Q351–Q375

### Q351

Use Swift Testing for new domain and integration tests with XCTest for suitable tooling. Confirmed

### Q352

Concentrate tests in domain and integration layers, use UI automation for UI-specific risks. Confirmed

### Q353

Write failing tests before financial rules and regression fixes. Confirmed

### Q354

Keep permanent independent Dataset A with exact balances and statements. Confirmed

### Q355

Maintain focused A–P datasets and combined scenarios as domains arrive. Confirmed

### Q356

Verify against independently established values rather than production calculators. Confirmed

### Q357

Verify invariants after each small fixture operation and large-run checkpoints. Confirmed

### Q358

Generate valid and invalid inputs with native Swift generators. Confirmed

### Q359

Record seed, generator version, state and minimal failing sequence. Confirmed

### Q360

Compare equivalent transformations on explicitly invariant outputs. Confirmed

### Q361

Test zero, limits, overflow, unsupported fractions and invalid denominators. Confirmed

### Q362

Parameterize currency precision across JPY, USD, TWD and KWD. Confirmed

### Q363

Require exact money and define tolerance only for analytical approximation. Confirmed

### Q364

Exercise real in-memory and disk-backed SwiftData. Confirmed

### Q365

Save, close, reopen and compare identity, dates, order, amounts, audit and reports. Confirmed

### Q366

Inject failures through acknowledgment and check durable state with fresh reads. Confirmed

### Q367

Preserve synthetic migration fixtures for prototype and released schemas. Confirmed

### Q368

Compare incremental historical effects against chronological replay. Confirmed

### Q369

Simulate reordering, duplication, interruption and conflicts before CloudKit validation. Confirmed

### Q370

Test valid, corrupt, incompatible, interrupted and wrong-password restores. Confirmed

### Q371

Automate essential UI journeys where unit tests cannot establish behavior. Confirmed

### Q372

Test representative language, size, contrast, privacy, data and connectivity combinations. Confirmed

### Q373

Stage local, pull request, nightly and release verification by suite. Confirmed

### Q374

Track module coverage targets alongside mandatory behavioral verification. Provisional target

### Q375

Link stable Q IDs to acceptance and retain a regression test for each accounting defect. Confirmed


## Performance · Q376–Q400

### Q376

Design for 30 years without deleting history or replacing ledgers. Confirmed

### Q377

Use 1k, 25k, 100k and 500k entries with 100k as primary benchmark. Provisional target

### Q378

Benchmark large quote, FX, lot, loan and security histories independently. Provisional target

### Q379

Measure provisional interactive p95 targets on agreed physical hardware in optimized builds. Provisional target

### Q380

Measure cold and repeat calculation latency with local data. Provisional target

### Q381

Offer progress and cancellation at safe checkpoints. Confirmed

### Q382

Page by stable date, sequence and ID starting with 50 records. Confirmed

### Q383

Fetch bounded dashboard summaries and 5–10 recent transactions. Confirmed

### Q384

Aggregate postings once and roll up hierarchy afterward. Confirmed

### Q385

Apply supported filters, limits and ordering in persistence. Confirmed

### Q386

Measure index effects on reads and writes. Confirmed

### Q387

Introduce rebuildable monthly balance snapshots only after profiling. Confirmed

### Q388

Invalidate downstream affected checkpoints from the changed effective order. Confirmed

### Q389

Version specialized checkpoints by dependencies, date and policy. Confirmed

### Q390

Allow safe eviction of memory and persistent caches while preserving authoritative records. Confirmed

### Q391

Stream a 100k-row acceptance import with bounded memory. Confirmed

### Q392

Tune staging batches from 500 while keeping operation commits intact. Provisional target

### Q393

Resume verified import sessions preserving mapping and operation IDs. Confirmed

### Q394

Profile peak and retained memory against provisional budgets. Provisional target

### Q395

Keep original documents protected and load on demand with disposable thumbnails. Confirmed

### Q396

Remove expired temporary data and obsolete caches without losing authoritative records. Confirmed

### Q397

Preflight space and recover safely from actual low-storage failures. Confirmed

### Q398

Verify durable checkpoints before resuming interrupted operations. Confirmed

### Q399

Instrument timings, memory, queues and integrity checks without financial content. Confirmed

### Q400

Investigate repeat degradation above 10%, review above 20%, block correctness regressions. Provisional target


## Release scope · Q401–Q425

### Q401

Begin with checked accounting logic and automated tests before UI expansion. Confirmed

### Q402

Keep each increment independently demonstrable and buildable. Confirmed

### Q403

Distinguish engineering MVP, personal beta and public release. Confirmed

### Q404

Deliver currency, money, rates, rounding, dates, periods and typed identities. Confirmed · See [Q406](#q406)

### Q405

Implement validated single-currency in-memory ledger and integrity checks. Confirmed

### Q406

Reject mixed-currency operations in V0.1 while supporting separate USD and TWD ledgers. Confirmed

### Q407

Implement all three statements before complete transaction UI. Confirmed

### Q408

Deliver journal, ledger and trial balance APIs. Confirmed

### Q409

Require Dataset A and compound and invalid cases at V0.2. Confirmed

### Q410

Deliver local atomic persistence and migration fixtures with sync disabled. Confirmed

### Q411

Preserve prototype, verify synthetic migration before real data and activate after checks. Confirmed

### Q412

Deliver welcome, home, accounts, transactions, forms, journal editor, reports and settings. Confirmed

### Q413

Show four functional tabs until Planning works. Confirmed

### Q414

Start with native controls, brand accent, accessibility and basic charts. Confirmed

### Q415

Require protected storage, authentication, corrections, CSV export and verified encrypted recovery before sole use. Confirmed

### Q416

Evaluate alongside existing records for two complete monthly reconciliations. Confirmed

### Q417

Require full offline FX by V1 including liabilities and cash effects, defer online rates. Confirmed

### Q418

Verify cross-year 2000 then 1000 net gain, 3000 cumulative and zero remaining basis. Confirmed

### Q419

Prioritize stocks, ETFs, dividends, splits, transfers and manual prices, defer specialized funds, bonds, advanced actions, XIRR and live quotes. Confirmed · See [Q56](#q56), [Q65](#q65), [Q70](#q70)

### Q420

Prioritize card workflows, principal and interest, fixed schedules and actuals, defer complex schedules and refinancing assistant. Confirmed

### Q421

Deliver basic monthly and annual budgets, alerts, goals, virtual allocation, recurrence and upcoming payments. Confirmed

### Q422

Require staged CSV and TSV, reusable mapping, matching, rules, reconciliation, exports and verified backup. Confirmed

### Q423

Ship local-only with portable migration and postpone production synchronization. Confirmed

### Q424

Require correctness, recovery, bilingual adaptive accessibility, security and validated physical performance evidence. Confirmed

### Q425

Schedule by acceptance, estimate after foundational and persistence evidence. Confirmed


## Engineering practice · Q426–Q450

### Q426

Preserve bundle, signing and project history, technical PersonalAccounting name superseded by Q451. Partially superseded · See [Q431](#q431), [Q451](#q451)

### Q427

Align app, tests and package to iOS 26+, Swift 6 mode, toolchain 6.2+, strict concurrency. Confirmed

### Q428

Stabilize build and preserve working features throughout migration. Confirmed

### Q429

Introduce one local DuoBookKit package with corresponding test targets. Confirmed

### Q430

Enforce inward package dependencies and explicit direct imports. Confirmed

### Q431

Use DuoBook feature directories, package domain directories and repository documentation. Confirmed · See [Q451](#q451)

### Q432

Separate significant Swift types into individual files. Confirmed

### Q433

Include Q references in tasks, tests and significant change rationale. Confirmed

### Q434

Define acceptance, test, implement, refactor, regress and document each financial increment. Confirmed

### Q435

Limit each change to a coherent independently reviewable responsibility. Confirmed

### Q436

Apply the engineering Definition of Done including applicable lint, builds and regression tests. Confirmed

### Q437

Use short-lived focused branches from stable main. Confirmed

### Q438

Inventory and preserve existing staged, unstaged and untracked work. Confirmed

### Q439

Use scoped Conventional Commits with Q references when useful. Confirmed

### Q440

Tag milestones only after acceptance evidence. Confirmed

### Q441

Keep engineering specifications and history in repository Markdown. Confirmed

### Q442

Preserve all 450 interview decisions and five follow-ups including revisions and unresolved details. Confirmed · See [Q452](#q452)

### Q443

Record major choices as ADRs with rationale, alternatives and verification. Confirmed

### Q444

Use American English engineering material with bilingual glossary, application and user manuals. Confirmed

### Q445

Extend the engineering guide with concise financial rules and links. Confirmed

### Q446

Specify V0.1 work in M01–M18 order with acceptance criteria. Confirmed

### Q447

Report affected files, requirements, implementation, tests, limitations and next step per task. Confirmed

### Q448

Review milestone acceptance evidence before advancing. Confirmed

### Q449

Guide future sessions through scope, status, inspection, implementation and verification. Confirmed

### Q450

Establish the permanent specification and resolve contradictions before production implementation. Confirmed · See [Q451](#q451), [Q452](#q452), [Q453](#q453), [Q454](#q454), [Q455](#q455)


## Final amendments · Q451–Q455

### Q451

Rename project, target, module, entry point, test targets and directories to DuoBook while preserving root, bundle ID, signing, data and Git history. Confirmed

### Q452

Generate Markdown requirements and traceability from structured JSON. Confirmed

### Q453

Version approved specification v1.0 independently of application versions. Confirmed

### Q454

Use ACCOUNTING.md as the authoritative financial algorithm reference. Confirmed

### Q455

Maintain PROGRESS.md with verified state after each milestone. Confirmed
