# Live check: repeated HallMonitorStatusStart messages on ONE websocket give ONE first push, and later changes are still pushed. TEST SERVER ONLY.
param([string]$BaseUrl = 'http://localhost:8096', [string]$KeyFile = (Join-Path $env:USERPROFILE '.emby-spike-key'), [int]$Rounds = 8)
. (Join-Path $PSScriptRoot 'Common.ps1')
Initialize-Context -BaseUrl $BaseUrl -KeyFile $KeyFile
$apiKey = 'dedupe-test-key-0123456789abcdef'; $user = $null; $failed = 0
function Check($name, $ok, $detail = '') { if ($ok) { "[PASS] $name $detail" } else { "[FAIL] $name $detail"; $script:failed++ } }
try {
    $user = New-ProbeUser -Name 'we-dedupe' -DeviceId 'we-dedupe-device'
    $cfg = Get-PluginConfig; $cfg.EnableWatchTimeLimiter = $true; $cfg.EnablePublicApi = $true; $cfg.ApiKey = $apiKey
    $cfg | Add-Member -NotePropertyName LimitedUsers -NotePropertyValue @((New-LimitedUserEntry -User $user -DailyMinutes 60)) -Force
    Save-PluginConfig $cfg
    $h = $script:Admin + @{ 'X-HallMonitor-Api-Key' = $apiKey }
    $counts = @()
    # A round counts the pushes in the 1.5 s after the connection is up. The plugin's own 30 s heartbeat can land in that window by chance, so a round is retried once.
    function Count-FirstPushes($n) {
        $log = Join-Path $env:TEMP "dedupe-$n.log"; Remove-Item -LiteralPath $log -ErrorAction SilentlyContinue
        $c = Start-PushClient -Token $script:Admin['X-Emby-Token'] -LogFile $log -PluginKey $apiKey -Starts 5
        for ($w = 0; $w -lt 150 -and -not ((Test-Path -LiteralPath $log) -and (Select-String -LiteralPath $log -Pattern CONNECTED -Quiet)); $w++) { Start-Sleep -Milliseconds 100 }
        Start-Sleep -Milliseconds 1500
        $count = @(Get-StatusPushes $log).Count
        Stop-Process -Id $c.Id -Force -ErrorAction SilentlyContinue; Remove-Item -LiteralPath $log -ErrorAction SilentlyContinue
        return $count
    }
    foreach ($n in 1..$Rounds) {
        $k = Count-FirstPushes $n
        if ($k -ne 1) { $k = Count-FirstPushes $n }
        $counts += $k
    }
    Check "Five Starts on one connection give exactly one first push ($Rounds rounds)" (@($counts | Where-Object { $_ -ne 1 }).Count -eq 0) "counts=$($counts -join ',')"

    $log = Join-Path $env:TEMP 'dedupe-change.log'; Remove-Item -LiteralPath $log -ErrorAction SilentlyContinue
    $c = Start-PushClient -Token $script:Admin['X-Emby-Token'] -LogFile $log -PluginKey $apiKey -Starts 5
    for ($w = 0; $w -lt 60 -and @(Get-StatusPushes $log).Count -lt 1; $w++) { Start-Sleep -Milliseconds 100 }
    Invoke-RestMethod "$($script:Api)/HallMonitor/Public/ExtendTime" -Method Post -Headers $h -ContentType 'application/json' -Body (@{ UserId = $user.Id; Minutes = 5; Source = 'app' } | ConvertTo-Json) | Out-Null
    Start-Sleep 3
    $pushes = @(Get-StatusPushes $log)
    $last = $pushes[-1].Users | Where-Object { $_.UserId -eq $user.Id }
    Check 'A change right after the Starts is still pushed (credit 300 s in the last push)' ($pushes.Count -ge 2 -and $last.CreditSecondsDaily -eq 300) "pushes=$($pushes.Count) credit=$($last.CreditSecondsDaily)"
    Stop-Process -Id $c.Id -Force -ErrorAction SilentlyContinue; Remove-Item -LiteralPath $log -ErrorAction SilentlyContinue

    $log = Join-Path $env:TEMP 'dedupe-one.log'; Remove-Item -LiteralPath $log -ErrorAction SilentlyContinue
    $c = Start-PushClient -Token $script:Admin['X-Emby-Token'] -LogFile $log -PluginKey $apiKey -Starts 1
    Start-Sleep 4; $one = @(Get-StatusPushes $log).Count
    Stop-Process -Id $c.Id -Force -ErrorAction SilentlyContinue; Remove-Item -LiteralPath $log -ErrorAction SilentlyContinue
    Check 'A single Start still gets its first push' ($one -eq 1) "pushes=$one"
} finally {
    try { Reset-PluginState } catch { }
    Remove-ProbeUser $user
}
"failed: $failed"
