<p align="center">
  <img src="docs/assets/ark-kernel-banner.jpg" alt="ARK Router Kernel — Surgical OpenWrt 25.12 / Linux 6.12 Builder" width="100%">
</p>

<div align="center">

# ARK Router Kernel

**Surgical OpenWrt `25.12.7` (Linux `6.12.122`) kernel builder that breaks the PPPoE + SQM single-core bottleneck while keeping disciplined fair queuing and A+ latency**

[Português](README.md) | **English** | [Español](README.es.md)

[![OpenWrt 25.12.7](https://img.shields.io/badge/OpenWrt-v25.12.7-00B5E2?style=flat-square)](upstream.env)
[![Linux 6.12.122](https://img.shields.io/badge/Linux-6.12.122--ark4-222222?style=flat-square)](docs/02-patches-cirurgicos.md)
[![Patches 24](https://img.shields.io/badge/Patches-16_Universal_%2B_8_Filogic-16A34A?style=flat-square)](docs/02-patches-cirurgicos.md)
[![License GPL-2.0](https://img.shields.io/badge/License-GPL--2.0-16A34A?style=flat-square)](LICENSE)
[![AI Ready](https://img.shields.io/badge/AI_Porting_Spec-AGENTS.md-7C3AED?style=flat-square)](AGENTS.md)
[![Signed Feed](https://img.shields.io/badge/APK_Kmods-GitHub_Pages_ECDSA-2563EB?style=flat-square)](https://despensativo.github.io/ark-router-kernel/)

</div>

---

## Direct Download & Instant Preflight Check (Hardware Validated)

> **Step 0 — Run this read-only anti-brick check over SSH on your router BEFORE downloading** — or use the built-in **ARK Kernel Center** inside [`luci-app-ark-router v2.2.48+`](https://github.com/Despensativo/ark-router) (anti-brick lock + 3s double confirmation):
> ```sh
> wget -qO- https://despensativo.github.io/ark-router-kernel/check.sh | sh
> ```

| File | Size | Who Should Download | Direct Link |
| :--- | :---: | :--- | :--- |
| **Firmware `.bin` — Acer Predator Connect W6x (`stock` layout)** | `30.7 MB` | **End users** (W6x already running OpenWrt; `BTF=y` + `einat v0.2.0` + `luci-app-ark-router-full` + native GitHub Pages kmod feed) | **[Download `W6x .bin`](https://github.com/Despensativo/ark-router-kernel/releases/download/v25.12.7-ark4-w6x-complete/openwrt-mediatek-filogic-acer_predator-w6x-stock-squashfs-sysupgrade.bin)** · [SHA256](https://github.com/Despensativo/ark-router-kernel/releases/download/v25.12.7-ark4-w6x-complete/SHA256SUMS) |
| **Firmware `.bin` — Cudy WR3000 v1 (`16 MB SPI-NOR`, `BTF=n`, dual AP/Main)** | `13.0 MB` | **End users** (WR3000 v1 already running OpenWrt; bundles `luci-app-ark-router` + SQM/DoH/usteer/WED + `2.4 MB` free `/overlay` in AP flavor) | **[Download `WR3000 .bin`](https://github.com/Despensativo/ark-router-kernel/releases/download/v25.12.7-ark4-wr3000/openwrt-mediatek-filogic-cudy_wr3000-v1-squashfs-sysupgrade.bin)** · [SHA256](https://github.com/Despensativo/ark-router-kernel/releases/download/v25.12.7-ark4-wr3000/SHA256SUMS) |
| **ImageBuilder `.tar.zst`** | `~100 MB` | **Developers only** (assemble other Filogic profiles/presets in ~60 s) | [Releases](https://github.com/Despensativo/ark-router-kernel/releases) |
| **Native `kmods` Feed Portal** | Online | `catalog.txt`, `kmods-list.txt`, `check.sh`, and ECDSA-signed `apk` index | [despensativo.github.io/ark-router-kernel](https://despensativo.github.io/ark-router-kernel/) |

> **Different router or W6x `-ubootmod`?** Do NOT flash the `.bin` above (`-stock` and `-ubootmod` are incompatible). See [`docs/08-portar-outros-dispositivos.md`](docs/08-portar-outros-dispositivos.md) or hand [`AGENTS.md`](AGENTS.md) to your AI assistant.

---

## Tested & Hardware-Homologated Routers

Only **physically tested and production-validated firmwares** (`VALIDATED_HW` in `catalog.txt`) are published in Releases — verified with clean `dmesg` (`tainted=0`), `ark-doctor` `0/0`, and live ECDSA `apk update`:

| Router (`board_name`) | SoC & CPU | RAM & Flash / Layout | Ethernet & Wi-Fi | Validated Accelerations (`ark2`) | Homologated Role & Release |
| :--- | :--- | :--- | :--- | :--- | :--- |
| **Acer Predator Connect W6x**<br>`acer,predator-w6x-stock` | **MediaTek Filogic 830**<br>`MT7986AV` · 4× Cortex-A53 `2.0 GHz` (64-bit) | **1 GB RAM**<br>256 MB SPI-NAND (`Stock Layout`, dual UBI `100 MiB`, `48.6 MB` free `/overlay`) | **1× 2.5G WAN** + 4× 1G LAN DSA<br>Wi-Fi 6 **AX6000** (`mt7915e`, 4×4 `2.4/5 GHz`, `160 MHz`) | 4-queue `cake_mq` (`ifb4pppoe-wan`), post-`ifb` SFO (`99.78%` offload, `0%` bypass), `direct_xmit=1`, `dsa_gro=1`, `rx_dim_max_us=0`, `wed_enable=N` (with SQM), `PR #23181` | **Main PPPoE Gateway (800M–2G+)**<br>[`v25.12.6-ark2-w6x-complete`](https://github.com/Despensativo/ark-router-kernel/releases/tag/v25.12.6-ark2-w6x-complete) (`113` kmods) |
| **Cudy WR3000 v1**<br>`cudy,wr3000-v1` | **MediaTek Filogic 820**<br>`MT7981BA` · 2× Cortex-A53 `1.3 GHz` (64-bit) | **256 MB RAM**<br>16 MB SPI-NOR (`11.0 MB` ROM, **`4.2 MB` `/overlay`** / `1.15 MB` free after `luci-app-ark-router-ap`) | **1× 1G WAN** + 3× 1G LAN DSA<br>Wi-Fi 6 **AX3000** (`MT7976CN` / `mt7915e`, `160 MHz`) | **`bridger` eBPF JIT** + **`wed_enable=N`** (no `WO RRO` stall), `dsa_gro=1`, `AQL 2.5 ms`, `usteer` (`802.11k/v/r`), 2-queue `cake_mq` + post-`ifb` SFO ready for WAN | **Satellite AP & Dual-Role Gateway**<br>[`v25.12.6-ark2-wr3000`](https://github.com/Despensativo/ark-router-kernel/releases/tag/v25.12.6-ark2-wr3000) (`90` kmods) |
| **QEMU ARM64 (Continuous QA)**<br>`armsr/armv8` | 4× vCPU ARM64 HVF | 1 GB RAM · `ext4` | `virtio-net-pci` (VLAN + NAT + UDP/TCP) | 4-queue `cake_mq`, post-`ifb` SFO (`99.78%`), UDP jitter `0.001 ms`, live A/B toggle with zero drops | **Pre-Flash QA (`16` universal patches)**<br>[`docs/05-validacao-vm-e-qa.md`](docs/05-validacao-vm-e-qa.md) |

> **Other Filogic models** (`W6x -ubootmod`, GL-MT6000 Flint 2, ASUS TUF-AX6000, Redmi AX6000, BPi-R3/R4, OpenWrt One, GL-MT3000) and **any other OpenWrt `25.12.6` target** (`x86_64`, NanoPi, RPi, Qualcomm) can be compiled via [`docs/04-build-offline-e-release.md`](docs/04-build-offline-e-release.md) and [`docs/08-portar-outros-dispositivos.md`](docs/08-portar-outros-dispositivos.md).

---

## Real-World Benchmarks: Before (OpenWrt Stock) vs. After (`ARK Kernel 25.12.6-ark2`)

Measured on the **same production Fiber PPPoE link (`800/690 Mbps`)** on **`Acer Predator Connect W6x`** with [`luci-app-ark-router v2.2.42+`](https://github.com/Despensativo/ark-router), comparing Stock OpenWrt `25.12.6` vs. `25.12.6-ark2` (all with public verifiable test URLs):

| Scenario / Client | **BEFORE — OpenWrt Stock `25.12.6`** | **AFTER — ARK Kernel `25.12.6-ark2`** | Real Gain | Public Proof |
| :--- | :--- | :--- | :--- | :--- |
| **Wired PC — Waveform** | **Grade `A+`** · DL **`+5 ms`** (`p95 21.8 ms`, **peak `269.4 ms`**, `jitter 7.9 ms`) · UL `+0 ms` (`771.8 / 593.0 Mbps`) | **Grade `A+` (5/5 green)** · **DL `+0 ms`** (`p95 22.0 ms`, **peak `26.8 ms`**, **`jitter 0.8 ms`**) · **UL `+0 ms`** (`p95 21.3 ms`, **`jitter 1.6 ms`**) · **`701.9 / 656.3 Mbps`** | **DL `+5 → +0 ms`**, peak **`-90%`** (`269 → 26.8 ms`), **jitter `-90%`** (`0.8 ms`), **UL `+63 Mbps`** | [Before (`32c8df9f`)](https://www.waveform.com/tools/bufferbloat?test-id=32c8df9f-49c9-4207-a29c-82e1a3a30423) → [After (`cafac587`)](https://www.waveform.com/tools/bufferbloat?test-id=cafac587-2e92-486c-94e5-facc9bfc0e08) |
| **Wired PC — BufferSpeed** *(16 flows + combined load)* | **Grade `C`** · Loaded latency spike: **`+82 ms`** *(uncontrolled bidirectional saturation)* | **Grade `A+`** · Idle `20 ms` → **DL `19 ms` (`+0 ms`)** · **UL `19 ms` (`+0 ms`)** · **Combined `21 ms` (`+1 ms`)** · `693.9 / 633.1 Mbps` · Jitter **`1 ms`** · Loss **`0.0%`** | **`C` → `A+`**, loaded bloat **`+82 ms → +0/+1 ms`** | [After (`64b06e0b`)](https://bufferspeed.com/results/64b06e0b-e64a-4790-af93-cafacf85ceb4) |
| **5 GHz Wi-Fi — iPhone on `W6x` (Waveform)** | **Grade `A`** *(Low Latency Gaming warning ⚠️)* · **DL `+11 ms`** (`p95 71.5 ms`) · UL `+2 ms` (`p95 38.3 ms`) · *CPU core hit `98%` under Wi-Fi SQM* | **Grade `A+` (5/5 green, `wed_enable=N`)** · **DL `+0 ms`** (`p95 30.3 ms`, `max 34.9 ms`, **`jitter 1.8 ms`**) · **UL `+3 ms`** (`p95 39.4 ms`) · **`698.8 / 647.4 Mbps`** *(virtually matching wired Ethernet!)* | **`A` → `A+` (5/5 green)**, DL **`+11 → +0 ms`**, **P95 `-41.2 ms`**, **UL `647.4 Mbps`** | [Before (`bc93cd71`)](https://www.waveform.com/tools/bufferbloat?test-id=bc93cd71-e4e8-4b52-a7c4-0f3f005553eb) → [After (`eb039790`)](https://www.waveform.com/tools/bufferbloat?test-id=eb039790-ff15-498d-8d94-4f5307f8922e) |
| **5 GHz Wi-Fi — Android on `W6x` (Waveform)** | **Grade `A`** *(Low Latency Gaming warning ⚠️)* · **DL `+18 ms`** (`p95 69.5 ms`, peaks `156 ms`) · UL `+3 ms` (`735.2 / 403.0 Mbps`) | **Grade `A+`** · **DL `+0 ms`** (`p95 29.2 ms`, **`jitter 1.7 ms`**) · UL `+5 ms` (`median 25.3 ms`, `676.3 / 510.3 Mbps`) | **`A` → `A+`**, DL **`+18 → +0 ms`**, **P95 `-40.3 ms`** | [Before (`ba7ffa5e`)](https://www.waveform.com/tools/bufferbloat?test-id=ba7ffa5e-b293-455f-ae05-6f2a5417702a) → [After (`e54a43d9`)](https://www.waveform.com/tools/bufferbloat?test-id=e54a43d9-d522-4c29-8afb-38cfdb889be7) |
| **5 GHz Wi-Fi (`HE160`) — iPhone on `Cudy WR3000 v1` AP (Waveform)** | `MT7981B` AP with **`wed_enable=Y` (`WED WO RRO`, `0 BND` PPE)**: **UL stuck at `12.1 Mbps`**, idle **`160 ms`** (`1,583 ms` spikes, `229 ms` jitter, ⚠️ on Gaming/Calls) | **Grade `A+` (5/5 green)** with **`wed_enable=N` + `bridger` JIT + `AQL 2.5 ms` + `HE160` ch 104**: **`669.0 / 597.5 Mbps`**, **DL `+0 ms`** (`median 26.2 ms`, `p95 34.2 ms`), **UL `+0 ms`** (`median 25.2 ms`, `max 50.3 ms`), `0` checksum errors *(also `679.0 / 305.1 Mbps` `+2/+2 ms` on `HE80`)* | **`49×` Upload** (`12.1 → 597.5 Mbps`), **`+118 Mbps` DL**, **peaks `-97%`** (`1,583 → 50.3 ms`), **`+0/+0 ms` (`A+`)** | [Before `WED=Y` (`3a65378a`)](https://www.waveform.com/tools/bufferbloat?test-id=3a65378a-0caa-4f10-b4a5-dfc39ad92076) → [After `WED=N` (`04514cc8`)](https://www.waveform.com/tools/bufferbloat?test-id=04514cc8-135f-4004-8657-31f64c2ec1f4) |
| **CPU & SoftIRQs (`800/720 Mbps` PPPoE)** | Single-queue `CAKE` on `ifb4pppoe-wan`: **CPU core at `98%`** (~620–650 Mbps) · `516k` `NET_RX` softirqs (`299k` on Core 3) | **`cake_mq` + post-`ifb` SFO + `dsa_gro=1` + `rx_dim_max_us=0`**: **`57k`** softirqs on Core 3 (`251k` total) · generous CPU headroom (`~50–64%` max core simultaneous) | **`-81%` Core 3 softirqs** (`-51%` total), single-core bottleneck removed | [`docs/05-validacao-vm-e-qa.md`](docs/05-validacao-vm-e-qa.md) |
| **Wi-Fi 802.11r / WPA3 & Satellite AP (`WR3000 v1`)** | Recurring `key addition failed` in logs (~4× in 2h without `PR #23181`) | **`key addition failed = 0`** (>14h continuous soak, `requeues = 0`, clean `dmesg`); `WR3000 v1` AP with `bridger JIT + wed_enable=N + usteer` (`3.43 ms` client ping, `2.1 MB` free) | **Zero 802.11r/WPA3 errors**, seamless roaming between `W6x` and `WR3000 v1` | [`docs/05-validacao-vm-e-qa.md`](docs/05-validacao-vm-e-qa.md) |

> *Technical note (`wed_enable=N`):* on Filogic routers with **SQM active** (`0` PPE `BND` flows) or **`MT7981B` APs (`Cudy WR3000`)**, disabling `WED` (`mt7915e wed_enable=N`) eliminates `WED WO RRO` RX bounce — lifting Wi-Fi Upload on `W6x` from `560.7` to **`647.4 Mbps`** and on `WR3000` from `12.1` to **`597.5 Mbps` (`HE160`)** at **`+0/+0 ms` (`A+`)**.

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
