# ============================================================
# ZenDiag Environment Initialization
# Elevation guard, output directory creation, path resolution.
# ============================================================

function Assert-AdminElevation {
    <#
    .SYNOPSIS
        Verifies the script is running with Administrator privileges.
    .DESCRIPTION
        Checks WindowsPrincipal for Administrator role.
        Terminates with a clear error message if not elevated.
    #>
    [CmdletBinding()]
    param()

    $Principal = [Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()
    if (-not $Principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
        Write-Warning 'CRITICAL: ZenDiag requires administrative privileges to query hardware sensors.'
        Write-Warning 'Please use Run.bat (double-click) or restart PowerShell as Administrator.'
        exit 1
    }
}

function Initialize-Environment {
    <#
    .SYNOPSIS
        Creates the per-run output directory and resolves all output paths.
    .DESCRIPTION
        Sets up the runs/<timestamp>/ directory structure inside the project.
        Returns a Context object containing all resolved file paths.
    .PARAMETER ScriptRoot
        Root directory of the ZenDiag project.
    .PARAMETER Logger
        ZenDiag.Logger instance for logging actions.
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [string]$ScriptRoot,

        [Parameter(Mandatory)]
        $Logger
    )

    $StartTime = Get-Date
    $Timestamp = $StartTime.ToString('yyyyMMdd_HHmmss')

    # Create per-run output folder inside project
    $RunsRoot  = Join-Path $ScriptRoot 'runs'
    $OutFolder = Join-Path $RunsRoot $Timestamp
    $null      = New-Item -ItemType Directory -Force -Path $OutFolder

    $Logger.Action('INIT', 'OutputSetup', 'INFO', "Run output directory: $OutFolder")

    # Build context object with all resolved paths
    $Context = [PSCustomObject]@{
        PSTypeName       = 'ZenDiag.Context'
        ScriptRoot       = $ScriptRoot
        StartTime        = $StartTime
        Timestamp        = $Timestamp
        OutFolder        = $OutFolder
        LogFile          = Join-Path $OutFolder 'ZenDiag_ActionLog.txt'
        ReportFile       = Join-Path $OutFolder 'ZenDiag_Report.txt'
        JsonFile         = Join-Path $OutFolder 'ZenDiag_Report.json'
        IssuesFile       = Join-Path $OutFolder 'ZenDiag_Issues.txt'
        EnergyReportFile = Join-Path $OutFolder 'ZenDiag_EnergyReport.html'
    }

    return $Context
}

function Show-Banner {
    <#
    .SYNOPSIS
        Displays the ZenDiag startup banner with system info.
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        $Context
    )

    Clear-Host
    Write-Host ('=' * 64) -ForegroundColor Cyan
    Write-Host '  ZenDiag: Read-Only Forensic Diagnostic Suite v4.0.0       ' -ForegroundColor Cyan
    Write-Host '  Target: HP Omen (Intel HX) / Windows 11                   ' -ForegroundColor Cyan
    Write-Host ('=' * 64) -ForegroundColor Cyan
    Write-Host "  User    : $([Environment]::UserName)" -ForegroundColor Gray
    Write-Host "  Started : $($Context.StartTime.ToString('yyyy-MM-dd HH:mm:ss'))" -ForegroundColor Gray
    Write-Host "  Output  : $($Context.OutFolder)" -ForegroundColor Gray
    Write-Host ('-' * 64) -ForegroundColor Cyan
    Write-Host ''
}

function Show-CompletionSummary {
    <#
    .SYNOPSIS
        Displays the final execution summary with issue counts.
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)] $Logger,
        [Parameter(Mandatory)] $Context
    )

    $IssuesLog     = $Logger.GetIssuesLog()
    $ElapsedSec    = [math]::Round((Get-Date).Subtract($Context.StartTime).TotalSeconds, 2)
    $CriticalCount = @($IssuesLog | Where-Object { $_ -match '^\[CRITICAL\]' }).Count
    $WarningCount  = @($IssuesLog | Where-Object { $_ -match '^\[WARNING\]' }).Count
    $InfoCount     = @($IssuesLog | Where-Object { $_ -match '^\[INFO\]' }).Count

    $SummaryColor = if ($CriticalCount -gt 0) { 'Magenta' }
                    elseif ($WarningCount -gt 0) { 'Yellow' }
                    else { 'Green' }

    Write-Host ''
    Write-Host ('-' * 64) -ForegroundColor Cyan
    Write-Host "  Completed in $ElapsedSec seconds" -ForegroundColor Green
    Write-Host "  Issues: $($IssuesLog.Count) total | $CriticalCount CRITICAL | $WarningCount WARNING | $InfoCount INFO" -ForegroundColor $SummaryColor
    Write-Host "  Output folder:" -ForegroundColor Green
    Write-Host "  $($Context.OutFolder)" -ForegroundColor White
    Write-Host ('-' * 64) -ForegroundColor Cyan
}
