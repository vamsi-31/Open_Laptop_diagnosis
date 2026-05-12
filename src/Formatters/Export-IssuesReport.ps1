# ============================================================
# ZenDiag Formatter: Issues Report
# Writes the issues-only summary file.
# ============================================================

function Export-IssuesReport {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)] $IssuesLog,
        [Parameter(Mandatory)] [string]$Path,
        [Parameter(Mandatory)] $Logger,
        [Parameter(Mandatory)] $Context
    )

    $Logger.Action('OUTPUT', 'Issues', 'INFO', "Writing: $Path")
    try {
        $HDiv = '=' * 70
        $IssuesHeader = @"
ZenDiag Issues Report — v4.0.0
Generated : $($Context.StartTime.ToString('yyyy-MM-dd HH:mm:ss'))
Host      : $env:COMPUTERNAME
Total Issues : $($IssuesLog.Count)
$HDiv

"@
        $IssuesBody = if ($IssuesLog.Count -eq 0) {
            'No critical anomalies or hardware faults detected.'
        } else {
            $IssuesLog -join "`n`n"
        }
        ($IssuesHeader + $IssuesBody) |
            Out-File -LiteralPath $Path -Encoding UTF8 -ErrorAction Stop
        $Logger.Action('OUTPUT', 'Issues', 'PASS', "$($IssuesLog.Count) issue(s) recorded")
    } catch {
        $Logger.Action('OUTPUT', 'Issues', 'ERROR', "Issues file write failed: $($_.Exception.Message)")
    }
}
