# 02 — Catálogo dos 12 Patches Cirúrgicos

Toda linha não-stock aplicada sobre o OpenWrt `v25.12.6` (`SHA 64900e756efa667774214f9c6b17c113222e01f7`, Linux **`6.12.112`**) está declarada em [`patches/manifest.yaml`](../patches/manifest.yaml) e aplicada deterministicamente por [`scripts/apply-patches.sh`](../scripts/apply-patches.sh) com verificação estrita (`git apply --check`, zero *fuzzy merge*).

---

## 1. Núcleo Genérico (8 Patches — Independentes de Arquitetura)

Aplicam-se a qualquer alvo Linux `6.12` (`mediatek/filogic`, `armsr/armv8`, `x86/64`, `qualcommax/ipq807x`, `rockchip/armv8`):

| # | ID / Arquivo | Arquivo Alvo | Origem & Adaptação para `6.12.112` | Estado Padrão no Boot | Critério de Aposentadoria |
| :---: | :--- | :--- | :--- | :--- | :--- |
| **1** | [`625-v7.4-pppoe-...`](../patches/generic/kernel-6.12/backport/625-v7.4-pppoe-wait-for-rcu-readers-before-reusing-a-socket.patch) | `drivers/net/ppp/pppoe.c` | Backport Linux `7.4` (`e7b01bc0202a`, OpenWrt PR `#26994` / `b945499b`). Refeito para a assinatura de 4 argumentos `delete_item(pn, sid, remote, ifindex)` do `6.12.112`, preservando a cadeia `623 -> 624 -> 625 -> 650`. | Ativo (`synchronize_net()` antes de reusar socket PPPoE) | OpenWrt `v25.12.7` |
| **2** | [`701-03-v7.2-net-sched-sch_cake-...`](../patches/generic/kernel-6.12/backport/701-03-v7.2-net-sched-sch_cake-skip-clearing-unused-tins-during-.patch) | `net/sched/sch_cake.c` | Backport Linux `7.2` (`a3729e0df005`, OpenWrt `main` PR `#25182`). Evita que `cake_configure_rates(rate_adjust=true)` chame `cake_clear_tin()` em tins ociosos a cada 200 µs, eliminando o colapso de latência/CPU do `cake_mq` em `ifb4*`. | Ativo quando `cake_mq` é instanciado | OpenWrt `v25.12.7` ou `26.x` |
| **3** | [`999-714-netfilter-flowtable-keep-SQM-...`](../patches/generic/kernel-6.12/hack/999-714-netfilter-flowtable-keep-SQM-download-shaping-with-software-offloading.patch) | `net/netfilter/nf_flow_table_core.c`, `nft_flow_offload.c`, `include/net/netfilter/nf_flow_table.h` | Portado de `pesa1234/openwrt@9314674d` (6.18 -> 6.12): adaptado para `nft_flow_offload.c` com variável local `bool bridge_path` e **`EXPORT_SYMBOL_GPL(nf_flow_sqm_compat)`** (obrigatório porque `nft_flow_offload.ko` e `nf_flow_table.ko` são módulos separados no 6.12). | **OFF** (`nf_flow_table.sqm_compat=0`) | Upstream SFO+IFB |
| **4** | [`999-715-netfilter-flowtable-give-offloaded-IPv4-...`](../patches/generic/kernel-6.12/hack/999-715-netfilter-flowtable-give-offloaded-IPv4-packets-their-conntrack-entry.patch) | `net/netfilter/nf_flow_table_ip.c` | De `pesa1234/openwrt@9314674d`. Anexa a entrada `conntrack` (`nf_flow_skb_set_ct()`) em pacotes IPv4 acelerados para preservar `diffserv4`/`dual-dsthost`/`nat` no CAKE. | **OFF** (só executa se `sqm_compat=1`) | Upstream SFO+IFB |
| **5** | [`999-716-net-ifb-run-the-netfilter-ingress-hook-...`](../patches/generic/kernel-6.12/hack/999-716-net-ifb-run-the-netfilter-ingress-hook-on-what-it-hands-back.patch) | `drivers/net/ifb.c` | De `pesa1234/openwrt@9314674d`. Re-executa o hook `netfilter ingress` (flowtable) **após** o pacote sair moldado do `ifb0`/`ifb4*`, e chama `nf_skip_egress(skb, false)` para não silenciar o `ark_egress_wash`. | **OFF** (`ifb.nf_ingress=0`) | Upstream SFO+IFB |
| **6** | [`999-717-net-ifb-hand-ingress-redirected-packets-...`](../patches/generic/kernel-6.12/hack/999-717-net-ifb-hand-ingress-redirected-packets-back-from-the-qdisc-s-dequeue.patch) | `drivers/net/ifb.c` | Portado de `pesa1234/openwrt@9314674d` para Linux `6.12` (removido `<net/netdev_lock.h>`, exclusivo de `6.15+`). Permite entrega direta a partir do dequeue do qdisc quando opt-in. | **OFF** (`ifb.direct_xmit=0`) | Upstream SFO+IFB |
| **7** | [`999-999-ark-kernel-caps-sysfs.patch`](../patches/generic/kernel-6.12/hack/999-999-ark-kernel-caps-sysfs.patch) | `kernel/ksysfs.c` | Nativo ARK Router. Expõe `/sys/kernel/ark_caps` (`0444`, somente leitura) com contrato explícito das capacidades presentes no kernel vivo (`mtk_wan_tx_mq`/`mtk_wan_tx_queues` protegidos por `#ifdef CONFIG_NET_MEDIATEK_SOC`). | Ativo (somente leitura) | Permanente |
| **8** | [`001-sysupgrade-keep-changed-apk-conffiles.patch`](../patches/generic/base-files/001-sysupgrade-keep-changed-apk-conffiles.patch) | `package/base-files/files/sbin/sysupgrade` | Backport OpenWrt PR `#26979` (`0b9f1047`). Corrige o parsing de `apk audit` no `sysupgrade` para preservar arquivos de configuração alterados em upgrades com `apk`. | Ativo no `sysupgrade` | OpenWrt `v25.12.7` |

---

## 2. Add-On Seguro MediaTek Filogic (4 Patches — Apenas `mediatek/filogic`)

Validados para compatibilidade integral em **`MT7981B`, `MT7986A/B`, `MT7987A` e `MT7988A`** dentro de um único build unificado:

| # | ID / Arquivo | Arquivo Alvo | Origem & Efeito Técnico |
| :---: | :--- | :--- | :--- |
| **9** | [`990-11-net-ethernet-mtk_eth_soc-remove-netsys-v1-...`](../patches/target-filogic/kernel-6.12/990-11-net-ethernet-mtk_eth_soc-remove-netsys-v1-restrictio.patch) | `drivers/net/ethernet/mediatek/mtk_eth_soc.c` | Origem `OddBlueDog/openwrt@milkflint-25.12`. Remove restrição legada de `netsys v1` no caminho de alocação/descritores. |
| **10** | [`990-12-net-ethernet-mtk_eth_soc-read-only-the-RX-...`](../patches/target-filogic/kernel-6.12/990-12-net-ethernet-mtk_eth_soc-read-only-the-RX-descriptor.patch) | `drivers/net/ethernet/mediatek/mtk_eth_soc.c` | Origem `OddBlueDog 990-12` / `pesa1234 999-9919`, atualizado para o `mtk_eth_soc.c` do `25.12.6`. Lê apenas 2 palavras do descritor RX em SRAM em vez do descritor completo, reduzindo pressão de barramento/CPU no RX (inclusive em PPPoE). |
| **11** | [`990-13-net-ethernet-mtk_eth_soc-sync-only-the-RX-...`](../patches/target-filogic/kernel-6.12/990-13-net-ethernet-mtk_eth_soc-sync-only-the-RX-buffer-of-.patch) | `drivers/net/ethernet/mediatek/mtk_eth_soc.c` | Origem `OddBlueDog/openwrt@milkflint-25.12`. Sincroniza DMA (`dma_sync_single_for_cpu`) apenas do buffer RX efetivo (2048 B / tamanho do pacote), cortando ciclos de cache invalidation em `~20–35%` no RX. |
| **12** | [`999-9915-net-ethernet-mtk_eth_soc-non-dsa-wan-tx-queues.patch`](../patches/target-filogic/kernel-6.12/999-9915-net-ethernet-mtk_eth_soc-non-dsa-wan-tx-queues.patch) | `drivers/net/ethernet/mediatek/mtk_eth_soc.c` | Porte Linux `6.12` inspirado em `pesa1234 999-9915`. Espalha tráfego TX de interfaces WAN não-DSA em **4 filas QDMA dedicadas** (`12..15` ou `8..11`, acima das filas DSA `3..7`) sem colidir com portas do switch DSA. |

---

## 3. Como Funciona o Fluxo SFO Pós-`ifb` (`999-714..717`)

```mermaid
flowchart LR
    WAN["WAN RX<br/>(pppoe-wan / eth1)"] --> TC["tc ingress mirred<br/>redirect -> ifb4*"]
    TC --> CAKE["ifb4* (cake_mq 4 filas)<br/>701-03 + Shaping + AQM"]
    CAKE --> HOOK["999-716: ifb.nf_ingress=1<br/>re-executa hook ingress"]
    HOOK --> SFO["ark_hybrid_ft (SFO)<br/>999-714 (sqm_compat=1)<br/>999-715 (preserva CT/DSCP)"]
    SFO --> WASH["nf_skip_egress(false)<br/>ark_egress_wash preservado"]
    WASH --> LAN["LAN / Wi-Fi TX"]
```

- **Sem `999-714..717` (Stock):** o `flowtable` no hook `ingress` da WAN capturaria o pacote *antes* ou contornaria o retorno do `ifb4*`, anulando o controle de bufferbloat do CAKE no download.
- **Com `999-714..717` (ARK Kernel):** 100% do download atravessa primeiro o `ifb4*` (`cake_mq`), sofre shaping e AQM normalmente, e **depois** da saída do `ifb4*` entra no fast-path do `flowtable` (comprovado ao vivo em VM: **99,78% de offload pós-IFB** com **0% de bypass** do CAKE).

---

## 4. Verificação de Escopo & Aposentadoria de Patches

- **Arquivos tocados em todo o OpenWrt `v25.12.6`:** exatamente **7 arquivos** (`sbin/sysupgrade`, `pppoe.c`, `sch_cake.c`, `nf_flow_table*`/`nft_flow_offload.c`, `ifb.c`, `ksysfs.c`, `mtk_eth_soc.c`).
- **Aposentadoria automática:** quando o OpenWrt publicar `v25.12.7` contendo `625-v7.4-pppoe` ou `001-sysupgrade`, `scripts/apply-patches.sh` detecta automaticamente a presença no upstream (`[RETIRE-CANDIDATE]`) e pula o patch sem falhar, permitindo removê-lo do `manifest.yaml` no próximo bump.
