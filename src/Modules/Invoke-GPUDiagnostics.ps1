# ============================================================
# ZenDiag Module: GPU Diagnostics
# Dual-adapter WDDM inventory, driver date analysis, TDR events.
# ============================================================

function Invoke-GPUDiagnostics {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)] $Logger,
        [Parameter(Mandatory)] $Config
    )

    $Logger.Action('GPU', 'Initialization', 'INFO', 'Starting dual-adapter WDDM inventory, driver date analysis, and TDR event scan')

    $GPUResult = [ordered]@{
        Adapters     = [System.Collections.Generic.List[object]]::new()
        WDDMVersion  = 'Unknown'
        TDREvents    = 0
        TDREventList = @()
    }

    try {
        $Logger.Action('GPU', 'WMI_Query', 'INFO', 'Querying Win32_VideoController for ALL display adapters')
        $GPUs = @(Get-CimInstance -ClassName Win32_VideoController -OperationTimeoutSec 15 -ErrorAction Stop)

        foreach ($GPU in $GPUs) {
            $VRAM = if ($GPU.AdapterRAM -and $GPU.AdapterRAM -gt 0) {
                [math]::Round($GPU.AdapterRAM / 1GB, 2)
            } else { 'Shared/Dynamic' }

            $DriverDateStr = 'Unknown'
            if ($GPU.DriverDate) {
                try { $DriverDateStr = $GPU.DriverDate.ToString('yyyy-MM-dd') }
                catch { $DriverDateStr = $GPU.DriverDate.ToString() }
            }

            $GPUResult.Adapters.Add([ordered]@{
                Name          = $GPU.Name
                VRAM_GB       = $VRAM
                DriverVersion = $GPU.DriverVersion
                DriverDate    = $DriverDateStr
                Status        = $GPU.Status
            })
            $Logger.Action('GPU', 'AdapterFound', 'INFO', "$($GPU.Name) | Driver $($GPU.DriverVersion) ($DriverDateStr)")
        }

        # Driver date disparity check between iGPU and dGPU
        $IntelAdapter  = $GPUResult.Adapters | Where-Object { $_.Name -match $Config.GPU.IntelPattern } | Select-Object -First 1
        $NvidiaAdapter = $GPUResult.Adapters | Where-Object { $_.Name -match $Config.GPU.NvidiaPattern } | Select-Object -First 1

        if ($IntelAdapter -and $NvidiaAdapter) {
            try {
                $IntelDate  = [datetime]::ParseExact($IntelAdapter.DriverDate, 'yyyy-MM-dd', [System.Globalization.CultureInfo]::InvariantCulture)
                $NvidiaDate = [datetime]::ParseExact($NvidiaAdapter.DriverDate, 'yyyy-MM-dd', [System.Globalization.CultureInfo]::InvariantCulture)
                $AgeDiffDays = [math]::Abs(($NvidiaDate - $IntelDate).TotalDays)
                $Logger.Action('GPU', 'DriverDisparity', 'INFO', "iGPU vs dGPU driver age: $([math]::Round($AgeDiffDays/365,1)) years apart")
                if ($AgeDiffDays -gt $Config.GPU.DriverDisparityDays) {
                    $Logger.Issue($Config.Severity.Warning, 'GPU',
                        "Driver date disparity of $([math]::Round($AgeDiffDays/365,1)) years between Intel iGPU ($($IntelAdapter.DriverDate)) and NVIDIA dGPU ($($NvidiaAdapter.DriverDate)). Causes WDDM frame-buffer handoff failures and TDR crashes.",
                        "Download the latest Intel UHD Graphics driver from intel.com/drivers. Do not rely on Windows Update.")
                }
            } catch {
                $Logger.Action('GPU', 'DriverDisparity', 'WARNING', "Could not parse driver dates: $($_.Exception.Message)")
            }
        }

        # WDDM version from registry
        $Logger.Action('GPU', 'Registry_Read', 'INFO', 'Reading WDDM/DirectX version from registry')
        try {
            $GfxKey = Get-ItemProperty -LiteralPath 'HKLM:\SYSTEM\CurrentControlSet\Control\GraphicsDrivers' -ErrorAction SilentlyContinue
            if ($GfxKey -and $GfxKey.PSObject.Properties['DxgKrnlVersion']) {
                $GPUResult.WDDMVersion = "DxgKrnl $($GfxKey.DxgKrnlVersion)"
            } else {
                $DxKey = Get-ItemProperty -LiteralPath 'HKLM:\SOFTWARE\Microsoft\DirectX' -ErrorAction SilentlyContinue
                if ($DxKey -and $DxKey.PSObject.Properties['Version']) {
                    $GPUResult.WDDMVersion = "DirectX $($DxKey.Version)"
                }
            }
        } catch {
            $Logger.Action('GPU', 'Registry_Read', 'WARNING', "WDDM version read failed: $($_.Exception.Message)")
        }

        # TDR events
        $Logger.Action('GPU', 'EventLog_Scan', 'INFO', "Scanning System log for TDR events (IDs $($Config.GPU.TDREventIds -join ', '))")
        $TDRFilter = @{
            LogName   = 'System'
            Id        = $Config.GPU.TDREventIds
            StartTime = $Config.LookbackDate
        }
        $TDREvents = Get-WinEvent -FilterHashtable $TDRFilter -MaxEvents $Config.GPU.TDRMaxEvents -ErrorAction SilentlyContinue
        $GPUResult.TDREvents = if ($TDREvents) { @($TDREvents).Count } else { 0 }
        if ($GPUResult.TDREvents -gt 0) {
            $GPUResult.TDREventList = @($TDREvents | Group-Object -Property Id | ForEach-Object { "ID $($_.Name): $($_.Count) event(s)" })
            $Logger.Issue($Config.Severity.Critical, 'GPU',
                "Detected $($GPUResult.TDREvents) display driver TDR events. GPU driver has been crashing and self-recovering.",
                '1) Update Intel UHD driver first. 2) If NVIDIA events (ID 116) present, DDU reinstall from safe mode. 3) Check GPU temp with GPU-Z.')
        }

        $Logger.Action('GPU', 'DataCollection', 'PASS', "Adapters: $($GPUResult.Adapters.Count) | WDDM: $($GPUResult.WDDMVersion) | TDR: $($GPUResult.TDREvents)")
    } catch {
        $Logger.Action('GPU', 'Error', 'ERROR', $_.Exception.Message)
    }

    return $GPUResult
}
