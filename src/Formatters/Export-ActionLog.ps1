# ============================================================
# ZenDiag Formatter: Action Log
# Writes the timestamped action ledger to disk.
# ============================================================

function Export-ActionLog {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)] $ActionLog,
        [Parameter(Mandatory)] [string]$Path
    )

    try {
        $ActionLog | Out-File -LiteralPath $Path -Encoding UTF8 -ErrorAction Stop
    } catch {
        Write-Host "[OUTPUT][ActionLog][ERROR] Log write failed: $($_.Exception.Message)" -ForegroundColor Red
    }
}
