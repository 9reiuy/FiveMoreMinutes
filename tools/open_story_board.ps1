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

function Test-StudioReady {
    try {
        $r = Invoke-WebRequest -UseBasicParsing -Uri $healthUrl -TimeoutSec 1
        return ($r.StatusCode -eq 200)
    } catch {
        return $false
    }
}

function Open-UrlInBrowser([string]$target) {
    try {
        Start-Process -FilePath $target
        return
    } catch {}
    foreach ($browser in @('msedge.exe', 'chrome.exe', 'firefox.exe')) {
        $b = Get-Command $browser -ErrorAction SilentlyContinue
        if ($b) {
            Start-Process -FilePath $b.Source -ArgumentList $target
            return
        }
    }
    Start-Process explorer.exe -ArgumentList ('"' + $target + '"')
}

$pyExe = Resolve-PythonExe
if ($pyExe -and (Test-Path -LiteralPath $serverScript -PathType Leaf)) {
    if (-not (Test-StudioReady)) {
        $pyArgs = if ($pyExe -match '(?i)\\py\.exe$') {
            @('-3', $serverScript, '--port', "$Port")
        } else {
            @($serverScript, '--port', "$Port")
        }
        if ($NoOpen) {
            & $pyExe @($pyArgs + @('--export-static'))
            Write-Output "OK_STATIC: $htmlPath"
            exit 0
        }
        Start-Process -FilePath $pyExe -ArgumentList $pyArgs -WindowStyle Minimized | Out-Null
        for ($i = 0; $i -lt 30; $i++) {
            Start-Sleep -Milliseconds 150
            if (Test-StudioReady) { break }
        }
    }
    if (Test-StudioReady) {
        if ($NoOpen) {
            Write-Output "OK_LIVE: $baseUrl"
            exit 0
        }
        Open-UrlInBrowser $baseUrl
        exit 0
    }
}

if (-not (Test-Path -LiteralPath $htmlPath -PathType Leaf)) {
    throw "Story Studio could not start and fallback HTML was not found: $htmlPath"
}
if ($NoOpen) {
    Write-Output "OK_FALLBACK: $htmlPath"
    exit 0
}
Open-UrlInBrowser $htmlPath
