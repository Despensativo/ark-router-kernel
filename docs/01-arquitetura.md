# 01 — Arquitetura do ARK Router Kernel

Este documento define a arquitetura técnica do **ARK Router Kernel**, os limites estritos entre **kernel** e **userspace**, o contrato de detecção *fail-closed* com o [`luci-app-ark-router`](https://github.com/Despensativo/ark-router) (`>= v2.2.41`) e o porquê das exclusões deliberadas (sem fork monolítico do OpenWrt, sem estrutura do MilkFlint, sem patchear `firewall4` ou LuCI).

---

## 1. Filosofia: *Thin Builder* Cirúrgico (Zero Fork Monolítico)

Em vez de manter um fork de 60.000+ commits do OpenWrt (que apodrece a cada *point release* de segurança), o `ark-router-kernel` mantém menos de 45 arquivos auditáveis:

```mermaid
flowchart LR
    A["OpenWrt Oficial Pinado<br/>(v25.12.7 / SHA 9b2171e9)"] --> B["29 Patches Cirúrgicos (ark6)<br/>(19 genéricos + 10 Filogic, 0 fuzz)"]
    B --> C["Build Offline Local<br/>(Docker ARM64/x86_64 + ccache)"]
    C --> D["Kernel 6.12.122 + kmods Assinados<br/>(ECDSA prime256v1)"]
    C --> E["ImageBuilder Autocontido<br/>(kmods embutidos + ark-files/)"]
    E --> F["Imagens .bin/.itb + SHA256SUMS<br/>(100% userspace oficial CDN 25.12.7)"]
```

### Invariantes Arquiteturais (Não Negociáveis)
1. **Base oficial imutável:** toda compilação confere `OPENWRT_SHA` em [`upstream.env`](../upstream.env) antes de aplicar qualquer patch.
2. **Zero modificação em userspace oficial:** `firewall4`, `nftables`, `libnftnl`, `luci`, `sqm-scripts`, `dnsmasq`, `hostapd`/`wpad` e `bridger` vêm **100% intocados** dos feeds oficiais de `downloads.openwrt.org/releases/25.12.6/`.
3. **SFO pós-`ifb` nasce DESLIGADO no boot:** todos os `module_param` adicionados (`nf_flow_table.sqm_compat`, `ifb.nf_ingress`, `ifb.direct_xmit`) inicializam em `0` (`N`). Se a imagem rodar sem o ARK Router — ou se o usuário desligar o modo turbo — o kernel comporta-se como OpenWrt Stock.
4. **Build 100% offline-first:** nenhuma rotina de CI roda automaticamente (os 3 arquivos em `.github/workflows/` aceitam apenas `workflow_dispatch` manual — sem `push`, `pull_request` ou `schedule`).

---

## 2. Separação Limpa: Kernel Stock vs. ARK Turbo Kernel

O painel e os módulos do `luci-app-ark-router` (`v2.2.41+`) funcionam integralmente em **ambos** os kernels, sem bifurcar código do SQM ou do firewall:

| Camada / Componente | OpenWrt Stock `25.12.7` | ARK Router Kernel `25.12.7-ark6` |
| :--- | :--- | :--- |
| **Detecção de capacidades** | Ausência de `/sys/kernel/ark_caps` -> perfil `stock` | Leitura de `/sys/kernel/ark_caps` (fallback `/usr/lib/ark-kernel/caps` travado ao `uname -r`) -> perfil `ark-25.12` |
| **SQM Download (`ifb4*`)** | `cake` single-queue (Opção A padrão) | `cake_mq` multi-núcleo (`701-03`, 4 filas em quad-core; 2 filas em dual-core `MT7981B` a partir de 250M/350M) |
| **Software Flow Offloading + SQM** | Incompatível no download (flowtable burlaria `ifb4*`) -> apenas `ark_hybrid_ft` ou desligado | **SFO pós-`ifb`** via `ark_hybrid_ft` no dispositivo L3 WAN (`ct bytes > 65536`), com `sqm_compat=1` e `ifb.nf_ingress=1` (**99,78% de offload após `cake_mq`**, zero bypass) |
| **Módulo SQM & Firewall do ARK** | `sqm.sh` + `hw-tune.sh` + `qos-resources.sh` | **Exatamente os mesmos módulos**; controle ao vivo em `equipe_dashboard.qos.ark_kernel_accel=auto\|off` |
| **Preservação de `ark_egress_wash`** | Ativo (`br-lan` / `lan1..4`) | Preservado explicitamente pelo patch `999-716` (`nf_skip_egress(skb, false)`) |
| **Wi-Fi Hybrid Tag (`ark_wifi_tag`)** | Opcional (Opção B) | Auto-dispensado quando `sfo_post_ifb=1` (evita dupla classificação/CPU) |
| **Guardas de segurança automáticos** | Desliga offload em `mwan3`, limites por dispositivo, túneis, `Jool NAT64`, Full Cone | Mantém **todos** os guardas + bloqueia `cake_mq` em `ifb4*` sob WireGuard/AmneziaWG default-route (`pesa1234`) |

---

## 3. Contrato *Fail-Closed* `/sys/kernel/ark_caps`

O patch `999-999-ark-kernel-caps-sysfs.patch` expõe `/sys/kernel/ark_caps` (somente leitura `0444`, em `kernel/ksysfs.c`):

```text
ark_rev=6
cake_mq_701_03=1
cake_mq_tin_fix=1
cake_timer_slack=1
cake_upstream_701=1
flow_closing_703=1
sfo_post_ifb=1
sfo_bridger_999_714=1
pppoe_rcu=1
pppoe_gso_650=1
fraglist_truesize_729=1
btf=1                    # apenas quando CONFIG_DEBUG_INFO_BTF=y
hz_250=1                 # apenas quando CONFIG_HZ == 250 (Filogic)
preempt_voluntary=1      # apenas quando CONFIG_PREEMPT_VOLUNTARY=y (Filogic)
spi_mt65xx_fix=1         # apenas quando CONFIG_SPI_MT65XX=y/m (Filogic)
mtk_wan_tx_mq=1          # apenas quando CONFIG_NET_MEDIATEK_SOC=y + Filogic SoC
mtk_wan_tx_queues=4      # apenas Filogic
mtk_rx_dim_cap=1         # apenas Filogic
mtk_dsa_gro=1            # apenas Filogic
mtk_wed_dfree_738=1      # apenas Filogic
profile=ark-25.12
```

### Validação em 6 Camadas (`qos-resources.sh:ark_kernel_caps_load`)
1. Lê `/sys/kernel/ark_caps` diretamente do kernel em execução (imune a *stale config* após rollback).
2. Caso o arquivo sysfs não exista, aceita fallback `/usr/lib/ark-kernel/caps` **apenas** se `kernel_release` bater exatamente com `uname -r` (e esse arquivo **não** entra em `/lib/upgrade/keep.d/`, sumindo no rollback para Stock).
3. Para `sfo_post_ifb=1`, exige ainda presença real dos parâmetros sysfs `/sys/module/nf_flow_table/parameters/sqm_compat` e `/sys/module/ifb/parameters/nf_ingress`.
4. Respeita o interruptor ao vivo do usuário (`ark_kernel_accel=off` força comportamento Stock sem reiniciar).
5. `doctor.sh` separa Software vs. Hardware Offloading (`flow_offloading_hw=1` + SQM continua sempre **FAIL**) e só ativa checagens de kernel customizado quando `ARK_KCAP_RAW_CUSTOM=1`.
6. `netwatch.sh` / `ark-netwatchd.uc` ignoram o fallback de contador RX de `eth1` quando `/tmp/ark-hybrid-sfo-post-ifb.active` está presente.

---

## 4. Arquitetura de Feeds Híbridos (`apk` + ECDSA)

O OpenWrt `25.12` usa `apk-tools 3.0.x` com verificação estrita de assinatura ECDSA (`prime256v1`). Qualquer patch no kernel altera o `vermagic`, tornando os `kmod-*.apk` do CDN oficial incompatíveis com o kernel customizado — enquanto pacotes *userspace* (`luci`, `adguardhome`, `usteer`, `curl`, etc.) continuam 100% compatíveis.

Solução implementada em [`scripts/gen-distfeeds.sh`](../scripts/gen-distfeeds.sh):

- **Feeds assinados pela chave ARK (`/etc/apk/keys/ark-kernel.pem`, na ROM — hospedados no GitHub Pages `https://despensativo.github.io/ark-router-kernel`):**
  - `.../targets/mediatek/filogic/kmods/<kver>-1-<vermagic>/packages.adb`
  - `.../targets/mediatek/filogic/packages/packages.adb`
- **Feeds userspace oficiais OpenWrt `25.12.6` (intocados):**
  - `https://downloads.openwrt.org/releases/25.12.6/packages/aarch64_cortex-a53/{base,luci,packages,routing,telephony}/packages.adb`
- **ImageBuilder autocontido:** todos os `kmod-*.apk` e pacotes de target compilados localmente são embutidos em `packages/` dentro do tarball do `ImageBuilder`, removendo as linhas `/targets/mediatek/filogic/` de `repositories` para impedir que o `ImageBuilder` baixe `kmod` stock com `vermagic` errado.

---

## 5. Decisões de Exclusão Deliberada

| Item Avaliado | Decisão | Motivo Técnico |
| :--- | :--- | :--- |
| **Fork completo do MilkFlint** | **Excluído** | Mistura opiniões de DHCP/DNS/configs com kernel e quebra rastreabilidade. Extraímos apenas os patches cirúrgicos de kernel auditados individualmente. |
| **Patch `firewall4/001`** | **Excluído** | `firewall4` reside no feed `base` (userspace); ativar `fw4 flow_offloading=1` colide com 6 subsistemas do ARK (`15-ark-dscp-priority.nft`, limites por dispositivo, `mwan3`, `Jool NAT64`, Full Cone). Usamos exclusivamente nosso `ark_hybrid_ft`. |
| **Fork `mt76` (~264 patches)** | **Excluído** | Alto risco de regressão Wi-Fi em dezenas de placas Filogic; o `mt76` do OpenWrt `25.12.6` já é estável em `W6x` e `WR3000`. |
| **Patch `760-01` (`sch_cake` extras)** | **Excluído** | Desnecessário após `701-03`; mantém o `sch_cake` alinhado ao upstream Linux `7.2`. |
| **PDMA RSS `990-01..06` / `990-16`** | **Adiado** | `990-03` remove `MTK_RX_DONE_INT_V2=BIT(14)` em `netsys_v3` (risco em `MT7988A`), entrega **0% de ganho em PPPoE** (o hash do cabeçalho PPPoE colapsa em 1 fila) e não se aplica a `MT7981B`. |
| **`kmod-nft-fullcone`** | **Excluído** | Exige patchear `libnftnl`, `nftables` e `firewall4` (quebra feed userspace oficial) e desliga o SFO pós-`ifb`. Para NAT Aberto compatível com SFO, o ARK já usa `miniupnpd` (`IGDv1` + `NAT-PMP` + `STUN`) + `masquerade persistent` (EIM). Se no futuro houver demanda por Full Cone NAT 1 opt-in, o caminho limpo sem fork de `fw4` é `einat-ebpf` (já detectado em `common.sh` / `hw-tune.sh`, ciente de que pausa o SFO enquanto ligado). |
