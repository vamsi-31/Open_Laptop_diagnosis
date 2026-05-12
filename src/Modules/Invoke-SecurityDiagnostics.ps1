# ============================================================
# ZenDiag Module: Security Diagnostics
# Secure Boot, Defender, UAC, hosts file, Credential Guard.
# ============================================================

function Invoke-SecurityDiagnostics {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)] $Logger,
        [Parameter(Mandatory)] $Config
    )

    $Logger.Action('SECURITY', 'Initialization', 'INFO', 'Starting Secure Boot, Defender, UAC, hosts file, and Credential Guard analysis')

    $SecResult = [ordered]@{
        SecureBoot              = 'Unknown'
        DefenderRTPEnabled      = 'Unknown'
        DefenderVersion         = 'Unknown'
        DefenderExclusionCount  = 0
        UACConsentLevel         = 'Unknown'
        HostsFileHash           = ''
        HostsFileModified       = $false
        HostsNonDefaultEntries  = 0
        CredentialGuard         = 'Unknown'
    }

    try {
        # Secure Boot
        $Logger.Action('SECURITY', 'Check', 'INFO', 'Querying UEFI Secure Boot state')
        try {
            $SecBoot = Confirm-SecureBootUEFI -ErrorAction Stop
            $SecResult.SecureBoot = if ($SecBoot) { 'Enabled' } else { 'Disabled' }
            if (-not $SecBoot) {
                $Logger.Issue($Config.Severity.Warning, 'SECURITY', 'UEFI Secure Boot is disabled. Boot-time integrity protection is not active.', 'Enable Secure Boot in UEFI settings (HP: press F10 at boot).')
            }
        } catch { $SecResult.SecureBoot = "Read failed: $($_.Exception.Message)" }

        # Defender status
        $Logger.Action('SECURITY', 'Check', 'INFO', 'Querying Microsoft Defender via Get-MpComputerStatus')
        $Defender = Get-MpComputerStatus -ErrorAction SilentlyContinue
        if ($Defender) {
            $SecResult.DefenderRTPEnabled = $Defender.RealTimeProtectionEnabled
            $SecResult.DefenderVersion    = $Defender.AMProductVersion
            if (-not $Defender.RealTimeProtectionEnabled) {
                $Logger.Issue($Config.Severity.Critical, 'SECURITY', 'Microsoft Defender Real-Time Protection is DISABLED.', 'Go to Windows Security, Virus and threat protection, Real-time protection.')
            }
        }

        # Defender exclusion count
        $Logger.Action('SECURITY', 'Check', 'INFO', 'Counting Defender exclusion entries')
        try {
            $DefPref  = Get-MpPreference -ErrorAction Stop
            $ExcCount = 0
            $ExcCount += if ($DefPref.ExclusionPath)      { @($DefPref.ExclusionPath).Count }      else { 0 }
            $ExcCount += if ($DefPref.ExclusionProcess)   { @($DefPref.ExclusionProcess).Count }   else { 0 }
            $ExcCount += if ($DefPref.ExclusionExtension) { @($DefPref.ExclusionExtension).Count } else { 0 }
            $SecResult.DefenderExclusionCount = $ExcCount
            if ($ExcCount -gt $Config.Security.DefenderExclusionWarnThreshold) {
                $desc = "Unusually high Defender exclusion count: $ExcCount entries. Malware commonly self-registers to the exclusion list."
                $Logger.Issue($Config.Severity.Warning, 'SECURITY', $desc, 'Review all Defender exclusions in Windows Security Settings.')
            }
        } catch {
            $Logger.Action('SECURITY', 'DefenderExclusions', 'WARNING', "Could not read Defender preferences: $($_.Exception.Message)")
        }

        # UAC consent level
        $Logger.Action('SECURITY', 'Check', 'INFO', 'Reading UAC ConsentPromptBehaviorAdmin')
        try {
            $UACVal = Get-ItemPropertyValue `
                -LiteralPath 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\System' `
                -Name 'ConsentPromptBehaviorAdmin' -ErrorAction Stop
            $SecResult.UACConsentLevel = switch ($UACVal) {
                0 { '0 - Disabled (silent elevation - CRITICAL RISK)' }
                1 { '1 - Credential prompt for all operations' }
                2 { '2 - Consent prompt on secure desktop' }
                3 { '3 - Credential prompt (non-Windows binaries only)' }
                4 { '4 - Consent prompt (non-Windows binaries only)' }
                5 { '5 - Default: prompt only for app changes' }
                default { "$UACVal - Non-standard value" }
            }
            if ($UACVal -eq 0) {
                $Logger.Issue($Config.Severity.Critical, 'SECURITY', 'UAC is completely disabled (ConsentPromptBehaviorAdmin=0). Any process can silently escalate.', 'Re-enable UAC via Control Panel, User Accounts, Change UAC settings.')
            }
        } catch { $SecResult.UACConsentLevel = "Registry read failed: $($_.Exception.Message)" }

        # Hosts file integrity
        $Logger.Action('SECURITY', 'Check', 'INFO', 'Checking Windows hosts file for non-default entries')
        $HostsPath = Join-Path $env:SystemRoot 'System32\drivers\etc\hosts'
        if (Test-Path -LiteralPath $HostsPath) {
            try {
                $Hash = Get-FileHash -LiteralPath $HostsPath -Algorithm SHA256 -ErrorAction Stop
                $SecResult.HostsFileHash = $Hash.Hash
                $HostsContent  = Get-Content -LiteralPath $HostsPath -ErrorAction Stop
                $ActiveEntries = @($HostsContent | Where-Object {
                    $_ -notmatch '^\s*#' -and $_ -match '\S' -and
                    $_ -notmatch $Config.Security.HostsLoopbackPattern
                })
                $SecResult.HostsNonDefaultEntries = $ActiveEntries.Count
                if ($ActiveEntries.Count -gt 0) {
                    $SecResult.HostsFileModified = $true
                    $desc = "Hosts file contains $($ActiveEntries.Count) non-default active entries."
                    $Logger.Issue($Config.Severity.Warning, 'SECURITY', $desc, "Review: $HostsPath. Remove unrecognised entries.")
                }
            } catch {
                $Logger.Action('SECURITY', 'HostsCheck', 'WARNING', "Could not read hosts file: $($_.Exception.Message)")
            }
        }

        # Credential Guard
        $Logger.Action('SECURITY', 'Check', 'INFO', 'Checking Credential Guard (VBS) configuration')
        try {
            $LsaVal = Get-ItemPropertyValue `
                -LiteralPath 'HKLM:\SYSTEM\CurrentControlSet\Control\LSA' `
                -Name 'LsaCfgFlags' -ErrorAction Stop
            $SecResult.CredentialGuard = switch ($LsaVal) {
                0 { 'Disabled' }
                1 { 'Enabled with UEFI lock' }
                2 { 'Enabled without UEFI lock' }
                default { "Unknown value ($LsaVal)" }
            }
        } catch { $SecResult.CredentialGuard = 'Not configured (registry key absent, normal for home editions)' }

        $summary = "SecureBoot: $($SecResult.SecureBoot) | RTP: $($SecResult.DefenderRTPEnabled) | Exclusions: $($SecResult.DefenderExclusionCount)"
        $Logger.Action('SECURITY', 'DataCollection', 'PASS', $summary)
    } catch {
        $Logger.Action('SECURITY', 'Error', 'ERROR', $_.Exception.Message)
    }

    return $SecResult
}
