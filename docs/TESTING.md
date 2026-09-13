# Verification strategy

Use Swift Testing for domain and integration cases. Reserve UI automation for interactions below which a unit test cannot establish correctness. Use synthetic fixtures only. Run `python3 docs/testing/verify_examples.py` from the root to check the independent reference arithmetic. These checks cannot validate the Swift implementation.

## Dataset A · January · TWD

Opening immediately before Jan 1. All bank and wallet accounts qualify as cash. No depreciation, FX or investment returns during the month.

| Day | Debit | Credit | Whole TWD |
|---|---|---|---:|
| Opening | Bank, cash | Opening equity | 100,000 + 10,000 |
| 5 | Bank | Salary | 80,000 |
| 6 | Meals | Cash | 3,000 |
| 8 | Rent | Bank | 20,000 |
| 10 | Cash | Bank | 5,000 |
| 12 | Computer equipment | Bank | 30,000 |
| 15 | Bank | Loan | 50,000 |
| 20 | Groceries | Card | 4,000 |
| 25 | Card | Bank | 2,000 |
| 28 | Loan principal, interest | Bank | 5,000 + 500 |

Bank 167,500, cash 12,000 and equipment 30,000 yield assets 209,500. Card 2,000 and loan 45,000 yield debt 47,000. Opening equity 110,000 plus 52,500 earnings gives 162,500. Income 80,000 less 27,500 expenses equals 52,500. Cash starts at 110,000. Operating 54,500, investing −30,000 and financing 45,000 produce ending cash 179,500. Compare production output in minor units.

## Fixture map

| Set | Independent verification |
|---|---|
| B | Split one expense into two equivalent lines. Check category totals and cash. Reject invalid sides and retain pre-error state. |
| C | 6,000 card payment splits 4,200 operating and 1,800 investing. Test cross-period refund and excess credit. |
| D/E | Preserve transferred FX cost, exhaust partial disposals exactly, verify +2,000 then +1,000 FX and cash effects. |
| F/G | Check 9,790 net gain, splits preserving cost, fractional shares and rejection of overselling. |
| H/I | Check zero-rate loans, accrual differences and depreciation down to residual. |
| J/K | Compare backdated replay with incremental results. Reopen explicitly and preserve issued history. |
| L/N | Compare native statement balances, transfers and duplicates including two legitimate identical purchases. |
| M | Verify virtual allocations and forecasts leave the ledger unchanged. |
| O | Verify valid portable recovery, missing attachments, corruption, wrong password, interruption and unsupported versions. |
| P | Replay independent stores under reordering, repetition, partial delivery, competing corrections and overselling. |

## Execution policy

Run fast exact accounting cases on each change. Run all domain, fixture, repository, disk, migration and selected journey suites for pull requests. Nightly and release runs add large seeded generators, sync simulation, full UI and benchmarks. Release includes manual verification and two parallel monthly reconciliations. Use deterministic time and identifiers. Record seed, generator version and minimal failing sequence.

Inject failures before each write, before save and after commit before acknowledgment. Reopen a fresh disk store to detect leaked partial writes. Verify native amounts, rates, sequence, IDs and audit survive reopening. Retain each historical synthetic schema. Verify default and accessibility type sizes with both languages and currencies, appearance, privacy, empty/error states, iPad and iPhone.

Provisional line coverage targets are 95% for core, ledger and reports, 90% for investments and debt, 85% for planning, workflows and imports, 80% for persistence and 75% for presentation logic. Every release-blocking invariant still needs direct behavioral evidence. Require exact monetary comparisons. Specify convergence and tolerance before enabling approximate analytics.


## V1.0 physical release verification

Use an optimized build signed for each physical device and an empty synthetic USD ledger. Record the device model, OS, app version/build, and signing or distribution method. Connect both an iPhone and an iPad. Include the minimum supported OS in the release matrix.

### 100,000-row import

Generate the UI fixture on the Mac and make it available locally in Files on each device. The first 500 rows have distinct amounts for batch selection. Each pending row shares an amount and is one day after the first posting, so refresh has a known match to find.

```sh
python3 - <<'PYTHON'
from pathlib import Path

with Path("DuoBook-Device-100k.csv").open("w", encoding="utf-8", newline="") as fixture:
    fixture.write("Date,Amount,Memo,Ref\n")
    for row in range(100_000):
        day, dollars = ("2026-01-01", row + 2) if row < 500 else ("2026-01-02", 2)
        fixture.write(f"{day},{dollars}.00,Synthetic deposit,{row}\n")
PYTHON
```

1. Start recording the app's process memory in Instruments before launch. Use the Memory Report or an Instruments trace that reports app physical footprint. Capture peak and settled memory after each phase, including any new app process on cold reopen. Retain the trace and record the maximum in bytes across launch, stage, apply, refresh, export and reopen. The gate is strictly below 250,000,000 bytes per device. Record the host benchmark's RSS separately. [Apple memory measurement guide](https://developer.apple.com/documentation/xcode/gathering-information-about-memory-use)
2. In Settings, open Import CSV or TSV and choose the synthetic file. Map Date, Amount, Memo and Ref. Choose Wallet as the statement account, Salary as the offset for increases and Other expenses as the offset for decreases. Use comma, auto Unicode, year-month-day and decimal point. Stage the file and confirm 0 of 100,000 reviewed and zero balance.
3. Select valid rows on each of the first ten 50-row pages and apply all 500 decisions in one batch. Verify the review history shows 500 of 100,000 and that statements covering January 1–2, 2026 show USD 125,750.00 each in Wallet cash and Salary income. Refresh matches, then check that a pending row on page 11 offers to link to the USD 2.00 posting from January 1.
4. Export Full Ledger JSON to Files and verify that the file is present. Dismiss the exporter, record settled memory after 60 seconds, then relaunch the app and reopen the ledger under measurement. Verify 100,000 review rows, 500 decisions, the same balances and the pending match. Record memory warnings, termination and per-phase elapsed times. Keep export and recovery files in the synthetic workspace.

### Automated device checks

Run `DuoBookTests/PhysicalImportTests` in isolation in the Release configuration on each physical destination. The host app test uses a temporary protected ledger, exercises the 100,000-row fixture through repository reopen and writes the full JSON export to a protected file. The output records the current and peak physical footprint in bytes at each stage. For cold-launch and interactive UI evidence, use the full Instruments procedure above.

Use the two tests in `PhysicalRecoveryTests` for separate-device recovery. Run `exportSyntheticDeviceBackup()` on the source. Transfer only the generated `Library/Caches/DuoBook-Release-Recovery-Fixture.json` from the app sandbox to the same path on the destination. Run `restoreTransferredSyntheticDeviceBackup()` there. It checks the wrong-password and corruption cases, activates the valid backup in a temporary ledger, and reopens it to compare the IDs and balance. The transfer includes a generated password for the synthetic data. Discard the source transfer file when done.

### Remaining physical gates

| Gate | Evidence |
|---|---|
| Authentication and protection | Verify cold launch, available Face ID or Touch ID, passcode fallback, cancellation, fresh authorization for export and restore, and the privacy cover in the app switcher and with VoiceOver. Confirm protected store access is denied when the device is locked. |
| Independent recovery | Create an encrypted synthetic backup on one device, restore on the other, verify IDs, trial balance and import evidence, and confirm wrong-password or corrupted-file attempts leave the destination unchanged. |
| Localized and adaptive workflows | Check en-US and zh-Hant independently of region, both currencies, large Dynamic Type, VoiceOver order and labels, contrast, Reduce Motion and keyboard where available. Cover iPhone and iPad layouts, empty and error states, large amounts and key reports. |
| Migration and accounting | Use representative sanitized legacy data for migration, reopen and reconcile balances. Run large FX, investment and loan histories and two parallel monthly reconciliations with exact outcomes. |
| Distribution | Record the signed build's identity and TestFlight status separately from local engineering and physical-device evidence. |
