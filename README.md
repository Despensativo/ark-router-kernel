<p align="center">
  <img src="docs/assets/ark-kernel-banner.jpg" alt="ARK Router Kernel — Surgical OpenWrt 25.12 / Linux 6.12 Builder" width="100%">
</p>

<div align="center">

# ARK Router Kernel

**Kernel cirúrgico OpenWrt `25.12.7` (Linux `6.12.122`) para quebrar o gargalo de PPPoE + SQM sem abrir mão de fila justa e latência A+**

**Português** | [English](README.en.md) | [Español](README.es.md)

[![OpenWrt 25.12.7](https://img.shields.io/badge/OpenWrt-v25.12.7-00B5E2?style=flat-square)](upstream.env)
[![Linux 6.12.122](https://img.shields.io/badge/Linux-6.12.122--ark7-222222?style=flat-square)](docs/02-patches-cirurgicos.md)
[![Patches 31+14](https://img.shields.io/badge/Patches-19_Universal_%2B_12_Filogic_%2B_14_mt76-16A34A?style=flat-square)](docs/02-patches-cirurgicos.md)
[![License GPL-2.0](https://img.shields.io/badge/License-GPL--2.0-16A34A?style=flat-square)](LICENSE)
[![AI Ready](https://img.shields.io/badge/AI_Porting_Spec-AGENTS.md-7C3AED?style=flat-square)](AGENTS.md)
[![Signed Feed](https://img.shields.io/badge/APK_Kmods-GitHub_Pages_ECDSA-2563EB?style=flat-square)](https://despensativo.github.io/ark-router-kernel/)

</div>

---

## Download Direto & Pré-Check Rápido (Validado em Hardware Real)

> **Passo 0 — Rode este pré-check anti-brick no SSH do roteador antes de baixar (100% somente leitura)** — ou use direto a **Central do Kernel ARK** no painel [`luci-app-ark-router v3.0.0`](https://github.com/Despensativo/ark-router) (com trava anti-brick + dupla confirmação de 3s). **Primeira instalação OEM?** Veja [`docs/10-guia-instalacao-do-zero-v3.md`](docs/10-guia-instalacao-do-zero-v3.md).
> ```sh
> wget -qO- https://despensativo.github.io/ark-router-kernel/check.sh | sh
> ```

| Arquivo | Tamanho | Quem deve baixar | Link Direto |
| :--- | :---: | :--- | :--- |
| **Firmware `.bin` — Acer Predator Connect W6x (`stock` layout)** | `36 MB` | **Usuários finais** (W6x já rodando OpenWrt; `ark7`, `BTF=y`, PPPoE 4Q lockless `651`, `ARK Shaper v2` eBPF/EDT, `ARK Cone v1.0`, `mt76 -r5`, `ARK Router v3.0.0 Full` + feed GitHub Pages nativo) | **[Baixar `W6x .bin`](https://github.com/Despensativo/ark-router-kernel/releases/download/v25.12.7-ark7-w6x-complete/openwrt-mediatek-filogic-acer_predator-w6x-stock-squashfs-sysupgrade.bin)** · [SHA256](https://github.com/Despensativo/ark-router-kernel/releases/download/v25.12.7-ark7-w6x-complete/SHA256SUMS) |
| **Firmware `.bin` — Cudy WR3000 v1 (`16 MB SPI-NOR`, `BTF=n`, dual AP/Principal)** | `12,8 MB` | **Usuários finais** (WR3000 v1 já rodando OpenWrt; `ark7`, puro `nftables`, `ARK Router v3.0.0` Dual-Role, `mt76 -r5`, `bridger`+`usteer`+WED, `CONFIG_ALL_KMODS=y` incl. `sch_fq.ko`, **`~2,3 MB` livres `/overlay`**) | **[Baixar `WR3000 .bin`](https://github.com/Despensativo/ark-router-kernel/releases/download/v25.12.7-ark7-wr3000/openwrt-mediatek-filogic-cudy_wr3000-v1-squashfs-sysupgrade.bin)** · [SHA256](https://github.com/Despensativo/ark-router-kernel/releases/download/v25.12.7-ark7-wr3000/SHA256SUMS) |
| **ImageBuilder `.tar.zst`** | `~100 MB` | **Somente desenvolvedores** (montar outros perfis/presets em ~60 s) | [Releases](https://github.com/Despensativo/ark-router-kernel/releases) |
| **Portal & Feed Nativo de `kmods`** | Online | `catalog.txt`, `kmods-list.txt`, `check.sh` e índice ECDSA para `apk update` | [despensativo.github.io/ark-router-kernel](https://despensativo.github.io/ark-router-kernel/) |

> **Outro modelo ou W6x `-ubootmod`?** Não baixe o `.bin` acima (layouts `-stock` e `-ubootmod` são incompatíveis). Veja [`docs/08-portar-outros-dispositivos.md`](docs/08-portar-outros-dispositivos.md) ou entregue [`AGENTS.md`](AGENTS.md) à sua IA.

---

## Roteadores Testados & Homologados em Hardware Real

Publicamos em Releases **apenas firmwares validados fisicamente em bancada e produção** (`VALIDATED_HW` no `catalog.txt`), com `dmesg` limpo (`tainted=0`), `ark-doctor` `0/0` e feed `apk` ECDSA verificado ao vivo:

| Roteador (`board_name`) | SoC & CPU | RAM & Flash / Layout | Ethernet & Wi-Fi | Acelerações Validadas (`ark7`) | Papel Homologado & Release |
| :--- | :--- | :--- | :--- | :--- | :--- |
| **Acer Predator Connect W6x**<br>`acer,predator-w6x-stock` | **MediaTek Filogic 830**<br>`MT7986AV` · 4× Cortex-A53 `2.0 GHz` (64-bit) | **1 GB RAM**<br>256 MB SPI-NAND (`Stock Layout`, dual UBI `100 MiB`, `~46,5 MB` livres `/overlay`) | **1× 2.5G WAN** + 4× 1G LAN DSA<br>Wi-Fi 6 **AX6000** (`mt7915e -r5`, 4×4 `2.4/5 GHz`, `160 MHz`) | **PPPoE 4Q lockless (`651`)**, **`ARK Shaper v2` eBPF/EDT**, **`ARK Cone v1.0`**, **Filogic TX DIM (`999-9920`) + DSA BQL/qtx (`999-9921`)**, **14 patches `mt76 -r5`**, `cake_mq` (`701-08..10`), `HZ=250` + `PREEMPT_VOLUNTARY`, `995-06`, SFO pós-`ifb`, `dsa_gro=1`, `BTF=y` + `einat v0.2.0`, **`ARK Router v3.0.0 Full`** | **Gateway Principal PPPoE (800M–2G+)**<br>[`v25.12.7-ark7-w6x-complete`](https://github.com/Despensativo/ark-router-kernel/releases/tag/v25.12.7-ark7-w6x-complete) |
| **Cudy WR3000 v1**<br>`cudy,wr3000-v1` | **MediaTek Filogic 820**<br>`MT7981BA` · 2× Cortex-A53 `1.3 GHz` (64-bit) | **256 MB RAM**<br>16 MB SPI-NOR (`BTF=n`, puro `nftables`, **`>= 2,0 MB` `/overlay` livre**) | **1× 1G WAN** + 3× 1G LAN DSA<br>Wi-Fi 6 **AX3000** (`MT7976CN` / `mt7915e -r5`, `160 MHz`) | **`bridger` eBPF JIT** + **`wed_enable=N`** (sem gargalo `WO RRO`), **14 patches `mt76 -r5`**, `dsa_gro=1`, `HZ=250` + `PREEMPT_VOLUNTARY`, `usteer` (`802.11k/v/r`), `CONFIG_ALL_KMODS=y` (`sch_fq.ko`), **`ARK Router v3.0.0` Dual-Role** | **AP Satélite & Dual-Role Gateway**<br>[`v25.12.7-ark7-wr3000`](https://github.com/Despensativo/ark-router-kernel/releases/tag/v25.12.7-ark7-wr3000) |
| **QEMU ARM64 (QA Contínuo)**<br>`armsr/armv8` | 4× vCPU ARM64 HVF | 1 GB RAM · `ext4` | `virtio-net-pci` + `veth` + `ifb` | `ark_rev=6`, `btf=1`, `cake_mq` 4 filas, `701-08` (`0:4→BE`, `8042:4→VO`), `701-09` (`iperf3` `477/478/7,31 Mbps`), `tainted=0`, `CLEAN_DMESG` | **QA Pré-Flash (`19` patches universais)**<br>[`docs/05-validacao-vm-e-qa.md`](docs/05-validacao-vm-e-qa.md) |

> **Outros modelos Filogic** (`W6x -ubootmod`, GL-MT6000 Flint 2, ASUS TUF-AX6000, Redmi AX6000, BPi-R3/R4, OpenWrt One, GL-MT3000) e **qualquer outro target OpenWrt `25.12.7`** (`x86_64`, NanoPi, RPi, Qualcomm) são compiláveis via [`docs/04-build-offline-e-release.md`](docs/04-build-offline-e-release.md) e [`docs/08-portar-outros-dispositivos.md`](docs/08-portar-outros-dispositivos.md).

---

## Certificação de Velocidades e Latência (`25.12.7-ark6`)

| Plataforma / Build | Cenário / Carga | Throughput | Latência (`avg / p95 / max`) | CPU / IRQs / Saúde |
| :--- | :--- | :--- | :--- | :--- |
| **Acer W6x (`MT7986`, `ark6` in-tree)**<br>`32,133,426 B`, `VERMAGIC=f4c7049e...` | Cabo `en11` `16×16` combinado (`800D/690U`, `turbo`, `rps=a`, `300/64/8000`, `16k`, `ark-rainbowd` ON) | **`754,2 / 647,0 Mbps`** | **VO `4,69 / 5,58 / 6,79 ms`** *(repouso `4,97`)*<br>**BE `4,78 / 5,56 / 6,72 ms`** *(repouso `5,34`)* | **`CPU [67,3 / 43,8 / 9,9 / 77,4]%`** · **`arch_timer` C0 `-77,8%`** (`15.028 → 3.344/s`) · **`NET_TX` C0 `-66,0%`** (`9.515 → 3.233/s`) · `0` BTF warn · `0` SPI1 err · `0` `p06_RxPause` |
| **Evolução `ark4 B0` → `ark6` (`W6x`)** | Cabo `16×16` combinado (`B0`: `740/740` → `ark6`: `800/690`) | `740/740 → 754,2/647,0 Mbps` | VO `9,1 / 20,4 / 29,8 → 4,69 / 5,58 / 6,79 ms`<br>BE `9,0 / 20,8 / 26,7 → 4,78 / 5,56 / 6,72 ms` | **`CPU0`: `90,3% → 67,3%`** (`-23,0 pp`) |
| **Acer W6x (`ark5` + `.ko` `701-09/10`, testes web)** | BufferSpeed (`800D/690U`) · LibreQoS (`800D/690U`) · IPv6 `16× curl -6` · Wi-Fi (`ark5` `900D/700U` `rps=a`) | `703,8 / 613,5 Mbps` · `787,1 Mbps` wire IPv6 (`98,4%` de `800M`) | BufferSpeed **`A+` `19/19/19/19 ms` (jitter `0 ms`)** · LibreQoS **`A+ EXCELLENT` `+1/+1 ms` (jitter `0,0 ms`)** · Wi-Fi **`A` (`22 ms`, `+7/+6 ms`, jitter `0,5 ms`)** | `0,0%` perda · `cake_mq` IPv6 `362,8/362,4 Mbps` (`0` bypass, `0` `RxPause`) |
| **Cudy WR3000 v1 (`MT7981B`, `ark6-wr3000-ap`)**<br>`13,107,478 B` (`dual`: `13,631,766 B`), `VERMAGIC=fda26022...` | AP L2 / Satélite (`BTF=n`, `HZ=250`, `PREEMPT_VOLUNTARY=y`, `wed_enable=N`, `dsa_gro=Y`, `rx_dim_max_us=0`) | **`623,2 Mbps` DL** (`4× curl` TLS na CPU 2-core*) · `122,9 Mbps` UL (`2,2s` burst*) | **`0%` perda** · LAN `0,464 / 0,796 / 2,573 ms` · → `73.1` `0,444 / 0,564 / 0,834 ms` · → `1.1.1.1` `4,479 / 4,713 / 4,868 ms` | `/overlay` **`2,4 MB` livres (`10%`, era `696 KB`/`75%`)** · RAM **`110,2 MB` disp.** · `dmesg_errs=0` · `pstore` vazio · `bridger`+`usteerd`+4 APs UP |
| **VM ARM64 (`ark6-vm`, QEMU HVF)**<br>`armsr-vm-btf`, `VERMAGIC=84409f1f...` | `8/8` kmods + `701-08` `skbedit` + `701-09` `iperf3` (`cake_mq 500M` / `cake 500M` / `cake 10M`) | **`477 / 478 / 7,31 Mbps`** | `BE pk 4,15 / 3,56 ms` | `tainted=0`, `CLEAN_DMESG`, `0:4 → BE 4 / VO 0`, `8042:4 → BE 4 / VO 4` |

*(Nota: no WR3000 v1, os testes `curl` foram originados no próprio roteador — TLS roda nos 2 núcleos `MT7981B`, `usr 65,9%` / `sirq 0,6%`, e o UL foi um burst curto de `2,20s`, não sendo teto de encaminhamento L2.)*

*(Histórico completo mantido abaixo: benchmarks `ark2` vs. OpenWrt Stock `25.12.6` com provas públicas.)*

---

## Benchmarks Históricos: Antes (OpenWrt Stock `25.12.6`) vs. Depois (`ARK Kernel 25.12.6-ark2`)

Medições reais feitas no **mesmo link de Fibra PPPoE (`800/690 Mbps`)** no **`Acer Predator Connect W6x`** com [`luci-app-ark-router v2.2.42+`](https://github.com/Despensativo/ark-router), comparando o antes no OpenWrt Stock `25.12.6` contra o depois no `25.12.6-ark2` (todos com links públicos verificáveis):

| Cenário / Cliente | **ANTES — OpenWrt Stock `25.12.6`** | **DEPOIS — ARK Kernel `25.12.6-ark2`** | Ganho Real | Provas Públicas |
| :--- | :--- | :--- | :--- | :--- |
| **PC no Cabo — Waveform** | **Nota `A+`** · DL **`+5 ms`** (`p95 21,8 ms`, **pico `269,4 ms`**, `jitter 7,9 ms`) · UL `+0 ms` (`771,8 / 593,0 Mbps`) | **Nota `A+` (5/5 verde)** · **DL `+0 ms`** (`p95 22,0 ms`, **pico `26,8 ms`**, **`jitter 0,8 ms`**) · **UL `+0 ms`** (`p95 21,3 ms`, **`jitter 1,6 ms`**) · **`701,9 / 656,3 Mbps`** | **DL `+5 → +0 ms`**, pico **`-90%`** (`269 → 26,8 ms`), **jitter `-90%`** (`0,8 ms`), **UL `+63 Mbps`** | [Antes (`32c8df9f`)](https://www.waveform.com/tools/bufferbloat?test-id=32c8df9f-49c9-4207-a29c-82e1a3a30423) → [Depois (`cafac587`)](https://www.waveform.com/tools/bufferbloat?test-id=cafac587-2e92-486c-94e5-facc9bfc0e08) |
| **PC no Cabo — BufferSpeed** *(16 fluxos + carga combinada)* | **Nota `C`** · Aumento sob carga: **`+82 ms`** *(sem controle sob saturação bidirecional)* | **Nota `A+`** · Repouso `20 ms` → **DL `19 ms` (`+0 ms`)** · **UL `19 ms` (`+0 ms`)** · **Combinada `21 ms` (`+1 ms`)** · `693,9 / 633,1 Mbps` · Jitter **`1 ms`** · Perda **`0,0%`** | **`C` → `A+`**, latência sob carga **`+82 ms → +0/+1 ms`** | [Depois (`64b06e0b`)](https://bufferspeed.com/results/64b06e0b-e64a-4790-af93-cafacf85ceb4) |
| **Wi-Fi 5 GHz — iPhone no `W6x` (Waveform)** | **Nota `A`** *(Gaming com alerta ⚠️)* · **DL `+11 ms`** (`p95 71,5 ms`) · UL `+2 ms` (`p95 38,3 ms`) · *CPU batia `98%` sob SQM no Wi-Fi* | **Nota `A+` (5/5 verde, `wed_enable=N`)** · **DL `+0 ms`** (`p95 30,3 ms`, `max 34,9 ms`, **`jitter 1,8 ms`**) · **UL `+3 ms`** (`p95 39,4 ms`) · **`698,8 / 647,4 Mbps`** *(praticamente igual ao cabo!)* | **`A` → `A+` (5/5 verde)**, DL **`+11 → +0 ms`**, **P95 `-41,2 ms`**, **UL `647,4 Mbps`** | [Antes (`bc93cd71`)](https://www.waveform.com/tools/bufferbloat?test-id=bc93cd71-e4e8-4b52-a7c4-0f3f005553eb) → [Depois (`eb039790`)](https://www.waveform.com/tools/bufferbloat?test-id=eb039790-ff15-498d-8d94-4f5307f8922e) |
| **Wi-Fi 5 GHz — Android no `W6x` (Waveform)** | **Nota `A`** *(Gaming com alerta ⚠️)* · **DL `+18 ms`** (`p95 69,5 ms`, picos `156 ms`) · UL `+3 ms` (`735,2 / 403,0 Mbps`) | **Nota `A+`** · **DL `+0 ms`** (`p95 29,2 ms`, **`jitter 1,7 ms`**) · UL `+5 ms` (`mediana 25,3 ms`, `676,3 / 510,3 Mbps`) | **`A` → `A+`**, DL **`+18 → +0 ms`**, **P95 `-40,3 ms`** | [Antes (`ba7ffa5e`)](https://www.waveform.com/tools/bufferbloat?test-id=ba7ffa5e-b293-455f-ae05-6f2a5417702a) → [Depois (`e54a43d9`)](https://www.waveform.com/tools/bufferbloat?test-id=e54a43d9-d522-4c29-8afb-38cfdb889be7) |
| **Wi-Fi 5 GHz (`HE160`) — iPhone no AP `Cudy WR3000 v1` (Waveform)** | `MT7981B` AP com **`wed_enable=Y` (`WED WO RRO`, `0 BND` PPE)**: **UL travado em `12,1 Mbps`**, repouso **`160 ms`** (picos `1.583 ms`, jitter `229 ms`, ⚠️ em Jogos/Chamadas) | **Nota `A+` (5/5 verde)** com **`wed_enable=N` + `bridger` JIT + `AQL 2,5 ms` + `HE160` ch 104**: **`669,0 / 597,5 Mbps`**, **DL `+0 ms`** (`mediana 26,2 ms`, `p95 34,2 ms`), **UL `+0 ms`** (`mediana 25,2 ms`, `max 50,3 ms`), `0` erros checksum *(também `679,0 / 305,1 Mbps` `+2/+2 ms` em `HE80`)* | **Upload `49×` maior** (`12,1 → 597,5 Mbps`), **`+118 Mbps` DL**, **picos `-97%`** (`1.583 → 50,3 ms`), **`+0/+0 ms` (`A+`)** | [Antes `WED=Y` (`3a65378a`)](https://www.waveform.com/tools/bufferbloat?test-id=3a65378a-0caa-4f10-b4a5-dfc39ad92076) → [Depois `WED=N` (`04514cc8`)](https://www.waveform.com/tools/bufferbloat?test-id=04514cc8-135f-4004-8657-31f64c2ec1f4) |
| **CPU & SoftIRQs (`800/720 Mbps` PPPoE)** | `CAKE` single-queue em `ifb4pppoe-wan`: **núcleo em `98%`** (~620–650 Mbps) · `516k` softirqs `NET_RX` (`299k` no Core 3) | **`cake_mq` + SFO pós-`ifb` + `dsa_gro=1` + `rx_dim_max_us=0`**: **`57k`** softirqs no Core 3 (`251k` total) · CPU folgada (`~50–64%` max core simultâneo) | **`-81%` softirqs no Core 3** (`-51%` total), fim do gargalo de 1 núcleo | [`docs/05-validacao-vm-e-qa.md`](docs/05-validacao-vm-e-qa.md) |
| **Estabilidade Wi-Fi & Roaming (`W6x` + `WR3000 v1`)** | `key addition failed` recorrente no log (~4× em 2h sem `PR #23181`) | **`key addition failed = 0`** (>14h contínuas, `requeues = 0`, `dmesg` limpo); `WR3000 v1` AP com `bridger JIT + wed_enable=N + usteer` (`3,43 ms` ping cliente, `2,1 MB` livres) | **Zero falhas 802.11r/WPA3**, roaming limpo entre `W6x` e `WR3000 v1` | [`docs/05-validacao-vm-e-qa.md`](docs/05-validacao-vm-e-qa.md) |

> *Nota técnica (`wed_enable=N`):* em roteadores Filogic com **SQM ativo** (`0` fluxos `BND` na PPE) ou **APs `MT7981B` (`Cudy WR3000`)**, desativar o `WED` (`mt7915e wed_enable=N`) elimina o bate-volta do microcontrolador `WED WO RRO` no RX Wi-Fi — elevando o Upload Wi-Fi no `W6x` de `560,7` para **`647,4 Mbps`** e no `WR3000` de `12,1` para **`597,5 Mbps` (`HE160`)** com **`+0/+0 ms` (`A+`)**.

---

## O Problema Real (e Por que Este Kernel Existe)

Se você tem internet de **500 Mbps a 2 Gbps+** (especialmente em **Fibra PPPoE + VLAN**, mas também em **IPoE/DHCP** ou **DOCSIS**), provavelmente já esbarrou no mesmo dilema:

- **Sem SQM (ou com Hardware Offload/PPE ligado):** você bate a velocidade máxima do plano, mas a fila FIFO do provedor transborda. Basta um download na Steam, backup de celular ou streaming 4K para o ping disparar de `5 ms` para `+80–200 ms`, causando perda de registro de tiro em **jogos competitivos**, *dropped frames* em **lives**, congelamento em **videochamadas/VoIP** e travamentos no Wi-Fi da família.
- **Com SQM CAKE no OpenWrt Stock:** o shaper tradicional (`cake` single-queue em `ifb4*`) usa **uma única trava de fila (`qdisc_lock`)**, enquanto o **PPPoE (`EtherType 0x8864`)** colapsa o RSS de hardware em **1 único núcleo de CPU**. Em roteadores quad-core ARM (como Acer W6x e GL-MT6000 Flint 2), a CPU satura em ~500–650 Mbps — e quando a CPU bate 98%, **o próprio roteador vira a fonte de bufferbloat**.

> **Quer entender a fundo por que os provedores ainda usam PPPoE, por que outros protocolos (IPoE, DOCSIS, WireGuard, Wi-Fi) também sofrem com filas e como funciona a física desse gargalo?** Leia o estudo técnico completo: **[`docs/09-estudo-pppoe-filas-e-bufferbloat.md`](docs/09-estudo-pppoe-filas-e-bufferbloat.md)**.

---

## A Solução ARK (`25.12.7-ark6`): Fila Disciplinada em Multi-Core + Offload Pós-SQM

<p align="center">
  <img src="docs/assets/ark-kernel-datapath.jpg" alt="Comparativo PPPoE + SQM Datapath: OpenWrt Stock vs ARK Kernel" width="100%">
</p>

Em vez de forkar o OpenWrt inteiro, o **ARK Router Kernel** aplica **29 patches cirúrgicos** (**19 universais** para qualquer arquitetura OpenWrt `25.12.7` + **10 exclusivos MediaTek Filogic**, **0 fuzz / 0 rejects**) sobre o código oficial pinado (`SHA 9b2171e9`, Linux `6.12.122`), mantendo **100% do userspace oficial** (`LuCI`, `firewall4`, `sqm-scripts`, `dnsmasq`, `hostapd`) intocado:

1. **`cake_mq` multi-núcleo + `ark6` (`701-03..10`):** quebra a trava única do `qdisc`, corrige override de tin em filhos `cake_mq` (`701-08`), adiciona **`q->timer_slack` cacheado** nos sites de shaper wait (`701-09`: **`-77,8%` `arch_timer` CPU0** no `ark6` W6x) e troca o RNG global de dithering por **`prandom` por tin** (`701-10`).
2. **Software Flow Offloading (SFO) Pós-`ifb` (`999-714..717`, `703-01/02`):** 100% do download passa **primeiro** pelo shaper (mantendo AQM, Fair Queuing e controle de latência) e **só depois** entra no fast-path do `flowtable` (**99,78% de offload após o CAKE, 0% de bypass**).
3. **`HZ=250` + `PREEMPT_VOLUNTARY=y` + `spi-mt65xx` fix (`995-06`) + Filogic (`990-11..14,19`, `999-9915`):** reduz o piso ARM de `netdev_budget_usecs` de `20000` para `8000 µs`, elimina a corrida pós-timeout SPI1 (`mtk_spi_interrupt_thread+0x6c`), refresca `990-14` com `0 fuzz` (`rx_dim_max_us=0`) e entrega **`dsa_gro=1`** (**-81% `NET_RX` no Core 3**).
4. **Fix 802.11r/WPA3 (`PR #23181`) + Integração *Fail-Closed* (`/sys/kernel/ark_caps`, `ark_rev=6`):** todos os recursos nascem desligados no boot e podem ser ligados/pausados ao vivo (**A/B `auto` ↔ `off`** sem reiniciar).

---

## Qual Solução Escolher para o Seu Cenário?

| Seu Cenário | Melhor Escolha | Benefício Principal |
| :--- | :--- | :--- |
| **Internet até ~450–500 Mbps** (Fibra, Cabo DOCSIS, Starlink) | **OpenWrt Stock + `luci-app-ark-router v2.2.42` (CAKE)** | Latência A+ no cabo e Wi-Fi sem precisar trocar de kernel. |
| **Fibra PPPoE ou IPoE de 500M a 2 Gbps+ (Jogos + Wi-Fi + Família)** | **ARK Router Kernel (`25.12.6-ark2`) + `CAKE (cake_mq)` + SFO pós-`ifb`** *(recomendado)* | Menor uso de CPU, isolamento justo por dispositivo (`dual-dsthost`/`dual-srchost`), latência A+ sob carga. |
| **Carga Bidirecional Extrema + Prioridade Estrita por Classe/Porta Gaming** | **ARK Router Kernel (`25.12.6-ark2`) + `ARK HFSC + fq_codel` + SFO pós-`ifb`** | `fq_codel` também acelera no `ark2` (SFO pós-`ifb`, `direct_xmit=1`, `dsa_gro=1`); maior throughput simultâneo (`698/568 Mbps` a `64%` max core em `800/690`). |
| **Roteador Secundário / AP Satélite (16 MB Flash)** | **OpenWrt Stock + `luci-app-ark-router-ap v2.2.42`** | Não precisa de kernel customizado; ganha `tx_burst=0`, `cwmin=31`, `MU-EDCA 8 ms` e `AQL` com `/overlay` leve. |
| **Outro Dispositivo (`x86_64`, NanoPi, RPi, Qualcomm, W6x `-ubootmod`)** | **Compilar com `generic-only` (16 patches) ou `target-filogic` (26 patches)** | Veja [`docs/08-portar-outros-dispositivos.md`](docs/08-portar-outros-dispositivos.md) ou entregue [`AGENTS.md`](AGENTS.md) à sua IA. |

---

## 1. Antes de Baixar ou Instalar: Pré-Check Anti-Brick (Somente Leitura)

Rode direto no SSH do seu roteador OpenWrt (**não altera nenhum arquivo**):

```sh
wget -qO- https://despensativo.github.io/ark-router-kernel/check.sh | sh
```

O script verifica automaticamente:
- **`board_name` exato** (`ubus call system board`) com **bloqueio anti-brick** caso você tente misturar layouts **`-stock` vs. `-ubootmod`**;
- **Versão do OpenWrt, TLS e espaço livre** em `/tmp` e `/overlay`;
- **Auditoria de 100% dos seus `kmod-*` instalados** contra o feed assinado (`kmods-list.txt`), avisando na hora se algum exige recompilação;
- **Validação do `.bin` baixado (`SHA-256` oficial + `sysupgrade -T`)** antes de gravar:
  ```sh
  wget -qO /tmp/ark-check.sh https://despensativo.github.io/ark-router-kernel/check.sh
  sh /tmp/ark-check.sh /tmp/<arquivo-sysupgrade.bin>
  ```

> **Regra Anti-Brick:** Exige OpenWrt já instalado (`sysupgrade.bin`, nunca instalar direto pela tela OEM da fabricante). **NUNCA** use `sysupgrade -F`. Faça backup (`sysupgrade -b`) e tenha a imagem Stock oficial do OpenWrt `25.12.6` salva no PC para rollback em < 2 minutos.

---

## 2. Imagens Validadas, Feed Nativo de `kmods` e Recompilação

Publicamos em Releases **apenas binários validados em hardware real**:

| Dispositivo / Arquitetura | Status | Patches | Onde Obter |
| :--- | :--- | :--- | :--- |
| **Acer Predator Connect W6x (`acer,predator-w6x-stock`)** | **Validado em Hardware Real** (`v25.12.7-ark6-w6x-complete`, `BTF=y`, `einat v0.2.0`) | 29 patches (`19` genéricos + `10` Filogic, `0 fuzz`) | [Release `v25.12.7-ark6-w6x-complete`](https://github.com/Despensativo/ark-router-kernel/releases/tag/v25.12.7-ark6-w6x-complete) |
| **Cudy WR3000 v1 (`cudy,wr3000-v1`, 16 MB SPI-NOR)** | **Validado em Hardware Real** (`v25.12.7-ark6-wr3000-ap`, `BTF=n`, `2,4 MB` livres `/overlay`, `0%` perda, `dmesg_errs=0`) | 29 patches (`19` genéricos + `10` Filogic, `0 fuzz`) | [Release `v25.12.7-ark6-wr3000`](https://github.com/Despensativo/ark-router-kernel/releases/tag/v25.12.7-ark6-wr3000) · [AP](https://github.com/Despensativo/ark-router-kernel/releases/tag/v25.12.7-ark6-wr3000-ap) |
| **QEMU ARM64 (`armsr/armv8`)** | **Validado em VM** (`tainted=0`, `CLEAN_DMESG`, `701-08/09` OK) | 19 patches universais (`generic-only`, `0 fuzz`) | [`docs/05-validacao-vm-e-qa.md`](docs/05-validacao-vm-e-qa.md) |
| **Outros Filogic** (`W6x -ubootmod`, Flint 2, TUF-AX6000, Cudy WR3000) | Compilável via receita (`pilot` / `ImageBuilder`) | 29 patches (`target-filogic`) | [`docs/04-build-offline-e-release.md`](docs/04-build-offline-e-release.md) |
| **Qualquer outro target OpenWrt `25.12.7`** (`x86_64`, NanoPi, RPi, Qualcomm, MT7621/MT7622) | **Suportado via recompilação `generic-only`** | 19 patches universais | [`docs/08-portar-outros-dispositivos.md`](docs/08-portar-outros-dispositivos.md) |

### Como Funciona o `apk update` / `apk add kmod-*` Nativo
- **Userspace:** 100% nativo do CDN oficial `downloads.openwrt.org/releases/25.12.6/` (`9.860` pacotes testados ao vivo com 0 erros).
- **`kmods` assinados:** servidos nativamente via **GitHub Pages** (`https://despensativo.github.io/ark-router-kernel/`) e validados pela chave ECDSA `/etc/apk/keys/ark-kernel.pem` já embutida na ROM.
- **Precisa de um `kmod-*` fora do feed?** Como o kernel Linux exige `vermagic` idêntico, recompile a partir deste repositório mantendo o mesmo [`upstream.env`](upstream.env) e fila de patches — passo a passo completo em [`docs/08-portar-outros-dispositivos.md`](docs/08-portar-outros-dispositivos.md).

---

## 3. Documentação Completa & Pronta para IA ([Índice Mestre](docs/INDEX.md))

| Documento | Conteúdo |
| :--- | :--- |
| **[`AGENTS.md`](AGENTS.md)** | **Especificação legível por IA** (Antigravity, Claude Code, Codex, Cursor, Gemini CLI): invariantes, árvore de decisão por arquitetura, `arch_pkg`, regras anti-brick e gates de verificação para replicar o kernel em qualquer modelo. |
| **[01 — Arquitetura](docs/01-arquitetura.md)** | Modelo *Thin Builder*, separação Stock vs. ARK Turbo Kernel, `/sys/kernel/ark_caps`, feed híbrido ECDSA no GitHub Pages e exclusões deliberadas. |
| **[02 — Patches Cirúrgicos](docs/02-patches-cirurgicos.md)** | Catálogo completo dos **29 patches** (`19` universais + `10` Filogic, `0 fuzz`), diagrama do fluxo SFO pós-`ifb` e critérios de aposentadoria. |
| **[03 — Hardware e Modelos](docs/03-hardware-e-modelos.md)** | Matriz de modelos Filogic, Tiers (`0`, `1A`, `1B`, Lab 16 MB, Hard Skip APs), `diffconfigs` e orçamento de Flash. |
| **[04 — Build Offline e Release](docs/04-build-offline-e-release.md)** | Compilação 100% offline (macOS Apple Silicon Colima/Docker ou Linux nativo), chaves ECDSA, `ImageBuilder` (~60 s) e publicação via `--sync-gh-pages` (0 min de Actions). |
| **[05 — Validação em VM e QA](docs/05-validacao-vm-e-qa.md)** | Provas em QEMU ARM64 HVF, benchmarks A/B reais no W6x (`dsa_gro=1` + `rx_dim_max_us=0`) e gate `unsquashfs4`. |
| **[06 — Flash, Backup e Rollback](docs/06-flash-backup-e-rollback.md)** | Runbook completo: `check.sh`, backup MTD/EEPROM/configs, `sysupgrade -v`, checklist pós-boot e rollback ao Stock (< 2 min). |
| **[07 — Registro de Decisões (ADR)](docs/07-registro-de-decisoes.md)** | Problemas reais pegos antes do hardware físico (`umask 077`, `apk-tools 3.0`, `GetABISuffix`, `zstd --long=26`, `llvm-bpf`, `rx_dim_max_us=0`). |
| **[08 — Portar para Outros Dispositivos & `kmods`](docs/08-portar-outros-dispositivos.md)** | Guia prático para compilar `generic-only` em `x86_64`, NanoPi, RPi, Qualcomm ou W6x `-ubootmod` e adicionar `kmods` ausentes no mesmo `vermagic`. |
| **[09 — Estudo Profundo: PPPoE, Filas & Bufferbloat](docs/09-estudo-pppoe-filas-e-bufferbloat.md)** | Por que provedores ainda usam PPPoE, física do colapso de RSS `0x8864`, impacto em IPoE/DOCSIS/VPN/Wi-Fi, setores afetados e escolha da fila ideal. |

---

## 4. Quickstart 100% Offline (Zero Custo / Zero GitHub Actions)

```sh
# 1. Gerar chave ECDSA prime256v1 (1 única vez; NUNCA commitar private-key.pem)
sh scripts/setup-signing-key.sh

# 2. Compilar offline (macOS Apple Silicon via Colima/Docker ou Linux nativo)
sh scripts/build-core-local.sh w6x-complete   # Espelho validado do Acer W6x stock (~113 kmods)
# ou: sh scripts/build-core-local.sh pilot    # Build unificado Filogic com TODOS os ~1.106 kmods

# 3. Montar qualquer outro perfil Filogic em ~60 s (sem recompilar kernel)
sh scripts/build-model-local.sh out/<tag>/release/ark-imagebuilder-*.tar.zst <profile> router-full

# 4. Publicar feed nativo no GitHub Pages + Release (0 min de Actions)
sh scripts/publish-local-release.sh <tag> --sync-gh-pages
```
