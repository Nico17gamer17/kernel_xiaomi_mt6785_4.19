# Begonia 4.19 kernel — experimental branch

A custom kernel for the **Xiaomi Redmi Note 8 Pro (begonia)**: MediaTek
Helio G90T (MT6785, 2× Cortex-A76 + 6× Cortex-A55), Mali-G76 MC4 GPU.

It is the LineageOS `lineage-23.2` 4.19 kernel with a series of patches on
top: improvements ported from the [POX begonia kernel](https://github.com/POX-project/pox-begonia-kernel)
(4.14), KernelSU root, and new features: charge control, a battery
drain monitor, CPU and GPU controls, a display refresh overclock,
KCAL-style display color, plus a KernelSU module with a WebUI to control
all of it.

> ⚠️ **Experimental.** This is the `claude/pox-full-experimental` branch.
> It is tested on a single phone (AxionOS 2.9 and Lunaris-AOSP 3.14, both
> Android 16). Back up your
> `boot` partition before flashing, use it at your own risk, and keep an
> eye on temperatures while charging. The zip also installs the device
> tree of this kernel in `boot`, so it can start on ROMs that ship a 4.14
> kernel, and the kernel has what those ROMs expect (patches 0047-0053).
> Lunaris-AOSP 3.14 boots and works on the same phone; it can show screen
> glitches now and then, see the
> [Lunaris fix](ksu-modules/lunaris_fix) module. Restore the `boot` backup
> to go back: a 4.14 zip without its own device tree is not enough.
>
> HyperOS 4 (Android 17) ports: patch 0054 gets past the kernel version
> check that rebooted the phone (`bpfloader-failed`), and one phone has
> booted a port with it. Patch 0055 accepts its video daemon, which speaks
> the protocol of the 4.14 kernels: with it the phone reaches the lock
> screen, and froze there. Patch 0056 stops that freeze from taking the whole
> kernel with it, and its log named the cause: the secure element (the chip
> behind NFC payments) had no power. Patch 0057 fixes that; it has not been
> tried on a phone yet.
>
> One UI 9 port v24 (Android 17): everything that ROM needs from its 4.14
> kernel was compared with this one and only optional performance nodes are
> missing. It boots on a phone, but KernelSU modules did not start: `init` of
> Android 17 reads `init.rc` in a new way. Patch 0058 fixes that, and a phone
> with this ROM now runs its module.

> ❗ **Root manager: the official KernelSU app, v3.3.2.**
> `ksud` loads no module unless the app and the kernel speak the same protocol
> (UAPI), and this kernel speaks number 7, the one of
> [KernelSU v3.3.2](https://github.com/tiann/KernelSU/releases/tag/v3.3.2).
> The KernelSU-Next app is not accepted any more: uninstall it first, your
> modules stay. Then open KernelSU once and reboot, so that it replaces the
> `ksud` of the previous app. Modules that change files of `/system` need a
> [metamodule](https://kernelsu.org/guide/metamodule.html), such as
> `meta-overlayfs`.
>
> KernelSU itself needs a 5.10 kernel. What this one carries is its port to
> older kernels, the `legacy` branch of
> [KernelSU-Next](https://github.com/KernelSU-Next/KernelSU-Next/tree/legacy)
> (December 2026), with the [patches](patches/kernelsu) listed below.

The Spanish version of the full documentation is in
[`patches/README.md`](patches/README.md).

## Contents

- [Installation](#installation)
- [Features](#features)
- [Begonia Tweaks module and WebUI](#begonia-tweaks-module-and-webui)
- [Usage reference](#usage-reference)
- [Patch list](#patch-list)
- [Building](#building)
- [Not included](#not-included)
- [Credits](#credits)

## Installation

1. Open the [Actions](https://github.com/Nico17gamer17/kernel_xiaomi_mt6785_4.19/actions) tab, pick the latest successful
   **Build begonia kernel** run on this branch and download the
   `begonia-419-ksu-…` artifact (a GitHub account is required to
   download artifacts). Unzip it once: inside is the flashable
   AnyKernel3 zip.
2. Back up `boot` in TWRP.
3. Flash the AnyKernel3 zip in TWRP and reboot.
4. Install the **KernelSU app v3.3.2** ([release page](https://github.com/tiann/KernelSU/releases/tag/v3.3.2),
   see the note above), open it, reboot, then install
   the [Begonia Tweaks](ksu-modules/begonia_tweaks) module (and
   [Display OC](ksu-modules/display_oc) if you want the refresh rate
   overclock). On Lunaris-AOSP 3.14, [Lunaris fix](ksu-modules/lunaris_fix)
   changes two things of the ROM, not of the kernel: SurfaceFlinger waits
   for the GPU to finish each frame (as on AxionOS), and if the fingerprint
   reader does not answer, its service is turned off, because the ROM calls
   it about 200 times per second without end. Whether the first one cures the
   glitches is not confirmed yet. To build the module zips, zip the
   *contents* of each folder (`module.prop` at the root of the zip).

To go back, restore the `boot` backup.

## Features

**Root**
- KernelSU (UAPI 7, `legacy` branch of KernelSU-Next), with manual hooks so
  `su` works for apps on this non-GKI kernel. Requires the
  [official app v3.3.2](https://github.com/tiann/KernelSU/releases/tag/v3.3.2).
- Charge limit, resume level, power cap (5–18 W), extra thermal guard and
  bypass mode (run from the charger without charging the battery), in
  `/sys/kernel/battery_protection`.
- Charge profiles: `health` (80 %, 10 W, 40 °C guard), `normal` (stock)
  and `fast`.
- Safety timers stay **enabled**; factory current and thermal limits are
  never exceeded.
- `/sys/kernel/battery_info`: cycle count, health, real capacity,
  current, voltage and temperature from the fuel gauge.
- `/sys/kernel/battery_monitor`: drain since unplug, split by screen on
  and screen off, with %/hour and deep sleep percentage. It polls
  nothing and never wakes the device.
- CPU saver: caps both clusters while Kprofiles is in battery mode,
  which turns on by itself when the screen is off.
- Wakelock blocker (Boeffla style), empty list by default.

**Performance**
- Kprofiles v6 (battery / balanced / performance, automatic battery mode
  with the screen off).
- BORE scheduler, tunable schedutil (`freq_margin`, `hispeed_*`,
  `iowait_boost_enable`), conservative governor.
- `-O3` and ThinLTO, Cortex-A55/A76 tuning, zram lz4, block writeback
  throttling.
- GPU: standard `/sys/kernel/gpu` interface (min/max clock, load, clock,
  table), Kprofiles link (battery caps the GPU, performance raises the
  floor), short GPU boost on touch, ceiling raised to 850 MHz by default
  (selectable 806/850/900 MHz), memory usage in `/proc/mali/gpu_memory`.
- Network: fq_codel by default, CAKE and PIE available, BBR plus 8 more
  TCP congestion controls, TCP Fast Open.

**Display**
- Optional refresh rate overclock, 60–70 Hz. The kernel advertises the
  new rate to the MediaTek composer, so Android really renders at it, and
  the Display OC module tunes SurfaceFlinger's timing to match.
- KCAL-style color: red/green/blue, saturation and hue on the hardware
  color correction engine, working together with Android's night light.

**Audio and input**
- Extra headphone gain (+0–8 dB) and mic gain (+0–24 dB) on the MT6359
  codec.
- Touch game mode, sensitivity and double-tap-to-wake; vibration
  strength and torch brightness (never above stock).

**Other**
- `md_patcher` module built against this exact kernel for
  [pox-imei-fixer](https://github.com/POX-project/pox-imei-fixer) /
  [mtk_imei](https://github.com/timjosten/mtk_imei). **Only use it to
  restore your own phone's original IMEI** (the one on the box or label).
- Extra filesystems (F2FS compression, Btrfs, NTFS, ISO9660, UDF) and
  ARMv8 crypto extensions.

## Begonia Tweaks module and WebUI

None of the kernel nodes remember their values across reboots. The
`begonia_tweaks` KernelSU module applies your settings at every boot and
adds a **WebUI**: in the KernelSU manager, open **Modules** and tap
*Begonia Tweaks*.

The panel is in **English and Spanish** (selector at the top right; it
starts in the language of the phone). It has three screens:

- **Stats**, refreshed every 3 seconds while it is open: battery (level,
  power, current, voltage, temperature, health, cycles), load of each CPU
  core, CPU temperature and clocks, GPU load and clock, RAM and zram,
  refresh rate, uptime and the drain monitor.
- **Settings**, in the tabs below.
- **About**: versions and what was applied at the last boot.

| Tab | Controls |
|---|---|
| CPU | Kprofiles mode, CPU saver caps for the A55 and A76 clusters, governor, schedutil margin and I/O boost, BORE |
| GPU | Top speed (806/850/900 MHz), min/max clock, touch boost, Kprofiles limits |
| Battery | Charging profiles, charge limit, resume level, power cap, 900 mA from a computer, thermal guard, bypass, wakelock blocker with the list of what kept the phone awake |
| Display | Refresh rate at boot (needs the Display OC module), vivid colors, red/green/blue, saturation, hue |
| Other | Touch sensitivity, double tap to wake, vibration strength, headphone and mic gain, flashlight level, TCP algorithm, I/O scheduler, swappiness |

The flashlight is the only control that is not saved. Blocking the wrong
wakelock can delay notifications or alarms; the ones of Android itself,
the alarms and the modem are left out of the list. A ROM that writes the
same nodes after boot (governor, swappiness, I/O scheduler) can replace
the value of the module.

Every change is applied immediately and saved to
`/data/adb/begonia_tweaks.conf`, a plain `key=value` file you can also
edit by hand. To apply it without rebooting:

```sh
su -c sh /data/adb/modules/begonia_tweaks/apply.sh
cat /data/adb/begonia_tweaks.log   # OK / FAIL (out of range) / SKIP (node missing)
```

Settings whose node does not exist in the installed kernel are greyed
out in the WebUI and skipped at boot.

**Display OC module**: writes the refresh rate from
`/data/adb/display_oc.conf` early in boot (`post-fs-data`), before
Android reads it, and scales SurfaceFlinger's `debug.sf.hwc.min.duration`
to the new frame time. If a boot does not complete, the next boot drops
back to 60 Hz on its own.

## Usage reference

All nodes need root. Values reset at reboot unless you use the module.

### Charging — `/sys/kernel/battery_protection`

```sh
echo health > charge_profile   # health | normal | fast (salud / rapida also work)
echo 80 > charge_limit         # stop at 80 % (50-99; 0 or 100 = no limit)
echo 75 > charge_resume        # resume at 75 % (20-99; 0 = limit - 5)
echo 12 > charge_watt          # power cap in W (5-18)
echo 1  > thermal_guard        # stop charging when the battery gets hot
echo 42 > temp_limit           # ... at 42 °C (30-55)
echo 38 > temp_resume          # ... resume at 38 °C (25-54; 0 = limit - 2)
echo 1  > bypass_mode          # hold charging, run from the charger
cat status                     # e.g. CHARGE_LIMIT_REACHED (80%, resume at 75%)
```

| Profile | Limit | Resume | Power | Thermal guard | PC USB port |
|---|---|---|---|---|---|
| `health` | 80 % | 75 % | 10 W | 40 °C (resume 37 °C) | 500 mA |
| `normal` | none | — | 18 W | system only | 500 mA |
| `fast` | none | — | 18 W | 48 °C (resume 45 °C) | 900 mA |

18 W is the phone's maximum, so `fast` only charges faster than `normal`
on a computer's USB port. Below 20 % the phone always charges.

### Battery information and drain

```sh
cat /sys/kernel/battery_info/{cycle_count,health,capacity_full_mah,current_ma,voltage_mv,temp}
cat /sys/kernel/battery_monitor/status
echo 1 > /sys/kernel/battery_monitor/reset
```

```
since unplug: 5h10m, 100% -> 71%
screen on:  1h32m, -21% (13.6%/h)
screen off: 3h38m, -8% (2.2%/h), deep sleep 94%
deep sleep since boot: 81%
```

If deep sleep stays below ~85 % and screen-off drain above ~1.5 %/h,
something keeps waking the phone; check `/proc/wakeup_sources`.

### CPU saver — `/sys/kernel/cpu_saver`

```sh
cat status
echo 1500 > little_max   # A55 cap in MHz while in battery mode (0 = none)
echo 1400 > big_max      # A76 cap in MHz while in battery mode (0 = none)
echo 0 > enabled
```

Kprofiles mode: `echo 1 > /sys/kernel/kprofiles/kp_mode`
(0 off, 1 battery, 2 balanced, 3 performance).

### GPU — `/sys/kernel/gpu`

```sh
cat gpu_model gpu_busy gpu_clock gpu_freq_table status
echo 600 > gpu_min_clock        # MHz, 0 = no floor
echo 700 > gpu_max_clock        # MHz, 0 = no cap
echo 1   > touch_boost          # floor raised to touch_boost_freq on touch
echo 570 > touch_boost_freq
echo 150 > touch_boost_ms       # 20-2000
echo 1   > kprofiles_link       # battery: cap at kprofiles_battery_max (720)
                                # performance: floor at kprofiles_performance_min (520)
```

Requests are combined (highest floor, lowest cap; the cap wins) and
applied through GED's own boost and ceiling hooks, so GED's thermal limit
still overrides them. The overall ceiling is chosen in
`/proc/gpufreq/gpufreq_level`: `0` = 806 MHz (stock), `1` = 850 MHz
(default), `2` = 900 MHz.

### Display

```sh
echo 66 > /sys/kernel/display_oc/refresh_rate   # 60-70 Hz, panel only
cat /sys/kernel/display_oc/pll_clock            # DSI clock (stock 553)
```

Android only reads the refresh rate at boot, so for Android to render at
the new rate, set it with the Display OC module
(`echo 70 > /data/adb/display_oc.conf`, then reboot). Every panel has a
different limit; go up step by step. A higher MIPI clock uses slightly
more power and can add some interference in a few cellular bands.

```sh
cd /sys/kernel/display_color
echo 240 > blue          # red/green/blue: 0-256 (256 = neutral)
echo 120 > saturation    # 0-200 % (100 = neutral, 0 = grayscale)
echo 10  > hue           # -180..180 degrees
cat status
```

There is no contrast control: the color engine can only multiply, not add
an offset.

### Audio and the `/proc/perfmgr` nodes

```sh
echo 4 > /proc/perfmgr/headphone_gain   # +4 dB (0-8)
echo 1 > /proc/perfmgr/mic_gain         # +6 dB per step (0-4)
```

`/proc/perfmgr` comes from POX's `gaming_mode` layer. Some of its nodes
change hardware (color, charging, touch, vibration, torch, wakelock
blocker, audio, Kprofiles, BORE). Others only store a value because
their 4.14 drivers do not exist in 4.19 (`pd_*_watt`, `active_mic`,
`dynamic_fsync`, `opp_*_guard`, fpsgo `fbt_*`, the GED gaming boost).
See the Spanish README for the full table.

### Scheduler and network

```sh
# schedutil, per cluster
echo 1800000 > /sys/devices/system/cpu/cpufreq/policy6/schedutil/hispeed_freq
echo 20 > /sys/devices/system/cpu/cpufreq/policy6/schedutil/freq_margin

# TCP congestion control
cat /proc/sys/net/ipv4/tcp_available_congestion_control
echo westwood > /proc/sys/net/ipv4/tcp_congestion_control
```

## Patch list

The patches live in [`patches/`](patches) and are applied in order with
`git am` on top of `lineage-23.2`.

| Patch | Description |
|---|---|
| 0001–0003 | Kprofiles v6.0.0, schedutil rate limits per mode, automatic mode from framebuffer blank events |
| 0004 | Charger: POX fixes plus charge control in `/sys/kernel/battery_protection`, keeping factory limits |
| 0005–0006 | KernelSU-Next support: `path_umount()`, `probe_kernel_write()`, manual hooks (reboot, execve, vfs_read, input) |
| 0007 | WLAN gen4m: MediaTek beacon-timeout reasons mapped before cfg80211 (POX) |
| 0008 | Display: recover the OVL path when a layer stops completing (POX) |
| 0009 | Scheduler: BORE for CFS (POX) |
| 0010 | MCDI: initialize the hrtimer before setting its callback (POX) |
| 0011 | `vm.page-cluster=0`, `vm.watermark_scale_factor=200`, TCP Fast Open (POX) |
| 0012 | GED: dynamic DVFS margin in performance mode (POX) |
| 0013 | Optional POX printk debloat filter (off by default) |
| 0014 | Config: F2FS compression, Btrfs, NTFS, ISO9660, UDF, ARMv8 crypto, BBR by default |
| 0015 | `md_patcher` module for pox-imei-fixer |
| 0016 | KernelSU-Next: manual su-compat hooks in `faccessat`/`statx`/`execve` |
| 0017–0018 | GPU: ceiling raised to 850 MHz; `/proc/gpufreq/gpufreq_level` selector (806/850/900 MHz) |
| 0019 | GPU memory usage in `/proc/mali/gpu_memory` |
| 0020 ⚠️ | Charger: remove the 500 mA fallbacks in the charging algorithm (POX) |
| 0021 | Hardening of thermal, USB OTG test, TEE and battery calibration interfaces (POX) |
| 0022 ⚠️ | POX `gaming_mode` layer (`/proc/perfmgr/*`) with a 4.19 compatibility shim |
| 0023 | Safety timers kept enabled; working `battery_bypass` |
| 0024 | Working perfmgr nodes: charging, touch, vibrator, torch, wakelock blocker |
| 0025 | `-O3`, Cortex-A55 tuning, zram lz4, block WBT |
| 0026 | `/sys/kernel/battery_info` |
| 0027 | MT6359 headphone and mic gain |
| 0028 | schedutil `freq_margin`, `hispeed_load`/`hispeed_freq`, `iowait_boost_enable` |
| 0029 | fq_codel default, CAKE/PIE, extra TCP congestion controls, conservative governor |
| 0030 | Smart charging: `charge_resume`, `temp_resume` |
| 0031 ⚠️ | Opt-in refresh rate overclock node (`/sys/kernel/display_oc`) |
| 0032–0036 ⚠️ | Report the overclocked rate to the MediaTek composer (display info, vsync, DynFPS caps and multi-config modes) |
| 0037 | GPU: `/sys/kernel/gpu`, Kprofiles link, touch boost |
| 0038 | `cpu_saver`: CPU caps in Kprofiles battery mode |
| 0039 | `/sys/kernel/battery_monitor` |
| 0040 | `charge_profile` |
| 0041 | `/sys/kernel/display_color` (RGB, saturation, hue) |
| 0042–0044 | Fixes: `log_store` without its header, UFS keyslot manager lifetime, `extcon-mtk-usb` probe retries |
| 0045 | Fix: `userfaultfd` committed the memory charge after the page was visible |
| 0046 | Fix: `uclamp` boosts lost after updating a running task |
| 0047 | 4.14 ROMs: `schedtune` controller on top of `uclamp` (without it `init` aborts) |
| 0048–0049 | 4.14 ROMs: `swappiness` up to 200, zram set up as swap when the system does not |
| 0050–0051 | 4.14 ROMs: old names of the USB controllers (gadget and OTG storage), `dual_role_usb` class |
| 0052 | Infrared: `/dev/irtx` |
| 0053 | 4.14 ROMs: touch and launch boost nodes |
| 0054 | Android 16/17: report the BPF level (5.10) to `netbpfload` and `netd` only |
| 0055 | Video: accept the `vpud` daemon of 4.14 vendors (HyperOS ports), which froze the phone |
| 0056 | Fingerprint: do not hold the CPU hotplug lock of the whole kernel during each command to the secure OS |
| 0057 | NFC: power the secure element; the unused eMMC host took its enable pin (GPIO168) |
| 0058 | Android 17: `init` reads only `st_size` bytes of `init.rc`, so KernelSU modules never started |
| [`kernelsu/`](patches/kernelsu) | For KernelSU, not for the kernel: read the init scripts of the modules from `/metadata/vold`; do not sleep with the SELinux policy lock held |

## Building

The [workflow](.github/workflows/build.yml) builds on every push that
touches `patches/` (or by hand from the Actions tab):

- applies `patches/*.patch` with `git am --3way` on `lineage-23.2`;
- adds KernelSU from the `legacy` branch of KernelSU-Next (a manual run can
  pick another commit or build without root) and applies `patches/kernelsu/`;
- builds with LineageOS Clang r416183b:
  `make O=out ARCH=arm64 k85v1_64_k419_defconfig vendor/begonia.config`;
- uploads the AnyKernel3 zip, the `md_patcher` module and the build log
  as artifacts.

To build locally, apply the patches the same way and use the same
toolchain and defconfig.

## Not included

- **SUSFS**: the 4.19 kernel side does not apply cleanly (6 of 19 files),
  and the `legacy` branch of KernelSU-Next has no SUSFS support or `prctl`
  channel for it. KernelSU's own per-app module umount is available.
- **GPU or CPU undervolting**: not done.
- Some POX features depend on 4.14-only drivers or on the POX app: APUSYS
  (not built on MT6785), the silicon/battery calibration engine, and the
  large charger rewrites. Their useful effects were ported in a smaller
  form where possible.

## Credits

- [LineageOS](https://github.com/LineageOS) and
  [Saikrishna1504](https://github.com/Saikrishna1504/kernel_xiaomi_mt6785_4.19)
  for the 4.19 begonia kernel this branch is based on.
- [POX-project](https://github.com/POX-project) for the POX begonia
  kernel and pox-imei-fixer.
- [KernelSU-Next](https://github.com/KernelSU-Next/KernelSU-Next).
- Kprofiles by Dakkshesh, BORE by firelzrd.
- [AnyKernel3](https://github.com/osm0sis/AnyKernel3) by osm0sis.
- [timjosten/mtk_imei](https://github.com/timjosten/mtk_imei).

Licensed under the GPL-2.0, like the Linux kernel (see [`COPYING`](COPYING)).
