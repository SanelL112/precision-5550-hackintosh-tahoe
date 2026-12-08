# Dell Precision 5550 — OpenCore 1.0.8 EFI for macOS 26.7.3 Tahoe

Working OpenCore EFI, custom ACPI sources, and post-install scripts for the **Dell Precision 5550** running **macOS 26.7.3 Tahoe** (`25G342`) with OpenCore `1.0.8` and SMBIOS `MacBookPro16,1`.

> [!WARNING]
> **SMBIOS scrubbed:** `PlatformInfo -> Generic` in [EFI/OC/config.plist](EFI/OC/config.plist) contains placeholder values (`MLB`, `SystemSerialNumber`, `SystemUUID`, `ROM`). You **must** generate your own unique `MacBookPro16,1` SMBIOS with [GenSMBIOS](https://github.com/corpnewt/GenSMBIOS) before booting or signing in to Apple services.

---

## Hardware Specifications

| Component | Details | Status on macOS 26.7.3 Tahoe |
| :--- | :--- | :--- |
| **Laptop** | Dell Precision 5550 | — |
| **CPU** | Intel Core i7-10750H (Comet Lake-H) | Working (`SSDT-PLUG`, `SMCProcessor`, `CPUFriend 1.3.0`) |
| **iGPU** | Intel UHD Graphics 630 (`8086:9BC4`, spoofed `8086:3E9B`) | Working (`0x3E9B0009`, 3 simultaneous displays) |
| **dGPU** | NVIDIA Quadro T1000 / T2000 (Turing) | Disabled (`SSDT-NoHybGfx.aml` + `-wegnoegpu`) |
| **Display** | 15.6" FHD+ `1920x1200@60` (`con0` eDP) | Working (backlight + `BrightnessKeys`) |
| **Thunderbolt 3** | Intel JHL7540 Titan Ridge (`RP01`) — left-side TB3 ports | Working (DP Alt Mode + hotplug via left ports) |
| **Right USB-C** | Type-C port (`UBTC@0` UCSI) | USB data working (see display note below) |
| **Wi-Fi** | Intel AX201 CNVi (`8086:06F0`) | Working (`ForbiddenItlwm.kext 0.7.0`, native `IO80211Family`) |
| **Bluetooth** | Intel AX201 CNVi (`8087:0026`) | Working (`IntelBluetoothFirmware 2.4.0` + custom `BlueToolFixup 2.7.3` + `BTLEAdvFixup 0.9.11`) |
| **Audio** | Realtek ALC289 (`layout-id = 13`) | Working (`SimpleHDA 1.0.2` + `AppleALC 1.9.8` with boot/wake COEF fix) |
| **Trackpad / Keyboard** | I2C HID Precision Touchpad + PS/2 Keyboard | Working (`VoodooI2C 2.9.1` + `VoodooI2CHID` + `VoodooPS2Controller 2.3.7`) |
| **Card Reader** | Realtek RTS5260 PCIe SD Card Reader | Working (`RealtekCardReader 0.9.8` + `RealtekCardReaderFriend 1.0.5`) |
| **Sleep / Standby** | S0ix Deep Idle (`PEPD` / `PNP0D80`) | Loaded (`S0ixStandby 0.6.24` + `DeepIdleInputWake 1.1.1`) |

---

## Key Fixes Included

### 1. Triple-Display Support (`con1`–`con3` DisplayPort + Titan Ridge TB3 Hotplug)
- `PciRoot(0x0)/Pci(0x2,0x0)` uses `AAPL,ig-platform-id = 0x3E9B0009` (`09009b3e`), `device-id = 9b3e0000`, `framebuffer-portcount = 4`, and forces connectors `con1` (`pipe 9`), `con2` (`pipe 10`), and `con3` (`pipe 10`) to DisplayPort connector type (`00040000`, flags `87010000`) alongside `enable-dpcd-max-link-rate-fix` and `enable-max-pixel-clock-override`.
- `boot-args` includes `-igfxtypec`, `igfxonln=1`, `igfxfw=2`, `-igfxblt`, and `agdpmod=vit9696` (`igfxagdc=0` removed).
- Custom [acpi-sources/SSDT-TB3_JHL7540TitanRidge.dsl](acpi-sources/SSDT-TB3_JHL7540TitanRidge.dsl) fixes `HRUS._STA = Zero` cleanly, and [acpi-sources/SSDT-TB3HotPlug.dsl](acpi-sources/SSDT-TB3HotPlug.dsl) handles `RP01` Titan Ridge hotplug.
- Verified live with **3 simultaneous extended displays**: Internal `1920x1200@60` + `HP E22 G5` `1920x1080@60` + `DELL P2222H` `1920x1080@60` connected to the **left-side TB3 ports**.

### 2. Native Wi-Fi, Crash-Free Bluetooth & 16 kHz mSBC WBS (`-btlfxwbs`)
- Replaced legacy `AirportItlwm` / `IntelBTPatcher` with:
  - **`ForbiddenItlwm.kext` `0.7.0`** (`v0.7.0-beta.2`) for native macOS Tahoe `IO80211Family` Wi-Fi (`-itlwmwpa3`).
  - **Custom `BlueToolFixup.kext` `2.7.3`** (built from `hexxyan/BlueToolFixup-FixA2DP` + [patches/BlueToolFixup-WBS.patch](patches/BlueToolFixup-WBS.patch)):
    - `-btlfxa2dpcheck` + `-btlfxallowanyaddr` — fixes `HCI_Read_Clock` A2DP audio dropouts on W1/H1/H2 Apple headphones.
    - `-btlfxwbs` — in-memory `_cs_validate_page` patches on `/usr/sbin/bluetoothd` (`isWbsSupported_chipset`, sync `0xe13` in `BT_VSC_WriteWBSEnable`, and USB ISOC Alt-Setting `6` `63`-byte frames in `SetISOCAlternateInterface`) to unlock **16 kHz mSBC Wideband Speech** on Intel AX201 (`THIRD_PARTY_DONGLE`). Pass `-btlfxwbsalt4` to keep Apple's default Alt-Setting `4`, or remove `-btlfxwbs` to disable.
  - **`BTLEAdvFixup.kext` `0.9.11`** + `-btleadv` to keep `bluetoothd` from crashing on Tahoe APFS hash mismatches.
- Correct load order in `config.plist`: `Lilu` → ... → `IntelBluetoothFirmware` → `BlueToolFixup` → `BTLEAdvFixup` → `ForbiddenItlwm`.

> [!IMPORTANT]
> **Before running a macOS OTA update**, temporarily remove `-btleadv` from `boot-args` for one boot (per `ForbiddenItlwm` / `BTLEAdvFixup` documentation), then restore it afterward.

### 3. Modern Standby (`S0ixStandby`) Sleep Configuration
`S0ixStandby.kext` (`0.6.24`), `DeepIdleInputWake.kext` (`1.1.1`), and `SSDT-DEEPIDLE.aml` ([acpi-sources/SSDT-DEEPIDLE.dsl](acpi-sources/SSDT-DEEPIDLE.dsl)) are installed with `pmset` configured via [scripts/configure-s0ix-pmset.sh](scripts/configure-s0ix-pmset.sh) (`HibernateSkipsPicker = True`, `Timeout = 5`, `hbfx-ahbm=3` removed).

Dell Precision 5550 firmware exposes `PEPD` (`PNP0D80`) Modern Standby (S0ix) instead of traditional S3, so standard macOS sleep can shut down or reboot unexpectedly on idle. `S0ixStandby` implements S0 Deep Idle (`SleepType=7`) with `DeepIdleInputWake` for keyboard/lid wake.

**If you need to roll back S0ix to S4 hibernation:**
1. Run `./scripts/configure-s4-hibernate-pmset.sh` (`hibernatemode 25`), **and**
2. Disable `SSDT-DEEPIDLE.aml`, `S0ixStandby.kext`, and `DeepIdleInputWake.kext` in `EFI/OC/config.plist` (or delete them from `ACPI/` / `Kexts/`).

### 4. CPU Power Management (`CPUFriend 1.3.0`)
- Added **`CPUFriend.kext` `1.3.0`** + custom **`CPUFriendDataProvider.kext`** generated from `MacBookPro16,1` (`Mac-E1008331FDC96864.plist`) with `epp = 0x00` and `perf-bias = 0x00` across all 3 `FrequencyVectors` (keeping `1000 MHz` `CPUFloor`, `lpm_ratio`, and `hwp` intact) so XCPM allows full Turbo Boost instead of holding `EPP = 0x80`.
- *Power adapter note:* Dell's Precision 5550 expects a `130W` Dell USB-C adapter for maximum sustained turbo; lower-wattage USB-C PD chargers (e.g. `60W`) can still be capped by Dell's EC under heavy multi-core load regardless of macOS settings.

### 5. Realtek ALC289 Headphone Amp & CTIA COEF Tuning (`AppleALC` Layout 13)
- Updated `HDAConfigDefault` (`CodecID = 283902601`, `LayoutID = 13`) inside `EFI/OC/Kexts/AppleALC.kext/Contents/Info.plist` (`ConfigData` + `WakeConfigData`) with Linux `realtek.c` / `alc269.c` `alc225_pre_hsmode` + CTIA + High-Power COEF verbs:
  - `0x20[0x45] = 0xd689` (CTIA combo-jack mode)
  - `0x20[0x4a] = 0x2020` (`alc225_pre_hsmode` / `alc225_init`)
  - `0x57[0x05] = 0x3680` (clears bit 14 Direct Drive HP Amp override)
  - `0x20[0x63] = 0x4f00` (CTIA bit 14 gating)
  - `0x57[0x04] = 0x826c` (High Power headphone amp mode `0x4`)
- Verified live via `alc-verb` (clears background haze/improves IEM clarity) and persisted across both cold boot and S0ix/S3 wake (`WakeVerbReinit = True`).

### 6. Current `boot-args`
```text
agdpmod=vit9696 -igfxtypec igfxonln=1 igfxfw=2 -igfxblt -wegnoegpu -btlfxallowanyaddr -btlfxa2dpcheck -btlfxwbs -btleadv alcverbs=1 shda-lang=en -itlwmwpa3
```

---

## Included OpenCore Components

- **OpenCore:** `1.0.8` (`Drivers`: `OpenRuntime.efi`, `HfsPlus.efi`, `OpenCanopy.efi`, `ResetNvramEntry.efi`; `SecureBootModel = Disabled`; `HibernateMode = NVRAM`; `HibernateSkipsPicker = True`; `Timeout = 5`)
- **ACPI (`21` enabled `.aml` files):**
  `SSDT-PLUG`, `SSDT-EC-USBX-LAPTOP`, `SSDT-AWAC`, `SSDT-RTC`, `SSDT-PNLF-CFL`, `SSDT-XOSI`, `SSDT-OCWork-dell`, `SSDT-NoHybGfx`, `SSDT-PTSWAKTTS`, `SSDT-TPXX`, `SSDT-MCHC`, `SSDT-DMAC`, `SSDT-MEM2`, `SSDT-PPMC`, `SSDT-SRAM`, `SSDT-TERM`, `SSDT-XSPI`, `SSDT-AC`, `SSDT-TB3_JHL7540TitanRidge`, `SSDT-TB3HotPlug`, `SSDT-DEEPIDLE`
- **Kernel Extensions (`35` enabled bundle entries):**
  `Lilu` `1.7.2`, `CPUFriend` `1.3.0`, `CPUFriendDataProvider`, `VirtualSMC` `1.3.8` (`SMCProcessor`, `SMCBatteryManager`, `SMCDellSensors`, `SMCLightSensor`, `SMCSuperIO`), `WhateverGreen` `1.7.1`, `AppleALC` `1.9.8` (custom ALC289 Layout 13 COEFs), `SimpleHDA` `1.0.2`, `NVMeFix` `1.1.3`, `RestrictEvents` `1.1.6`, `RTCMemoryFixup` `1.0.7`, `HibernationFixup` `1.5.4`, `BrightnessKeys` `1.0.3`, `FeatureUnlock` `1.1.8`, `VoodooPS2Controller` `2.3.7`, `VoodooI2C` `2.9.1` (`VoodooGPIO`, `VoodooI2CServices`, `VoodooInput` `1.1.6`, `VoodooI2CHID` `1.0`), `IntelBluetoothFirmware` `2.4.0`, `BlueToolFixup` `2.7.3` (custom WBS + FixA2DP), `BTLEAdvFixup` `0.9.11`, `ForbiddenItlwm` `0.7.0`, `RealtekCardReader` `0.9.8`, `RealtekCardReaderFriend` `1.0.5`, `AGPMInjector` `3.3.4`, `USBMap` `1.1`, `S0ixStandby` `0.6.24`, `DeepIdleInputWake` `1.1.1`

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
- **Bluetooth HFP Call Microphone Quality:** Intel Bluetooth on macOS exposes `THIRD_PARTY_DONGLE` with 8 kHz CVSD HFP by default. Our custom `BlueToolFixup.kext` adds `-btlfxwbs` for 16 kHz mSBC Wideband Speech (`-btlfxwbsalt4` fallback available); for full **48 kHz stereo A2DP** playback during calls, use [`scripts/fix-default-mic.rb`](scripts/fix-default-mic.rb) or wrap your Bluetooth output in an **Audio MIDI Setup Multi-Output Device** with `Built-in Microphone` / iPhone Microphone.
- **Continuity Camera:** Works over **USB** with Wi-Fi off (or `-itlawdloff`). Wireless Continuity Camera fails while Intel `awdl0` is active.

---

## Credits & Upstream Projects

- [Acidanthera](https://github.com/acidanthera) — OpenCore, `Lilu`, `CPUFriend`, `VirtualSMC`, `WhateverGreen`, `AppleALC`, `NVMeFix`, `RestrictEvents`, `RTCMemoryFixup`, `HibernationFixup`, `BrightnessKeys`, `FeatureUnlock`, `VoodooPS2`
- [VoodooI2C](https://github.com/VoodooI2C/VoodooI2C) — Precision I2C trackpad support
- [retropineaple/ForbiddenItlwm](https://github.com/retropineaple/ForbiddenItlwm) — `ForbiddenItlwm` & `BTLEAdvFixup` for macOS Tahoe
- [hexxyan/BlueToolFixup-FixA2DP](https://github.com/hexxyan/BlueToolFixup-FixA2DP) — `BlueToolFixup` A2DP `HCI_Read_Clock` fix
- [OpenIntelWireless](https://github.com/OpenIntelWireless) — `IntelBluetoothFirmware`
- [labrouss/S0ixStandby](https://github.com/labrouss/S0ixStandby) — `S0ixStandby`, `DeepIdleInputWake`, and `SSDT-DEEPIDLE`
- [0xFireWolf/RealtekCardReader](https://github.com/0xFireWolf/RealtekCardReader) — `RealtekCardReader` & `RealtekCardReaderFriend`
- `SimpleHDA` — ALC289 verb/DSP helper (`alcverbs=1 shda-lang=en`)
