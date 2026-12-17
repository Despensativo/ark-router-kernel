# ARK Router Kernel — Thin Custom Kernel Builder (OpenWrt `25.12.x` / Linux `6.12`)

Construtor fino, 100% offline e auditável para o **Kernel Customizado ARK (`25.12.6-ark2`)** — aplica **26 patches cirúrgicos** (**16 universais** para qualquer arquitetura OpenWrt `25.12.6` + **10 exclusivos MediaTek Filogic**) sobre o **OpenWrt `v25.12.6` oficial** (`SHA 64900e75`, Linux `6.12.112`) para entregar **`cake_mq` multi-núcleo em `ifb*` (`701-03..07`) + SFO pós-`ifb` (`999-714..717`, OFF por padrão) + fix 802.11r/WPA3 (`PR #23181`) + otimizações seguras em `mtk_eth_soc`/`dsa_gro`** sem forkar LuCI, `firewall4`, `sqm-scripts` nem nenhum feed userspace oficial.

Projetado em integração *fail-closed* com o [`luci-app-ark-router`](https://github.com/Despensativo/ark-router) (`>= v2.2.42`), com **troca ao vivo A/B (`auto` <-> `off`)** no painel, **feed nativo de `kmods` assinados via GitHub Pages** (`https://despensativo.github.io/ark-router-kernel`) e **rollback completo para Stock em < 2 minutos**.

---

## 1. Antes de Baixar ou Instalar: Rode o Pré-Check Anti-Brick (Somente Leitura)

Execute direto no SSH do seu roteador OpenWrt (**não altera nada no sistema**):

```sh
wget -qO- https://despensativo.github.io/ark-router-kernel/check.sh | sh
```

O script verifica automaticamente:
1. **`board_name` exato** (`ubus call system board`) e trava anti-brick contra mistura de layouts **`-stock` vs. `-ubootmod`**;
2. **Versão do OpenWrt, espaço livre em `/tmp` e `/overlay` e TLS** até o feed oficial;
3. **Auditoria completa dos seus `kmod-*` instalados** comparados com o feed assinado (`kmods-list.txt`), avisando na hora se falta algum `kmod` que exija recompilação;
4. **Validação opcional do `.bin` baixado (`SHA-256` oficial + `sysupgrade -T`)** antes de gravar:
   ```sh
   wget -qO /tmp/ark-check.sh https://despensativo.github.io/ark-router-kernel/check.sh
   sh /tmp/ark-check.sh /tmp/<arquivo-sysupgrade.bin>
   ```

> **Regra de Ouro Anti-Brick:** Requer OpenWrt já instalado (imagens `sysupgrade.bin`, não firmware OEM). **NUNCA** use `sysupgrade -F` se o sistema recusar a imagem. Faça sempre backup (`sysupgrade -b`) e baixe o `sysupgrade.bin` Stock oficial do OpenWrt `25.12.6` antes de começar.

---

## 2. Status Real das Imagens & Onde Funciona

Publicamos em Releases **apenas binários validados em hardware real**:

| Escopo / Dispositivo | Status | Camada de Patches | Onde Baixar / Como Obter |
| :--- | :--- | :--- | :--- |
| **Acer Predator Connect W6x (`acer,predator-w6x-stock`)** | **Validado em Hardware Real** (`v25.12.6-ark2-w6x-complete` + `luci-app-ark-router-full v2.2.42`) | 26 patches (16 genéricos + 10 Filogic) | [Releases](https://github.com/Despensativo/ark-router-kernel/releases) (feed nativo em `despensativo.github.io/ark-router-kernel`) |
| **QEMU ARM64 (`armsr/armv8`)** | **Validado em VM** (`generic-only`, `tainted=0`, `99,78%` offload pós-IFB) | 16 patches genéricos | Reproduzível via `docs/05-validacao-vm-e-qa.md` |
| **Outros Filogic** (`W6x -ubootmod`, Flint 2 `gl-mt6000`, TUF-AX6000, Cudy WR3000, etc.) | Compilável via receita (`pilot` / `ImageBuilder`) | 26 patches (`target-filogic`) | Ver [`docs/04-build-offline-e-release.md`](docs/04-build-offline-e-release.md) e [`docs/08-portar-outros-dispositivos.md`](docs/08-portar-outros-dispositivos.md) |
| **Qualquer outro target OpenWrt `25.12.6`** (`x86_64`, NanoPi R4S/R5S/R6S, Raspberry Pi, Qualcomm IPQ, MT7621/MT7622) | **Suportado via recompilação `generic-only`** | 16 patches universais (`patches/generic/`) | Ver [`docs/08-portar-outros-dispositivos.md`](docs/08-portar-outros-dispositivos.md) |

### Sobre `kmods` (`apk add kmod-*`) e Recompilação
- **Userspace (`luci`, `adguardhome`, `usteer`, `curl`, `luci-app-ark-router`)**: funciona 100% nativo direto do CDN oficial `downloads.openwrt.org/releases/25.12.6/`.
- **`kmods` assinados**: vêm nativamente do nosso feed HTTPS no GitHub Pages (`https://despensativo.github.io/ark-router-kernel/<rel_tag>/`), verificado por `/etc/apk/keys/ark-kernel.pem`.
- **Diferença de cobertura:** a release validada `w6x-complete` traz os ~113 `kmods` essenciais (~5,5 MB); o build unificado `pilot` (`CONFIG_ALL_KMODS=y`) compila todos os ~1.106 `kmods` (~43 MB). **Se você precisar de um `kmod-*` ausente no feed (ou driver externo), é obrigatório recompilar a partir deste repo com o mesmo `upstream.env` e fila de patches** para manter o mesmo `vermagic` — veja [`docs/08-portar-outros-dispositivos.md`](docs/08-portar-outros-dispositivos.md).

---

## 3. Documentação Organizada ([Índice Mestre](docs/INDEX.md))

| # | Documento | Conteúdo |
| :-: | :--- | :--- |
| **01** | **[Arquitetura](docs/01-arquitetura.md)** | Modelo *Thin Builder*, separação Stock vs. ARK Turbo Kernel, `/sys/kernel/ark_caps`, feed híbrido ECDSA no GitHub Pages e exclusões deliberadas. |
| **02** | **[Patches Cirúrgicos](docs/02-patches-cirurgicos.md)** | Catálogo técnico completo dos **26 patches do `ark2`** (16 genéricos + 10 Filogic), diagrama do fluxo SFO pós-`ifb` e critérios de aposentadoria. |
| **03** | **[Hardware e Modelos](docs/03-hardware-e-modelos.md)** | Matriz dos 182 perfis `mediatek/filogic`, Tiers (`0`, `1A`, `1B`, Lab 16 MB, Hard Skip APs), `diffconfigs`, presets e orçamento de Flash. |
| **04** | **[Build Offline e Release](docs/04-build-offline-e-release.md)** | Guia 100% offline (macOS Apple Silicon Colima/Docker e Linux nativo), chaves ECDSA, `ImageBuilder` (~60 s) e publicação via GitHub Pages + Releases com 0 min de Actions. |
| **05** | **[Validação em VM e QA](docs/05-validacao-vm-e-qa.md)** | Testes ao vivo em QEMU ARM64 HVF (`ark1` + `ark2`), benchmark real no W6x (`dsa_gro=1` + `rx_dim_max_us=0`) e trava `unsquashfs4`. |
| **06** | **[Flash, Backup e Rollback](docs/06-flash-backup-e-rollback.md)** | Runbook anti-brick completo: pré-check `check.sh`, backup MTD/EEPROM/configs, `sysupgrade -v` (`Keep Settings`), checklist pós-boot e rollback ao Stock (< 2 min). |
| **07** | **[Registro de Decisões (ADR)](docs/07-registro-de-decisoes.md)** | Problemas reais pegos antes do hardware físico (`umask 077`, `apk-tools 3.0`, `GetABISuffix`, `zstd --long=26`, `llvm-bpf`, `rx_dim_max_us=0`) e histórico. |
| **08** | **[Portar para Outros Dispositivos & `kmods`](docs/08-portar-outros-dispositivos.md)** | Lógica passo a passo para compilar os 16 patches universais (`generic-only`) em `x86_64`, NanoPi, RPi, Qualcomm, W6x `-ubootmod`, e como recompilar `kmods` ausentes no mesmo `vermagic`. |

---

## 4. Quickstart 100% Offline (Zero Custo / Zero GitHub Actions)

1. **Gerar chave ECDSA `prime256v1` (1 única vez):**
   ```sh
   sh scripts/setup-signing-key.sh
   # Faça backup criptografado offline de private-key.pem (gitignored — NUNCA commitar!).
   ```
2. **Compilar localmente no macOS Apple Silicon (Colima/Docker) ou Linux nativo:**
   ```sh
   sh scripts/build-core-local.sh w6x-complete   # Espelho validado do Acer W6x stock (~6–12 min c/ cache)
   # ou: sh scripts/build-core-local.sh pilot    # Release unificada Filogic com TODOS ~1.106 kmods
   # ou: sh scripts/build-core-local.sh flagship # Todos os 10 modelos flagship
   ```
3. **Montar qualquer outro perfil Filogic em ~60 segundos (sem recompilar kernel):**
   ```sh
   sh scripts/build-model-local.sh out/<tag>/release/ark-imagebuilder-*.tar.zst <profile> router-full
   ```
4. **Publicar feed nativo no GitHub Pages + GitHub Release (0 minutos de Actions):**
   ```sh
   sh scripts/publish-local-release.sh <tag> --sync-gh-pages --dry-run
   sh scripts/publish-local-release.sh <tag> --sync-gh-pages
   ```

> Todos os workflows em `.github/workflows/` são travados exclusivamente em **`workflow_dispatch` manual** (zero `schedule`, zero `push`, zero `pull_request`).
