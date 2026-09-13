# Development status · 2026-12-26

**V1.0 follow-up verified locally. Physical-device and public release approval remain open.**

## V1.0 · Physical release verification · 2026-12-26

- **Device verification blocked.** Xcode reported the paired iPhone 12 as offline or unavailable and found no physical iPad. The Mac's current keychain search returned no valid code-signing identities. Neither device has a measured 100,000-row peak or retained-memory result. The prior 217.78–234.34 MB Mac measurements are historical host evidence.
- The current unsigned optimized iOS build passed local compilation and bundle inspection. It contains arm64 code, both device families, English and Traditional Chinese resources, and a valid privacy manifest. The current app target builds with a 27.0 minimum while the documented release minimum and prior archive are 26.0. An unsigned build with a command-line 26.0 override also passed and its bundle reports 26.0. Confirm the supported minimum before signing.
- Added the [physical-device test procedure](TESTING.md#v10-physical-release-verification) with a deterministic 100,000-row fixture, an exact 500-decision and USD 125,750.00 balance check, and measurement through export and reopen. The exact UI fixture passed a Mac repository dry run through staging, posting, refreshing, export and reopen, including the surviving match. Host RSS peaked at 241.58 MB. Remaining physical gates include authentication and protected storage, independent backup recovery, bilingual accessibility, representative migration and the remaining release accounting scenarios.

### Device connection and signing follow-up · 2026-12-26

- The iPhone 12 was detected over USB and paired on iOS 27.3. Xcode reported Developer Mode disabled. The physical iPad was absent from both Xcode and the Mac's USB inventory.
- Xcode automatic signing produced a development-signed arm64 Release build for DuoBook 1.0.0 build 1 with a 27.0 minimum. Signature verification passed. The build includes the Complete Protection entitlement, the privacy manifest, and English and Traditional Chinese resources. The provisioning profile excludes the paired iPhone 12. No app was installed during this check.
- All 172 functional optimized package tests, both generated requirements views and all 11 accounting examples passed. The physical 250 MB gate, authentication and locked-file checks, cross-device recovery, accessibility, migration and accounting release journeys remain pending.

### Physical iPhone and iPad acceptance follow-up · 2026-12-26

- Both devices paired with Developer Mode enabled. Verified signed Release test builds and confirmed that provisioning covers the iPhone 12 on iOS 27.3 and the iPad Pro 12.9-inch (3rd generation) on iPadOS 26.7.4. The Xcode app target is 26.6. Test commands used a 26.6 override to align the hosted test target with the app.
- The iPad completed the 100,000-row Release test with a peak physical footprint of **156,812,928 bytes**. The test staged the file, applied 500 decisions, refreshed matches, wrote the full JSON export and reopened the protected test store. Reopen retained all 100,000 rows, 500 decisions, the pending match and the USD 125,750.00 balance. Footprint at reopen was 78,497,328 bytes. The test measured the hosted app process using the kernel's peak footprint counter.
- The 13 iPad Release app tests passed in the device language and in English, including the on-device Complete Protection attributes check. Three workspace tests initially used English names for default accounts. They now resolve the localized names. The Traditional Chinese locked-launch accessibility audit passed.
- The iPad produced a synthetic encrypted backup for independent recovery. The iPhone locked before XCTest could launch and produced no memory measurement. On the iPad, the English accessibility run reached the lock screen and could not capture its audit screenshot. The next recovery launch reported an untrusted developer certificate, and a fresh device query then reported Developer Mode disabled. Cross-device restore, interactive Files and cold app relaunch, locked-file access and hardware authentication, full bilingual accessibility, and representative legacy migration still require device evidence.

## V1.0 · Streamed statement imports · 2026-12-25

- The file picker inspects headings and stages CSV or TSV from the selected URL with 64 KiB reads. UTF-8, BOM-marked UTF-16, Windows-1252, quoted line breaks, escaped quotes and source evidence survive chunk boundaries. A malformed late record leaves the ledger and mapping history untouched.
- Large review sessions store reusable compressed 500-row JSON pages. Inline rows and prior raw or compressed property-list pages remain readable. Large native exports write the same portable JSON format in batches to an unlinked temporary file with complete file protection on iOS. Earlier app builds require their original store or a native JSON export to read newly staged pages.
- The isolated optimized host gate uses a 100,000-row on-disk source, applies 500 decisions, refreshes matches, generates a 33.32 MB native JSON export and reopens with all review rows and the expected ledger balance. It asserts peak RSS below 250,000,000 bytes across all phases in the same process. Run `DUOBOOK_RELEASE_BENCHMARKS=1 DUOBOOK_IMPORT_MEMORY_GATE=1 swift test --package-path Packages/DuoBookKit -c release --filter stageOneHundredThousandStatementRows`. Review rows remain available in memory, and physical iPhone and iPad peak and retained-memory acceptance remain open.
- Three final isolated gate runs peaked at 217.78, 228.23 and 234.34 MB. In the highest run, staging peaked at 125.06 MB, applying decisions at 191.97 MB, match refresh at 226.69 MB, and export and reopen at 234.34 MB. Each reopened with the expected 500 entries and cash balance. Each processing phase releases its transient results before the next phase and reopen gets a fresh repository. The reported peak spans the entire process.
- All 172 functional package tests passed in Debug and Release, including streamed file boundaries, explicit source-size rejection, atomic malformed-file rejection and previous import-page formats. The separate optimized package build passed explicit dependency checking, all four release statement scales passed, and both generated requirements views and all 11 independent accounting examples passed.
- The iPhone 18 Pro and iPad (A16) simulators on OS 27.3 each passed all 13 app unit tests and five Debug UI tests, including the localized report audit and navigation through import settings. Both optimized simulator builds passed the 13 app unit tests and locked-launch audit. The paired physical iPhone was unavailable and no physical iPad was connected.
- Rebuilt and inspected the [unsigned arm64 iOS archive](../DerivedData/V1.0/DuoBook-1.0.0-Streaming.xcarchive). It contains DuoBook 1.0.0 build 1 for iPhone and iPad, with minimum OS 26.0, English and Traditional Chinese resources and the privacy manifest. The app has no signature or embedded provisioning profile. Signing and TestFlight distribution remain open.

## V1.0 · Import memory, prototype migration and accessibility · 2026-12-24

- Reused decoded chart records across import steps, compressed stored review pages in bounded blocks, and wrote the native JSON row array in batches. Native JSON preserves its prior structure, stable IDs and review links. The updated app reads V0.9 inline sessions and V1.0 uncompressed pages. Earlier builds require their original store or a compatible native JSON export to access history from a store with newly compressed pages.
- The optimized 100,000-row host benchmark peaked at 173 MB through staging, 252 MB through applying 500 decisions, 283 MB through refresh, 292 MB through export and 299 MB through reopen. Compared with the prior V1.0 run, staging fell from 244 MB and the full workflow fell from 512 MB (42%). The 33.32 MB native JSON export took 0.89 s. Reopen preserved all 100,000 review rows, 500 posted entries and the expected balance. These are decimal MB of peak process RSS. The full source and parsed review session are still retained during staging, and the 250 MB physical-device target and retained memory remain open.
- All 171 functional package tests passed in Debug and Release. The separate Release build passed explicit dependency checks. The opt-in import benchmark and all four statement sizes passed. Both requirements views and all 11 independent accounting examples passed.
- The iPhone 18 Pro and iPad (A16) simulators on iOS and iPadOS 27.3 each passed 13 app unit tests and five Debug UI tests. The latest Debug build passed audits for accessible descriptions and text clipping on the lock screen and Traditional Chinese report menu on both devices. Each optimized simulator build passed all 13 app unit tests and locked launch. The optimized iPad lock-screen audit also passed with Taiwan Traditional Chinese settings, dark mode and the largest accessibility text size.
- Public sign-off still requires a freshly archived signed build, physical-device memory and recovery evidence, a representative legacy-data migration, and full bilingual adaptive and VoiceOver acceptance. The paired iPhone was unavailable and no physical iPad was available. The unsigned archive documented below predates this follow-up.
- Added prototype preview for a new workspace. It reads the source as USD, uses the explicitly supplied original time zone, carries forward recorded transactions as activity, and validates the candidate before activation. Synthetic fixtures check account, transaction and line identities, the cross-midnight date, amounts, trial balance, reopen, and protection against activation over an existing book. Unsupported currency, unknown classification and ambiguous cash activity remain blocked for separate review. [Prototype migration contract](DATA_MODEL.md#prototype-migration-contract)
- Extended Taiwan Traditional Chinese to the prototype screens, migration prompts, import decisions and PDF report labels and titles. Kept native JSON schema and existing CSV field names stable for interoperability. Compiler inventory comparison found translations for all 500 extracted application keys, with no interpolation placeholder mismatches. The lock-screen control has a reachable target and the automated checks cover the lock screen and Traditional Chinese reports.

## V1.0 · Public release preparation · 2026-12-24

- The [local 1.0.0 archive](../DerivedData/V1.0/DuoBook-1.0.0.xcarchive) builds for arm64 iOS. Bundle inspection confirmed version 1.0.0, the bilingual resources, the privacy manifest, and absence of the Debug-only simulator hook. The target retains the established bundle ID, iPhone and iPad device families, minimum OS 26.0, and Complete Protection entitlement. The developer chose local archive preparation and testing while configuring signing separately. This Mac had a development signing identity and no matching distribution profile. No build was uploaded and no provisioning assets were changed. Once the owning Apple Developer team is configured, create a signed Release archive in Xcode and choose the TestFlight and App Store distribution method when preparing a build that may later be submitted for review. [Apple distribution workflow](https://developer.apple.com/documentation/xcode/distributing-your-app-for-beta-testing-and-releases/)
- The app bundles an English source catalog, 535 Taiwan Traditional Chinese entries and a localized Face ID explanation. The catalog covers all 445 compiler-extracted keys in the current workspace outside the separate prototype. First-run setup localizes default account names when they are created and keeps saved account names intact across language changes. The lock screen can scroll when its controls exceed the viewport. Added [English](USER_GUIDE.md) and [Traditional Chinese](USER_GUIDE.zh-Hant.md) user guides. Full review of dynamic labels, legacy screens and exported report text remains open.
- Large import sessions write 500-row property-list pages within the existing SwiftData chart record. Existing inline rows remain readable. Native JSON preserves structured rows, and the encrypted archive regression restores paged rows and their shared match candidates. Journal posting and review decisions still use the existing atomic commit. A pre-V1 app cannot read newly paged sessions from the store or a paged encrypted archive. Retain a pre-upgrade backup for rollback testing.
- The optimized 100,000-row host fixture staged in 1.67 s and peaked at 244 MB through staging, down from 372 MB in V0.9. The fixture then applied 500 decisions, refreshed matches, exported about 33.32 MB of native JSON and reopened with the expected ledger state. Its full process peaked at 512 MB through export and reopen. All four statement scales from 1,000 to 500,000 entries again produced exact expected amounts. The source is still retained in memory while staging. True source streaming, end-to-end memory reduction, and physical-device performance acceptance remain open.
- All 171 functional SwiftPM tests passed in Debug and Release. The separate package Release build passed explicit dependency checking. The optional import fixture and all four reporting sizes passed. Both requirements views and all 11 independent accounting examples passed.
- The iPhone 18 Pro and iPad (A16) simulators on iOS and iPadOS 27.3 each passed 11 app unit tests and five Debug UI tests. The Traditional Chinese journey verified lock, ledger creation, and Balance Sheet in the localized report menu. Each optimized simulator build passed 11 app unit tests and its locked-launch smoke. The iPad also passed the optimized lock-screen check with Taiwan Traditional Chinese settings, dark appearance, and the largest accessibility text size.
- Public sign-off still needs a signed TestFlight build, supported physical iPhone and iPad runs including the minimum supported OS, and independent recovery on a second device. The paired iPhone was unavailable and no physical iPad or 26.x simulator runtime was available. Verify device-owner authentication and passcode fallback, protected storage while locked, and privacy-cover behavior with VoiceOver. Further gates include the complete localized accessibility review, specialized large FX, investment and loan histories, two parallel monthly reconciliations, and the legacy prototype migration. The App Store listing, privacy responses, and export compliance review for encrypted backups remain open. [Apple privacy setup](https://developer.apple.com/help/app-store-connect/manage-app-information/manage-app-privacy/) [Apple TestFlight export compliance](https://developer.apple.com/help/app-store-connect/test-a-beta-version/provide-export-compliance-information-for-beta-builds/)

## V0.9 · Release candidate · 2026-12-23

**0.9.0 built as an unsigned engineering candidate. Public release sign-off remains open.**

- The [local archive](../DerivedData/V0.9/DuoBook-0.9.0.xcarchive) contains the optimized iPhone and iPad app with minimum OS 26.0. Bundle inspection confirmed the existing identity, the original ledger-page D icon at normal and small sizes, the privacy manifest, and removal of the Debug simulator-only test hook from the Release binary. The manifest declares the supported reasons for app settings, file metadata and elapsed-time measurement. [Apple’s required reason API reference](https://developer.apple.com/documentation/BundleResources/describing-use-of-required-reason-api)
- Fixed a release blocker in duplicate review. With 2,048 repeated rows, the old export reached 4.53 MB. In the 100,000-row fixture the old export hit the backup file-size limit. Candidate lists now group identical suggestions. The regression verifies size, prior inline formats, restore and linking without a second posting.
- All 171 functional SwiftPM tests passed in Debug and Release. The independent Release build passed explicit dependency checks. Both generated requirements views and all 11 independent accounting examples passed.
- The iPhone 18 Pro and iPad (A16) simulators on iOS and iPadOS 27.3 each passed 11 app unit tests and all four Debug UI scenarios across the full runs and targeted reruns. The iPad run caught toolbar crowding and a phone-specific test locator. Search and account filtering now use the regular-width drawer and list, and the journey uses the iPad’s native tab pager. It verified account and draft reopening, reports, Planning, and import, reconciliation and export navigation. Both final optimized simulator builds passed the 11 app unit tests and locked-launch smoke test. The iPad also passed a focused locked-launch smoke check in dark appearance at the largest accessibility text size with Taiwan test settings. This does not establish full localization or VoiceOver acceptance.
- The optimized Mac mini test harness verified exact trial balance, income, balance sheet and cash flow results at all four synthetic ledger sizes. The same reporting calls ran for both samples. These are host timings, with the first and repeat calls using the same in-memory snapshot. They do not establish device p95.

| Entries | Postings | Accounts | First four statements | Repeat |
|---:|---:|---:|---:|---:|
| 1,000 | 2,500 | 20 | 0.014 s | 0.009 s |
| 25,000 | 62,500 | 50 | 0.123 s | 0.134 s |
| 100,000 | 250,000 | 150 | 0.549 s | 0.527 s |
| 500,000 | 1,250,000 | 300 | 3.698 s | 2.804 s |

- In the isolated, optimized 100,000-row import run, staging took 1.85 s, applying 500 decisions took 3.59 s, refresh took 3.59 s, and the 33.32 MB JSON export took 3.24 s. Reopen preserved 100,000 staged rows and 500 journal entries. Process peak RSS reached about 372 MB by the end of staging and 609 MB through refresh, export and reopen. The four-size statement test peaked at about 1.11 GB, including the stress fixture. Streaming and the 250 MB device import target remain open. To repeat the checks, run `DUOBOOK_RELEASE_BENCHMARKS=1 swift test --package-path Packages/DuoBookKit -c release --filter ReleaseCandidateBenchmarks` from the repository root.
- Distribution signing and provisioning remain open. Only development signing was available, the paired physical iPhone was unavailable, and no physical iPad or 26.x simulator runtime was available. Face ID, Touch ID, passcode fallback, locked-file access and recovery on a second physical device remain unverified.
- Full Traditional Chinese localization, VoiceOver and adaptive-layout acceptance, specialized large FX, investment and loan histories, physical latency and retained-memory measurements, and two parallel monthly reconciliations remain open. Prototype migration and advanced institution and FX matching carry forward from V0.8.

## V0.8 · Portability · 2026-12-23

- Settings now stages CSV and TSV files without posting. A saved mapping selects columns, encoding, delimiter, date and number formats, account offsets, and sign convention. Ordered description rules can normalize a merchant name or choose another offset. Each session retains its original fields, selected mapping, invalid rows, and review history.
- Review identifies repeated source IDs, matching rows in the upload, and same-account postings with the same signed amount within three calendar days. Reviewers can post a separate purchase, link an existing posting, or explicitly exclude a duplicate. Approved subsets of up to 500 decisions save with their journal entries and audit records in one transaction. Pending rows survive reopen, and linked reversals respect completed statements.
- Monetary reconciliation uses opening and closing amounts and selected postings in the account currency. It requires a zero unexplained difference and preserves the reviewed posting evidence. Reopening preserves history and releases the affected postings. Brokerage positions have a separate quantity and cost review, with a documented explanation required for a cost-method difference.
- Full native JSON and encrypted backups include the chart, journal, audit trail, drafts, FX and Planning records, mapping profiles, staged evidence, decisions, and reconciliations. Restore validates a replay in isolation, previews counts, and prepares an encrypted copy of the current ledger before replacing it atomically. The date-scoped balance sheet, income statement, cash flow statement, and trial balance share the same calculations for PDF, CSV, and JSON exports.
- All 170 SwiftPM tests passed in debug and release, including eight new regressions for source formats, row errors, rollback, refreshed matches, cross-year matching, rule order, recovery, reconciliation locks, and report exports. The release build passed explicit dependency checking. All 11 app unit tests and four UI tests passed on an iPhone 18 Pro simulator with iOS 27.3. The UI suite opened import, reconciliation, and report export from Settings after reopening the ledger. Both requirements views and all 11 independent accounting examples passed.
- Delimited postings use the ledger currency. Foreign-currency statements can reconcile against existing FX postings. Automated cross-account pairing when amounts differ due to FX or fees, issuer-specific formats and matching, and learning rules from corrections remain pending. Full-record export uses JSON or the encrypted format. Journal and report CSV cover their respective data. The separate prototype store needs its own conversion. The app retains parsed rows for review, so the 100,000-row bounded-memory and physical-device acceptance gates are still open.

## V0.7 · Specialized workflows and Planning · 2026-12-23 · Q17–Q19, Q24, Q56–Q68, Q71, Q76–Q89, Q101–Q115, Q272, Q326–Q328, Q338, Q419–Q421

- The fifth tab brings together stocks and ETFs, cards and loans, monthly and annual category budgets, savings goals, recurring transactions, and upcoming payments. Budgets use recognized expenses, including refunds on their effective dates, and show remaining limits and usage warnings. Virtual goal allocations check available cash when set or increased. Later withdrawals can post and leave an allocation shortfall visible.
- Book-currency stock and ETF holdings track broker, exchange, symbol, fractional quantity and moving carrying cost. Purchases capitalize fees. Sales net fees and taxes. Splits preserve cost, broker transfers carry allocated cost, dividends separate gross income and withholding, and dated manual quotes disclose missing or earlier prices. Trades settle immediately.
- Card setup records a limit, statement close, minimum and due date. Linked refunds post on their own date. Payments accept issuer allocation or split outstanding operating and investing amounts proportionally. Fixed-payment loan projections support zero rates and final rounding cleanup. Actual principal, interest and penalties post independently of the schedule.
- Recurring monthly and annual templates require explicit confirmation of due occurrences. A future occurrence is ineligible and an already confirmed occurrence returns its original receipt. Monetary activities save their journal entries and specialized records atomically. Splits, quotes, agreements and plans leave the posted revision intact. Encrypted backup and restore reconcile the specialized records against the journal.
- All 162 SwiftPM tests passed in debug and release. The independent release build passed explicit dependency checking. All 11 app unit tests and 4 UI tests passed on an iPhone 18 Pro simulator with iOS 27.3. The UI run verified Planning after reopening the ledger. The package tests covered cash and cost reconciliation, disposal limits, projected and actual debt, atomic rollback, recovery, overallocated goals, and repeated or future recurrence. Both requirements views and all 11 independent accounting examples passed.
- Foreign securities, acquisition lots, delayed settlement, linked historical corrections of specialized activity, opening imports, issuer pending holds and statement matching, advanced loan schedules, recurring notifications, and physical-device testing remain pending. Create dedicated, unused accounts for tracked holdings and debt. Upcoming amounts are estimates derived from stored terms and templates.

## V0.6 · Offline USD/TWD · 2026-12-23 · Q14, Q30–Q33, Q49–Q52, Q190, Q268, Q329–Q334, Q347, Q417–Q418

- Both USD and TWD books support manual-rate buy and sell transactions, same-currency foreign transfers, foreign cash spending, borrowing and principal settlement through book-currency or foreign-currency cash. Foreign positions retain their native units and weighted carrying cost. Explicit book-currency fees are recorded separately. An entered actual amount must match the rate after a single ties-to-even conversion, with zero unexplained residual.
- Dated manual rates survive reopening and encrypted recovery. Reports use the latest rate on or before the requested date and identify earlier rates. The Foreign Exchange report shows native, carrying and market values and adds the change in outstanding valuation to realized FX. The cash flow statement reconciles cash currency effects separately from operating, investing and financing activities.
- A historical correction previews dependent entries and refuses confirmation after ledger changes. It preserves the original event and records a linked reversal on the original date, then optionally applies replacement instructions. Replay recalculates later basis in date order and rejects invalid histories before saving. Original commands and retry receipts are retained.
- All 156 SwiftPM tests passed in debug and release. The separate release build passed explicit dependency checking. All fourteen app unit tests and four UI tests passed on an iPhone 18 Pro simulator with iOS 27.3. The cross-year fixture verifies 2,000 TWD in the first year, 1,000 TWD in the next, zero remaining basis, and the matching cash effects. Both requirements views and all 11 independent examples passed.
- Foreign opening positions, overdrafts, formally locked periods, independently retained issued-report snapshots, loan amortization schedules, and physical-device verification remain pending. The posted balance sheet remains on a carrying-cost basis. The Foreign Exchange report supplies marked foreign positions and adjusted period income.

## V0.5 · Local security, export and recovery · 2026-12-22 · Q148–Q150, Q222, Q226–Q230, Q235, Q237, Q241–Q245, Q249, Q415–Q416

- The app opens locked. Device-owner authentication permits system passcode fallback. Settings offers immediate, one-, five-, and fifteen-minute background locking. Inactive scenes are covered, including sheets. Export, backup, restore, and lock-setting changes require a fresh authentication.
- The active ledger and SQLite sidecars receive Complete Protection and system-backup exclusion. The app declares Complete Protection as its default for new files. The CSV export warns about plaintext and includes posted journal lines with exact decimal amounts, currencies, stable IDs, and correction links. Drafts stay out of CSV.
- Portable backups include the current chart, ledger currency, journal operations, audit, drafts, and retry history. Restore authenticates and decrypts the file, replays and validates the ledger in isolation, and previews the result. Confirmed replacement writes the latest pre-restore encrypted recovery copy and commits the restored book atomically. Stale previews, wrong passwords, incompatible and malformed files, and failed commits leave the active ledger intact.
- All 152 SwiftPM tests passed in debug and release. The independent release build passed explicit dependency checking. All thirteen app unit tests and four UI tests passed on an iPhone 18 Pro simulator with iOS 27.3. After removing the competing navigation bars from welcome and recovery, the background-lock regression verifies that the restore screen is inaccessible while locked and available again after unlocking. Both requirements views and all 11 accounting examples passed.
- The simulator exercised injected device authentication, lock state, and system-backup exclusion. Physical biometric and passcode testing, protected-file access while the device is locked, recovery on a replacement device, independent recovery keys, and two monthly parallel reconciliations remain pending. The prototype store and later subledger data are outside the V0.5 backup scope.

## V0.4 · SwiftUI workflows · 2026-12-22 · Q20, Q259, Q264–Q267, Q269–Q271, Q302, Q311, Q320, Q371, Q411–Q414

- The app opens a new single-currency USD or TWD book in the versioned SwiftData repository. Home, Accounts, Transactions and Reports each have their own navigation stack. Settings exposes the separate prototype ledger. No prototype records were imported or converted.
- Accounts can add named posting accounts and groups, show balances and account activity, and record one initial cash balance with an opening-equity offset. The app uses Gregorian UTC ledger dates and a January fiscal start.
- Transactions can be searched by memo or account and filtered by account. Guided expense, income and cash transfer forms share the journal validator. The manual editor shows debit and credit totals, saves incomplete drafts and promotes completed drafts atomically. Transaction details expose linked reversals and reversal-plus-replacement corrections.
- Balance Sheet, Income Statement, Cash Flow Statement and Trial Balance use the package reporting APIs. The statement screens offer date selection. Balance Sheet, Income Statement and Trial Balance account rows link to transactions within the report dates. The Income Statement shows an income and expense chart alongside exact totals.
- All 149 SwiftPM tests passed in debug and release. The independent release build passed explicit dependency checking. All ten app unit tests and three UI tests passed on an iPhone 18 Pro simulator with iOS 27.3. Both requirements views and all 11 accounting examples passed.
- Legacy conversion, multi-position setup, configurable time zone and fiscal start, detailed guided splits, localization and assistive-technology acceptance remain pending. The workspace loads its full journal, so large-ledger performance remains unverified.

## V0.3 · Local SwiftData storage · 2026-12-22 · Q166–Q167, Q186, Q197–Q198, Q201, Q203–Q204, Q206, Q365–Q367, Q410

- Added a local SwiftData repository behind the package ledger interface. The store persists the chart, validated journal operations and audit events. It replays those operations through the existing ledger rules to restore balances and reporting inputs. CloudKit sync is disabled.
- A journal save commits the operation, audit event and revision together. Draft promotion includes deletion of the saved draft in the same save. Injected pre-save failures leave the prior durable state intact. Concurrent identical requests and retries after a lost acknowledgment return the original result.
- A synthetic V1 store was copied, migrated to V2 and reopened twice. The migrated store preserved journal identities, order, balances and ending cash, and backfilled the audit trail. A malformed copy was rejected during load. Both source fixtures remained readable in V1.
- All 148 SwiftPM tests passed in debug and release, including nine disk-backed regressions. The separate release build passed with explicit target dependency checking. All seven app unit tests and two UI tests passed on a fresh iPhone 18 Pro simulator with iOS 27.3. The two generated requirements views and all 11 independent accounting examples passed.
- The app still uses its prototype store. Conversion and activation of that store, migration of real financial records, forced process interruption testing and large-ledger performance verification remain pending. The package serializes writes within one process and rebuilds ledger state from the persisted journal.

## V0.2 · Statement and query acceptance · 2026-12-22 · Q38–Q40, Q42–Q48, Q53, Q54, Q345–Q346, Q354, Q407–Q409

**Accepted for the single-currency reporting APIs in DuoBookKit.** LedgerReports uses one immutable ledger revision for the balance sheet, income statement, direct cash flow statement, journal, account ledger and trial balance. Journal and ledger results sort by effective day and application order. Reports use inclusive dates. The balance sheet shows posted equity, prior earnings and current fiscal earnings without closing entries. Reporting inputs configure current and noncurrent portions, credit-card overpayment reclassification and regular, investment or other income and expense. The regular savings rate is available when regular income is positive.

| Dataset A result | Verified totals in whole TWD and in the USD copy |
|---|---|
| Balance sheet | Assets 209,500, liabilities 47,000 and equity 162,500 |
| Income statement | Income 80,000, expenses 27,500 and net income 52,500 |
| Cash flow statement | Beginning cash 110,000, operating +54,500, investing −30,000, financing +45,000 and ending cash 179,500 |
| Journal, account ledger and trial balance | Ten entries, closing bank balance 167,500 and equal debit and credit totals of 237,000 |

- Cash flow uses explicit cash eligibility and posting-level classification for asset and liability cash activity and ambiguous splits. Reversals preserve the original classifications and amounts. Internal transfers net out, fees remain in their activity, and explicitly allocated noncash portions are disclosed. Unclassified asset or debt cash flows and unreconciled allocations are rejected.
- All 139 SwiftPM tests passed in debug and release, including twelve new reporting tests. The independent release build passed with explicit dependency checking. All nine unit and UI simulator tests passed on the iPhone 18 Pro with iOS 27.3. Both requirements views and all 11 independent accounting examples passed. SwiftLint was unavailable, and the package retains pre-existing unnecessary-try warnings in OpeningPositionsTests.
- The app still uses its prototype transaction flow. The chart or reporting caller supplies eligibility, maturity, card identities and income categories. Automatic maturity inputs from debt schedules and investment and FX subledgers remain later work. V0.3 covers durable SwiftData ledger storage, rollback and migration fixtures.

## M18 · V0.1 engineering sign-off · 2026-12-21 · Q350, Q354, Q357, Q405, Q406, Q436, Q446, Q448

**Accepted for the single-currency in-memory ledger in DuoBookKit.** Separate USD and TWD books replayed Dataset A through the production entry, ledger and aggregation APIs. The fixture checked integrity and expected cash after every commit, exact final account and type balances, the January 10 cutoff, and equal debit and credit trial totals of 23,700,000 minor units. Ending cash was 17,950,000 minor units. Both populated books rejected mixed currency on both amount fields and rejected a balanced entry denominated in the other currency. The pre-error snapshot and revision were preserved.

| Required error cases | Verified evidence |
|---|---|
| Unknown currency, invalid rate or weights, unsupported precision, arithmetic overflow, invalid date and malformed identity | FinancialCore debug and release suites. Compile checks also rejected exchanging posting and account IDs and passing a draft as a validated posting. |
| Missing, foreign, cyclic and duplicate accounts, group targets, invalid sides and nonpositive amounts | ChartOfAccountsTests, PostingTests and LedgerIntegrityTests. |
| Imbalanced or single-account entries, total overflow, duplicate entries and posting IDs, cross-ledger and mixed-currency activity | JournalEntryTests, InMemoryLedgerTests and V01AcceptanceTests. |
| Opening date and amount violations, conflicting retries, atomic rollback, duplicate and cyclic reversals | OpeningPositionsTests, InMemoryLedgerTests and JournalCorrectionTests. |
| Unrepresentable rollups, orphaned records, invalid correction history, mismatched cache or revision and historical overflow | BalanceAggregationTests and LedgerIntegrityTests. The integrity check preserves ledger state and retry results. |

- Fresh SwiftPM debug and release runs passed all 127 tests in each configuration. The independent release build passed with explicit target dependency import checking.
- The complete serial DuoBook scheme passed seven unit and two UI tests on the iPhone 18 Pro simulator with iOS 27.3. The built app retained the com.evanslo.PersonalAccounting bundle ID and iOS 26.0 minimum. Xcode 27.3 and Swift 6.4.4 were used. SwiftLint was unavailable.
- Both generated views matched all 455 registered decisions, all 11 independent accounting examples passed, and project and whitespace checks passed.

**Remaining limitations.** The app continues to use the prototype transaction flow. V0.2 covers the three statements and journal, ledger and trial balance APIs. Durable SwiftData ledger storage, draft promotion and migration validation are later work. FX posting and specialized subledgers remain deferred. Physical-device verification, signing and distribution, and calibrated performance and accessibility gates remain pending.

## M17 · Q195, Q222, Q343, Q405

- Added read-only integrity checking for raw ledger records and for an in-memory ledger snapshot. The check reports the first typed failure and leaves entries, balances, revisions and retry results intact.
- Validate account hierarchy, journal and posting identities, ownership, currency, side, amounts and balanced entries. Verify opening order and cash, operation uniqueness, reversal fidelity and correction links.
- Replay each committed operation against checked minor-unit limits, keeping each reversal and replacement atomic. Compare the replayed balances and revision with the recorded values. This catches an impossible historical balance even when later activity brings the final value back in range.
- All 125 SwiftPM tests passed in debug and release, including 15 new integrity tests. The DuoBook scheme passed seven unit and two UI tests on an iPhone 18 Pro with iOS 27.3. Documentation generation and all 11 reference examples passed.
- M18 covers V0.1 acceptance and sign-off. Durable-store recovery and specialized subledger checks remain pending.

## M16 · Q10, Q25, Q29, Q384

- Added balance aggregation in FinancialReporting. Replay each included posting once from an immutable ledger revision. An optional inclusive accounting date selects entries by effective date, including opening positions and linked corrections.
- Reuse validated chart ordering to roll each child into its parent after its descendants are complete. Keep direct posting balances distinct from rolled-up balances. Normalize account display on its own normal side and type totals on the type's standard side. Contra accounts reduce type totals, and groups add no duplicate contributions.
- Accumulate exact decimal minor units before converting results to checked Int64 money. Offsetting lines can cancel before conversion, including within atomic edits. Unrepresentable account and type balances are rejected.
- All 110 SwiftPM tests passed in debug and release, including 11 new aggregation tests. The DuoBook scheme passed seven unit and two UI tests on an iPhone 18 Pro with iOS 27.3. Documentation generation and all 11 reference examples passed.
- M17 adds ledger integrity checks. Full statements and app reporting integration remain pending.

## M15 · Q23, Q204, Q217, Q265, Q320, Q343

- Added linked reversals in LedgerDomain. A reversal retains the original posting order, account identities and original and base amounts, and swaps each posting side. The original entry remains in history.
- An edit commits a reversal and a linked replacement at one revision. The ledger checks final balances for the whole edit before changing state. Identical correction retries return the first result.
- Corrections target a committed activity entry or replacement using fresh entry identities. The ledger rejects self-links, reused IDs, competing reversals and reversals of opening entries or reversals. Replacement entries can be corrected again to extend an acyclic chain.
- All 99 SwiftPM tests passed in debug and release, including 14 new correction tests for balance conservation, competing reversals, chain safety, atomic rollback and checked boundaries. The DuoBook scheme passed seven unit and two UI tests on an iPhone 18 Pro with iOS 27.3. Documentation generation and all 11 reference examples passed.
- M16 adds aggregation. Period locks, durable audit, the Edit and Undo interface and specialized subledger replay remain pending.

## M14 · Q27, Q45, Q307, Q311, Q312, Q313

- Added a single-currency opening operation in LedgerDomain. Consolidate positive asset and debt positions in one journal entry using each account's normal side. Credit the designated opening equity account for net assets, debit it for net debt and omit the offset when totals match.
- Apply the opening before ordinary activity and allow activity on the same day. The immutable snapshot preserves eligible opening cash as the starting cash balance and excludes the opening entry from ordinary activity. Cash eligibility is explicit on debit-normal asset posting accounts.
- Opening application uses M13 atomic commits. Identical retries return the original result. A failed request preserves the journal, balances, revision and opening cash.
- All 85 SwiftPM tests passed in debug and release, including 12 opening tests. The DuoBook scheme passed seven unit and two UI tests on an iPhone 18 Pro with iOS 27.3. Documentation generation and all 11 reference examples passed.
- M15 adds linked corrections and reversals. Opening FX, investment and other subledger initialization remain deferred to their respective scopes.

## M13 · Q21, Q160, Q169, Q203, Q204, Q206, Q405

- Added an actor-isolated, single-currency in-memory ledger. It rechecks account eligibility, computes checked debit-positive net movements, and validates every resulting balance before committing the entry, balances, identities and revision together.
- Successful applications retain the entry and its original revision as the operation result. Identical retries return that result even after later commits. Changed content under the same operation ID is rejected. Failed applications leave the ledger and retry records intact.
- Immutable snapshots expose entries in application order and debit-positive balances. The in-memory chart is supplied at construction. SwiftData persistence, audit storage and production app integration remain separate work.
- All 73 SwiftPM tests passed in debug and release, including 13 new ledger tests covering concurrent retries, rollback, balance limits and repeated identities. The DuoBook scheme passed seven unit and two UI tests on an iPhone 18 Pro with iOS 27.3. Documentation generation and all 11 reference examples passed.
- M14 adds opening positions and opening cash treatment. Ledger integrity checks remain M17.

## M12 · Q21, Q160, Q184, Q349

- Added immutable journal entries in LedgerDomain. An entry owns its ordered M10 postings and binds them to its ledger, base currency, effective date and typed operation ID. Each posting target is rechecked against the supplied chart.
- Require at least two distinct accounts and exactly equal base debit and credit totals. Split lines may repeat an account. Duplicate posting identities, foreign ledgers, wrong currencies and overflow on either side are rejected.
- All 60 SwiftPM tests passed in debug and release, including 12 new journal entry tests. The DuoBook scheme passed seven unit and two UI tests on an iPhone 18 Pro with iOS 27.3. Documentation generation and all 11 reference examples passed.
- M13 adds atomic in-memory application and retry handling. SwiftData integration and physical-device verification remain pending.

## M11 · Q23, Q161, Q186

- Added editable, ledger-scoped journal drafts and ordered draft lines in LedgerDomain. Drafts have stable typed identities and permit a missing date, account, side, original amount or base amount. Temporarily invalid amounts can be retained while editing.
- Draft lines are separate from validated postings. The compiler rejected using a PostingDraft as a Posting. An in-memory SwiftData regression verified that an incomplete draft and a complete, balanced draft leave the prototype's posted transaction count, wallet balance and expense balance intact.
- All 48 SwiftPM tests passed in debug and release, including three draft tests. The DuoBook scheme passed seven unit and two UI tests on an iPhone 18 Pro with iOS 27.3, including the draft balance regression. Documentation generation and all 11 reference examples passed.
- M12 adds validated entries and journal balance checks. Atomic draft promotion and durable draft storage remain pending under Q186.

## M10 · Q21, Q160, Q185, Q406

- Added an immutable posting line in LedgerDomain that resolves its target through the M09 chart. It protects typed posting, account and ledger identities and requires an explicit debit or credit. Raw side validation rejects unrecognized strings.
- For V0.1, original and base amounts must both be positive, use the entry's ledger currency and match exactly in minor units. This supports separate USD and TWD ledgers. Cross-currency posting remains V0.6.
- All 45 SwiftPM tests passed in both debug and release, including 12 new posting tests. The DuoBook scheme passed six unit and two UI tests on an iPhone 18 Pro with iOS 27.3. Documentation generation and all 11 reference examples passed.
- M11 adds incomplete drafts. Checking journal balance and distinct accounts remains M12. The prototype SwiftData posting flow still uses its existing model.

## M09 · Q25, Q177, Q178

- Added a ledger-scoped chart snapshot in LedgerDomain using typed account and ledger identities, parent references and explicit group or posting roles. It rejects foreign accounts, duplicate identities, missing parents and cycles before the chart can be used.
- Resolving a posting target checks the entry's ledger, verifies the account exists in the chart and rejects group accounts, including empty groups. The prototype SwiftData schema requires no migration for this domain work.
- All 33 SwiftPM tests passed in both debug and release, including nine new chart tests. The DuoBook scheme passed six unit and two UI tests on an iPhone 18 Pro with iOS 27.3. Documentation generation and all 11 reference examples passed.
- M10 adds posting validation for amounts, currencies and sides. Hierarchy aggregation remains M16. Persistence and physical-device verification remain pending.

## M04–M08 · Q9, Q22, Q29, Q36, Q159, Q188, Q191, Q348, Q404

- **M04.** Reconstructed checked Int64 money from the specification. Exact Decimal input enforces currency precision. Signed arithmetic rejects currency mismatches and overflow, including negation of the smallest Int64.
- **M05.** Reconstructed directional Decimal exchange rates and exact largest-remainder allocation with stable input order. Conversion quantizes once to the destination minor unit with midpoint ties to even. The adjustment-account bound remains a decision for cross-currency posting.
- **M06.** Reconstructed validated Gregorian day keys, explicit ledger time-zone conversion and inclusive fiscal periods. Tests cover leap centuries, the Gregorian cutover, a travel-zone boundary and non-January year cutoffs.
- **M07.** Restored the recovery patch for 13 typed UUIDs. Their serialized form remains the original UUID. Ledger ownership and referential integrity are validated separately in later milestones.
- **M08.** Added the five account types and debit/credit sides in LedgerDomain. The normal side defaults from the type and can be overridden for a contra account while retaining the original reporting type.
- SwiftPM passed 24 tests in both debug and release. The compiler rejected assigning a PostingID to an AccountID. The DuoBook scheme passed six unit and two UI tests on an iPhone 18 Pro with iOS 27.3. Documentation generation and 11 reference examples passed. Physical-device verification remains pending. The prototype has no production ledger integration for these milestones.

## M02–M03 · Q157, Q174, Q187, Q362, Q427, Q429, Q430

- Added Packages/DuoBookKit with Swift tools 6.2, Swift 6 mode, iOS 26 and a macOS 14 host floor for package testing. No third-party dependencies. The app links the core, application and persistence products.
- FinancialCore defines version 1 of the currency catalog. The prototype picker still offers its original five codes. Its precision lookup now uses FinancialCore and retains the prior two-digit fallback for unknown legacy values. The core rejects unknown codes. KWD exercises three-place precision in the package only.
- LedgerDomain, FinancialReporting, DuoBookApplication and DuoBookPersistence are compile-only boundaries with matching import-only test targets. Monetary arithmetic, historical precision persistence and conversion tests remain future work.
- Independent SwiftPM release build and tests passed with explicit dependency import checking. Two Swift Testing tests cover six currency cases and an unknown code. The serial DuoBook scheme passed eight tests on iPhone 18 Pro, iOS 27.3 simulator. No physical device testing.

## M01 · Q427, Q428, Q438, Q451

- The original simulator build stopped on duplicate JournalEntry declarations and missing draft account types. Compile FinanceLedgerV1 only in the unit test target. Reuse the three missing prototype types from the local ledger studio reference as test support. These draft tests do not certify the production accounting engine.
- Restored account color storage and defaulted the added cash flag. The new regression test initially reproduced four incorrectly decoded legacy types. Read both title-case and lowercase stored values. An independent in-memory SwiftData test verifies a real expense through a fresh context, preserving classification, color and both lines.
- Before the rename the PersonalAccounting unit selection passed all six tests including the preexisting placeholder. After the rename the DuoBook scheme passed six unit tests and the UI launch smoke test. The parallel run failed to terminate the simulator app during the launch benchmark. The unchanged benchmark passed when run alone with parallel testing disabled. The final full run with parallel testing disabled passed all eight tests with zero failures or skips. Destination was iPhone 18 Pro, iOS 27.3 simulator.
- Renamed project, product, module, app entry point, source and test paths. Set all targets to iOS 26 and Swift 6 mode. Verified app bundle identifier com.evanslo.PersonalAccounting and preserved signing settings. Device provisioning and historical on-disk migration remain unverified.
- The existing Git index remains untouched. The staged test templates have corresponding renamed working files. Review renamed paths together before committing. SwiftLint was unavailable.

| Milestone | Status |
|---|---|
| Specification, register and ADRs | Documented |
| M01 | Simulator acceptance completed |
| M02 | Independent package and Xcode builds verified |
| M03 | Currency precision matrix passed |
| M04–M08 | DuoBookKit primitives verified |
| M09 | Chart and posting-account validation verified |
| M10 | Single-currency posting validation verified |
| M11 | Incomplete drafts and balance isolation verified |
| M12 | Balanced journal entry validation verified |
| M13 | Atomic in-memory application and retry handling verified |
| M14 | Opening equity offsets and beginning cash verified |
| M15 | Linked reversals and atomic corrections verified |
| M16 | Single-pass balance aggregation and hierarchy rollups verified |
| M17 | Read-only ledger integrity and replay verified |
| M18 / V0.1 | Engineering acceptance complete for the in-memory ledger |
| V0.2 | Statement and query acceptance complete for the single-currency ledger |
| V0.3 | Versioned package storage, rollback and synthetic reopen verified |
| V0.4 | Four SwiftUI tabs, journal workflows and reports verified |
| V0.5 | Authentication, CSV and encrypted recovery verified in automated suites |
| V0.6 | Offline USD/TWD, foreign principal and cross-year corrections verified |
| V0.7 | Specialized ledger workflows and Planning verified in automated suites |
| V0.8 | Portability implemented, with scale and institution-specific matching acceptance pending |
| V0.9 | Unsigned engineering candidate built. Distribution and physical-device sign-off open |
| V1.0 | Local preparation and automated verification. Signed build and public sign-off open |

## Decisions still needed before affected work

- Before foreign overdraft support, define historical basis on crossing through zero. Q28 permits reverse balances. The positive-position disposal formula alone cannot price an overdraft.
- Before converting prototype records, verify legacy time zone, account mapping and ambiguous currency records with surviving source evidence. No personal store was inspected.
- Before advanced features, schedule unslotted asset and attachment work, choose a CI provider and physical benchmark device, and evaluate backup implementation and synchronization conflict metadata.

Record task ID, Q IDs, changed artifacts, build/test evidence, limitations and next step after each accepted milestone. Never mark a planned test as passed merely because its specification exists.
