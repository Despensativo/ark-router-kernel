# 08 — Portar para Outros Dispositivos & Recompilar `kmods` Ausentes

O **ARK Router Kernel** não é exclusivo do MediaTek Filogic. Toda a engenharia foi separada em **duas camadas independentes** (`patches/generic/` vs. `patches/target-filogic/`) justamente para que qualquer usuário ou mantenedor consiga compilar e aproveitar os mesmos ganhos em **qualquer roteador ou x86/ARM64 suportado pelo OpenWrt `25.12.6` (Linux `6.12`)**.

---

## 1. Funciona em Qualquer Dispositivo? (Separando Universal vs. Filogic)

| Camada | Escopo (`apply-patches.sh`) | Dispositivos / Arquiteturas | Ganhos Entregues |
| :--- | :--- | :--- | :--- |
| **Camada 1 — Universal (`16 patches`)** | `generic-only` | **Qualquer target OpenWrt `25.12.6` / Linux `6.12`**: `x86/64` (N100, J4125, VM), `rockchip/armv8` (NanoPi R4S/R5S/R6S), `bcm27xx` (Raspberry Pi 4/5), `qualcommax` (IPQ807x/IPQ60xx), `armsr/armv8`, `mediatek/mt7622`, `ramips/mt7621`, etc. | `cake_mq` multi-núcleo em `ifb*` (`701-03..07`), SFO pós-`ifb` + `ifb.direct_xmit` (`999-714..717`, `703-01/02`), PPPoE RCU (`625`), DSA NAPI (`999-723`), fix 802.11r/WPA3 `PR #23181` (`400-wifi-mac80211`), `/sys/kernel/ark_caps` (`999-999`) e preservação de conffiles `apk` (`001`). |
| **Camada 2 — Filogic (`+10 patches`)** | `target-filogic` | **Apenas `mediatek/filogic`** (`MT7981B`, `MT7986A/B`, `MT7987A`, `MT7988A`: Acer W6x, Flint 2, TUF-AX4200/AX6000, Redmi AX6000, BPi-R3, Cudy WR3000, OpenWrt One) | `-mtune=cortex-a53`, `mtk_eth_soc` 4 filas TX WAN (`999-9915`), leitura enxuta + DMA RX parcial (`990-11..13`), moderação de IRQ `rx_dim_max_us` (`990-14`), `dsa_gro` (`990-19`) e fixes `mtk_wed` (`995-01..04`). |

### Limites Físicos Reais (Honestidade Técnica)
- **Flash SPI de 16 MB** (ex.: Cudy WR3000, Archer C6): o kernel funciona normalmente, **mas** você deve usar um preset enxuto (como [`presets/router-lite-16mb.pkgs`](../presets/router-lite-16mb.pkgs)) para a SquashFS caber na partição e sobrar `/overlay`. **APs satélites 16 MB não precisam de kernel customizado** — mantenha-os no OpenWrt Stock + `luci-app-ark-router-ap`.
- **Roteadores Single-Core (1 CPU) ou `< 128 MB` RAM**: `cake_mq` não escala sem múltiplos núcleos; ainda assim beneficiam-se de SFO pós-`ifb`, PPPoE RCU e fixes `sch_cake`/Wi-Fi.
- **Firmwares OEM / QSDK proprietários** (ex.: Acer Predator T7 no QSDK original): incompatíveis — exige OpenWrt `25.12.6` oficial baseado em Linux `6.12`.

---

## 2. Como Funcionam `kmods`, `vermagic` e Quando Você Precisa Recompilar

O kernel Linux grava um hash interno chamado **`vermagic`** (derivado da versão do kernel + configuração + patches aplicados). Por segurança, o kernel **recusa carregar qualquer `kmod-*.apk` compilado contra outro `vermagic`**.

### Como o ARK resolve isso nativamente (Feed Híbrido)
1. **Pacotes userspace** (`luci`, `curl`, `adguardhome`, `usteer`, `luci-app-ark-router`, etc.) **não dependem do `vermagic`** → vêm 100% do CDN oficial `downloads.openwrt.org/releases/25.12.6/`.
2. **Módulos de kernel (`kmod-*`) e pacotes de target** vêm do nosso **feed assinado no GitHub Pages** (`https://despensativo.github.io/ark-router-kernel/<rel_tag>/`), validado pela chave pública `/etc/apk/keys/ark-kernel.pem` já embutida na ROM.

### Build Enxuto (`w6x-complete`) vs. Build Unificado (`pilot` / `ALL_KMODS`)
- **Build focado (`w6x-complete`)**: compila ~113 `kmods` essenciais (~5,5 MB no GitHub Pages: SQM/CAKE, WireGuard, Jool NAT64, USB3/exFAT/ext4/NTFS3/ksmbd, PPPoE, Netfilter, LEDs WS2812B, `mt7915e`).
- **Build unificado (`pilot` com `CONFIG_ALL_KMODS=y`)**: compila **todos os ~1.106 `kmods` do target** (~43 MB no GitHub Pages), permitindo instalar praticamente qualquer `kmod-*` oficial do OpenWrt via `apk add` sem recompilar nada.

### Quando é OBRIGATÓRIO Recompilar?
Antes de instalar uma imagem pronta, rode no roteador:
```sh
wget -qO- https://despensativo.github.io/ark-router-kernel/check.sh | sh
```
O script audita **todos os `kmod-*` instalados hoje no seu roteador** contra o arquivo `kmods-list.txt` do feed. Se você precisa de:
- Um `kmod-*` que **não consta em `kmods-list.txt`** (ex.: modem 4G/5G `kmod-usb-net-qmi-wwan`, driver Wi-Fi USB específico, `kmod-fs-btrfs`), **OU**
- Um módulo *out-of-tree* personalizado,

**nunca** tente forçar um `kmod-*` do OpenWrt stock. O caminho seguro é recompilar usando este mesmo repositório:
1. Mantenha exatamente o mesmo [`upstream.env`](../upstream.env) e a mesma fila de patches.
2. Ative `CONFIG_ALL_KMODS=y` (ou adicione `CONFIG_PACKAGE_kmod-<nome>=m` ao `.diffconfig`).
3. Compile com `scripts/build-core-local.sh` (ou via `make menuconfig` dentro do container) e publique seu feed próprio (GitHub Pages ou R2) **ou** embuta o pacote direto na imagem via ImageBuilder.

---

## 3. Lógica Passo a Passo para Portar para Qualquer Outro Dispositivo

A mesma receita funciona para **W6x `-ubootmod`**, **Flint 2**, **x86_64**, **NanoPi R4S/R5S/R6S**, **Raspberry Pi**, **Qualcomm IPQ807x/IPQ60xx**, etc.

### Caso A — Outro modelo `mediatek/filogic` (ex.: `acer_predator-w6x-ubootmod`, `glinet_gl-mt6000`, `asus_tuf-ax6000`)

Se o modelo usa o **mesmo kernel `mediatek/filogic`** e você já tem o tarball `ark-imagebuilder-*.tar.zst` (de um build `pilot`/`CONFIG_ALL_KMODS=y` ou `w6x-complete` compatível):

```sh
# 1. Descubra o perfil exato do seu roteador no OpenWrt:
#    ubus call system board   ->  ex.: "glinet,gl-mt6000" vira perfil "glinet_gl-mt6000"
#                                 ex.: "acer,predator-w6x-ubootmod" vira "acer_predator-w6x-ubootmod"

# 2. Monte a imagem em ~60 segundos SEM recompilar kernel (dentro do Linux ou Docker ARM64):
sh scripts/build-model-local.sh \
  out/<rel_tag>/release/ark-imagebuilder-<rel_tag>-mediatek-filogic.Linux-aarch64.tar.zst \
  <perfil_exato> \
  router-full
```
*(Para roteadores Filogic de 16 MB SPI Flash, troque `router-full` por `router-lite-16mb`.)*

> **Nota sobre `w6x-complete` vs `pilot`:** o ImageBuilder do build rápido `w6x-complete` (`configs/w6x-test.diffconfig`) contém apenas os ~113 kmods do W6x. Se o seu outro modelo Filogic exigir drivers diferentes (ex.: outro chip Wi-Fi/switch), compile primeiro o build unificado `sh scripts/build-core-local.sh pilot` (`CONFIG_ALL_KMODS=y`) — ele gera o ImageBuilder mestre com os ~1.106 kmods para todos os 182 perfis Filogic.

---

### Caso B — Qualquer Outra Arquitetura (`x86_64`, Rockchip, Qualcomm, Raspberry Pi, MT7621/MT7622)

A lógica tem **4 etapas fixas**:

#### Etapa 1 — Clonar o OpenWrt exato de `upstream.env` e aplicar **`generic-only`**
```sh
. ./upstream.env
git clone --branch "$OPENWRT_TAG" --depth 1 "$OPENWRT_REPO" openwrt
git -C openwrt rev-parse HEAD   # confirme que bate com OPENWRT_SHA

# Aplica SOMENTE os 16 patches universais (ZERO código MediaTek/Filogic!)
sh scripts/apply-patches.sh ./openwrt generic-only
```

#### Etapa 2 — Criar um `.diffconfig` para o seu target
Use [`configs/armsr-vm-test.diffconfig`](../configs/armsr-vm-test.diffconfig) como molde e ajuste o target, subtarget e perfil do seu hardware (**nunca** inclua `-mtune=cortex-a53` se a sua CPU não for Cortex-A53!):

Exemplo para **`x86/64`** (Mini PC N100/J4125):
```ini
CONFIG_TARGET_x86=y
CONFIG_TARGET_x86_64=y
CONFIG_TARGET_x86_64_DEVICE_generic=y
CONFIG_ALL_KMODS=y
CONFIG_SIGNED_PACKAGES=y
CONFIG_DEVEL=y
CONFIG_BPF_TOOLCHAIN_HOST=y
CONFIG_AUTOREMOVE=y
CONFIG_IB=y
CONFIG_PACKAGE_kmod-sched-cake=m
CONFIG_PACKAGE_kmod-ifb=m
CONFIG_PACKAGE_kmod-sched-ctinfo=m
CONFIG_PACKAGE_kmod-nft-offload=m
CONFIG_PACKAGE_kmod-wireguard=m
CONFIG_PACKAGE_kmod-tcp-bbr=m
```

Exemplo para **`rockchip/armv8`** (NanoPi R4S / R5S / R6S):
```ini
CONFIG_TARGET_rockchip=y
CONFIG_TARGET_rockchip_armv8=y
CONFIG_TARGET_rockchip_armv8_DEVICE_friendlyarm_nanopi-r4s=y
CONFIG_ALL_KMODS=y
CONFIG_SIGNED_PACKAGES=y
CONFIG_DEVEL=y
CONFIG_BPF_TOOLCHAIN_HOST=y
CONFIG_AUTOREMOVE=y
CONFIG_IB=y
```

#### Etapa 3 — Gerar chave ECDSA + feed híbrido + manifesto `/usr/lib/ark-kernel/caps`
```sh
# 1. Gera sua chave de assinatura ECDSA (1 única vez)
sh scripts/setup-signing-key.sh

# 2. Depois de compilar (make defconfig && make -j$(nproc)), gere ark-files/
#    gen-distfeeds.sh omite automaticamente flags mtk_* quando TARGET != mediatek/filogic!
sh scripts/gen-distfeeds.sh \
  ./ark-files \
  "25.12.6-ark2-<meu-target>" \
  "<target>" "<subtarget>" "<arch_pkg>" \
  "6.12.112" "<vermagic_gerado>" \
  "https://<seu-usuario>.github.io/<seu-repo>"
```
*(Exemplos de `<arch_pkg>`: `x86_64` para `x86/64`; `aarch64_generic` para Rockchip/armsr; `aarch64_cortex-a53` para Filogic/IPQ807x.)*

#### Etapa 4 — Validar permissões, testar e deixar o ARK Router detectar sozinho
1. **Sempre passe o gate `unsquashfs4`** (`umask 022` no container, zero `0700`/`0600` em `/sbin`, `/www`, `/usr/share/luci`, `/etc/apk/keys`).
2. **Teste antes em VM** (para `x86/64` ou `armsr/armv8`) ou faça backup completo + rollback Stock pronto antes do flash físico.
3. **Integração zero-código com `luci-app-ark-router` (`>= v2.2.41`)**: no primeiro boot, o kernel expõe `/sys/kernel/ark_caps` (sem `mtk_wan_tx_mq` fora de Filogic). O ARK Router detecta automaticamente `cake_mq_701_03=1`, `sfo_post_ifb=1`, `pppoe_rcu=1`, ativa o banner **ARK Turbo Kernel** e respeita todas as travas de segurança (`mwan3`, túneis, WireGuard, Jool NAT64, `flow_offloading_hw=0`) e o interruptor A/B ao vivo (`auto` ↔ `off`).
