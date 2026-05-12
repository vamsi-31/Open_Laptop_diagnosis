# ============================================================
# ZenDiag Module: CPU Diagnostics
# CPU architecture, hybrid topology, microcode, WHEA analysis.
# ============================================================

function Invoke-CPUDiagnostics {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)] $Logger,
        [Parameter(Mandatory)] $Config
    )

    $Logger.Action('CPU', 'Initialization', 'INFO', 'Starting CPU architecture, hybrid topology, microcode, and WHEA analysis')

    $CPUResult = [ordered]@{
        Processor               = ''
        Architecture            = ''
        PhysicalCores           = 0
        LogicalCores            = 0
        MaxClockMHz             = 0
        HybridArchitecture      = $false
        MicrocodeVersion        = ''
        MicrocodeInt            = 0
        WHEAErrors_30Days       = 0
        WHEAEventSummary        = @()
        PowerThrottleEvents_30d = 0
    }

    try {
        $Logger.Action('CPU', 'WMI_Query', 'INFO', 'Querying Win32_Processor')
        $CPU = Get-CimInstance -ClassName Win32_Processor -OperationTimeoutSec 15 -ErrorAction Stop |
               Select-Object -First 1

        $CPUResult.Processor    = $CPU.Name.Trim()
        $CPUResult.Architecture = switch ($CPU.Architecture) {
            0  { 'x86' }  5  { 'ARM' }  9  { 'x64' }  12 { 'ARM64' }
            default { "Unknown ($($CPU.Architecture))" }
        }
        $CPUResult.PhysicalCores = $CPU.NumberOfCores
        $CPUResult.LogicalCores  = $CPU.NumberOfLogicalProcessors
        $CPUResult.MaxClockMHz   = $CPU.MaxClockSpeed

        # Hybrid detection
        $CPUResult.HybridArchitecture = (
            ($CPUResult.LogicalCores -ne $CPUResult.PhysicalCores * 2) -or
            ($CPUResult.Processor -match $Config.CPU.HybridCPUPattern)
        )
        if ($CPUResult.HybridArchitecture) {
            $msg = "Hybrid P+E core architecture: $($CPUResult.PhysicalCores) physical / $($CPUResult.LogicalCores) logical cores"
            $Logger.Action('CPU', 'Topology', 'INFO', $msg)
        }

        # --- Microcode version from registry ---
        $Logger.Action('CPU', 'Registry_Read', 'INFO', 'Reading microcode patch level from registry')
        $RegPath = 'HKLM:\HARDWARE\DESCRIPTION\System\CentralProcessor\0'
        $MicrocodeRaw = $null
        try {
            $MicrocodeRaw = Get-ItemPropertyValue -LiteralPath $RegPath -Name 'Update Revision' -ErrorAction Stop
        } catch {
            $Logger.Action('CPU', 'Registry_Read', 'WARNING', "Could not read Update Revision: $($_.Exception.Message)")
        }

        if ($MicrocodeRaw -and $MicrocodeRaw.Count -ge 8) {
            $MicrocodeInt = [BitConverter]::ToUInt32([byte[]]$MicrocodeRaw, 4)
            $CPUResult.MicrocodeVersion = '0x{0:X}' -f $MicrocodeInt
            $CPUResult.MicrocodeInt     = $MicrocodeInt
            $minHex = '0x' + $Config.CPU.MicrocodeMinimum.ToString('X')
            $recHex = '0x' + $Config.CPU.MicrocodeRecommended.ToString('X')

            if ($MicrocodeInt -lt $Config.CPU.MicrocodeMinimum) {
                $desc = "Microcode ($($CPUResult.MicrocodeVersion)) is BELOW $minHex, the minimum Vmin Shift Instability mitigation for Raptor Lake."
                $rec  = 'Update HP BIOS to the latest F-series revision. HP encapsulates Intel microcode patches in BIOS updates.'
                $Logger.Issue($Config.Severity.Critical, 'CPU', $desc, $rec)
            } elseif ($MicrocodeInt -lt $Config.CPU.MicrocodeRecommended) {
                $desc = "Microcode ($($CPUResult.MicrocodeVersion)) has partial Vmin mitigation but predates the hardened $recHex revision."
                $Logger.Issue($Config.Severity.Warning, 'CPU', $desc, 'Check HP Support for a newer BIOS update.')
            } else {
                $Logger.Action('CPU', 'MicrocodeCheck', 'PASS', "Microcode $($CPUResult.MicrocodeVersion) meets or exceeds $recHex threshold")
            }
        } elseif ($null -ne $MicrocodeRaw) {
            $CPUResult.MicrocodeVersion = 'Unreadable (fewer than 8 bytes returned)'
        } else {
            $CPUResult.MicrocodeVersion = 'Unavailable'
        }

        # --- WHEA Machine Check events ---
        $ids = $Config.CPU.WHEAEventIds -join ','
        $Logger.Action('CPU', 'EventLog_Scan', 'INFO', "Scanning System log for WHEA-Logger events (IDs $ids)")
        $WHEAFilter = @{
            LogName      = 'System'
            ProviderName = 'Microsoft-Windows-WHEA-Logger'
            Id           = $Config.CPU.WHEAEventIds
            StartTime    = $Config.LookbackDate
        }
        $WHEAEvents = Get-WinEvent -FilterHashtable $WHEAFilter -MaxEvents $Config.CPU.WHEAMaxEvents -ErrorAction SilentlyContinue
        $CPUResult.WHEAErrors_30Days = if ($WHEAEvents) { @($WHEAEvents).Count } else { 0 }

        if ($CPUResult.WHEAErrors_30Days -gt 0) {
            $CPUResult.WHEAEventSummary = @(
                $WHEAEvents | Group-Object -Property Id |
                ForEach-Object { "ID $($_.Name): $($_.Count) occurrence(s)" }
            )
            $VminSignature = $WHEAEvents | Where-Object { $_.Id -in $Config.CPU.VminSignatureIds }
            if ($VminSignature) {
                $desc = "Found $($CPUResult.WHEAErrors_30Days) WHEA events including Cache Hierarchy (ID 18) or TLB (ID 19) errors, signatures of Raptor Lake Vmin Shift Instability."
                $rec  = 'Back up all data immediately. Run Intel Processor Diagnostic Tool. Contact HP support for possible warranty replacement.'
                $Logger.Issue($Config.Severity.Critical, 'CPU', $desc, $rec)
            } else {
                $desc = "Found $($CPUResult.WHEAErrors_30Days) WHEA hardware error events (no cache/TLB pattern). May indicate correctable ECC events."
                $rec  = 'Monitor WHEA event frequency. If count increases over 7 days, escalate to hardware diagnostics.'
                $Logger.Issue($Config.Severity.Warning, 'CPU', $desc, $rec)
            }
        }

        # --- Power limit throttle events ---
        $Logger.Action('CPU', 'EventLog_Scan', 'INFO', "Scanning for Kernel-Power throttle events (ID $($Config.CPU.PowerThrottleEventId))")
        $PwrFilter = @{
            LogName      = 'System'
            ProviderName = 'Microsoft-Windows-Kernel-Power'
            Id           = @($Config.CPU.PowerThrottleEventId)
            StartTime    = $Config.LookbackDate
        }
        $PwrEvents = Get-WinEvent -FilterHashtable $PwrFilter -MaxEvents $Config.CPU.PowerThrottleMax -ErrorAction SilentlyContinue
        $CPUResult.PowerThrottleEvents_30d = if ($PwrEvents) { @($PwrEvents).Count } else { 0 }
        if ($CPUResult.PowerThrottleEvents_30d -gt $Config.CPU.PowerThrottleWarnThreshold) {
            $desc = "Excessive power-limit throttle events: $($CPUResult.PowerThrottleEvents_30d) in $($Config.EventLogLookbackDays) days. Hitting PL1/PL2 power budgets."
            $rec  = "In HP OMEN Gaming Hub, switch thermal profile to Performance. Ensure vents are unobstructed."
            $Logger.Issue($Config.Severity.Warning, 'CPU', $desc, $rec)
        }

        $summary = "Processor: $($CPUResult.Processor) | Microcode: $($CPUResult.MicrocodeVersion) | WHEA Events: $($CPUResult.WHEAErrors_30Days)"
        $Logger.Action('CPU', 'DataCollection', 'PASS', $summary)
    } catch {
        $Logger.Action('CPU', 'Error', 'ERROR', $_.Exception.Message)
    }

    return $CPUResult
}
