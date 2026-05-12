#Requires -Version 5.1

<#
.SYNOPSIS
    ZenDiag v4.0.0: Exhaustive Zero-Touch Diagnostic Suite
.DESCRIPTION
    THIS SCRIPT IS STRICTLY READ-ONLY.
    Performs comprehensive forensic analysis of CPU, Thermal, Storage,
    Memory, GPU, Battery, Windows Health, Drivers, and Security.
    Makes zero system changes. Creates no registry keys. Alters no services.
.NOTES
    Architecture : SOLID modular design
    Output       : runs/<timestamp>/ folder with JSON, Report, Issues, Log, Energy HTML
    Version      : 4.0.0
    Target OS    : Windows 10 / Windows 11 (x64)
    PS Minimum   : PowerShell 5.1
    Elevation    : Must be run as Administrator (use Run.bat for one-click launch)
#>

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

# ============================================================
# DOT-SOURCE ALL MODULES
# ============================================================
$ScriptRoot = $PSScriptRoot

# Core
. "$ScriptRoot\src\Core\Config.ps1"
. "$ScriptRoot\src\Core\Logger.ps1"
. "$ScriptRoot\src\Core\Initialize-Environment.ps1"

# Diagnostic Modules
. "$ScriptRoot\src\Modules\Invoke-CPUDiagnostics.ps1"
. "$ScriptRoot\src\Modules\Invoke-ThermalDiagnostics.ps1"
. "$ScriptRoot\src\Modules\Invoke-StorageDiagnostics.ps1"
. "$ScriptRoot\src\Modules\Invoke-MemoryDiagnostics.ps1"
. "$ScriptRoot\src\Modules\Invoke-GPUDiagnostics.ps1"
. "$ScriptRoot\src\Modules\Invoke-BatteryDiagnostics.ps1"
. "$ScriptRoot\src\Modules\Invoke-WindowsHealthDiagnostics.ps1"
. "$ScriptRoot\src\Modules\Invoke-DriverDiagnostics.ps1"
. "$ScriptRoot\src\Modules\Invoke-SecurityDiagnostics.ps1"

# Formatters
. "$ScriptRoot\src\Formatters\Export-JsonReport.ps1"
. "$ScriptRoot\src\Formatters\Export-TextReport.ps1"
. "$ScriptRoot\src\Formatters\Export-IssuesReport.ps1"
. "$ScriptRoot\src\Formatters\Export-ActionLog.ps1"
. "$ScriptRoot\src\Formatters\Export-Documentation.ps1"

# Orchestrator
. "$ScriptRoot\src\Orchestrator\Invoke-DiagnosticPipeline.ps1"
. "$ScriptRoot\src\Orchestrator\Invoke-PowerCfgAnalysis.ps1"

# ============================================================
# INITIALIZE
# ============================================================
Assert-AdminElevation

$Config  = Get-ZenDiagConfig -Path "$ScriptRoot\Config.psd1"
$Logger  = New-Logger
$Context = Initialize-Environment -ScriptRoot $ScriptRoot -Logger $Logger

# ============================================================
# BANNER
# ============================================================
Show-Banner -Context $Context

# ============================================================
# POWERCFG ENERGY ANALYSIS
# ============================================================
Invoke-PowerCfgAnalysis -Logger $Logger -Config $Config -Context $Context

# ============================================================
# DIAGNOSTIC PIPELINE (all 9 modules)
# ============================================================
$FinalReport = Invoke-DiagnosticPipeline -Logger $Logger -Config $Config -Context $Context

# ============================================================
# EXPORT ALL ARTIFACTS
# ============================================================
$Logger.Action('OUTPUT', 'Export', 'INFO', 'Compiling and writing all forensic artifacts to disk...')

Export-JsonReport   -Report $FinalReport -Path $Context.JsonFile   -Logger $Logger
Export-TextReport   -Report $FinalReport -IssuesLog $Logger.GetIssuesLog() -Path $Context.ReportFile -Logger $Logger
Export-IssuesReport -IssuesLog $Logger.GetIssuesLog() -Path $Context.IssuesFile -Logger $Logger -Context $Context
Export-ActionLog    -ActionLog $Logger.GetActionLog()  -Path $Context.LogFile

# ============================================================
# GENERATE PROJECT DOCUMENTATION
# ============================================================
Export-ProjectMarkdown       -ScriptRoot $ScriptRoot -Config $Config
Export-CurrentStatusMarkdown -ScriptRoot $ScriptRoot -Report $FinalReport -Logger $Logger -Context $Context

# ============================================================
# COMPLETION SUMMARY
# ============================================================
Show-CompletionSummary -Logger $Logger -Context $Context