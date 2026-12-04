# TWRP device tree — Samsung Galaxy A14 5G (SM-A146P / `a146p`)

TWRP device tree for Samsung Galaxy A14 5G (`SM-A146P`, codename `a146p`, MediaTek MT6833 / Dimensity 700).

> **Status:** Booted and verified on real hardware. Hardware diagnostics confirm the FT8722 touch driver, fastbootd, reboot scripts, and logical partitions. Build-12 fixed build identity, vibrator and diagnostics. Build-13 added a sysfs-based `/usb_otg` Mount entry and `cmode=1` (auto), but the entry used the wrong sysfs prefix (`musb-hdrc` instead of `mt_usb`) and `cmode=1` is ignored while the bootloader sets `usb_restrict=1`, so OTG storage still did not appear. **Build-16 fixed both:** USB disks are matched under `/devices/platform/mt_usb`, and a Type-C watcher switches the MUSB role and the 5 V boost automatically; a GUI USB Role page remains as a fallback. A build-16 hardware test confirmed automatic attach, enumeration and exFAT mount. **Build-18** added patch `0024`, which renamed the stick to `USB-OTG` and hid the empty `Storage` entry in **Mount**, but that build accidentally left the real USB partition without the `Is_Storage` flag, so it was still missing from **Install → Select Storage**. **Build-19** fixed that in code: the wildcard USB partitions are marked as storage. However, the log supplied after the build-19 test still showed the build-18 flag set, and the published build-19 binary was verified to set the new flags, so that boot was still running the previous image. **Build-20** keeps the fix and adds an unmistakable `a146p-otgfix` version tag plus a `USB-OTG: storage fix active` log line, so every test log identifies its build. The fix still needs a successful hardware retest. `/data` decryption is not implemented.

## Latest release

- **Build 20:** https://github.com/Behrooz140/android_device_samsung_a146p/releases/tag/build-20
- **CI run:** https://github.com/Behrooz140/android_device_samsung_a146p/actions/runs/47347717966
- **Build commit:** `b7bd16fb161916cd3ac81db3c4c8761939f2592c`
- **Build tag:** `3.7.1_12-a146p-otgfix`
- **recovery.img SHA256:** `87553efbd7ae7f10f638d6738deebb7ead3cad51af131ec688c2e3ff36f954b3`
- **Odin tar SHA256:** `303d26d003a7312e193747b8b25179352b0a591bfc5f61a04a934077aa725522`
- Previous stable: [build-19](https://github.com/Behrooz140/android_device_samsung_a146p/releases/tag/build-19)

## Device specifications

| Item | Value |
|---|---|
| Model | Samsung Galaxy A14 5G |
| Model number | `SM-A146P` |
| Samsung product name | `a14xmxx` / `a14xm` |
| TWRP device name | `a146p` |
| Chipset | MediaTek MT6833 (Dimensity 700) |
| Architecture | arm64-v8a + armeabi-v7a |
| Android | 15 (One UI 7), SDK 35 |
| Stock build | `A146PXXULEZJ3` / `AP3A.240905.015.A2` |
| Security patch | `2026-09-05` |
| Screen density | 450 dpi |
| Recovery partition | 41,943,040 bytes |
| Boot partition | 33,554,432 bytes |

## Prebuilts source

The kernel, DTB, DTBO, and 185 stock modules in `prebuilt/` were extracted directly from this device's stock `recovery.img` (build `A146PXXULEZJ3`). Two additional modules, `focaltech_tp.ko` and `sec_cmd.ko`, provide FT8722 touch support and are compiled against the same stock kernel version. Stock images and extracted ramdisks are kept outside the tree and are not committed.

| File | Size (bytes) | MD5 |
|---|---:|---|
| `prebuilt/kernel` | 14,092,799 | `40d6b66f8aaeae274197748032b2a141` |
| `prebuilt/dtb.img` | 201,775 | `c242c18278a5de98c972069e902935e6` |
| `prebuilt/dtbo.img` | 51,618 | `58b05a34865d2db035da366d00010147` |
| `prebuilt/modules/` | 24 MB | 187 `.ko` files (185 stock + 2 touch) + 4 metadata files |

Kernel: `6.6.127-android15-8-abA146PXXULEZJ3-4k`

## Boot header

Values read from stock `recovery.img` and set in `BoardConfig.mk`:

```text
header version : 2
page size      : 4096
kernel  addr   : 0x40080000
ramdisk addr   : 0x51100000
tags    addr   : 0x47C80000
dtb     addr   : 0x47C80000
board name     : SRPVH12A021
os version     : 15.0.0 / 2026-09
cmdline        : bootopt=64S3,32N2,64N2 loop.max_part=7
ramdisk format : gzip
```

The cmdline is byte-for-byte identical to stock. `androidboot.selinux=permissive` is not added.

## Build

### GitHub Actions

Run the workflow from the Actions tab or push a `v*` tag. Outputs include `recovery.img`, `twrp_a146p.tar.md5`, checksums, and `pinned-manifest.xml`.

The workflow pins Actions to commit SHAs, verifies the `repo` launcher SHA256, does not use `--no-repo-verify`, and separates build/release permissions.

### Local

```sh
repo init -u https://github.com/minimal-manifest-twrp/platform_manifest_twrp_aosp.git -b twrp-12.1
repo sync -c -j$(nproc)
mkdir -p device/samsung
# place this tree at device/samsung/a146p
. build/envsetup.sh
lunch twrp_a146p-eng
mka recoveryimage -j$(nproc)
```

## Flashing

1. Bootloader must be unlocked.
2. Flash a patched/disabled-verification vbmeta if required by your device state:
   ```sh
   fastboot --disable-verity --disable-verification flash vbmeta vbmeta.img
   ```
3. Flash recovery:
   ```sh
   fastboot flash recovery recovery.img
   fastboot reboot recovery
   ```
   Or flash `twrp_a146p.tar.md5` in Odin **AP** slot.

Never flash `preloader`, `lk`, `tee1`, or `tzar`.

## Current status

| Feature | Status |
|---|---|
| Boot, display, storage | Booted on real hardware; storage/logical partitions verified |
| Touch | Confirmed on hardware: `fts_ts` input device with real DOWN/UP events; FT8722 driver and firmware added |
| Logical partitions / GSI | Confirmed in build-9 hardware logs: dynamic partitions are prepared from `super` |
| Reboot / fastbootd | Confirmed in build-9 hardware logs: BCB/misc writes succeed and TWRP enters fastbootd |
| ADB sideload | USB-state timeout guard added; detection/cancel behavior still needs hardware retest |
| `fastbootd` | Enabled; startup with `--fastboot` confirmed on hardware |
| MTP / ADB | Configfs rules present; adb daemon confirmed running |
| USB-OTG host | Build-16: a Type-C watcher switches MUSB to host and enables the 5 V boost automatically when an OTG adapter is attached. Build-19 fixed the GUI code so the stick appears as `USB-OTG` in **Mount** and **Install → Select Storage**, with no empty `Storage` entry; build-20 isolates that fix and tags itself `a146p-otgfix` for an unambiguous retest. The GUI USB Role button and `usb_role.sh device|host` remain as manual fallbacks. Build-16 hardware test confirmed auto attach/mount; the storage-list fix needs a retest on build-20 |
| Vibrator | Patched to use `/sys/class/leds/vibrator` (the legacy `timed_output` path does not exist) |
| `/data` decryption | Not implemented |
| Backup of logical partitions | Intentionally disabled |

## Build-9 fixes (hardware-confirmed where noted)

- **Touch:** Includes build-8 FT8722 touch fix (driver + firmware).
- **Logical partitions / GSI:** Fixed wipe/flash handling for dynamic/super partitions, enabling proper image flashing to logical partitions (e.g., GSI to `system`). Build-9 logs show all dynamic partitions prepared from `super`.
- **Reboot / Fastbootd:** Fixed reboot handling (BCB/misc fallback). Build-9 logs show the reboot scripts writing the BCB correctly and TWRP entering fastbootd with `--fastboot`.
- **ADB sideload:** Added a USB-state timeout guard to prevent sideload from getting stuck indefinitely; detection still needs hardware retest.
- **Wipe behavior:** Dalvik/cache wipe no longer fails completely when `/data` cannot be mounted; empty/RO logical partition mount errors are handled more cleanly.

## Build-10 changes

- Added `/system/bin/usb_role.sh` for on-demand OTG host/device/auto role switching.
- `twrp-diag.sh` now records how to switch the USB role.
- `tools/verify_recovery.py` now checks that the role script is packaged.
- Local verification: **60 passed, 0 failed**.

## Build-13 changes

- `usb_restrict.sh` set `cmode=1` (auto) instead of forcing `cmode=3` (device).
- `twrp.flags` added a sysfs-based `USB-OTG` storage entry, with `auto` filesystem detection.
- `twrp-diag.sh` records all `sdX` devices, their sysfs paths, partitions, USB bus devices and the `usb-storage` driver so a missing OTG mount can be diagnosed.
- `tools/verify_recovery.py` checks the auto role, the safe OTG entry and the new diagnostics.

Build-13's OTG entry and auto role did not work on hardware; both are corrected in build-16 (below), and patch `0024` fixes the remaining storage labels and the Select Storage entry in build-19.

## Build-16 OTG storage fix (verified)

There were three independent problems:

1. **Wrong sysfs prefix.** `musb_hdrc.ko` registers the glue device from the
   DTB node `/usb0@0x11200000`, then `musb_probe()` calls
   `device_rename(..., "mt_usb")`. The MUSB host controller is a child of that
   device, so USB disks live under
   `/sys/devices/platform/mt_usb/musb-hdrc/...`, not
   `/sys/devices/platform/musb-hdrc`. TWRP matches `DEVPATH` and the coldboot
   `realpath` against the `twrp.flags` prefix, so the old entry never matched
   and no `USB-OTG` partition was ever added.
2. **Malformed `twrp.flags` line.** The build-13 line was a 4-token v2 line
   with semicolon-separated TWRP flags in field 4. TWRP's v2 parser reads field
   4 as comma-separated mount options and field 5 as the TWRP flags, so
   `display=`, `storage` and `backup=` were silently ignored.
3. **`cmode=1` never switches.** The bootloader passes
   `usb_notify_layer.usb_restrict=1`. Samsung's `usb_notify` then returns early
   from `reserve_state_check()` before clearing `booting_delay_sec`, so every
   later VBUS/host event is only stored as a reserve event. The kernel never
   calls the MUSB role switch, and MUSB stays peripheral. In addition, `cmode`
   alone does not power the port: the MUSB node has no `vbus-supply`, and the
   real 5 V boost (the MT6360 charger's `usb-otg-vbus` regulator) is owned by
   `extcon-mtk-usb` and exposed as `vbus_switch`.

The fix mirrors the a14m behaviour, adapted to A146P:

- `system/etc/twrp.flags` now contains one correct fstab v2 line:

  ```text
  /devices/platform/mt_usb /usb_otg auto defaults display="USB-OTG",storage,wipeingui,removable,backup=1
  ```

  The `/devices/` prefix makes TWRP scan `DEVPATH`/`realpath` for matching USB
  disks whenever they appear; each partitioned disk becomes `/usb_otg-1`,
  `/usb_otg-2`, ... and a superfloppy disk is mounted directly. `auto` picks
  vfat/exFAT/NTFS/f2fs/ext4 at mount time. `storage` puts it in **Install →
  Select Storage** as `USB-OTG`, and `backup=1` allows backups to it.
- `usb_restrict.sh` forces `cmode=3` only when `usb_restrict=1`, so adb/MTP
  work at boot.
- The new `usb_role_watch.sh` service follows the Type-C controller, which is
  not affected by `usb_restrict`. On `vbus_switch` 0 → 1 (OTG adapter
  attached) it sets `cmode=2`, forces the boost off then on, and triggers a
  background SCSI rescan. On 1 → 0 (adapter removed) the port is unpowered
  and the watcher returns MUSB to `cmode=3` so adb works again. It only acts
  on a transition, so a manual choice is not undone until the cable changes.
  Both role scripts only count `sdX` disks below the USB glue device, so the
  internal UFS LUNs `sda`/`sdb`/`sdc` cannot defeat the rescan retries.
- `usb_role.sh` performs the same two writes (role + `vbus_switch`) and
  remains the manual fallback.
- Patch `0023-usb-otg-gui-toggle` adds **Mount → USB Role (OTG/ADB)** with
  **USB Host (OTG)** and **USB Device (ADB)** buttons, which call
  `usb_role.sh`.
- `twrp-diag.sh` records `cmode`, `usb_restrict`, the `mt_usb`/`musb-hdrc`
  tree, every `vbus_switch` node, the watcher log, `sdX` partitions, SCSI
  devices and the relevant dmesg lines.

Build-16 confirmed automatic attach, enumeration and mount on hardware; the GUI label issue found in that test is addressed by patch `0024` (below), which builds 19 and 20 complete. The exact `vbus_switch` path is
expected to be `/sys/devices/platform/extcon_usb/vbus_switch`, with
`/sys/class/extcon/*/device/vbus_switch` as a fallback.

## Build-16 hardware test

With an OTG stick attached, the build-16 diagnostics showed:

- `usb_restrict=1`, `cmode=2`, `vbus_switch=1`, watcher log
  `host: cmode=2 vbus=1`; Type-C reported `[host]` / `[source]`.
- `sdd` appeared under `/devices/platform/mt_usb/musb-hdrc/usb1/...`,
  `/usb_otg-1` was mounted automatically with `exfat-fuse`
  (59118 MB, 31102 MB free) and files were written to it.

Two GUI issues remained: the disk was named **Storage 1** and an empty
**Storage** entry was listed as well (four entries in Select Storage).
Cause: TWRP's `Translate_Partition_Display_Names()` renames every
`/devices/` sysfs entry to `Storage`; the sysfs parent itself is exposed
as a storage entry even though it has no block device; and wildcard
subpartitions do not inherit `backup=1`. Patch `0024` keeps the
`display="USB-OTG"` name for the first hotplugged disk (`USB-OTG`, with
`USB-OTG 2`, `USB-OTG 3`, ... for any additional disks), hides the empty
placeholder from Mount / Select Storage, and makes the real USB partitions
removable, wipeable and backup-capable. A superfloppy stick (no partition
table) keeps the parent entry visible as `USB-OTG` instead of being hidden.

Build-18 applied an earlier version of this patch and was retested on
hardware: `USB-OTG` appeared in **Mount** and the empty `Storage` entry was
gone, but the stick was still missing from **Install → Select Storage**. The
hygiene hunk that hides the sysfs parent sets `Is_Storage = false` on
`/usb_otg`; the wildcard subpartition then copied that flag from its parent,
so `/usb_otg-1` was never offered as a storage target. Build-19 corrects the
inherit rule: subpartitions of a `/devices/` sysfs parent are explicitly
marked `Is_Storage`/`Can_Be_Backed_Up`/wipeable, while the parent stays
hidden. Build-19 includes this patch and still needs a hardware retest.

The build-19 test log was then inspected: `/usb_otg-1` still carried only
`Can_Be_Mounted Is_SubPartition Removable IsPresent`, exactly the build-18
flag set. Extracting `system/bin/recovery` from both release ramdisks
confirmed that build-19 sets the extra flags and build-18 does not, so that
boot predated the fix. Build-20 includes the same patch, logs
`USB-OTG: storage fix active for '/usb_otg-1'`, and reports
`3.7.1_12-a146p-otgfix`; both make the running build obvious in the next log.

## USB-OTG host mode and Mount

Plug an OTG adapter with a USB stick into the phone. The Type-C controller
enables the charger's 5 V boost; `usb_role_watch.sh` sees the `vbus_switch`
transition, puts MUSB into host mode and rescans SCSI. TWRP then adds the disk
to **Mount** and to **Install → Select Storage** as `USB-OTG` without any
button press:

- partitioned USB disk: `/usb_otg-1`, `/usb_otg-2`, ... (one per partition);
- superfloppy (filesystem directly on the disk): the disk itself;
- filesystem is detected with `auto` (vfat/exFAT/NTFS/f2fs/ext4);
- the entry is removable, can be wiped from the GUI and can be used as a
  backup target.

`sda`, `sdb` and `sdc` are internal UFS LUNs; they are deliberately excluded.
USB disks normally appear as a later `sdX` device (`sdd`, `sde`, ...). Never
hardcode `/dev/block/sda1` from the a14m eMMC tree here.

Manual fallbacks:

```sh
adb shell /system/bin/usb_role.sh host    # cmode 2 + 5 V: OTG devices, adb drops
adb shell /system/bin/usb_role.sh auto    # cmode 1: Type-C/PD stack chooses
adb shell /system/bin/usb_role.sh device  # cmode 3: restore adb/MTP
adb shell /system/bin/usb_role.sh         # print current cmode
```

The same commands are available from the Mount page's **USB Role (OTG/ADB)**
button or from TWRP's Terminal. When `usb_restrict=1`, a reboot returns to
device mode through `usb_restrict.sh`; if an OTG adapter is still attached,
the watcher switches back to host automatically.

## Diagnostics

`twrpdiag` writes to `/cache/twrp-diag` and `/tmp/twrp-diag`. It does not mount `/metadata` read-write, dump raw partition headers, or copy TEE logs. Hardware diagnostics also confirmed the FT8722 touch events, the USB-restrict boot state, and the expected FBE mount failure for `/data`. The legacy `timed_output` vibrator path was missing, so patch `0019` makes TWRP use this device's LED-class vibrator instead.

```sh
adb pull /cache/twrp-diag/diag.txt
adb pull /tmp/recovery.log
```

Review logs before sharing; `dmesg` may contain device identifiers.

## Remaining work

1. Hardware retest build-20: confirm the version reads `3.7.1_12-a146p-otgfix` and `recovery.log` contains `USB-OTG: storage fix active for '/usb_otg-1'`, then plug/unplug an OTG stick and confirm it appears as **USB-OTG** in **Mount** and **Install → Select Storage** (three entries only: Internal Storage, MicroSD, USB-OTG) and mounts automatically; also test the GUI USB Role buttons, adb/MTP on the PC, sideload/cancel, auto-reboot, logical wipe and GSI flash to `system`. Build-12 diagnostics confirmed touch, modules and prop overrides.
2. Confirm exact `super` partition size with `fastboot getvar all` or `lsblk -b`.
3. Port A146P-specific `/data` decryption only when matching A146P TEE/KeyMint/gatekeeper blobs are available.
4. `keydata` and `keyrefuge` exist on this variant but are FBE-protected and cannot be mounted in TWRP yet; verify `carrier` and `hidden` separately (they were outside the sampled `by-name` list).

## Sensitive partitions

`efs`, `persist`, and `nvdata` contain IMEI/radio/sensor data. Keep them read-only/backup-only; never enable wipe for them.
