# Isolated fixtures only. Run with -CheckLinks on a volume supporting NTFS links.
param([switch]$CheckLinks)
$ErrorActionPreference = 'Stop'
$project = Split-Path $PSScriptRoot -Parent
. (Join-Path $project 'tools\test_render_cache.ps1')
$caseRoot = Join-Path $project ('.runtime\cache_checks\' + [guid]::NewGuid().ToString('N'))
$private = Join-Path $caseRoot 'appdata'
$profile = Join-Path $private ('Godot\app_userdata\Five Minutes More' + [char]0x6539 + [char]0x7248)
$shader = Join-Path $profile ('shader_cache\SceneForwardClusteredShaderRD\' + ('a' * 64))
$active = Join-Path $shader (('0' * 40) + '.vulkan.cache')
$old = Join-Path $shader (('1' * 40) + '.vulkan.cache')
$new = Join-Path $shader (('2' * 40) + '.vulkan.cache')
$pipeline = Join-Path $profile 'vulkan\pipelines.forward_plus.test_gpu.cache'
$prologue = Join-Path $private 'FiveMinuteMorePrologue\vulkan\pipelines.forward_plus.other.cache'
$preserve = @($old, (Join-Path $profile 'save.json'), (Join-Path $profile 'game_settings.cfg'),
    (Join-Path $profile 'logs\godot.log'), (Join-Path $profile 'performance_runs\frames.csv'),
    (Join-Path $caseRoot 'camera.png'), (Join-Path $profile 'vulkan\unrelated.cache'),
    (Join-Path $profile 'vulkan\pipelines.forward_plus.test_gpu.cache.bak'),
    (Join-Path $shader 'notes.cache'), (Join-Path $caseRoot 'another_run\vulkan\pipelines.forward_plus.test_gpu.cache'))
function New-CacheFixture([string]$Path) {
    [void][IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($Path))
    [IO.File]::WriteAllText($Path, 'fixture')
}
$original = $env:APPDATA
$session = $null
$junction = $null
try {
    $env:APPDATA = $private
    New-CacheFixture $old
    if (Test-FmmPrivateCacheRoot $project) { throw 'Outside runtime accepted' }
    foreach ($name in @('user_data','player','screen_wall_play')) {
        $play = Join-Path $caseRoot "$name\appdata"
        [void][IO.Directory]::CreateDirectory($play)
        if (Test-FmmPrivateCacheRoot $play) { throw "Playable profile accepted: $play" }
    }
    $session = Start-FmmTestCache
    if ($null -eq $session) { throw 'No session' }
    $busy = $false
    try { $other = Start-FmmTestCache } catch [IO.IOException] { $busy = $true }
    if (-not $busy) { throw 'Second owner accepted' }
    New-CacheFixture $active
    Complete-FmmTestCache $session ([Diagnostics.Process]::GetCurrentProcess()) -WarningAction SilentlyContinue
    if (-not [IO.File]::Exists($active)) { throw 'Running test lost its cache' }
    $session = Start-FmmTestCache
    $preserve += $active
    foreach ($item in $preserve) { New-CacheFixture $item }
    foreach ($item in @($pipeline,$new,$prologue)) { New-CacheFixture $item }
    if ($CheckLinks) {
        $hard = Join-Path $profile 'vulkan\pipelines.forward_plus.linked.cache'
        $linked = Join-Path $caseRoot 'outside'
        $file = Join-Path $linked (('4' * 40) + '.vulkan.cache')
        New-CacheFixture $file
        $null = New-Item -ItemType HardLink -Path $hard -Target $preserve[1]
        $junction = Join-Path (Split-Path $shader -Parent) ('b' * 64)
        $null = New-Item -ItemType Junction -Path $junction -Target $linked
        $preserve += @($hard,$file)
    }
    # Simulate the end of a synchronous batch.
    Complete-FmmTestCache $session -Synchronous
    foreach ($item in @($pipeline,$new,$prologue)) {
        if ([IO.File]::Exists($item)) { throw "Render cache survived: $item" }
    }
    foreach ($item in $preserve) {
        if ([IO.File]::ReadAllText($item) -ne 'fixture') { throw "Protected file changed: $item" }
    }
    $session = Start-FmmTestCache
    New-CacheFixture $new
    $child = Start-Process -FilePath (Get-Process -Id $PID).Path -ArgumentList '-NoProfile -NonInteractive -Command "exit 7"' -WindowStyle Hidden -PassThru -Wait
    Complete-FmmTestCache $session $child
    if ($child.ExitCode -ne 7 -or [IO.File]::Exists($new)) { throw 'Failure exit was lost or skipped' }
    if (Test-Path -LiteralPath (Join-Path $private '.fmm-render-cache.lock')) { throw 'Lease was not released' }
    Write-Output "PASS render cache lifecycle, protected files=$($preserve.Count), links=$CheckLinks"
} finally {
    Complete-FmmTestCache $session
    $env:APPDATA = $original
    # Discard only our own tiny test fixtures. Never traverse the linked tree.
    if ($junction -and [IO.Directory]::Exists($junction) -and
        ([IO.File]::GetAttributes($junction) -band [IO.FileAttributes]::ReparsePoint)) {
        [IO.Directory]::Delete($junction)
    }
    foreach ($item in ($preserve + @($active,$new,$pipeline,$prologue))) {
        if ($item.StartsWith($caseRoot + '\') -and [IO.File]::Exists($item)) { [IO.File]::Delete($item) }
    }
}
