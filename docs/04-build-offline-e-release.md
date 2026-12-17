# 04 — Guia de Build 100% Offline, Assinatura e Publicação

O pipeline do **ARK Router Kernel** foi projetado para rodar **100% localmente offline** (no macOS Apple Silicon via container Linux *case-sensitive*, ou direto em Linux nativo), sem depender de minutos de GitHub Actions nem gerar custos de CI. O GitHub (e opcionalmente Cloudflare R2) é usado **somente** para hospedar artefatos já compilados, assinados e auditados.

---

## 1. Pré-Requisitos do Ambiente

### macOS Apple Silicon (`arm64`)
O APFS padrão do macOS é *case-insensitive*, enquanto o sistema de build do OpenWrt exige filesystem *case-sensitive* (`ext4`). O container [`Dockerfile.builder`](../Dockerfile.builder) resolve isso nativamente em ARM64 via Colima + Docker (ou OrbStack / Podman):

```sh
# 1. Instalar Colima + Docker CLI (gratuito, nativo Apple Silicon)
brew install colima docker

# 2. Subir VM Linux case-sensitive com 8 CPUs, 12 GiB RAM e 60 GiB ext4
colima start --cpu 8 --memory 12 --disk 60 --vm-type vz --mount-type virtiofs

# 3. Confirmar runtime ativo
docker info | grep -E "Architecture|CPUs|Total Memory"
```

### Linux Nativo (`x86_64` ou `aarch64`)
[`scripts/build-core-local.sh`](../scripts/build-core-local.sh) detecta `uname -s == Linux` e executa diretamente no host (sem precisar de Docker), bastando ter as dependências listadas em [`Dockerfile.builder`](../Dockerfile.builder) (`build-essential`, `clang`, `llvm`, `lld`, `ccache`, `zstd`, `swig`, `python3-setuptools`, `libncurses-dev`, `libssl-dev`, `zlib1g-dev`, `libelf-dev`, etc.).

---

## 2. Chave de Assinatura ECDSA (`apk-tools 3.0`)

Executar **apenas 1 vez** (ou ao rotacionar chaves):

```sh
sh scripts/setup-signing-key.sh
```

- **Chave pública (segura para commitar):** `files-common/etc/apk/keys/ark-kernel.pem` (`0644`) — embutida em `/etc/apk/keys/ark-kernel.pem` na ROM de toda imagem gerada.
- **Chave privada (NUNCA commitar!):** `private-key.pem` (`0600`, listada em `.gitignore` e `.dockerignore`).
  - Faça backup criptografado offline (Keychain / cofre de senhas / imagem criptografada).
  - Durante o build em container, o entrypoint copia a chave para `/tmp/.ark-sign.pem` (`0600`), assina o Stage 1 + índices `packages.adb` e o `trap cleanup_secrets` apaga imediatamente qualquer cópia de `/work/openwrt-*/private-key.pem` e `/tmp/.ark-sign.pem` ao terminar ou em caso de interrupção.

---

## 3. Modos de Compilação (`scripts/build-core-local.sh`)

```sh
# 1) Teste rápido focado no Acer W6x (preset genérico router-full, ~3–5 min com cache)
sh scripts/build-core-local.sh w6x

# 2) Espelho completo de produção do Acer W6x (307 pacotes, 100% paridade com setup completo)
ARK_LOCAL_APK_DIR="/caminho/para/luci-app-ark-router/dist" \
  sh scripts/build-core-local.sh w6x-complete

# 3) Release piloto unificada Filogic (~1.106 kmods + W6x + Flint 2 + Cudy WR3000 16 MB)
sh scripts/build-core-local.sh pilot

# 4) Release completa com os 10 modelos flagship (presets/flagship-models.json)
sh scripts/build-core-local.sh flagship

# Opcional: gerar imagens sem pré-instalar a UI do ARK Router
sh scripts/build-core-local.sh pilot --no-ark-ui
```

### Etapas Automáticas Executadas pelo Script (`[1/6]` a `[6/6]`)
1. **`[1/6]` Checkout & Hygiene:** clona/valida `OPENWRT_SHA` em `/work/openwrt-v25.12.6`, normaliza permissões (`umask 022`) e limpa artefatos `base-files` antigos.
2. **`[2/6]` Patches Cirúrgicos:** executa [`scripts/apply-patches.sh`](../scripts/apply-patches.sh) com verificação estrita.
3. **`[3/6]` Compilação:** atualiza feeds, ativa `CONFIG_BPF_TOOLCHAIN_HOST=y` (Clang/LLVM 18 do container, pulando a compilação do `llvm-bpf` de 3.871 arquivos C++), `CONFIG_CCACHE=y` e `CONFIG_AUTOREMOVE=y` (evita esgotamento de inodes ext4 em `uboot-mediatek`), e compila com `make -j"$(nproc)" V=sc`.
4. **`[4/6]` Feeds Assinados & ImageBuilder Autocontido:**
   - Extrai `KVER_FULL` e `VERMAGIC` do `staging_dir/target-aarch64_cortex-a53_*/kernel.version`.
   - Separa `kmods/<kver>-1-<vermagic>/` e `packages/`, gera `packages.adb` assinados por ECDSA + `index.json` e apaga `private-key.pem` imediatamente.
   - Embute todos os `.apk` compilados em `ImageBuilder/packages/`, remove URLs `/targets/mediatek/filogic/` de `repositories`, aplica o fix de multi-tag `GetABISuffix`, injeta `ark-files/` (`ark-kernel.pem`, `distfeeds.list`, `/usr/lib/ark-kernel/caps`) e compacta o `ImageBuilder` com `zstd -T0 --long=26 -6` (compatível com `tar --zstd -xf` padrão sem flags extras).
5. **`[5/6]` Montagem das Imagens:** inclui os `.apk` versionados do `luci-app-ark-router` (`luci-app-ark-router-full-<ver>.apk` ou `luci-app-ark-router-<ver>.apk`, conferidos via `sha256sum` ou `ARK_LOCAL_APK_DIR`) e monta os `.bin`/`.itb`.
6. **`[6/6]` Gate Anti-Soft-Brick & `SHA256SUMS`:**
   - Extrai a SquashFS de cada `*-sysupgrade.bin` e executa `unsquashfs4 -ll`.
   - **Bloqueia o build** se existir qualquer diretório `0700` fora de `/root` e `/etc/ssl/private`, ou qualquer arquivo `0600`/`0700` em `/www`, `/usr/share/{luci,rpcd,ucode}`, `/etc/apk/keys` ou `/etc/{passwd,group,openwrt_release}`.
   - Gera `build-meta.env` e valida `SHA256SUMS`.

---

## 4. Gerar Imagem para Qualquer Outro dos 182 Modelos Filogic (~60 s)

Com o tarball `ark-imagebuilder-*.tar.zst` em mãos (sem recompilar kernel):

```sh
sh scripts/build-model-local.sh \
  out/25.12.6-ark2-w6x-complete/release/ark-imagebuilder-25.12.6-ark2-w6x-complete-mediatek-filogic.Linux-aarch64.tar.zst \
  glinet_gl-mt6000 \
  router-full
```

*(Atenção à arquitetura do host do `ImageBuilder`: um tarball `.Linux-aarch64.tar.zst` roda em Linux ARM64 / Apple Silicon Docker; um `.Linux-x86_64.tar.zst` roda em Linux x86_64 / WSL2.)*

---

## 5. Publicação Offline (GitHub Pages Nativo + Releases, Zero Minutos de Actions)

Somente após validar o firmware em VM e hardware piloto:

```sh
# 1. Dry-run para conferir arquivos, SHA256SUMS, kmods-list.txt e comandos
sh scripts/publish-local-release.sh 25.12.6-ark2-w6x-complete --sync-gh-pages --dry-run

# 2. Publicar feed assinado nativo no GitHub Pages (gh-pages) + GitHub Release (RECOMENDADO — custo zero)
sh scripts/publish-local-release.sh 25.12.6-ark2-w6x-complete --sync-gh-pages

# 3. Opcional: espelhar também em Cloudflare R2 próprio
R2_ENDPOINT="https://<account>.r2.cloudflarestorage.com" R2_BUCKET="ark-kernel-pkgs" \
  sh scripts/publish-local-release.sh 25.12.6-ark2-w6x-complete --sync-gh-pages --sync-r2
```

O `--sync-gh-pages` atualiza o branch `gh-pages` localmente via `git worktree` (zero minutos de GitHub Actions) publicando:
- O feed assinado `targets/<target>/<subtarget>/{kmods,packages}/packages.adb` + `.apk`;
- `kmods-list.txt` (usado pelo `check.sh` para auditar os `kmod-*` instalados no roteador do usuário);
- `check.sh` (`scripts/ark-kernel-check.sh`) e `catalog.txt` (usados pelo pré-check anti-brick).

### Política dos Workflows em `.github/workflows/`
Os 3 workflows (`build-core.yml`, `build-model.yml`, `check-upstream.yml`) são mantidos **estritamente em modo `workflow_dispatch` manual** — zero `schedule`, zero `push`, zero `pull_request` — servindo apenas como opção auxiliar caso algum colaborador queira compilar sob demanda em runner próprio ou fork.
