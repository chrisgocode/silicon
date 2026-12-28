# Xcode Cloud

App logic tests and the engine build run on Linux. Xcode Cloud does what needs Xcode, with two workflows:

| Workflow | Does | Starts |
|---|---|---|
| Check | Builds the app and runs the simulator tests on an iPhone 18 Pro | Only by hand, on any branch. Run it once before merging app changes |
| TestFlight | Archives with the staging server and sends the app to TestFlight. The first took 2:29. `cloud.mjs` then gives it to the group Me, because Apple did not do so by itself | Only by hand |

From this repository, with an App Store Connect key (`scripts/cloud.mjs` names the variables):

- `node scripts/cloud.mjs start Check <branch>` starts a build, waits, and prints failures and the time of every step.
- `node scripts/cloud.mjs` lists the workflows. `show <number>` prints a build again, and `files <number> <dir>` saves its logs.

Xcode Cloud runs the scripts in `ios/App/ci_scripts`. They check that the committed engine matches `engine/rust` and set the staging server for an archive. Without Xcode Cloud, `node scripts/testflight.mjs <latest cloud build number>` still builds on the Mac.

## Where the time goes

Measured on 25 December 2026. The first Check took 10:19 and three tests failed. The seventh took 4:39 and all ten passed:

| Step | Time |
|---|---|
| Start the machine and clone | 0:27 |
| Compile | 0:12 |
| Hand the app over to the test step | 0:43 |
| Start the simulator | about 0:35 |
| Run the tests, on the slower of two machines | 1:42 |
| Collect and save the results | about 1:00 |

Only the tests are ours to shorten. The rest belongs to Xcode Cloud.

Two cloud Macs share the simulator tests, because one would need about a minute more than 5 minutes. The test plan `CloudText` holds the largest text size, skill tree, profile and settings classes, and `CloudRest` holds every other class, so a new class runs there without further changes. Keep the two about equally long. `Silicon.xctestplan` runs everything and is the one Xcode uses on a Mac.

Learned from the first runs:

- Do not turn on parallel testing. A cloud Mac started five simulators at once and three tests ran into their limit.
- Keep screen recordings off. They made 280 MB of results.
- After a drag the page rolls on, and the test waits for it. `scroll` in the tests includes that way, so it needs one drag for each control. A plain `tap` on something off screen is faster, because XCTest scrolls there by itself.

The membership includes 25 hours a month, and both Macs count. A Check uses about 9 minutes of it.

## Setup

Done on 25 December 2026: the first workflow in Xcode, access for Apple's GitHub app to only this repository, and Next Build Number 30000000 in App Store Connect. Apple counts up from there. The number had to be above 20261224.349, the last build from the Mac, because the server locks out lower builds. The workflows were then set through the App Store Connect API, and can be seen and changed under **Xcode Cloud > Manage Workflows**. Both use the latest released Xcode and macOS, with **Clean** off.

Apple's pages: [first workflow](https://developer.apple.com/documentation/xcode/configuring-your-first-xcode-cloud-workflow), [GitHub](https://developer.apple.com/documentation/xcode/connecting-xcode-cloud-to-github), [start conditions](https://developer.apple.com/documentation/xcode/configuring-start-conditions), [actions](https://developer.apple.com/documentation/xcode/configuring-your-xcode-cloud-workflow-s-actions), [build numbers](https://developer.apple.com/documentation/xcode/setting-the-next-build-number-for-xcode-cloud-builds), [custom scripts](https://developer.apple.com/documentation/xcode/writing-custom-build-scripts).
