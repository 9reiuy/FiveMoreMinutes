# Dot-source from a test launcher. Keep one lease for the entire run, including
# warm-up and repeats. No hooks run inside Godot or in the shipped game.
function Test-FmmPrivateCacheRoot([string]$AppData) {
    $runtime = [IO.Path]::GetFullPath((Join-Path $PSScriptRoot '..\.runtime')) + '\'
    if (-not $AppData.StartsWith($runtime, [StringComparison]::OrdinalIgnoreCase)) { return $false }
    $relative = $AppData.Substring($runtime.Length)
    if ($relative -notmatch '\\' -or $relative -match '(^|\\)(player|user_data|screen_wall_play)(\\|$)') { return $false }
    for ($dir = [IO.DirectoryInfo]::new($AppData); $null -ne $dir; $dir = $dir.Parent) {
        if (-not $dir.Exists -or ($dir.Attributes -band [IO.FileAttributes]::ReparsePoint)) { return $false }
    }
    return $true
}

function Get-FmmTestCacheFile([string]$AppData) {
    # Only the layouts produced by Godot 4 Forward+ on Windows. Never recurse
    # through arbitrary test output, or follow links inside a cache.
    $gameName = 'Five Minutes More' + [char]0x6539 + [char]0x7248
    foreach ($profile in @("Godot\app_userdata\$gameName", 'Godot\app_userdata\FiveMinuteMore Prologue', 'FiveMinuteMorePrologue')) {
        $root = [IO.DirectoryInfo]::new($AppData)
        foreach ($part in $profile.Split('\')) {
            $root = [IO.DirectoryInfo]::new([IO.Path]::Combine($root.FullName, $part))
            if (-not $root.Exists -or ($root.Attributes -band [IO.FileAttributes]::ReparsePoint)) { $root = $null; break }
        }
        if ($null -eq $root) { continue }
        foreach ($cache in $root.EnumerateDirectories()) {
            if ($cache.Attributes -band [IO.FileAttributes]::ReparsePoint) { continue }
            if ($cache.Name -eq 'vulkan') {
                foreach ($file in $cache.EnumerateFiles('pipelines.forward_plus.*.cache')) {
                    if ($file.Name -match '^pipelines\.forward_plus\.[\w.-]+\.cache$') { $file }
                }
            } elseif ($cache.Name -eq 'shader_cache') {
                foreach ($shader in $cache.EnumerateDirectories('*ShaderRD')) {
                    if ($shader.Attributes -band [IO.FileAttributes]::ReparsePoint) { continue }
                    foreach ($key in $shader.EnumerateDirectories()) {
                        if ($key.Name -notmatch '^[a-f0-9]{64}$' -or ($key.Attributes -band [IO.FileAttributes]::ReparsePoint)) { continue }
                        foreach ($file in $key.EnumerateFiles('*.vulkan.cache')) {
                            if ($file.Name -match '^[a-f0-9]{40}\.vulkan\.cache$') { $file }
                        }
                    }
                }
            }
        }
    }
}

function Start-FmmTestCache {
    if (-not $env:APPDATA) { return }
    $app = [IO.Path]::GetFullPath($env:APPDATA).TrimEnd('\')
    if (-not (Test-FmmPrivateCacheRoot $app)) { return }
    # Exclusive, auto-removed lock. Never open or overwrite a pre-existing lock.
    $lockPath = [IO.Path]::Combine($app, '.fmm-render-cache.lock')
    $lease = [IO.FileStream]::new($lockPath, [IO.FileMode]::CreateNew, [IO.FileAccess]::ReadWrite,
        [IO.FileShare]::None, 4096, [IO.FileOptions]::DeleteOnClose)
    try {
        $existing = [Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
        foreach ($file in (Get-FmmTestCacheFile $app)) { [void]$existing.Add($file.FullName) }
        return [pscustomobject]@{ AppData = $app; Lease = $lease; Existing = $existing }
    } catch {
        $lease.Dispose()
        throw
    }
}

function Complete-FmmTestCache {
    param($Session, [Diagnostics.Process]$Process, [switch]$Synchronous)
    if ($null -eq $Session -or -not $Session.Lease.CanWrite) { return }
    $count = 0
    [long]$bytes = 0
    try {
        # Only use -Synchronous after the last foreground native command returns.
        if ($null -ne $Process) {
            if (-not $Process.HasExited) { Write-Warning 'Test still running. Preserving its cache.'; return }
        } elseif (-not $Synchronous) { return }
        $app = $Session.AppData
        if ($Session.Lease.Name -ne [IO.Path]::Combine($app, '.fmm-render-cache.lock') -or
            -not (Test-FmmPrivateCacheRoot $app)) { return }
        foreach ($file in (Get-FmmTestCacheFile $app)) {
            if ($Session.Existing.Contains($file.FullName)) { continue }
            try {
                $file.Refresh()
                if (-not $file.Exists -or ($file.Attributes -band [IO.FileAttributes]::ReparsePoint) -or $file.LinkType) { continue }
                $length = $file.Length
                $file.Delete()
                $count++
                $bytes += $length
            } catch {
                Write-Warning "Test cache file retained: $($_.Exception.Message)"
            }
        }
        Write-Host "[test-cache] released $count files, $bytes bytes in $app"
    } catch {
        Write-Warning "Test cache cleanup skipped: $($_.Exception.Message)"
    } finally {
        $Session.Lease.Dispose()
    }
}
