# ============================================================
# ZenDiag Module: Memory Diagnostics
# Physical memory layout, channel mode, diagnostic results.
# ============================================================

function Invoke-MemoryDiagnostics {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)] $Logger,
        [Parameter(Mandatory)] $Config
    )

    $Logger.Action('MEMORY', 'Initialization', 'INFO', 'Starting physical memory layout, channel mode, and diagnostic result analysis')

    $MemResult = [ordered]@{
        TotalGB                = 0
        SpeedMHz               = ''
        Modules                = 0
        ChannelMode            = 'Unknown'
        ChannelDetectionMethod = ''
        Slots                  = [System.Collections.Generic.List[object]]::new()
        PageFileMB             = 0
        PoolExhaustionEvents   = 0
        LastMemDiagResult      = 'No record found'
    }

    try {
        $Logger.Action('MEMORY', 'WMI_Query', 'INFO', 'Querying Win32_PhysicalMemory')
        $MemSticks = @(Get-CimInstance -ClassName Win32_PhysicalMemory -OperationTimeoutSec 15 -ErrorAction Stop)

        $MemResult.TotalGB  = [math]::Round(($MemSticks | Measure-Object -Property Capacity -Sum).Sum / 1GB, 2)
        $MemResult.SpeedMHz = ($MemSticks | Select-Object -ExpandProperty Speed -Unique) -join ', '
        $MemResult.Modules  = $MemSticks.Count

        foreach ($Stick in $MemSticks) {
            $pn = if ($Stick.PartNumber) { $Stick.PartNumber.Trim() } else { 'N/A' }
            $MemResult.Slots.Add([ordered]@{
                DeviceLocator  = $Stick.DeviceLocator
                BankLabel      = $Stick.BankLabel
                CapacityGB     = [math]::Round($Stick.Capacity / 1GB, 0)
                SpeedMHz       = $Stick.Speed
                DataWidthBits  = $Stick.DataWidth
                TotalWidthBits = $Stick.TotalWidth
                Manufacturer   = $Stick.Manufacturer
                PartNumber     = $pn
            })
        }

        # Channel mode detection
        if ($MemResult.Modules -ge 2) {
            $BankGroups = $MemSticks | Group-Object -Property BankLabel
            if ($BankGroups.Count -ge 2 -and ($BankGroups | Measure-Object -Property Count -Maximum).Maximum -eq 1) {
                $MemResult.ChannelMode            = "Dual-Channel ($($MemResult.Modules) modules across $($BankGroups.Count) banks)"
                $MemResult.ChannelDetectionMethod = 'BankLabel symmetry'
            } elseif ($BankGroups.Count -ge 2) {
                $MemResult.ChannelMode            = 'Dual-Channel (asymmetric population)'
                $MemResult.ChannelDetectionMethod = 'BankLabel count'
            } else {
                $MemResult.ChannelMode            = 'Single-Channel (all modules in same bank)'
                $MemResult.ChannelDetectionMethod = 'BankLabel single bank'
                $Logger.Issue($Config.Severity.Info, 'MEMORY', 'Multiple memory modules in same bank. System may be in single-channel mode.', 'Confirm correct DIMM slot pairing per HP Omen service manual.')
            }
        } else {
            $MemResult.ChannelMode            = 'Single-Channel (1 module installed)'
            $MemResult.ChannelDetectionMethod = 'Module count'
        }

        # Page file
        $Logger.Action('MEMORY', 'WMI_Query', 'INFO', 'Querying Win32_PageFileUsage')
        $PageFile = Get-CimInstance -ClassName Win32_PageFileUsage -OperationTimeoutSec 10 -ErrorAction SilentlyContinue
        if ($PageFile) {
            $MemResult.PageFileMB = ($PageFile | Measure-Object -Property AllocatedBaseSize -Sum).Sum
        }

        # Kernel pool exhaustion events
        $Logger.Action('MEMORY', 'EventLog_Scan', 'INFO', 'Scanning System log for pool exhaustion events')
        $PoolFilter = @{ LogName = 'System'; Id = $Config.Memory.PoolExhaustionIds; StartTime = $Config.LookbackDate }
        $PoolEvents = Get-WinEvent -FilterHashtable $PoolFilter -MaxEvents $Config.Memory.PoolExhaustionMax -ErrorAction SilentlyContinue
        $MemResult.PoolExhaustionEvents = if ($PoolEvents) { @($PoolEvents).Count } else { 0 }
        if ($MemResult.PoolExhaustionEvents -gt 0) {
            $desc = "Detected $($MemResult.PoolExhaustionEvents) kernel pool exhaustion events. Indicates driver memory leak or sustained RAM pressure."
            $rec  = 'Identify top memory consumers in Resource Monitor. Use poolmon.exe or WPA to find leaking driver.'
            $Logger.Issue($Config.Severity.Critical, 'MEMORY', $desc, $rec)
        }

        # Last Windows Memory Diagnostic result
        $Logger.Action('MEMORY', 'EventLog_Scan', 'INFO', 'Checking for last Windows Memory Diagnostic result')
        $MemDiagFilter = @{ LogName = 'Application'; ProviderName = $Config.Memory.MemDiagProvider }
        $MemDiagEvent = Get-WinEvent -FilterHashtable $MemDiagFilter -MaxEvents 1 -ErrorAction SilentlyContinue
        if ($MemDiagEvent) {
            $MemResult.LastMemDiagResult = $MemDiagEvent[0].Message
            if ($MemDiagEvent[0].Message -match 'error') {
                $desc = "Last Windows Memory Diagnostic reported hardware errors: $($MemDiagEvent[0].Message)"
                $Logger.Issue($Config.Severity.Critical, 'MEMORY', $desc, 'Run MemTest86 from USB for at least 2 passes. Reseat or replace RAM.')
            }
        }

        $summary = "$($MemResult.TotalGB) GB | $($MemResult.Modules) module(s) | $($MemResult.SpeedMHz) MHz"
        $Logger.Action('MEMORY', 'DataCollection', 'PASS', $summary)
    } catch {
        $Logger.Action('MEMORY', 'Error', 'ERROR', $_.Exception.Message)
    }

    return $MemResult
}
