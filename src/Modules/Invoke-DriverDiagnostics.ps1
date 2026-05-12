# ============================================================
# ZenDiag Module: Driver Diagnostics
# PnP device error code audit and driver signing verification.
# ============================================================

function Invoke-DriverDiagnostics {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)] $Logger,
        [Parameter(Mandatory)] $Config
    )

    $Logger.Action('DRIVERS', 'Initialization', 'INFO', 'Starting PnP device error code audit and driver signing verification')

    $DriverResult = [ordered]@{
        FailedDevices   = [System.Collections.Generic.List[object]]::new()
        UnsignedDrivers = 0
        UnsignedSample  = @()
    }

    try {
        $Logger.Action('DRIVERS', 'WMI_Query', 'INFO', 'Querying Win32_PnPEntity for non-zero ConfigManagerErrorCode')
        $AllDevices = @(Get-CimInstance -ClassName Win32_PnPEntity -OperationTimeoutSec 30 -ErrorAction Stop)
        $BadDevices = $AllDevices | Where-Object { $_.ConfigManagerErrorCode -and $_.ConfigManagerErrorCode -ne 0 }

        foreach ($Dev in $BadDevices) {
            $Code = $Dev.ConfigManagerErrorCode
            $Meaning = if ($Config.Drivers.ErrorCodeMeanings.ContainsKey($Code)) {
                $Config.Drivers.ErrorCodeMeanings[$Code]
            } else {
                "ConfigManager error code $Code"
            }
            $DriverResult.FailedDevices.Add([ordered]@{
                Name      = $Dev.Name
                ErrorCode = $Code
                Meaning   = $Meaning
                DeviceID  = $Dev.DeviceID
            })
            $desc = "Device '$($Dev.Name)' reports failure: $Meaning"
            $rec  = 'Open Device Manager, find this device, Update or Reinstall Driver. For Code 43 on GPU: DDU in safe mode.'
            $Logger.Issue($Config.Severity.Warning, 'DRIVERS', $desc, $rec)
        }

        # Unsigned driver count
        $Logger.Action('DRIVERS', 'WMI_Query', 'INFO', 'Querying Win32_PnPSignedDriver for unsigned drivers')
        $UnsignedDrvs = @(Get-CimInstance -ClassName Win32_PnPSignedDriver -OperationTimeoutSec 30 `
                            -Filter 'IsSigned = FALSE' -ErrorAction SilentlyContinue)
        $DriverResult.UnsignedDrivers = $UnsignedDrvs.Count
        if ($UnsignedDrvs.Count -gt 0) {
            $DriverResult.UnsignedSample = @(
                $UnsignedDrvs | Select-Object -First $Config.Drivers.UnsignedSampleCount |
                ForEach-Object { "$($_.DeviceName) [v$($_.DriverVersion)]" }
            )
            $sampleStr = $DriverResult.UnsignedSample -join '; '
            $desc = "Found $($DriverResult.UnsignedDrivers) unsigned driver(s). Sample: $sampleStr"
            $Logger.Issue($Config.Severity.Info, 'DRIVERS', $desc, 'Review unsigned drivers in Device Manager.')
        }

        $summary = "Failed devices: $($DriverResult.FailedDevices.Count) | Unsigned: $($DriverResult.UnsignedDrivers)"
        $Logger.Action('DRIVERS', 'DataCollection', 'PASS', $summary)
    } catch {
        $Logger.Action('DRIVERS', 'Error', 'ERROR', $_.Exception.Message)
    }

    return $DriverResult
}
