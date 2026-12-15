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

## Como compilar 100% Offline no seu Mac / Linux (Recomendado — Zero dependência do GitHub Actions!)

Todo o build do kernel, assinatura ECDSA dos `~1.106` `kmods`, montagem das imagens e validação de `SHA256SUMS` roda **100% localmente offline** (no macOS Apple Silicon via container Linux case-sensitive, ou direto em Linux nativo), e o GitHub é usado **apenas para hospedar os binários já prontos e validados** (todos os workflows em `.github/workflows/` são **estritamente manuais `workflow_dispatch`**, nunca disparam sozinhos!):

1. **Gerar sua chave ECDSA `prime256v1` (apenas 1 vez):**
   ```sh
   sh scripts/setup-signing-key.sh
   # Guarde backup criptografado offline de private-key.pem (ela está no .gitignore e NUNCA é commitada!).
   ```
2. **Compilar tudo offline localmente (piloto `W6x` + `Flint 2` + `Cudy WR3000 16MB`, ou `flagship` para os 10 modelos):**
   ```sh
   # No macOS (1ª vez): brew install colima docker && colima start --cpu 8 --memory 12 --disk 60
   sh scripts/build-core-local.sh pilot
   # ou todos os 10 modelos carro-chefe:
   sh scripts/build-core-local.sh flagship
   ```
   Os arquivos saem prontos e validados em `out/<release_tag>/release/` (`.bin`/`.itb` + `ImageBuilder` + `SHA256SUMS`) e `out/<release_tag>/r2/` (`~43 MB` de `kmods/` assinados).
3. **Publicar já pronto e validado (0 minutos de GitHub Actions):**
   ```sh
   sh scripts/publish-local-release.sh 25.12.6-ark1 --sync-r2
   ```

---

## Como outro usuário gera imagem para QUALQUER outro modelo Filogic em ~60 segundos

- **Localmente offline (Linux / WSL2 / Docker):**
  ```sh
  sh scripts/build-model-local.sh ark-imagebuilder-25.12.6-ark1-mediatek-filogic.Linux-*.tar.zst acer_predator-w6x-stock router-full
  ```
- **Opcional pelo GitHub (manual `workflow_dispatch` — só roda se alguém clicar manualmente):** **Actions → Build Custom Model Image (~60s via ImageBuilder) → Run workflow** → escolha o modelo (ou `custom` + ID do perfil OpenWrt `25.12`) e o preset (`router-full` ou `router-lite-16mb`).

---

## Flash Seguro, Teste A/B & Rollback em < 2 Minutos

- **Flash (`Keep Settings`):** De OpenWrt `25.12.x` Stock → ARK Router Kernel `25.12.x` no mesmo perfil/layout (`-stock` com `-stock`, `-ubootmod` com `-ubootmod`), **manter configurações é seguro**. Sempre baixe um backup (`sysupgrade -b`) antes e **nunca** toque em BL2/FIP/U-Boot sem UART validada.
- **Teste A/B sem reflashear:** No painel LuCI do ARK (`v2.2.41+`, **Rede → SQM/CAKE**), use o interruptor **`Acelerações Kernel ARK`** (`Ativo (Auto)` vs `Pausado (Stock A/B)`).
- **Rollback para Stock OpenWrt (< 2 min):** Flasheie o `sysupgrade.bin`/`.itb` oficial de `downloads.openwrt.org` mantendo configurações — `/sys/kernel/ark_caps`, `/usr/lib/ark-kernel/caps` e o `distfeeds.list` da ROM desaparecem automaticamente e o ARK retorna ao modo Stock (`Opção A`) sem resíduos.
