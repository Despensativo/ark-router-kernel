<p align="center">
  <img src="docs/assets/ark-kernel-banner.jpg" alt="ARK Router Kernel — Surgical OpenWrt 25.12 / Linux 6.12 Builder" width="100%">
</p>

<div align="center">

# ARK Router Kernel

**Kernel cirúrgico OpenWrt `25.12.6` (Linux `6.12.112`) para quebrar o gargalo de PPPoE + SQM sem abrir mão de fila justa e latência A+**

**Português** | [English](README.en.md) | [Español](README.es.md)

[![OpenWrt 25.12.6](https://img.shields.io/badge/OpenWrt-v25.12.6-00B5E2?style=flat-square)](upstream.env)
[![Linux 6.12.112](https://img.shields.io/badge/Linux-6.12.112--ark2-222222?style=flat-square)](docs/02-patches-cirurgicos.md)
[![Patches 26](https://img.shields.io/badge/Patches-16_Universal_%2B_10_Filogic-16A34A?style=flat-square)](docs/02-patches-cirurgicos.md)
[![License GPL-2.0](https://img.shields.io/badge/License-GPL--2.0-16A34A?style=flat-square)](LICENSE)
[![AI Ready](https://img.shields.io/badge/AI_Porting_Spec-AGENTS.md-7C3AED?style=flat-square)](AGENTS.md)
[![Signed Feed](https://img.shields.io/badge/APK_Kmods-GitHub_Pages_ECDSA-2563EB?style=flat-square)](https://despensativo.github.io/ark-router-kernel/)

</div>

---

## Download Direto & Pré-Check Rápido (Validado em Hardware Real)

> **Passo 0 — Rode este pré-check anti-brick no SSH do roteador antes de baixar (100% somente leitura):**
> ```sh
> wget -qO- https://despensativo.github.io/ark-router-kernel/check.sh | sh
> ```

| Arquivo | Tamanho | Quem deve baixar | Link Direto |
| :--- | :---: | :--- | :--- |
| **Firmware `.bin` — Acer Predator Connect W6x (`stock` layout)** | `29 MB` | **Usuários finais** (W6x já rodando OpenWrt, inclui `luci-app-ark-router-full v2.2.42` + feed GitHub Pages nativo) | **[Baixar `W6x .bin`](https://github.com/Despensativo/ark-router-kernel/releases/download/v25.12.6-ark2-w6x-complete/openwrt-mediatek-filogic-acer_predator-w6x-stock-squashfs-sysupgrade.bin)** · [SHA256](https://github.com/Despensativo/ark-router-kernel/releases/download/v25.12.6-ark2-w6x-complete/SHA256SUMS) |
| **Firmware `.bin` — Cudy WR3000 v1 (`16 MB SPI-NOR`, dual AP/Principal)** | `12,8 MB` | **Usuários finais** (WR3000 v1 já rodando OpenWrt, inclui `luci-app-ark-router v2.2.42` + SQM/DoH/usteer/WED + `2,1 MB` livres no `/overlay`) | **[Baixar `WR3000 .bin`](https://github.com/Despensativo/ark-router-kernel/releases/download/v25.12.6-ark2-wr3000/openwrt-mediatek-filogic-cudy_wr3000-v1-squashfs-sysupgrade.bin)** · [SHA256](https://github.com/Despensativo/ark-router-kernel/releases/download/v25.12.6-ark2-wr3000/SHA256SUMS) |
| **ImageBuilder `.tar.zst`** | `~100 MB` | **Somente desenvolvedores** (montar outros perfis/presets em ~60 s) | [Releases](https://github.com/Despensativo/ark-router-kernel/releases) |
| **Portal & Feed Nativo de `kmods`** | Online | `catalog.txt`, `kmods-list.txt`, `check.sh` e índice ECDSA para `apk update` | [despensativo.github.io/ark-router-kernel](https://despensativo.github.io/ark-router-kernel/) |

> **Outro modelo ou W6x `-ubootmod`?** Não baixe o `.bin` acima (layouts `-stock` e `-ubootmod` são incompatíveis). Veja [`docs/08-portar-outros-dispositivos.md`](docs/08-portar-outros-dispositivos.md) ou entregue [`AGENTS.md`](AGENTS.md) à sua IA.

---

## O Problema Real (e Por que Este Kernel Existe)

Se você tem internet de **500 Mbps a 2 Gbps+** (especialmente em **Fibra PPPoE + VLAN**, mas também em **IPoE/DHCP** ou **DOCSIS**), provavelmente já esbarrou no mesmo dilema:

- **Sem SQM (ou com Hardware Offload/PPE ligado):** você bate a velocidade máxima do plano, mas a fila FIFO do provedor transborda. Basta um download na Steam, backup de celular ou streaming 4K para o ping disparar de `5 ms` para `+80–200 ms`, causando perda de registro de tiro em **jogos competitivos**, *dropped frames* em **lives**, congelamento em **videochamadas/VoIP** e travamentos no Wi-Fi da família.
- **Com SQM CAKE no OpenWrt Stock:** o shaper tradicional (`cake` single-queue em `ifb4*`) usa **uma única trava de fila (`qdisc_lock`)**, enquanto o **PPPoE (`EtherType 0x8864`)** colapsa o RSS de hardware em **1 único núcleo de CPU**. Em roteadores quad-core ARM (como Acer W6x e GL-MT6000 Flint 2), a CPU satura em ~500–650 Mbps — e quando a CPU bate 98%, **o próprio roteador vira a fonte de bufferbloat**.

> **Quer entender a fundo por que os provedores ainda usam PPPoE, por que outros protocolos (IPoE, DOCSIS, WireGuard, Wi-Fi) também sofrem com filas e como funciona a física desse gargalo?** Leia o estudo técnico completo: **[`docs/09-estudo-pppoe-filas-e-bufferbloat.md`](docs/09-estudo-pppoe-filas-e-bufferbloat.md)**.

---

## A Solução ARK (`25.12.6-ark2`): Fila Disciplinada em Multi-Core + Offload Pós-SQM

<p align="center">
  <img src="docs/assets/ark-kernel-datapath.jpg" alt="Comparativo PPPoE + SQM Datapath: OpenWrt Stock vs ARK Kernel ark2" width="100%">
</p>

Em vez de forkar o OpenWrt inteiro, o **ARK Router Kernel** aplica **26 patches cirúrgicos** (**16 universais** para qualquer arquitetura OpenWrt `25.12.6` + **10 exclusivos MediaTek Filogic**) sobre o código oficial pinado (`SHA 64900e75`), mantendo **100% do userspace oficial** (`LuCI`, `firewall4`, `sqm-scripts`, `dnsmasq`, `hostapd`) intocado:

1. **`cake_mq` multi-núcleo em `ifb4*` (`701-03..07`):** quebra a trava única do `qdisc`, distribuindo o shaping CAKE entre os núcleos da CPU.
2. **Software Flow Offloading (SFO) Pós-`ifb` (`999-714..717`, `703-01/02`):** 100% do download passa **primeiro** pelo shaper (mantendo AQM, Fair Queuing e controle de latência) e **só depois** entra no fast-path do `flowtable` (**99,78% de offload após o CAKE, 0% de bypass**).
3. **`ifb.direct_xmit=1` + `dsa_gro=1` + `rx_dim_max_us=0` (Filogic):** elimina a segunda passada de fila no `ifb` e agrega quadros do switch DSA em uma única passada NAPI — comprovado ao vivo em `800/720 Mbps` PPPoE com **-81% de softirqs `NET_RX` no Core 3** e **-51% no total**.
4. **Fix 802.11r/WPA3 (`PR #23181`) + Integração *Fail-Closed* com [`luci-app-ark-router v2.2.42+`](https://github.com/Despensativo/ark-router):** todos os recursos nascem desligados no boot e podem ser ligados/pausados ao vivo (**A/B `auto` ↔ `off`** sem reiniciar). Combinado com os ajustes universais de Wi-Fi da `v2.2.42` (`ark_egress_wash`, `tx_burst=0`, `cwmin=31`, `MU-EDCA 8 ms`, `AQL proporcional`), entregou **Waveform A+ (5/5 verde, inclusive *Low Latency Gaming*) até no Wi-Fi 5 GHz (`+0 ms` DL)**.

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
| **Acer Predator Connect W6x (`acer,predator-w6x-stock`)** | **Validado em Hardware Real** (`v25.12.6-ark2-w6x-complete` + `luci-app-ark-router-full v2.2.42`) | 26 patches (`16` genéricos + `10` Filogic) | [Release `v25.12.6-ark2-w6x-complete`](https://github.com/Despensativo/ark-router-kernel/releases/tag/v25.12.6-ark2-w6x-complete) |
| **Cudy WR3000 v1 (`cudy,wr3000-v1`, 16 MB SPI-NOR)** | **Validado em Hardware Real** (`v25.12.6-ark2-wr3000` + `luci-app-ark-router v2.2.42`, `2,1 MB` livres `/overlay`) | 26 patches (`16` genéricos + `10` Filogic) | [Release `v25.12.6-ark2-wr3000`](https://github.com/Despensativo/ark-router-kernel/releases/tag/v25.12.6-ark2-wr3000) |
| **QEMU ARM64 (`armsr/armv8`)** | **Validado em VM** (`tainted=0`, `99,78%` offload pós-IFB) | 16 patches universais (`generic-only`) | [`docs/05-validacao-vm-e-qa.md`](docs/05-validacao-vm-e-qa.md) |
| **Outros Filogic** (`W6x -ubootmod`, Flint 2, TUF-AX6000, Cudy WR3000) | Compilável via receita (`pilot` / `ImageBuilder`) | 26 patches (`target-filogic`) | [`docs/04-build-offline-e-release.md`](docs/04-build-offline-e-release.md) |
| **Qualquer outro target OpenWrt `25.12.6`** (`x86_64`, NanoPi, RPi, Qualcomm, MT7621/MT7622) | **Suportado via recompilação `generic-only`** | 16 patches universais | [`docs/08-portar-outros-dispositivos.md`](docs/08-portar-outros-dispositivos.md) |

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
| **[02 — Patches Cirúrgicos](docs/02-patches-cirurgicos.md)** | Catálogo completo dos **26 patches** (`16` universais + `10` Filogic), diagrama do fluxo SFO pós-`ifb` e critérios de aposentadoria. |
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
