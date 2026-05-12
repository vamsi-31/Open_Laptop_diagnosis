# ============================================================
# ZenDiag Formatter: Documentation Generators
# Exports project.md and current_status.md
# ============================================================

function Export-ProjectMarkdown {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)] [string]$ScriptRoot,
        [Parameter(Mandatory)] $Config
    )

    $ver = $Config.Version
    $sb = [System.Text.StringBuilder]::new(4096)

    [void]$sb.AppendLine('# ZenDiag - System Diagnostic Suite')
    [void]$sb.AppendLine('')
    [void]$sb.AppendLine("> **Version**: $ver | **Architecture**: SOLID Modular PowerShell | **License**: Read-Only Forensic Tool")
    [void]$sb.AppendLine('')
    [void]$sb.AppendLine('## Overview')
    [void]$sb.AppendLine('')
    [void]$sb.AppendLine('ZenDiag is a zero-touch, read-only diagnostic suite for Windows 10/11 systems with specific')
    [void]$sb.AppendLine('coverage for HP Omen hardware. It queries **9 subsystems** and produces **5 output files** per run.')
    [void]$sb.AppendLine('')
    [void]$sb.AppendLine('## Diagnostic Modules')
    [void]$sb.AppendLine('')
    [void]$sb.AppendLine('| Module | File | Key Checks |')
    [void]$sb.AppendLine('|--------|------|------------|')
    [void]$sb.AppendLine('| CPU | Invoke-CPUDiagnostics.ps1 | Hybrid P+E topology, microcode (Vmin Shift), WHEA events, power throttling |')
    [void]$sb.AppendLine('| Thermal | Invoke-ThermalDiagnostics.ps1 | ACPI thermal zones, trip points, HP fan services |')
    [void]$sb.AppendLine('| Storage | Invoke-StorageDiagnostics.ps1 | NVMe SMART, Samsung PM9A1 firmware audit, StorPort I/O events |')
    [void]$sb.AppendLine('| Memory | Invoke-MemoryDiagnostics.ps1 | Channel mode detection, pool exhaustion, Windows MemDiag results |')
    [void]$sb.AppendLine('| GPU | Invoke-GPUDiagnostics.ps1 | Dual-adapter inventory, driver date disparity, WDDM version, TDR events |')
    [void]$sb.AppendLine('| Battery | Invoke-BatteryDiagnostics.ps1 | ACPI wear calculation, HP Battery Health Manager BIOS policy |')
    [void]$sb.AppendLine('| Windows | Invoke-WindowsHealthDiagnostics.ps1 | OS build, pending reboot (3 keys), WU failures, 0x800F0922 detection |')
    [void]$sb.AppendLine('| Drivers | Invoke-DriverDiagnostics.ps1 | PnP error codes (43, 10, 28, 52), unsigned driver enumeration |')
    [void]$sb.AppendLine('| Security | Invoke-SecurityDiagnostics.ps1 | Secure Boot, Defender RTP, UAC, hosts file integrity, Credential Guard |')
    [void]$sb.AppendLine('')
    [void]$sb.AppendLine('## Architecture (SOLID)')
    [void]$sb.AppendLine('')
    [void]$sb.AppendLine('- **Single Responsibility**: Each module in its own file; logging, config, formatting all separate')
    [void]$sb.AppendLine('- **Open/Closed**: Add modules by dropping a .ps1 file in src/Modules/')
    [void]$sb.AppendLine('- **Dependency Inversion**: Modules receive Logger and Config via parameters (no globals)')
    [void]$sb.AppendLine('- **Interface Segregation**: Formatters are independent (JSON, Text, Issues, ActionLog)')
    [void]$sb.AppendLine('')
    [void]$sb.AppendLine('## How to Run')
    [void]$sb.AppendLine('')
    [void]$sb.AppendLine('**Option 1 (Recommended)**: Double-click `Run.bat` - auto-elevates, auto-configures, runs everything.')
    [void]$sb.AppendLine('')
    [void]$sb.AppendLine('**Option 2**: Elevated PowerShell: `.\ZenDiag.ps1`')

    $sb.ToString() | Out-File -LiteralPath (Join-Path $ScriptRoot 'project.md') -Encoding UTF8 -Force
}

function Export-CurrentStatusMarkdown {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)] [string]$ScriptRoot,
        [Parameter(Mandatory)] $Report,
        [Parameter(Mandatory)] $Logger,
        [Parameter(Mandatory)] $Context
    )

    $IssuesLog     = $Logger.GetIssuesLog()
    $CriticalCount = @($IssuesLog | Where-Object { $_ -match '^\[CRITICAL\]' }).Count
    $WarningCount  = @($IssuesLog | Where-Object { $_ -match '^\[WARNING\]' }).Count
    $InfoCount     = @($IssuesLog | Where-Object { $_ -match '^\[INFO\]' }).Count

    $OverallStatus = if ($CriticalCount -gt 0) { 'CRITICAL ISSUES DETECTED' }
                     elseif ($WarningCount -gt 0) { 'WARNINGS PRESENT' }
                     else { 'ALL SYSTEMS HEALTHY' }

    $sb = [System.Text.StringBuilder]::new(4096)

    [void]$sb.AppendLine('# ZenDiag - Current System Status')
    [void]$sb.AppendLine('')
    $runTime = $Context.StartTime.ToString('yyyy-MM-dd HH:mm:ss')
    [void]$sb.AppendLine("> **Last Run**: $runTime | **Host**: $($Report.HostName)")
    [void]$sb.AppendLine('')
    [void]$sb.AppendLine("## $OverallStatus")
    [void]$sb.AppendLine('')
    [void]$sb.AppendLine('| Severity | Count |')
    [void]$sb.AppendLine('|----------|-------|')
    [void]$sb.AppendLine("| Critical | $CriticalCount |")
    [void]$sb.AppendLine("| Warning | $WarningCount |")
    [void]$sb.AppendLine("| Info | $InfoCount |")
    [void]$sb.AppendLine("| **Total** | **$($IssuesLog.Count)** |")
    [void]$sb.AppendLine('')
    [void]$sb.AppendLine('## Module Health Dashboard')
    [void]$sb.AppendLine('')
    [void]$sb.AppendLine('| Module | Status | Key Finding |')
    [void]$sb.AppendLine('|--------|--------|-------------|')

    # CPU
    $s = if ($Report.CPU.WHEAErrors_30Days -gt 0) { 'Warning' } else { 'Healthy' }
    [void]$sb.AppendLine("| CPU | $s | $($Report.CPU.Processor) - Microcode: $($Report.CPU.MicrocodeVersion) |")

    # Thermal
    $s = if ($Report.Thermal.MaxTemperatureC -gt 90) { 'Hot' } else { 'Normal' }
    [void]$sb.AppendLine("| Thermal | $s | Max: $($Report.Thermal.MaxTemperatureC)C |")

    # Storage
    $s = if ($Report.Storage.StorPortErrors -gt 0) { 'I/O Events' } else { 'Healthy' }
    [void]$sb.AppendLine("| Storage | $s | $($Report.Storage.Drives.Count) drive(s), $($Report.Storage.StorPortErrors) I/O events |")

    # Memory
    $s = if ($Report.Memory.PoolExhaustionEvents -gt 0) { 'Pool Exhaustion' } else { 'Healthy' }
    [void]$sb.AppendLine("| Memory | $s | $($Report.Memory.TotalGB) GB |")

    # GPU
    $s = if ($Report.GPU.TDREvents -gt 0) { 'TDR Crashes' } else { 'Stable' }
    [void]$sb.AppendLine("| GPU | $s | $($Report.GPU.Adapters.Count) adapter(s), $($Report.GPU.TDREvents) TDR events |")

    # Battery
    $s = if ($Report.Battery.WearPercent -gt 25) { 'Worn' } elseif ($Report.Battery.WearPercent -gt 0) { 'Good' } else { 'N/A' }
    [void]$sb.AppendLine("| Battery | $s | Health: $($Report.Battery.HealthPercent)%, Wear: $($Report.Battery.WearPercent)% |")

    # Windows
    $s = if ($Report.Windows.PendingReboot) { 'Reboot Pending' } else { 'Healthy' }
    [void]$sb.AppendLine("| Windows | $s | Build $($Report.Windows.BuildNumber) ($($Report.Windows.DisplayVersion)) |")

    # Drivers
    $s = if ($Report.Drivers.FailedDevices.Count -gt 0) { 'Failures' } else { 'Clean' }
    [void]$sb.AppendLine("| Drivers | $s | $($Report.Drivers.FailedDevices.Count) failed, $($Report.Drivers.UnsignedDrivers) unsigned |")

    # Security
    $s = if ($Report.Security.DefenderRTPEnabled -eq $false) { 'Unprotected' } else { 'Secured' }
    [void]$sb.AppendLine("| Security | $s | SecureBoot: $($Report.Security.SecureBoot), RTP: $($Report.Security.DefenderRTPEnabled) |")

    [void]$sb.AppendLine('')
    [void]$sb.AppendLine('## Output Location')
    [void]$sb.AppendLine('')
    [void]$sb.AppendLine("``$($Context.OutFolder)``")
    [void]$sb.AppendLine('')
    [void]$sb.AppendLine('---')
    [void]$sb.AppendLine("*Auto-generated by ZenDiag v$($Report.ScriptVersion)*")

    $sb.ToString() | Out-File -LiteralPath (Join-Path $ScriptRoot 'current_status.md') -Encoding UTF8 -Force
}
