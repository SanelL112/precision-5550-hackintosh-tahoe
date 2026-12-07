# Dell Precision 5550 — OpenCore 1.0.8 EFI for macOS 26.7.3 Tahoe

Working OpenCore EFI, custom ACPI sources, and post-install scripts for the **Dell Precision 5550** running **macOS 26.7.3 Tahoe** (`25G342`) with OpenCore `1.0.8` and SMBIOS `MacBookPro16,1`.

> [!WARNING]
> **SMBIOS scrubbed:** `PlatformInfo -> Generic` in [EFI/OC/config.plist](EFI/OC/config.plist) contains placeholder values (`MLB`, `SystemSerialNumber`, `SystemUUID`, `ROM`). You **must** generate your own unique `MacBookPro16,1` SMBIOS with [GenSMBIOS](https://github.com/corpnewt/GenSMBIOS) before booting or signing in to Apple services.

---

## Hardware Specifications

| Component | Details | Status on macOS 26.7.3 Tahoe |
| :--- | :--- | :--- |
| **Laptop** | Dell Precision 5550 | — |
| **CPU** | Intel Core i7-10750H (Comet Lake-H) | Working (`SSDT-PLUG`, `SMCProcessor`) |
| **iGPU** | Intel UHD Graphics 630 (`8086:9BC4`, spoofed `8086:3E9B`) | Working (`0x3E9B0009`, 3 simultaneous displays) |
| **dGPU** | NVIDIA Quadro T1000 / T2000 (Turing) | Disabled (`SSDT-NoHybGfx.aml` + `-wegnoegpu`) |
| **Display** | 15.6" FHD+ `1920x1200@60` (`con0` eDP) | Working (backlight + `BrightnessKeys`) |
| **Thunderbolt 3** | Intel JHL7540 Titan Ridge (`RP01`) — left-side TB3 ports | Working (DP Alt Mode + hotplug via left ports) |
| **Right USB-C** | Type-C port (`UBTC@0` UCSI) | USB data working (see display note below) |
| **Wi-Fi** | Intel AX201 CNVi (`8086:06F0`) | Working (`ForbiddenItlwm.kext 0.7.0`, native `IO80211Family`) |
| **Bluetooth** | Intel AX201 CNVi (`8087:0026`) | Working (`IntelBluetoothFirmware 2.4.0` + `BlueToolFixup-FixA2DP 2.7.3` + `BTLEAdvFixup 0.9.11`) |
| **Audio** | Realtek ALC289 (`layout-id = 13`) | Working (`SimpleHDA 1.0.2` + `AppleALC 1.9.8`) |
| **Trackpad / Keyboard** | I2C HID Precision Touchpad + PS/2 Keyboard | Working (`VoodooI2C 2.9.1` + `VoodooI2CHID` + `VoodooPS2Controller 2.3.7`) |
| **Card Reader** | Realtek RTS5260 PCIe SD Card Reader | Working (`RealtekCardReader 0.9.8` + `RealtekCardReaderFriend 1.0.5`) |
| **Sleep / Standby** | S0ix Deep Idle (`PEPD` / `PNP0D80`) | Staged (`S0ixStandby 0.6.24` + `DeepIdleInputWake 1.1.1` — see Sleep section) |

---

## Key Fixes Included

### 1. Triple-Display Support (`con1`–`con3` DisplayPort + Titan Ridge TB3 Hotplug)
- `PciRoot(0x0)/Pci(0x2,0x0)` uses `AAPL,ig-platform-id = 0x3E9B0009` (`09009b3e`), `device-id = 9b3e0000`, `framebuffer-portcount = 4`, and forces connectors `con1` (`pipe 9`), `con2` (`pipe 10`), and `con3` (`pipe 10`) to DisplayPort connector type (`00040000`, flags `87010000`) alongside `enable-dpcd-max-link-rate-fix` and `enable-max-pixel-clock-override`.
- `boot-args` includes `-igfxtypec`, `igfxonln=1`, `igfxfw=2`, `-igfxblt`, and `agdpmod=vit9696` (`igfxagdc=0` removed).
- Custom [acpi-sources/SSDT-TB3_JHL7540TitanRidge.dsl](acpi-sources/SSDT-TB3_JHL7540TitanRidge.dsl) fixes `HRUS._STA = Zero` cleanly, and [acpi-sources/SSDT-TB3HotPlug.dsl](acpi-sources/SSDT-TB3HotPlug.dsl) handles `RP01` Titan Ridge hotplug.
- Verified live with **3 simultaneous extended displays**: Internal `1920x1200@60` + `HP E22 G5` `1920x1080@60` + `DELL P2222H` `1920x1080@60` connected to the **left-side TB3 ports**.

### 2. Native Wi-Fi & Crash-Free Bluetooth on macOS 26 Tahoe
- Replaced legacy `AirportItlwm` / `IntelBTPatcher` with:
  - **`ForbiddenItlwm.kext` `0.7.0`** (`v0.7.0-beta.2`) for native macOS Tahoe `IO80211Family` Wi-Fi (`-itlwmwpa3`).
  - **`BlueToolFixup.kext` `2.7.3`** (`hexxyan/BlueToolFixup-FixA2DP`) + `-btlfxa2dpcheck` + `-btlfxallowanyaddr` to prevent `HCI_Read_Clock` A2DP audio dropouts.
  - **`BTLEAdvFixup.kext` `0.9.11`** + `-btleadv` to keep `bluetoothd` from crashing on Tahoe APFS hash mismatches.
- Correct load order in `config.plist`: `Lilu` → ... → `IntelBluetoothFirmware` → `BlueToolFixup` → `BTLEAdvFixup` → `ForbiddenItlwm`.

> [!IMPORTANT]
> **Before running a macOS OTA update**, temporarily remove `-btleadv` from `boot-args` for one boot (per `ForbiddenItlwm` / `BTLEAdvFixup` documentation), then restore it afterward.

### 3. Modern Standby (`S0ixStandby`) Sleep Configuration *(Staged — Pending First Reboot Test)*
> [!NOTE]
> `S0ixStandby.kext` (`0.6.24`), `DeepIdleInputWake.kext` (`1.1.1`), and `SSDT-DEEPIDLE.aml` ([acpi-sources/SSDT-DEEPIDLE.dsl](acpi-sources/SSDT-DEEPIDLE.dsl)) are **staged in the EFI and awaiting first-reboot Sleep/Wake validation** (`pmset` is already set via `scripts/configure-s0ix-pmset.sh`, `HibernateSkipsPicker = True`, `Timeout = 5`, and `hbfx-ahbm=3` removed from `boot-args`).

Dell Precision 5550 firmware exposes `PEPD` (`PNP0D80`) Modern Standby (S0ix) instead of traditional S3, so standard macOS sleep can shut down or reboot unexpectedly on idle. `S0ixStandby` implements S0 Deep Idle (`SleepType=7`) cleanly with `DeepIdleInputWake` for keyboard/lid wake.

**If you need to roll back S0ix to S4 hibernation:**
1. Run `./scripts/configure-s4-hibernate-pmset.sh` (`hibernatemode 25`), **and**
2. Disable `SSDT-DEEPIDLE.aml`, `S0ixStandby.kext`, and `DeepIdleInputWake.kext` in `EFI/OC/config.plist` (or delete them from `ACPI/` / `Kexts/`).

### 4. Current `boot-args`
```text
agdpmod=vit9696 -igfxtypec igfxonln=1 igfxfw=2 -igfxblt -wegnoegpu -btlfxallowanyaddr -btlfxa2dpcheck -btleadv alcverbs=1 shda-lang=en -itlwmwpa3
```

---

## Included OpenCore Components

- **OpenCore:** `1.0.8` (`Drivers`: `OpenRuntime.efi`, `HfsPlus.efi`, `OpenCanopy.efi`, `ResetNvramEntry.efi`; `SecureBootModel = Disabled`; `HibernateMode = NVRAM`; `HibernateSkipsPicker = True`; `Timeout = 5`)
- **ACPI (`21` enabled `.aml` files):**
  `SSDT-PLUG`, `SSDT-EC-USBX-LAPTOP`, `SSDT-AWAC`, `SSDT-RTC`, `SSDT-PNLF-CFL`, `SSDT-XOSI`, `SSDT-OCWork-dell`, `SSDT-NoHybGfx`, `SSDT-PTSWAKTTS`, `SSDT-TPXX`, `SSDT-MCHC`, `SSDT-DMAC`, `SSDT-MEM2`, `SSDT-PPMC`, `SSDT-SRAM`, `SSDT-TERM`, `SSDT-XSPI`, `SSDT-AC`, `SSDT-TB3_JHL7540TitanRidge`, `SSDT-TB3HotPlug`, `SSDT-DEEPIDLE`
- **Kernel Extensions (`33` enabled bundle entries):**
  `Lilu` `1.7.2`, `VirtualSMC` `1.3.8` (`SMCProcessor`, `SMCBatteryManager`, `SMCDellSensors`, `SMCLightSensor`, `SMCSuperIO`), `WhateverGreen` `1.7.1`, `AppleALC` `1.9.8`, `SimpleHDA` `1.0.2`, `NVMeFix` `1.1.3`, `RestrictEvents` `1.1.6`, `RTCMemoryFixup` `1.0.7`, `HibernationFixup` `1.5.4`, `BrightnessKeys` `1.0.3`, `FeatureUnlock` `1.1.8`, `VoodooPS2Controller` `2.3.7`, `VoodooI2C` `2.9.1` (`VoodooGPIO`, `VoodooI2CServices`, `VoodooInput` `1.1.6`, `VoodooI2CHID` `1.0`), `IntelBluetoothFirmware` `2.4.0`, `BlueToolFixup` `2.7.3`, `BTLEAdvFixup` `0.9.11`, `ForbiddenItlwm` `0.7.0`, `RealtekCardReader` `0.9.8`, `RealtekCardReaderFriend` `1.0.5`, `AGPMInjector` `3.3.4`, `USBMap` `1.1`, `S0ixStandby` `0.6.24`, `DeepIdleInputWake` `1.1.1`

---

## Setup Instructions

1. **BIOS Settings (Dell Precision 5550):**
   - **SATA Operation:** `AHCI`
   - **Secure Boot:** `Disabled`
   - **Thunderbolt Technology Support:** `Enabled` (Security Level: `No Security` / PCIe Tunneling enabled)
   - **Intel SGX:** `Disabled`
   - **VT for Direct I/O (VT-d):** `Enabled` (`DisableIoMapper` or compatible DMAR/TB3 config as applicable)
   - **Wake on USB / AC:** `Disabled` (recommended for predictable sleep)
2. **Generate Unique SMBIOS:**
   - Open `EFI/OC/config.plist` in [ProperTree](https://github.com/corpnewt/ProperTree) or OpenCore Configurator.
   - Generate `MacBookPro16,1` `MLB`, `SystemSerialNumber`, `SystemUUID`, and a valid `ROM` (6-byte MAC) via [GenSMBIOS](https://github.com/corpnewt/GenSMBIOS), and fill `PlatformInfo -> Generic`.
3. **Install to ESP:**
   - Copy `EFI/BOOT` and `EFI/OC` to your target disk's EFI System Partition (`diskutil mount /dev/disk0s1`).
4. **Post-Install Scripts (`scripts/`):**
   - [`scripts/configure-s0ix-pmset.sh`](scripts/configure-s0ix-pmset.sh) — Applies the `S0ixStandby` `pmset` profile (`hibernatemode 0`, `standby 0`, `powernap 0`, `tcpkeepalive 0`, `proximitywake 0`, AC `womp 0`).
   - [`scripts/configure-s4-hibernate-pmset.sh`](scripts/configure-s4-hibernate-pmset.sh) — Restores classic `hibernatemode 25` S4 hibernation if you disable `S0ixStandby`.
   - [`scripts/fix-tahoe-messages-cpu.sh`](scripts/fix-tahoe-messages-cpu.sh) — Blacklists `com.apple.MobileSMS` in `com.apple.suggestions` and restarts `suggestd` / `textunderstandingd` to eliminate Tahoe Messages image-send freezes (`>100%` CPU in `suggestd`).
   - [`scripts/fix-default-mic.rb`](scripts/fix-default-mic.rb) — Sets default macOS audio input to `Built-in Microphone` via CoreAudio so Bluetooth headsets stay in 48 kHz A2DP instead of dropping to 8 kHz HFP.
   - [`scripts/install-keyswap.sh`](scripts/install-keyswap.sh) / [`scripts/remove-keyswap.sh`](scripts/remove-keyswap.sh) — Optional `hidutil` LaunchAgent swapping Left/Right `Option` ↔ `Command` to match physical `Alt`/`Win` placement.

---

## Known Hardware & macOS Caveats

- **No DisplayPort MST on macOS:** macOS natively lacks DisplayPort Multi-Stream Transport (MST). A single USB-C MST dock (such as Dell Pro Dock WD25 / `VMM8431`) only drives **1 external SST display**. Connect external monitors directly to **both left-side TB3 ports** for 2 independent extended external monitors + the internal panel (3 total).
- **Right-Side USB-C Port (`UBTC@0`):** Supports USB data devices on macOS, not external DisplayPort Alt Mode video.
- **Bluetooth HFP Call Microphone Quality:** Intel Bluetooth on macOS exposes `THIRD_PARTY_DONGLE` with 8 kHz CVSD HFP microphone bandwidth only (`BlueToolFixup-FixA2DP 2.7.3` fixes A2DP `HCI_Read_Clock` dropouts, not HFP codec bandwidth). For 48 kHz headphone playback during calls, run [`scripts/fix-default-mic.rb`](scripts/fix-default-mic.rb) or create a Multi-Output / Aggregate setup in **Audio MIDI Setup** using `Built-in Microphone`.
- **Continuity Camera:** Works over **USB** with Wi-Fi off (or `-itlawdloff`). Wireless Continuity Camera fails while Intel `awdl0` is active.

---

## Credits & Upstream Projects

- [Acidanthera](https://github.com/acidanthera) — OpenCore, `Lilu`, `VirtualSMC`, `WhateverGreen`, `AppleALC`, `NVMeFix`, `RestrictEvents`, `RTCMemoryFixup`, `HibernationFixup`, `BrightnessKeys`, `FeatureUnlock`, `VoodooPS2`
- [VoodooI2C](https://github.com/VoodooI2C/VoodooI2C) — Precision I2C trackpad support
- [retropineaple/ForbiddenItlwm](https://github.com/retropineaple/ForbiddenItlwm) — `ForbiddenItlwm` & `BTLEAdvFixup` for macOS Tahoe
- [hexxyan/BlueToolFixup-FixA2DP](https://github.com/hexxyan/BlueToolFixup-FixA2DP) — `BlueToolFixup` A2DP `HCI_Read_Clock` fix
- [OpenIntelWireless](https://github.com/OpenIntelWireless) — `IntelBluetoothFirmware`
- [labrouss/S0ixStandby](https://github.com/labrouss/S0ixStandby) — `S0ixStandby`, `DeepIdleInputWake`, and `SSDT-DEEPIDLE`
- [0xFireWolf/RealtekCardReader](https://github.com/0xFireWolf/RealtekCardReader) — `RealtekCardReader` & `RealtekCardReaderFriend`
- `SimpleHDA` — ALC289 verb/DSP helper (`alcverbs=1 shda-lang=en`)
