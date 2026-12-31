@echo off
setlocal
rem Choose a local Tomcat application URL that accepts a read-only GET.
if not defined TOMCAT_CHECK_URL set "TOMCAT_CHECK_URL=http://localhost:8080/"
if not defined TOMCAT_EXPECT_STATUS set "TOMCAT_EXPECT_STATUS=200"
rem Set to 1 for a local JVM deadlock check (direct connector and JDK required).
if not defined TOMCAT_CHECK_JVM set "TOMCAT_CHECK_JVM=0"

set "TOMCAT_CHECK_FILE=%~f0"
set "TOMCAT_CHECK_MODE=%~1"
powershell.exe -NoProfile -Command "$s=[IO.File]::ReadAllText($env:TOMCAT_CHECK_FILE); $body=$s.Substring($s.LastIndexOf([char]10+'# PowerShell body')+1); & ([scriptblock]::Create($body))"
exit /b %errorlevel%

# PowerShell body
$ErrorActionPreference = 'Stop'

function Test-TomcatEndpoint {
    $url = [uri]$env:TOMCAT_CHECK_URL
    if (!$url.IsAbsoluteUri -or $url.Scheme -notin 'http','https') {
        throw 'Set TOMCAT_CHECK_URL to an absolute HTTP or HTTPS URL.'
    }
    $expected = [int]$env:TOMCAT_EXPECT_STATUS
    if ($expected -lt 100 -or $expected -gt 599) { throw 'Expected HTTP status must be 100-599.' }
    if ($env:TOMCAT_CHECK_JVM -notin '0','1') { throw 'Set TOMCAT_CHECK_JVM to 0 or 1.' }

    if ($env:TOMCAT_CHECK_JVM -eq '1') {
        if (!$url.IsLoopback) { throw 'JVM inspection requires a loopback URL.' }
        $listeners = @(Get-NetTCPConnection -State Listen | Where-Object LocalPort -eq $url.Port |
            Select-Object -ExpandProperty OwningProcess -Unique)
        if (!$listeners.Count) { throw "No local listener on port $($url.Port)." }
        if ($listeners.Count -ne 1) { throw 'Multiple processes listen on this port.' }

        $jstack = $null
        if ($env:JAVA_HOME) {
            $candidate = Join-Path $env:JAVA_HOME.Trim([char]34) 'bin\jstack.exe'
            if (Test-Path -LiteralPath $candidate -PathType Leaf) { $jstack = $candidate }
        }
        if (!$jstack) { $jstack = (Get-Command jstack.exe -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1).Source }
        if (!$jstack) { throw 'Cannot find jstack.exe. Check JAVA_HOME or PATH.' }
        $dump = & $jstack -l $listeners[0]
        if ($LASTEXITCODE -ne 0 -or !($dump -match 'Full thread dump')) { throw 'Could not inspect the listener JVM.' }
        if ($dump -match '^Found .*deadlock') { 'DEADLOCK - JVM reported a deadlock.'; return }
        'JVM - no deadlock detected.'
    }

    $request = [Net.HttpWebRequest]::Create($url)
    $request.Timeout = 3000
    $request.AllowAutoRedirect = $false
    if ($url.IsLoopback) { $request.Proxy = $null }
    try { $response = $request.GetResponse() }
    catch [Net.WebException] {
        $response = $_.Exception.Response
        if (!$response) { throw $_.Exception.Message }
    }
    try {
        $status = [int]$response.StatusCode
        if ($status -eq $expected) { "ENDPOINT READY - $url  [HTTP $status]" }
        else { "UNEXPECTED RESPONSE - $url  [HTTP $status, expected $expected]" }
    } finally { $response.Close() }
}

do {
    try { Test-TomcatEndpoint } catch { "UNCONFIRMED - $($_.Exception.Message)" }
    if ($env:TOMCAT_CHECK_MODE -eq '--no-pause') { break }
    $answer = Read-Host 'Enter = check again, q = quit'
} while ($answer -ne 'q')
