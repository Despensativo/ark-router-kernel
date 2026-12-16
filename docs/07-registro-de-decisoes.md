# 07 — Registro Técnico de Decisões e Correções (ADR & Lições)

Este registro documenta as decisões de engenharia e os **10 problemas reais descobertos e resolvidos durante a construção, auditoria estática e validação em VM QEMU ARM64** — todos eliminados **antes** de gravar o firmware em hardware físico.

---

## 1. Bugs Críticos Evitados Antes do Hardware Físico

| # | Severidade | Problema Encontrado | Causa-Raiz | Correção Permanente (Commit) |
| :---: | :---: | :--- | :--- | :--- |
| **1** | **CRÍTICA (Soft-Brick)** | VM QEMU travava no boot em `procd: - ubus -` (`ubusd` retornando exit `127` / `EACCES`) e `uhttpd` retornava `HTTP 403 Forbidden` no LuCI. | `Dockerfile.builder` (`ark-entrypoint.sh`) executava `umask 077` ao copiar `private-key.pem` e não restaurava `umask 022` antes de `exec gosu`. O `git clone` criou `/sbin`, `/bin`, `/etc/init.d`, `/www` e `/usr/share/luci` com `0700` (`drwx------`), bloqueando `uid=81` (`ubus`) e `uhttpd`. | Restaurado `umask 022` no entrypoint e em `build-core-local.sh`; limpeza forçada de `.pkgdir`/`base-files` antigos; adicionada **trava automática `unsquashfs4 -ll`** no passo `[6/6]` que falha o build se existir qualquer `0700` fora de `/root` e `/etc/ssl/private` ou `0600`/`0700` em `/www` e `/usr/share/{luci,rpcd,ucode}` (`611ac44`, `[AL-ARK-036]`). |
| **2** | **CRÍTICA (Kernel Link)** | `nft_flow_offload.ko` falharia ao carregar símbolo `nf_flow_sqm_compat` no Linux `6.12`. | No Linux `6.18` (origem `pesa1234`), `nf_flow_table_path.c` fica dentro de `nf_flow_table.ko`; no `6.12`, `nft_flow_offload.ko` é módulo separado e exige export explícito. | Adicionado `EXPORT_SYMBOL_GPL(nf_flow_sqm_compat);` em `nf_flow_table_core.c` no patch `999-714` e comprovado com `modprobe` ao vivo na VM (`5df53bc`). |
| **3** | **CRÍTICA (Stage 2)** | `ImageBuilder` falhava ao instalar `luci-app-ark-router-*.apk` com `No such file or directory`. | `apk-tools 3.0.8` indexa apenas `name` + `version` no `packages.adb` e exige estritamente arquivos `<name>-<version>.apk` (e o flavor `lite` tem nome de pacote `luci-app-ark-router`, não `-lite`). | Baixados/stageados os arquivos versionados (`luci-app-ark-router-full-<ver>.apk` e `luci-app-ark-router-<ver>.apk`) com `ark_pkg_name()` + resolver via `apk adbdump` (`d989552`, `f75c3b3`). |
| **4** | **ALTA (ImageBuilder)** | `ImageBuilder` padrão (`CONFIG_IB=y` sem `STANDALONE`) tentava baixar `kmods` do CDN oficial `downloads.openwrt.org` (com `vermagic` stock incompatível). | `target/imagebuilder/Makefile` copia só `base-files`/`libc`/`kernel` para `packages/` e mantém URLs de target em `repositories`. | Todos os `kmods` e pacotes de target compilados são embutidos em `ImageBuilder/packages/` e as linhas `/targets/mediatek/filogic/` são removidas de `repositories` (`d989552`, `001558d`). |
| **5** | **ALTA (OpenWrt 25.12.6 Upstream Bug)** | `make image` no `ImageBuilder` falhava ao resolver pacotes com múltiplas tags ABI (`Tags: openwrt:abiversion=... openwrt:section=...`). | Bug no `Makefile` upstream do `ImageBuilder` `25.12.6`: `awk -F= '{print $2}'` capturava texto após o primeiro `=`. | Patch cirúrgico no `ImageBuilder/Makefile` durante `[4/6]` substituindo por `grep -oE 'openwrt:abiversion=[^[:space:]]+' \| head -n 1 \| cut -d= -f2` (`2266b5f`). |
| **6** | **ALTA (Compatibilidade `tar`)** | `tar --zstd -xf` padrão falhava ao extrair o `ImageBuilder` (`Window size larger than maximum: 2147483648 > 134217728`). | Compressão com `zstd --long=31` (janela de 2 GiB) excede o limite padrão de 128 MiB do decoder `zstd`. | Reduzido para `zstd -T0 --long=26 -6` (janela de 64 MiB), validado com `tar --zstd -tf` padrão (`e15750e`). |
| **7** | **ALTA (Desempenho / OOM)** | `make -j8` estourava 12 GiB de RAM compilando `tools/llvm-bpf` (`LLVM 21.1.6`) e caía silenciosamente no fallback `make -j1 V=s` (1 núcleo = 3–4 horas). | `CONFIG_BPF_TOOLCHAIN_BUILD_LLVM` compilava 3.871 arquivos C++ do LLVM do zero; `\|\| make -j1 V=s` degradava o build inteiro. | Ativado `CONFIG_BPF_TOOLCHAIN_HOST=y` usando Clang/LLVM 18.1.3 nativo do Ubuntu 24.04 (`0 s` de build) e removido o fallback silencioso `-j1` (`7841f3e`). |
| **8** | **ALTA (Disco / Inodes)** | Build `filogic` completo esgotou 3,93 milhões de inodes ext4 em `63/87` variantes do `uboot-mediatek` e copiou 6,8 GB de kernel 182x para initramfs não usados. | `CONFIG_AUTOREMOVE` desligado e `CONFIG_TARGET_MULTI_PROFILE=y` ligando implicitamente `CONFIG_TARGET_ALL_PROFILES=y`. | Ativados `CONFIG_AUTOREMOVE=y`, `# CONFIG_TARGET_ALL_PROFILES is not set` e `# CONFIG_MAKE_TOOLCHAIN is not set`; disco estabilizou em ~32% (`001558d`, `48d0c7a`, `34616c5`). |
| **9** | **MÉDIA (Paridade W6x)** | `block-mount` e 6 `kmods` USB/FS faltavam para espelhar 100% o ambiente de produção do W6x. | No OpenWrt `25.12.6`, `block-mount` mora em `targets/mediatek/filogic/packages/` (removido do CDN no passo `[4/6]`) e precisa ser compilado no Stage 1. | Adicionados `CONFIG_PACKAGE_block-mount=m` + os 6 `kmods` USB/FS em `configs/w6x-test.diffconfig` e criado `presets/w6x-73-1-complete.pkgs` atingindo **200/200 (100%)** de paridade (`611ac44`). |
| **10** | **MÉDIA (Docker ARM64)** | `Dockerfile.builder` falharia em Apple Silicon ARM64 com `gcc-multilib` inexistente e `vermagic` poderia cruzar alvos após compilar `armsr/armv8`. | `gcc-multilib` existe apenas em `amd64`; `find staging_dir/target-*` poderia pegar `target-aarch64_generic_musl` em vez de `cortex-a53`. | Instalação de `gcc-multilib` condicional a `amd64` (`d989552`) e resolução de `kernel.version` priorizando `target-aarch64_cortex-a53_*` (`611ac44`). |

---

## 2. Histórico Resumido de Commits (`ark-router-kernel`)

| Commit | Marco |
| :--- | :--- |
| `5df53bc` | Estrutura inicial *thin builder* OpenWrt `v25.12.6` / Linux `6.12.112` com os 12 patches cirúrgicos verificados. |
| `d989552` | Builder 100% offline (`Dockerfile.builder` ARM64/x86_64, `build-core-local.sh`, `publish-local-release.sh`), `ImageBuilder` autocontido e workflows travados em `workflow_dispatch`. |
| `8701399` | Chave pública ECDSA `files-common/etc/apk/keys/ark-kernel.pem` commitada (privada estritamente local/gitignored). |
| `f75c3b3` | Correções de auditoria Fase A (`apk-tools 3.0` versionado, remoção de `tc-tiny` em 16 MB, limpeza `kmod-bridger`, guarda da chave pública). |
| `7841f3e` | `CONFIG_BPF_TOOLCHAIN_HOST=y` (LLVM 18 host) + remoção da armadilha `-j1`. |
| `001558d` | `CONFIG_AUTOREMOVE=y` + separação e assinatura ECDSA dos feeds R2 `kmods/` e `packages/` no layout OpenWrt 25.12. |
| `48d0c7a` / `34616c5` | Desativação de `TARGET_ALL_PROFILES` e `TARGET_PER_DEVICE_ROOTFS` no Stage 1. |
| `36306af` / `dcc5128` | Modo rápido `w6x` (`configs/w6x-test.diffconfig`) e extração canônica de `kernel.version`. |
| `2266b5f` / `0d45cbf` / `e15750e` | Patch `GetABISuffix` do `ImageBuilder`, `.dockerignore` e janela `zstd --long=26`. |
| `611ac44` | Fix `umask 022` + trava `unsquashfs4`, `block-mount` + 6 `kmods` USB/FS, preset `w6x-73-1-complete.pkgs` (200/200 paridade W6x). |

---

## 3. Melhorias Futuras Mapeadas (Backlog Não-Bloqueante)

1. **Validação ao vivo em hardware físico (`Acer W6x`)**: medir Waveform Bufferbloat (cabo + Wi-Fi 5 GHz) e CPU por núcleo (`mpstat`) em `auto` vs. `off` (A/B) antes de gerar e publicar a release unificada `pilot`/`flagship` (182 perfis Filogic).
2. **Aposentadoria no OpenWrt `v25.12.7`**: remover `625-v7.4-pppoe` e `001-sysupgrade-keep-changed-apk-conffiles` assim que o bump `upstream.env` -> `v25.12.7` absorvê-los nativamente.
3. **Polimento menor no `luci-app-ark-router` (`v2.2.42`, observado na VM)**:
   - Em `system-hardware-sqm-audit`, exibir `"hybrid_flow_offload":"auto"` (em vez de `"0"`) quando a opção UCI ainda estiver vazia sob `sfo_post_ifb=1`.
   - Evitar log cosmético de `get_ifb_associated_with_if` ao demolir `ifb4*` antes de `/etc/init.d/sqm restart`.
4. **Opcional futuro (Full Cone NAT 1 sem fork de `fw4`)**: se houver demanda real por NAT 1 sem UPnP, avaliar empacotamento opt-in de `einat-ebpf` (`OFF` por padrão, ciente de que pausa o SFO pós-`ifb` enquanto ligado).
