# 05 — Validação em VM (QEMU ARM64 HVF) e Evidências de QA

Antes de gravar qualquer imagem em roteador físico, todos os patches genéricos de kernel (`6.12.112`), a pilha de rede (`cake_mq` + SFO pós-`ifb` + `fw4`), o **LuCI nativo do OpenWrt** e a interface + módulo **SQM do ARK Router `v2.2.41`** são validados ao vivo em máquina virtual ARM64 (`armsr/armv8`) acelerada por hardware (`-accel hvf`) no Apple Silicon.

---

## 1. Escopo da VM vs. Hardware Físico

| Camada | Validada Ao Vivo na VM `armsr/armv8`? | Validada no Hardware Físico (`W6x`)? |
| :--- | :---: | :---: |
| Boot `Linux 6.12.112` + `procd`/`ubusd`/`rpcd`/`uhttpd` | **Sim** (QEMU HVF) | Sim (pós-sysupgrade) |
| `/sys/kernel/ark_caps` (`999-999`) | **Sim** (inclusive isolamento `#ifdef CONFIG_NET_MEDIATEK_SOC`) | Sim |
| `701-03` (`cake_mq` 4 filas em `ifb0`) | **Sim** (tráfego real `iperf3`) | Sim |
| `999-714..717` (SFO pós-`ifb`, `sqm_compat`, `nf_ingress`, `direct_xmit`, `VLAN`, `NAT/diffserv4`) | **Sim** (TCP + UDP + NAT + VLAN + toggle ao vivo) | Sim |
| `625-v7.4-pppoe` (`synchronize_net`) & `001-sysupgrade` | **Sim** (`modprobe` + ELF + arquivo em ROM) | Sim |
| LuCI nativo do OpenWrt + ARK Router `v2.2.41` UI + SQM + `ark-doctor` + A/B `auto` <-> `off` | **Sim** (Chrome Playwright + RPCs reais) | Sim |
| Driver MediaTek `mtk_eth_soc.c` (`990-11/12/13`, `999-9915`) e Wi-Fi `mt7915e` | Compilado com `-Werror` + ELF `nm` (QEMU não emula silício `MT7986A`) | **Validação primária no W6x** |

---

## 2. Como Reproduzir o Build e Boot da VM Localmente

```sh
# 1. Compilar kernel + rootfs ext4 armsr/armv8 com os 8 patches genéricos
#    usando configs/armsr-vm-test.diffconfig dentro do container ark-kernel-builder:24.04

# 2. Dar boot com aceleração Apple Silicon HVF (sempre sobre uma cópia temporária do ext4!)
cp out/25.12.6-ark1-vm/openwrt-armsr-armv8-generic-ext4-rootfs.img /tmp/vm-rootfs.img
/opt/homebrew/bin/qemu-system-aarch64 \
  -M virt,highmem=on,gic-version=3 \
  -accel hvf -cpu host -smp 4 -m 1024 -nographic \
  -kernel out/25.12.6-ark1-vm/openwrt-armsr-armv8-generic-kernel.bin \
  -append "root=/dev/vda rw rootwait console=ttyAMA0,115200" \
  -drive file=/tmp/vm-rootfs.img,if=virtio,format=raw \
  -device virtio-rng-pci \
  -netdev user,id=net0,hostfwd=tcp:127.0.0.1:22231-:22,hostfwd=tcp:127.0.0.1:18082-:80 \
  -device virtio-net-pci,netdev=net0
```

> **Dica de serial PL011:** a UART emulada PL011 do QEMU possui FIFO RX de 16 bytes. Para automação via console serial, envie escritas pausadas (blocos de 8 bytes) ou execute a suíte via SSH na porta `22231`.

---

## 3. Evidências Reais Coletadas na Rodada de Validação (`2026-12-16`)

### A. Kernel & Datapath sob Tráfego Real (`iperf3` + `conntrack` + `tc -s qdisc`)
Topologia roteada em namespaces dentro da VM: `ns_wan` <-> `veth_wan` (`tc ingress -> ifb0` `cake_mq` 4 filas + `nft flowtable`, `ct bytes > 65536`) <-> `veth_lan` <-> `ns_lan`.

| Teste Executado | Resultado Medido | Veredito |
| :--- | :--- | :---: |
| **Boot & `dmesg`** | `Linux OpenWrt 6.12.112 #0 SMP aarch64`, `tainted=0`, **0** `BUG/Oops/Call Trace/panic/RCU stall/WARNING/Unknown symbol` | **PASS** |
| **`/sys/kernel/ark_caps`** | `-r--r--r--` (`0444`), `cake_mq_701_03=1`, `sfo_post_ifb=1`, `sfo_bridger_999_714=1`, `pppoe_rcu=1`, `profile=ark-25.12`; `mtk_wan_tx_mq` ausente em `armsr` | **PASS** |
| **`modprobe` + Default-OFF** | 7 módulos carregados (`nf_flow_table`, `nft_flow_offload`, `ifb`, `sch_cake`, `pppoe`, `veth`, `wireguard`), exit `0`; `sqm_compat=N`, `ifb.nf_ingress=N`, `ifb.direct_xmit=N` | **PASS** |
| **Baseline `cake_mq` (SFO OFF)** | `iperf3 -t 3 -P 4`: `487/478 Mbps`; `ifb0` moldou `187,5 MB` (`123.921` pkts) em 3 filas ativas (`av_delay 2.71–2.74 ms`) | **PASS** |
| **SFO Pós-`ifb` TCP (`999-714..716`)** | `iperf3 -t 4 -P 4`: `4/4 [OFFLOAD]` no `conntrack`; `485/478 Mbps`; `ifb0 cake_mq` moldou **`238 MiB`** (`av_delay 2.69–2.75 ms`, **0% bypass após 64 KB**) | **PASS** |
| **Prova A/B de Fast-Path (`999-716`)** | Mesmos `178 MiB` em `ifb0`: com `ifb.nf_ingress=0`, `dl_slowpath = 123.979 pkts (185,9 MB)`; com `ifb.nf_ingress=1`, `dl_slowpath = 280 pkts (380,6 KB)` -> **`99,78%` de offload pós-`ifb0`** | **PASS** |
| **NAT Masquerade + `diffserv4` (`999-715`)** | `366 MiB` DL+UL (`4/4 [OFFLOAD]`), `nf_flow_skb_set_ct()` ativo (`use=27..33`), zero leak após encerrar (`conntrack -C=6`) | **PASS** |
| **UDP `100 Mbps`** | `[OFFLOAD]` ativo, `35,8 MiB`, `100 Mbps`, jitter **`0,001 ms`**, perda **`0/25.898 (0%)`**, `dl_slowpath = 60 pkts` (`99,77%` offload pós-IFB) | **PASS** |
| **VLAN (`DEV_PATH_VLAN`, `999-714`)** | `veth_wan.100 -> ifb0`, `4/4 [OFFLOAD]`, `178 MiB` moldados sem bypass na interface inferior (`vlan_dl_slowpath = 273 pkts`) | **PASS** |
| **Toggle OFF no meio do tráfego + `999-717`** | Alternou `sqm_compat=0`, `ifb.nf_ingress=0` e `direct_xmit=1 -> 0` durante transferências TCP `4/4 [OFFLOAD]`: **0 quedas, 0 erros no `dmesg`**, `fw4 check`/`reload` OK | **PASS** |

### B. LuCI Nativo + ARK Router `v2.2.41` + Módulo SQM (Chrome Playwright + RPCs)

| Verificação | Evidência | Veredito |
| :--- | :--- | :---: |
| **LuCI Nativo do OpenWrt** | `/cgi-bin/luci/`, `overview`, `network`, `firewall`, `sqm`: todos **HTTP 200**, **0** erros HTTP/JS/console/ucode/Lua | **PASS** |
| **Interface ARK Router `v2.2.41`** | `/admin/equipe-dashboard`, `/admin/status/ark-telemetry`, modal `Configure SQM`, `overview.js`, `cascade.css`, `ark-theme.js`: todos **HTTP 200**, **0** erros | **PASS** |
| **Auditoria RPC (`system-hardware-sqm-audit`)** | Retornou `"ark_kernel_custom":true`, `"ark_kernel_accel":"auto"`, `"ark_kernel_sfo_post_ifb":true`, `"ark_kernel_cake_mq_safe":true`, `"ark_kernel_profile":"ark-25.12"` | **PASS** |
| **SQM + `ark-hardware-tune` + Toggle A/B** | `auto` (1000M/620M): promoveu `ifb4*` para 4 filas `cake_mq`, ligou `sqm_compat=Y` + `ifb.nf_ingress=Y` + `table inet ark_hybrid_ft` (`nft -c -f` & `fw4 reload` OK). `off`: reverteu para `N/N`, removeu `ark_hybrid_ft`, voltou `ifb4*` para 1 fila `cake`, SQM seguiu ativo. Volta para `auto`: restaurou tudo limpo. | **PASS** |
| **`/usr/sbin/ark-doctor --json`** | `RC=0`, **`errors=0`**, `Kernel ARK (SFO pos-IFB) = OK` em `auto` e `Stock Compatibility Mode = OK` em `off`; `dmesg` e `logread` sem erros | **PASS** |

### C. Auditoria do Artefato Final `25.12.6-ark2-w6x-complete` (`commit ee25c93` / Release `v25.12.6-ark2-w6x-complete`)
- **Imagem:** `openwrt-mediatek-filogic-acer_predator-w6x-stock-squashfs-sysupgrade.bin` (`30.013.746 B` / **`28,62 MiB`**, `SHA-256: a0530af68f125173553a6bae5f620d3bbc7bd75573ad0488ad3eba617c175c71`, `SHA256SUMS` `3/3 OK`).
- **Kernel & `vermagic`:** `6.12.112` (`25.12.6-ark2`, **26 patches**: 16 genéricos + 10 Filogic + `-mtune=cortex-a53`) / `ea5240d9397812a78e04b13eedaab321` (`113` kmods + `28` target pkgs assinados por ECDSA no GitHub Pages `https://despensativo.github.io/ark-router-kernel/`).
- **UI embutida & feed nativo:** `luci-app-ark-router-full v2.2.42`, `distfeeds.list` apontando para o GitHub Pages + CDN oficial `25.12.6` (**`apk update` validado ao vivo com `9.860` pacotes e 0 avisos**).
- **Trava `unsquashfs4` (`190` diretórios):** **0** diretórios de sistema `0700` (apenas `/etc/ssl/private` legítimo), **0** permissões restritas em `/www`, `/usr/share/{luci,rpcd,ucode}` ou `/sbin`, **0** `private-key.pem` vazada.
- **Paridade de pacotes:** **`200/200` (100,0%)** do `/etc/apk/world` do W6x de produção (`307` pacotes no manifest).

---

## 4. Validação Ao Vivo em Hardware Físico (`Acer Predator Connect W6x` — `25.12.6-ark2`)

Após aprovação na VM ARM64 (`ark_rev=2`, zero vazamento de `mtk_*`, `701-04..07`, `703-01/02` CLOSING + FIN/RST, `direct_xmit=1`, `tc qdisc change` sob carga, `tainted=0`), o build `25.12.6-ark2-w6x-complete` foi instalado via `sysupgrade -v` em produção no W6x (Fibra PPPoE `800/690 Mbps`):

| Teste em Hardware Real (Acer W6x `192.168.73.1`) | Resultado Medido | Veredito |
| :--- | :--- | :---: |
| **Estabilidade & Soak (> 12h44m sob uso real)** | `dmesg` 100% limpo, `tainted=0`, `requeues=0`, **`key addition failed = 0`** (caiu de 4 em 2h no `ark1` graças ao `PR #23181`), `ark-doctor` **0 erros / 0 alertas** | **PASS** |
| **Matriz A/B Filogic (`800/720 Mbps` PPPoE): `dsa_gro` × `rx_dim_max_us`** | Vencedor claro: **`dsa_gro=1` + `rx_dim_max_us=0`**: reduziu **`-81%` das softirqs `NET_RX` no Core 3** (`299k -> 57k`) e **`-51%` no total** (`516k -> 251k`), CPU `90%` seq / `153,7%` sim (contra `194,3%` com `rx_dim_max_us=40 µs`) | **PASS** |
| **Waveform Bufferbloat no Wi-Fi 5 GHz (iPhone & Android + `v2.2.42`)** | **iPhone:** nota **A+**, **5/5 selos verdes** (*Low Latency Gaming* verde!), `663,9 / 560,7 Mbps`, **`+0 ms` DL** (`p95 30,3 ms`, queda de `-10,8 ms`), `+4 ms` UL. **Android:** nota **A+**, `676,3 / 510,3 Mbps`, **`+0 ms` DL** (`p95 29,2 ms`, queda de `-11,9 ms`, `jitter 1,7 ms`) | **PASS** |
| **Benchmark A/B de Filas no `ark2` (`800/690 Mbps` PPPoE)** | **`CAKE (cake_mq)`**: menor CPU (`168,3%`) e menor ping sequencial (`4,85 / 7,10 ms`). **`ARK HFSC + fq_codel`**: também acelera totalmente no `ark2` (SFO pós-`ifb` + `direct_xmit=1` + `dsa_gro=1`) e venceu no teste simultâneo (`698,5 / 568,2 Mbps`, `RPM 1688`, `max core 64%`) | **PASS** |
| **Feed Assinado Nativo (`apk update` via GitHub Pages)** | `despensativo.github.io/ark-router-kernel` + `downloads.openwrt.org`: **0 erros, 0 avisos**, ECDSA `ark-kernel.pem` validada (`9.860` pacotes, `100%` dos `107` kmods locais presentes) | **PASS** |

---

## 5. Certificação `25.12.7-ark6` (Linux `6.12.122`, `29` Patches, `0 fuzz`)

Commit local `78e429e` (`tag: checkpoint-ark6-golden-w6x`). Adiciona `701-08` (`cake_mq` tin-override), `701-09` (`q->timer_slack` cacheado em `cake_configure_rates()`), `701-10` (`prandom` por tin), `995-06` (`spi-mt65xx` timeout race), `001-filogic-hz250-preempt-voluntary` (`HZ=250` + `PREEMPT_VOLUNTARY=y`), `990-14` (`0 fuzz`) e `/sys/kernel/ark_caps` (`ark_rev=6`, `cake_timer_slack=1`).

### A. Matriz de Artefatos & QA Pré-Flash (`ark6`)
| Artefato | Tamanho / `VERMAGIC` | Validação | Veredito |
| :--- | :--- | :--- | :---: |
| **`25.12.7-ark6-vm`** (`armsr-vm-btf`, `19` patches) | `kernel.bin` `25.915.904 B` / `84409f1ff0e3bc490f908754d465ff0c` | QEMU ARM64 HVF (`-smp 4 -m 1024`, `rc=0`): `tainted=0`, `CLEAN_DMESG`, `btf=1` (`4.672.805 B`), `ark_rev=6`, `cake_timer_slack=1`, `8/8` kmods, **`701-08`** (`0:4 → BE 4 / VO 0`, `8042:4 → BE 4 / VO 4`), **`701-09`** (`iperf3` `cake_mq 500M` `477 Mbps`, `cake 500M` `478 Mbps`, `cake 10M` `7,31 Mbps`, zero avisos). | **PASS** |
| **`25.12.7-ark6-w6x-complete`** (`filogic-btf`, `29` patches) | `32.133.426 B` (`113` kmods) / `f4c7049ef1af6e919b2b7092f7f88a2c` | `0 fuzz / 0 rejects`, `unsquashfs4` OK, `SHA256SUMS` 3/3 OK, `sch_cake.ko` `46.400 B`, `vmlinux` `mtk_spi_handle_err` + `ark_caps_show`. | **PASS** |
| **`25.12.7-ark6-wr3000`** (`wr3000-v1`, `BTF=n`, `29` patches) | `13.631.766 B` (`90` kmods) / `fda260225257e15f632ddbc15f60ce43` | `0 fuzz / 0 rejects`, `524.010 B` abaixo do teto `14.155.776 B` (`~2.111 KiB` `/overlay` projetado), `unsquashfs4` OK, `# CONFIG_DEBUG_INFO_BTF is not set`. | **PASS** |
| **`25.12.7-ark6-wr3000-ap`** (`cudy_wr3000-v1`, `215` pkgs) | `13.107.478 B` / `fda260225257e15f632ddbc15f60ce43` | `1.048.298 B` abaixo do teto (`~2.623 KiB` `/overlay` projetado), `unsquashfs4` OK, paridade `215/215` com `73.10`. | **PASS** |

### B. Certificação em Hardware Físico (`ark6` + comparativo `ark5+exp.ko`)
| Plataforma / Teste | Resultado Medido | Veredito |
| :--- | :--- | :---: |
| **`Acer W6x` — `ark6` in-tree (`800D/690U`, cabo `en11` `16×16`)** | **`754,2 / 647,0 Mbps`**, **`VO 4,69 / 5,58 / 6,79 ms`** (repouso `4,97`), **`BE 4,78 / 5,56 / 6,72 ms`** (repouso `5,34`), **`CPU [67,3 / 43,8 / 9,9 / 77,4]%`**, **`arch_timer` CPU0 `-77,8%`** (`15.028 → 3.344/s`), **`NET_TX` CPU0 `-66,0%`** (`9.515 → 3.233/s`), `0` BTF mismatch, `0` SPI1 err, `0` `p06_RxPause`. *(vs `ark4 B0` `740/740`: `CPU0 90,3% → 67,3%`, `VO 9,1/20,4/29,8 → 4,69/5,58/6,79 ms`, `BE 9,0/20,8/26,7 → 4,78/5,56/6,72 ms`.)* | **PASS** |
| **`Acer W6x` — `ark5` + `701-09/10` `.ko` (suítes web + IPv6)** | BufferSpeed **`A+` `703,8 / 613,5 Mbps`, `19/19/19/19 ms`, jitter `0 ms`, `0,0%` perda**; LibreQoS **`A+ EXCELLENT`, `+1 / +1 ms`, jitter `0,0 ms`, `0,0%` perda**; IPv6 `16× curl -6`: **`787,1 Mbps` wire (`98,4%` de `800M`)**, `cake_mq` `362,8/362,4 Mbps`, `0` bypass, `0` `RxPause`; Wi-Fi (`ark5` `900D/700U` `rps=a`): **`A`, idle `22 ms`, `+7/+6 ms`, jitter `0,5 ms`**. | **PASS** |
| **`Cudy WR3000 v1` — `ark6-wr3000-ap` (`192.168.73.10`)** | `ark_rev=6`, `cake_timer_slack=1`, `cake_mq_tin_fix=1`, `spi_mt65xx_fix=1`, `hz_250=1`, `preempt_voluntary=1` (sem `btf=1`); `/overlay` **`2,4 MB` livres (`10%`, antes `696 KB`/`75%`)**; RAM **`110,2 MB` disp. / `238 MB`**; `bridger`+`hostapd` (4 APs)+`usteerd`+`ark-rrmd`+`ark-roam-rebind` UP (`wed_enable=N`, `dsa_gro=Y`, `rx_dim_max_us=0`); ping `0%` perda (LAN `0,464/0,796/2,573 ms` `stddev 0,512`; `73.10→73.1` `0,444/0,564/0,834 ms`; `73.10→1.1.1.1` `4,479/4,713/4,868 ms`); `curl` TLS originado no roteador (CPU `MT7981B` 2-core, não teto L2): DL **`623,2 Mbps`** (`440,2 MB` / `5,65s`, `usr 65,9%` / `sirq 0,6%`), UL `122,9 Mbps` (burst curto `2,20s`); `dmesg_errs=0`, `pstore` vazio. | **PASS** |
