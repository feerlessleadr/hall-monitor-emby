# Hall Monitor: status

Last updated: 2026-12-19. Living snapshot; overwrite it, do not append.

## Git state
- Branch `main` is level with `origin/main`. Nothing to push or rebase. Working tree clean.
- Origin's 2.4.1.0 history was merged into the 2.5.0.0 work (merge commit a7c7c9a, not a rebase), so the "due resets applied at start" fix is in 2.5.0.0.
- Tags `v2.5.0.0` and `v2.6.0.0` are on origin. `AssemblyVersion` is 2.6.0.0 (release commit e5a805c; later commits are docs only).

## Released versions
**2.6.0.0 (2026-12-19: limit off for the rest of the day, ApiLevel 8; fixed repeated-Start push race), see docs/suspend-limits.md.** Earlier: 2.1.0.0 (watch ledger), 2.2.0.0 (`Limits[]`, ApiLevel 4), 2.3.0.0 (reduce can go negative, ApiLevel 5), 2.4.0.0 (limit of 0 = no time left, ApiLevel 6), 2.4.1.0 (due resets applied at start), **2.5.0.0** (published 2026-11-03).

## 2.5.0.0 "Say why time changed" (ApiLevel 7), released
- Optional `Source` and `Reason` on `Public/ExtendTime` and `Public/ReduceTime`. Admin routes take `Reason`; source is fixed to "plugin".
- In-memory `TimeChangeLog` keeps the latest 20 changes per user. Status gains `RecentTimeChanges` (empty after a restart).
- Source values: app, plugin, homeassistant, other, unknown. Reason is capped at 80 characters, control characters stripped.
- Verified before release: 33 unit tests; regression 74/74 and 12 live reason checks on the test server; the app showed all four reason texts on an emulator against this plugin. Those live runs were on the pre-merge tree; after the merge only the build and the 33 unit tests were run. Detail: `PROGRESS.md` section 21 and `docs/reason-for-time-changes.md`.
- Release asset: `HallMonitor.dll` 232,960 bytes, SHA-256 `6ef6470b53a0862b1759efaf30b1e165cfe0abab2724abce1f8305100c08e247`.
- Consumers: Home Assistant already sends Source/Reason (its commits are on origin). Embidextrous 0.11.0 shows the reasons.

## Not done / known issues
- The plugin's own dashboard does not show reasons.
- `RecentTimeChanges` is lost on restart by design.
- Resolved 2026-11-04: names are NOT accepted. Home Assistant had sent a user NAME as `UserId` and every chore award was rejected ("not in the Limited Users list"). The HA repo now sends Emby user ids (fix on its `main`); the plugin is unchanged. Not yet confirmed live on the HA host.
- Not recorded: whether 2.5.0.0 is installed on the production server (the installer plugin pulls it on its schedule or on Update).
- Backlog (from `PROGRESS.md`): hash the stored API key, admin audit trail, restrict the Public API by client address, put the regression suite in CI.

## Next actions
1. Owner: update the plugin through the installer and restart Emby; pull the HA config and restart HA; update the app (Obtainium).
2. Confirm 2.5.0.0 is installed on production and that a Home Assistant chore award shows its reason in the phone notification.
3. Optionally re-run `tools\Run-RegressionTests.ps1 -SkipLockout` and `tools\Test-ReasonLive.ps1` against the test server on the merged build (the test server has 2.5.0.0 installed and is closed).
4. Decide whether to show reasons on the plugin dashboard. Nothing is in progress right now.

## Not verified
- 2.6.0.0 on the production server, on Emby 4.10.1.0, on Linux or Docker, and from the Embidextrous app or a real phone. The released DLL was not hashed locally (GitHub's asset digest was used).
- Open question: whether the other plugins' websocket listeners (Hall Pass, Label Maker, SmartLists) have the same repeated-Start race; not checked.
- 2.5.0.0 on the production server, and on Linux or Docker servers.
- Reason notification text on a real phone and its lock screen.
- The merged 2.5.0.0 build against the live test server.

## In progress (2026-12-19)
- **2.6.0.0 "limit off for the rest of the day" (ApiLevel 8): code written, built (Release), 42 unit tests pass, and LIVE-TESTED 2026-12-18 on the test server (Emby 4.10.3.0): `tools\Test-SuspendLive.ps1` 20 of 20 checks pass, including restart persistence. Regression suite (-SkipLockout): 74 of 74 after fixing a pre-existing race in StatusPushListener (repeated Start on one socket gave several first pushes; first push now waits 250 ms, see DECISIONS 2026-12-18; `tools\Test-PushDedupe.ps1`). The race also affected 2.5.0.0. Committed and pushed 2026-12-18. **RELEASED 2026-12-19: tag `v2.6.0.0` on e5a805c, Release workflow and CodeQL green, asset `HallMonitor.dll` 239,104 bytes, SHA-256 120337fd15a12ad80623282070bbbfd1885c35f4c5df233d137d6a9ecc80897e (from GitHub's asset digest; the downloaded file was not hashed locally).** NOT tried from the app or on a real phone. Files: `LimitSuspension.cs` (new), `WatchTimeManager.cs` (`SuspendLimitsForUser`, `ResumeLimitsForUser`, `IsTimeLimitExceeded`, status, load), `UserWatchData.cs`, `PublicApiService.cs`, `WatchTimeService.cs`, four new request classes, `LogManager.cs`, tests `LimitSuspensionTests.cs`. API doc: `docs/suspend-limits.md`. Version bumped to 2.6.0.0 in `AssemblyInfo.cs`.
- Very next action: owner updates the plugin through the installer and restarts Emby; the Embidextrous session then builds the app part. The Embidextrous change is done by the owner in a separate session.


## Manual steps for the owner
0. 2.6.0.0: update through the installer, restart Emby, confirm Hall Monitor shows 2.6.0.0. Then run the Embidextrous session with `C:\dev\_docs\PROMPT-embidextrous-suspend-limits.md`. Delete the empty `C:\dev\watching-eye` folder (left because a session was inside it).
1. Update Hall Monitor through the GitHub Repo Plugin Installer (daily task or Update button), then restart Emby.
2. Pull the HA config via git-ha-ppens and restart HA.
3. Update the app with Obtainium, then mark one chore done and check the phone notification names it.
