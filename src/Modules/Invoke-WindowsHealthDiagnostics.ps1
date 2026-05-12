# ============================================================
# ZenDiag Module: Windows Health Diagnostics
# OS build, pending reboot, Windows Update failure analysis.
# ============================================================

function Invoke-WindowsHealthDiagnostics {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)] $Logger,
        [Parameter(Mandatory)] $Config
    )

    $Logger.Action('WINDOWS', 'Initialization', 'INFO', 'Starting OS build, pending reboot, and Windows Update failure analysis')

    $WinResult = [ordered]@{
        Caption               = ''
        BuildNumber           = ''
        DisplayVersion        = ''
        PendingReboot         = $false
        PendingRebootReasons  = [System.Collections.Generic.List[string]]::new()
        WinUpdateErrors       = 0
        Error0x800F0922Count  = 0
    }

    try {
        $Logger.Action('WINDOWS', 'WMI_Query', 'INFO', 'Querying Win32_OperatingSystem')
        $OS = Get-CimInstance -ClassName Win32_OperatingSystem -OperationTimeoutSec 15 -ErrorAction Stop
        $WinResult.Caption     = $OS.Caption
        $WinResult.BuildNumber = $OS.BuildNumber

        try {
            $WinResult.DisplayVersion = Get-ItemPropertyValue `
                -LiteralPath 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion' `
                -Name 'DisplayVersion' -ErrorAction Stop
        } catch { $WinResult.DisplayVersion = 'Unknown' }

        # Insider/Preview track flag
        if ([int]$WinResult.BuildNumber -ge $Config.Windows.InsiderBuildThreshold) {
            $Logger.Issue($Config.Severity.Info, 'WINDOWS',
                "Running Insider/Preview build $($WinResult.BuildNumber) ($($WinResult.DisplayVersion)). Preview builds carry elevated risk.",
                'Consider switching to the Stable release channel unless specifically testing preview features.')
        }

        # Pending Reboot: all 3 canonical registry indicators
        $CBSKey = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Component Based Servicing\RebootPending'
        if (Test-Path -LiteralPath $CBSKey) {
            $WinResult.PendingReboot = $true
            $WinResult.PendingRebootReasons.Add('CBS_RebootPending')
        }

        $WUKey = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\WindowsUpdate\Auto Update\RebootRequired'
        if (Test-Path -LiteralPath $WUKey) {
            $WinResult.PendingReboot = $true
            $WinResult.PendingRebootReasons.Add('WindowsUpdate_RebootRequired')
        }

        try {
            $PFROVal = Get-ItemPropertyValue `
                -LiteralPath 'HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager' `
                -Name 'PendingFileRenameOperations' -ErrorAction Stop
            if ($PFROVal -and @($PFROVal).Count -gt 0) {
                $WinResult.PendingReboot = $true
                $WinResult.PendingRebootReasons.Add("PendingFileRenameOperations ($(@($PFROVal).Count) entries)")
            }
        } catch { <# Key absent = normal #> }

        if ($WinResult.PendingReboot) {
            $Logger.Issue($Config.Severity.Warning, 'WINDOWS',
                "System has a pending reboot: $($WinResult.PendingRebootReasons -join ', ').",
                'Save all work and restart Windows. Re-run ZenDiag after reboot.')
        }

        # Windows Update error event scan
        $Logger.Action('WINDOWS', 'EventLog_Scan', 'INFO', 'Scanning WindowsUpdateClient events for failures')
        $WUFilter = @{
            LogName      = 'System'
            ProviderName = $Config.Windows.WUProvider
            StartTime    = $Config.LookbackDate
        }
        $WUEvents = Get-WinEvent -FilterHashtable $WUFilter -MaxEvents $Config.Windows.WUMaxEvents -ErrorAction SilentlyContinue
        if ($WUEvents) {
            $ErrorEvents = @($WUEvents | Where-Object { $_.Id -in $Config.Windows.WUFailureIds })
            $WinResult.WinUpdateErrors = $ErrorEvents.Count

            $SpecificErrors = @($WUEvents | Where-Object { $_.Message -match $Config.Windows.KnownErrorPattern })
            $WinResult.Error0x800F0922Count = $SpecificErrors.Count

            if ($WinResult.Error0x800F0922Count -gt 0) {
                $Logger.Issue($Config.Severity.Warning, 'WINDOWS',
                    "Detected $($WinResult.Error0x800F0922Count) occurrences of Windows Update error 0x800F0922.",
                    'Run DISM /Online /Cleanup-Image /RestoreHealth then sfc /scannow.')
            }
            if ($WinResult.WinUpdateErrors -gt $Config.Windows.WUErrorHighThreshold) {
                $Logger.Issue($Config.Severity.Warning, 'WINDOWS',
                    "High Windows Update failure rate: $($WinResult.WinUpdateErrors) failed events in $($Config.EventLogLookbackDays) days.",
                    'Open Windows Update settings and review update history.')
            }
        }

        $Logger.Action('WINDOWS', 'DataCollection', 'PASS',
            "Build: $($WinResult.BuildNumber) ($($WinResult.DisplayVersion)) | Pending Reboot: $($WinResult.PendingReboot) | WU Errors: $($WinResult.WinUpdateErrors)")
    } catch {
        $Logger.Action('WINDOWS', 'Error', 'ERROR', $_.Exception.Message)
    }

    return $WinResult
}
