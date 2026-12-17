<p align="center">
  <img src="docs/assets/ark-kernel-banner.jpg" alt="ARK Router Kernel — Surgical OpenWrt 25.12 / Linux 6.12 Builder" width="100%">
</p>

<div align="center">

# ARK Router Kernel

**Surgical OpenWrt `25.12.6` (Linux `6.12.112`) kernel builder that breaks the PPPoE + SQM single-core bottleneck while keeping disciplined fair queuing and A+ latency**

[Português](README.md) | **English** | [Español](README.es.md)

[![OpenWrt 25.12.6](https://img.shields.io/badge/OpenWrt-v25.12.6-00B5E2?style=flat-square)](upstream.env)
[![Linux 6.12.112](https://img.shields.io/badge/Linux-6.12.112--ark2-222222?style=flat-square)](docs/02-patches-cirurgicos.md)
[![Patches 26](https://img.shields.io/badge/Patches-16_Universal_%2B_10_Filogic-16A34A?style=flat-square)](docs/02-patches-cirurgicos.md)
[![License GPL-2.0](https://img.shields.io/badge/License-GPL--2.0-16A34A?style=flat-square)](LICENSE)
[![AI Ready](https://img.shields.io/badge/AI_Porting_Spec-AGENTS.md-7C3AED?style=flat-square)](AGENTS.md)
[![Signed Feed](https://img.shields.io/badge/APK_Kmods-GitHub_Pages_ECDSA-2563EB?style=flat-square)](https://despensativo.github.io/ark-router-kernel/)

</div>

---

## Direct Download & Instant Preflight Check (Hardware Validated)

> **Step 0 — Run this read-only anti-brick check over SSH on your router BEFORE downloading:**
> ```sh
> wget -qO- https://despensativo.github.io/ark-router-kernel/check.sh | sh
> ```

| File | Size | Who Should Download | Direct Link |
| :--- | :---: | :--- | :--- |
| **Firmware `.bin` — Acer Predator Connect W6x (`stock` layout)** | `29 MB` | **End users** (W6x already running OpenWrt; bundles `luci-app-ark-router-full v2.2.42` + native GitHub Pages kmod feed) | **[Download `W6x .bin`](https://github.com/Despensativo/ark-router-kernel/releases/download/v25.12.6-ark2-w6x-complete/openwrt-mediatek-filogic-acer_predator-w6x-stock-squashfs-sysupgrade.bin)** · [SHA256](https://github.com/Despensativo/ark-router-kernel/releases/download/v25.12.6-ark2-w6x-complete/SHA256SUMS) |
| **Firmware `.bin` — Cudy WR3000 v1 (`16 MB SPI-NOR`, dual AP/Main)** | `12.8 MB` | **End users** (WR3000 v1 already running OpenWrt; bundles `luci-app-ark-router v2.2.42` + SQM/DoH/usteer/WED + `2.1 MB` free `/overlay`) | **[Download `WR3000 .bin`](https://github.com/Despensativo/ark-router-kernel/releases/download/v25.12.6-ark2-wr3000/openwrt-mediatek-filogic-cudy_wr3000-v1-squashfs-sysupgrade.bin)** · [SHA256](https://github.com/Despensativo/ark-router-kernel/releases/download/v25.12.6-ark2-wr3000/SHA256SUMS) |
| **ImageBuilder `.tar.zst`** | `~100 MB` | **Developers only** (assemble other Filogic profiles/presets in ~60 s) | [Releases](https://github.com/Despensativo/ark-router-kernel/releases) |
| **Native `kmods` Feed Portal** | Online | `catalog.txt`, `kmods-list.txt`, `check.sh`, and ECDSA-signed `apk` index | [despensativo.github.io/ark-router-kernel](https://despensativo.github.io/ark-router-kernel/) |

> **Different router or W6x `-ubootmod`?** Do NOT flash the `.bin` above (`-stock` and `-ubootmod` are incompatible). See [`docs/08-portar-outros-dispositivos.md`](docs/08-portar-outros-dispositivos.md) or hand [`AGENTS.md`](AGENTS.md) to your AI assistant.

---

## The Problem (Why This Kernel Exists)

On **500 Mbps – 2 Gbps+** connections — especially **PPPoE (+ VLAN) fiber**, but also **IPoE/DHCP** and **DOCSIS cable** — router owners face a classic wall:

- **Without SQM (or with Hardware Flow Offload / PPE enabled):** speed tests look great, but the ISP's bloated FIFO policer queue fills up. A single game download, cloud backup, or 4K stream spikes latency from `5 ms` to `+80–200 ms`, causing missed hit-reg in **competitive gaming**, dropped frames in **live streams**, frozen **video calls / VoIP**, and sluggish family Wi-Fi.
- **With stock OpenWrt SQM (`cake`):** traditional single-queue `cake` on `ifb4*` serializes through **one `qdisc_lock`**, while **PPPoE (`EtherType 0x8864`)** collapses NIC hardware RSS onto **one CPU core**. On quad-core ARM routers (like Acer Predator Connect W6x or GL-MT6000 Flint 2), CPU saturates around 500–650 Mbps — and at 98% CPU, **the router itself becomes the source of bufferbloat**.

> **Deep dive:** Why ISPs still run PPPoE (BNG/RADIUS/CoA economics, not malice), why IPoE/DOCSIS/VPN/Wi-Fi also suffer from queue bloat, and how each workload is affected: **[`docs/09-estudo-pppoe-filas-e-bufferbloat.md`](docs/09-estudo-pppoe-filas-e-bufferbloat.md)**.

---

## The ARK Solution (`25.12.6-ark2`): Multi-Core Fair Queuing + Post-SQM Offload

<p align="center">
  <img src="docs/assets/ark-kernel-datapath.jpg" alt="PPPoE + SQM Datapath Comparison: OpenWrt Stock vs ARK Kernel ark2" width="100%">
</p>

Instead of maintaining a monolithic OpenWrt fork, **ARK Router Kernel** applies **26 surgical patches** (**16 architecture-independent generic patches** for any OpenWrt `25.12.6` target + **10 MediaTek Filogic-only patches**) on top of pinned official OpenWrt (`v25.12.6`, `SHA 64900e75`), keeping **100% of official userspace** (`LuCI`, `firewall4`, `sqm-scripts`, `dnsmasq`, `hostapd`) completely untouched:

1. **Multi-core `cake_mq` on `ifb4*` (`701-03..07`):** breaks the single `qdisc_lock` bottleneck by sharding CAKE across CPU cores.
2. **Post-`ifb` Software Flow Offloading (`999-714..717`, `703-01/02`):** 100% of download traffic passes **through** SQM first (preserving AQM, Fair Queuing, and shaping) and enters the `flowtable` fast-path **only afterward** (**99.78% post-IFB offload, 0% CAKE bypass**).
3. **`ifb.direct_xmit=1` + `dsa_gro=1` + `rx_dim_max_us=0` (Filogic):** eliminates redundant re-queuing and batches DSA switch frames into GRO in a single NAPI pass — verified live at `800/720 Mbps` PPPoE with **-81% Core 3 `NET_RX` softirqs** (`-51%` total).
4. **802.11r/WPA3 fix (`PR #23181`) + Fail-Closed integration with [`luci-app-ark-router v2.2.42+`](https://github.com/Despensativo/ark-router):** all custom kernel knobs boot OFF (`0`) and support live **A/B toggling (`auto` ↔ `off`)** without rebooting. Paired with `v2.2.42` universal Wi-Fi tuning (`ark_egress_wash`, `tx_burst=0`, `cwmin=31`, `MU-EDCA 8 ms`, proportional `AQL`), achieved **Waveform A+ (5/5 green badges, including Low Latency Gaming) even over 5 GHz Wi-Fi (`+0 ms` DL loaded)**.

---

## Which Setup Fits Your Scenario?

| Your Scenario | Recommended Setup | Why |
| :--- | :--- | :--- |
| **Links up to ~450–500 Mbps** (Fiber, DOCSIS, Starlink) | **Stock OpenWrt + `luci-app-ark-router v2.2.42` (CAKE)** | Plenty of CPU headroom on stock; gets all universal Wi-Fi A+ improvements without flashing a custom kernel. |
| **500 Mbps – 2 Gbps+ PPPoE or IPoE Fiber (Gaming + Wi-Fi + Multi-User)** | **ARK Router Kernel (`25.12.6-ark2`) + `CAKE (cake_mq)` + Post-`ifb` SFO** *(default)* | Lowest CPU load, strict per-host fairness (`dual-dsthost`/`dual-srchost`), A+ latency on Ethernet and Wi-Fi. |
| **Heavy Simultaneous Bidirectional Load + Strict Class/Port Gaming Priority** | **ARK Router Kernel (`25.12.6-ark2`) + `ARK HFSC + fq_codel` + Post-`ifb` SFO** | `fq_codel` gets the full `ark2` speedup (`direct_xmit`, post-`ifb` SFO, `dsa_gro`); highest simultaneous throughput (`698/568 Mbps` at `64%` max core on `800/690`). |
| **Secondary Router / Satellite AP (16 MB SPI Flash)** | **Stock OpenWrt + `luci-app-ark-router-ap v2.2.42`** | APs do not run WAN NAT/PPPoE/SQM; `-ap` delivers the universal Wi-Fi A+ tuning while keeping `/overlay` lean. |
| **Other Hardware (`x86_64`, NanoPi, RPi, Qualcomm, W6x `-ubootmod`)** | **Compile with `generic-only` (16 patches) or `target-filogic` (26 patches)** | Follow [`docs/08-portar-outros-dispositivos.md`](docs/08-portar-outros-dispositivos.md) or hand [`AGENTS.md`](AGENTS.md) to your AI coding assistant. |

---

## 1. Before Downloading or Flashing: Read-Only Anti-Brick Preflight Check

Run directly over SSH on your OpenWrt router (**100% read-only — makes zero changes**):

```sh
wget -qO- https://despensativo.github.io/ark-router-kernel/check.sh | sh
```

It automatically checks:
- Exact **`board_name`** (`ubus call system board`) with an **anti-brick block** preventing **`-stock` vs. `-ubootmod`** partition mismatch;
- OpenWrt release, HTTPS/TLS connectivity to the signed feed, and free `/tmp` & `/overlay` space;
- **Every `kmod-*` currently installed on your router** compared against the release's `kmods-list.txt`, immediately warning if any installed `kmod` requires recompilation;
- Optional verification of a downloaded `.bin` (**official `SHA-256` + `sysupgrade -T`**) before flashing:
  ```sh
  wget -qO /tmp/ark-check.sh https://despensativo.github.io/ark-router-kernel/check.sh
  sh /tmp/ark-check.sh /tmp/<sysupgrade-file.bin>
  ```

> **Anti-Brick Rule:** Requires OpenWrt already installed (`sysupgrade.bin`, never flash directly from OEM vendor UI). **NEVER** pass `sysupgrade -F`. Always take a backup (`sysupgrade -b`) and keep the official OpenWrt `25.12.6` stock `sysupgrade.bin` ready for < 2 min rollback.

---

## 2. Validated Releases, Native `kmods` Feed & Recompilation Rule

Only **hardware-validated binaries** are published in Releases:

| Device / Target | Status | Patches | Link / Guide |
| :--- | :--- | :--- | :--- |
| **Acer Predator Connect W6x (`acer,predator-w6x-stock`)** | **Hardware Validated** (`v25.12.6-ark2-w6x-complete` + `luci-app-ark-router-full v2.2.42`) | 26 patches (`16` generic + `10` Filogic) | [Release `v25.12.6-ark2-w6x-complete`](https://github.com/Despensativo/ark-router-kernel/releases/tag/v25.12.6-ark2-w6x-complete) |
| **Cudy WR3000 v1 (`cudy,wr3000-v1`, 16 MB SPI-NOR)** | **Hardware Validated** (`v25.12.6-ark2-wr3000` + `luci-app-ark-router v2.2.42`, `2.1 MB` free `/overlay`) | 26 patches (`16` generic + `10` Filogic) | [Release `v25.12.6-ark2-wr3000`](https://github.com/Despensativo/ark-router-kernel/releases/tag/v25.12.6-ark2-wr3000) |
| **QEMU ARM64 (`armsr/armv8`)** | **VM Validated** (`tainted=0`, `99.78%` post-IFB offload) | 16 universal patches (`generic-only`) | [`docs/05-validacao-vm-e-qa.md`](docs/05-validacao-vm-e-qa.md) |
| **Other Filogic models** (`W6x -ubootmod`, Flint 2, TUF-AX6000, Cudy WR3000) | Buildable via recipe (`pilot` / `ImageBuilder`) | 26 patches (`target-filogic`) | [`docs/04-build-offline-e-release.md`](docs/04-build-offline-e-release.md) |
| **Any other OpenWrt `25.12.6` target** (`x86_64`, NanoPi, RPi, Qualcomm, MT7621/MT7622) | **Supported via `generic-only` build** | 16 universal patches | [`docs/08-portar-outros-dispositivos.md`](docs/08-portar-outros-dispositivos.md) & [`AGENTS.md`](AGENTS.md) |

### Native `apk update` / `apk add kmod-*`
- **Userspace packages:** fetched natively from official `downloads.openwrt.org/releases/25.12.6/` (`9,860` packages verified live with 0 warnings).
- **Signed `kmods`:** served natively from **GitHub Pages** (`https://despensativo.github.io/ark-router-kernel/`) and verified by the ROM-embedded ECDSA key `/etc/apk/keys/ark-kernel.pem`.
- **Need a `kmod-*` not in the published feed?** Linux strictly enforces matching `vermagic` hashes. Never force a stock `kmod`; recompile from this repository using the exact same [`upstream.env`](upstream.env) and patch queue (enabling `CONFIG_ALL_KMODS=y` or `CONFIG_PACKAGE_kmod-<name>=m`).

---

## 3. AI-Ready Specification & Offline Quickstart

- **Porting with AI:** Point your coding agent to **[`AGENTS.md`](AGENTS.md)** — it encodes all invariants, the `generic-only` vs `target-filogic` decision tree, `arch_pkg` mappings, `unsquashfs4` permission gates, and anti-brick rules.
- **Full Technical Docs Index (PT-BR):** [`docs/INDEX.md`](docs/INDEX.md) (`01` Architecture → `09` Deep PPPoE & Bufferbloat Study).

```sh
# 1. Generate ECDSA prime256v1 signing key (once; NEVER commit private-key.pem)
sh scripts/setup-signing-key.sh

# 2. Build 100% offline (macOS Apple Silicon via Colima/Docker or native Linux)
sh scripts/build-core-local.sh w6x-complete   # Validated Acer W6x stock mirror (~113 kmods)
# or: sh scripts/build-core-local.sh pilot    # Unified Filogic build with ALL ~1,106 kmods

# 3. Assemble any other Filogic profile in ~60 s (no kernel recompile)
sh scripts/build-model-local.sh out/<tag>/release/ark-imagebuilder-*.tar.zst <profile> router-full

# 4. Publish signed GitHub Pages kmod feed + GitHub Release (0 Actions minutes)
sh scripts/publish-local-release.sh <tag> --sync-gh-pages
```
