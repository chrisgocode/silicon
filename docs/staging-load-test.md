# Staging load test, 22 December 2026

`scripts/load-test.mjs` ran the scenario in the [operations design](intent/operations/operations-design.md) against the real Worker on Cloudflare, on its own temporary server, database, bucket and queues. 100 players each synced and bought one upgrade every 3 to 7 seconds for 15 minutes.

## Speed

| What | Count | Half within | 95% within | Slowest | Limit for 95% |
|---|---|---|---|---|---|
| One purchase, confirmed | 17,073 | 135 ms | 171 ms | 467 ms | 500 ms |
| 500 decisions in four requests | 100 | 1.04 s | 1.24 s | 1.29 s | 5 s |
| Sync | 17,073 | 95 ms | 172 ms | 548 ms | none |
| One purchase after three idle minutes (cold) | 30 | 309 ms | 366 ms | 634 ms | none |
| First upload, 12 decisions | 100 | 171 ms | 226 ms | 361 ms | none |

No request ended in a server error. Nine were told to slow down (429), as designed for ten new guests a minute.

## CPU and memory

- A call that replays 128 decisions used at most 23 ms of CPU, storage included, in the calls Cloudflare's log sampled (63 calls to player objects during the large uploads, not all of them replays). The limit is 30 ms.
- With eight 128-decision uploads in flight, all were confirmed within 594 ms. The most memory Cloudflare reported in the whole test was 15 MB in the Worker and 10 MB in a player object. The limit is 96 MiB.
- The Worker's bundle is 566 KiB and starts in 8 ms on staging. The limits are 12 MiB and 500 ms.
- Cloudflare marked 52 of about 3,250 background alarms as cancelled. Alarms run again by design. Afterwards every player had a backup and no job had been given up on.

## Cost

Measured for each purchase sent alone, with one sync: 2 Worker requests, 3.8 ms of Worker CPU, 2.3 player object requests, 0.019 GB-s, 588 rows read, **32 rows written**, 2.3 rows written in D1, 0.17 bucket writes and 0.5 queue operations.

Cloudflare's [Workers](https://developers.cloudflare.com/workers/platform/pricing/) and [R2](https://developers.cloudflare.com/r2/pricing/) prices on this date, for the whole account and without storage. The assumption is 50 purchases per player per day.

| Players returning each day | Each purchase sent alone | Five sent together | Five together, cheaper tables |
|---|---|---|---|
| 1,000 | $5 a month | $5 a month | $5 a month |
| 10,000 | about $470 a month | about $90 a month | about $55 a month |
| 100,000 | about $5,600 a month | about $1,400 a month | about $1,000 a month |

Rows written are about 90% of the larger bills. A count of every statement on a test machine gave 33 rows for one purchase, against 32 measured on Cloudflare: about 30 for the upload itself, and 3 for each purchase in it. The table uses the count. Storing tables whose key is text without a second index (`WITHOUT ROWID`) lowers that to 23 and 2.

Both changes were built after this test, on the same day. The app collects purchases for 30 seconds, and the tables use the cheaper layout. `worker/test/storage.test.ts` counts 25.5 rows for one purchase and fails above 27. The load test has not run again since, so the last column is still a calculation.

## Storage

Cloudflare reported 43.1 MB for all player objects after the test, almost all of it from 202 test players: about 0.2 MB each. On a test machine a purchase sent alone added 1.2 KB, and one sent with nine others 0.3 KB.

## What this does not show

- Two phones racing one player. That needs two real Apple sign-ins.
- A distant player. The test ran close to Cloudflare, not at the 80 ms round trip in the design. Several round trips at 80 ms would add well under a second.
- Whether Cloudflare's memory figure includes the engine's own WebAssembly memory. It is reported separately as zero.

## Late machines, 30 December 2026

`node scripts/load-test.mjs late 8 20` ran on temporary resources of its own. Eight players at Neural Network, with numbers of about a hundred digits, each sent 20 uploads of 128 decisions, eight uploads at a time.

| CPU | Half within | 95% within | Limit for 95% |
|---|---|---|---|
| The engine alone, for 128 decisions | 10 ms | 19 ms | 30 ms |
| The whole call to the player object, storage included | 23 ms | 40 ms | none |

- All 160 uploads were confirmed, half within 230 ms and 95% within 293 ms. No request failed.
- The engine alone was measured by a Worker that does nothing but evaluate four recorded uploads, as the player object does: 78 calls sampled by Cloudflare's log, cold starts included.
- The first measurement missed the limit: 36 ms for half of the whole calls and 64 ms for 95%. The engine worked out every bonus again for each decision. It now keeps each factor until something it depends on changes, and keeps fractions short. The same 48 recorded evaluations give the same bytes in 5.3 ms instead of 12.8 ms.
