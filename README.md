# ARK Router Kernel — Thin Custom Kernel Builder (OpenWrt `25.12.x` / Linux `6.12`)

Construtor fino, 100% offline e auditável para o **Kernel Customizado ARK** — aplica apenas **12 patches cirúrgicos** sobre o **OpenWrt `v25.12.6` oficial** (`SHA 64900e75`, Linux `6.12.112`) para entregar **`cake_mq` multi-núcleo (`701-03`) + SFO pós-`ifb` (`999-714..717`, OFF por padrão) + otimizações seguras em `mtk_eth_soc`** sem forkar LuCI, `firewall4`, `sqm-scripts` nem nenhum feed userspace oficial.

Projetado em integração *fail-closed* com o [`luci-app-ark-router`](https://github.com/Despensativo/ark-router) (`>= v2.2.41`), com **troca ao vivo A/B (`auto` <-> `off`)** no painel e **rollback completo para Stock em < 2 minutos**.

---

## Documentação Organizada ([Índice Mestre](docs/INDEX.md))

| # | Documento | Conteúdo |
| :-: | :--- | :--- |
| **01** | **[Arquitetura](docs/01-arquitetura.md)** | Modelo *Thin Builder*, separação Stock vs. ARK Turbo Kernel, `/sys/kernel/ark_caps`, feed híbrido ECDSA e exclusões deliberadas. |
| **02** | **[Patches Cirúrgicos](docs/02-patches-cirurgicos.md)** | Catálogo técnico dos 12 patches (8 genéricos + 4 Filogic), diagrama do fluxo SFO pós-`ifb` e critérios de aposentadoria no `25.12.7`. |
| **03** | **[Hardware e Modelos](docs/03-hardware-e-modelos.md)** | Matriz dos 182 perfis `mediatek/filogic`, Tiers (`0`, `1A`, `1B`, Lab 16 MB, Hard Skip APs), `diffconfigs`, presets e orçamento de Flash. |
| **04** | **[Build Offline e Release](docs/04-build-offline-e-release.md)** | Guia 100% offline (macOS Apple Silicon Colima/Docker e Linux nativo), chaves ECDSA, `ImageBuilder` (~60 s) e publicação com 0 min de Actions. |
| **05** | **[Validação em VM e QA](docs/05-validacao-vm-e-qa.md)** | Testes ao vivo em QEMU ARM64 HVF (`99,78%` offload pós-`ifb`, UDP `0%` perda, Playwright LuCI nativo + ARK `v2.2.41` + SQM A/B) e trava `unsquashfs4`. |
| **06** | **[Flash, Backup e Rollback](docs/06-flash-backup-e-rollback.md)** | Runbook seguro de backup pré-flash (MTD/EEPROM/UBI/configs), `sysupgrade` (`Keep Settings`), checklist pós-boot e rollback ao Stock. |
| **07** | **[Registro de Decisões (ADR)](docs/07-registro-de-decisoes.md)** | Os 10 problemas reais pegos antes do hardware físico (`umask 077`, `apk-tools 3.0`, `GetABISuffix`, `zstd --long=26`, `llvm-bpf`), commits e backlog. |

---

## Quickstart 100% Offline (Zero Custo / Zero Dependência de GitHub Actions)

1. **Gerar chave ECDSA `prime256v1` (1 única vez):**
   ```sh
   sh scripts/setup-signing-key.sh
   # Faça backup criptografado offline de private-key.pem (gitignored — NUNCA commitar!).
   ```
2. **Compilar localmente no macOS Apple Silicon (via Colima/Docker) ou Linux nativo:**
   ```sh
   # macOS (1ª vez): brew install colima docker && colima start --cpu 8 --memory 12 --disk 60 --vm-type vz --mount-type virtiofs
   sh scripts/build-core-local.sh w6x-complete   # Espelho completo do Acer W6x (~3–6 min c/ cache)
   # ou: sh scripts/build-core-local.sh pilot    # Release piloto unificada Filogic (~1.106 kmods)
   # ou: sh scripts/build-core-local.sh flagship # Todos os 10 modelos flagship
   ```
3. **Montar qualquer outro dos 182 perfis Filogic em ~60 segundos (sem recompilar kernel):**
   ```sh
   sh scripts/build-model-local.sh out/<tag>/release/ark-imagebuilder-*.tar.zst <profile> router-full
   ```
4. **Publicar apenas binários já prontos e validados (0 minutos de Actions):**
   ```sh
   sh scripts/publish-local-release.sh <tag> --dry-run
   sh scripts/publish-local-release.sh <tag> [--sync-r2]
   ```

> Todos os workflows em `.github/workflows/` são travados exclusivamente em **`workflow_dispatch` manual** (zero `schedule`, zero `push`, zero `pull_request`).
