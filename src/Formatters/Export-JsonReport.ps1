# ============================================================
# ZenDiag Formatter: JSON Report
# Exports the full diagnostic report as JSON (Depth 10).
# ============================================================

function Export-JsonReport {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)] $Report,
        [Parameter(Mandatory)] [string]$Path,
        [Parameter(Mandatory)] $Logger
    )

    $Logger.Action('OUTPUT', 'JSON', 'INFO', "Writing: $Path")
    try {
        $Report | ConvertTo-Json -Depth 10 |
            Out-File -LiteralPath $Path -Encoding UTF8 -ErrorAction Stop
        $Logger.Action('OUTPUT', 'JSON', 'PASS', 'JSON report written successfully')
    } catch {
        $Logger.Action('OUTPUT', 'JSON', 'ERROR', "JSON write failed: $($_.Exception.Message)")
    }
}
