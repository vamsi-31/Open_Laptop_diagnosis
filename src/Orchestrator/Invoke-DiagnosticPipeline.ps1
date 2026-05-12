# ============================================================
# ZenDiag Orchestrator: Diagnostic Pipeline
# Executes all diagnostic modules with progress tracking.
# Auto-discovers modules from src/Modules/ directory.
# ============================================================

function Invoke-DiagnosticPipeline {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)] $Logger,
        [Parameter(Mandatory)] $Config,
        [Parameter(Mandatory)] $Context
    )

    # Build final report header
    $FinalReport = [ordered]@{
        ScriptVersion = $Config.Version
        Timestamp     = $Context.StartTime.ToString('o')   # ISO 8601
        HostName      = $env:COMPUTERNAME
        UserName      = $env:USERNAME
    }

    # Module execution map — ordered for deterministic progress display
    $ModuleMap = [ordered]@{
        CPU      = { Invoke-CPUDiagnostics          -Logger $Logger -Config $Config }
        Thermal  = { Invoke-ThermalDiagnostics      -Logger $Logger -Config $Config }
        Storage  = { Invoke-StorageDiagnostics      -Logger $Logger -Config $Config }
        Memory   = { Invoke-MemoryDiagnostics       -Logger $Logger -Config $Config }
        GPU      = { Invoke-GPUDiagnostics          -Logger $Logger -Config $Config }
        Battery  = { Invoke-BatteryDiagnostics      -Logger $Logger -Config $Config }
        Windows  = { Invoke-WindowsHealthDiagnostics -Logger $Logger -Config $Config }
        Drivers  = { Invoke-DriverDiagnostics       -Logger $Logger -Config $Config }
        Security = { Invoke-SecurityDiagnostics     -Logger $Logger -Config $Config }
    }

    # Execute modules with progress bar
    $ModIdx = 0
    foreach ($ModName in $ModuleMap.Keys) {
        $ModIdx++
        $Pct = [int](($ModIdx / $ModuleMap.Count) * 100)
        Write-Progress -Activity 'ZenDiag v4.0.0' `
                       -Status "[$ModIdx / $($ModuleMap.Count)] $ModName" `
                       -PercentComplete $Pct

        try {
            $FinalReport[$ModName] = & $ModuleMap[$ModName]
        } catch {
            $Logger.Action($ModName, 'PipelineError', 'ERROR',
                "Module '$ModName' threw an unhandled exception: $($_.Exception.Message)")
            $FinalReport[$ModName] = [ordered]@{ Error = $_.Exception.Message }
        }
    }
    Write-Progress -Activity 'ZenDiag v4.0.0' -Completed

    return $FinalReport
}
