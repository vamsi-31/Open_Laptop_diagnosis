@{
    # ============================================================
    # ZenDiag Configuration — v4.0.0
    # All diagnostic thresholds, event IDs, and tunable parameters.
    # Edit values here instead of modifying source code.
    # ============================================================

    Version = '4.0.0'

    # Global timing
    EventLogLookbackDays = 30

    # Severity labels
    Severity = @{
        Critical = 'CRITICAL'
        Warning  = 'WARNING'
        Info     = 'INFO'
    }

    # ---- CPU Module ----
    CPU = @{
        # Intel Raptor Lake microcode thresholds (numeric comparison)
        MicrocodeMinimum    = 0x12B   # Minimum Vmin Shift Instability mitigation
        MicrocodeRecommended = 0x12F  # Hardened/recommended revision
        # WHEA event IDs to scan
        WHEAEventIds        = @(1, 17, 18, 19)
        WHEAMaxEvents       = 500
        # Vmin Shift Instability signature event IDs
        VminSignatureIds    = @(18, 19)
        # Power throttle
        PowerThrottleEventId = 86
        PowerThrottleMax     = 200
        PowerThrottleWarnThreshold = 50
        # Hybrid detection regex
        HybridCPUPattern    = 'HX|i[3579]-1[23456]\d{3}H'
    }

    # ---- Thermal Module ----
    Thermal = @{
        MaxTempWarningC     = 90     # Mobile HX TDP envelope threshold
        HPServiceNames      = @('HPThermalMonitor', 'HpThermalDevIf', 'OmenGameService', 'HPCommandCenter')
    }

    # ---- Storage Module ----
    Storage = @{
        # NVMe temperature threshold (JEDEC spec upper bound)
        NVMeTempWarningC    = 70
        # Wear level thresholds
        WearLevelWarning    = 80     # Below this = WARNING
        WearLevelInfo       = 90     # Below this = INFO
        # Samsung PM9A1 firmware audit patterns
        PM9A1ModelPattern   = 'PM9A1|MZVL21T0|MZVL22T0'
        PM9A1BadFirmware    = '^HPS[12]'
        PM9A1FixedFirmware  = '^HPS4'
        # StorPort event IDs
        StorPortEventIds    = @(11, 129, 153)
        StorPortProviders   = @('stornvme', 'storport', 'disk')
        StorPortMaxEvents   = 200
        # Valid bus types
        ValidBusTypes       = @('NVMe', 'SATA', 'SAS', 'SCM')
    }

    # ---- Memory Module ----
    Memory = @{
        # Kernel pool exhaustion event IDs
        PoolExhaustionIds   = @(2019, 2020)
        PoolExhaustionMax   = 100
        # Memory diagnostics provider
        MemDiagProvider     = 'Microsoft-Windows-MemoryDiagnostics-Results'
    }

    # ---- GPU Module ----
    GPU = @{
        # TDR event IDs
        TDREventIds         = @(4101, 116, 14)
        TDRMaxEvents        = 200
        # Driver date disparity threshold (days)
        DriverDisparityDays = 365
        # Adapter detection patterns
        IntelPattern        = 'Intel|UHD|Iris'
        NvidiaPattern       = 'NVIDIA|RTX|GTX'
    }

    # ---- Battery Module ----
    Battery = @{
        WearWarningPercent  = 25     # Above this = WARNING
        WearInfoPercent     = 15     # Above this = INFO
    }

    # ---- Windows Health Module ----
    Windows = @{
        # Insider/Preview build threshold
        InsiderBuildThreshold = 26100
        # Windows Update event scanning
        WUProvider          = 'Microsoft-Windows-WindowsUpdateClient'
        WUMaxEvents         = 500
        WUFailureIds        = @(20, 41)
        WUErrorHighThreshold = 5
        # Known specific error
        KnownErrorPattern   = '0x800F0922'
    }

    # ---- Driver Module ----
    Drivers = @{
        # ConfigManager error code meanings
        ErrorCodeMeanings = @{
            10 = 'Device cannot start (driver loaded but device failed initialisation)'
            12 = 'Cannot find enough free resources'
            28 = 'Driver not installed'
            43 = 'Code 43 — device self-reported failure (common for GPU driver errors)'
            45 = 'Device not present / not connected'
            52 = 'Driver digital signature failure'
        }
        UnsignedSampleCount = 10
    }

    # ---- Security Module ----
    Security = @{
        DefenderExclusionWarnThreshold = 10
        # Hosts file — standard loopback pattern (non-matching = anomalous)
        HostsLoopbackPattern = '^\s*(127\.0\.0\.1|::1|0\.0\.0\.0)\s+localhost\s*$'
    }

    # ---- PowerCfg ----
    PowerCfg = @{
        DurationSeconds = 15
    }
}
