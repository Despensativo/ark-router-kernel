<p align="center">
  <img src="docs/assets/ark-kernel-banner.jpg" alt="ARK Router Kernel — Surgical OpenWrt 25.12 / Linux 6.12 Builder" width="100%">
</p>

<div align="center">

# ARK Router Kernel

**Surgical OpenWrt `25.12.7` (Linux `6.12.122`) kernel builder that breaks the PPPoE + SQM single-core bottleneck while keeping disciplined fair queuing and A+ latency**

[Português](README.md) | **English** | [Español](README.es.md)

[![OpenWrt 25.12.7](https://img.shields.io/badge/OpenWrt-v25.12.7-00B5E2?style=flat-square)](upstream.env)
[![Linux 6.12.122](https://img.shields.io/badge/Linux-6.12.122--ark7-222222?style=flat-square)](docs/02-patches-cirurgicos.md)
[![Patches 31+14](https://img.shields.io/badge/Patches-19_Universal_%2B_12_Filogic_%2B_14_mt76-16A34A?style=flat-square)](docs/02-patches-cirurgicos.md)
[![License GPL-2.0](https://img.shields.io/badge/License-GPL--2.0-16A34A?style=flat-square)](LICENSE)
[![AI Ready](https://img.shields.io/badge/AI_Porting_Spec-AGENTS.md-7C3AED?style=flat-square)](AGENTS.md)
[![Signed Feed](https://img.shields.io/badge/APK_Kmods-GitHub_Pages_ECDSA-2563EB?style=flat-square)](https://despensativo.github.io/ark-router-kernel/)

</div>

---

## Direct Download & Instant Preflight Check (Hardware Validated)

> **Step 0 — Run this read-only anti-brick check over SSH on your router BEFORE downloading** — or use the built-in **ARK Kernel Center** inside [`luci-app-ark-router v3.0.0`](https://github.com/Despensativo/ark-router) (anti-brick lock + 3s double confirmation). **Fresh OEM installation?** See [`docs/10-guia-instalacao-do-zero-v3.md`](docs/10-guia-instalacao-do-zero-v3.md).
> ```sh
> wget -qO- https://despensativo.github.io/ark-router-kernel/check.sh | sh
> ```

| File | Size | Who Should Download | Direct Link |
| :--- | :---: | :--- | :--- |
| **Firmware `.bin` — Acer Predator Connect W6x (`stock` layout)** | `36 MB` | **End users** (W6x already running OpenWrt; `ark7`, `BTF=y`, lockless 4Q PPPoE `651`, `ARK Shaper v2` eBPF/EDT, `ARK Cone v1.0`, `mt76 -r5`, `ARK Router v3.0.0 Full` + native GitHub Pages kmod feed) | **[Download `W6x .bin`](https://github.com/Despensativo/ark-router-kernel/releases/download/v25.12.7-ark7-w6x-complete/openwrt-mediatek-filogic-acer_predator-w6x-stock-squashfs-sysupgrade.bin)** · [SHA256](https://github.com/Despensativo/ark-router-kernel/releases/download/v25.12.7-ark7-w6x-complete/SHA256SUMS) |
| **Firmware `.bin` — Cudy WR3000 v1 (`16 MB SPI-NOR`, `BTF=n`, dual AP/Main)** | `12.8 MB` | **End users** (WR3000 v1 already running OpenWrt; `ark7`, pure `nftables`, `ARK Router v3.0.0` Dual-Role, `mt76 -r5`, `bridger`+`usteer`+WED, `CONFIG_ALL_KMODS=y` incl. `sch_fq.ko`, **`~2.3 MB` free `/overlay`**) | **[Download `WR3000 .bin`](https://github.com/Despensativo/ark-router-kernel/releases/download/v25.12.7-ark7-wr3000/openwrt-mediatek-filogic-cudy_wr3000-v1-squashfs-sysupgrade.bin)** · [SHA256](https://github.com/Despensativo/ark-router-kernel/releases/download/v25.12.7-ark7-wr3000/SHA256SUMS) |
| **ImageBuilder `.tar.zst`** | `~100 MB` | **Developers only** (assemble other Filogic profiles/presets in ~60 s) | [Releases](https://github.com/Despensativo/ark-router-kernel/releases) |
| **Native `kmods` Feed Portal** | Online | `catalog.txt`, `kmods-list.txt`, `check.sh`, and ECDSA-signed `apk` index | [despensativo.github.io/ark-router-kernel](https://despensativo.github.io/ark-router-kernel/) |

> **Different router or W6x `-ubootmod`?** Do NOT flash the `.bin` above (`-stock` and `-ubootmod` are incompatible). See [`docs/08-portar-outros-dispositivos.md`](docs/08-portar-outros-dispositivos.md) or hand [`AGENTS.md`](AGENTS.md) to your AI assistant.

---

## Tested & Hardware-Homologated Routers

Only **physically tested and production-validated firmwares** (`VALIDATED_HW` in `catalog.txt`) are published in Releases — verified with clean `dmesg` (`tainted=0`), `ark-doctor` `0/0`, and live ECDSA `apk update`:

| Router (`board_name`) | SoC & CPU | RAM & Flash / Layout | Ethernet & Wi-Fi | Validated Accelerations (`ark7`) | Homologated Role & Release |
| :--- | :--- | :--- | :--- | :--- | :--- |
| **Acer Predator Connect W6x**<br>`acer,predator-w6x-stock` | **MediaTek Filogic 830**<br>`MT7986AV` · 4× Cortex-A53 `2.0 GHz` (64-bit) | **1 GB RAM**<br>256 MB SPI-NAND (`Stock Layout`, dual UBI `100 MiB`, `~46.5 MB` free `/overlay`) | **1× 2.5G WAN** + 4× 1G LAN DSA<br>Wi-Fi 6 **AX6000** (`mt7915e -r5`, 4×4 `2.4/5 GHz`, `160 MHz`) | **Lockless 4Q PPPoE (`651`)**, **`ARK Shaper v2` eBPF/EDT**, **`ARK Cone v1.0`**, **Filogic TX DIM (`999-9920`) + DSA BQL/qtx (`999-9921`)**, **14 `mt76 -r5` patches**, `cake_mq` (`701-08..10`), `HZ=250` + `PREEMPT_VOLUNTARY`, `995-06`, post-`ifb` SFO, `dsa_gro=1`, `BTF=y` + `einat v0.2.0`, **`ARK Router v3.0.0 Full`** | **Main PPPoE Gateway (800M–2G+)**<br>[`v25.12.7-ark7-w6x-complete`](https://github.com/Despensativo/ark-router-kernel/releases/tag/v25.12.7-ark7-w6x-complete) |
| **Cudy WR3000 v1**<br>`cudy,wr3000-v1` | **MediaTek Filogic 820**<br>`MT7981BA` · 2× Cortex-A53 `1.3 GHz` (64-bit) | **256 MB RAM**<br>16 MB SPI-NOR (`BTF=n`, pure `nftables`, **`>= 2.0 MB` free `/overlay`**) | **1× 1G WAN** + 3× 1G LAN DSA<br>Wi-Fi 6 **AX3000** (`MT7976CN` / `mt7915e -r5`, `160 MHz`) | **`bridger` eBPF JIT** + **`wed_enable=N`** (no `WO RRO` stall), **14 `mt76 -r5` patches**, `dsa_gro=1`, `HZ=250` + `PREEMPT_VOLUNTARY`, `usteer` (`802.11k/v/r`), `CONFIG_ALL_KMODS=y` (`sch_fq.ko`), **`ARK Router v3.0.0` Dual-Role** | **Satellite AP & Dual-Role Gateway**<br>[`v25.12.7-ark7-wr3000`](https://github.com/Despensativo/ark-router-kernel/releases/tag/v25.12.7-ark7-wr3000) |
| **QEMU ARM64 (Continuous QA)**<br>`armsr/armv8` | 4× vCPU ARM64 HVF | 1 GB RAM · `ext4` | `virtio-net-pci` + `veth` + `ifb` | `ark_rev=6`, `btf=1`, 4-queue `cake_mq`, `701-08` (`0:4→BE`, `8042:4→VO`), `701-09` (`iperf3` `477/478/7.31 Mbps`), `tainted=0`, `CLEAN_DMESG` | **Pre-Flash QA (`19` universal patches)**<br>[`docs/05-validacao-vm-e-qa.md`](docs/05-validacao-vm-e-qa.md) |

> **Other Filogic models** (`W6x -ubootmod`, GL-MT6000 Flint 2, ASUS TUF-AX6000, Redmi AX6000, BPi-R3/R4, OpenWrt One, GL-MT3000) and **any other OpenWrt `25.12.7` target** (`x86_64`, NanoPi, RPi, Qualcomm) can be compiled via [`docs/04-build-offline-e-release.md`](docs/04-build-offline-e-release.md) and [`docs/08-portar-outros-dispositivos.md`](docs/08-portar-outros-dispositivos.md).

---

## Certified Speed & Latency Results (`25.12.7-ark6`)

| Platform / Build | Scenario / Load | Throughput | Latency (`avg / p95 / max`) | CPU / IRQs / Health |
| :--- | :--- | :--- | :--- | :--- |
| **Acer W6x (`MT7986`, `ark6` in-tree)**<br>`32,133,426 B`, `VERMAGIC=f4c7049e...` | Wired `en11` `16×16` combined (`800D/690U`, `turbo`, `rps=a`, `300/64/8000`, `16k`, `ark-rainbowd` ON) | **`754.2 / 647.0 Mbps`** | **VO `4.69 / 5.58 / 6.79 ms`** *(rest `4.97`)*<br>**BE `4.78 / 5.56 / 6.72 ms`** *(rest `5.34`)* | **`CPU [67.3 / 43.8 / 9.9 / 77.4]%`** · **`arch_timer` C0 `-77.8%`** (`15,028 → 3,344/s`) · **`NET_TX` C0 `-66.0%`** (`9,515 → 3,233/s`) · `0` BTF warn · `0` SPI1 err · `0` `p06_RxPause` |
| **Progression `ark4 B0` → `ark6` (`W6x`)** | Wired `16×16` combined (`B0`: `740/740` → `ark6`: `800/690`) | `740/740 → 754.2/647.0 Mbps` | VO `9.1 / 20.4 / 29.8 → 4.69 / 5.58 / 6.79 ms`<br>BE `9.0 / 20.8 / 26.7 → 4.78 / 5.56 / 6.72 ms` | **`CPU0`: `90.3% → 67.3%`** (`-23.0 pp`) |
| **Acer W6x (`ark5` + `701-09/10` `.ko`, web suites)** | BufferSpeed (`800D/690U`) · LibreQoS (`800D/690U`) · IPv6 `16× curl -6` · Wi-Fi (`ark5` `900D/700U` `rps=a`) | `703.8 / 613.5 Mbps` · `787.1 Mbps` wire IPv6 (`98.4%` of `800M`) | BufferSpeed **`A+` `19/19/19/19 ms` (jitter `0 ms`)** · LibreQoS **`A+ EXCELLENT` `+1/+1 ms` (jitter `0.0 ms`)** · Wi-Fi **`A` (`22 ms`, `+7/+6 ms`, jitter `0.5 ms`)** | `0.0%` loss · `cake_mq` IPv6 `362.8/362.4 Mbps` (`0` bypass, `0` `RxPause`) |
| **Cudy WR3000 v1 (`MT7981B`, `ark6-wr3000-ap`)**<br>`13,107,478 B` (`dual`: `13,631,766 B`), `VERMAGIC=fda26022...` | Satellite AP L2 (`BTF=n`, `HZ=250`, `PREEMPT_VOLUNTARY=y`, `wed_enable=N`, `dsa_gro=Y`, `rx_dim_max_us=0`) | **`623.2 Mbps` DL** (`4× curl` TLS on 2-core CPU*) · `122.9 Mbps` UL (`2.2s` burst*) | **`0%` loss** · LAN `0.464 / 0.796 / 2.573 ms` · → `73.1` `0.444 / 0.564 / 0.834 ms` · → `1.1.1.1` `4.479 / 4.713 / 4.868 ms` | `/overlay` **`2.4 MB` free (`10%`, was `696 KB`/`75%`)** · RAM **`110.2 MB` avail** · `dmesg_errs=0` · `pstore` empty · `bridger`+`usteerd`+4 APs UP |
| **ARM64 VM (`ark6-vm`, QEMU HVF)**<br>`armsr-vm-btf`, `VERMAGIC=84409f1f...` | `8/8` kmods + `701-08` `skbedit` + `701-09` `iperf3` (`cake_mq 500M` / `cake 500M` / `cake 10M`) | **`477 / 478 / 7.31 Mbps`** | `BE pk 4.15 / 3.56 ms` | `tainted=0`, `CLEAN_DMESG`, `0:4 → BE 4 / VO 0`, `8042:4 → BE 4 / VO 4` |

*(Note: on WR3000 v1, `curl` ran on the router itself — TLS executes on the 2-core `MT7981B` CPU, `usr 65.9%` / `sirq 0.6%`, and UL was a short `2.20s` burst, not an L2 forwarding ceiling test.)*

*(Historical baseline retained below: `ark2` vs. Stock OpenWrt `25.12.6` with public proof links.)*

---

## Historical Benchmarks: Before (OpenWrt Stock `25.12.6`) vs. After (`ARK Kernel 25.12.6-ark2`)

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

## The ARK Solution (`25.12.7-ark6`): Multi-Core Fair Queuing + Post-SQM Offload

<p align="center">
  <img src="docs/assets/ark-kernel-datapath.jpg" alt="PPPoE + SQM Datapath Comparison: OpenWrt Stock vs ARK Kernel" width="100%">
</p>

Instead of maintaining a monolithic OpenWrt fork, **ARK Router Kernel** applies **29 surgical patches** (**19 architecture-independent generic patches** for any OpenWrt `25.12.7` target + **10 MediaTek Filogic-only patches**, **0 fuzz / 0 rejects**) on top of pinned official OpenWrt (`v25.12.7`, `SHA 9b2171e9`, Linux `6.12.122`), keeping **100% of official userspace** (`LuCI`, `firewall4`, `sqm-scripts`, `dnsmasq`, `hostapd`) completely untouched:

1. **Multi-core `cake_mq` + `ark6` (`701-03..10`):** breaks the single `qdisc_lock`, fixes `cake_mq` child tin override (`701-08`), adds **cached `q->timer_slack`** on shaper-wait sites (`701-09`: **`-77.8%` CPU0 `arch_timer`** on `ark6` W6x), and switches flow-quantum dithering to **per-tin `prandom`** (`701-10`).
2. **Post-`ifb` Software Flow Offloading (`999-714..717`, `703-01/02`):** 100% of download traffic passes **through** SQM first (preserving AQM, Fair Queuing, and shaping) and enters the `flowtable` fast-path **only afterward** (**99.78% post-IFB offload, 0% CAKE bypass**).
3. **`HZ=250` + `PREEMPT_VOLUNTARY=y` + `spi-mt65xx` fix (`995-06`) + Filogic (`990-11..14,19`, `999-9915`):** lowers the ARM `netdev_budget_usecs` floor from `20000` to `8000 µs`, eliminates the post-timeout SPI1 race (`mtk_spi_interrupt_thread+0x6c`), refreshes `990-14` to `0 fuzz` (`rx_dim_max_us=0`), and ships **`dsa_gro=1`** (**-81% Core 3 `NET_RX`**).
4. **802.11r/WPA3 fix (`PR #23181`) + Fail-Closed `/sys/kernel/ark_caps` (`ark_rev=6`):** all custom kernel knobs boot OFF (`0`) and support live **A/B toggling (`auto` ↔ `off`)** without rebooting.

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
| **Acer Predator Connect W6x (`acer,predator-w6x-stock`)** | **Hardware Validated** (`v25.12.7-ark6-w6x-complete`, `BTF=y`, `einat v0.2.0`) | 29 patches (`19` generic + `10` Filogic, `0 fuzz`) | [Release `v25.12.7-ark6-w6x-complete`](https://github.com/Despensativo/ark-router-kernel/releases/tag/v25.12.7-ark6-w6x-complete) |
| **Cudy WR3000 v1 (`cudy,wr3000-v1`, 16 MB SPI-NOR)** | **Hardware Validated** (`v25.12.7-ark6-wr3000-ap`, `BTF=n`, `2.4 MB` free `/overlay`, `0%` loss, `dmesg_errs=0`) | 29 patches (`19` generic + `10` Filogic, `0 fuzz`) | [Release `v25.12.7-ark6-wr3000`](https://github.com/Despensativo/ark-router-kernel/releases/tag/v25.12.7-ark6-wr3000) · [AP](https://github.com/Despensativo/ark-router-kernel/releases/tag/v25.12.7-ark6-wr3000-ap) |
| **QEMU ARM64 (`armsr/armv8`)** | **VM Validated** (`tainted=0`, `CLEAN_DMESG`, `701-08/09` OK) | 19 universal patches (`generic-only`, `0 fuzz`) | [`docs/05-validacao-vm-e-qa.md`](docs/05-validacao-vm-e-qa.md) |
| **Other Filogic models** (`W6x -ubootmod`, Flint 2, TUF-AX6000, Cudy WR3000) | Buildable via recipe (`pilot` / `ImageBuilder`) | 29 patches (`target-filogic`) | [`docs/04-build-offline-e-release.md`](docs/04-build-offline-e-release.md) |
| **Any other OpenWrt `25.12.7` target** (`x86_64`, NanoPi, RPi, Qualcomm, MT7621/MT7622) | **Supported via `generic-only` build** | 19 universal patches | [`docs/08-portar-outros-dispositivos.md`](docs/08-portar-outros-dispositivos.md) & [`AGENTS.md`](AGENTS.md) |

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
