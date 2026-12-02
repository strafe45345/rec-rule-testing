# Test results

- PowerShell 7.4.6 (Core), Unix 6.18.44.880 (Linux)
- Script SHA-256: `CE4EFDF9A073385FAF558966DCFC754A37DC4E1BC841856FD7FE1B181FFCC167`
- **Executed: 123/123 passed.** The shipped functions were run, with Windows calls replaced by stand-ins.
- **Static: 18/18 passed.** The source or parse tree was inspected, not run.
- **Total: 141/141 passed, 0 failed.**
- **Parse:** 0 errors (PowerShell 7). A syntax check found no PowerShell 7-only operators in the script or the embedded background library. This is static only.
- **Windows PowerShell 5.1: NOT tested.**
- **Not run:** Windows 10/11, real Roblox, installer, launchers, registry, netsh, auditpol, logman, WMI, display hardware, the full script from start to finish, and FPS or performance.
- **Not available:** the earlier 174-test suite and its harness. They were not rerun.

## Break checks
Each fix was undone or weakened in a temporary copy to confirm that a test fails. All 46 were caught: 13 (first round), 13 (second round), 20 (audit round).
Some earlier tests were too weak or the harness replaced the function under test. These were corrected before the final run.

## Old against new (executed)
| Input | Original | Updated |
|---|---|---|
| `Investigation`, `Scan-Integrity`, `Scan-RobloxLogs` or `Scans (END-OF-MATCH)` failed | Compliant | Investigation Incomplete |
| Two displays during the match | Compliant | Rule Violation Confirmed |
| Optional Windows record missing (Sysmon, read/write record file, process-exit log) | Investigation Incomplete | Not counted, and listed in the result. Only when truly absent |

The third row's "Updated" column comes from the tests below.

## Executed
| Result | Area | Test |
|---|---|---|
| Pass | outcome | clean state is Compliant |
| Pass | outcome | failed check 'Investigation' cannot end Compliant |
| Pass | outcome | failed check 'Scans (END-OF-MATCH)' cannot end Compliant |
| Pass | outcome | failed check 'Scan-Startup (END-OF-MATCH)' cannot end Compliant |
| Pass | outcome | failed check 'Scan-Integrity (END-OF-MATCH)' cannot end Compliant |
| Pass | outcome | failed check 'Scan-RobloxLogs (END-OF-MATCH)' cannot end Compliant |
| Pass | outcome | failed check 'Scan-RobloxModules (END-OF-MATCH)' cannot end Compliant |
| Pass | outcome | failed check 'Final outcome report' cannot end Compliant |
| Pass | outcome | failed check 'Some future check name' cannot end Compliant |
| Pass | outcome | a failed health row cannot end Compliant |
| Pass | outcome | a V12 source that COULD NOT RUN cannot end Compliant |
| Pass | outcome | free text that is merely unrecognised in a non-core V12 source is not treated as a crash |
| Pass | outcome | a measured league-rule break is a confirmed violation |
| Pass | outcome | rule wording does not claim cheating |
| Pass | outcome | a known-cheat hash match without a V12 flag is unresolved, not Compliant |
| Pass | outcome | a Defender threat is unresolved, not Compliant and not confirmed |
| Pass | outcome | an uncatalogued low-priority observation does not decide the outcome |
| Pass | outcome | a finding that already has a flag is not counted twice |
| Pass | outcome | Tier 1 outcome states its scope |
| Pass | outcome | outcome file is rewritten when a later step fails, with a banner on flags.txt |
| Pass | workers | a background step that FAILED makes the investigation Incomplete |
| Pass | workers | a sampler sub-check failure is recorded |
| Pass | workers | a finished background step stays Compliant |
| Pass | workers | a background scan stopped on timeout cannot end Compliant |
| Pass | workers | a background check is held while Roblox is open and resumes when it closes |
| Pass | workers | the hold ends when the match ends even if Roblox stays open |
| Pass | workers | a stopping script runs no further background checks |
| Pass | workers | FRun does not start a file check while Roblox is open and the script is stopping |
| Pass | workers | FRun runs the check when Roblox is closed |
| Pass | workers | the live sampler is not held |
| Pass | deferred | a postponed check that ran later no longer leaves the result Incomplete |
| Pass | deferred | a postponed check that FAILED later stays unresolved |
| Pass | deferred | Invoke-DeferredScans end to end clears the postponed entry |
| Pass | deferred | skipping postponed checks stays Incomplete |
| Pass | launcher | removal is verified only with no confirmed launcher and no read errors |
| Pass | launcher | a remaining confirmed launcher is not verified removed |
| Pass | launcher | an incomplete re-check is not verified removed |
| Pass | launcher | a re-check that throws is not verified removed |
| Pass | launcher | an unverified name match does not block removal |
| Pass | launcher | read-only route aborts after three failed re-checks |
| Pass | launcher | read-only route continues once removal is verified on a later attempt |
| Pass | launcher | set-up: an unknown launcher-like folder is not removed and does not stop the run |
| Pass | launcher | set-up (staff setting): launcher still present after deletion stops the run |
| Pass | launcher | set-up (staff setting): verified removal continues and only the confirmed listed name is deleted |
| Pass | launcher | set-up: an incomplete launcher check is recorded and cannot end Compliant |
| Pass | install | a complete, signed, new install verifies |
| Pass | install | an install that was only partly read does not verify |
| Pass | install | an install check that hit the file limit does not verify |
| Pass | install | a partial install check is recorded as a coverage gap |
| Pass | reinstall | manual: success when only new folders exist |
| Pass | reinstall | manual: an old version folder left beside a new one is NOT a clean reinstall |
| Pass | reinstall | manual: stops before any instruction if the old install cannot be examined |
| Pass | reinstall | backup fails if a saved copy cannot be fingerprinted |
| Pass | reinstall | backup fails if there are more flag folders than it can save |
| Pass | reinstall | backup succeeds and fingerprints logs and flag files |
| Pass | reinstall | automatic (stubbed): success when installer ends and verification passes |
| Pass | reinstall | automatic (stubbed): an installer still running is NOT success |
| Pass | reinstall | automatic (stubbed): a check that throws after install returns failure |
| Pass | removal | tiers 2 and 3 run the before-launch steps without any Malwarebytes step |
| Pass | removal | a clean Tier 2 state is Compliant with no antivirus scan requirement |
| Pass | round2 | an allowed-list hit is unresolved for staff, not confirmed and not Compliant |
| Pass | round2 | a display rule break next to an allowed-list hit is still confirmed |
| Pass | round2 | Sysmon not installed does not block Compliant and is listed |
| Pass | round2 | a Sysmon log that cannot be opened still blocks Compliant |
| Pass | round2 | any other Sysmon read error still blocks Compliant |
| Pass | round2 | no read/write record file does not block Compliant |
| Pass | round2 | exit auditing off (log read, nothing in it) does not block Compliant |
| Pass | round2 | exit records that cannot be read still block Compliant |
| Pass | round2 | the optional mark never excuses a Failed row |
| Pass | round2 | a later result for the same source drops the optional mark |
| Pass | round2 | a check cut off by its time limit cannot end Compliant |
| Pass | round2 | a check between files holds while Roblox is open and counts the held time |
| Pass | round2 | the live sampler is never held between files |
| Pass | round2 | held time does not use up a time limit |
| Pass | round2 | a process check held into the match is reported as delayed |
| Pass | round2 | a hold that ends before the match starts is not reported as delayed |
| Pass | round2 | nothing is reported delayed once the match has ended, even with Roblox still open |
| Pass | round2 | a delayed process check cannot end Compliant |
| Pass | round2 | a worker that did not stop is not disposed (dispose would block) |
| Pass | round2 | a worker that stopped is disposed |
| Pass | review | a hold starting before FScanExecHistory still reports the process check as delayed |
| Pass | review | a hold starting before FScanDma still reports the process check as delayed |
| Pass | review | package clean-up leaves a stuck worker without calling anything that blocks |
| Pass | review | an allowed-list hit reads as staff review in the rule results and classification |
| Pass | display | when nothing can count the displays the answer is 0 (unknown), not 1 |
| Pass | display | WMI is not queried when Windows display paths answer |
| Pass | display | an uncountable display set-up does not print confirmed and cannot end Compliant |
| Pass | display | one display still passes the set-up check |
| Pass | display | a failing display scan is recorded and the scan pass carries on |
| Pass | guard | records written while the worker is finishing are included |
| Pass | guard | a worker that never finishes is reported, not waited on or disposed |
| Pass | guard | a guard that had already died cannot end Compliant |
| Pass | proxy | an unreadable setting is never changed |
| Pass | proxy | a lock command that fails is not recorded as a change |
| Pass | proxy | the guard lock is released before the setting is restored |
| Pass | proxy | an existing proxy value is put back exactly |
| Pass | proxy | a failed restore says so, stays pending, and cannot end Compliant; a retry works |
| Pass | proxy | a write that does not take effect is not reported as restored |
| Pass | audit | auditing is put back even when turning it on could not be confirmed |
| Pass | audit | a failed audit restore is reported and stays pending |
| Pass | tracing | only a trace session with this run's own name is started and stopped |
| Pass | stopped | a stopped run writes a report with the error that cannot read as a pass |
| Pass | tutorial | L1 covers requirements, steps, failures and when to continue |
| Pass | tutorial | L1 mentions exactly the steps its tier runs |
| Pass | tutorial | L2 covers requirements, steps, failures and when to continue |
| Pass | tutorial | L2 mentions exactly the steps its tier runs |
| Pass | tutorial | L3 covers requirements, steps, failures and when to continue |
| Pass | tutorial | L3 mentions exactly the steps its tier runs |
| Pass | tutorial | allowed apps differ correctly between L2 and L3 |
| Pass | tutorial | only L2 and L3 mention the upload; no antivirus scan is required |
| Pass | tutorial | NO skips it |
| Pass | tutorial | an unclear answer is asked again |
| Pass | tutorial | YES then Enter walks every page |
| Pass | tutorial | CANCEL leaves the tutorial |
| Pass | tutorial | there is no tutorial for an unknown tier |
| Pass | prompts | 'CANCEL' stops at the launcher step |
| Pass | prompts | 'cancel' stops at the launcher step |
| Pass | prompts | 'n' stops at the launcher step |
| Pass | prompts | 'NO' stops at the launcher step |
| Pass | prompts | the delete confirmation still needs the exact word REINSTALL |
| Pass | review2 | an uncounted display set-up records no pass time, so later monitor events cannot be judged as violations |
| Pass | review2 | the phone video requirement is only in the L3 tutorial |
| Pass | review2 | restoring auditing keeps the records readable for the report |

## Static only
| Result | Area | Test |
|---|---|---|
| Pass | removal | no Malwarebytes function is defined or called |
| Pass | removal | no Malwarebytes download, results folder, prompt or variable remains |
| Pass | removal | the background step list only names functions that exist |
| Pass | removal | an installed Malwarebytes is still recognised as security software, so it is not treated as an unallowed program |
| Pass | parse | the script parses with no errors |
| Pass | parse | the embedded background library parses with no errors |
| Pass | safety | system changes are off by default |
| Pass | safety | the manual reinstall route has no delete, stop-process or program start |
| Pass | compat | no Get-ChildItem combines -LiteralPath with -Include |
| Pass | compat | script is plain ASCII |
| Pass | wiring | the end-of-match wait is extended when checks were held |
| Pass | wiring | the outcome file is refreshed before the manifest is written |
| Pass | round2 | no background time limit counts held time or cuts off silently |
| Pass | stopped | the main run catches errors and writes the stop report after clean-up |
| Pass | tutorial | the tutorial is offered before recording starts and cannot block the run |
| Pass | review2 | an uncounted display set-up leaves the display rule not checked |
| Pass | review2 | run state is reset before a new run starts |
| Pass | review2 | auditing is restored after the guard stops and before sealing |
