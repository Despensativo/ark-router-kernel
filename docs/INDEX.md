# Índice Mestre — Documentação ARK Router Kernel

Toda a documentação técnica do **ARK Router Kernel** está dividida em 7 documentos temáticos, curtos e independentes, organizados na ordem natural de leitura (da arquitetura até o flash seguro e o histórico de engenharia).

---

## Mapa Completo da Documentação

| Documento | Foco Principal | Quando Ler |
| :--- | :--- | :--- |
| **[01 — Arquitetura](01-arquitetura.md)** | Modelo *Thin Builder*, separação Stock vs. ARK Turbo Kernel (`v2.2.41+`), contrato `/sys/kernel/ark_caps`, feeds híbridos ECDSA e exclusões deliberadas (`fw4/001`, `mt76`, `nft-fullcone`). | Entender **como** tudo se encaixa sem conflitar com o OpenWrt oficial nem com o `luci-app-ark-router`. |
| **[02 — Patches Cirúrgicos](02-patches-cirurgicos.md)** | Catálogo detalhado dos **12 patches** (8 genéricos + 4 Filogic), adaptações para Linux `6.12.112`, fluxo SFO pós-`ifb` e critérios de aposentadoria no `25.12.7`. | Auditar cada linha não-stock aplicada ao kernel ou preparar um bump de versão do OpenWrt. |
| **[03 — Hardware e Modelos](03-hardware-e-modelos.md)** | Matriz de compatibilidade (`182` perfis `mediatek/filogic`), Tiers (`0`, `1A`, `1B`, Lab 16 MB, Hard Skip APs), `diffconfigs`, presets e orçamento de Flash no W6x. | Saber se um roteador se beneficia do kernel customizado e qual preset escolher. |
| **[04 — Build Offline e Release](04-build-offline-e-release.md)** | Setup Apple Silicon (Colima/Docker) e Linux nativo, chaves ECDSA, modos `w6x` / `w6x-complete` / `pilot` / `flagship`, `ImageBuilder` (~60 s) e publicação com 0 minutos de Actions. | Compilar, assinar, empacotar e publicar artefatos localmente offline. |
| **[05 — Validação em VM e QA](05-validacao-vm-e-qa.md)** | Protocolo reproduzível em QEMU ARM64 HVF (`armsr/armv8`) e evidências reais (99,78% offload pós-`ifb`, UDP 0% perda, Playwright LuCI nativo + ARK `v2.2.41` + toggle A/B + trava `unsquashfs4`). | Verificar provas reais de estabilidade antes de tocar em roteador físico ou repetir o QA após mudanças. |
| **[06 — Flash, Backup e Rollback](06-flash-backup-e-rollback.md)** | Runbook completo de backup pré-flash (MTD/EEPROM/UBI/configs), `sysupgrade` seguro (`Keep Settings`), checklist pós-boot, teste A/B sem reflashear e rollback ao Stock (< 2 min). | Instalar no roteador físico com segurança ou reverter para o OpenWrt Stock. |
| **[07 — Registro de Decisões (ADR)](07-registro-de-decisoes.md)** | Os 10 problemas reais pegos antes do hardware físico (incluindo `umask 077` soft-brick, `apk-tools 3.0`, `GetABISuffix`, `zstd --long=26`, `llvm-bpf`, `CONFIG_AUTOREMOVE`), commits e backlog futuro. | Consultar o histórico técnico, evitar regressões e planejar próximas versões. |

---

## Trilhas Rápidas por Perfil

- **Quero instalar ou testar no meu roteador com segurança:**
  [`03-hardware-e-modelos.md`](03-hardware-e-modelos.md) -> [`06-flash-backup-e-rollback.md`](06-flash-backup-e-rollback.md)
- **Quero compilar offline no meu Mac ou Linux e gerar meu modelo:**
  [`04-build-offline-e-release.md`](04-build-offline-e-release.md) -> [`03-hardware-e-modelos.md`](03-hardware-e-modelos.md)
- **Quero auditar os patches, segurança e provas reais de VM antes de confiar no binário:**
  [`01-arquitetura.md`](01-arquitetura.md) -> [`02-patches-cirurgicos.md`](02-patches-cirurgicos.md) -> [`05-validacao-vm-e-qa.md`](05-validacao-vm-e-qa.md) -> [`07-registro-de-decisoes.md`](07-registro-de-decisoes.md)

---

## Arquivos-Chave de Referência no Repositório

- Versão upstream pinada: [`upstream.env`](../upstream.env)
- Manifesto de patches: [`patches/manifest.yaml`](../patches/manifest.yaml)
- Container de build offline (ARM64/x86_64): [`Dockerfile.builder`](../Dockerfile.builder)
- Scripts principais: [`scripts/build-core-local.sh`](../scripts/build-core-local.sh), [`scripts/build-model-local.sh`](../scripts/build-model-local.sh), [`scripts/publish-local-release.sh`](../scripts/publish-local-release.sh), [`scripts/setup-signing-key.sh`](../scripts/setup-signing-key.sh)
- Configurações de build: [`configs/w6x-test.diffconfig`](../configs/w6x-test.diffconfig), [`configs/filogic.diffconfig`](../configs/filogic.diffconfig), [`configs/armsr-vm-test.diffconfig`](../configs/armsr-vm-test.diffconfig)
