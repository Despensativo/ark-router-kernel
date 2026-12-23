<p align="center">
  <img src="docs/assets/ark-kernel-banner.jpg" alt="ARK Router Kernel — Surgical OpenWrt 25.12 / Linux 6.12 Builder" width="100%">
</p>

<div align="center">

# ARK Router Kernel

**Constructor quirúrgico de kernel OpenWrt `25.12.7` (Linux `6.12.122`) para romper el cuello de botella de PPPoE + SQM manteniendo cola justa y latencia A+**

[Português](README.md) | [English](README.en.md) | **Español**

[![OpenWrt 25.12.7](https://img.shields.io/badge/OpenWrt-v25.12.7-00B5E2?style=flat-square)](upstream.env)
[![Linux 6.12.122](https://img.shields.io/badge/Linux-6.12.122--ark7-222222?style=flat-square)](docs/02-patches-cirurgicos.md)
[![Patches 31+14](https://img.shields.io/badge/Patches-19_Universal_%2B_12_Filogic_%2B_14_mt76-16A34A?style=flat-square)](docs/02-patches-cirurgicos.md)
[![License GPL-2.0](https://img.shields.io/badge/License-GPL--2.0-16A34A?style=flat-square)](LICENSE)
[![AI Ready](https://img.shields.io/badge/AI_Porting_Spec-AGENTS.md-7C3AED?style=flat-square)](AGENTS.md)
[![Signed Feed](https://img.shields.io/badge/APK_Kmods-GitHub_Pages_ECDSA-2563EB?style=flat-square)](https://despensativo.github.io/ark-router-kernel/)

</div>

---

## Descarga Directa y Pre-Chequeo Rápido (Validado en Hardware Real)

> **Paso 0 — Ejecuta este pre-chequeo anti-brick por SSH en tu router ANTES de descargar (100% solo lectura)** — o usa directamente la **Central del Kernel ARK** en [`luci-app-ark-router v3.0.0`](https://github.com/Despensativo/ark-router) (bloqueo anti-brick + doble confirmación de 3s). **¿Primera instalación OEM?** Ver [`docs/10-guia-instalacao-do-zero-v3.md`](docs/10-guia-instalacao-do-zero-v3.md).
> ```sh
> wget -qO- https://despensativo.github.io/ark-router-kernel/check.sh | sh
> ```

| Archivo | Tamaño | Quién debe descargarlo | Enlace Directo |
| :--- | :---: | :--- | :--- |
| **Firmware `.bin` — Acer Predator Connect W6x (layout `stock`)** | `36 MB` | **Usuarios finales** (W6x ya con OpenWrt; `ark7`, `BTF=y`, PPPoE 4Q lockless `651`, `ARK Shaper v2` eBPF/EDT, `ARK Cone v1.0`, `mt76 -r5`, `ARK Router v3.0.0 Full` + feed nativo GitHub Pages) | **[Descargar `W6x .bin`](https://github.com/Despensativo/ark-router-kernel/releases/download/v25.12.7-ark7-w6x-complete/openwrt-mediatek-filogic-acer_predator-w6x-stock-squashfs-sysupgrade.bin)** · [SHA256](https://github.com/Despensativo/ark-router-kernel/releases/download/v25.12.7-ark7-w6x-complete/SHA256SUMS) |
| **Firmware `.bin` — Cudy WR3000 v1 (`16 MB SPI-NOR`, `BTF=n`, dual AP/Principal)** | `12,8 MB` | **Usuarios finales** (WR3000 v1 ya con OpenWrt; `ark7`, puro `nftables`, `ARK Router v3.0.0` Dual-Role, `mt76 -r5`, `bridger`+`usteer`+WED, `CONFIG_ALL_KMODS=y` incl. `sch_fq.ko`, **`~2,3 MB` libres `/overlay`**) | **[Descargar `WR3000 .bin`](https://github.com/Despensativo/ark-router-kernel/releases/download/v25.12.7-ark7-wr3000/openwrt-mediatek-filogic-cudy_wr3000-v1-squashfs-sysupgrade.bin)** · [SHA256](https://github.com/Despensativo/ark-router-kernel/releases/download/v25.12.7-ark7-wr3000/SHA256SUMS) |
| **ImageBuilder `.tar.zst`** | `~100 MB` | **Solo desarrolladores** (ensamblar otros perfiles/presets en ~60 s) | [Releases](https://github.com/Despensativo/ark-router-kernel/releases) |
| **Portal y Feed Nativo de `kmods`** | En línea | `catalog.txt`, `kmods-list.txt`, `check.sh` e índice ECDSA para `apk update` | [despensativo.github.io/ark-router-kernel](https://despensativo.github.io/ark-router-kernel/) |

> **¿Otro router o W6x `-ubootmod`?** NO instales el `.bin` anterior (`-stock` y `-ubootmod` son incompatibles). Consulta [`docs/08-portar-outros-dispositivos.md`](docs/08-portar-outros-dispositivos.md) o entrega [`AGENTS.md`](AGENTS.md) a tu IA.

---

## Routers Probados y Homologados en Hardware Real

Solo publicamos en Releases **firmwares validados físicamente en banco y producción** (`VALIDATED_HW` en `catalog.txt`), con `dmesg` limpio (`tainted=0`), `ark-doctor` `0/0` y `apk update` ECDSA verificado en vivo:

| Router (`board_name`) | SoC y CPU | RAM y Flash / Layout | Ethernet y Wi-Fi | Aceleraciones Validadas (`ark7`) | Rol Homologado y Release |
| :--- | :--- | :--- | :--- | :--- | :--- |
| **Acer Predator Connect W6x**<br>`acer,predator-w6x-stock` | **MediaTek Filogic 830**<br>`MT7986AV` · 4× Cortex-A53 `2.0 GHz` (64-bit) | **1 GB RAM**<br>256 MB SPI-NAND (`Stock Layout`, dual UBI `100 MiB`, `~46,5 MB` libres `/overlay`) | **1× 2.5G WAN** + 4× 1G LAN DSA<br>Wi-Fi 6 **AX6000** (`mt7915e -r5`, 4×4 `2.4/5 GHz`, `160 MHz`) | **PPPoE 4Q lockless (`651`)**, **`ARK Shaper v2` eBPF/EDT**, **`ARK Cone v1.0`**, **Filogic TX DIM (`999-9920`) + DSA BQL/qtx (`999-9921`)**, **14 patches `mt76 -r5`**, `cake_mq` (`701-08..10`), `HZ=250` + `PREEMPT_VOLUNTARY`, `995-06`, SFO post-`ifb`, `dsa_gro=1`, `BTF=y` + `einat v0.2.0`, **`ARK Router v3.0.0 Full`** | **Gateway Principal PPPoE (800M–2G+)**<br>[`v25.12.7-ark7-w6x-complete`](https://github.com/Despensativo/ark-router-kernel/releases/tag/v25.12.7-ark7-w6x-complete) |
| **Cudy WR3000 v1**<br>`cudy,wr3000-v1` | **MediaTek Filogic 820**<br>`MT7981BA` · 2× Cortex-A53 `1.3 GHz` (64-bit) | **256 MB RAM**<br>16 MB SPI-NOR (`BTF=n`, puro `nftables`, **`>= 2,0 MB` `/overlay` libre**) | **1× 1G WAN** + 3× 1G LAN DSA<br>Wi-Fi 6 **AX3000** (`MT7976CN` / `mt7915e -r5`, `160 MHz`) | **`bridger` eBPF JIT** + **`wed_enable=N`** (sin bloqueo `WO RRO`), **14 patches `mt76 -r5`**, `dsa_gro=1`, `HZ=250` + `PREEMPT_VOLUNTARY`, `usteer` (`802.11k/v/r`), `CONFIG_ALL_KMODS=y` (`sch_fq.ko`), **`ARK Router v3.0.0` Dual-Role** | **AP Satélite y Dual-Role Gateway**<br>[`v25.12.7-ark7-wr3000`](https://github.com/Despensativo/ark-router-kernel/releases/tag/v25.12.7-ark7-wr3000) |
| **QEMU ARM64 (QA Continuo)**<br>`armsr/armv8` | 4× vCPU ARM64 HVF | 1 GB RAM · `ext4` | `virtio-net-pci` + `veth` + `ifb` | `ark_rev=6`, `btf=1`, `cake_mq` 4 colas, `701-08` (`0:4→BE`, `8042:4→VO`), `701-09` (`iperf3` `477/478/7,31 Mbps`), `tainted=0`, `CLEAN_DMESG` | **QA Pre-Flash (`19` parches universales)**<br>[`docs/05-validacao-vm-e-qa.md`](docs/05-validacao-vm-e-qa.md) |

> **Otros modelos Filogic** (`W6x -ubootmod`, GL-MT6000 Flint 2, ASUS TUF-AX6000, Redmi AX6000, BPi-R3/R4, OpenWrt One, GL-MT3000) y **cualquier otro target OpenWrt `25.12.7`** (`x86_64`, NanoPi, RPi, Qualcomm) pueden compilarse con [`docs/04-build-offline-e-release.md`](docs/04-build-offline-e-release.md) y [`docs/08-portar-outros-dispositivos.md`](docs/08-portar-outros-dispositivos.md).

---

## Certificación de Velocidad y Latencia (`25.12.7-ark6`)

| Plataforma / Build | Escenario / Carga | Throughput | Latencia (`avg / p95 / max`) | CPU / IRQs / Salud |
| :--- | :--- | :--- | :--- | :--- |
| **Acer W6x (`MT7986`, `ark6` in-tree)**<br>`32,133,426 B`, `VERMAGIC=f4c7049e...` | Cable `en11` `16×16` combinado (`800D/690U`, `turbo`, `rps=a`, `300/64/8000`, `16k`, `ark-rainbowd` ON) | **`754,2 / 647,0 Mbps`** | **VO `4,69 / 5,58 / 6,79 ms`** *(reposo `4,97`)*<br>**BE `4,78 / 5,56 / 6,72 ms`** *(reposo `5,34`)* | **`CPU [67,3 / 43,8 / 9,9 / 77,4]%`** · **`arch_timer` C0 `-77,8%`** (`15.028 → 3.344/s`) · **`NET_TX` C0 `-66,0%`** (`9.515 → 3.233/s`) · `0` BTF warn · `0` SPI1 err · `0` `p06_RxPause` |
| **Evolución `ark4 B0` → `ark6` (`W6x`)** | Cable `16×16` combinado (`B0`: `740/740` → `ark6`: `800/690`) | `740/740 → 754,2/647,0 Mbps` | VO `9,1 / 20,4 / 29,8 → 4,69 / 5,58 / 6,79 ms`<br>BE `9,0 / 20,8 / 26,7 → 4,78 / 5,56 / 6,72 ms` | **`CPU0`: `90,3% → 67,3%`** (`-23,0 pp`) |
| **Acer W6x (`ark5` + `.ko` `701-09/10`, tests web)** | BufferSpeed (`800D/690U`) · LibreQoS (`800D/690U`) · IPv6 `16× curl -6` · Wi-Fi (`ark5` `900D/700U` `rps=a`) | `703,8 / 613,5 Mbps` · `787,1 Mbps` wire IPv6 (`98,4%` de `800M`) | BufferSpeed **`A+` `19/19/19/19 ms` (jitter `0 ms`)** · LibreQoS **`A+ EXCELLENT` `+1/+1 ms` (jitter `0,0 ms`)** · Wi-Fi **`A` (`22 ms`, `+7/+6 ms`, jitter `0,5 ms`)** | `0,0%` pérdida · `cake_mq` IPv6 `362,8/362,4 Mbps` (`0` bypass, `0` `RxPause`) |
| **Cudy WR3000 v1 (`MT7981B`, `ark6-wr3000-ap`)**<br>`13,107,478 B` (`dual`: `13,631,766 B`), `VERMAGIC=fda26022...` | AP Satélite L2 (`BTF=n`, `HZ=250`, `PREEMPT_VOLUNTARY=y`, `wed_enable=N`, `dsa_gro=Y`, `rx_dim_max_us=0`) | **`623,2 Mbps` DL** (`4× curl` TLS en CPU 2-core*) · `122,9 Mbps` UL (`2,2s` ráfaga*) | **`0%` pérdida** · LAN `0,464 / 0,796 / 2,573 ms` · → `73.1` `0,444 / 0,564 / 0,834 ms` · → `1.1.1.1` `4,479 / 4,713 / 4,868 ms` | `/overlay` **`2,4 MB` libres (`10%`, antes `696 KB`/`75%`)** · RAM **`110,2 MB` disp.** · `dmesg_errs=0` · `pstore` vacío · `bridger`+`usteerd`+4 APs UP |
| **VM ARM64 (`ark6-vm`, QEMU HVF)**<br>`armsr-vm-btf`, `VERMAGIC=84409f1f...` | `8/8` kmods + `701-08` `skbedit` + `701-09` `iperf3` (`cake_mq 500M` / `cake 500M` / `cake 10M`) | **`477 / 478 / 7,31 Mbps`** | `BE pk 4,15 / 3,56 ms` | `tainted=0`, `CLEAN_DMESG`, `0:4 → BE 4 / VO 0`, `8042:4 → BE 4 / VO 4` |

*(Nota: en WR3000 v1, `curl` se ejecutó en el propio router — TLS corre en la CPU `MT7981B` de 2 núcleos, `usr 65,9%` / `sirq 0,6%`, y UL fue una ráfaga corta de `2,20s`, no un techo de reenvío L2.)*

*(Histórico conservado abajo: benchmarks `ark2` vs. OpenWrt Stock `25.12.6` con pruebas públicas.)*

---

## Benchmarks Históricos: Antes (OpenWrt Stock `25.12.6`) vs. Después (`ARK Kernel 25.12.6-ark2`)

Mediciones reales en el **mismo enlace de Fibra PPPoE (`800/690 Mbps`)** en el **`Acer Predator Connect W6x`** con [`luci-app-ark-router v2.2.42+`](https://github.com/Despensativo/ark-router), comparando OpenWrt Stock `25.12.6` frente a `25.12.6-ark2` (con enlaces públicos verificables):

| Escenario / Cliente | **ANTES — OpenWrt Stock `25.12.6`** | **DESPUÉS — ARK Kernel `25.12.6-ark2`** | Ganancia Real | Pruebas Públicas |
| :--- | :--- | :--- | :--- | :--- |
| **PC por Cable — Waveform** | **Nota `A+`** · DL **`+5 ms`** (`p95 21,8 ms`, **pico `269,4 ms`**, `jitter 7,9 ms`) · UL `+0 ms` (`771,8 / 593,0 Mbps`) | **Nota `A+` (5/5 verde)** · **DL `+0 ms`** (`p95 22,0 ms`, **pico `26,8 ms`**, **`jitter 0,8 ms`**) · **UL `+0 ms`** (`p95 21,3 ms`, **`jitter 1,6 ms`**) · **`701,9 / 656,3 Mbps`** | **DL `+5 → +0 ms`**, pico **`-90%`** (`269 → 26,8 ms`), **jitter `-90%`** (`0,8 ms`), **UL `+63 Mbps`** | [Antes (`32c8df9f`)](https://www.waveform.com/tools/bufferbloat?test-id=32c8df9f-49c9-4207-a29c-82e1a3a30423) → [Después (`cafac587`)](https://www.waveform.com/tools/bufferbloat?test-id=cafac587-2e92-486c-94e5-facc9bfc0e08) |
| **PC por Cable — BufferSpeed** *(16 flujos + carga combinada)* | **Nota `C`** · Aumento bajo carga: **`+82 ms`** *(saturación bidireccional sin control)* | **Nota `A+`** · Reposo `20 ms` → **DL `19 ms` (`+0 ms`)** · **UL `19 ms` (`+0 ms`)** · **Combinada `21 ms` (`+1 ms`)** · `693,9 / 633,1 Mbps` · Jitter **`1 ms`** · Pérdida **`0,0%`** | **`C` → `A+`**, latencia bajo carga **`+82 ms → +0/+1 ms`** | [Después (`64b06e0b`)](https://bufferspeed.com/results/64b06e0b-e64a-4790-af93-cafacf85ceb4) |
| **Wi-Fi 5 GHz — iPhone en `W6x` (Waveform)** | **Nota `A`** *(Gaming con alerta ⚠️)* · **DL `+11 ms`** (`p95 71,5 ms`) · UL `+2 ms` (`p95 38,3 ms`) · *CPU llegaba al `98%` con SQM en Wi-Fi* | **Nota `A+` (5/5 verde, `wed_enable=N`)** · **DL `+0 ms`** (`p95 30,3 ms`, `max 34,9 ms`, **`jitter 1,8 ms`**) · **UL `+3 ms`** (`p95 39,4 ms`) · **`698,8 / 647,4 Mbps`** *(prácticamente igual al cable!)* | **`A` → `A+` (5/5 verde)**, DL **`+11 → +0 ms`**, **P95 `-41,2 ms`**, **UL `647,4 Mbps`** | [Antes (`bc93cd71`)](https://www.waveform.com/tools/bufferbloat?test-id=bc93cd71-e4e8-4b52-a7c4-0f3f005553eb) → [Después (`eb039790`)](https://www.waveform.com/tools/bufferbloat?test-id=eb039790-ff15-498d-8d94-4f5307f8922e) |
| **Wi-Fi 5 GHz — Android en `W6x` (Waveform)** | **Nota `A`** *(Gaming con alerta ⚠️)* · **DL `+18 ms`** (`p95 69,5 ms`, picos `156 ms`) · UL `+3 ms` (`735,2 / 403,0 Mbps`) | **Nota `A+`** · **DL `+0 ms`** (`p95 29,2 ms`, **`jitter 1,7 ms`**) · UL `+5 ms` (`mediana 25,3 ms`, `676,3 / 510,3 Mbps`) | **`A` → `A+`**, DL **`+18 → +0 ms`**, **P95 `-40,3 ms`** | [Antes (`ba7ffa5e`)](https://www.waveform.com/tools/bufferbloat?test-id=ba7ffa5e-b293-455f-ae05-6f2a5417702a) → [Después (`e54a43d9`)](https://www.waveform.com/tools/bufferbloat?test-id=e54a43d9-d522-4c29-8afb-38cfdb889be7) |
| **Wi-Fi 5 GHz (`HE160`) — iPhone en AP `Cudy WR3000 v1` (Waveform)** | `MT7981B` AP con **`wed_enable=Y` (`WED WO RRO`, `0 BND` PPE)**: **UL limitado a `12,1 Mbps`**, reposo **`160 ms`** (picos `1.583 ms`, jitter `229 ms`, ⚠️ en Juegos/Llamadas) | **Nota `A+` (5/5 verde)** con **`wed_enable=N` + `bridger` JIT + `AQL 2,5 ms` + `HE160` ch 104**: **`669,0 / 597,5 Mbps`**, **DL `+0 ms`** (`mediana 26,2 ms`, `p95 34,2 ms`), **UL `+0 ms`** (`mediana 25,2 ms`, `max 50,3 ms`), `0` errores checksum *(también `679,0 / 305,1 Mbps` `+2/+2 ms` en `HE80`)* | **Subida `49×` mayor** (`12,1 → 597,5 Mbps`), **`+118 Mbps` DL**, **picos `-97%`** (`1.583 → 50,3 ms`), **`+0/+0 ms` (`A+`)** | [Antes `WED=Y` (`3a65378a`)](https://www.waveform.com/tools/bufferbloat?test-id=3a65378a-0caa-4f10-b4a5-dfc39ad92076) → [Después `WED=N` (`04514cc8`)](https://www.waveform.com/tools/bufferbloat?test-id=04514cc8-135f-4004-8657-31f64c2ec1f4) |
| **CPU y SoftIRQs (`800/720 Mbps` PPPoE)** | `CAKE` cola única en `ifb4pppoe-wan`: **núcleo al `98%`** (~620–650 Mbps) · `516k` softirqs `NET_RX` (`299k` en Core 3) | **`cake_mq` + SFO post-`ifb` + `dsa_gro=1` + `rx_dim_max_us=0`**: **`57k`** softirqs en Core 3 (`251k` total) · CPU holgada (`~50–64%` máx. núcleo simultáneo) | **`-81%` softirqs en Core 3** (`-51%` total), fin del cuello de 1 núcleo | [`docs/05-validacao-vm-e-qa.md`](docs/05-validacao-vm-e-qa.md) |
| **Estabilidad Wi-Fi y Roaming (`W6x` + `WR3000 v1`)** | `key addition failed` recurrente en logs (~4× en 2h sin `PR #23181`) | **`key addition failed = 0`** (>14h continuas, `requeues = 0`, `dmesg` limpio); `WR3000 v1` AP con `bridger JIT + wed_enable=N + usteer` (`3,43 ms` ping cliente, `2,1 MB` libres) | **Cero fallos 802.11r/WPA3**, roaming limpio entre `W6x` y `WR3000 v1` | [`docs/05-validacao-vm-e-qa.md`](docs/05-validacao-vm-e-qa.md) |

> *Nota técnica (`wed_enable=N`):* en routers Filogic con **SQM activo** (`0` flujos `BND` en la PPE) o **APs `MT7981B` (`Cudy WR3000`)**, desactivar `WED` (`mt7915e wed_enable=N`) elimina el rebote `WED WO RRO` en el RX Wi-Fi — elevando la subida Wi-Fi en el `W6x` de `560,7` a **`647,4 Mbps`** y en el `WR3000` de `12,1` a **`597,5 Mbps` (`HE160`)** con **`+0/+0 ms` (`A+`)**.

---

## El Problema Real (y Por Qué Existe Este Kernel)

En conexiones de **500 Mbps a 2 Gbps+** — especialmente en **Fibra PPPoE (+ VLAN)**, pero también en **IPoE/DHCP** o **DOCSIS** — existe un dilema clásico:

- **Sin SQM (o con Hardware Offload/PPE activado):** alcanzas la velocidad máxima, pero la cola FIFO del proveedor se llena. Una sola descarga en Steam, copia de fotos en la nube o streaming 4K dispara el ping de `5 ms` a `+80–200 ms`, causando pérdida de registro de disparos en **juegos competitivos**, *dropped frames* en **directos**, cortes en **videollamadas/VoIP** y lentitud en el Wi-Fi del hogar.
- **Con SQM CAKE en OpenWrt Stock:** el shaper tradicional (`cake` de cola única en `ifb4*`) usa **un único bloqueo de cola (`qdisc_lock`)**, mientras que **PPPoE (`EtherType 0x8864`)** colapsa el RSS de hardware en **1 solo núcleo de CPU**. En routers ARM quad-core (Acer W6x, GL-MT6000 Flint 2), la CPU se satura entre 500 y 650 Mbps — y al 98% de CPU, **el propio router genera bufferbloat**.

> **Estudio técnico profundo:** por qué los ISP siguen usando PPPoE (economía de BNG/RADIUS/CoA, no maldad), cómo otros protocolos (IPoE, DOCSIS, WireGuard, Wi-Fi) también sufren de colas y qué sectores son más afectados: **[`docs/09-estudo-pppoe-filas-e-bufferbloat.md`](docs/09-estudo-pppoe-filas-e-bufferbloat.md)**.

---

## La Solución ARK (`25.12.7-ark6`): Cola Disciplinada Multi-Núcleo + Offload Post-SQM

<p align="center">
  <img src="docs/assets/ark-kernel-datapath.jpg" alt="Comparativa PPPoE + SQM Datapath: OpenWrt Stock vs ARK Kernel" width="100%">
</p>

En lugar de hacer un fork monolítico de OpenWrt, **ARK Router Kernel** aplica **29 parches quirúrgicos** (**19 universales** para cualquier arquitectura OpenWrt `25.12.7` + **10 exclusivos MediaTek Filogic**, **0 fuzz / 0 rejects**) sobre el código oficial fijado (`v25.12.7`, `SHA 9b2171e9`, Linux `6.12.122`), manteniendo **100% del userspace oficial** (`LuCI`, `firewall4`, `sqm-scripts`, `dnsmasq`, `hostapd`) intacto:

1. **`cake_mq` multi-núcleo + `ark6` (`701-03..10`):** rompe el bloqueo único del `qdisc`, corrige el override de tin en hijos `cake_mq` (`701-08`), añade **`q->timer_slack` en caché** en los sitios de espera del shaper (`701-09`: **`-77,8%` `arch_timer` CPU0** en `ark6` W6x) y usa **`prandom` por tin** para el dithering (`701-10`).
2. **Software Flow Offloading (SFO) Post-`ifb` (`999-714..717`, `703-01/02`):** el 100% de la descarga pasa **primero** por el shaper (preservando AQM y cola justa) y entra al fast-path del `flowtable` **solo después** (**99,78% de offload post-IFB, 0% de bypass**).
3. **`HZ=250` + `PREEMPT_VOLUNTARY=y` + `spi-mt65xx` fix (`995-06`) + Filogic (`990-11..14,19`, `999-9915`):** reduce el piso ARM de `netdev_budget_usecs` de `20000` a `8000 µs`, elimina la carrera post-timeout de SPI1 (`mtk_spi_interrupt_thread+0x6c`), actualiza `990-14` a `0 fuzz` (`rx_dim_max_us=0`) y activa **`dsa_gro=1`** (**-81% `NET_RX` en Core 3**).
4. **Corrección 802.11r/WPA3 (`PR #23181`) + `/sys/kernel/ark_caps` (`ark_rev=6`):** todos los parámetros nacen apagados al arrancar y permiten cambio en vivo **A/B (`auto` ↔ `off`)** sin reiniciar.

---

## ¿Qué Solución Elegir Según Tu Escenario?

| Tu Escenario | Solución Recomendada | Motivo |
| :--- | :--- | :--- |
| **Internet hasta ~450–500 Mbps** (Fibra, DOCSIS, Starlink) | **OpenWrt Stock + `luci-app-ark-router v2.2.42` (CAKE)** | Margen de CPU suficiente en stock; obtienes las mejoras universales Wi-Fi A+ sin cambiar el kernel. |
| **Fibra PPPoE o IPoE de 500M a 2 Gbps+ (Juegos + Wi-Fi + Familia)** | **ARK Router Kernel (`25.12.6-ark2`) + `CAKE (cake_mq)` + SFO post-`ifb`** *(recomendado)* | Menor uso de CPU, equidad estricta por dispositivo (`dual-dsthost`/`dual-srchost`) y latencia A+ en cable y Wi-Fi. |
| **Carga Bidireccional Extrema + Prioridad Estricta por Clase/Puerto Gaming** | **ARK Router Kernel (`25.12.6-ark2`) + `ARK HFSC + fq_codel` + SFO post-`ifb`** | `fq_codel` también aprovecha el `ark2` (`direct_xmit`, SFO post-`ifb`, `dsa_gro`); mayor throughput simultáneo (`698/568 Mbps` a `64%` máx. núcleo en `800/690`). |
| **Router Secundario / AP Satélite (16 MB Flash)** | **OpenWrt Stock + `luci-app-ark-router-ap v2.2.42`** | Los AP no hacen NAT/PPPoE/SQM WAN; `-ap` aplica las optimizaciones Wi-Fi A+ manteniendo `/overlay` ligero. |
| **Otro Hardware (`x86_64`, NanoPi, RPi, Qualcomm, W6x `-ubootmod`)** | **Compilar con `generic-only` (16 parches) o `target-filogic` (26 parches)** | Sigue [`docs/08-portar-outros-dispositivos.md`](docs/08-portar-outros-dispositivos.md) o entrega [`AGENTS.md`](AGENTS.md) a tu IA. |

---

## 1. Antes de Descargar o Flashear: Pre-Chequeo Anti-Brick (Solo Lectura)

Ejecuta por SSH directamente en tu router OpenWrt (**100% solo lectura — no modifica nada**):

```sh
wget -qO- https://despensativo.github.io/ark-router-kernel/check.sh | sh
```

Verifica automáticamente:
- **`board_name` exacto** (`ubus call system board`) con **bloqueo anti-brick** frente a incompatibilidades **`-stock` vs. `-ubootmod`**;
- Versión de OpenWrt, TLS al feed firmado y espacio libre en `/tmp` y `/overlay`;
- **Auditoría del 100% de tus `kmod-*` instalados** frente a `kmods-list.txt`, avisando al instante si alguno requiere recompilación;
- Verificación opcional del `.bin` descargado (**`SHA-256` oficial + `sysupgrade -T`**) antes de grabar:
  ```sh
  wget -qO /tmp/ark-check.sh https://despensativo.github.io/ark-router-kernel/check.sh
  sh /tmp/ark-check.sh /tmp/<archivo-sysupgrade.bin>
  ```

> **Regla Anti-Brick:** Requiere OpenWrt ya instalado (`sysupgrade.bin`, nunca instalar desde la interfaz OEM de fábrica). **NUNCA** uses `sysupgrade -F`. Haz copia de seguridad (`sysupgrade -b`) y ten lista la imagen Stock oficial `25.12.6` para volver atrás en < 2 min.

---

## 2. Imágenes Validadas, Feed Nativo de `kmods` y Recompilación

Solo publicamos en Releases **binarios validados en hardware real**:

| Dispositivo / Arquitectura | Estado | Parches | Enlace / Guía |
| :--- | :--- | :--- | :--- |
| **Acer Predator Connect W6x (`acer,predator-w6x-stock`)** | **Validado en Hardware Real** (`v25.12.7-ark6-w6x-complete`, `BTF=y`, `einat v0.2.0`) | 29 parches (`19` genéricos + `10` Filogic, `0 fuzz`) | [Release `v25.12.7-ark6-w6x-complete`](https://github.com/Despensativo/ark-router-kernel/releases/tag/v25.12.7-ark6-w6x-complete) |
| **Cudy WR3000 v1 (`cudy,wr3000-v1`, 16 MB SPI-NOR)** | **Validado en Hardware Real** (`v25.12.7-ark6-wr3000-ap`, `BTF=n`, `2,4 MB` libres `/overlay`, `0%` pérdida, `dmesg_errs=0`) | 29 parches (`19` genéricos + `10` Filogic, `0 fuzz`) | [Release `v25.12.7-ark6-wr3000`](https://github.com/Despensativo/ark-router-kernel/releases/tag/v25.12.7-ark6-wr3000) · [AP](https://github.com/Despensativo/ark-router-kernel/releases/tag/v25.12.7-ark6-wr3000-ap) |
| **QEMU ARM64 (`armsr/armv8`)** | **Validado en VM** (`tainted=0`, `CLEAN_DMESG`, `701-08/09` OK) | 19 parches universales (`generic-only`, `0 fuzz`) | [`docs/05-validacao-vm-e-qa.md`](docs/05-validacao-vm-e-qa.md) |
| **Otros Filogic** (`W6x -ubootmod`, Flint 2, TUF-AX6000, Cudy WR3000) | Compilable mediante receta (`pilot` / `ImageBuilder`) | 29 parches (`target-filogic`) | [`docs/04-build-offline-e-release.md`](docs/04-build-offline-e-release.md) |
| **Cualquier otro target OpenWrt `25.12.7`** (`x86_64`, NanoPi, RPi, Qualcomm, MT7621/MT7622) | **Soportado compilando `generic-only`** | 19 parches universales | [`docs/08-portar-outros-dispositivos.md`](docs/08-portar-outros-dispositivos.md) y [`AGENTS.md`](AGENTS.md) |

### `apk update` / `apk add kmod-*` Nativo
- **Paquetes userspace:** descargados nativamente desde el CDN oficial `downloads.openwrt.org/releases/25.12.6/` (`9.860` paquetes validados en vivo con 0 advertencias).
- **`kmods` firmados:** alojados nativamente en **GitHub Pages** (`https://despensativo.github.io/ark-router-kernel/`) y verificados con la clave ECDSA `/etc/apk/keys/ark-kernel.pem` integrada en la ROM.
- **¿Necesitas un `kmod-*` que no está en el feed?** Linux exige un `vermagic` idéntico: nunca fuerces un `kmod` stock; recompila desde este repositorio manteniendo el mismo [`upstream.env`](upstream.env) y cola de parches (`CONFIG_ALL_KMODS=y` o `CONFIG_PACKAGE_kmod-<nombre>=m`).

---

## 3. Especificación para IA y Quickstart 100% Offline

- **Portabilidad asistida por IA:** entrega **[`AGENTS.md`](AGENTS.md)** a tu asistente de código — contiene todas las invariantes, árbol de decisión (`generic-only` vs `target-filogic`), tabla `arch_pkg`, puertas `unsquashfs4` y reglas anti-brick.
- **Índice completo de documentación:** [`docs/INDEX.md`](docs/INDEX.md) (`01` Arquitectura → `09` Estudio Profundo PPPoE y Bufferbloat).

```sh
# 1. Generar clave ECDSA prime256v1 (una sola vez; NUNCA subir private-key.pem)
sh scripts/setup-signing-key.sh

# 2. Compilar 100% offline (macOS Apple Silicon con Colima/Docker o Linux nativo)
sh scripts/build-core-local.sh w6x-complete   # Espejo validado Acer W6x stock (~113 kmods)
# o: sh scripts/build-core-local.sh pilot     # Build unificado Filogic con TODOS los ~1.106 kmods

# 3. Ensamblar cualquier otro perfil Filogic en ~60 s (sin recompilar kernel)
sh scripts/build-model-local.sh out/<tag>/release/ark-imagebuilder-*.tar.zst <profile> router-full

# 4. Publicar feed firmado en GitHub Pages + GitHub Release (0 min de Actions)
sh scripts/publish-local-release.sh <tag> --sync-gh-pages
```
