# Verification notes

These checks exercised the original SILICON prototype. The server ran on the development Mac. It connected over a loopback SSH tunnel to a short-lived PostgreSQL 17 cluster in the development workspace. The database was stopped and removed after testing. No existing app saves were used.

## Build and rules

- Xcode 27.2 built Silicon for the generic iOS Simulator destination with signing disabled. Swift 6.4.2 built the server on Apple silicon.
- Six Swift Testing tests passed. The cases cover upgrade bottlenecks and costs, boost/cooldown boundaries, time partitioning, backwards time and the cap, upgrade ordering and stale revisions, and JSON round trips.
- For the partition test, every integer split from t=1 through t=7201 yielded the same complete machine as a single two-hour settlement, including the ten-second boost window. A split across a gap longer than the cap can intentionally change earnings.

## HTTP and PostgreSQL

- Twelve initial syncs on an empty database all returned revision 0. A wrong demo marker returned HTTP 401. A body without the required command fields returned HTTP 400.
- Twelve requests with the same purchase ID produced one applied core purchase and eleven duplicates. Reusing that ID for a different action returned HTTP 409.
- Twelve distinct memory purchases at revision 1 produced one applied purchase and eleven stale responses. Every response reported two memory banks and revision 2.
- Extra client-supplied balance, time and player fields had no influence. Overclock succeeded once. Immediate reactivation returned HTTP 422. A late retry of the original core purchase returned the current revision 3.
- After restarting the HTTP process against the same database, the app's GameSession compiled for macOS and recovered two cores, two banks and revision 3 using URLSession.
- In a disposable database, a temporary constraint rejected revision 4 after the receipt insertion. The request failed, the machine stayed at revision 3 and no receipt survived. A second fixture moved the checkpoint back one day and cleared the boost. The next sync paid exactly 115,200 Operations at 16 ops/s with the two-hour cap.

The last two database fixtures were controlled integration checks outside the normal smoke script. This exercise tests correctness in specific scenarios. It does not establish capacity under public load.

## Still to verify

The on-screen app was compiled, without launching an iOS simulator or physical device. Local PostgreSQL tools were absent on the Mac. The launcher was syntax-checked and the server and SQL tested separately. The production Linux image, real authentication, multi-account isolation, network security, purchases, restoration from backups, scaling, physical-device performance and the later game systems require separate work.
