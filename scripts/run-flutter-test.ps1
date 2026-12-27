# Windows counterpart of run-flutter-test.sh. Keep failure detection in sync.
$ErrorActionPreference = 'Stop'
$PSNativeCommandUseErrorActionPreference = $false
$logFile = [System.IO.Path]::GetTempFileName()
Push-Location (Join-Path (Split-Path -Parent $PSScriptRoot) 'flutter')
try {
    & flutter test @args 2>&1 | Tee-Object -FilePath $logFile
    $status = $LASTEXITCODE
    if ($status -ne 0) { exit $status }

    $failurePattern = 'Building native assets failed|build\.dart returned with exit code|Uncaught (exception|error)|Unhandled exception|Some tests failed|No space left on device|\s\[E\](\s|$)'
    if (Select-String -LiteralPath $logFile -Pattern $failurePattern -Quiet) {
        [Console]::Error.WriteLine('[flutter-test] Flutter reported a test/runtime failure despite a zero exit code.')
        exit 1
    }
    exit 0
} finally {
    Pop-Location
    Remove-Item -LiteralPath $logFile -ErrorAction SilentlyContinue
}
