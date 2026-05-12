# ============================================================
# ZenDiag Module: Storage Diagnostics
# NVMe SMART, firmware validation, StorPort I/O events.
# ============================================================

function Invoke-StorageDiagnostics {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)] $Logger,
        [Parameter(Mandatory)] $Config
    )

    $Logger.Action('STORAGE', 'Initialization', 'INFO', 'Starting NVMe SMART, firmware validation, and StorPort I/O event analysis')

    $StorageResult = [ordered]@{
        Drives         = [System.Collections.Generic.List[object]]::new()
        StorPortErrors = 0
        SysMainState   = 'Unknown'
        WinSearchState = 'Unknown'
    }

    try {
        $Logger.Action('STORAGE', 'WMI_Query', 'INFO', 'Enumerating physical disks via Get-PhysicalDisk')
        $Disks = Get-PhysicalDisk -ErrorAction Stop |
                 Where-Object { $_.BusType -in $Config.Storage.ValidBusTypes }

        foreach ($Disk in $Disks) {
            $Logger.Action('STORAGE', 'SMART_Read', 'INFO', "Reading reliability counters for: $($Disk.FriendlyName)")
            $Health = $null
            try { $Health = $Disk | Get-StorageReliabilityCounter -ErrorAction Stop }
            catch { $Logger.Action('STORAGE', 'SMART_Read', 'WARNING', "Reliability counter unavailable for $($Disk.FriendlyName)") }

            $DriveEntry = [ordered]@{
                Model        = $Disk.FriendlyName
                SerialNumber = $Disk.SerialNumber
                BusType      = $Disk.BusType
                SizeGB       = [math]::Round($Disk.Size / 1GB, 1)
                Firmware     = $Disk.FirmwareVersion
                HealthStatus = $Disk.HealthStatus
                WearLevel    = if ($Health -and ($null -ne $Health.Wear))            { $Health.Wear }             else { 'N/A' }
                TemperatureC = if ($Health -and ($null -ne $Health.Temperature))     { $Health.Temperature }      else { 'N/A' }
                ReadErrors   = if ($Health -and ($null -ne $Health.ReadErrorsTotal)) { $Health.ReadErrorsTotal }  else { 0 }
                WriteErrors  = if ($Health -and ($null -ne $Health.WriteErrorsTotal)){ $Health.WriteErrorsTotal } else { 0 }
                PowerOnHours = if ($Health -and ($null -ne $Health.PowerOnHours))    { $Health.PowerOnHours }     else { 'N/A' }
            }
            $StorageResult.Drives.Add($DriveEntry)

            # Samsung PM9A1 firmware audit
            if ($DriveEntry.Model -match $Config.Storage.PM9A1ModelPattern) {
                if ($DriveEntry.Firmware -match $Config.Storage.PM9A1BadFirmware) {
                    $desc = "Samsung PM9A1 NVMe has critically flawed firmware ($($DriveEntry.Firmware)). Runtime Bad Block flaw can lock the drive read-only."
                    $rec  = 'Update NVMe firmware immediately via Samsung Magician or HP firmware update utility.'
                    $Logger.Issue($Config.Severity.Critical, 'STORAGE', $desc, $rec)
                } elseif ($DriveEntry.Firmware -match $Config.Storage.PM9A1FixedFirmware) {
                    $Logger.Action('STORAGE', 'FirmwareCheck', 'INFO', 'PM9A1 on corrective HPS4 firmware.')
                } else {
                    $Logger.Action('STORAGE', 'FirmwareCheck', 'INFO', "PM9A1 firmware $($DriveEntry.Firmware) is not a known-bad revision.")
                }
            }

            # Wear level thresholds
            if ($DriveEntry.WearLevel -ne 'N/A') {
                if ([int]$DriveEntry.WearLevel -lt $Config.Storage.WearLevelWarning) {
                    $desc = "Drive $($DriveEntry.Model) wear level is $($DriveEntry.WearLevel)% - significant NAND endurance consumption."
                    $Logger.Issue($Config.Severity.Warning, 'STORAGE', $desc, 'Back up to external media. Plan replacement.')
                } elseif ([int]$DriveEntry.WearLevel -lt $Config.Storage.WearLevelInfo) {
                    $desc = "Drive $($DriveEntry.Model) wear level is $($DriveEntry.WearLevel)% - warrants monitoring."
                    $Logger.Issue($Config.Severity.Info, 'STORAGE', $desc, 'Enable automatic backups. Recheck in 3-6 months.')
                }
            }

            # NVMe temperature threshold
            if ($DriveEntry.TemperatureC -ne 'N/A' -and [int]$DriveEntry.TemperatureC -gt $Config.Storage.NVMeTempWarningC) {
                $desc = "NVMe $($DriveEntry.Model) temperature is $($DriveEntry.TemperatureC)C - exceeds $($Config.Storage.NVMeTempWarningC)C threshold."
                $Logger.Issue($Config.Severity.Warning, 'STORAGE', $desc, 'Verify M.2 thermal pad is correctly seated.')
            }
        }

        # StorPort I/O events
        $Logger.Action('STORAGE', 'EventLog_Scan', 'INFO', 'Scanning System log for StorPort I/O timeout/reset events')
        $StorFilter = @{
            LogName      = 'System'
            ProviderName = $Config.Storage.StorPortProviders
            Id           = $Config.Storage.StorPortEventIds
            StartTime    = $Config.LookbackDate
        }
        $StorEvents = Get-WinEvent -FilterHashtable $StorFilter -MaxEvents $Config.Storage.StorPortMaxEvents -ErrorAction SilentlyContinue
        $StorageResult.StorPortErrors = if ($StorEvents) { @($StorEvents).Count } else { 0 }
        if ($StorageResult.StorPortErrors -gt 0) {
            $desc = "Detected $($StorageResult.StorPortErrors) StorPort I/O events in $($Config.EventLogLookbackDays) days."
            $Logger.Issue($Config.Severity.Warning, 'STORAGE', $desc, 'Check drive health. Reseat NVMe drive if events persist. Back up data.')
        }

        # Service state
        $SysMainSvc = Get-Service -Name 'SysMain' -ErrorAction SilentlyContinue
        $StorageResult.SysMainState = if ($SysMainSvc) { $SysMainSvc.Status.ToString() } else { 'Not Found' }
        $WSearchSvc = Get-Service -Name 'WSearch' -ErrorAction SilentlyContinue
        $StorageResult.WinSearchState = if ($WSearchSvc) { $WSearchSvc.Status.ToString() } else { 'Not Found' }

        $summary = "Drives: $($StorageResult.Drives.Count) | StorPort events: $($StorageResult.StorPortErrors)"
        $Logger.Action('STORAGE', 'DataCollection', 'PASS', $summary)
    } catch {
        $Logger.Action('STORAGE', 'Error', 'ERROR', $_.Exception.Message)
    }

    return $StorageResult
}
