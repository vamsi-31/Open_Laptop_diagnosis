# ============================================================
# ZenDiag Orchestrator: PowerCfg Energy Analysis
# Read-only 15-second power drain analysis via powercfg /energy.
# ============================================================

function Invoke-PowerCfgAnalysis {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)] $Logger,
        [Parameter(Mandatory)] $Config,
        [Parameter(Mandatory)] $Context
    )

    $duration = $Config.PowerCfg.DurationSeconds
    $Logger.Action('POWERCFG', 'JobStart', 'INFO', "Initiating powercfg /energy, ${duration}-second drain analysis...")

    try {
        $outFile  = $Context.EnergyReportFile
        $PcfgArgs = "/energy /duration $duration /output `"$outFile`""
        $PcfgProc = Start-Process -FilePath 'powercfg.exe' `
                        -ArgumentList $PcfgArgs `
                        -WindowStyle Hidden -Wait -PassThru -ErrorAction Stop
        if (Test-Path -LiteralPath $outFile) {
            $Logger.Action('POWERCFG', 'JobComplete', 'PASS', "Energy report written: $outFile")
        } else {
            $exitCode = $PcfgProc.ExitCode
            $Logger.Action('POWERCFG', 'JobComplete', 'WARNING', "Energy report file not created. Exit code: $exitCode")
        }
    } catch {
        $Logger.Action('POWERCFG', 'JobError', 'ERROR', "powercfg failed: $($_.Exception.Message)")
    }
}
