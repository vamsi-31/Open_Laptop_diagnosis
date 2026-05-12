# ============================================================
# ZenDiag Module: Thermal Diagnostics
# ACPI thermal zones, trip points, HP service analysis.
# ============================================================

function Invoke-ThermalDiagnostics {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)] $Logger,
        [Parameter(Mandatory)] $Config
    )

    $Logger.Action('THERMAL', 'Initialization', 'INFO', 'Starting ACPI thermal zone, critical trip point, and HP service analysis')

    $ThermalResult = [ordered]@{
        ThermalZones     = [System.Collections.Generic.List[object]]::new()
        MaxTemperatureC  = 0
        HPThermalService = 'Not Found'
        HPOmenHubService = 'Not Found'
    }

    try {
        $Logger.Action('THERMAL', 'WMI_Query', 'INFO', 'Querying root\wmi MSAcpi_ThermalZoneTemperature')
        $TZones = Get-CimInstance -Namespace 'root\wmi' `
                    -ClassName 'MSAcpi_ThermalZoneTemperature' `
                    -OperationTimeoutSec 10 -ErrorAction SilentlyContinue

        if ($TZones) {
            foreach ($Zone in $TZones) {
                $TempC = [math]::Round(($Zone.CurrentTemperature / 10.0) - 273.15, 1)
                $CritC = [math]::Round(($Zone.CriticalTripPoint  / 10.0) - 273.15, 1)

                $ThermalResult.ThermalZones.Add([ordered]@{
                    Instance      = $Zone.InstanceName
                    CurrentTempC  = $TempC
                    CriticalTripC = $CritC
                    MarginC       = [math]::Round($CritC - $TempC, 1)
                })
                if ($TempC -gt $ThermalResult.MaxTemperatureC) {
                    $ThermalResult.MaxTemperatureC = $TempC
                }
            }

            $threshold = $Config.Thermal.MaxTempWarningC
            if ($ThermalResult.MaxTemperatureC -gt $threshold) {
                $desc = "Thermal zone at $($ThermalResult.MaxTemperatureC)C exceeds the ${threshold}C mobile HX operating envelope at time of scan."
                $rec  = 'Clean laptop vents of dust. Reapply thermal compound to CPU/GPU dies. Check HP OMEN Gaming Hub thermal profile.'
                $Logger.Issue($Config.Severity.Warning, 'THERMAL', $desc, $rec)
            }
        } else {
            $Logger.Action('THERMAL', 'WMI_Query', 'WARNING', 'MSAcpi_ThermalZoneTemperature unavailable. EC access may be blocked by firmware.')
        }

        # HP proprietary thermal and gaming services
        foreach ($SvcName in $Config.Thermal.HPServiceNames) {
            $Svc = Get-Service -Name $SvcName -ErrorAction SilentlyContinue
            if ($Svc) {
                $Logger.Action('THERMAL', 'ServiceCheck', 'INFO', "Service '${SvcName}': $($Svc.Status)")
                if ($SvcName -eq 'HPThermalMonitor') {
                    $ThermalResult.HPThermalService = $Svc.Status.ToString()
                }
                if ($SvcName -eq 'OmenGameService') {
                    $ThermalResult.HPOmenHubService = $Svc.Status.ToString()
                }
            }
        }

        $summary = "Zones: $($ThermalResult.ThermalZones.Count) | Max: $($ThermalResult.MaxTemperatureC)C"
        $Logger.Action('THERMAL', 'DataCollection', 'PASS', $summary)
    } catch {
        $Logger.Action('THERMAL', 'Error', 'ERROR', $_.Exception.Message)
    }

    return $ThermalResult
}
