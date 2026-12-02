# REC Rule V12.3.3: audit report

**Status:** passes 141 of 141 tests (123 executed, 18 static) on PowerShell 7.4.6 on Linux. **Nothing was tested on Windows or Windows PowerShell 5.1.** Don't use it to decide real matches until the tests at the end pass.

## 1. The areas you flagged
| Area | Verdict | What the code showed |
|---|---|---|
| Proxy restore | **Confirmed** (staff setting only) | At match end the proxy was restored while the guard could still re-apply the lock. Success was printed without checking, with no retry. A failed read counted as "not set", so restoring could wipe a real proxy. Fixed. |
| Tracing (ETW) stops others' sessions | **Qualified** | It stopped any existing session named `RecEtw`, REC's own name, and logged it. That could be an old leftover or a second copy still running. Each run now has its own name. |
| `Scan-Displays` error handling | **Qualified** | It had no wrapper. The worse bug was that the display count returned **1** when every source failed. Both fixed. |
| Verdict relies on check names | **Qualified, partly fixed** | Failed checks now count whatever their name (a status guessed from free text has limits). Skipped, Unavailable and Partial rows still depend on names. I did not reverse that, because some of those states are expected and "Compliant" could become unreachable. Example not counted: "V12 Roblox logs (flag names)" when unavailable. |
| Monitoring logs copied too early | **Confirmed**, in narrower form | The guard's in-memory records were copied after a fixed 1.2 s, without checking it had finished. Fixed. |
| No failure report after an unexpected error | **Confirmed** | There was no error handler. One early-stop message also pointed to a report that might not exist. Fixed. |
| Performance overhead | **Not confirmed by measurement** | Nothing could be measured on Windows. See section 4. |

## 2. Other confirmed bugs fixed
- **Verdict:** failed checks and measured two-display breaks could end "Compliant" (reproduced on the original).
- **Verdict:** missing optional Windows records made "Compliant" impossible on a default PC (reproduced on the original).
- **Verdict:** time-limit cutoffs only wrote a note.
- **Guard:** failing to start only wrote a note.
- **Audit policy (staff setting):** restore errors were ignored. A partly applied change might not be restored.
- **Launchers:** read-only mode continued with a launcher present. In the staff setting, removal was not re-checked.
- **Reinstall:** old version folders, a running installer, backup gaps or a failed post-check could pass or go unreported.

Bugs in my own earlier changes, mostly found by independent AI review, are also fixed:
- A delayed process check could go unreported.
- Packaging could still hang on a stuck worker.
- Allowed-program hits were overstated as violations.
- An uncounted display setup could later cause a false violation.
- The tutorial required a phone video for every tier.

**Corrections to what I told you:**
- I said the phone-video rule conflicted between the menu and the set-up list. That was wrong: the script requires it for Tier 3 only.
- I also briefly added a fix for "screens not watched during the match". There is a backup screen check that I had missed, so I removed the fix.

## 3. Usability
- Main prompts, set-up steps, reinstall, launcher and error messages are now in plain English.
- Not every line was rewritten. Report files, finding descriptions and some status lines keep their wording.
- Optional L1, L2 and L3 tutorials (your tiers 1 to 3) appear after you pick a tier, before recording. Each covers requirements, steps, failures and when to continue.
- No rules or tier requirements were changed.

## 4. Performance (none of it measured)
- Heavier background checks wait, and pause between files, while Roblox is open. One slow operation already under way still finishes.
- The display count now skips a WMI and a Windows Forms query when the faster method answers.
- Waiting can make the end of a run longer. A delayed running-process check also makes the result incomplete, so **let setup checks finish before opening Roblox** where possible.
- Match-time monitoring still runs. For example, the guard checks displays every second and windows every 10 seconds. I did not change how often, as that would reduce coverage without evidence of a benefit.

## 5. Possible issues, not changed
- If the display component is missing **and** the backup WMI screen query fails, the guard ignores the error. This comes from reading the code.
- Tracing is on by default (`$global:AllowEtwTrace = $true`), even in read-only mode. It is logged. Decide whether that fits your read-only policy.
- A trace session left by a killed run is no longer cleaned up by the next run.
- If the window is closed or killed, clean-up does not run. In the staff setting, proxy or audit changes can remain.
- No RUN-STOPPED file is written if the player answers NO at the start, or for an error before the main run or after sealing.
- Time limits may make PCs with a lot of history end "Incomplete".
- A running-process check delayed into a match can miss a program that has since closed. It is now flagged.
- Manual reinstall relies on folder creation times and checks only `%LOCALAPPDATA%`. The installer exit code is recorded, but the install check decides the result.
- The last round of fixes made after the final AI review was tested, but not reviewed again.

## 6. Tests
See `TEST_RESULTS.md` for every test, marked executed or static. All 46 deliberate breaks were caught. Windows calls were replaced by stand-ins, and the full script was never run from start to finish. The earlier 174-test suite was not available.

## 7. Real-world tests to run (in this order, on a spare PC)
1. **Windows PowerShell 5.1:** the script loads, and the test suite runs. The suite has only been run on PowerShell 7.
2. **Clean PC, read-only, Tiers 1 to 3:** run start to finish with the tutorials. Check whether it can reach "Compliant" and note every incomplete reason.
3. **Displays:** one screen, two screens, laptop with lid closed, and a screen plugged in mid-match.
4. **Launchers:** Bloxstrap or Fishstrap installed; remove on retry, then cancel.
5. **Reinstall:** success, locked files, cancelled install, old version folder left behind.
6. **Failures:** Ctrl+C, a forced error, and no network. Check for the RUN-STOPPED file.
7. **Staff setting (disposable VM):** with and without an existing proxy. After exit, check `netsh winhttp show proxy` and the audit policy.
8. **Performance:** same match with and without REC, recording frame times (for example with PresentMon), CPU, RAM and disk. Also time the end-of-match wait.
