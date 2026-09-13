# Changelog

## 1.0.0 · Local release candidate

- Streamed CSV and TSV sources in fixed-size chunks and reused persisted review pages across decisions. Large native exports use a protected, unlinked temporary file while keeping the portable JSON format.

- Added Taiwan Traditional Chinese screens and bilingual user guides.
- Kept lock-screen actions reachable at large text sizes with a scrollable fallback.
- Stored large import sessions in compressed 500-row pages and encoded native JSON in bounded row batches. Existing inline and uncompressed pages remain readable.
- Added a validated read-only preview and explicit activation for supported USD prototype history in an empty workspace.
- Extended Traditional Chinese coverage to prototype screens and PDF financial statements. Added accessibility checks for the lock screen and localized reports.

## 0.9.0 · Release candidate

- Added the original DuoBook app icon and the app privacy manifest.
- Kept large duplicate-review sessions exportable by storing repeated posting suggestions once. Existing backups with inline suggestions remain readable.
- Moved transaction search and account filtering out of the crowded iPad tab bar area.
- Added repeatable synthetic scale checks and a lock-screen launch check for the optimized build. See the [milestone log](docs/PROGRESS.md) for release evidence and open gates.

## Unreleased · M04–M08

- Restored checked currency amounts, Decimal conversion, stable allocation, Gregorian ledger periods and typed identities.
- Added the five account types and normal sides, including contra classifications.

## Unreleased · M02–M03

- Added DuoBookKit, five library and test target pairs, and local Xcode integration.
- Centralized storage precision in FinancialCore and tested six currency codes.

## Unreleased · M01

- Restored the prototype build, isolated draft tests and protected older account classifications.
- Renamed the Xcode project and app to DuoBook while retaining the bundle ID and signing settings.

## Specification v1.0 · 2026-12-21

- Recorded Q1–Q455 with later scope changes, approved bilingual terms, accounting policies, 14 ADRs, roadmap and acceptance checks.
- Recorded the prototype build failure in [progress](docs/PROGRESS.md). No application version has been released by this change.
