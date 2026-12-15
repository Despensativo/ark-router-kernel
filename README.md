# ARK Router Kernel — Thin Custom Kernel Builder (OpenWrt `25.12.x` / Linux `6.12`)

Construtor fino e auditável para o **Kernel Customizado ARK** — projetado para entregar **`cake_mq` multi-núcleo + SFO pós-`ifb` + otimizações DMA/TX seguras em Filogic** sem conflitar com nenhum recurso do [`luci-app-ark-router`](https://github.com/Despensativo/ark-router) e sem exigir forks monolíticos do OpenWrt.

---

## Por que este repositório é fino (< 40 arquivos)?

Em vez de clonar e manter um fork com 60 mil commits do OpenWrt, o `ark-router-kernel` aponta para uma **tag oficial pinada** (`upstream.env` -> `v25.12.6`, SHA verificado) e aplica apenas **12 patches cirúrgicos** documentados em [`patches/manifest.yaml`](patches/manifest.yaml):

| Grupo | Patches | Benefício & Segurança |
| :--- | :--- | :--- |
| **Genéricos (`patches/generic/`)** | `625-v7.4-pppoe` *(aposenta no `25.12.7`)*, `701-03` (`cake_mq`), `999-714..717` (SFO pós-`ifb`, portados para Linux `6.12`), `999-999-ark-kernel-caps-sysfs` (`/sys/kernel/ark_caps`), `001-sysupgrade-apk-conffiles` *(aposenta no `25.12.7`)* | Destrava `cake_mq` em `ifb4*` + SFO pós-`ifb` compatível com `bridger` e `ark_egress_wash`. Todos os `module_param` (`sqm_compat`, `nf_ingress`, `direct_xmit`) nascem **desligados (`0`) no boot** até o ARK Router `>= v2.2.41` validar a rede. |
| **Filogic Seguro (`patches/target-filogic/`)** | `990-11`, `990-12` (2-word SRAM RX), `990-13` (2048 B DMA sync), `999-9915` (4 filas QDMA TX dedicadas `12..15`/`8..11` para WAN não-DSA) | Reduz CPU RX em `~20–35%` inclusive em PPPoE e destrava upload `> 1 Gbps` em IPoE, mantendo **100% de compatibilidade** em `MT7981B`, `MT7986A/B`, `MT7987A` e `MT7988A` (`990-01..06` RSS adiado de propósito). |
| **Explicitamente fora** | `firewall4/001`, fork `mt76` (264 patches), `760-01` | 100% dos feeds userspace (`base`, `luci`, `packages`, `routing`, `telephony`) continuam vindo do **CDN oficial do OpenWrt `25.12.x`** sem shadowing. |

---

## Hardware Suportado (`1 Build = 182 Perfis mediatek/filogic`)

- **Tier 0 (Pilotos):** `Acer Predator Connect W6x` (`acer_predator-w6x-stock` / `-ubootmod`), `GL.iNet GL-MT6000 (Flint 2)`.
- **Tier 1A (Carona gratuita no mesmo build):** `ASUS TUF-AX6000` / `TUF-AX4200` / `RT-AX59U`, `Xiaomi Redmi AX6000`, `Banana Pi BPi-R3` / `BPi-R3 Mini` / `BPi-R4`, `Zyxel EX5601-T0`, `Mercusys MR90X v1`, e roteadores principais `MT7981B >= 128 MB NAND` (`GL-MT3000`, `OpenWrt One`, `Cudy TR3000` / `WR3000H` / `WR3000S`, `Xiaomi AX3000T`).
- **Lab 16 MB SPI (apenas experimento de roteador principal):** `cudy_wr3000-v1` com preset `router-lite-16mb` (CAKE + `dnsmasq` + `https-dns-proxy` comprimidos na SquashFS; *não usar em Dumb/Satellite AP — APs devem ficar no OpenWrt Stock + `luci-app-ark-router-ap`*).

---

## Como configurar a 1ª vez (3 passos, `$0/mês`)

1. **Gerar chave ECDSA `prime256v1` para assinar o feed `kmods/`:**
   ```sh
   sh scripts/setup-signing-key.sh
   gh secret set ARK_APK_SIGN_PRIV_PEM < private-key.pem
   # Faça backup criptografado offline de private-key.pem e remova-o da pasta local!
   ```
2. **(Recomendado) Configurar bucket gratuito no Cloudflare R2 (`10 GB` grátis, egresso `$0`):**
   - Crie um bucket (ex.: `ark-kmods`) com domínio público (ex.: `https://pkgs.ark-router.org`).
   - Em **Settings → Secrets and variables → Actions** no GitHub:
     - **Secrets:** `ARK_APK_SIGN_PRIV_PEM`, `R2_ACCESS_KEY_ID`, `R2_SECRET_ACCESS_KEY`
     - **Variables:** `ARK_KMOD_FEED_BASE` (ex.: `https://pkgs.ark-router.org`), `R2_ENDPOINT`, `R2_BUCKET`
3. **Disparar o build principal:**
   - Em **Actions → Build Core Kernel, Signed Kmod Feed & Flagship Images → Run workflow** (`sync_r2=true`, `publish_release=true`).
   - Em ~35 min o pipeline publica: feed `kmods/` assinado (`~43 MB`) no R2 + `ark-imagebuilder-*.tar.zst` (`~564 MB`) + imagens prontas dos modelos carro-chefe + `SHA256SUMS` no GitHub Releases.

---

## Como gerar imagem para QUALQUER outro modelo Filogic em ~60 segundos

- **Pelo navegador (sem instalar nada):** **Actions → Build Custom Model Image (~60s via ImageBuilder) → Run workflow** → escolha o modelo (ou `custom` + ID do perfil OpenWrt `25.12`) e o preset (`router-full` ou `router-lite-16mb`).
- **Localmente (Linux/WSL2/Docker):**
  ```sh
  sh scripts/build-model-local.sh ark-imagebuilder-25.12.6-ark1-mediatek-filogic.tar.zst acer_predator-w6x-stock router-full
  ```

---

## Flash Seguro, Teste A/B & Rollback em < 2 Minutos

- **Flash (`Keep Settings`):** De OpenWrt `25.12.x` Stock → ARK Router Kernel `25.12.x` no mesmo perfil/layout (`-stock` com `-stock`, `-ubootmod` com `-ubootmod`), **manter configurações é seguro**. Sempre baixe um backup (`sysupgrade -b`) antes e **nunca** toque em BL2/FIP/U-Boot sem UART validada.
- **Teste A/B sem reflashear:** No painel LuCI do ARK (`v2.2.41+`, **Rede → SQM/CAKE**), use o interruptor **`Acelerações Kernel ARK`** (`Ativo (Auto)` vs `Pausado (Stock A/B)`).
- **Rollback para Stock OpenWrt (< 2 min):** Flasheie o `sysupgrade.bin`/`.itb` oficial de `downloads.openwrt.org` mantendo configurações — `/sys/kernel/ark_caps`, `/usr/lib/ark-kernel/caps` e o `distfeeds.list` da ROM desaparecem automaticamente e o ARK retorna ao modo Stock (`Opção A`) sem resíduos.
