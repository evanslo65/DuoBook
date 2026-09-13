# Performance and reliability

All figures are proposed engineering targets. Record baseline device, OS, release configuration, thermal state, dataset, sample count and variability. Separate cold and warm runs. Exclude user authentication time and network delays. Select a physical reference device before enforcing thresholds.

| Dataset | Entries | Postings | Accounts |
|---|---:|---:|---:|
| Small | 1,000 | 2,500 | 20 |
| Established | 25,000 | 62,500 | 50 |
| Primary acceptance | 100,000 | 250,000 | 150 |
| Stress | 500,000 | 1,250,000 | 300 |

Cover 30 years, 200 securities, 50k investment transactions, 30k lots, one million quotations, 30 currencies, 150k FX observations, 50 loans and 10k repayments in specialized runs.

| Measurement | Proposed budget |
|---|---|
| Interactive p95 on large ledger | Cold usable Home 2s, foreground 500ms, form or tab 200ms, save/account/page 300ms, settled search 500ms |
| Calculation, cold and repeat separately | Balance 100ms, trial balance/monthly income/budget 500ms, balance sheet/annual income/net worth/12-month forecast 1s, annual cash flow 2s, portfolio 3s |
| Peak memory | Idle 100 MB, daily use 150 MB, reports 200 MB, import 250 MB, replay 300 MB |

Start with one-pass aggregation, limit home to 5–10 events, page 50 at a time by stable cursor, filter at storage and measure candidate indexes. Stream 100k CSV rows starting with 500-row staging batches, checkpointing source identity, mapping, progress and committed IDs. Keep the approved business operation atomic. Preflight storage and verify durable state before resume.

Profile before adding snapshots. Invalidate all dependent data from effective change onward. Include ledger, quote and valuation revisions and policy versions in caches. Validate reconstructed outputs against full replay. Check repeated retained memory and interruption recovery. Investigate reproducible degradation over 10%, require review above 20%, block critical budget breaches after calibration and always block financial discrepancies.
