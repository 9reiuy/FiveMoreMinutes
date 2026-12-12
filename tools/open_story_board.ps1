param(
    [switch]$NoOpen,
    [int]$Port = 18790
)
$ErrorActionPreference = 'Stop'
$projectRoot = [IO.Path]::GetFullPath((Join-Path $PSScriptRoot '..'))
$serverScript = Join-Path $projectRoot 'tools\story_studio_server.py'
$htmlPath = Join-Path $projectRoot 'docs\story_board.html'
$baseUrl = "http://127.0.0.1:$Port/"
$healthUrl = "http://127.0.0.1:$Port/api/health"

function Resolve-PythonExe {
    foreach ($name in @('python', 'py')) {
        $cmd = Get-Command $name -ErrorAction SilentlyContinue
        if ($cmd -and $cmd.Source -and ($cmd.Source -notmatch 'WindowsApps')) {
            return $cmd.Source
        }
    }
    $localPy = Get-ChildItem (Join-Path $env:LOCALAPPDATA 'Programs\Python\Python*\python.exe') -ErrorAction SilentlyContinue |
        Sort-Object FullName -Descending | Select-Object -First 1
    if ($localPy) { return $localPy.FullName }
    $cmdFallback = Get-Command python -ErrorAction SilentlyContinue
    if ($cmdFallback) { return $cmdFallback.Source }
    return $null
}

function Get-StudioStatus {
    try {
        $r = Invoke-RestMethod -UseBasicParsing -Uri $healthUrl -TimeoutSec 1 -MaximumRedirection 0
        if ($r.ok -and $r.studio -eq 'FiveMinuteMore') { return $r }
    } catch {
        # Normal before the local server has started.
    }
    return $null
}

function Find-BoardBrowser([string]$name) {
    # Desktop browsers normally register App Paths without joining PATH.
    foreach ($root in 'HKCU:', 'HKLM:') {
        $key = Get-Item -LiteralPath "$root\SOFTWARE\Microsoft\Windows\CurrentVersion\App Paths\$name" -ErrorAction SilentlyContinue
        if ($key) {
            $exe = ([string]$key.GetValue('')).Trim('"')
            if ($exe -and (Test-Path -LiteralPath $exe -PathType Leaf)) { return $exe }
        }
    }
    return (Get-Command $name -CommandType Application -ErrorAction SilentlyContinue).Source
}

function Open-UrlInBrowser([string]$target, $status) {
    Write-Host "正在打开故事线路看板  $target"
    foreach ($name in '', 'chrome.exe', 'msedge.exe', 'firefox.exe') {
        try {
            if ($name) {
                $exe = Find-BoardBrowser $name
                if (-not $exe) { continue }
                Write-Host "正在尝试 $name"
                $browser = Start-Process -FilePath $exe -ArgumentList ('"' + $target + '"') -PassThru
            } else {
                $browser = Start-Process -FilePath $target -PassThru
            }
            if ($null -eq $status.story_reads) {
                # Offline files and older running servers cannot acknowledge a page load.
                if ($browser -and $browser.WaitForExit(1500) -and $browser.ExitCode -ne 0) { continue }
                return
            }
            for ($i = 0; $i -lt 24; $i++) {
                Start-Sleep -Milliseconds 200
                if ((Get-StudioStatus).story_reads -gt $status.story_reads) { return }
                if ($browser -and $browser.HasExited -and $browser.ExitCode -ne 0) { break }
            }
        } catch {
            Write-Warning $_.Exception.Message
        }
    }
    throw "浏览器未能打开看板。请复制以下地址到浏览器打开  $target"
}

$status = Get-StudioStatus
$pyExe = Resolve-PythonExe
if (-not $status -and $pyExe -and (Test-Path -LiteralPath $serverScript -PathType Leaf)) {
    $pyArgs = @($serverScript, '--port', "$Port")
    if ($pyExe -match '(?i)\\py\.exe$') { $pyArgs = @('-3') + $pyArgs }
    if ($NoOpen) {
        & $pyExe @($pyArgs + @('--export-static'))
        if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
        Write-Output "OK_STATIC: $htmlPath"
        exit 0
    }
    try {
        # Start-Process joins the argument array, so preserve spaces in the project path.
        $pyArgs = $pyArgs -replace '^(.+\.py)$', '"$1"'
        $server = Start-Process -FilePath $pyExe -ArgumentList $pyArgs -WindowStyle Hidden -PassThru
        for ($i = 0; $i -lt 30; $i++) {
            Start-Sleep -Milliseconds 150
            $status = Get-StudioStatus
            if ($status -or $server.HasExited) { break }
        }
    } catch {
        Write-Warning $_.Exception.Message
    }
}
if ($status) {
    if ($NoOpen) {
        Write-Output "OK_LIVE: $baseUrl"
        exit 0
    }
    Open-UrlInBrowser $baseUrl $status
    exit 0
}

if (-not (Test-Path -LiteralPath $htmlPath -PathType Leaf)) {
    throw "Story Studio could not start and fallback HTML was not found: $htmlPath"
}
if ($NoOpen) {
    Write-Output "OK_FALLBACK: $htmlPath"
    exit 0
}
Write-Warning "无法连接本机编辑服务 $baseUrl ，将打开离线只读版。"
Open-UrlInBrowser $htmlPath $null
