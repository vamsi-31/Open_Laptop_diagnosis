# ============================================================
# ZenDiag Logger — Dependency-Injectable Logging System
# Replaces all $Global:ActionLog / $Global:IssuesLog usage.
# Modules receive this logger via parameter (DI principle).
# ============================================================

function New-Logger {
    <#
    .SYNOPSIS
        Creates a new ZenDiag logger instance with internal buffers.
    .DESCRIPTION
        Returns a PSCustomObject with methods for action logging and
        issue registration. Uses List<string> for O(1) appends.
        No global state — fully injectable via function parameters.
    #>
    [CmdletBinding()]
    param()

    $ActionLog = [System.Collections.Generic.List[string]]::new()
    $IssuesLog = [System.Collections.Generic.List[string]]::new()

    $Logger = [PSCustomObject]@{
        PSTypeName = 'ZenDiag.Logger'
        _ActionLog = $ActionLog
        _IssuesLog = $IssuesLog
    }

    # --- Write-Action: timestamped structured log entry ---
    $Logger | Add-Member -MemberType ScriptMethod -Name 'Action' -Value {
        param(
            [string]$Module,
            [string]$Action,
            [ValidateSet('INFO','PASS','WARNING','ERROR','CRITICAL')]
            [string]$Status,
            [string]$Detail
        )
        $Stamp   = (Get-Date).ToString('HH:mm:ss.fff')
        $LogLine = "[$Stamp][$Module][$Action][$Status] $Detail"
        $this._ActionLog.Add($LogLine)

        $Color = switch ($Status) {
            'PASS'     { 'Green'   }
            'WARNING'  { 'Yellow'  }
            'ERROR'    { 'Red'     }
            'CRITICAL' { 'Magenta' }
            default    { 'Cyan'    }
        }
        Write-Host $LogLine -ForegroundColor $Color
    }

    # --- Register-Issue: severity-tagged anomaly record ---
    $Logger | Add-Member -MemberType ScriptMethod -Name 'Issue' -Value {
        param(
            [ValidateSet('CRITICAL','WARNING','INFO')]
            [string]$Severity,
            [string]$Module,
            [string]$Description,
            [string]$Recommendation = ''
        )
        $Entry = "[$Severity][$Module] $Description"
        if ($Recommendation) {
            $Entry += "`n  => RECOMMENDED ACTION: $Recommendation"
        }
        $this._IssuesLog.Add($Entry)
        $this.Action($Module, 'Issue_Flagged', $Severity, $Description)
    }

    # --- Accessors for formatters ---
    $Logger | Add-Member -MemberType ScriptMethod -Name 'GetActionLog' -Value {
        return $this._ActionLog
    }

    $Logger | Add-Member -MemberType ScriptMethod -Name 'GetIssuesLog' -Value {
        return $this._IssuesLog
    }

    return $Logger
}
