# LinearMouseNS

Keep gesture code, tests and schema changes on `native-swipes`. Keep local packaging on
`personal`. After a gesture fix, switch to `personal` and run `git merge native-swipes`.
If the gesture commit has been squashed again, check the merge diff against the new tip.
The fork has no scheduled sync or cloud build.

## Build on this Mac

From the repository root on `personal`, run `make local` with Xcode and a Developer ID
Application identity available in Keychain. If you have multiple teams, pass
`DEVELOPMENT_TEAM=YOUR_TEAM_ID`. The signed app is `build/Release/LinearMouseNS.app`.

For notarization, sign in to the App Store Connect CLI (`asc`) and run `make notarize`.
This submits a ZIP of the signed app to Apple and staples the ticket to the app.
Use the resulting app bundle for installation. The submission ZIP predates stapling.

## Local settings

The Release bundle identifier is `com.lujjjh.LinearMouse.native`. The configuration file
is `~/Library/Application Support/LinearMouseNS/linearmouse.json`. To carry over an
existing setup, copy its JSON to this location before first launch. Keep personal
settings out of Git. Quit other LinearMouse builds before starting this one.

To disable automatic update checks, clear **General → Check for updates automatically**.
Manual update checks still use the upstream feed.
