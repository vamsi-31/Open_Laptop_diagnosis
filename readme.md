# ZenDiag: Zero-Touch Diagnostic Suite
### Version 3.0.0 — HP Omen (Intel HX) / Windows 11

---

## What This Script Does

ZenDiag is a forensic-grade, read-only diagnostic tool for Windows 11 PCs, with specific coverage for HP Omen hardware. It queries nine subsystems and produces four output files — all saved locally, all within a single execution, with no user interaction required.

### Diagnostic Modules

| Module | Key Data Collected |
| :--- | :--- |
| **CPU** | Hybrid P+E core topology, microcode version (numeric, from registry bytes [4:7]), WHEA-Logger events (IDs 1/17/18/19) with Vmin Shift pattern detection, power-limit throttle events |
| **Thermal** | ACPI thermal zone temperatures (deci-Kelvin → Celsius), critical trip points, per-zone thermal margin, HP fan service states |
| **Storage** | All physical drives (NVMe/SATA/SAS) via Get-PhysicalDisk + SMART counters, Samsung PM9A1 firmware audit (HPS1/HPS2 RTBB flaw), wear level, temperature, StorPort I/O timeout/reset events |
| **Memory** | Total capacity, per-slot detail (manufacturer, part number, data width), BankLabel-based dual-channel detection, last Windows Memory Diagnostic result, kernel pool exhaustion events |
| **GPU** | All display adapters enumerated (iGPU + dGPU), driver date disparity analysis, WDDM version from registry, TDR events (IDs 4101/116/14) |
| **Battery** | ACPI wear calculation via `BatteryStaticData` / `BatteryFullChargedCapacity` (mWh), Win32_Battery fallback, HP Battery Health Manager BIOS policy |
| **Windows Health** | OS build + DisplayVersion, all three pending-reboot registry keys (CBS, WU, PendingFileRenameOperations), Windows Update failures with 0x800F0922 detection |
| **Drivers** | PnP ConfigManagerErrorCode with human-readable meanings (Code 43, 10, 28, 52), unsigned driver enumeration with sample names |
| **Security** | UEFI Secure Boot, Defender RTP + version, exclusion count, UAC consent level, hosts file SHA-256 + non-default entry detection, Credential Guard state |

---

## What This Script Does NOT Do

**This script is strictly read-only.** It operates entirely on a "Zero-Touch" principle.

- Does **not** change, create, or delete any registry values
- Does **not** install, start, stop, or remove any drivers or services
- Does **not** transmit any data over the network (no telemetry)
- Does **not** attempt to repair, fix, or modify any files
- Does **not** run `sfc`, `DISM`, `chkdsk`, or any repair command

---

## System Requirements

| Requirement | Minimum |
| :--- | :--- |
| Operating System | Windows 10 or Windows 11 (x64) |
| PowerShell Version | **5.1 or later** (script enforces via `#Requires`) |
| Privileges | **Administrator** (strictly required for WMI hardware polling) |
| Execution Time | ~25–40 seconds (includes 15-second powercfg energy capture) |
| Disk Space | < 3 MB on Desktop for the output folder |

---

## How to Run

### Method 1: Right-Click (Recommended)
1. Save the script as `ZenDiag.ps1`
2. Right-click the file → **Run with PowerShell**
3. Click **Yes** on any UAC prompt

### Method 2: Elevated Terminal
```powershell
# Open PowerShell as Administrator, then:
cd "$env:USERPROFILE\Desktop"
.\ZenDiag.ps1
```

### Method 3: One-Shot Execution Policy Bypass
If execution policy is blocking the script (common on managed machines), run this in an elevated PowerShell window. This bypasses the policy for this session only — it does not permanently alter your security settings:
```powershell
Set-ExecutionPolicy Bypass -Scope Process -Force; .\ZenDiag.ps1
```

---

## Output Files

A folder named `ZenDiag_YYYYMMDD_HHMMSS` is created on your Desktop containing:

| File | Description |
| :--- | :--- |
| `ZenDiag_Issues.txt` | **Start here.** Every detected anomaly, WHY it was flagged, and a specific recommended action. Entries are tagged `[CRITICAL]`, `[WARNING]`, or `[INFO]`. |
| `ZenDiag_Report.txt` | Full structured human-readable report across all nine modules. Section headers, per-drive and per-slot tables, thermal zone margins, WHEA event breakdowns. |
| `ZenDiag_Report.json` | Machine-readable data (Depth 10, ISO 8601 timestamps). For programmatic analysis or submission to support engineers. |
| `ZenDiag_EnergyReport.html` | Official Windows power configuration report from `powercfg /energy` (15-second measurement). Open in any browser. Details battery drain rates, missing power management features, and USB/PCIe sleep state issues. |
| `ZenDiag_ActionLog.txt` | Timestamped ledger of every WMI query, registry read, event log scan, and file operation the script performed. Useful for auditing what was accessed. |

### Issue Severity Key

| Tag | Meaning |
| :--- | :--- |
| `[CRITICAL]` | Confirmed hardware degradation, active malware risk, or data-loss-class condition. Professional intervention strongly recommended. |
| `[WARNING]` | Elevated risk — high temperatures, significant battery wear, driver crashes, update failures. Warrants monitoring or action. |
| `[INFO]` | Non-standard but not strictly a failure — Preview OS builds, minor channel configuration notes. |
| *(no entry)* | All monitored subsystems within normal parameters. |

---

## Privacy

All diagnostic data is saved exclusively to your local Desktop. No telemetry is collected. No data is transmitted over any network. The script contains no outbound connections of any kind.

---

## Troubleshooting

**"Access Denied" or "Requires Administrative Privileges"**
Open PowerShell by right-clicking and selecting "Run as Administrator." The script explicitly checks for administrator elevation and will refuse to run otherwise.

**"WMI Invalid Namespace" or HP BIOS namespace unavailable**
The HP InstrumentedBIOS namespace (`root\hp\instrumentedBIOS`) is only present on HP hardware with the HP BIOS Management Driver installed. On non-HP systems or systems with a wiped factory partition, the script logs a warning and continues normally. No data is lost.

**Script finishes very quickly with no output**
This likely means it was run without elevation. Look for a `Write-Warning` message about administrator privileges. Re-run from an elevated PowerShell window.

**MSAcpi_ThermalZoneTemperature unavailable**
On some HP configurations, EC (Embedded Controller) access is restricted via firmware. This is normal on certain OEM builds. The script logs this as a warning and all other modules proceed unaffected.

---

## Changelog: v2.1.0 → v3.0.0

See `=== CHANGELOG ===` section in the audit document for the full itemised list of changes by module.