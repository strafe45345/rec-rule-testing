# Regression tests for this round of fixes to REC Rule V12.3.3.
# "executed" = the shipped function was loaded from the script and run (Windows calls are replaced by stubs).
# "static"   = the script text or parse tree was inspected; nothing was run.
# Usage: ./tests/Test-RecRules-Fixes.ps1 [-Script path]
param([string]$Script = (Join-Path $PSScriptRoot '..' | Join-Path -ChildPath 'recrules_v12.3.3.ps1'), [string]$ResultPath = '')
$ErrorActionPreference = 'Stop'
$Script = (Resolve-Path -LiteralPath $Script).Path
$source = [System.IO.File]::ReadAllText($Script)
$tok = $null; $perr = $null
$ast = [System.Management.Automation.Language.Parser]::ParseFile($Script, [ref]$tok, [ref]$perr)
$funcAsts = @($ast.FindAll({ $args[0] -is [System.Management.Automation.Language.FunctionDefinitionAst] }, $true))
$libAst = $ast.Find({ $args[0] -is [System.Management.Automation.Language.AssignmentStatementAst] -and $args[0].Left.Extent.Text -eq '$global:ForensicLib' }, $true)
$libText = $libAst.Right.Expression.Value
$libParseErrors = $null
$libTree = [System.Management.Automation.Language.Parser]::ParseInput($libText, [ref]$null, [ref]$libParseErrors)

# load the shipped functions (top level of the script only)
$top = @($ast.EndBlock.Statements | Where-Object { $_ -is [System.Management.Automation.Language.FunctionDefinitionAst] })
foreach ($f in $top) { . ([scriptblock]::Create($f.Extent.Text)) }
foreach ($f in @($libTree.EndBlock.Statements | Where-Object { $_ -is [System.Management.Automation.Language.FunctionDefinitionAst] -and $_.Name -in @('FRun', 'FWaitForRobloxIdle', 'FRobloxIsOpen', 'FYieldToRoblox', 'FBudgetUsed', 'FPartial', 'FSha') })) { . ([scriptblock]::Create($f.Extent.Text)) }
# the script's own constant tables
function Import-Assignment([string]$left) {
    foreach ($a in @($ast.EndBlock.Statements | Where-Object { $_ -is [System.Management.Automation.Language.AssignmentStatementAst] -and $_.Left.Extent.Text -eq $left })) { . ([scriptblock]::Create($a.Extent.Text)) }
}
foreach ($n in '$global:FindingCatalog', '$global:StrongCats', '$global:InconclusiveCats', '$global:InconclusiveRx', '$global:RuleDefs', '$global:GapRx', '$global:States', '$global:RobloxSignerCn', '$global:ThirdPartyLaunchers', '$global:HeavyScanSteps') { Import-Assignment $n }
foreach ($a in @($ast.EndBlock.Statements | Where-Object { $_.Extent.Text -match '^\$global:FindingCatalog\s*(\+=|=)' })) { }
$theme = @{ Accent = 'White'; Header = 'White' }

$script:Results = New-Object System.Collections.ArrayList
function T([string]$Kind, [string]$Group, [string]$Name, [scriptblock]$Body) {
    $ok = $false; $msg = ''
    try { Reset-State; $r = & $Body; $ok = ($r -is [bool] -and $r); if (-not $ok) { $msg = "returned: $r" } } catch { $msg = $_.Exception.Message }
    [void]$script:Results.Add([PSCustomObject]@{ Kind = $Kind; Group = $Group; Name = $Name; Passed = $ok; Message = $msg })
}

$sandbox = Join-Path ([System.IO.Path]::GetTempPath()) ('recfix_' + [guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $sandbox | Out-Null
$savedLocal = $env:LOCALAPPDATA

# ---- Windows-facing calls are stubbed ----
function Write-Host {}
function Add-TL {}
function Add-Note($m) { [void]$global:TestNotes.Add($m) }
function Add-Custody($a, $d) { [void]$global:TestCustody.Add("$a :: $d") }
function Get-PhaseFor { 'BEFORE' }
function Stop-SessionGuard {}
function Show-DisplayAlertIfAny {}
function Open-ViewerTool {}
function Pause-ForCamera {}
function Section {}
function Start-Sleep {}
function Get-ReinstallRecoveryLines { @('recovery') }
function Read-Host { param($p) if ($global:Answers.Count -eq 0) { throw "unexpected prompt: $p" }; $v = $global:Answers.Dequeue(); if ($v -is [scriptblock]) { return (& $v) }; return $v }
function Get-FileSha($p) { (Get-FileHash -LiteralPath $p -Algorithm SHA256).Hash }

function Reset-State {
    $global:TestNotes = New-Object System.Collections.ArrayList
    $global:TestCustody = New-Object System.Collections.ArrayList
    $global:Answers = New-Object System.Collections.Queue
    $global:Findings = New-Object System.Collections.ArrayList; $global:FindingKeys = @{}; $global:FindingSeq = 0; $global:FindingTimeOverride = $null
    $global:Flags = New-Object System.Collections.ArrayList; $global:Meta = @{}
    $global:Collectors = [ordered]@{}; $global:Health = New-Object System.Collections.ArrayList
    $global:ReportData = @{ Sources = @{} }
    $global:DeferredScanSteps = New-Object System.Collections.ArrayList
    $global:RecorderData = @{ RwConflicts = @() }; $global:AbortRun = $false; $global:StrapRemoved = $false; $global:AllowSystemChanges = $false
    $global:FullChecks = $true; $global:SessionStart = (Get-Date).AddMinutes(-10); $global:MatchStart = $null; $global:MatchEnd = $null
    $global:BgJobs = @(); $global:BgLedger = @{ Started = 0; Finished = 0; StoppedOnTimeout = 0; StoppedAtExit = 0; StillRunningAtExit = 0 }
    $global:ForensicCover = New-Object System.Collections.ArrayList
}
function New-Presence($confirmed = @(), $nameOnly = @(), $errors = @()) {
    [PSCustomObject]@{
        Confirmed = @($confirmed | ForEach-Object { [PSCustomObject]@{ Headline = "Prohibited launcher: $_"; Subject = "launcher|$($_.ToLower())" } })
        NameOnly = @($nameOnly | ForEach-Object { [PSCustomObject]@{ Headline = "Unverified: $_"; Subject = "launcher-name|$($_.ToLower())" } })
        Errors = @($errors); Summary = @(@($confirmed) + @($nameOnly))
    }
}
function Outcome { (Get-CurrentFinalOutcome).Outcome }

# ===================== final outcome =====================
T executed outcome 'clean state is Compliant' { (Outcome) -eq 'CLEAN' }
foreach ($n in 'Investigation', 'Scans (END-OF-MATCH)', 'Scan-Startup (END-OF-MATCH)', 'Scan-Integrity (END-OF-MATCH)', 'Scan-RobloxLogs (END-OF-MATCH)', 'Scan-RobloxModules (END-OF-MATCH)', 'Final outcome report', 'Some future check name') {
    T executed outcome "failed check '$n' cannot end Compliant" { Set-Collector $n 'Failed' 'boom'; (Outcome) -eq 'INCOMPLETE' }
}
T executed outcome 'a failed health row cannot end Compliant' { [void]$global:Health.Add([PSCustomObject]@{ Name = 'UDP endpoint listing'; Status = 'FAILED'; Note = 'x' }); (Outcome) -eq 'INCOMPLETE' }
T executed outcome 'a V12 source that COULD NOT RUN cannot end Compliant' { $global:ReportData.Sources['Correlation'] = 'COULD NOT RUN: boom'; (Outcome) -eq 'INCOMPLETE' }
T executed outcome 'free text that is merely unrecognised in a non-core V12 source is not treated as a crash' { $global:ReportData.Sources['Nearby Sharing'] = 'setting A is 1'; (Outcome) -eq 'CLEAN' }
T executed outcome 'a measured league-rule break is a confirmed violation' { Add-Finding 'RULE' 'Display' 'two displays' 'd'; $r = Get-CurrentFinalOutcome; $r.Outcome -eq 'RULE BROKEN' -and $r.RulesOnly }
T executed outcome 'rule wording does not claim cheating' { Add-Finding 'RULE' 'Display' 'two displays' 'd'; (@(Get-FinalOutcomeLines) -join ' ') -match 'not by itself evidence that the player cheated' }
T executed outcome 'a known-cheat hash match without a V12 flag is unresolved, not Compliant' { Add-Finding 'CHECK' 'Software' 'A file matches a staff-supplied known-cheat SHA-256 hash' 'x'; (Outcome) -eq 'SUSPICIOUS' }
T executed outcome 'a Defender threat is unresolved, not Compliant and not confirmed' { Add-Finding 'CHECK' 'Windows Defender' 'Windows Defender detected a threat (event 1116)' 'x'; (Outcome) -eq 'SUSPICIOUS' }
T executed outcome 'an uncatalogued low-priority observation does not decide the outcome' { Add-Finding 'CHECK' 'Set-up' 'Something that looks like a launcher was seen but is not verified (nothing was removed)' 'FooStrap'; (Outcome) -eq 'CLEAN' }
T executed outcome 'a finding that already has a flag is not counted twice' { Add-Finding 'CHECK' 'Software' 'A file matches a staff-supplied known-cheat SHA-256 hash' 'x'; $global:Meta['F-0001'] = 1; @(Get-PlainFindingFlags $global:Findings $global:Meta).Count -eq 0 }
T executed outcome 'Tier 1 outcome states its scope' { $global:FullChecks = $false; (@(Get-FinalOutcomeLines) -join ' ') -match 'Tier 1 does not run' }
T executed outcome 'outcome file is rewritten when a later step fails, with a banner on flags.txt' {
    $w = Join-Path $sandbox 'pkg1'; New-Item -ItemType Directory $w -Force | Out-Null
    Set-Content (Join-Path $w 'FINAL_OUTCOME.txt') @(Get-FinalOutcomeLines); Set-Content (Join-Path $w 'flags.txt') 'old'
    Set-Collector 'Package step: scan health' 'Failed' 'x'; Update-FinalOutcomeFiles $w
    ((Get-Content (Join-Path $w 'FINAL_OUTCOME.txt'))[0] -match 'INCOMPLETE') -and ((Get-Content (Join-Path $w 'flags.txt') -Raw) -match 'OUTCOME CHANGED') }

# ===================== background workers and postponed scans =====================
function New-FakeJob($items, [bool]$done = $true) {
    $bag = New-Object System.Collections.ArrayList; foreach ($i in @($items)) { [void]$bag.Add($i) }
    $ps = [PSCustomObject]@{}; $ps | Add-Member ScriptMethod EndInvoke { param($a) } ; $ps | Add-Member ScriptMethod Dispose {} ; $ps | Add-Member ScriptMethod BeginStop { param($a, $b) }
    $rs = [PSCustomObject]@{}; $rs | Add-Member ScriptMethod Close {}; $rs | Add-Member ScriptMethod Dispose {}
    [PSCustomObject]@{ Name = 'artifacts'; PS = $ps; RS = $rs; Async = [PSCustomObject]@{ IsCompleted = $done }; Bag = $bag; Next = 0; Done = $false }
}
T executed workers 'a background step that FAILED makes the investigation Incomplete' { $global:BgJobs = @(New-FakeJob @([PSCustomObject]@{ Kind = 'COVER'; Title = 'ScanDrivers: FAILED after 1.0 s - boom' })); Merge-ForensicResults; (Outcome) -eq 'INCOMPLETE' }
T executed workers 'a sampler sub-check failure is recorded' { $global:BgJobs = @(New-FakeJob @([PSCustomObject]@{ Kind = 'COVER'; Title = 'FScanImports failed: boom' })); Merge-ForensicResults; (Outcome) -eq 'INCOMPLETE' }
T executed workers 'a finished background step stays Compliant' { $global:BgJobs = @(New-FakeJob @([PSCustomObject]@{ Kind = 'COVER'; Title = 'ScanDrivers: finished in 1.0 s' })); Merge-ForensicResults; (Outcome) -eq 'CLEAN' }
T executed workers 'a background scan stopped on timeout cannot end Compliant' { function Stop-BackgroundJob {}; $global:BgJobs = @(New-FakeJob @() $false); Merge-ForensicResults -Wait -TimeoutSec 0; (Outcome) -eq 'INCOMPLETE' }
function New-Sync($stop = $false, $hard = $false) { [hashtable]::Synchronized(@{ Stop = $stop; Hard = $hard }) }
T executed workers 'a background check is held while Roblox is open and resumes when it closes' {
    $global:FCtx = @{ Sync = (New-Sync) }; $global:Polls = 0
    function FRobloxIsOpen { $global:Polls++; return ($global:Polls -lt 4) }; function FNote {}
    $r = FWaitForRobloxIdle; $r -and $global:Polls -eq 4 -and $global:FCtx.Sync.Held }
T executed workers 'the hold ends when the match ends even if Roblox stays open' { $global:FCtx = @{ Sync = (New-Sync $true) }; function FRobloxIsOpen { $true }; FWaitForRobloxIdle }
T executed workers 'a stopping script runs no further background checks' { $global:FCtx = @{ Sync = (New-Sync $false $true) }; function FRobloxIsOpen { $true }; -not (FWaitForRobloxIdle) }
T executed workers 'FRun does not start a file check while Roblox is open and the script is stopping' {
    $global:FCtx = @{ Sync = (New-Sync $false $true) }; $global:Ran = 0
    function FRobloxIsOpen { $true }; function FAdd {}; function FScanRobloxInstall { $global:Ran++ }
    FRun 'roblox'; $global:Ran -eq 0 }
T executed workers 'FRun runs the check when Roblox is closed' {
    $global:FCtx = @{ Sync = (New-Sync) }; $global:Ran = 0
    function FRobloxIsOpen { $false }; function FAdd {}; function FScanRobloxInstall { $global:Ran++ }
    FRun 'roblox'; $global:Ran -eq 1 }
T executed workers 'the live sampler is not held' {
    $global:FCtx = @{ Sync = (New-Sync) }; $global:Ran = 0
    function FRobloxIsOpen { $true }; function FAdd {}; function FRunSampler { $global:Ran++ }
    FRun 'sampler'; $global:Ran -eq 1 }
T executed deferred 'a postponed check that ran later no longer leaves the result Incomplete' {
    Set-Collector 'Scan-RobloxMemory (END-OF-MATCH)' 'Skipped' 'postponed: Roblox was open'
    Set-Collector 'Scan-RobloxMemory (postponed)' 'Completed' ''; Resolve-PostponedCollector 'Scan-RobloxMemory'; (Outcome) -eq 'CLEAN' }
T executed deferred 'a postponed check that FAILED later stays unresolved' {
    Set-Collector 'Scan-Tamper (END-OF-MATCH)' 'Skipped' 'postponed: Roblox was open'
    Set-Collector 'Scan-Tamper (postponed)' 'Failed' 'x'; Resolve-PostponedCollector 'Scan-Tamper'
    $global:Collectors['Scan-Tamper (END-OF-MATCH)'].State -eq 'Skipped' -and (Outcome) -eq 'INCOMPLETE' }
T executed deferred 'Invoke-DeferredScans end to end clears the postponed entry' {
    function Test-RobloxRunning { $false }; function Measure-Step($n, $b) { & $b; Set-Collector $n 'Completed' '' }; function Scan-Startup($l) {}
    Set-Collector 'Scan-Startup (END-OF-MATCH)' 'Skipped' 'postponed: Roblox was open'; [void]$global:DeferredScanSteps.Add('Scan-Startup')
    Invoke-DeferredScans; (Outcome) -eq 'CLEAN' }
T executed deferred 'skipping postponed checks stays Incomplete' {
    function Test-RobloxRunning { $true }
    Set-Collector 'Scan-Startup (END-OF-MATCH)' 'Skipped' 'postponed: Roblox was open'; [void]$global:DeferredScanSteps.Add('Scan-Startup'); $global:Answers.Enqueue('SKIP')
    Invoke-DeferredScans; (Outcome) -eq 'INCOMPLETE' }

# ===================== launcher policy =====================
T executed launcher 'removal is verified only with no confirmed launcher and no read errors' { function Get-LauncherPresence { New-Presence }; (Test-LauncherRemoval).Verified }
T executed launcher 'a remaining confirmed launcher is not verified removed' { function Get-LauncherPresence { New-Presence 'Fishstrap' }; -not (Test-LauncherRemoval).Verified }
T executed launcher 'an incomplete re-check is not verified removed' { function Get-LauncherPresence { New-Presence @() @() 'process list unavailable' }; -not (Test-LauncherRemoval).Verified }
T executed launcher 'a re-check that throws is not verified removed' { function Get-LauncherPresence { throw 'x' }; -not (Test-LauncherRemoval).Verified }
T executed launcher 'an unverified name match does not block removal' { function Get-LauncherPresence { New-Presence @() 'FooStrap' }; (Test-LauncherRemoval).Verified }
T executed launcher 'read-only route aborts after three failed re-checks' {
    function Get-LauncherPresence { New-Presence 'Bloxstrap' }; 1..3 | ForEach-Object { $global:Answers.Enqueue('') }
    (Invoke-StrapManualRemoval @('Bloxstrap') @('x')) -eq 'abort' -and -not $global:StrapRemoved }
T executed launcher 'read-only route continues once removal is verified on a later attempt' {
    $global:P = 0; function Get-LauncherPresence { $global:P++; if ($global:P -lt 2) { New-Presence 'Bloxstrap' } else { New-Presence } }
    $global:Answers.Enqueue(''); $global:Answers.Enqueue('')
    (Invoke-StrapManualRemoval @('Bloxstrap') @('x')) -eq 'continue' -and $global:StrapRemoved }
# set-up step with everything around the launcher logic stubbed
function Use-SetupStubs {
    Set-Item function:script:Start-Process {}; Set-Item function:script:Assert-SingleDisplay {}; Set-Item function:script:Test-SecurityRules {}; Set-Item function:script:Get-SystemStateLines { @() }
    $script:tier = '2'
}
T executed launcher 'set-up: an unknown launcher-like folder is not removed and does not stop the run' {
    Use-SetupStubs; function Get-LauncherPresence { New-Presence @() 'FooStrap' }; function Remove-RobloxStrap { throw 'must not delete' }; function Invoke-StrapManualRemoval { throw 'must not ask for removal' }
    $global:Answers.Enqueue('Y'); Invoke-Prerequisites; -not $global:AbortRun }
T executed launcher 'set-up (staff setting): launcher still present after deletion stops the run' {
    Use-SetupStubs; $global:AllowSystemChanges = $true; function Get-LauncherPresence { New-Presence 'Fishstrap' }; function Remove-RobloxStrap { $true }; function Request-SystemChange { $true }
    $global:Answers.Enqueue('Y'); Invoke-Prerequisites; $global:AbortRun -and -not $global:StrapRemoved }
T executed launcher 'set-up (staff setting): verified removal continues and only the confirmed listed name is deleted' {
    Use-SetupStubs; $global:AllowSystemChanges = $true; $global:P = 0; $global:Deleted = @()
    function Get-LauncherPresence { $global:P++; if ($global:P -eq 1) { New-Presence 'Fishstrap' 'Voidstrap' } else { New-Presence @() 'Voidstrap' } }
    function Remove-RobloxStrap($n) { $global:Deleted = @($n); $true }; function Request-SystemChange { $true }
    $global:Answers.Enqueue('Y'); $global:Answers.Enqueue('Y'); Invoke-Prerequisites
    -not $global:AbortRun -and $global:StrapRemoved -and ($global:Deleted -join ',') -eq 'Fishstrap' }
T executed launcher 'set-up: an incomplete launcher check is recorded and cannot end Compliant' {
    Use-SetupStubs; function Get-LauncherPresence { New-Presence @() @() 'process list unavailable' }; $global:Answers.Enqueue('Y'); Invoke-Prerequisites; (Outcome) -eq 'INCOMPLETE' }

# ===================== install check and reinstall =====================
function New-Assessment($errors = @(), $capped = $false) {
    $player = 'C:\x\RobloxPlayerBeta.exe'
    [PSCustomObject]@{ Status = 'Supported'; Findings = @(); Facts = [PSCustomObject]@{ Roots = @('C:\x'); Errors = @($errors); FilesCapped = $capped
        VersionDirs = @([PSCustomObject]@{ Name = 'version-new'; HasPlayer = $true; PlayerPath = $player; Created = (Get-Date) })
        Files = @([PSCustomObject]@{ Path = $player; SigStatus = 'Valid'; SigCn = 'Roblox Corporation' }) } }
}
T executed install 'a complete, signed, new install verifies' { (Get-InstallVerification (New-Assessment) $global:SessionStart).Ok }
T executed install 'an install that was only partly read does not verify' { -not (Get-InstallVerification (New-Assessment 'parts could not be listed') $global:SessionStart).Ok }
T executed install 'an install check that hit the file limit does not verify' { -not (Get-InstallVerification (New-Assessment @() $true) $global:SessionStart).Ok }
T executed install 'a partial install check is recorded as a coverage gap' {
    function Get-RobloxInstallAssessment { New-Assessment @() $true }; [void](Invoke-InstallCheck 'end of match'); (Outcome) -eq 'INCOMPLETE' }
function Use-ReinstallSandbox([string[]]$old = @(), [string[]]$new = @('version-new')) {
    $env:LOCALAPPDATA = Join-Path $sandbox ([guid]::NewGuid().ToString('N'))
    $v = Join-Path $env:LOCALAPPDATA 'Roblox' | Join-Path -ChildPath 'Versions'; New-Item -ItemType Directory -Path $v -Force | Out-Null
    foreach ($n in $old) { New-Item -ItemType Directory -Path (Join-Path $v $n) | Out-Null }
    if ($old.Count) { [System.Threading.Thread]::Sleep(1100) }
    $global:SessionStart = Get-Date
    if ($old.Count) { [System.Threading.Thread]::Sleep(1100) } else { $global:SessionStart = (Get-Date).AddMinutes(-1) }
    foreach ($n in $new) { New-Item -ItemType Directory -Path (Join-Path $v $n) | Out-Null }
    return $v
}
# Linux does not keep a creation time, so folder times are supplied by a stub in the two-folder cases
function Use-DirTimes {
    function script:Get-ChildItem {
        [CmdletBinding()] param([string]$LiteralPath, [switch]$Directory, [switch]$Recurse, [switch]$File, [string]$Filter)
        $items = @(Microsoft.PowerShell.Management\Get-ChildItem @PSBoundParameters)
        foreach ($i in $items) { if ($i.Name -like 'version-*') { [PSCustomObject]@{ Name = $i.Name; FullName = $i.FullName; CreationTime = $(if ($i.Name -like '*old*') { $global:SessionStart.AddDays(-3) } else { $global:SessionStart.AddSeconds(30) }) } } else { $i } }
    }
}
function Use-ReinstallStubs {
    Set-Item function:script:Invoke-InstallCheck { New-Assessment }; Set-Item function:script:Show-InstallVerification {}; Set-Item function:script:Register-InstallVerification {}
    Set-Item function:script:Get-AcFolder { $d = Join-Path $sandbox 'ac'; New-Item -ItemType Directory $d -Force | Out-Null; $d }
}
$origInstallCheck = ${function:Invoke-InstallCheck}; $origShow = ${function:Show-InstallVerification}; $origReg = ${function:Register-InstallVerification}
T executed reinstall 'manual: success when only new folders exist' { Use-ReinstallStubs; [void](Use-ReinstallSandbox); Use-DirTimes; try { $global:Answers.Enqueue(''); (Invoke-RobloxManualReinstall) -eq $true } finally { Remove-Item function:script:Get-ChildItem } }
T executed reinstall 'manual: an old version folder left beside a new one is NOT a clean reinstall' { Use-ReinstallStubs; [void](Use-ReinstallSandbox @() @('version-old', 'version-new')); Use-DirTimes; try { $global:Answers.Enqueue(''); (Invoke-RobloxManualReinstall) -eq $false } finally { Remove-Item function:script:Get-ChildItem } }
T executed reinstall 'manual: stops before any instruction if the old install cannot be examined' {
    Use-ReinstallStubs; [void](Use-ReinstallSandbox); function Invoke-InstallCheck { throw 'cannot read' }; (Invoke-RobloxManualReinstall) -eq $false }
T executed reinstall 'backup fails if a saved copy cannot be fingerprinted' {
    [void](Use-ReinstallSandbox); $r = Join-Path $env:LOCALAPPDATA 'Roblox'; New-Item -ItemType Directory (Join-Path $r 'logs') | Out-Null; Set-Content (Join-Path $r 'logs/a.log') 'x'
    function Get-FileSha($p) { if ($p -like '*manifest.json') { 'A' * 64 } else { 'not readable' } }; -not (Save-RobloxEvidenceBeforeReinstall -DestinationRoot (Join-Path $sandbox 'b1') -Assessment (New-Assessment) -RobloxRoot $r).Ok }
T executed reinstall 'backup fails if there are more flag folders than it can save' {
    [void](Use-ReinstallSandbox); $r = Join-Path $env:LOCALAPPDATA 'Roblox'; 1..11 | ForEach-Object { New-Item -ItemType Directory (Join-Path $r "Versions/v$_/ClientSettings") -Force | Out-Null }
    -not (Save-RobloxEvidenceBeforeReinstall -DestinationRoot (Join-Path $sandbox 'b2') -Assessment (New-Assessment) -RobloxRoot $r).Ok }
T executed reinstall 'backup succeeds and fingerprints logs and flag files' {
    [void](Use-ReinstallSandbox); $r = Join-Path $env:LOCALAPPDATA 'Roblox'; New-Item -ItemType Directory (Join-Path $r 'logs') | Out-Null; Set-Content (Join-Path $r 'logs/a.log') 'x'
    New-Item -ItemType Directory (Join-Path $r 'Versions/version-new/ClientSettings') | Out-Null; Set-Content (Join-Path $r 'Versions/version-new/ClientSettings/ClientAppSettings.json') '{}'
    $s = Save-RobloxEvidenceBeforeReinstall -DestinationRoot (Join-Path $sandbox 'b3') -Assessment (New-Assessment) -RobloxRoot $r; $s.Ok -and @($s.Files).Count -eq 2 }
function Use-StaffStubs($waitResult) {
    Use-ReinstallStubs; $global:AllowSystemChanges = $true; $global:WaitResult = $waitResult
    Set-Item function:script:Get-ReinstallExplanation { @() }; Set-Item function:script:Confirm-TypedAction { $true }; Set-Item function:script:Request-SystemChange { $true }
    Set-Item function:script:Get-Process {}; Set-Item function:script:Remove-FolderSafely { [PSCustomObject]@{ Ok = $true; Why = '' } }
    Set-Item function:script:Wait-RobloxInstalled { [bool]$global:WaitResult }
    Set-Item function:script:Test-DownloadedRobloxInstaller { [PSCustomObject]@{ Found = $false; Ok = $false; Path = ''; Why = 'stub' } }
    Set-Item function:script:Start-Process { }
    Set-Item function:script:Start-Sleep { }
}
function Remove-StaffStubs { foreach ($f in 'Confirm-TypedAction', 'Get-Process', 'Remove-FolderSafely', 'Wait-RobloxInstalled', 'Test-DownloadedRobloxInstaller', 'Start-Process', 'Start-Sleep') { Remove-Item "function:script:$f" -ErrorAction SilentlyContinue } }
$orig = @{}; foreach ($f in 'Confirm-TypedAction', 'Remove-FolderSafely', 'Wait-RobloxInstalled', 'Test-DownloadedRobloxInstaller') { $orig[$f] = (Get-Item "function:$f").ScriptBlock }
T executed reinstall 'automatic (stubbed): success when the install finishes and verification passes' { Use-StaffStubs $true; [void](Use-ReinstallSandbox); try { (Invoke-RobloxReinstall) -eq $true } finally { Remove-StaffStubs } }
T executed reinstall 'automatic (stubbed): an install that never finishes is NOT success, and STOP ends the run' { Use-StaffStubs $false; [void](Use-ReinstallSandbox); $global:Answers.Enqueue('STOP'); try { (Invoke-RobloxReinstall) -eq $false } finally { Remove-StaffStubs } }
T executed reinstall 'automatic (stubbed): a check that throws after install returns failure' {
    Use-StaffStubs $true; [void](Use-ReinstallSandbox); $global:C = 0; function Invoke-InstallCheck { $global:C++; if ($global:C -gt 1) { throw 'x' }; New-Assessment }
    $global:Answers.Enqueue('STOP'); try { (Invoke-RobloxReinstall) -eq $false } finally { Remove-StaffStubs } }
T executed reinstall 'automatic (stubbed): a second try can succeed after a first install that never finished' {
    Use-StaffStubs $false; [void](Use-ReinstallSandbox); $global:Tries = 0; function Wait-RobloxInstalled { $global:Tries++; ($global:Tries -ge 2) }; $global:Answers.Enqueue('')
    try { (Invoke-RobloxReinstall) -eq $true } finally { Remove-StaffStubs } }
T executed reinstall 'the old FPS limit is read from the Roblox settings file' {
    $f = Join-Path $sandbox 'gbs.xml'; Set-Content $f '<roblox><int name="FramerateCap">360</int></roblox>'; (Get-RobloxFpsCapFromFile $f) -eq 360 -and $null -eq (Get-RobloxFpsCapFromFile (Join-Path $sandbox 'nope.xml')) }
T executed reinstall 'install is ready only when the game program exists' {
    $r = Join-Path $sandbox 'rbxready'; New-Item -ItemType Directory (Join-Path $r 'Versions/version-a') -Force | Out-Null
    $empty = -not (Test-RobloxInstallReady -Root $r); Set-Content (Join-Path $r 'Versions/version-a/RobloxPlayerBeta.exe') 'x'; $empty -and (Test-RobloxInstallReady -Root $r) }
T executed reinstall 'waiting needs 3 ready checks in a row' {
    $global:N = 0; $seq = @($false, $true, $true, $false, $true, $true, $true)
    $ok = Wait-RobloxInstalled -TimeoutSeconds 60 -Ready { $v = $seq[[Math]::Min($global:N, $seq.Count - 1)]; $global:N++; $v } -Pause { param($s) }
    $ok -and $global:N -eq 7 }
T executed reinstall 'waiting gives up at the time limit' { -not (Wait-RobloxInstalled -TimeoutSeconds 9 -Ready { $false } -Pause { param($s) }) }
Set-Item function:script:Invoke-InstallCheck $origInstallCheck; Set-Item function:script:Show-InstallVerification $origShow; Set-Item function:script:Register-InstallVerification $origReg
foreach ($f in $orig.Keys) { Set-Item "function:script:$f" $orig[$f] }

# ===================== Malwarebytes removed =====================
T executed removal 'tiers 2 and 3 run the before-launch steps without any Malwarebytes step' {
    $all = $true
    foreach ($t in '2', '3') {
        $script:tier = $t; $global:Called = @()
        foreach ($f in $funcAsts | Where-Object { $_.Name -like 'Step-*' }) { Set-Item "function:local:$($f.Name)" ([scriptblock]::Create("`$global:Called += '$($f.Name)'")) }
        Invoke-BeforeLaunching
        if (@($global:Called | Where-Object { $_ -match '(?i)malware' }).Count -or $global:Called -notcontains 'Step-UAC') { $all = $false }
    }
    $all }
T executed removal 'a clean Tier 2 state is Compliant with no antivirus scan requirement' { $global:FullChecks = $true; (Outcome) -eq 'CLEAN' }
T static removal 'no Malwarebytes function is defined or called' {
    $cmds = @(@($ast, $libTree) | ForEach-Object { $_.FindAll({ $args[0] -is [System.Management.Automation.Language.CommandAst] }, $true) } | ForEach-Object { $_.GetCommandName() })
    @(@($funcAsts.Name) + $cmds | Where-Object { $_ -match '(?i)malware|mbam' }).Count -eq 0 }
T static removal 'no Malwarebytes download, results folder, prompt or variable remains' {
    $source -notmatch '(?i)mbamupdates|MBSetup|MBAMService\\ScanResults|\$(global:)?Malwarebytes|FScanMalwarebytes|Dashboard > Scanner' }
T static removal 'the background step list only names functions that exist' {
    $defined = @($libTree.FindAll({ $args[0] -is [System.Management.Automation.Language.FunctionDefinitionAst] }, $true) | ForEach-Object { $_.Name })
    $listed = @([regex]::Matches((($libTree.EndBlock.Statements | Where-Object { $_.Name -eq 'FRun' }).Extent.Text), "'(FScan\w+)'") | ForEach-Object { $_.Groups[1].Value })
    $listed.Count -gt 5 -and @($listed | Where-Object { $defined -notcontains $_ }).Count -eq 0 }
T static removal 'an installed Malwarebytes is still recognised as security software, so it is not treated as an unallowed program' {
    $source -match "Class = 'Malwarebytes'; Spare = \`$true" -and $source -match "\`$allowedClasses = @\([^)]*'Malwarebytes'" }

# ===================== static =====================
T static parse 'the script parses with no errors' { @($perr).Count -eq 0 }
T static parse 'the embedded background library parses with no errors' { @($libParseErrors).Count -eq 0 }
T static safety 'system changes are on, as the owner chose' { $source -match '(?m)^\$global:AllowSystemChanges\s*=\s*\$true' }
T static safety 'the manual reinstall route has no delete, stop-process or program start' {
    $f = ($funcAsts | Where-Object Name -eq 'Invoke-RobloxManualReinstall').Extent.Text; $f -notmatch '(?i)\b(Remove-Item|Remove-FolderSafely|Stop-Process|Start-Process)\b' }
T static compat 'no Get-ChildItem combines -LiteralPath with -Include' {
    @(@($source, $libText) | ForEach-Object { [regex]::Matches($_, '(?i)Get-ChildItem[^|\r\n]*-LiteralPath[^|\r\n]*-Include') }).Count -eq 0 }
T static compat 'script is plain ASCII' { @([System.IO.File]::ReadAllBytes($Script) | Where-Object { $_ -gt 127 }).Count -eq 0 }
T static wiring 'the end-of-match wait is extended when checks were held' { $source -match 'Merge-ForensicResults -Wait -TimeoutSec \$bgWait' }
T static wiring 'the outcome file is refreshed before the manifest is written' { $s = ($funcAsts | Where-Object Name -eq 'Save-FinalPackage').Extent.Text; $s.IndexOf('Update-FinalOutcomeFiles') -gt 0 -and $s.IndexOf('Update-FinalOutcomeFiles') -lt $s.IndexOf('Write-Manifest') }

# ===================== second round: remaining issues =====================
T executed round2 'an allowed-list hit is unresolved for staff, not confirmed and not Compliant' { Add-Finding 'RULE' 'AllowedPrograms' 'a program outside the list' 'd'; (Outcome) -eq 'SUSPICIOUS' }
T executed round2 'a display rule break next to an allowed-list hit is still confirmed' { Add-Finding 'RULE' 'AllowedPrograms' 'p' 'd'; Add-Finding 'RULE' 'Display' 'two displays' 'd2'; $r = Get-CurrentFinalOutcome; $r.Outcome -eq 'RULE BROKEN' -and $r.Confirmed.Count -eq 1 }
T executed round2 'Sysmon not installed does not block Compliant and is listed' {
    $global:EvidenceData = @{}; function Get-WinEvent { throw 'There is not an event log on the localhost computer that matches "Microsoft-Windows-Sysmon/Operational".' }
    Get-AccessEvents; (Outcome) -eq 'CLEAN' -and ((@(Get-FinalOutcomeLines) -join ' ') -match 'Not on this PC.*Sysmon') }
T executed round2 'a Sysmon log that cannot be opened still blocks Compliant' {
    $global:EvidenceData = @{}; function Get-WinEvent { throw 'Access is denied.' }
    Get-AccessEvents; (Outcome) -eq 'INCOMPLETE' }
T executed round2 'any other Sysmon read error still blocks Compliant' {
    $global:EvidenceData = @{}; function Get-WinEvent { throw 'The RPC server is unavailable.' }
    Get-AccessEvents; (Outcome) -eq 'INCOMPLETE' }
T executed round2 'no read/write record file does not block Compliant' {
    $global:EvidenceData = @{}; $global:RwCollectorName = 'Process memory read/write observations (operation-level records)'
    [void](Get-ReadWriteObservations @((Join-Path $sandbox 'none.json'))); (Outcome) -eq 'CLEAN' }
function Invoke-ExitRead($stat) {
    $global:ProcRegistry = @{}; $global:GuardLog = @(); $global:LogStatus = @{ 'Security|4689' = $stat }
    function Get-Parsed { @() }; try { Complete-ProcessRelationships | Out-Null } catch {}
    @($global:Health | Where-Object Name -eq 'Process exit events (Security 4689)').Count
}
T executed round2 'exit auditing off (log read, nothing in it) does not block Compliant' { (Invoke-ExitRead 'readable, no matching events in the last 2 day(s)') -eq 1 -and (Outcome) -eq 'CLEAN' }
T executed round2 'exit records that cannot be read still block Compliant' { (Invoke-ExitRead 'could not be read: access denied') -eq 1 -and (Outcome) -eq 'INCOMPLETE' }
T executed round2 'the optional mark never excuses a Failed row' { Set-Collector 'Process-access events (Sysmon event 10, optional)' 'Failed' 'x'; Set-OptionalAbsent 'Process-access events (Sysmon event 10, optional)'; (Outcome) -eq 'INCOMPLETE' }
T executed round2 'a later result for the same source drops the optional mark' { $n = 'Process-access events (Sysmon event 10, optional)'; Set-Collector $n 'Unavailable' 'x'; Set-OptionalAbsent $n; Set-Collector $n 'Unavailable' 'access denied'; (Outcome) -eq 'INCOMPLETE' }
T executed round2 'a check cut off by its time limit cannot end Compliant' {
    $global:BgJobs = @(New-FakeJob @([PSCustomObject]@{ Kind = 'COVER'; Title = 'time limit reached: Browser-history sweep stopped after 120 seconds.' })); Merge-ForensicResults; (Outcome) -eq 'INCOMPLETE' }
T executed round2 'a check between files holds while Roblox is open and counts the held time' {
    $global:FHoldForRoblox = $true; $global:FYieldChecked = $null; $global:FHeldSeconds = 0.0; $global:FCtx = @{ Sync = (New-Sync) }; $global:Polls = 0
    function FRobloxIsOpen { $global:Polls++; return ($global:Polls -lt 4) }; function FNote {}; function Start-Sleep { [System.Threading.Thread]::Sleep(30) }
    FYieldToRoblox; $r = $global:Polls -eq 4 -and $global:FHeldSeconds -gt 0; $global:FHoldForRoblox = $false; $r }
T executed round2 'the live sampler is never held between files' { $global:FHoldForRoblox = $false; $global:Polls = 0; function FRobloxIsOpen { $global:Polls++; $true }; FYieldToRoblox; $global:Polls -eq 0 }
T executed round2 'held time does not use up a time limit' { $global:FHeldSeconds = 500.0; (FBudgetUsed ((Get-Date).AddSeconds(-510)) 0.0) -lt 15 }
function Invoke-FakeRun([bool]$robloxAtStart, $matchStart, [bool]$stop = $false) {
    $global:FCtx = @{ Sync = [hashtable]::Synchronized(@{ Stop = $stop; Hard = $false; MatchStart = $matchStart }); ExtraVuln = @() }
    $global:Added = New-Object System.Collections.ArrayList; $global:Open = $robloxAtStart
    function FAdd($k, $a, $t) { [void]$global:Added.Add([string]$t) }; function FNote {}
    function FRobloxIsOpen { $global:Open }; function Start-Sleep { [System.Threading.Thread]::Sleep(20); $global:Open = $false }
    foreach ($n in 'FScanPosture', 'FScanDefender', 'FScanExecHistory', 'FScanKnownHashes', 'FScanDrivers', 'FScanPersistence', 'FScanCerts', 'FScanDma', 'FScanProcessMemory', 'FScanVisualAssist') { Set-Item "function:$n" {} }
    FRun 'artifacts'; $global:FHoldForRoblox = $false
    return @($global:Added)
}
T executed round2 'a process check held into the match is reported as delayed' {
    # held only just before the process-memory step
    $global:FCtx = $null; $global:Calls = 0
    $global:Sync2 = [hashtable]::Synchronized(@{ Stop = $false; Hard = $false; MatchStart = (Get-Date) }); $global:FCtx = @{ Sync = $global:Sync2; ExtraVuln = @() }
    $global:Added = New-Object System.Collections.ArrayList; $global:Open = $false
    function FAdd($k, $a, $t) { [void]$global:Added.Add([string]$t) }; function FNote {}
    function FRobloxIsOpen { $global:Open }; function Start-Sleep { [System.Threading.Thread]::Sleep(20); $global:Open = $false }
    foreach ($n in 'FScanPosture', 'FScanDefender', 'FScanExecHistory', 'FScanKnownHashes', 'FScanDrivers', 'FScanPersistence', 'FScanCerts', 'FScanProcessMemory', 'FScanVisualAssist') { Set-Item "function:$n" {} }
    Set-Item function:FScanDma { $global:Open = $true }
    FRun 'artifacts'; $global:FHoldForRoblox = $false
    @($global:Added | Where-Object { $_ -like 'delayed into the match: ScanProcessMemory*' }).Count -eq 1 -and @($global:Added | Where-Object { $_ -like 'delayed*' }).Count -eq 1 }
T executed round2 'a hold that ends before the match starts is not reported as delayed' { @(Invoke-FakeRun $true $null | Where-Object { $_ -like 'delayed*' }).Count -eq 0 }
T executed round2 'nothing is reported delayed once the match has ended, even with Roblox still open' { @(Invoke-FakeRun $true (Get-Date) $true | Where-Object { $_ -like 'delayed*' }).Count -eq 0 }
T executed round2 'a delayed process check cannot end Compliant' {
    $global:BgJobs = @(New-FakeJob @([PSCustomObject]@{ Kind = 'COVER'; Title = 'delayed into the match: ScanProcessMemory waited for Roblox, so a program that closed in the meantime was not examined' })); Merge-ForensicResults; (Outcome) -eq 'INCOMPLETE' }
function New-StuckJob([bool]$done) {
    $j = New-FakeJob @() $done; $global:Disposed = 0
    $j.PS | Add-Member ScriptMethod Dispose { $global:Disposed++ } -Force; $j.RS | Add-Member ScriptMethod Close { $global:Disposed++ } -Force; $j }
T executed round2 'a worker that did not stop is not disposed (dispose would block)' { Stop-BackgroundJob (New-StuckJob $false); $global:Disposed -eq 0 }
T executed round2 'a worker that stopped is disposed' { Stop-BackgroundJob (New-StuckJob $true); $global:Disposed -eq 2 }
T static round2 'no background time limit counts held time or cuts off silently' { $libText -notmatch '\(\(Get-Date\) - \$t\d?\w*\)\.TotalSeconds -gt \d+\) \{ (FNote|break)' }

# ===================== found by the independent review =====================
foreach ($heldAt in 'FScanExecHistory', 'FScanDma') {
    T executed review ("a hold starting before $heldAt still reports the process check as delayed") {
        $global:FCtx = @{ Sync = [hashtable]::Synchronized(@{ Stop = $false; Hard = $false; MatchStart = (Get-Date) }); ExtraVuln = @(); ScanMode = 'Standard' }
        $global:Added = New-Object System.Collections.ArrayList; $global:Open = $false
        function FAdd($k, $a, $t) { [void]$global:Added.Add([string]$t) }; function FNote {}
        function FRobloxIsOpen { $global:Open }; function Start-Sleep { [System.Threading.Thread]::Sleep(20); $global:Open = $false }
        foreach ($n in 'FScanPosture', 'FScanDefender', 'FScanExecHistory', 'FScanKnownHashes', 'FScanDrivers', 'FScanPersistence', 'FScanCerts', 'FScanDma', 'FScanProcessMemory', 'FScanVisualAssist') { Set-Item "function:$n" {} }
        Set-Item "function:$heldAt" { $global:Open = $true }
        FRun 'artifacts'; $global:FHoldForRoblox = $false
        $d = @($global:Added | Where-Object { $_ -like 'delayed*' })
        $d.Count -eq 1 -and $d[0] -like 'delayed into the match: ScanProcessMemory*' }
}
T executed review 'package clean-up leaves a stuck worker without calling anything that blocks' {
    $j = New-StuckJob $false; $j.PS | Add-Member ScriptMethod Stop { $global:Disposed += 100 } -Force; $global:BgJobs = @($j); $global:GuardPS = $null; $global:GuardRS = $null
    $n = Close-Leftovers; $n -eq 1 -and $global:Disposed -eq 0 -and @($global:BgJobs).Count -eq 0 }
T executed review 'an allowed-list hit reads as staff review in the rule results and classification' {
    $global:RuleChecked = @{}; Add-Finding 'RULE' 'AllowedPrograms' 'p' 'd'; Add-Finding 'RULE' 'Display' 'two' 'd2'
    $rr = @(Get-RuleResults); $f = $global:Findings[0]; $i = Get-FindingInfo $f
    ($rr | Where-Object Id -eq 'AllowedPrograms').Result -eq 'REVIEW' -and ($rr | Where-Object Id -eq 'Display').Result -eq 'FAIL' -and (Get-Classification $f $i) -eq 'Investigative lead' -and $i.Look -match 'Staff decide' }

# ===================== audit round: verified bugs =====================
# earlier sections replace these two with empty stand-ins, so the shipped versions are loaded again
foreach ($f in @($top | Where-Object { $_.Name -in 'Stop-SessionGuard', 'Assert-SingleDisplay' })) { . ([scriptblock]::Create($f.Extent.Text)) }
function Use-NoDisplaySources { $global:NativeOk = $false; function global:Add-Type {}; function global:Get-CimInstance { throw 'WMI unavailable' } }
function Clear-GlobalStubs { foreach ($n in 'Add-Type', 'Get-CimInstance') { Microsoft.PowerShell.Management\Remove-Item "function:global:$n" -ErrorAction SilentlyContinue } }
T executed display 'when nothing can count the displays the answer is 0 (unknown), not 1' { try { Use-NoDisplaySources; (Get-ActiveDisplayCount) -eq 0 } finally { Clear-GlobalStubs } }
T executed display 'WMI is not queried when Windows display paths answer' {
    class RecNative { static [object] DisplayPaths() { return @(1, 2) } }
    $global:NativeOk = $true; $global:Wmi = 0; function Get-CimInstance { $global:Wmi++ }
    (Get-ActiveDisplayCount) -eq 2 -and $global:Wmi -eq 0 }
T executed display 'an uncountable display set-up does not print confirmed and cannot end Compliant' {
    function Get-ActiveDisplayCount { 0 }; Assert-SingleDisplay; (Outcome) -eq 'INCOMPLETE' }
T executed display 'one display still passes the set-up check' { function Get-ActiveDisplayCount { 1 }; function Get-PnpDevice { @() }; Assert-SingleDisplay; (Outcome) -eq 'CLEAN' }
T executed display 'a failing display scan is recorded and the scan pass carries on' {
    function Scan-Displays { throw 'boom' }; function Start-ScanMeasurement {}; $global:FullChecks = $false
    try { Invoke-AllScans 'TEST' } catch {}
    @($global:Collectors.Values | Where-Object { $_.Name -like 'Scan-Displays*' -and $_.State -eq 'Failed' }).Count -eq 1 }

function Set-FakeGuard($async) {
    $global:GuardBag = [System.Collections.ArrayList]::Synchronized((New-Object System.Collections.ArrayList))
    $global:GuardCtl = [hashtable]::Synchronized(@{ Stop = $false; ProxyLock = $false; Checks = 100; MaxGapSec = 0; ProxyFix = 0; Errors = 0; Started = (Get-Date) })
    $global:GuardAsync = $async; $global:GuardRS = $null; $global:Calls = New-Object System.Collections.ArrayList
    $ps = [PSCustomObject]@{}; foreach ($m in 'Stop', 'Dispose') { $ps | Add-Member ScriptMethod $m ([scriptblock]::Create("[void]`$global:Calls.Add('$m')")) }
    $ps | Add-Member ScriptMethod BeginStop { param($a, $b) [void]$global:Calls.Add('BeginStop') }; $global:GuardPS = $ps
}
T executed guard 'records written while the worker is finishing are included' {
    $global:Polls = 0; $a = [PSCustomObject]@{}; $a | Add-Member ScriptProperty IsCompleted { $global:Polls++; if ($global:Polls -eq 5) { [void]$global:GuardBag.Add([PSCustomObject]@{ Kind = 'LAST' }) }; $global:Polls -ge 5 }
    Set-FakeGuard $a; $global:Polls = 0; $a2 = $a
    # first look is the died-early check, so it must still read as running
    Stop-SessionGuard; @($global:GuardLog | Where-Object Kind -eq 'LAST').Count -eq 1 -and -not $global:Collectors.Contains('Session monitoring') }
T executed guard 'a worker that never finishes is reported, not waited on or disposed' {
    Set-FakeGuard ([PSCustomObject]@{ IsCompleted = $false }); function Start-Sleep { [System.Threading.Thread]::Sleep(100) }
    Stop-SessionGuard; $global:Collectors['Session monitoring'].State -eq 'Failed' -and ($global:Calls -join ',') -eq 'BeginStop' -and (Outcome) -eq 'INCOMPLETE' }
T executed guard 'a guard that had already died cannot end Compliant' { Set-FakeGuard ([PSCustomObject]@{ IsCompleted = $true }); Stop-SessionGuard; (Outcome) -eq 'INCOMPLETE' }

$lockBytes = [System.Text.Encoding]::ASCII.GetBytes('xx127.0.0.1:1')
function Set-FakeProxy($start, [int]$netshExit = 0, [bool]$readable = $true) {
    $global:Reg = $start; $global:NetshExit = $netshExit; $global:Readable = $readable; $global:Netsh = New-Object System.Collections.ArrayList; $global:LockSeen = $null
    $global:ProxyBaseline = $null; $global:ProxyChangedByUs = $false; $global:AllowSystemChanges = $true; $global:Blocked = New-Object System.Collections.ArrayList
    $global:GuardCtl = [hashtable]::Synchronized(@{ ProxyLock = $false }); $global:ProxyRegKey = 'HKLM:\fake'
}
function Get-ItemProperty { if (-not $global:Readable) { throw 'access denied' }; [PSCustomObject]@{ WinHttpSettings = $global:Reg } }
function Set-ItemProperty { param($LiteralPath, $Name, $Value, $Type, $ErrorAction) $global:Reg = $Value }
function netsh { [void]$global:Netsh.Add(($args -join ' ')); if ($global:GuardCtl) { $global:LockSeen = $global:GuardCtl.ProxyLock }; $global:LASTEXITCODE = $global:NetshExit
    if ($global:NetshExit -eq 0) { if ($args -contains 'set') { $global:Reg = [System.Text.Encoding]::ASCII.GetBytes('xx127.0.0.1:1') } else { $global:Reg = $null } } }
T executed proxy 'an unreadable setting is never changed' { Set-FakeProxy ([byte[]](1, 2, 3)) 0 $false; Enable-ProxyLock; $global:Netsh.Count -eq 0 -and -not $global:ProxyChangedByUs }
T executed proxy 'a lock command that fails is not recorded as a change' { Set-FakeProxy $null 1; Enable-ProxyLock; -not $global:ProxyChangedByUs -and -not $global:GuardCtl.ProxyLock }
T executed proxy 'the guard lock is released before the setting is restored' { Set-FakeProxy $null; Enable-ProxyLock; $on = $global:GuardCtl.ProxyLock; $ok = Restore-ProxyBaseline; $on -and $ok -and $global:LockSeen -eq $false -and $null -eq $global:Reg -and -not $global:ProxyChangedByUs }
T executed proxy 'an existing proxy value is put back exactly' { Set-FakeProxy ([byte[]](9, 8, 7)); Enable-ProxyLock; $ok = Restore-ProxyBaseline; $ok -and ($global:Reg -join ',') -eq '9,8,7' }
T executed proxy 'a failed restore says so, stays pending, and cannot end Compliant; a retry works' {
    Set-FakeProxy $null; Enable-ProxyLock; $global:NetshExit = 1; $first = Restore-ProxyBaseline; $pending = $global:ProxyChangedByUs; $o = Outcome
    $global:NetshExit = 0; $second = Restore-ProxyBaseline
    (-not $first) -and $pending -and $o -eq 'INCOMPLETE' -and $second -and -not $global:ProxyChangedByUs -and (Outcome) -eq 'CLEAN' }
T executed proxy 'a write that does not take effect is not reported as restored' { Set-FakeProxy ([byte[]](9, 8, 7)); Enable-ProxyLock; function Set-ItemProperty {}; -not (Restore-ProxyBaseline) }

function Set-FakeAudit([int]$exit) { $global:AuditTouchedByUs = $true; $global:AuditEnabledByUs = $false; $global:AuditSaved = 'No Auditing'; $global:AuditCmdSaved = $null; $global:AuditGuid = '{x}'; $global:AuditExit = $exit; $global:AuditCalls = 0 }
function auditpol { $global:AuditCalls++; $global:LASTEXITCODE = $global:AuditExit }
T executed audit 'auditing is put back even when turning it on could not be confirmed' { Set-FakeAudit 0; function Get-ItemProperty { [PSCustomObject]@{} }; (Restore-ProcessAudit) -and $global:AuditCalls -eq 1 -and -not $global:AuditTouchedByUs }
T executed audit 'a failed audit restore is reported and stays pending' { Set-FakeAudit 5; (-not (Restore-ProcessAudit)) -and $global:AuditTouchedByUs -and (Outcome) -eq 'INCOMPLETE' }

T executed tracing 'only a trace session with this run''s own name is started and stopped' {
    $global:Log = New-Object System.Collections.ArrayList; function logman { [void]$global:Log.Add(($args -join ' ')); $global:LASTEXITCODE = 0 }
    $global:AllowEtwTrace = $true; $global:EtwStarted = $false; $t = $env:TEMP; $env:TEMP = $sandbox
    Start-EtwTrace; Stop-EtwTraceQuiet; $env:TEMP = $t
    $global:Log.Count -eq 2 -and $global:Log[0] -like "create trace RecEtw_${PID}_*" -and $global:Log[1] -like "stop $($global:EtwName) -ets" }

T executed stopped 'a stopped run writes a report with the error that cannot read as a pass' {
    function Get-AcFolder { $sandbox }; $global:ScanNotes = New-Object System.Collections.ArrayList; [void]$global:ScanNotes.Add('a note')
    $err = $null; try { throw 'disk exploded' } catch { $err = $_ }
    Get-ChildItem $sandbox -Filter 'RUN-STOPPED-*' | ForEach-Object { Microsoft.PowerShell.Management\Remove-Item $_.FullName }
    Write-StoppedRunReport $err
    $t = Get-Content (@(Get-ChildItem $sandbox -Filter 'RUN-STOPPED-*')[0].FullName) -Raw
    $t -match 'This is not a pass' -and $t -match 'disk exploded' -and $t -match 'a note' -and $t -match 'FINAL OUTCOME: INCOMPLETE' -and $t -notmatch 'FINAL OUTCOME: CLEAN' }
T static stopped 'the main run catches errors and writes the stop report after clean-up' {
    $m = $source.Substring($source.IndexOf('# RUN / MAIN ORCHESTRATION')); $m -match '(?s)\ncatch \{\s*\$global:RunError = \$_' -and $m.IndexOf('Write-StoppedRunReport $global:RunError') -gt $m.IndexOf('Stop-EtwTraceQuiet') }

foreach ($word in 'CANCEL', 'cancel', 'n', 'NO') {
    T executed prompts "'$word' stops at the launcher step" { $global:Answers.Enqueue($word); (Invoke-StrapManualRemoval @('Bloxstrap') @('Bloxstrap')) -eq 'abort' }
}
T executed prompts 'the delete confirmation still needs the exact word REINSTALL' { (Confirm-TypedAction 'x' -Reader { 'REINSTALL' }) -and -not (Confirm-TypedAction 'x' -Reader { 'reinstall' }) -and -not (Confirm-TypedAction 'x' -Reader { 'YES' }) }

T executed review2 'an uncounted display set-up records no pass time, so later monitor events cannot be judged as violations' {
    $global:DisplayLockedAt = $null; function Get-ActiveDisplayCount { 0 }; Assert-SingleDisplay; $null -eq $global:DisplayLockedAt }
T static review2 'an uncounted display set-up leaves the display rule not checked' { $source -match "if \(\`$global:Collectors\.Contains\('Display count at set-up'\)\) \{ \`$global:RuleChecked\.Remove\('Display'\) \}" }
T static review2 'run state is reset before a new run starts' { $source -match '\$global:NormalFinish = \$false; \$global:PackageSealed = \$false; \$global:RunError = \$null; \$global:AbortRun = \$false' }
T static review2 'auditing is restored after the guard stops and before sealing' { $m = $source.Substring($source.IndexOf('# RUN / MAIN ORCHESTRATION')); $a = $m.IndexOf('(-not (Restore-ProcessAudit))'); $a -gt $m.IndexOf('    Stop-SessionGuard' + "`n" + '    Test-RemovableRuns') -and $a -lt $m.IndexOf('    Save-FinalPackage') }
T executed review2 'restoring auditing keeps the records readable for the report' { Set-FakeAudit 0; $global:AuditEnabledByUs = $true; function Get-ItemProperty { [PSCustomObject]@{} }; [void](Restore-ProcessAudit); $global:AuditEnabledByUs }


# ===================== round 3 =====================
Microsoft.PowerShell.Management\Remove-Item function:Get-ChildItem -ErrorAction SilentlyContinue
Import-Assignment '$global:SoftwareClasses'
$sigRbx = { param($p) [PSCustomObject]@{ Status = 'Valid'; Cn = 'Roblox Corporation'; Publisher = 'CN=Roblox Corporation' } }
$sigOther = { param($p) [PSCustomObject]@{ Status = 'Valid'; Cn = 'Some Other Ltd'; Publisher = 'CN=Some Other Ltd' } }
function Judge($path, $sig) { @(Get-ModuleAssessment @([PSCustomObject]@{ Name = 'zz.dll'; Path = $path }) $sig) }
function Flagged($path, $sig) { @(Judge $path $sig | Where-Object Flag).Count -eq 1 }
T executed dll 'Roblox-signed DLL in the real install is expected' { @(Judge 'C:\Users\a\AppData\Local\Roblox\Versions\version-1\zz.dll' $sigRbx).Count -eq 0 }
T executed dll 'other signer in the real install is flagged' { Flagged 'C:\Users\a\AppData\Local\Roblox\Versions\version-1\zz.dll' $sigOther }
T executed dll 'signed DLL in a look-alike roblox folder is flagged' { Flagged 'C:\Users\a\Desktop\roblox\zz.dll' $sigOther }
T executed dll 'a look-alike folder is flagged outside user folders too' { Flagged 'D:\roblox\zz.dll' $sigOther }
T executed dll 'other signer under Program Files\Roblox is flagged' { Flagged 'C:\Program Files (x86)\Roblox\zz.dll' $sigOther }
T executed dll 'signed DLL in Windows\Temp is flagged' { Flagged 'C:\Windows\Temp\zz.dll' $sigOther }
T executed dll 'signed DLL in a writable System32 folder is flagged' { Flagged 'C:\Windows\System32\spool\drivers\color\zz.dll' $sigOther }
T executed dll 'a familiar file name does not clear a DLL in a look-alike folder' { Flagged 'D:\roblox\discord.dll' $sigOther }
T executed dll 'signed System32 DLL is still expected' { @(Judge 'C:\Windows\System32\zz.dll' $sigOther).Count -eq 0 }
foreach ($fn in 'Test-TrustedWindowsPath', 'FTrustedWin') {
    if ($fn -eq 'FTrustedWin') { foreach ($f in @($libTree.EndBlock.Statements | Where-Object { $_ -is [System.Management.Automation.Language.FunctionDefinitionAst] -and $_.Name -eq 'FTrustedWin' })) { . ([scriptblock]::Create($f.Extent.Text)) } }
    T executed winpath "$fn trusts System32 but not writable Windows folders" { (& $fn 'C:\Windows\System32\a.exe') -and (& $fn 'C:\Windows\explorer.exe') -and -not (& $fn 'C:\Windows\Temp\a.exe') -and -not (& $fn 'C:\Windows\Tasks\a.exe') -and -not (& $fn 'C:\Windows\Tracing\a.dll') -and -not (& $fn 'C:\Windows\System32\..\Temp\a.exe') -and -not (& $fn 'C:\Users\a\a.exe') }
}
T executed winpath 'the background process list keeps programs run from Windows\Temp' {
    foreach ($f in @($libTree.EndBlock.Statements | Where-Object { $_ -is [System.Management.Automation.Language.FunctionDefinitionAst] -and $_.Name -in 'FProcs', 'FTrustedWin' })) { . ([scriptblock]::Create($f.Extent.Text)) }
    function Get-CimInstance { @([PSCustomObject]@{ ProcessId = 500; Name = 'a.exe'; ExecutablePath = 'C:\Windows\Temp\a.exe' }, [PSCustomObject]@{ ProcessId = 501; Name = 'b.exe'; ExecutablePath = 'C:\Windows\System32\b.exe' }) }
    $r = @(FProcs); $r.Count -eq 1 -and $r[0].Name -eq 'a.exe' }
T executed crash 'multi-space text shorter than the limit no longer throws' { (Get-OneLine "a`r`n`r`n      b" 110) -eq 'a b' }
T executed crash 'long text is still cut' { (Get-OneLine ('x' * 500) 180).Length -eq 180 }
T static crash 'no cut is measured on the text from before spaces were collapsed' { $source -notmatch "-replace '\\s\+', ' '\)\.Substring\(0, \[math\]::Min" }
T static history 'scratch-file writes stop quietly inside try' { @([regex]::Matches($source, 'Add-Content -LiteralPath \$global:Hist\.Partial[^\r\n]*-ErrorAction Stop')).Count -eq 2 }
T executed alias 'built-in aliases are kept; new and re-pointed ones are reported' {
    $a = $source.IndexOf('$global:ShadowRemoved = '); $b = $source.IndexOf('# NATIVE HELPERS'); $block = $source.Substring($a, $source.LastIndexOf('# ====', $b) - $a)
    $child = Join-Path $sandbox 'alias.ps1'
    Set-Content -LiteralPath $child -Value ("Set-Alias zzcheat Get-Date -Scope Global`nSet-Alias -Name gci -Value Get-Date -Scope Global -Force -Option AllScope`n" + $block + "`n`$global:ShadowRemoved -join '|'`n[bool](Microsoft.PowerShell.Utility\Get-Alias cd -ErrorAction SilentlyContinue)")
    $o = @(& (Join-Path $PSHOME $(if ($PSVersionTable.PSEdition -eq 'Desktop') { 'powershell.exe' } elseif ($env:OS -eq 'Windows_NT') { 'pwsh.exe' } else { 'pwsh' })) -NoProfile -ExecutionPolicy Bypass -File $child)
    $o[0] -match 'zzcheat' -and $o[0] -match 'alias gci ->' -and $o[0] -notmatch 'alias cd ->' -and $o[-1] -eq 'True' }
T executed upload 'one ZIP holds every file of this run, subfolders included, and no older files' {
    $src = Join-Path $sandbox 'up/AC-FINDINGS'; New-Item -ItemType Directory -Path (Join-Path $src 'history') -Force | Out-Null
    Set-Content (Join-Path $src 'old.txt') 'o'; (Get-Item (Join-Path $src 'old.txt')).LastWriteTime = (Get-Date).AddDays(-2)
    Set-Content (Join-Path $src 'FINDINGS-x.zip') 'z'; Set-Content (Join-Path $src 'history/h.json') 'h'
    $zip = New-UploadZip $src (Join-Path $sandbox 'up')
    $z = [System.IO.Compression.ZipFile]::OpenRead($zip); $n = @($z.Entries | ForEach-Object FullName | Sort-Object) -join ','; $z.Dispose()
    $n -eq 'FINDINGS-x.zip,history/h.json' }
T executed upload 'an empty result is an error, not a success' { $src = Join-Path $sandbox 'empty'; New-Item -ItemType Directory $src -Force | Out-Null; try { New-UploadZip $src $sandbox; $false } catch { $true } }
T static upload 'every tier is told to submit the ZIP and an unlisted recording' { $source -match "upload this ZIP to the ow-submissions channel" -and $source -match 'set to UNLISTED' -and $source -notmatch 'Staff may ask for it' }
T static tutorial 'the tutorial is gone' { $source -notmatch 'TierTutorial' }

# ===================== round 4 =====================
function Use-Rbx([bool[]]$states) { $global:RbxStates = New-Object System.Collections.Queue; foreach ($x in $states) { $global:RbxStates.Enqueue($x) } }
$rbxStub = 'function Test-RobloxRunning([switch]$Fresh) { if ($global:RbxStates.Count -gt 1) { return $global:RbxStates.Dequeue() }; return $global:RbxStates.Peek() }'
T executed roblox 'it does not continue until Roblox is closed' { . ([scriptblock]::Create($rbxStub)); Use-Rbx @($true, $true, $true, $true, $false); $global:Answers.Enqueue(''); $global:Answers.Enqueue(''); Wait-RobloxClosed 'x'; $global:Answers.Count -eq 0 }
T executed roblox 'already closed asks nothing' { . ([scriptblock]::Create($rbxStub)); Use-Rbx @($false); Wait-RobloxClosed 'x'; $true }
T executed roblox 'waiting for the game repeats until it is open' { . ([scriptblock]::Create($rbxStub)); Use-Rbx @($false, $true); $global:Answers.Enqueue(''); $global:Answers.Enqueue(''); Wait-RobloxOpen; $global:Answers.Count -eq 0 }
T executed roblox 'SKIP is recorded as a partial check' { . ([scriptblock]::Create($rbxStub)); Use-Rbx @($false); $global:Answers.Enqueue('skip'); Wait-RobloxOpen; $global:Collectors.Contains('Roblox open at match start') }
T executed steps 'an open tool shown long enough is confirmed without extra prompts' { function Get-Process { 1 }; Test-ViewerStep 'T' 'x' (Get-Date).AddSeconds(-20) }
T executed steps 'a missing tool gets one reminder, is recorded and does not block' { function Get-Process {}; $global:Answers.Enqueue(''); $r = Test-ViewerStep 'T' 'x' (Get-Date).AddSeconds(-20); -not $r -and $global:Answers.Count -eq 0 -and ($global:TestNotes -join ' ') -match 'not confirmed' }
$roots = @('C:\Users\a\AppData\Local\Roblox\Versions')
T executed link 'official play link is accepted' { (Get-RobloxLinkProblem '"C:\Users\a\AppData\Local\Roblox\Versions\version-1\RobloxPlayerBeta.exe" %1' $roots) -eq '' }
T executed link 'an unnamed launcher is rejected' { (Get-RobloxLinkProblem '"C:\Users\a\AppData\Local\NewStrap\NewStrap.exe" -player "%1"' $roots) -ne '' }
T executed link 'a copy named like Roblox elsewhere is rejected' { (Get-RobloxLinkProblem '"D:\x\RobloxPlayerBeta.exe" %1' $roots) -ne '' }
T executed link 'no play link is not treated as a launcher' { (Get-RobloxLinkProblem '' $roots) -eq '' }
T executed usb 'a signed DLL from a removable drive is flagged' { $global:SamplerCtx = @{ Removable = @{ E = 1 } }; Flagged 'E:\tools\zz.dll' $sigOther }
T executed usb 'the same DLL on a fixed drive is not flagged' { $global:SamplerCtx = @{ Removable = @{} }; -not (Flagged 'E:\tools\zz.dll' $sigOther) }
T static flow 'game checks run before Roblox is closed, and the rest after' { $m = $source.Substring($source.IndexOf('# RUN / MAIN ORCHESTRATION')); $a = $m.IndexOf("Invoke-AllScans 'END-OF-MATCH'"); $b = $m.IndexOf("Wait-RobloxClosed 'The game checks"); $c = $m.IndexOf('Invoke-DeferredScans'); $a -gt 0 -and $b -gt $a -and $c -gt $b }
T static flow 'memory integrity and proxy steps are not repeated' { $source -match 'if \(-not \$Repeat\) \{ Step-CoreIsolation \}' -and $source -match 'if \(-not \$Repeat\) \{ Step-ProxyLock \}' }

# ===================== round 5 =====================
T executed store 'no Store package passes' { function Get-AppxPackage {}; Assert-NoStoreRoblox }
T executed store 'a Store package blocks after three checks' { function Get-AppxPackage { [PSCustomObject]@{ PackageFullName = 'x' } }; $global:Answers.Enqueue(''); $global:Answers.Enqueue(''); -not (Assert-NoStoreRoblox) }
T executed store 'a check that errors is recorded, not silently passed' { function Get-AppxPackage { throw 'no' }; [void](Assert-NoStoreRoblox); $global:Collectors.Contains('Microsoft Store Roblox check') }
T executed restart 'the same game at the end is fine' { function Get-RobloxPids { 10 }; $global:RunMustRestart = $false; (Test-SameRobloxSession @(10)) -and -not $global:RunMustRestart }
T executed restart 'a reopened game means restart' { function Get-RobloxPids { 11 }; $global:RunMustRestart = $false; -not (Test-SameRobloxSession @(10)) -and $global:RunMustRestart }
T executed restart 'a closed game means restart' { function Get-RobloxPids {}; $global:RunMustRestart = $false; -not (Test-SameRobloxSession @(10)) -and $global:RunMustRestart }
T static restart 'tier 3 is told to submit screen and phone recordings' { $source -match 'BOTH recordings \(screen AND phone\)' }

# ===================== round 6 =====================
function Drv($pub, $path = 'C:\Windows\System32\drivers\a.sys', $signed = 'Valid') { [PSCustomObject]@{ Publisher = $pub; Path = $path; Signed = $signed } }
T executed vendor 'a signed Logitech driver in the driver folder is known' { Test-KnownVendorDriver (Drv 'CN=Logitech, O=Logitech') }
T executed vendor 'unsigned, odd folder, other signer and compatibility-publisher drivers are not' { -not (Test-KnownVendorDriver (Drv 'CN=Logitech' 'C:\Windows\System32\drivers\a.sys' 'NotSigned')) -and -not (Test-KnownVendorDriver (Drv 'CN=Logitech' 'C:\Users\a\a.sys')) -and -not (Test-KnownVendorDriver (Drv 'CN=Logitech Cheats Ltd')) -and -not (Test-KnownVendorDriver (Drv 'CN=Microsoft Windows Hardware Compatibility Publisher')) }
T executed drivers 'the staff list leaves out only Microsoft-signed running drivers' {
    function Get-ShaIfSmall { 'h' }
    $d = @([PSCustomObject]@{ Name = 'ms'; State = 'Running'; PathName = 'C:\a\ms.sys' }, [PSCustomObject]@{ Name = 'other'; State = 'Running'; PathName = 'C:\a\o.sys' }, [PSCustomObject]@{ Name = 'off'; State = 'Stopped'; PathName = 'C:\a\off.sys' })
    $r = @(Get-NonMicrosoftDrivers $d { param($p) [PSCustomObject]@{ Status = 'Valid'; Cn = $(if ($p -match 'ms\.sys') { 'Microsoft Windows' } else { 'Acme' }) } })
    $r.Count -eq 1 -and $r[0].Name -eq 'other' }
T static l2 'game memory read at match end is removed from the later queue' { $source -match "DeferredScanSteps\.Remove\('Scan-RobloxMemory'\)" }
T static recording 'the player confirms recording was on before the command' { $source -match 'Was the recording on when you typed the command' }

T executed l2 'Tier 2 steps: set-up has Core isolation, proxy and join; match end repeats neither and uses the desktop check' {
    $log = New-Object System.Collections.ArrayList
    foreach ($n in 'TrayIcons','Autoruns','DeviceManager','UAC','RegeditExclusions','Folders','CoreIsolation','Hotkeys','UnnecessarySoftwareCheck','ProxyLock','JoinGame','DesktopCheck') { Set-Item "function:Step-$n" ([scriptblock]::Create("[void]`$log.Add('$n')")) }
    $tier = '2'; Invoke-BeforeLaunching; $a = $log -join ','; $log.Clear(); Invoke-BeforeLaunching -Repeat; $b = $log -join ','
    $a -eq 'TrayIcons,Autoruns,UAC,RegeditExclusions,CoreIsolation,Hotkeys,ProxyLock,JoinGame' -and $b -eq 'TrayIcons,Autoruns,UAC,RegeditExclusions,Hotkeys,DesktopCheck' }
T executed l2 'at match end with Roblox open, memory is read once and the start-of-match postponement is settled' {
    $ran = New-Object System.Collections.ArrayList
    foreach ($n in 'Scan-Processes','Scan-RobloxModules','Scan-RobloxMemory','Scan-RobloxAccess','Scan-Integrity','Scan-Startup','Scan-Network','Scan-Localhost','Scan-Overlays','Scan-Tamper','Scan-Hardware','Scan-RobloxLogs','Scan-Displays','Invoke-Scans') { Set-Item "function:$n" ([scriptblock]::Create("[void]`$ran.Add('$n'); 1")) }
    function Get-ActiveScanProfile { 'Gameplay' }
    function Measure-Step($name, $block) { & $block | Out-Null; Set-Collector $name 'Completed' '' }
    $global:FullChecks = $true; $global:Collectors = [ordered]@{}; $global:DeferredScanSteps = New-Object System.Collections.ArrayList
    Invoke-AllScans 'START' | Out-Null; $early = @($ran | Where-Object { $_ -eq 'Scan-RobloxMemory' }).Count
    Invoke-AllScans 'END-OF-MATCH' | Out-Null
    $early -eq 0 -and @($ran | Where-Object { $_ -eq 'Scan-RobloxMemory' }).Count -eq 1 -and $global:DeferredScanSteps -notcontains 'Scan-RobloxMemory' -and $global:Collectors['Scan-RobloxMemory (START)'].State -eq 'Completed' }

# ===================== round 7 =====================
T executed clear 'read-only mode shows no proxy step' { . ([scriptblock]::Create(($top | Where-Object { $_.Name -eq 'Step-ProxyLock' }).Extent.Text)); $global:AllowSystemChanges = $false; $script:sec = 0; function Section { $script:sec++ }; function Enable-ProxyLock { $script:sec += 10 }; Step-ProxyLock; $a = $script:sec; $global:AllowSystemChanges = $true; Step-ProxyLock; $global:AllowSystemChanges = $false; $a -eq 0 -and $script:sec -gt 0 }
T executed clear 'read-only registry step copies the address and writes no registry value' { . ([scriptblock]::Create(($top | Where-Object { $_.Name -eq 'Step-RegeditExclusions' }).Extent.Text)); $global:AllowSystemChanges = $false; $script:clip = ''; $script:wrote = 0; function Set-Clipboard { param($Value) $script:clip = $Value }; function Request-SystemChange { $false }; function Set-ItemProperty { $script:wrote++ }; function Open-ViewerTool {}; function Pause-ForCamera {}; function Test-ViewerStep {}; Step-RegeditExclusions; $r = $script:clip -like '*Windows Defender\Exclusions' -and $script:wrote -eq 0; if ($r) { $true } else { "clip=[$($script:clip)] wrote=$($script:wrote)" } }

# ===================== round 8 =====================
function Verdict($name, $path, $cn, $status = 'Valid') {
    . ([scriptblock]::Create(($top | Where-Object { $_.Name -eq 'Get-ProcVerdict' }).Extent.Text))
    $script:vs = [PSCustomObject]@{ Status = $status; Cn = $cn; Publisher = "CN=$cn" }
    function Get-SigInfo { $script:vs }; function Normalize-Path($p) { $p }
    Get-ProcVerdict $name $path
}
Import-Assignment '$global:CoreWindowsNames'; Import-Assignment '$global:TrustRules'; Import-Assignment '$global:PseudoProcs'
T executed spare 'signed mouse software in its own folder is spared' { (Verdict 'lghub' 'C:\Program Files\LGHUB\lghub.exe' 'Logitech Inc').Spare }
T executed spare 'the same name from a user folder or another signer is not spared and is a mismatch' { $a = Verdict 'lghub' 'C:\Users\a\Downloads\lghub.exe' 'Logitech Inc' 'NotSigned'; $b = Verdict 'lghub' 'C:\Program Files\LGHUB\lghub.exe' 'Acme'; -not $a.Spare -and $a.Mismatch -and -not $b.Spare -and $b.Mismatch }
T executed spare 'a signed Intel driver program is spared, but not from a user folder' { (Verdict 'igfxEM' 'C:\Program Files\Intel\x\igfxEM.exe' 'Intel Corporation').Spare -and -not (Verdict 'igfxEM' 'C:\Users\a\Downloads\igfxEM.exe' 'Intel Corporation').Spare }
T static changes 'the player build makes changes: reinstall is forced' { $source -match '\$global:AllowSystemChanges = \$true' }
T static changes 'cleanup stops no Windows service and leaves impostors running' { $source -notmatch 'Stop-Service -Name \$s\.Name' -and $source -match 'Left running \(Windows service\)' -and $source -match 'not what its name claims' }

# ===================== result labels (CLEAN / SUSPICIOUS / CHEATS FLAGGED / RULE BROKEN / INCOMPLETE) =====================
function New-CheatFlag { [PSCustomObject]@{ Id = 'F-0001'; Class = 'Detected'; Domain = 'V122-Module'; Subject = 'module|x'; Headline = 'Unexpected module in Roblox process'; Conflict = $false; Verification = '' } }
T executed labels 'a confirmed cheat finding is CHEATS FLAGGED' { [void]$global:Flags.Add((New-CheatFlag)); $r = Get-CurrentFinalOutcome; $r.Outcome -eq 'CHEATS FLAGGED' -and -not $r.RulesOnly }
T executed labels 'a two-screen rule break is RULE BROKEN, not CHEATS FLAGGED' { Add-Finding 'RULE' 'Display' 'two displays' 'd'; (Outcome) -eq 'RULE BROKEN' }
T executed labels 'a cheat finding next to a rule break is CHEATS FLAGGED' { Add-Finding 'RULE' 'Display' 'two displays' 'd'; [void]$global:Flags.Add((New-CheatFlag)); (Outcome) -eq 'CHEATS FLAGGED' }
T executed labels 'a rule break outranks INCOMPLETE' { Add-Finding 'RULE' 'Display' 'two displays' 'd'; Set-Collector 'Scan-Tamper' 'Failed' 'boom'; (Outcome) -eq 'RULE BROKEN' }
T executed labels 'a cheat finding outranks INCOMPLETE and the gap is still listed' { [void]$global:Flags.Add((New-CheatFlag)); Set-Collector 'Scan-Tamper' 'Failed' 'boom'; $r = Get-CurrentFinalOutcome; $r.Outcome -eq 'CHEATS FLAGGED' -and $r.Gaps.Count -ge 1 }
T executed labels 'every label has a staff action' { $ok = $true; foreach ($l in 'CLEAN', 'SUSPICIOUS', 'CHEATS FLAGGED', 'RULE BROKEN', 'INCOMPLETE') { if ([string]::IsNullOrWhiteSpace((Get-OutcomeStaffAction $l))) { $ok = $false } }; $ok }
T executed labels 'Tier 1 shows L1: limited checks beside the result' { $global:FullChecks = $false; ([string](@(Get-FinalOutcomeLines))[0]) -match 'L1: limited checks' }
T executed labels 'Tier 2 does not show the L1 note' { $global:FullChecks = $true; ([string](@(Get-FinalOutcomeLines))[0]) -notmatch 'L1' }
T executed labels 'the top of flags.txt is a RESULT block with a staff action' { $t = @(Get-ResultBlockLines); ([string]$t[0]) -match '^ RESULT: CLEAN' -and ([string]$t[1]) -match 'Staff action' }
T executed labels 'flags.txt names no flag ID in the RESULT block (the report check reads the first mention of an ID)' { [void]$global:Flags.Add((New-CheatFlag)); $b = @(Get-ResultBlockLines) -join ' '; $b -match 'RESULT: CHEATS FLAGGED' -and $b -notmatch 'F-\d{4}' }
T executed labels 'a banner added later goes under the RESULT block, not above it' {
    $w = Join-Path $sandbox 'pkgtop'; New-Item -ItemType Directory $w -Force | Out-Null
    Set-Content (Join-Path $w 'flags.txt') @(Get-ResultBlockLines + 'body line'); Add-TopLines (Join-Path $w 'flags.txt') @(' BANNER', '')
    $t = @(Get-Content (Join-Path $w 'flags.txt')); ([string]$t[0]) -like ' RESULT:*' -and ($t -contains ' BANNER') -and ([array]::IndexOf($t, ' BANNER') -gt 0) -and ($t -contains 'body line') }
T executed labels 'the RESULT block at the top of flags.txt is replaced when the result changes' {
    $w = Join-Path $sandbox 'pkgtop2'; New-Item -ItemType Directory $w -Force | Out-Null
    Set-Content (Join-Path $w 'FINAL_OUTCOME.txt') @(Get-FinalOutcomeLines); Set-Content (Join-Path $w 'flags.txt') @(Get-ResultBlockLines + 'body line')
    Add-Finding 'RULE' 'Display' 'two displays' 'd'; Update-FinalOutcomeFiles $w
    $t = @(Get-Content (Join-Path $w 'flags.txt')); ([string]$t[0]) -match 'RESULT: RULE BROKEN' -and ($t -contains 'body line') -and (@($t | Where-Object { $_ -like ' RESULT:*' }).Count -eq 1) }
T static labels 'the PowerShell window never shows the result: no Show-FinalOutcome and no console print of the outcome' { $source -notmatch 'function Show-FinalOutcome' -and $source -notmatch 'Write-Host[^\r\n]*Get-CurrentFinalOutcome' -and $source -notmatch 'Write-Host[^\r\n]*FINAL OUTCOME' }
T static reinstall 'the script no longer downloads and runs the installer itself' { $source -notmatch 'Get-OfficialRobloxInstaller -DestinationFolder' -and $source -match "Start-Process 'https://www.roblox.com/download'" }
T static prompts 'Autoruns download is not a yes/no question' { $source -notmatch 'was not found. Is it installed' }
T static prompts 'the end tells the player to send only the AC-FINDINGS zip' { $source -match 'SEND THIS ONE FILE: the AC-FINDINGS zip' -and $source -match 'Do NOT send the AC-FINDINGS folder' }
T static prompts 'no player-facing text says the player did or did not cheat' { $source -notmatch 'Write-Host[^\r\n]*(does not mean you cheated|not evidence of cheating)' }
T static labels 'the old result wording is gone' { $source -notmatch 'Rule Violation Confirmed' -and $source -notmatch 'Investigation Inconclusive' -and $source -notmatch "'Compliant'" }
T executed labels 'the RESULT block names the checks that did not finish' { Set-Collector 'Scan-Tamper' 'Failed' 'boom'; $b = @(Get-ResultBlockLines) -join ' '; $b -match 'RESULT: INCOMPLETE' -and $b -match 'Not finished : .*Scan-Tamper' }
T executed labels 'the RESULT block has no Not finished line when everything finished' { (@(Get-ResultBlockLines) -join ' ') -notmatch 'Not finished' }

$env:LOCALAPPDATA = $savedLocal
Microsoft.PowerShell.Management\Remove-Item -LiteralPath $sandbox -Recurse -Force -ErrorAction SilentlyContinue
$all = @($script:Results); $fail = @($all | Where-Object { -not $_.Passed })
$ex = @($all | Where-Object Kind -eq 'executed'); $st = @($all | Where-Object Kind -eq 'static')
foreach ($f in $fail) { Write-Output ('FAIL [{0}] {1}: {2}' -f $f.Group, $f.Name, $f.Message) }
Write-Output ('executed: {0}/{1} passed; static: {2}/{3} passed; total {4}/{5}' -f @($ex | Where-Object Passed).Count, $ex.Count, @($st | Where-Object Passed).Count, $st.Count, ($all.Count - $fail.Count), $all.Count)
Write-Output ('PowerShell {0} {1}; OS {2}' -f $PSVersionTable.PSVersion, $PSVersionTable.PSEdition, [Environment]::OSVersion.VersionString)
if ($ResultPath) { [PSCustomObject]@{ PowerShell = [string]$PSVersionTable.PSVersion; Edition = [string]$PSVersionTable.PSEdition; OS = [Environment]::OSVersion.VersionString; ScriptSha256 = (Get-FileHash -LiteralPath $Script).Hash; Total = $all.Count; Failed = $fail.Count; Results = $all } | ConvertTo-Json -Depth 4 | Set-Content -LiteralPath $ResultPath }
if ($fail.Count) { exit 1 }
