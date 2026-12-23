# Índice Mestre — Documentação ARK Router Kernel

Toda a documentação técnica do **ARK Router Kernel (`25.12.7-ark7`)** está dividida em 10 documentos temáticos + especificação legível por IA ([`AGENTS.md`](../AGENTS.md)), curtos e independentes, organizados na ordem natural de leitura (da arquitetura até o flash anti-brick, instalação do zero, portabilidade e o estudo profundo sobre PPPoE/filas/bufferbloat).

---

## Mapa Completo da Documentação

| Documento | Foco Principal | Quando Ler |
| :--- | :--- | :--- |
| **[01 — Arquitetura](01-arquitetura.md)** | Modelo *Thin Builder*, separação Stock vs. ARK Turbo Kernel (`v2.2.41+`), contrato `/sys/kernel/ark_caps`, feed híbrido ECDSA no GitHub Pages e exclusões deliberadas. | Entender **como** tudo se encaixa sem conflitar com o OpenWrt oficial nem com o `luci-app-ark-router`. |
| **[02 — Patches Cirúrgicos](02-patches-cirurgicos.md)** | Catálogo detalhado dos **31 patches de kernel do `ark7`** (19 genéricos + 12 Filogic, `0 fuzz`) + **14 patches `mt76 -r5` Wi-Fi 6**, adaptações para Linux `6.12.122`, fluxo SFO pós-`ifb` e critérios de aposentadoria. | Auditar cada linha não-stock aplicada ao kernel ou preparar um bump de versão do OpenWrt. |
| **[03 — Hardware e Modelos](03-hardware-e-modelos.md)** | Matriz de compatibilidade (`182` perfis `mediatek/filogic`), Tiers (`0`, `1A`, `1B`, Lab 16 MB, Hard Skip APs), `diffconfigs`, presets e orçamento de Flash no W6x. | Saber se um roteador se beneficia do kernel customizado e qual preset escolher. |
| **[04 — Build Offline e Release](04-build-offline-e-release.md)** | Setup Apple Silicon (Colima/Docker) e Linux nativo, chaves ECDSA, modos `w6x` / `w6x-complete` / `pilot` / `flagship`, `ImageBuilder` (~60 s) e publicação via GitHub Pages + Releases com 0 min de Actions. | Compilar, assinar, empacotar e publicar artefatos localmente offline. |
| **[05 — Validação em VM e QA](05-validacao-vm-e-qa.md)** | Protocolo reproduzível em QEMU ARM64 HVF (`armsr/armv8`) e evidências reais (`ark1`/`ark2` histórico + certificação **`ark6`** em VM, `W6x` e `WR3000 v1`, `99,78%` offload pós-`ifb`, trava `unsquashfs4`). | Verificar provas reais de estabilidade antes de tocar em roteador físico ou repetir o QA após mudanças. |
| **[06 — Flash, Backup e Rollback](06-flash-backup-e-rollback.md)** | Runbook anti-brick completo: pré-check nativo `check.sh`, backup pré-flash (MTD/EEPROM/UBI/configs), `sysupgrade -v` (`Keep Settings`), checklist pós-boot, teste A/B sem reflashear e rollback ao Stock (< 2 min). | Instalar no roteador físico com segurança ou reverter para o OpenWrt Stock. |
| **[07 — Registro de Decisões (ADR)](07-registro-de-decisoes.md)** | Problemas reais pegos antes do hardware físico (`umask 077`, `apk-tools 3.0`, `GetABISuffix`, `zstd --long=26`, `llvm-bpf`, `rx_dim_max_us=0`), commits e backlog futuro. | Consultar o histórico técnico, evitar regressões e planejar próximas versões. |
| **[08 — Portar para Outros Dispositivos & `kmods`](08-portar-outros-dispositivos.md)** | Lógica passo a passo para aplicar os 16 patches universais (`generic-only`) em qualquer target OpenWrt `25.12.6` (`x86_64`, NanoPi, RPi, Qualcomm, W6x `-ubootmod`), como funciona o `vermagic` e quando recompilar `kmods` ausentes. | Rodar o ARK Kernel em outro roteador/arquitetura ou adicionar um `kmod-*` que não exista no feed publicado. |
| **[09 — Estudo Profundo: PPPoE, Filas & Bufferbloat](09-estudo-pppoe-filas-e-bufferbloat.md)** | Por que provedores ainda usam PPPoE (economia BNG/RADIUS/CoA), física do colapso RSS `0x8864` e `qdisc_lock`, comparação com IPoE/DOCSIS/VPN/Wi-Fi, setores impactados e matriz de escolha da melhor fila. | Entender a causa-raiz do gargalo de internet/jogos/streaming e escolher entre Stock, `CAKE (cake_mq)` ou `HFSC + fq_codel`. |
| **[10 — Guia de Instalação do Zero (`v3.0` + `ark7`)](10-guia-instalacao-do-zero-v3.md)** | Passo a passo completo para roteador novo OEM (W6x & WR3000), OpenWrt `25.12.7` → ROM `ark7`, **só Painel ARK v3.0** sobre kernel stock, AP Mesh e comparativo Stock vs `ark7`. | Instalar do zero em qualquer cenário sem risco de brick. |
| **[`AGENTS.md`](../AGENTS.md)** | Especificação estruturada para agentes de IA (invariantes, árvore de decisão `generic-only` vs `target-filogic`, tabela `arch_pkg`, gates `unsquashfs4` e regras anti-brick). | Permitir que qualquer assistente de IA replique ou porte o kernel com segurança para outro modelo. |

---

## Trilhas Rápidas por Perfil

- **Quero checar e instalar no meu roteador sem risco de brick:**
  [`06-flash-backup-e-rollback.md`](06-flash-backup-e-rollback.md) -> [`03-hardware-e-modelos.md`](03-hardware-e-modelos.md)
- **Quero usar em outro modelo/arquitetura ou preciso de um `kmod-*` que falta no feed:**
  [`08-portar-outros-dispositivos.md`](08-portar-outros-dispositivos.md) -> [`04-build-offline-e-release.md`](04-build-offline-e-release.md)
- **Quero auditar os patches, segurança e provas reais de VM/hardware antes de confiar no binário:**
  [`01-arquitetura.md`](01-arquitetura.md) -> [`02-patches-cirurgicos.md`](02-patches-cirurgicos.md) -> [`05-validacao-vm-e-qa.md`](05-validacao-vm-e-qa.md) -> [`07-registro-de-decisoes.md`](07-registro-de-decisoes.md)

---

## Arquivos-Chave de Referência no Repositório

- Pré-check anti-brick (somente leitura no roteador): [`scripts/ark-kernel-check.sh`](../scripts/ark-kernel-check.sh) (`https://despensativo.github.io/ark-router-kernel/check.sh`)
- Versão upstream pinada & feed base: [`upstream.env`](../upstream.env)
- Manifesto de patches: [`patches/manifest.yaml`](../patches/manifest.yaml)
- Container de build offline (ARM64/x86_64): [`Dockerfile.builder`](../Dockerfile.builder)
- Scripts principais: [`scripts/build-core-local.sh`](../scripts/build-core-local.sh), [`scripts/build-model-local.sh`](../scripts/build-model-local.sh), [`scripts/publish-local-release.sh`](../scripts/publish-local-release.sh), [`scripts/setup-signing-key.sh`](../scripts/setup-signing-key.sh)
- Configurações de build: [`configs/w6x-test.diffconfig`](../configs/w6x-test.diffconfig), [`configs/filogic.diffconfig`](../configs/filogic.diffconfig), [`configs/armsr-vm-test.diffconfig`](../configs/armsr-vm-test.diffconfig)
