# Xcode Cloud

App logic tests and the engine build run on Linux. Xcode Cloud does what needs Xcode, with two workflows:

| Workflow | Does | Starts | Estimate |
|---|---|---|---|
| Check | Builds the app and runs the simulator tests on one iPhone | A change in `ios` on `main`, or by hand on any branch | 2 to 4½ minutes, plus the tests |
| TestFlight | Archives with the staging server and sends the app to the group Me | Only by hand | 3 to 5½ minutes, plus Apple's processing |

From this repository, with an App Store Connect key (`scripts/cloud.mjs` names the variables):

- `node scripts/cloud.mjs start Check <branch>` starts a build, waits, and prints failures and the time of every step.
- `node scripts/cloud.mjs` lists the workflows. `show <number>` prints a build again, and `files <number> <dir>` saves its logs.

Xcode Cloud runs the scripts in `ios/App/ci_scripts`. They check that the committed engine matches `engine/rust` and set the staging server for an archive. Apple counts build numbers itself. TestFlight already has 20261224.349, so the count must start higher.

The membership includes 25 hours a month. If a Check takes 8 minutes, 60 of them and 20 TestFlight builds use about 10 hours. A commit message with `[ci skip]` starts nothing. Without Xcode Cloud, `node scripts/testflight.mjs <latest cloud build number>` still builds on the Mac.

## Set up once

Everything must be pushed to `main` first. Labels marked (?) are not in Apple's documentation, so they can look different.

**In Xcode 27 on the Mac**

1. Open a Git clone of the repository, not a plain copy: **Clone Git Repository** (?) in the welcome window, then close the window that shows the whole folder and open `ios/App/Silicon.xcodeproj` with **File > Open**. With only the folder open, Cloud says "No Apps or Frameworks". In Xcode Settings, check that your Apple Account is under Accounts.
2. In the Report navigator, click **Cloud**, then **Get Started**. Select **Silicon** and click **Next**.
3. Click **Edit Workflow** and set:
   - General: name `Check`.
   - Environment: the newest released Xcode 27 and macOS. Leave **Clean** off.
   - Start Conditions: keep **Branch Changes** for `main`. Under Files and Folders choose **Custom Conditions**: **Start a Build**, **Any File**, folder `ios`. Leave **Auto-cancel Builds** on. Remove **Pull Request Changes** if it is there. Add **Manual Start** for any branch.
   - Actions: remove **Archive**. Add **Test**: platform iOS, scheme Silicon, **Required To Pass**, **Use Scheme Settings**, and one destination: a single iPhone with the newest iOS, not a group such as "Recommended iPhones" (?).
4. Save, click **Next**, then **Grant Access**. In the browser click **Complete Step 1 in GitHub** and authorize it. When GitHub asks where to install Apple's app, choose **Only select repositories** (?) and only this repository. Click **Install**.
5. Back in Xcode click **Next**, then **Complete**. Choose `main` and click **Start Build**. This is build 1, and it only runs tests.

**In App Store Connect, in any browser**

6. Open the app, then **Xcode Cloud > Settings > Build Number**. Click **Edit** next to Next Build Number, enter `30000000` and save. It cannot go back down. If Apple refuses this number (?), enter `20270000`.
7. Under **Xcode Cloud > Manage Workflows** click **+** and set:
   - Name `TestFlight`, the same Environment, **Clean** off.
   - Start Conditions: only **Manual Start**, for any branch.
   - Actions: **Archive**, platform iOS, scheme Silicon, Deployment Preparation **TestFlight (Internal Testing Only)**.
   - Post-Actions: **TestFlight Internal Testing** (?), group **Me**.
8. Save and stop here. The first TestFlight build and everything after it start from this repository.

Apple's pages: [first workflow](https://developer.apple.com/documentation/xcode/configuring-your-first-xcode-cloud-workflow), [GitHub](https://developer.apple.com/documentation/xcode/connecting-xcode-cloud-to-github), [start conditions](https://developer.apple.com/documentation/xcode/configuring-start-conditions), [actions](https://developer.apple.com/documentation/xcode/configuring-your-xcode-cloud-workflow-s-actions), [build numbers](https://developer.apple.com/documentation/xcode/setting-the-next-build-number-for-xcode-cloud-builds), [custom scripts](https://developer.apple.com/documentation/xcode/writing-custom-build-scripts).
