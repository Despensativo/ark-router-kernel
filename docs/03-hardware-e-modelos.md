# 03 — Matriz de Hardware, Perfis e Presets

Uma única compilação do target unificado **`mediatek/filogic`** (`configs/filogic.diffconfig`) gera o mesmo kernel `6.12.122`, o mesmo `vermagic`, o mesmo feed assinado de `~1.106` `kmods` e o mesmo `ImageBuilder` — cobrindo **todos os 182 perfis Filogic** do OpenWrt `25.12.7` (`MT7981B`, `MT7986A/B`, `MT7987A`, `MT7988A`). Placas `16 MB SPI-NOR` usam `configs/filogic-16mb.diffconfig` / `configs/wr3000-v1.diffconfig` (`BTF=n`).

---

## 1. Tiers de Hardware (`mediatek/filogic`)

| Tier | Modelos & SoC | Papel Recomendado | Ganho Real com ARK Kernel |
| :--- | :--- | :--- | :--- |
| **Tier 0 — Pilotos** | **Acer Predator Connect W6x** (`acer_predator-w6x-stock` / `-ubootmod`, `MT7986AV`, 4 cores, 256 MB NAND), **GL.iNet GL-MT6000 Flint 2** (`glinet_gl-mt6000`, `MT7986A`, 8 GB eMMC) | Roteador Principal (Fibra PPPoE / DOCSIS / IPoE 500M–2.5G) | `cake_mq` em `ifb4*` + SFO pós-`ifb` + DMA RX `990-12/13` + 4 filas TX `999-9915`: alivia drasticamente CPU1/CPU3 no SQM, mirando A+ de bufferbloat em 750M–1G+ no Wi-Fi/cabo *(ressalva física no W6x: CPU2 da IRQ `mt7915e` sem WED continua sendo o teto seguinte em ~850–1000 Mbps Wi-Fi)*. |
| **Tier 1A — Carona Gratuita (Quad-Core / NAND ≥ 128 MB)** | `ASUS TUF-AX6000`, `TUF-AX4200`, `RT-AX59U` (`MT7986AV`), `Xiaomi Redmi AX6000`, `Banana Pi BPi-R3` / `BPi-R3 Mini` / `BPi-R4`, `Zyxel EX5601-T0`, `Mercusys MR90X v1` | Roteador Principal | Mesmo ganho estrutural de `cake_mq` + SFO pós-`ifb` + `mtk_eth_soc`, gerado em ~60 s via `ImageBuilder` a partir do mesmo build. |
| **Tier 1B — Dual-Core `MT7981B` com NAND ≥ 128 MB** | `GL.iNet GL-MT3000`, `OpenWrt One`, `Cudy TR3000` / `WR3000H` / `WR3000S`, `Xiaomi AX3000T` | Roteador Principal (links 300M–850M) | Salto típico de teto SQM de ~250–450 Mbps para ~550–850 Mbps graças a `cake_mq` 2 filas + SFO pós-`ifb` + `990-12/13`. |
| **Homologado 16 MB SPI-NOR (Dual-Role AP & Gateway)** | **Cudy WR3000 v1** (`cudy,wr3000-v1`, `MT7981BA` 2× 1.3 GHz, 256 MB RAM, 16 MB SPI-NOR) | AP Satélite (`bridger` eBPF JIT + `wed_enable=N` + `usteer`) ou Roteador Principal (`wr3000-v1-dual`) | **Validado ao vivo (`25.12.7-ark6-wr3000-ap`**, `13.107.478 B`, **`2,4 MB` livres `/overlay` / `10%`**, `110,2 MB` RAM disp., `dmesg_errs=0`, `0%` perda, `623,2 Mbps` `curl` TLS DL / `122,9 Mbps` burst UL; build dual `ark6-wr3000`: `13.631.766 B`, `90` kmods, `BTF=n`, `HZ=250`, `PREEMPT_VOLUNTARY=y`). *(Histórico `ark2`: `669,0 / 597,5 Mbps` `+0/+0 ms` `A+` em `HE160`, prova `04514cc8`.)* |
| **HARD SKIP — APs Legados / Sem Plano de Gateway** | APs dedicados sem plano de virar Gateway Principal ou com `< 16 MB` Flash | **Manter no OpenWrt Stock `25.12.6`** | **0% de ganho em L2 puro** quando não há plano de uso como roteador principal. |
| **Futuro (OpenWrt `26.x`)** | `qualcommbe/ipq53xx` (ex.: Acer T7 / Flint 3) | Aguardar suporte estável | Alvo inexistente (HTTP 404) na árvore estável `25.12.6`. |

---

## 2. Configs de Compilação (`configs/`)

| Arquivo | Finalidade | `ALL_KMODS` | `ImageBuilder` | Tempo Médio (Apple Silicon 8 CPUs, `ccache` quente) |
| :--- | :--- | :---: | :---: | :--- |
| [`configs/w6x-test.diffconfig`](../configs/w6x-test.diffconfig) | Validação rápida focada no **Acer W6x** (`w6x` e `w6x-complete`): compila apenas o perfil `acer_predator-w6x-stock` + `113` kmods necessários (inclui SQM, Netfilter, WireGuard, Jool NAT64, USB3, exFAT/ext4/NTFS3/ksmbd, LEDs WS2812B, `mt7915e`). | Não | Sim (~100 MB) | **~3–6 min** |
| [`configs/filogic.diffconfig`](../configs/filogic.diffconfig) | Build unificada de **Release** para **todos os 182 perfis `mediatek/filogic`** (`pilot` e `flagship`): todos os `~1.106` `kmods` assinados + `91` pacotes de target + `87` U-Boot + `43` ATF. | Sim | Sim | **~15–25 min** (warm) / **~40–50 min** (cold) |
| [`configs/filogic-16mb.diffconfig`](../configs/filogic-16mb.diffconfig) | Build unificada **`BTF=n`** para perfis `16 MB SPI-NOR` (`filogic-16mb`, `HZ=250`, `PREEMPT_VOLUNTARY=y`). | Sim | Sim | **~15–25 min** (warm) |
| [`configs/wr3000-v1.diffconfig`](../configs/wr3000-v1.diffconfig) | Build rápido single-profile `cudy_wr3000-v1` (`BTF=n`, `90` kmods, `HZ=250`, `PREEMPT_VOLUNTARY=y`). | Não | Sim (~93 MB) | **~10–12 min** (warm) |
| [`configs/armsr-vm-test.diffconfig`](../configs/armsr-vm-test.diffconfig) | Kernel e rootfs `ext4` de **VM QEMU ARM64 (`armsr/armv8`)** com os `19` patches genéricos + `iperf3`, `conntrack`, `tc-full`, `luci` e `sqm-scripts` para QA automatizado antes do hardware físico. | Não | Não | **~3–6 min** (warm) |

---

## 3. Presets de Pacotes (`presets/`)

| Preset | Arquivo | Perfil de Uso | Pacotes Principais |
| :--- | :--- | :--- | :--- |
| **`router-full`** | [`presets/router-full.pkgs`](../presets/router-full.pkgs) | Roteadores principais com ≥ 128 MB NAND/eMMC (genérico) | `luci`, `luci-ssl`, `sqm-scripts`, `kmod-sched-cake`, `kmod-ifb`, `kmod-sched-ctinfo`, `kmod-nft-offload`, `kmod-tcp-bbr`, `kmod-zram`, `kmod-tun`, `kmod-wireguard`, `https-dns-proxy`, `mwan3`, `irqbalance`, `miniupnpd-nftables`, `nlbwmon`, `ethtool`, `tc-full`, `ip-full` + `luci-app-ark-router-full`. |
| **`w6x-73-1-complete`** | [`presets/w6x-73-1-complete.pkgs`](../presets/w6x-73-1-complete.pkgs) | Espelho completo de produção para o **Acer W6x** (`307` pacotes, 100% paridade com o ambiente real) | Tudo do `router-full` + **`wpad-mbedtls`** (removendo `wpad-basic-mbedtls`), `adguardhome`, `usteer`, `ksmbd-server`, `aria2`/`ariang`, `jool-tools-netfilter` + `kmod-jool-netfilter`, `wireguard-tools`, `block-mount`, `e2fsprogs`, `openssh-sftp-server`, `htop`, `tcpdump-mini`, `msmtp`, `etherwake`, `qrencode`, `ucode-mod-socket`, `owut`, `luci-app-*`, traduções `pt-br` e todos os 6 `kmods` USB/FS (`exfat`, `ext4`, `ntfs3`, `ksmbd`, `usb-storage`, `usb-storage-uas`). |
| **`router-lite-16mb`** | [`presets/router-lite-16mb.pkgs`](../presets/router-lite-16mb.pkgs) | Placas 16 MB SPI NOR em modo roteador principal | `luci`, `ca-bundle`, `curl`, `sqm-scripts`, `kmod-sched-cake`, `kmod-ifb`, `kmod-sched-ctinfo`, `kmod-nft-offload`, `https-dns-proxy`, `ethtool` + `luci-app-ark-router` (lite, já trazendo `tc-full` sem duplicar `tc-tiny`). |
| **Catálogo Flagship** | [`presets/flagship-models.json`](../presets/flagship-models.json) | 10 modelos carro-chefe para o modo `flagship` | W6x (`stock` e `ubootmod`), Flint 2, TUF-AX6000, Redmi AX6000, BPi-R3, GL-MT3000, OpenWrt One, Cudy WR3000H e Cudy WR3000 v1 (lab 16 MB). |

---

## 4. Orçamento de Flash Verificado — `Acer Predator W6x` (`w6x-complete`)

- **Partição UBI (`mtd7`):** `100.0 MiB` brutos (`~96.8 MiB` úteis no `ubi0`).
- **Imagem `ark6` `w6x-complete` gerada (`308` pacotes, `BTF=y` + `einat v0.2.0`):** **`32.133.426 B`** (`30,6 MiB`), deixando `~51 MB` livres no `/overlay` em uso no W6x. *(Histórico `ark2` sem `einat`/`BTF`: `28,63 MiB`, `307` pacotes.)*
