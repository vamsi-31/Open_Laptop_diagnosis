# ============================================================
# ZenDiag Module: Battery Diagnostics
# Li-ion wear calculation and HP Battery Health Manager policy.
# ============================================================

function Invoke-BatteryDiagnostics {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)] $Logger,
        [Parameter(Mandatory)] $Config
    )

    $Logger.Action('BATTERY', 'Initialization', 'INFO', 'Starting Li-ion wear calculation and HP Battery Health Manager policy analysis')

    $BatResult = [ordered]@{
        DesignCapacitymWh     = 0
        FullChargeCapacitymWh = 0
        HealthPercent         = 0
        WearPercent           = 0
        CurrentChargeMWh      = 0
        ChargingStatus        = 'Unknown'
        HPBatteryManager      = 'Unknown'
        DataSource            = 'None'
    }

    try {
        # Primary source: root\wmi ACPI battery WMI classes
        $Logger.Action('BATTERY', 'WMI_Query', 'INFO', 'Querying root\wmi BatteryStaticData and BatteryFullChargedCapacity')
        $BatStatic = Get-CimInstance -Namespace 'root\wmi' -ClassName 'BatteryStaticData' `
                        -OperationTimeoutSec 10 -ErrorAction SilentlyContinue | Select-Object -First 1
        $BatFull   = Get-CimInstance -Namespace 'root\wmi' -ClassName 'BatteryFullChargedCapacity' `
                        -OperationTimeoutSec 10 -ErrorAction SilentlyContinue | Select-Object -First 1

        if ($BatStatic -and $BatFull) {
            $BatResult.DesignCapacitymWh     = $BatStatic.DesignedCapacity
            $BatResult.FullChargeCapacitymWh = $BatFull.FullChargedCapacity
            $BatResult.DataSource            = 'root\wmi (BatteryStaticData / BatteryFullChargedCapacity)'

            if ($BatResult.DesignCapacitymWh -gt 0) {
                $BatResult.HealthPercent = [math]::Round(($BatResult.FullChargeCapacitymWh / $BatResult.DesignCapacitymWh) * 100, 2)
                $BatResult.WearPercent   = [math]::Round(100 - $BatResult.HealthPercent, 2)
            }
        } else {
            # Fallback: Win32_Battery
            $Logger.Action('BATTERY', 'WMI_Fallback', 'WARNING', 'root\wmi ACPI battery classes unavailable; falling back to Win32_Battery')
            $WinBat = Get-CimInstance -ClassName 'Win32_Battery' -OperationTimeoutSec 10 -ErrorAction SilentlyContinue | Select-Object -First 1
            if ($WinBat) {
                $BatResult.ChargingStatus = switch ($WinBat.BatteryStatus) {
                    1  { 'Discharging' }   2  { 'On AC Power' }     3  { 'Fully Charged' }
                    4  { 'Low' }           5  { 'Critical' }        6  { 'Charging' }
                    7  { 'Charging/High' } 8  { 'Charging/Low' }    9  { 'Charging/Critical' }
                    10 { 'Undefined' }     11 { 'Partially Charged' }
                    default { "BatteryStatus code: $($WinBat.BatteryStatus)" }
                }
                $BatResult.DataSource = 'Win32_Battery (fallback, capacity wear unavailable)'
            }
        }

        # Current charge level
        $BatStatus = Get-CimInstance -Namespace 'root\wmi' -ClassName 'BatteryStatus' `
                        -OperationTimeoutSec 10 -ErrorAction SilentlyContinue | Select-Object -First 1
        if ($BatStatus) {
            $BatResult.CurrentChargeMWh = $BatStatus.RemainingCapacity
            $BatResult.ChargingStatus   = if ($BatStatus.Charging)     { 'Charging' }
                                          elseif ($BatStatus.Discharging) { 'Discharging' }
                                          else { 'AC connected (not charging)' }
        }

        # Wear thresholds
        if ($BatResult.WearPercent -gt $Config.Battery.WearWarningPercent) {
            $Logger.Issue($Config.Severity.Warning, 'BATTERY',
                "Battery has lost $($BatResult.WearPercent)% of original capacity (health: $($BatResult.HealthPercent)%).",
                'Run HP Battery Check in HP Support Assistant. Contact HP support for replacement if needed.')
        } elseif ($BatResult.WearPercent -gt $Config.Battery.WearInfoPercent) {
            $desc = "Battery health is $($BatResult.HealthPercent)% - normal degradation for 1-2 year old laptop."
            $rec  = 'Enable HP Battery Health Manager in BIOS (F10 at boot).'
            $Logger.Issue($Config.Severity.Info, 'BATTERY', $desc, $rec)
        }

        # HP InstrumentedBIOS - Battery Health Manager
        $Logger.Action('BATTERY', 'WMI_Query', 'INFO', 'Querying root\hp\instrumentedBIOS for Battery Health Manager setting')
        try {
            $HPBios = Get-CimInstance -Namespace 'root\hp\instrumentedBIOS' -ClassName 'HP_BIOSSetting' `
                        -Filter "Name='Battery Health Manager'" -OperationTimeoutSec 10 -ErrorAction Stop | Select-Object -First 1
            if ($HPBios) {
                $BatResult.HPBatteryManager = $HPBios.Value
                $Logger.Action('BATTERY', 'HPBIOSCheck', 'INFO', "HP Battery Health Manager: $($BatResult.HPBatteryManager)")
                if ($BatResult.HPBatteryManager -match 'Let HP manage|Auto|Adaptive') {
                    $Logger.Action('BATTERY', 'HPBIOSCheck', 'INFO', 'HP Adaptive Battery Optimizer is active. Reported capacity values are modulated by firmware.')
                }
            } else {
                $BatResult.HPBatteryManager = 'Setting not found in HP BIOS namespace'
            }
        } catch {
            $BatResult.HPBatteryManager = "HP BIOS namespace unavailable: $($_.Exception.Message)"
            $Logger.Action('BATTERY', 'HPBIOSCheck', 'WARNING', "HP instrumented BIOS not accessible: $($_.Exception.Message)")
        }

        $Logger.Action('BATTERY', 'DataCollection', 'PASS', "Health: $($BatResult.HealthPercent)% | Wear: $($BatResult.WearPercent)% | Status: $($BatResult.ChargingStatus)")
    } catch {
        $Logger.Action('BATTERY', 'Error', 'ERROR', $_.Exception.Message)
    }

    return $BatResult
}
