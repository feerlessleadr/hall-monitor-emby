# Live checks for "limit off for the rest of the day" (plugin 2.6, ApiLevel 8). TEST SERVER ONLY.
# Usage: powershell -ExecutionPolicy Bypass -File tools\Test-SuspendLive.ps1 [-BaseUrl ...] [-KeyFile ...] [-EmbyPidFile <file with the pid of the EmbyServer.exe YOU started>]
# With -EmbyPidFile it also restarts that server once to prove the suspension survives a restart.
param(
    [string]$BaseUrl = 'http://localhost:8096',
    [string]$KeyFile = (Join-Path $env:USERPROFILE '.emby-spike-key'),
    [string]$EmbyPidFile = ''
)
. (Join-Path $PSScriptRoot 'Common.ps1')
Initialize-Context -BaseUrl $BaseUrl -KeyFile $KeyFile
$log = Join-Path $env:TEMP 'push-suspend.log'; Remove-Item -LiteralPath $log -ErrorAction SilentlyContinue
$apiKey = 'suspend-test-key-0123456789abcdef'
$user = $null; $proc = $null; $script:failed = 0
function Check($name, $ok, $detail = '') { if ($ok) { "[PASS] $name $detail" } else { "[FAIL] $name $detail"; $script:failed++ } }
try {
    $user = New-ProbeUser -Name 'we-suspend' -DeviceId 'we-suspend-device'
    $cfg = Get-PluginConfig
    $cfg.EnableWatchTimeLimiter = $true; $cfg.EnablePublicApi = $true; $cfg.ApiKey = $apiKey
    $cfg | Add-Member -NotePropertyName LimitedUsers -NotePropertyValue @((New-LimitedUserEntry -User $user -DailyMinutes 60)) -Force
    Save-PluginConfig $cfg
    $h = $script:Admin + @{ 'X-HallMonitor-Api-Key' = $apiKey }
    function Post($path, $body, $headers = $h) { Invoke-RestMethod "$($script:Api)$path" -Method Post -Headers $headers -ContentType 'application/json' -Body ($body | ConvertTo-Json) | Out-Null }
    function Status() { (Invoke-RestMethod "$($script:Api)/HallMonitor/Public/Status" -Headers $h) | Where-Object { $_.UserId -eq $user.Id } }
    function IsOff($s) { ([datetime]$s.LimitsSuspendedUntil).Year -le 1 }

    $s = Status
    Check 'Status ApiLevel is 8 and field present, not suspended' ($s.ApiLevel -ge 8 -and ($s.PSObject.Properties.Name -contains 'LimitsSuspendedUntil') -and (IsOff $s)) "api=$($s.ApiLevel) until=$($s.LimitsSuspendedUntil)"
    Check 'Starts Allowed' ($s.BlockReason -eq 'Allowed') $s.BlockReason

    Post '/HallMonitor/Public/ReduceTime' @{ UserId = $user.Id; Minutes = 60; Source = 'app' }
    $s = Status
    Check 'Allowance taken to 0 blocks the user (TimeLimitExceeded)' ($s.BlockReason -eq 'TimeLimitExceeded') $s.BlockReason

    $proc = Start-PushClient -Token $script:Admin['X-Emby-Token'] -LogFile $log -PluginKey $apiKey
    Start-Sleep 4
    $before = (Get-StatusPushes $log).Count
    $t0 = Get-Date
    Post '/HallMonitor/Public/SuspendLimits' @{ UserId = $user.Id; Source = 'app'; Reason = 'Movie night' }
    $s = Status
    $until = ([datetime]$s.LimitsSuspendedUntil).ToUniversalTime()
    $expected = (Get-Date).Date.AddHours(3); if ((Get-Date) -ge $expected) { $expected = $expected.AddDays(1) }
    $expectedUtc = $expected.ToUniversalTime()
    Check 'Suspend: user is Allowed' ($s.BlockReason -eq 'Allowed') $s.BlockReason
    Check 'Suspend: ends at the next 03:00 local reset (this user''s reset time)' ([math]::Abs(($until - $expectedUtc).TotalMinutes) -lt 1) "until=$($until.ToString('u')) expected=$($expectedUtc.ToString('u'))"
    Check 'Suspend: real numbers still shown (Limits says 100% used, 0 remaining)' (@($s.Limits)[0].PercentUsed -eq 100 -and $s.SecondsRemaining -eq 0) "pct=$(@($s.Limits)[0].PercentUsed) rem=$($s.SecondsRemaining)"
    Start-Sleep -Milliseconds 1500
    $pushes = @(Get-StatusPushes $log)
    $last = $pushes[-1].Users | Where-Object { $_.UserId -eq $user.Id }
    Check 'Suspend: a push arrives carrying LimitsSuspendedUntil' ($pushes.Count -gt $before -and ([datetime]$last.LimitsSuspendedUntil).Year -gt 1) "pushes $before -> $($pushes.Count)"

    Post '/HallMonitor/Public/SuspendLimits' @{ UserId = $user.Id; Source = 'app' }
    $s2 = Status
    Check 'Suspend twice keeps the same end time' (([datetime]$s2.LimitsSuspendedUntil) -eq ([datetime]$s.LimitsSuspendedUntil)) ''

    Post '/HallMonitor/Public/TimeOutUser' @{ UserId = $user.Id; Minutes = 5 }
    Check 'A time-out still blocks while limits are off' ((Status).BlockReason -eq 'TimedOut') (Status).BlockReason
    Post '/HallMonitor/Public/ClearTimeOut' @{ UserId = $user.Id }
    Check 'Clearing the time-out returns to Allowed' ((Status).BlockReason -eq 'Allowed') ''

    Post '/HallMonitor/Public/ResumeLimits' @{ UserId = $user.Id; Source = 'app' }
    $s = Status
    Check 'Resume: blocked again at once and field cleared' ($s.BlockReason -eq 'TimeLimitExceeded' -and (IsOff $s)) "$($s.BlockReason) until=$($s.LimitsSuspendedUntil)"
    Post '/HallMonitor/Public/ResumeLimits' @{ UserId = $user.Id; Source = 'app' }
    Check 'Resume when not suspended is accepted (no error)' $true

    Check 'Name instead of id is refused (400)' ((Get-Status 'POST' '/HallMonitor/Public/SuspendLimits' $h @{ UserId = $user.Name }) -eq 400)
    Check 'Unknown user is refused (400)' ((Get-Status 'POST' '/HallMonitor/Public/SuspendLimits' $h @{ UserId = '00000000000000000000000000000000' }) -eq 400)
    Check 'Wrong plugin key is refused (403)' ((Get-Status 'POST' '/HallMonitor/Public/SuspendLimits' ($script:Admin + @{ 'X-HallMonitor-Api-Key' = 'wrong-key-wrong-key-wrong-key' }) @{ UserId = $user.Id }) -eq 403)
    Check 'Non-admin is refused on the admin route (403)' ((Get-Status 'POST' '/HallMonitor/SuspendLimits' @{ 'X-Emby-Token' = $user.Token } @{ UserId = $user.Id }) -eq 403)

    Post '/HallMonitor/SuspendLimits' @{ UserId = $user.Id; Reason = 'plugin page' } $script:Admin
    Check 'Admin route suspends' (-not (IsOff (Status)) -and (Status).BlockReason -eq 'Allowed') ''
    # Emby returns this list so that PowerShell sees ONE object whose properties are arrays; count through $events.EventType.
    $events = Invoke-RestMethod "$($script:Api)/HallMonitor/GetLogEvents" -Headers $script:Admin
    Check 'Event log has LimitsSuspended entries' (@($events.EventType | Where-Object { $_ -eq 'LimitsSuspended' }).Count -ge 3) "count=$(@($events.EventType | Where-Object { $_ -eq 'LimitsSuspended' }).Count)"
    Check 'Event log has a LimitsResumed entry' (@($events.EventType | Where-Object { $_ -eq 'LimitsResumed' }).Count -ge 1) ''

    if ($EmbyPidFile -and (Test-Path -LiteralPath $EmbyPidFile)) {
        $keep = ([datetime](Status).LimitsSuspendedUntil)
        $pidToStop = [int](Get-Content -LiteralPath $EmbyPidFile -Raw).Trim()
        $exe = (Get-Process -Id $pidToStop -ErrorAction Stop).Path
        Stop-Process -Id $pidToStop; Start-Sleep 8
        $dir = Split-Path (Split-Path $exe)
        $np = Start-Process $exe -ArgumentList "-programdata `"$dir\programdata`"" -PassThru -WindowStyle Hidden
        $np.Id | Out-File -LiteralPath $EmbyPidFile
        for ($i = 0; $i -lt 40; $i++) { try { Invoke-RestMethod "$BaseUrl/System/Info/Public" -TimeoutSec 3 | Out-Null; break } catch { Start-Sleep 3 } }
        Start-Sleep 5
        $s = Status
        Check 'Suspension survives an Emby restart' (([datetime]$s.LimitsSuspendedUntil) -eq $keep -and $s.BlockReason -eq 'Allowed') "until=$($s.LimitsSuspendedUntil)"
    }
} finally {
    if ($proc) { Stop-Process -Id $proc.Id -Force -ErrorAction SilentlyContinue }
    try { Reset-PluginState } catch { "cleanup: $($_.Exception.Message)" }
    Remove-ProbeUser $user
}
"failed: $($script:failed)"
