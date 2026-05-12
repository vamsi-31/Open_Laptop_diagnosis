# ============================================================
# ZenDiag Formatter: Human-Readable Text Report
# Builds the full structured forensic report across all modules.
# ============================================================

function Export-TextReport {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)] $Report,
        [Parameter(Mandatory)] $IssuesLog,
        [Parameter(Mandatory)] [string]$Path,
        [Parameter(Mandatory)] $Logger
    )

    $Logger.Action('OUTPUT', 'Report', 'INFO', "Writing: $Path")

    $HDiv = '=' * 70
    $SDiv = '-' * 70

    $sb = [System.Text.StringBuilder]::new(8192)

    # Header
    [void]$sb.AppendLine($HDiv)
    [void]$sb.AppendLine("  ZEN DIAGNOSTIC FORENSIC REPORT")
    [void]$sb.AppendLine("  Generated  : $($Report.Timestamp)")
    [void]$sb.AppendLine("  Host       : $($Report.HostName)")
    [void]$sb.AppendLine("  User       : $($Report.UserName)")
    [void]$sb.AppendLine("  Script     : ZenDiag v$($Report.ScriptVersion)")
    [void]$sb.AppendLine($HDiv)
    [void]$sb.AppendLine('')

    # [1] PROCESSOR
    [void]$sb.AppendLine($SDiv)
    [void]$sb.AppendLine('  [1] PROCESSOR')
    [void]$sb.AppendLine($SDiv)
    [void]$sb.AppendLine("  Model              : $($Report.CPU.Processor)")
    [void]$sb.AppendLine("  Architecture       : $($Report.CPU.Architecture)")
    [void]$sb.AppendLine("  Hybrid (P+E cores) : $($Report.CPU.HybridArchitecture)")
    [void]$sb.AppendLine("  Physical Cores     : $($Report.CPU.PhysicalCores)")
    [void]$sb.AppendLine("  Logical Cores      : $($Report.CPU.LogicalCores)")
    [void]$sb.AppendLine("  Max Clock          : $($Report.CPU.MaxClockMHz) MHz")
    [void]$sb.AppendLine("  Microcode Version  : $($Report.CPU.MicrocodeVersion)")
    [void]$sb.AppendLine("  WHEA Events (30d)  : $($Report.CPU.WHEAErrors_30Days)")
    if ($Report.CPU.WHEAEventSummary.Count -gt 0) {
        foreach ($w in $Report.CPU.WHEAEventSummary) { [void]$sb.AppendLine("    $w") }
    } else { [void]$sb.AppendLine('    None') }
    [void]$sb.AppendLine("  Throttle Events    : $($Report.CPU.PowerThrottleEvents_30d) (last 30 days)")
    [void]$sb.AppendLine('')

    # [2] THERMAL
    [void]$sb.AppendLine($SDiv)
    [void]$sb.AppendLine('  [2] THERMAL')
    [void]$sb.AppendLine($SDiv)
    [void]$sb.AppendLine("  Max Temperature   : $($Report.Thermal.MaxTemperatureC) C")
    [void]$sb.AppendLine("  HP Thermal Svc    : $($Report.Thermal.HPThermalService)")
    [void]$sb.AppendLine("  HP OMEN Hub Svc   : $($Report.Thermal.HPOmenHubService)")
    [void]$sb.AppendLine("  Thermal Zones     ($($Report.Thermal.ThermalZones.Count)):")
    foreach ($Z in $Report.Thermal.ThermalZones) {
        [void]$sb.AppendLine("  * $($Z.Instance): $($Z.CurrentTempC)C | Critical: $($Z.CriticalTripC)C | Margin: $($Z.MarginC)C")
    }
    [void]$sb.AppendLine('')

    # [3] STORAGE
    [void]$sb.AppendLine($SDiv)
    [void]$sb.AppendLine("  [3] STORAGE  ($($Report.Storage.Drives.Count) drives found)")
    [void]$sb.AppendLine($SDiv)
    foreach ($D in $Report.Storage.Drives) {
        [void]$sb.AppendLine("  * $($D.Model) [$($D.BusType)] | $($D.SizeGB) GB | FW: $($D.Firmware) | Health: $($D.HealthStatus) | Wear: $($D.WearLevel)% | Temp: $($D.TemperatureC)C | Power-On: $($D.PowerOnHours)h")
    }
    [void]$sb.AppendLine("  StorPort I/O Errors : $($Report.Storage.StorPortErrors) events (last 30 days)")
    [void]$sb.AppendLine("  SysMain (Superfetch): $($Report.Storage.SysMainState)")
    [void]$sb.AppendLine("  Windows Search      : $($Report.Storage.WinSearchState)")
    [void]$sb.AppendLine('')

    # [4] MEMORY
    [void]$sb.AppendLine($SDiv)
    [void]$sb.AppendLine('  [4] MEMORY')
    [void]$sb.AppendLine($SDiv)
    [void]$sb.AppendLine("  Total Installed  : $($Report.Memory.TotalGB) GB")
    [void]$sb.AppendLine("  Module Count     : $($Report.Memory.Modules)")
    [void]$sb.AppendLine("  Speed            : $($Report.Memory.SpeedMHz) MHz")
    [void]$sb.AppendLine("  Channel Mode     : $($Report.Memory.ChannelMode)")
    [void]$sb.AppendLine("  Detection Method : $($Report.Memory.ChannelDetectionMethod)")
    [void]$sb.AppendLine("  Page File        : $($Report.Memory.PageFileMB) MB")
    [void]$sb.AppendLine("  Pool Exhaustion  : $($Report.Memory.PoolExhaustionEvents) events (last 30 days)")
    [void]$sb.AppendLine("  Last Mem Diag    : $($Report.Memory.LastMemDiagResult)")
    [void]$sb.AppendLine('  Memory Slots:')
    foreach ($S in $Report.Memory.Slots) {
        [void]$sb.AppendLine("  * $($S.DeviceLocator) [$($S.BankLabel)]: $($S.CapacityGB)GB @ $($S.SpeedMHz)MHz | $($S.PartNumber) ($($S.Manufacturer))")
    }
    [void]$sb.AppendLine('')

    # [5] GPU
    [void]$sb.AppendLine($SDiv)
    [void]$sb.AppendLine('  [5] GPU / DISPLAY')
    [void]$sb.AppendLine($SDiv)
    foreach ($A in $Report.GPU.Adapters) {
        [void]$sb.AppendLine("  * $($A.Name) | VRAM: $($A.VRAM_GB) GB | Driver: $($A.DriverVersion) ($($A.DriverDate))")
    }
    [void]$sb.AppendLine("  WDDM Version   : $($Report.GPU.WDDMVersion)")
    [void]$sb.AppendLine("  TDR Events     : $($Report.GPU.TDREvents) (last 30 days)")
    if ($Report.GPU.TDREventList.Count -gt 0) {
        foreach ($t in $Report.GPU.TDREventList) { [void]$sb.AppendLine("    $t") }
    }
    [void]$sb.AppendLine('')

    # [6] BATTERY
    [void]$sb.AppendLine($SDiv)
    [void]$sb.AppendLine('  [6] BATTERY')
    [void]$sb.AppendLine($SDiv)
    [void]$sb.AppendLine("  Design Capacity     : $($Report.Battery.DesignCapacitymWh) mWh")
    [void]$sb.AppendLine("  Full Charge Capacity: $($Report.Battery.FullChargeCapacitymWh) mWh")
    [void]$sb.AppendLine("  Battery Health      : $($Report.Battery.HealthPercent) %")
    [void]$sb.AppendLine("  Battery Wear        : $($Report.Battery.WearPercent) %")
    [void]$sb.AppendLine("  Current Charge      : $($Report.Battery.CurrentChargeMWh) mWh")
    [void]$sb.AppendLine("  Status              : $($Report.Battery.ChargingStatus)")
    [void]$sb.AppendLine("  HP Battery Manager  : $($Report.Battery.HPBatteryManager)")
    [void]$sb.AppendLine("  Data Source         : $($Report.Battery.DataSource)")
    [void]$sb.AppendLine('')

    # [7] WINDOWS HEALTH
    $rebootStr = if ($Report.Windows.PendingRebootReasons.Count -gt 0) { $Report.Windows.PendingRebootReasons -join ', ' } else { 'None' }
    [void]$sb.AppendLine($SDiv)
    [void]$sb.AppendLine('  [7] WINDOWS HEALTH')
    [void]$sb.AppendLine($SDiv)
    [void]$sb.AppendLine("  OS Caption        : $($Report.Windows.Caption)")
    [void]$sb.AppendLine("  Build Number      : $($Report.Windows.BuildNumber)")
    [void]$sb.AppendLine("  Display Version   : $($Report.Windows.DisplayVersion)")
    [void]$sb.AppendLine("  Pending Reboot    : $($Report.Windows.PendingReboot)  [$rebootStr]")
    [void]$sb.AppendLine("  WU Failures (30d) : $($Report.Windows.WinUpdateErrors)")
    [void]$sb.AppendLine("  Error 0x800F0922  : $($Report.Windows.Error0x800F0922Count) occurrences")
    [void]$sb.AppendLine('')

    # [8] DRIVERS
    [void]$sb.AppendLine($SDiv)
    [void]$sb.AppendLine('  [8] DRIVERS')
    [void]$sb.AppendLine($SDiv)
    [void]$sb.AppendLine("  Failed Devices   : $($Report.Drivers.FailedDevices.Count)")
    if ($Report.Drivers.FailedDevices.Count -gt 0) {
        foreach ($f in $Report.Drivers.FailedDevices) { [void]$sb.AppendLine("    * $($f.Name) - Code $($f.ErrorCode): $($f.Meaning)") }
    } else { [void]$sb.AppendLine('    None') }
    [void]$sb.AppendLine("  Unsigned Drivers : $($Report.Drivers.UnsignedDrivers)")
    if ($Report.Drivers.UnsignedSample.Count -gt 0) {
        foreach ($u in $Report.Drivers.UnsignedSample) { [void]$sb.AppendLine("    * $u") }
    }
    [void]$sb.AppendLine('')

    # [9] SECURITY
    [void]$sb.AppendLine($SDiv)
    [void]$sb.AppendLine('  [9] SECURITY')
    [void]$sb.AppendLine($SDiv)
    [void]$sb.AppendLine("  Secure Boot         : $($Report.Security.SecureBoot)")
    [void]$sb.AppendLine("  Defender RTP        : $($Report.Security.DefenderRTPEnabled)")
    [void]$sb.AppendLine("  Defender Version    : $($Report.Security.DefenderVersion)")
    [void]$sb.AppendLine("  Defender Exclusions : $($Report.Security.DefenderExclusionCount)")
    [void]$sb.AppendLine("  UAC Consent Level   : $($Report.Security.UACConsentLevel)")
    $hostsModStr = "$($Report.Security.HostsFileModified) ($($Report.Security.HostsNonDefaultEntries) non-default entries)"
    [void]$sb.AppendLine("  Hosts Modified      : $hostsModStr")
    [void]$sb.AppendLine("  Hosts SHA-256       : $($Report.Security.HostsFileHash)")
    [void]$sb.AppendLine("  Credential Guard    : $($Report.Security.CredentialGuard)")
    [void]$sb.AppendLine('')

    # ISSUES SUMMARY
    [void]$sb.AppendLine($HDiv)
    [void]$sb.AppendLine("  ISSUES SUMMARY  ($($IssuesLog.Count) issue(s) detected)")
    [void]$sb.AppendLine($HDiv)
    if ($IssuesLog.Count -eq 0) {
        [void]$sb.AppendLine('  No anomalies detected. All monitored subsystems are within normal parameters.')
    } else {
        foreach ($issue in $IssuesLog) {
            [void]$sb.AppendLine("  $issue")
            [void]$sb.AppendLine('')
        }
    }
    [void]$sb.AppendLine('')
    [void]$sb.AppendLine($HDiv)
    [void]$sb.AppendLine('  END OF REPORT - ZenDiag v4.0.0')
    [void]$sb.AppendLine($HDiv)

    try {
        $sb.ToString() | Out-File -LiteralPath $Path -Encoding UTF8 -ErrorAction Stop
        $Logger.Action('OUTPUT', 'Report', 'PASS', 'Text report written successfully')
    } catch {
        $Logger.Action('OUTPUT', 'Report', 'ERROR', "Report write failed: $($_.Exception.Message)")
    }
}
