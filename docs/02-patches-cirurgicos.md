# 02 — Catálogo dos 29 Patches Cirúrgicos (`25.12.7-ark6`)

Toda linha não-stock aplicada sobre o OpenWrt `v25.12.7` (`SHA 9b2171e9c4934faed2e074f9075c26686b55b505`, Linux **`6.12.122`**) está declarada em [`patches/manifest.yaml`](../patches/manifest.yaml) e aplicada deterministicamente por [`scripts/apply-patches.sh`](../scripts/apply-patches.sh) com verificação estrita (`git apply --check`, zero *fuzzy merge*).

---

## 1. Núcleo Universal (`19` Patches — Independentes de Arquitetura)

Aplicam-se a **qualquer alvo OpenWrt `25.12.7` / Linux `6.12`** (`mediatek/filogic`, `armsr/armv8`, `x86/64`, `qualcommax/ipq807x`, `rockchip/armv8`, `bcm27xx`, `ramips/mt7621`, etc.) usando `scripts/apply-patches.sh <openwrt_dir> generic-only`:

| # | ID / Arquivo | Arquivo Alvo | Origem & Adaptação para `6.12.122` | Estado Padrão no Boot | Critério de Aposentadoria |
| :---: | :--- | :--- | :--- | :--- | :--- |
| **1** | [`650-v7.2-net-pppoe-...`](../patches/generic/kernel-6.12/backport/650-v7.2-net-pppoe-implement-GRO-GSO-support.patch) | `drivers/net/ppp/pppoe.c` | Backport Linux `7.2` (`55a5d8fca836`). Implementa GRO+GSO em PPPoE (substitui `pending-6.12/650` GRO-only). | Ativo | OpenWrt `26.x` / `6.18` |
| **2** | [`701-03-v7.2-net-sched-sch_cake-...`](../patches/generic/kernel-6.12/backport/701-03-v7.2-net-sched-sch_cake-skip-clearing-unused-tins-during-.patch) | `net/sched/sch_cake.c` | Backport Linux `7.2` (`a3729e0df005`, OpenWrt PR `#25182`). Elimina `cake_clear_tin()` em tins ociosos no `cake_mq`, viabilizando `cake_mq` multi-núcleo em `ifb4*`. | Ativo quando `cake_mq` é instanciado | OpenWrt `26.x` |
| **3** | [`701-04-v6.19-net-sched-sch_cake-fix-autorate-...`](../patches/generic/kernel-6.12/backport/701-04-v6.19-net-sched-sch_cake-fix-autorate-reconfiguration-throttling.patch) | `net/sched/sch_cake.c` | Backport Linux `6.19`. Corrige throttling na reconfiguração de `autorate-ingress`. | Ativo no `sch_cake` | Linux `>= 6.19` / backport OpenWrt |
| **4** | [`701-05-v6.19-net-sched-sch_cake-serialize-...`](../patches/generic/kernel-6.12/backport/701-05-v6.19-net-sched-sch_cake-serialize-reconfiguration-with-the-datapath.patch) | `net/sched/sch_cake.c` | Backport Linux `6.19`. Serializa `tc qdisc change` com o datapath (zero race sob carga viva). | Ativo no `sch_cake` | Linux `>= 6.19` / backport OpenWrt |
| **5** | [`701-06-v6.19-net-sched-sch_cake-reduce-parent-...`](../patches/generic/kernel-6.12/backport/701-06-v6.19-net-sched-sch_cake-reduce-parent-backlog-when-clearing-a-tin.patch) | `net/sched/sch_cake.c` | Backport Linux `6.19`. Corrige contabilidade de `qdisc_tree_reduce_backlog()` ao limpar um tin. | Ativo no `sch_cake` | Linux `>= 6.19` / backport OpenWrt |
| **6** | [`701-07-v6.19-net-sched-sch_cake-account-for-encap-...`](../patches/generic/kernel-6.12/backport/701-07-v6.19-net-sched-sch_cake-account-for-encap-headers-in-qdisc-pkt-len.patch) | `net/sched/sch_cake.c` | Backport Linux `6.19`. Contabiliza cabeçalhos de encapsulamento (PPPoE/VLAN/túnel) corretamente no comprimento do pacote. | Ativo no `sch_cake` | Linux `>= 6.19` / backport OpenWrt |
| **7** | [`703-01-v6.14-netfilter-nft_flow_offload-clear-tcp-MAXACK-...`](../patches/generic/kernel-6.12/backport/703-01-v6.14-netfilter-nft_flow_offload-clear-tcp-MAXACK-flag-bef.patch) | `net/netfilter/nft_flow_offload.c` | Backport Linux `6.14`. Limpa flag TCP `MAXACK` antes de devolver fluxos ao conntrack. | Ativo no `flowtable` | Linux `>= 6.14` / backport OpenWrt |
| **8** | [`703-02-v6.14-netfilter-flowtable-add-CLOSING-state.patch`](../patches/generic/kernel-6.12/backport/703-02-v6.14-netfilter-flowtable-add-CLOSING-state.patch) | `net/netfilter/nf_flow_table_*.c` | Backport Linux `6.14` (rebased no `6.12.122` para `nf_ct_refresh(ct, timeout)` 2 args + `test_and_set_bit(NF_FLOW_TEARDOWN, ...)`). Encerra sessões TCP `FIN`/`RST` com limpeza segura no flowtable. | Ativo no `flowtable` | Linux `>= 6.14` / backport OpenWrt |
| **9** | [`999-714-netfilter-flowtable-keep-SQM-...`](../patches/generic/kernel-6.12/hack/999-714-netfilter-flowtable-keep-SQM-download-shaping-with-software-offloading.patch) | `net/netfilter/nf_flow_table_core.c`, `nft_flow_offload.c`, `nf_flow_table.h` | Portado de `pesa1234/openwrt` para `6.12` com `EXPORT_SYMBOL_GPL(nf_flow_sqm_compat)`. Mantém shaping de download no SQM junto com SFO. | **OFF** (`nf_flow_table.sqm_compat=0`) | Upstream SFO+IFB |
| **10** | [`999-715-netfilter-flowtable-give-offloaded-IPv4-...`](../patches/generic/kernel-6.12/hack/999-715-netfilter-flowtable-give-offloaded-IPv4-packets-their-conntrack-entry.patch) | `net/netfilter/nf_flow_table_ip.c` | Anexa `conntrack` (`nf_flow_skb_set_ct()`) em pacotes IPv4 acelerados para preservar `diffserv4`/`dual-dsthost`/`nat` no CAKE. | **OFF** (só roda se `sqm_compat=1`) | Upstream SFO+IFB |
| **11** | [`999-716-net-ifb-run-the-netfilter-ingress-hook-...`](../patches/generic/kernel-6.12/hack/999-716-net-ifb-run-the-netfilter-ingress-hook-on-what-it-hands-back.patch) | `drivers/net/ifb.c` | Re-executa hook `netfilter ingress` (flowtable) **após** o pacote sair do `ifb4*`, preservando `ark_egress_wash` (`nf_skip_egress(skb, false)`). | **OFF** (`ifb.nf_ingress=0`) | Upstream SFO+IFB |
| **12** | [`999-717-net-ifb-hand-ingress-redirected-packets-...`](../patches/generic/kernel-6.12/hack/999-717-net-ifb-hand-ingress-redirected-packets-back-from-the-qdisc-s-dequeue.patch) | `drivers/net/ifb.c` | Entrega direta no dequeue do qdisc (`ifb.direct_xmit=1`), beneficiando `cake_mq`, `cake` e `fq_codel`. | **OFF** (`ifb.direct_xmit=0`) | Upstream SFO+IFB |
| **13** | [`999-723-net-dsa-dsa_switch_rcv_napi-...`](../patches/generic/kernel-6.12/hack/999-723-net-dsa-dsa_switch_rcv_napi-for-a-conduit-driver-s-NAPI.patch) | `net/dsa/dsa.c`, `include/net/dsa.h` | Permite `dsa_switch_rcv_napi()` para switches DSA entregarem quadros direto no GRO da mesma passada NAPI do driver conduit. | Disponível p/ drivers DSA | Upstream DSA |
| **14** | [`999-729-net-skbuff-reclaim-detached-fraglist-truesize.patch`](../patches/generic/kernel-6.12/hack/999-729-net-skbuff-reclaim-detached-fraglist-truesize.patch) | `net/core/skbuff.c` | `OddBlueDog/openwrt@014f4df1a10d` (`MilkFlint 1.0.0b9` `729`, hunk `skbuff.c`). Recupera `truesize` ao destacar fraglist sem dono exato, preservando `CVE-2026-22979`. | Ativo | Upstream `net` |
| **15** | [`999-999-ark-kernel-caps-sysfs.patch`](../patches/generic/kernel-6.12/hack/999-999-ark-kernel-caps-sysfs.patch) | `kernel/ksysfs.c` | Nativo ARK Router. Expõe `/sys/kernel/ark_caps` (`0444`, `ark_rev=6`, `cake_mq_tin_fix=1`, `cake_timer_slack=1`, `pppoe_gso_650=1`, `fraglist_truesize_729=1`, `mtk_wed_dfree_738=1`, `spi_mt65xx_fix=1` se `CONFIG_SPI_MT65XX`, `hz_250=1` se `HZ=250`, `preempt_voluntary=1` se `CONFIG_PREEMPT_VOLUNTARY`, `btf=1` quando `CONFIG_DEBUG_INFO_BTF=y`) com flags `mtk_*` restritas a Filogic. | Ativo (somente leitura) | Permanente |
| **16** | [`701-08-net-sched-sch_cake-fix-cake_mq-tin-override.patch`](../patches/generic/kernel-6.12/hack/701-08-net-sched-sch_cake-fix-cake_mq-tin-override.patch) | `net/sched/sch_cake.c` | Nativo ARK Router. Corrige match `TC_H_MAJ(skb->priority) == sch->handle` em filhos `cake_mq` (`sch->handle == 0`), usando `TC_H_MAJ(sch->parent)` e exigindo major não-nulo. | Ativo no `cake_mq`/`sch_cake` | Upstream `sch_cake` |
| **17** | [`701-09-net-sched-sch_cake-give-the-shaper-timer-slack.patch`](../patches/generic/kernel-6.12/hack/701-09-net-sched-sch_cake-give-the-shaper-timer-slack.patch) | `net/sched/sch_cake.c` | Baseado em Julius Bairaktaris (`[PATCH net-next v3 1/3]`, `ark6`). Cacheia `q->timer_slack` em `cake_configure_rates()` (`min(4*pkt_time_ns, 100 us, min_target/8)`, `1514 B` nominal, `0` em taxas baixas/ilimitado) nos 3 sites de shaper wait (`L2278` idle timer mantido exato). A/B W6x: `-80%` `arch_timer` CPU0, `-5.8pp` CPU0. | Ativo no `sch_cake`/`cake_mq` | Upstream `sch_cake` |
| **18** | [`701-10-net-sched-sch_cake-dither-flow-quantum-per-tin.patch`](../patches/generic/kernel-6.12/hack/701-10-net-sched-sch_cake-dither-flow-quantum-per-tin.patch) | `net/sched/sch_cake.c` | Backport Julius Bairaktaris (`[PATCH net-next v2 2/4]`, mantido no `v3`, `ark6`). Substitui `get_random_u16()` em `cake_get_flow_quantum()` por `prandom_u32_state(&q->dither)` semeado por tin em `cake_init()` (BLUE `get_random_u32()` intocado). | Ativo no `sch_cake`/`cake_mq` | Upstream `sch_cake` |
| **19** | [`400-wifi-mac80211-defer-ap-side-ft-key-upload.patch`](../patches/generic/mac80211/subsys/400-wifi-mac80211-defer-ap-side-ft-key-upload.patch) | `package/kernel/mac80211/` (`net/mac80211/`) | OpenWrt PR `#23181`. Corrige falha de instalação de chave 802.11r/WPA3 (`key addition failed`) durante roaming rápido em APs `mac80211`. | Ativo | OpenWrt `26.x` |

---

## 2. Add-On Exclusivo MediaTek Filogic (`10` Patches: `9` Kernel + `1` `config-6.12` + `-mtune=cortex-a53`)

Aplicados **somente** quando `SCOPE=target-filogic` (`mediatek/filogic`: `MT7981B`, `MT7986A/B`, `MT7987A`, `MT7988A`):

| # | ID / Arquivo | Arquivo Alvo | Origem & Efeito Técnico |
| :---: | :--- | :--- | :--- |
| **20** | [`990-11-net-ethernet-mtk_eth_soc-remove-netsys-v1-...`](../patches/target-filogic/kernel-6.12/990-11-net-ethernet-mtk_eth_soc-remove-netsys-v1-restrictio.patch) | `mtk_eth_soc.c` | Remove restrição legada de `netsys v1` na alocação de descritores. |
| **21** | [`990-12-net-ethernet-mtk_eth_soc-read-only-the-RX-...`](../patches/target-filogic/kernel-6.12/990-12-net-ethernet-mtk_eth_soc-read-only-the-RX-descriptor.patch) | `mtk_eth_soc.c` | Lê apenas as 2 palavras necessárias do descritor RX em SRAM, reduzindo ciclos de barramento/CPU no RX. |
| **22** | [`990-13-net-ethernet-mtk_eth_soc-sync-only-the-RX-...`](../patches/target-filogic/kernel-6.12/990-13-net-ethernet-mtk_eth_soc-sync-only-the-RX-buffer-of-.patch) | `mtk_eth_soc.c` | Sincroniza DMA RX apenas no comprimento útil do pacote, reduzindo invalidação de cache em `~20–35%`. |
| **23** | [`990-14-net-ethernet-mtk_eth_soc-cap-the-RX-interrupt-delay.patch`](../patches/target-filogic/kernel-6.12/990-14-net-ethernet-mtk_eth_soc-cap-the-RX-interrupt-delay.patch) | `mtk_eth_soc.c` | Expõe `mtk_eth.rx_dim_max_us` (rebased 0-fuzz para `6.12.122` no `ark6`). **Recomendação validada em A/B no W6x:** manter `rx_dim_max_us=0` (NAPI puro com `dsa_gro=1`). |
| **24** | [`990-19-net-ethernet-mtk_eth_soc-dsa_gro-...`](../patches/target-filogic/kernel-6.12/990-19-net-ethernet-mtk_eth_soc-dsa_gro-the-switch-s-frames-into-GRO-in-one-NAPI-pass.patch) | `mtk_eth_soc.c` | Expõe `mtk_eth.dsa_gro` (`OFF` no boot; ativado pelo ARK `v2.2.42+`). Entrega quadros do switch DSA direto no GRO em 1 passada NAPI: **-81% `NET_RX` softirqs no Core 3** e **-51% no total** em 800/720 Mbps no W6x! |
| **25** | [`995-04-net-ethernet-mtk_wed-Fix-dma_unmap_single-size.patch`](../patches/target-filogic/kernel-6.12/995-04-net-ethernet-mtk_wed-Fix-dma_unmap_single-size.patch) | `mtk_wed.c` | Upstream `ff5a2a7acec1`. Corrige tamanho passado a `dma_unmap_single()` no WED. |
| **26** | [`995-05-net-ethernet-mtk_wed-fix-double-free-with-mtk_wed_fr.patch`](../patches/target-filogic/kernel-6.12/995-05-net-ethernet-mtk_wed-fix-double-free-with-mtk_wed_fr.patch) | `mtk_wed.c` | Backport Linux `7.5` (`5d669861e77e`, `738-v7.5`). Corrige double-free com `mtk_wed_free_ring_buffers()`. |
| **27** | [`999-9915-net-ethernet-mtk_eth_soc-non-dsa-wan-tx-queues.patch`](../patches/target-filogic/kernel-6.12/999-9915-net-ethernet-mtk_eth_soc-non-dsa-wan-tx-queues.patch) | `mtk_eth_soc.c` | Espalha TX de WAN não-DSA em **4 filas QDMA dedicadas** sem colidir com filas DSA. |
| **28** | [`995-06-spi-mt65xx-fix-timeout-irq-thread-race.patch`](../patches/target-filogic/kernel-6.12/995-06-spi-mt65xx-fix-timeout-irq-thread-race.patch) | `spi-mt65xx.c` | Nativo ARK Router (P0). Serializa `mtk_spi_handle_err()` (`disable_irq` + reset + clear status), limpa `cur_transfer` antes de `spi_finalize_current_transfer()` e protege `mtk_spi_interrupt()`/`_thread()` contra ponteiro stale após `-ETIMEDOUT` (`mtk_spi_interrupt_thread+0x6c`). |
| **29** | [`001-filogic-hz250-preempt-voluntary.patch`](../patches/target-filogic/kconfig/001-filogic-hz250-preempt-voluntary.patch) | `target/linux/mediatek/filogic/config-6.12` | Nativo ARK Router. Define `CONFIG_HZ=250` + `CONFIG_PREEMPT_VOLUNTARY=y` no target Filogic (reduz piso ARM de `netdev_budget_usecs` de `20000` para `8000 µs`; opt-out `ARK_KERNEL_HZ250=0`). |

---

## 3. Como Funciona o Fluxo SFO Pós-`ifb` (`999-714..717`)

```mermaid
flowchart LR
    WAN["WAN RX<br/>(pppoe-wan / eth1)"] --> TC["tc ingress mirred<br/>redirect -> ifb4*"]
    TC --> CAKE["ifb4* (cake_mq 4 filas)<br/>701-03 + Shaping + AQM"]
    CAKE --> HOOK["999-716/717: ifb.nf_ingress=1<br/>+ direct_xmit=1"]
    HOOK --> SFO["ark_hybrid_ft (SFO)<br/>999-714 (sqm_compat=1)<br/>999-715 (preserva CT/DSCP)"]
    SFO --> WASH["nf_skip_egress(false)<br/>ark_egress_wash preservado"]
    WASH --> LAN["LAN / Wi-Fi TX"]
```

- **Sem `999-714..717` (Stock):** o `flowtable` no hook `ingress` da WAN contornaria o `ifb4*`, anulando o controle de bufferbloat no download.
- **Com `999-714..717` (ARK Kernel):** 100% do download passa primeiro pelo shaper (`cake_mq` ou `fq_codel`) e **só depois** entra no fast-path do `flowtable` (**99,78% de offload pós-IFB** com **0% de bypass**).

---

## 4. Patches Aposentados no `ark4` (Mesclados no OpenWrt `v25.12.7` / Linux `6.12.122`)
- `625-v7.4-pppoe-wait-for-rcu-readers-before-reusing-a-socket.patch` (OpenWrt PR `#26994`)
- `001-sysupgrade-keep-changed-apk-conffiles.patch` (OpenWrt PR `#26979`)
- `995-01`, `995-02`, `995-03` (correções `mtk_wed` já presentes no Linux `6.12.122`)

[`scripts/apply-patches.sh`](../scripts/apply-patches.sh) também detecta automaticamente patches futuros presentes no upstream (`[RETIRE-CANDIDATE]`) e descarta `pending-6.12/650-net-pppoe-implement-GRO-support.patch` (supersedido por `650-v7.2`).
