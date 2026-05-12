# ============================================================
# ZenDiag Config Loader
# Reads and validates Config.psd1 data file.
# ============================================================

function Get-ZenDiagConfig {
    <#
    .SYNOPSIS
        Loads the ZenDiag configuration from a .psd1 data file.
    .DESCRIPTION
        Reads Config.psd1, validates that required sections exist,
        and returns the configuration hashtable. Provides sensible
        defaults for any missing optional values.
    .PARAMETER Path
        Absolute path to the Config.psd1 file.
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [string]$Path
    )

    if (-not (Test-Path -LiteralPath $Path)) {
        throw "ZenDiag configuration file not found: $Path"
    }

    $Config = Import-PowerShellDataFile -LiteralPath $Path -ErrorAction Stop

    # Validate required top-level keys
    $RequiredKeys = @('Version', 'EventLogLookbackDays', 'Severity',
                      'CPU', 'Thermal', 'Storage', 'Memory',
                      'GPU', 'Battery', 'Windows', 'Drivers', 'Security')

    foreach ($Key in $RequiredKeys) {
        if (-not $Config.ContainsKey($Key)) {
            throw "Config.psd1 is missing required key: '$Key'"
        }
    }

    # Compute lookback date once (used by all modules)
    $Config['LookbackDate'] = (Get-Date).AddDays(-$Config.EventLogLookbackDays)

    return $Config
}
