# Round 5 (build 2026-12-02c)

Tests: 168 of 168 on Linux, PowerShell 7.4.6, Windows calls simulated. **Not run on Windows or PowerShell 5.1.** (One text-check test failed first after a wording change; the test was updated.)

- Microsoft Store Roblox must be uninstalled before the run continues.
- If the game open at match start has closed, crashed or reopened by the time DONE is typed, the player is told to restart the whole run. The result is incomplete.
- Tier 3: screen and phone recordings both go to YouTube (unlisted), links in ow-submissions. All tiers submit the ZIP and a link.

# Round 4 (build 2026-12-02b)

Tests: 161 of 161 on Linux, PowerShell 7.4.6, Windows calls simulated. **Not run on Windows or PowerShell 5.1.**

- **Roblox timing:** closed during setup (the script waits), opened at "OPEN ROBLOX NOW", kept open when DONE is typed for the game checks, then closed (the script waits) before the other checks and sealing. Game memory is now read before closing.
- **Instructions:** clearer tray, Registry Editor and join steps; numbered upload steps for ow-submissions and an unlisted YouTube link.
- **Step checks:** Registry Editor, Device Manager and Task Manager must be open about 5 seconds. One reminder, then recorded. Never blocks.
- **Match end:** Memory Integrity and proxy steps are not repeated.
- **Launchers:** the Windows Roblox play link must point to official Roblox, which also catches unnamed forks. The run stops after 3 failed checks.
- **USB:** a DLL loaded into Roblox from a removable drive is flagged even if signed.

# Round 3 (build 2026-12-02)

Tests: 147/147 on Linux, PowerShell 7.4.6, Windows calls simulated. **Not run on Windows or PowerShell 5.1, and not run start to finish.**

- **DLLs in Roblox:** a "roblox" folder name no longer skips checks. Only the real install with a Roblox or Microsoft signature is skipped. Signed DLLs in look-alike folders are flagged.
- **Writable Windows folders** (Temp, Tasks, Tracing, Debug and others): programs and files there are no longer skipped as "Windows". This can add new leads.
- **Report crash:** two lines that cut multi-line text no longer throw.
- **"Stream was not readable" red error:** the history scratch-file writes now fail quietly.
- **Alias flags:** PowerShell's own aliases are kept and not reported. New or re-pointed ones are still removed and reported.
- **Tutorials:** removed, with their tests.
- **Upload:** every tier makes one AC-FINDINGS-<time>.zip, selects it, and asks for it in ow-submissions plus an unlisted YouTube link.
- **Scan health:** failed report steps are now listed beside the check counts.
- **Build stamp:** shown at the start and in SCAN_HEALTH.txt.

Not done yet: Roblox open/close prompts, step checking, match-end repeats, vendor driver noise, closing-programs loosening (staff mode), sealing performance, macro flags.

# REC Rule V12.3.3: targeted fixes

The version number is unchanged. `$global:AllowSystemChanges` is still `$false`.
Detection rules and tier requirements were not changed. What decides the final outcome did change (see below).
**Not tested on Windows, Windows PowerShell 5.1, real Roblox or launchers, or for FPS.**

## Audit round
- **Proxy (staff setting):** the guard is told to release the lock before the restore. Before, it could re-apply the lock. A setting that cannot be read is never changed. Exit codes and the restored value are checked. A failed restore is reported, retried at exit, and shows the manual command.
- **Audit policy (staff setting):** restored before sealing, with the exit code checked. It is also restored when turning it on could not be confirmed.
- **Tracing:** each run uses its own session name. It no longer stops an existing `RecEtw` session.
- **Displays:** if no source can count screens, the answer is "unknown", not 1. The result is incomplete, no pass time is recorded and the display rule is not marked PASS. The end-of-match display scan has an error handler.
- **Session guard:** its records are copied after it finishes (10 s limit). A guard that failed to start, had died or did not finish now makes the result incomplete.
- **Errors and early stops:** a `RUN-STOPPED-*.txt` report is written to AC-FINDINGS after clean-up. It never reads as a pass. Run state is reset at the start of each run.
- **Players:** shorter prompts in plain English. `YES/NO` and `CANCEL` are accepted where relevant. `REINSTALL`, `INSTALL`, `DONE` and `SKIP` are unchanged.
- **Tutorials:** optional L1, L2 and L3 guides (Tier 1, 2, 3), offered before recording starts. They change and check nothing. Leaving one does not stop the run.

## Second round
- Allowed-program hits are for **staff review** (Inconclusive, rule shows REVIEW), not confirmed violations.
- Optional Windows records that are truly absent no longer block "Compliant". They are listed. Read errors still count.
- Heavier background checks also pause between files while Roblox is open. Paused time does not count against their time limits.
- A check cut off by its time limit, or a running-process check delayed into the match, makes the result incomplete.
- A background worker that will not stop is left behind instead of being waited on, including during packaging.

## First round
- Failed checks and measured display, desktop and security rule breaks can no longer end "Compliant". Unflagged first-priority observations give "Inconclusive".
- Failed, timed-out or unstarted background scans and failed report steps are recorded. The outcome file is refreshed before sealing.
- Prohibited launchers must be confirmed removed. Unconfirmed name matches are only recorded.
- Reinstall: old version folders, a running installer, an unreadable install, backup gaps and failed post-checks now fail with recovery steps.
- Two `Get-ChildItem -LiteralPath -Include` calls were replaced.
- Background file checks wait while Roblox is open. The end wait rises to 420 s when checks were held.
- **Malwarebytes removed** as a requirement and step. It is still recognised as security software if installed.
