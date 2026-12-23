#!/bin/sh
# 100% Offline Local Builder for ARK Router Kernel (OpenWrt 25.12.x / Linux 6.12).
# Runs natively on Linux, or inside a case-sensitive Linux container (Docker/Colima/OrbStack/Podman)
# on macOS Apple Silicon (native arm64, zero GitHub Actions dependence, zero cost).
#
# Usage:
#   sh scripts/build-core-local.sh [w6x|w6x-complete|wr3000|filogic-16mb|pilot|flagship] [--no-ark-ui]
#
# Modes:
#   w6x                : Fast single-profile validation build (acer_predator-w6x-stock + required kmods ONLY, BTF=y)
#   w6x-complete       : Full live-mirror build for acer_predator-w6x-stock (w6x-73-1-complete, BTF=y)
#   wr3000             : Fast single-profile 16 MB SPI-NOR build (cudy_wr3000-v1, wr3000-v1.diffconfig, BTF=n)
#   filogic-16mb       : Unified 16 MB SPI-NOR build (configs/filogic-16mb.diffconfig, BTF=n, ALL_KMODS + ImageBuilder)
#   pilot    (default) : Builds >= 32 MB BTF=y core (acer_predator-w6x-stock, glinet_gl-mt6000) AND chains
#                        filogic-16mb (BTF=n, configs/filogic-16mb.diffconfig) for cudy_wr3000-v1 (unless ARK_SKIP_16MB=1)
#   flagship           : Builds >= 32 MB flagship profiles (BTF=y) AND chains filogic-16mb (BTF=n) for 16 MB profiles
set -eu

MODE="${1:-pilot}"
INCLUDE_ARK_UI=1
for arg in "$@"; do
	[ "$arg" = "--no-ark-ui" ] && INCLUDE_ARK_UI=0
done

SCRIPT_DIR="$(CDPATH='' cd -- "$(dirname "$0")" && pwd)"
REPO_DIR="$(CDPATH='' cd -- "$SCRIPT_DIR/.." && pwd)"
# shellcheck source=../upstream.env
. "$REPO_DIR/upstream.env"
# shellcheck source=./lib-build-helpers.sh
. "$SCRIPT_DIR/lib-build-helpers.sh"

if [ -n "${ARK_RELEASE_TAG:-}" ]; then
	REL_TAG="$ARK_RELEASE_TAG"
elif [ "$MODE" = "w6x" ]; then
	REL_TAG="${OPENWRT_RELEASE}-${ARK_KERNEL_REV}-w6x"
elif [ "$MODE" = "w6x-complete" ]; then
	REL_TAG="${OPENWRT_RELEASE}-${ARK_KERNEL_REV}-w6x-complete"
elif [ "$MODE" = "wr3000" ]; then
	REL_TAG="${OPENWRT_RELEASE}-${ARK_KERNEL_REV}-wr3000"
elif ark_is_16mb_target "$MODE" "$MODE"; then
	REL_TAG="${OPENWRT_RELEASE}-${ARK_KERNEL_REV}-16mb"
else
	REL_TAG="${OPENWRT_RELEASE}-${ARK_KERNEL_REV}"
fi
FEED_BASE="${ARK_KMOD_FEED_BASE_OVERRIDE:-$ARK_KMOD_FEED_BASE}"
PRIV_KEY="${ARK_SIGN_PRIV_KEY:-$REPO_DIR/private-key.pem}"

[ -f "$PRIV_KEY" ] || {
	echo "ERROR: Signing key not found at $PRIV_KEY" >&2
	echo "Run 'sh scripts/setup-signing-key.sh' (or set ARK_SIGN_PRIV_KEY=/path/to/private-key.pem) first." >&2
	exit 1
}

# If running on macOS (or outside Linux container), delegate transparently into case-sensitive Linux container
if [ "$(uname -s)" != "Linux" ] && [ "${ARK_INSIDE_CONTAINER:-0}" != "1" ]; then
	CTR=""
	if command -v docker >/dev/null 2>&1 && docker info >/dev/null 2>&1; then
		CTR="docker"
	elif command -v podman >/dev/null 2>&1 && podman info >/dev/null 2>&1; then
		CTR="podman"
	else
		echo "ERROR: macOS APFS is case-insensitive; OpenWrt requires a case-sensitive Linux container/VM." >&2
		echo "Install and start Colima + Docker (free, native Apple Silicon):" >&2
		echo "  brew install colima docker && colima start --cpu 8 --memory 12 --disk 60" >&2
		echo "Or OrbStack (free personal): brew install --cask orbstack" >&2
		exit 2
	fi

	HOST_UID="$(id -u)"
	HOST_GID="$(id -g)"
	echo "[INFO] Building local container image ark-kernel-builder:24.04 via $CTR (uid=$HOST_UID) ..."
	"$CTR" build \
		--build-arg BUILDER_UID="$HOST_UID" \
		--build-arg BUILDER_GID="$HOST_GID" \
		-t ark-kernel-builder:24.04 \
		-f "$REPO_DIR/Dockerfile.builder" "$REPO_DIR"

	mkdir -p "$REPO_DIR/out/$REL_TAG"
	set -- sh /repo/scripts/build-core-local.sh "$MODE"
	[ "$INCLUDE_ARK_UI" = "0" ] && set -- "$@" --no-ark-ui

	LOCAL_APK_MOUNT=""
	if [ -n "${ARK_LOCAL_APK_DIR:-}" ] && [ -d "$ARK_LOCAL_APK_DIR" ]; then
		LOCAL_APK_MOUNT="$ARK_LOCAL_APK_DIR"
	fi
	EXTRA_FILES_MOUNT=""
	if [ -n "${ARK_EXTRA_FILES_DIR:-}" ] && [ -d "$ARK_EXTRA_FILES_DIR" ]; then
		EXTRA_FILES_MOUNT="$ARK_EXTRA_FILES_DIR"
	fi

	echo "[INFO] Launching offline OpenWrt build in case-sensitive volume (ark-kernel-work-vol) ..."
	TTY_FLAG=""
	[ -t 0 ] && [ -t 1 ] && TTY_FLAG="-t"
	set -- \
		-e ARK_INSIDE_CONTAINER=1 \
		-e ARK_RELEASE_TAG="$REL_TAG" \
		-e ARK_KMOD_FEED_BASE_OVERRIDE="$FEED_BASE" \
		-e ARK_SKIP_16MB="${ARK_SKIP_16MB:-0}" \
		-e ARK_KERNEL_HZ250="${ARK_KERNEL_HZ250:-1}" \
		-e ARK_EMBED_LOCAL_KMOD_FEED="${ARK_EMBED_LOCAL_KMOD_FEED:-1}" \
		-e ARK_BUNDLE_LEGACY_EINAT="${ARK_BUNDLE_LEGACY_EINAT:-0}" \
		-v "$REPO_DIR:/repo:ro" \
		-v "$PRIV_KEY:/run/secrets/private-key.pem:ro" \
		-v "$REPO_DIR/out:/out" \
		-v ark-kernel-work-vol:/work \
		-v ark-kernel-ccache-vol:/ccache
	if [ -n "$LOCAL_APK_MOUNT" ]; then
		set -- "$@" -e ARK_LOCAL_APK_DIR=/ark-apks -v "$LOCAL_APK_MOUNT:/ark-apks:ro"
	fi
	if [ -n "$EXTRA_FILES_MOUNT" ]; then
		set -- "$@" -e ARK_EXTRA_FILES_DIR=/extra-files -v "$EXTRA_FILES_MOUNT:/extra-files:ro"
	fi
	if [ -n "${ARK_MT76_FW_DIR:-}" ] && [ -d "$ARK_MT76_FW_DIR" ]; then
		set -- "$@" -e ARK_MT76_FW_DIR=/mt76-fw -v "$ARK_MT76_FW_DIR:/mt76-fw:ro"
	fi
	if [ "$INCLUDE_ARK_UI" = "0" ]; then
		# shellcheck disable=SC2086
		exec "$CTR" run --rm $TTY_FLAG "$@" ark-kernel-builder:24.04 sh /repo/scripts/build-core-local.sh "$MODE" --no-ark-ui
	else
		# shellcheck disable=SC2086
		exec "$CTR" run --rm $TTY_FLAG "$@" ark-kernel-builder:24.04 sh /repo/scripts/build-core-local.sh "$MODE"
	fi
fi

# --- Inside Linux (native or container) ---
umask 022
WORK_ROOT="${ARK_WORK_ROOT:-/work}"
OUT_ROOT="${ARK_OUT_ROOT:-/out}/${REL_TAG}"
REPO_RO="${ARK_REPO_DIR:-$REPO_DIR}"
[ -d /repo/patches ] && REPO_RO="/repo"
OWRT_DIR="$WORK_ROOT/openwrt-${OPENWRT_TAG}"
NPROC="$(nproc 2>/dev/null || echo 4)"

cleanup_secrets() {
	rm -f "$OWRT_DIR/private-key.pem" /tmp/.ark-sign.pem
}
trap cleanup_secrets EXIT INT TERM

rm -rf "$OUT_ROOT/release"
mkdir -p "$WORK_ROOT" "$OUT_ROOT/release" "$OUT_ROOT/r2"

echo "=== [1/6] Preparing OpenWrt ${OPENWRT_TAG} (${OPENWRT_SHA}) ==="
if [ ! -d "$OWRT_DIR/.git" ]; then
	git clone --depth=1 --branch "$OPENWRT_TAG" "$OPENWRT_REPO" "$OWRT_DIR"
fi
ACTUAL_SHA="$(git -C "$OWRT_DIR" rev-parse HEAD)"
if [ -n "${OPENWRT_SHA:-}" ] && [ "$ACTUAL_SHA" != "$OPENWRT_SHA" ]; then
	echo "ERROR: Expected SHA $OPENWRT_SHA, got $ACTUAL_SHA" >&2
	exit 1
fi
git -C "$OWRT_DIR" checkout -- .
git -C "$OWRT_DIR" clean -fd package/base-files package/kernel/mac80211/patches/subsys package/kernel/mt76/patches package/kernel/mt76/ark-fw-20260515 "target/linux/generic/backport-${LINUX_PATCHVER}" "target/linux/generic/hack-${LINUX_PATCHVER}" "target/linux/mediatek/patches-${LINUX_PATCHVER}" >/dev/null 2>&1 || true
# Guard against historical umask 077 checkouts/builds that leave /sbin, /bin or /etc 0700 inside base-files.apk (breaks ubusd on boot!)
if { [ -d "$OWRT_DIR/package/base-files/files/sbin" ] && [ "$(stat -c '%a' "$OWRT_DIR/package/base-files/files/sbin" 2>/dev/null || echo 755)" != "755" ]; } \
	|| find "$OWRT_DIR/package/base-files/files" -type d -perm 700 2>/dev/null | grep -q .; then
	echo "[FIX] Normalizing world-readable/traversable permissions in $OWRT_DIR (protecting private keys)..."
	chmod -R a+rX "$OWRT_DIR/package" "$OWRT_DIR/target" "$OWRT_DIR/include" "$OWRT_DIR/scripts" "$OWRT_DIR/feeds" 2>/dev/null || true
fi
# Always rebuild base-files & target rootfs staging cleanly under umask 022 (also ensures sysupgrade patch 001 is freshly packaged)
rm -rf "$OWRT_DIR"/build_dir/target-*/linux-mediatek_filogic/base-files \
	"$OWRT_DIR"/build_dir/target-*/root-mediatek \
	"$OWRT_DIR"/bin/targets/mediatek/filogic/packages/base-files-*.apk 2>/dev/null || true
# Clean any historical umask 077 .pkgdir directories (e.g. feeds/luci built before Dockerfile umask 022 fix)
for _bad_pkgdir in $(find "$OWRT_DIR"/build_dir/target-aarch64_cortex-a53_* -maxdepth 3 -name '.pkgdir' -type d 2>/dev/null || true); do
	if find "$_bad_pkgdir" -type d -perm 700 2>/dev/null | grep -q .; then
		_pkg_build="$(dirname "$_bad_pkgdir")"
		echo "[FIX] Removing stale umask-077 package build dir: $_pkg_build"
		rm -rf "$_pkg_build"
	fi
done

echo "=== [2/6] Applying ARK Router Kernel surgical patch queue ==="
sh "$REPO_RO/scripts/apply-patches.sh" "$OWRT_DIR" target-filogic

if [ -n "${ARK_MT76_FW_DIR:-}" ] && [ -d "$ARK_MT76_FW_DIR" ]; then
	echo "[OK] Staging mt76 20260515 Wi-Fi firmware blobs from $ARK_MT76_FW_DIR ..."
	mkdir -p "$OWRT_DIR/package/kernel/mt76/ark-fw-20260515"
	cp -f "$ARK_MT76_FW_DIR"/mt798*.bin "$OWRT_DIR/package/kernel/mt76/ark-fw-20260515/"
	sed -i 's/^PKG_RELEASE:=4$/PKG_RELEASE:=5/' "$OWRT_DIR/package/kernel/mt76/Makefile"
	grep -q '^PKG_RELEASE:=5$' "$OWRT_DIR/package/kernel/mt76/Makefile" || {
		echo "FATAL: Failed to bump mt76 PKG_RELEASE to 5!" >&2
		exit 1
	}
	python3 - "$OWRT_DIR/package/kernel/mt76/Makefile" <<'PYMT'
import sys
path = sys.argv[1]
txt = open(path, "r", encoding="utf-8").read()
pairs = [
    (
        "define KernelPackage/mt7981-firmware/install\n",
        "\tcp -f $(CURDIR)/ark-fw-20260515/mt7981_*.bin $(1)/lib/firmware/mediatek/\n",
    ),
    (
        "define KernelPackage/mt7986-firmware/install\n",
        "\tcp -f $(CURDIR)/ark-fw-20260515/mt7986_*.bin $(1)/lib/firmware/mediatek/\n",
    ),
]
for header, inject in pairs:
    idx = txt.find(header)
    if idx < 0:
        raise SystemExit(f"FATAL: missing {header.strip()} in mt76/Makefile")
    end_idx = txt.find("\nendef", idx)
    if end_idx < 0:
        raise SystemExit(f"FATAL: missing endef after {header.strip()}")
    if inject not in txt[idx:end_idx]:
        txt = txt[:end_idx] + "\n" + inject.rstrip("\n") + txt[end_idx:]
open(path, "w", encoding="utf-8").write(txt)
PYMT
	MT76_STAMP="$( (cat "$OWRT_DIR/package/kernel/mt76/Makefile"; sha256sum "$OWRT_DIR"/package/kernel/mt76/patches/*.patch "$OWRT_DIR"/package/kernel/mt76/ark-fw-20260515/*.bin) | sha256sum | awk '{print $1}' )"
	LAST_MT76_STAMP="$(cat "$OWRT_DIR/.ark-last-mt76-stamp" 2>/dev/null || true)"
	if [ "$LAST_MT76_STAMP" != "$MT76_STAMP" ]; then
		echo "[INFO] mt76 patch/firmware stamp changed; cleaning stale mt76 build dirs for -r5 rebuild ..."
		rm -rf "$OWRT_DIR"/build_dir/target-*/linux-mediatek_filogic/mt76-* \
			"$OWRT_DIR"/staging_dir/target-*/stamp/.mt76_* \
			"$OWRT_DIR"/bin/targets/mediatek/filogic/packages/kmod-mt7* 2>/dev/null || true
		printf '%s\n' "$MT76_STAMP" > "$OWRT_DIR/.ark-last-mt76-stamp"
	fi
fi

echo "=== [3/6] Updating feeds, injecting signing key & compiling kernel + kmods + ImageBuilder (mode=$MODE) ==="
cd "$OWRT_DIR"
./scripts/feeds update -a
./scripts/feeds install -a
if [ "$MODE" = "w6x" ] || [ "$MODE" = "w6x-complete" ]; then
	DIFFCONFIG="$REPO_RO/configs/w6x-test.diffconfig"
elif [ "$MODE" = "wr3000" ]; then
	DIFFCONFIG="$REPO_RO/configs/wr3000-v1.diffconfig"
elif ark_is_16mb_target "$MODE" "$MODE"; then
	DIFFCONFIG="$REPO_RO/configs/filogic-16mb.diffconfig"
else
	DIFFCONFIG="$REPO_RO/configs/filogic.diffconfig"
fi
IS_BTF_BUILD=0
if grep -qx 'CONFIG_KERNEL_DEBUG_INFO_BTF=y' "$DIFFCONFIG"; then
	IS_BTF_BUILD=1
fi
echo "[INFO] Using diffconfig: $DIFFCONFIG (BTF=${IS_BTF_BUILD})"
cp -f "$DIFFCONFIG" .config
if [ -n "${CCACHE_DIR:-}" ]; then
	echo "CONFIG_DEVEL=y" >> .config
	echo "CONFIG_CCACHE=y" >> .config
	echo "CONFIG_CCACHE_DIR=\"${CCACHE_DIR}\"" >> .config
fi
umask 077
cp -f "$PRIV_KEY" private-key.pem
openssl ec -in private-key.pem -pubout -out public-key.pem
umask 022
chmod 644 public-key.pem
make defconfig
if [ "$IS_BTF_BUILD" = "0" ] && grep -qx 'CONFIG_KERNEL_DEBUG_INFO_BTF=y' .config; then
	echo "FATAL: CONFIG_KERNEL_DEBUG_INFO_BTF=y was unexpectedly enabled in 16 MB / non-BTF .config!" >&2
	exit 1
fi
# Clean stale target artifacts when switching build modes/revs (different vermagic or KERNEL_CFLAGS)
LAST_MODE="$(cat "$OWRT_DIR/.ark-last-mode" 2>/dev/null || true)"
if [ "$LAST_MODE" != "${MODE}:${REL_TAG}" ]; then
	make target/linux/clean
	rm -rf "$OWRT_DIR/bin/targets/mediatek/filogic" \
		"$OWRT_DIR"/build_dir/target-aarch64_cortex-a53_*/linux-mediatek_filogic/backports-* 2>/dev/null || true
fi
printf '%s\n' "${MODE}:${REL_TAG}" > "$OWRT_DIR/.ark-last-mode"
make target/linux/prepare V=s
make download -j8
make -j"$NPROC" V=sc

echo "=== [4/6] Extracting vermagic, signing R2 split feeds & baking self-contained custom ImageBuilder ==="
KERNEL_VER_FILE="$(find "$OWRT_DIR"/staging_dir/target-aarch64_cortex-a53_* -maxdepth 1 -type f -name 'kernel.version' 2>/dev/null | head -n 1)"
[ -n "$KERNEL_VER_FILE" ] || KERNEL_VER_FILE="$(find "$OWRT_DIR"/staging_dir/target-* -maxdepth 1 -type f -name 'kernel.version' | head -n 1)"
if [ -n "$KERNEL_VER_FILE" ] && [ -s "$KERNEL_VER_FILE" ]; then
	_kver_raw="$(tr -d ' \t\r\n' < "$KERNEL_VER_FILE")"
	KVER_FULL="${_kver_raw%%~*}"
	_kver_rest="${_kver_raw#*~}"
	VERMAGIC="${_kver_rest%%-*}"
else
	VERMAGIC_FILE="$(find "$OWRT_DIR"/build_dir/target-*/linux-mediatek_filogic -maxdepth 2 -type f -name '.vermagic' | head -n 1)"
	[ -n "$VERMAGIC_FILE" ] || {
		echo "ERROR: Could not locate kernel.version or .vermagic under $OWRT_DIR" >&2
		exit 1
	}
	KVER_FULL="$(basename "$(dirname "$VERMAGIC_FILE")" | sed 's/^linux-//')"
	VERMAGIC="$(tr -d ' \t\r\n' < "$VERMAGIC_FILE")"
fi
[ -n "$KVER_FULL" ] && [ -n "$VERMAGIC" ] || {
	echo "ERROR: Empty KVER_FULL='$KVER_FULL' or VERMAGIC='$VERMAGIC'" >&2
	exit 1
}
echo "[OK] Kernel=${KVER_FULL} | vermagic=${VERMAGIC}"

# OpenWrt 25.12 make world outputs both kmod-*.apk (~1,106) and target packages (~91) into bin/targets/<t>/<s>/packages/.
# Split into official OpenWrt CDN layout for R2: kmods/<kver>-1-<vermagic>/ and packages/, signing both packages.adb
# with private-key.pem BEFORE scrubbing private-key.pem from the tree.
TARGET_PKG_SRC="$OWRT_DIR/bin/targets/mediatek/filogic/packages"
R2_KMOD_DIR="$OUT_ROOT/r2/${REL_TAG}/targets/mediatek/filogic/kmods/${KVER_FULL}-1-${VERMAGIC}"
R2_PKG_DIR="$OUT_ROOT/r2/${REL_TAG}/targets/mediatek/filogic/packages"
rm -rf "$OUT_ROOT/r2/${REL_TAG}/targets/mediatek/filogic/kmods" "$R2_PKG_DIR"
mkdir -p "$R2_KMOD_DIR" "$R2_PKG_DIR"

for _apk in "$TARGET_PKG_SRC"/*.apk; do
	[ -f "$_apk" ] || continue
	case "$(basename "$_apk")" in
		kmod-*.apk) cp -f "$_apk" "$R2_KMOD_DIR/" ;;
		*)          cp -f "$_apk" "$R2_PKG_DIR/" ;;
	esac
done

APK_HOST="$OWRT_DIR/staging_dir/host/bin/apk"
for _feed_dir in "$R2_KMOD_DIR" "$R2_PKG_DIR"; do
	(
		cd "$_feed_dir"
		"$APK_HOST" mkndx \
			--root "$OWRT_DIR" \
			--keys-dir "$OWRT_DIR" \
			--allow-untrusted \
			--sign "$OWRT_DIR/private-key.pem" \
			--output packages.adb \
			*.apk
		"$APK_HOST" adbdump --format json packages.adb | \
			"$OWRT_DIR/scripts/make-index-json.py" -f apk -a "aarch64_cortex-a53" - > index.json
	)
done
KMOD_COUNT="$(find "$R2_KMOD_DIR" -maxdepth 1 -name '*.apk' | wc -l | tr -d ' ')"
TPKG_COUNT="$(find "$R2_PKG_DIR" -maxdepth 1 -name '*.apk' | wc -l | tr -d ' ')"
echo "[OK] Signed R2 feeds: kmods=${KMOD_COUNT} | target_pkgs=${TPKG_COUNT}"

# Scrub private key from OpenWrt tree immediately after Stage 1 & R2 index signing finish
rm -f "$OWRT_DIR/private-key.pem"

RAW_IB="$(find "$OWRT_DIR/bin/targets/mediatek/filogic" -maxdepth 1 -name '*imagebuilder*.tar.zst' | head -n 1)"
[ -n "$RAW_IB" ] || { echo "ERROR: ImageBuilder tarball not found!" >&2; exit 1; }

STAGE_IB="$WORK_ROOT/stage-ib"
rm -rf "$STAGE_IB"
mkdir -p "$STAGE_IB"
tar --zstd -xf "$RAW_IB" -C "$STAGE_IB"
IB_SUBDIR="$(find "$STAGE_IB" -mindepth 1 -maxdepth 1 -type d | head -n 1)"

# Bundle ALL custom kmods (~43 MB) & target packages inside ImageBuilder/packages/
# and remove upstream stock target/kmod URLs from repositories so ImageBuilder NEVER pulls wrong-vermagic kmods.
cp -f "$TARGET_PKG_SRC"/*.apk "$IB_SUBDIR/packages/"
rm -f "$IB_SUBDIR/packages/packages.adb"
if [ -f "$IB_SUBDIR/repositories" ]; then
	grep -v '/targets/mediatek/filogic/' "$IB_SUBDIR/repositories" > "$IB_SUBDIR/repositories.tmp" || true
	mv -f "$IB_SUBDIR/repositories.tmp" "$IB_SUBDIR/repositories"
fi

# Fix upstream OpenWrt 25.12.6 ImageBuilder GetABISuffix bug: multi-tag lines like
# "Tags: openwrt:abiversion=20201210 openwrt:section=libs" break "awk -F= '{print $2}'" into "20201210 openwrt:section".
if [ -f "$IB_SUBDIR/Makefile" ]; then
	python3 -c '
import pathlib, sys
p = pathlib.Path(sys.argv[1])
old = "grep openwrt:abiversion | awk -F= '\''{print $$2; exit}'\''"
new = "grep -oE '\''openwrt:abiversion=[^[:space:]]+'\'' | head -n 1 | cut -d= -f2"
txt = p.read_text()
if old in txt:
    p.write_text(txt.replace(old, new))
    print("[OK] Patched ImageBuilder GetABISuffix multi-tag parser")
' "$IB_SUBDIR/Makefile"
fi

# Inject ROM-only ark-files/ (ECDSA public key + hybrid distfeeds + fail-closed /usr/lib/ark-kernel/caps)
mkdir -p "$IB_SUBDIR/ark-files/etc/apk/keys" "$IB_SUBDIR/keys"
[ -d "$REPO_RO/files-common" ] && cp -a "$REPO_RO/files-common/." "$IB_SUBDIR/ark-files/"
cp -f "$OWRT_DIR/public-key.pem" "$IB_SUBDIR/ark-files/etc/apk/keys/ark-kernel.pem"
cp -f "$OWRT_DIR/public-key.pem" "$IB_SUBDIR/keys/ark-kernel.pem"
_embed_local_feed="${ARK_EMBED_LOCAL_KMOD_FEED:-1}"
if ark_is_16mb_target "$MODE" "$MODE"; then
	_embed_local_feed=0
	echo "[INFO] 16 MB SPI-NOR target ($MODE): disabling embedded /usr/share/ark-local-feed to preserve >= 2.4 MiB /overlay."
fi
ARK_EMBED_LOCAL_KMOD_FEED="$_embed_local_feed" sh "$REPO_RO/scripts/gen-distfeeds.sh" "$IB_SUBDIR/ark-files" "$REL_TAG" mediatek filogic aarch64_cortex-a53 "$KVER_FULL" "$VERMAGIC" "$FEED_BASE"
if [ "$_embed_local_feed" = "1" ]; then
	LOCAL_FEED_DIR="$IB_SUBDIR/ark-files/usr/share/ark-local-feed"
	mkdir -p "$LOCAL_FEED_DIR/kmods" "$LOCAL_FEED_DIR/packages"
	cp -f "$R2_KMOD_DIR"/* "$LOCAL_FEED_DIR/kmods/"
	cp -f "$R2_PKG_DIR"/* "$LOCAL_FEED_DIR/packages/"
	chmod 0755 "$IB_SUBDIR/ark-files/usr" \
		"$IB_SUBDIR/ark-files/usr/share" \
		"$LOCAL_FEED_DIR" \
		"$LOCAL_FEED_DIR/kmods" \
		"$LOCAL_FEED_DIR/packages"
	chmod 0644 "$LOCAL_FEED_DIR/kmods"/* "$LOCAL_FEED_DIR/packages"/*
	echo "[OK] Embedded signed offline APK feeds into /usr/share/ark-local-feed/ (kmods=${KMOD_COUNT}, pkgs=${TPKG_COUNT})"
fi

HOST_ARCH="$(uname -m)"
IB_OUT="ark-imagebuilder-${REL_TAG}-mediatek-filogic.Linux-${HOST_ARCH}.tar.zst"
tar -I "zstd -T0 --long=26 -6" -cf "$OUT_ROOT/release/$IB_OUT" -C "$STAGE_IB" "$(basename "$IB_SUBDIR")"

echo "=== [5/6] Assembling firmware images via custom ImageBuilder (mode=$MODE) ==="
ark_pkg_name() {
	case "$1" in
		full) echo "luci-app-ark-router-full" ;;
		ap)   echo "luci-app-ark-router-ap" ;;
		lite) echo "luci-app-ark-router" ;;
		*)    echo "$1" ;;
	esac
}

stage_local_apk() {
	_src="$1"
	_dst_dir="$2"
	_apk_bin="$IB_SUBDIR/staging_dir/host/bin/apk"
	_name=""
	_ver=""
	if [ -x "$_apk_bin" ]; then
		_dump="$("$_apk_bin" adbdump "$_src" 2>/dev/null | head -n 40 || true)"
		_name="$(printf '%s\n' "$_dump" | awk -F':' '/^[[:space:]]*name:[[:space:]]*/ { sub(/^[[:space:]]+/, "", $2); sub(/[[:space:]]+$/, "", $2); print $2; exit }')"
		_ver="$(printf '%s\n' "$_dump" | awk -F':' '/^[[:space:]]*version:[[:space:]]*/ { sub(/^[[:space:]]+/, "", $2); sub(/[[:space:]]+$/, "", $2); print $2; exit }')"
	fi
	if [ -n "$_name" ] && [ -n "$_ver" ]; then
		cp -f "$_src" "$_dst_dir/${_name}-${_ver}.apk"
		echo "[OK] Staged local APK as ${_name}-${_ver}.apk"
	else
		cp -f "$_src" "$_dst_dir/"
		echo "[OK] Staged local APK $(basename "$_src")"
	fi
}

ARK_APK_DIR="$WORK_ROOT/ark-apk"
rm -rf "$ARK_APK_DIR"
mkdir -p "$ARK_APK_DIR"
if [ "$INCLUDE_ARK_UI" = "1" ]; then
	if [ "$MODE" = "ap-16mb" ]; then
		NEED_FLAVORS="ap"
	elif ark_is_16mb_target "$MODE" "$MODE"; then
		NEED_FLAVORS="${ARK_16MB_FLAVOR:-lite}"
	else
		NEED_FLAVORS="full"
	fi
	LOCAL_FULL=""
	LOCAL_LITE=""
	LOCAL_AP=""
	if [ -n "${ARK_LOCAL_APK_DIR:-}" ] && [ -d "$ARK_LOCAL_APK_DIR" ]; then
		for _cand in \
			"$ARK_LOCAL_APK_DIR"/luci-app-ark-router-full.apk \
			"$ARK_LOCAL_APK_DIR"/luci-app-ark-router-full-[0-9]*.apk \
			"$ARK_LOCAL_APK_DIR"/sdk/luci-app-ark-router-full.apk \
			"$ARK_LOCAL_APK_DIR"/sdk/luci-app-ark-router-full-[0-9]*.apk; do
			[ -f "$_cand" ] && { LOCAL_FULL="$_cand"; break; }
		done
		for _cand in \
			"$ARK_LOCAL_APK_DIR"/luci-app-ark-router-lite.apk \
			"$ARK_LOCAL_APK_DIR"/luci-app-ark-router.apk \
			"$ARK_LOCAL_APK_DIR"/luci-app-ark-router-[0-9]*.apk \
			"$ARK_LOCAL_APK_DIR"/sdk/luci-app-ark-router-lite.apk \
			"$ARK_LOCAL_APK_DIR"/sdk/luci-app-ark-router.apk \
			"$ARK_LOCAL_APK_DIR"/sdk/luci-app-ark-router-[0-9]*.apk; do
			[ -f "$_cand" ] && { LOCAL_LITE="$_cand"; break; }
		done
		for _cand in \
			"$ARK_LOCAL_APK_DIR"/luci-app-ark-router-ap.apk \
			"$ARK_LOCAL_APK_DIR"/luci-app-ark-router-ap-[0-9]*.apk \
			"$ARK_LOCAL_APK_DIR"/sdk/luci-app-ark-router-ap.apk \
			"$ARK_LOCAL_APK_DIR"/sdk/luci-app-ark-router-ap-[0-9]*.apk; do
			[ -f "$_cand" ] && { LOCAL_AP="$_cand"; break; }
		done
	fi
	_all_local=1
	for _flv in $NEED_FLAVORS; do
		case "$_flv" in
			full) [ -n "$LOCAL_FULL" ] || _all_local=0 ;;
			lite) [ -n "$LOCAL_LITE" ] || _all_local=0 ;;
			ap)   [ -n "$LOCAL_AP" ] || _all_local=0 ;;
			*)    _all_local=0 ;;
		esac
	done
	if [ "$_all_local" = "1" ]; then
		echo "[INFO] Using local luci-app-ark-router .apk (${NEED_FLAVORS}) from $ARK_LOCAL_APK_DIR"
		for _flv in $NEED_FLAVORS; do
			case "$_flv" in
				full) stage_local_apk "$LOCAL_FULL" "$IB_SUBDIR/packages" ;;
				lite) stage_local_apk "$LOCAL_LITE" "$IB_SUBDIR/packages" ;;
				ap)   stage_local_apk "$LOCAL_AP" "$IB_SUBDIR/packages" ;;
			esac
		done
	else
		ARK_TAG="$(curl -fsSL "https://api.github.com/repos/${ARK_ROUTER_REPO}/releases/latest" | python3 -c 'import sys,json; print(json.load(sys.stdin)["tag_name"])')"
		ARK_VER="${ARK_TAG#v}"
		SUM_FILE="sha256sums-v${ARK_VER}.txt"
		curl -fsSL "https://github.com/${ARK_ROUTER_REPO}/releases/download/${ARK_TAG}/${SUM_FILE}" -o "$ARK_APK_DIR/${SUM_FILE}"
		for flv in $NEED_FLAVORS; do
			PKG_NAME="$(ark_pkg_name "$flv")"
			APK_FILE="${PKG_NAME}-${ARK_VER}.apk"
			curl -fsSL "https://github.com/${ARK_ROUTER_REPO}/releases/download/${ARK_TAG}/${APK_FILE}" -o "$ARK_APK_DIR/${APK_FILE}"
			(cd "$ARK_APK_DIR" && grep -F "  ${APK_FILE}" "${SUM_FILE}" | sha256sum -c -)
			cp -f "$ARK_APK_DIR/${APK_FILE}" "$IB_SUBDIR/packages/${APK_FILE}"
		done
	fi
	if [ -n "${ARK_LOCAL_APK_DIR:-}" ] && [ -d "$ARK_LOCAL_APK_DIR/overrides" ]; then
		for _ov_apk in "$ARK_LOCAL_APK_DIR/overrides"/*.apk; do
			[ -f "$_ov_apk" ] || continue
			_ov_base="$(basename "$_ov_apk")"
			_ov_pkg=""
			if [ -x "$IB_SUBDIR/staging_dir/host/bin/apk" ]; then
				_ov_pkg="$("$IB_SUBDIR/staging_dir/host/bin/apk" adbdump "$_ov_apk" 2>/dev/null | awk -F':' '/^[[:space:]]*name:[[:space:]]*/ { sub(/^[[:space:]]+/, "", $2); sub(/[[:space:]]+$/, "", $2); print $2; exit }')"
			fi
			if [ -n "$_ov_pkg" ]; then
				rm -f "$IB_SUBDIR/packages/${_ov_pkg}-"[0-9]*.apk 2>/dev/null || true
			fi
			stage_local_apk "$_ov_apk" "$IB_SUBDIR/packages"
			echo "[OK] Override package staged: ${_ov_base} (${_ov_pkg:-unknown})"
		done
	fi
	rm -f "$IB_SUBDIR/packages/packages.adb"
fi

build_one() {
	_prof="$1"
	_preset="$2"
	_flv="${3:-}"
	if [ -z "$_flv" ] || [ "$_flv" = "auto" ]; then
		_flv="$(ark_select_flavor "$_prof" "$_preset")"
	fi
	if ark_is_16mb_target "$_prof" "$_preset"; then
		if [ "$IS_BTF_BUILD" = "1" ]; then
			echo "FATAL: Refusing to assemble 16 MB SPI-NOR target ${_prof} (${_preset}) with BTF=y diffconfig ($DIFFCONFIG); use configs/filogic-16mb.diffconfig." >&2
			exit 1
		fi
		if [ "$_flv" = "full" ]; then
			_flv="$(ark_select_flavor "$_prof" "$_preset")"
			echo "[WARN] Downgraded ARK flavor from 'full' to '${_flv}' for 16 MB SPI-NOR target ${_prof} (${_preset})"
		fi
	fi
	_pkgs=""
	if [ "$_preset" != "clean" ]; then
		_preset_file="$REPO_RO/presets/${_preset}.pkgs"
		[ -f "$_preset_file" ] || { echo "ERROR: Preset file not found: $_preset_file" >&2; exit 1; }
		_pkgs="$(grep -vE '^[[:space:]]*(#|$)' "$_preset_file" | tr '\n' ' ')"
	fi
	if [ "$INCLUDE_ARK_UI" = "1" ]; then
		_pkgs="${_pkgs} $(ark_pkg_name "$_flv")"
	fi
	_files_dir="$IB_SUBDIR/ark-files"
	# Legacy einat-ebpf v0.2.0 (2.1 MB, BTF=y) retired by default in ARK-Lab in favor of native ark-coned (BTF=n, < 130 KB).
	# Set ARK_BUNDLE_LEGACY_EINAT=1 explicitly only if benchmarking against legacy einat on >= 32 MB BTF=y builds.
	if [ "${ARK_BUNDLE_LEGACY_EINAT:-0}" = "1" ] && [ "$IS_BTF_BUILD" = "1" ] && ! ark_is_16mb_target "$_prof" "$_preset"; then
		_files_dir="$IB_SUBDIR/ark-files-full"
		ark_bundle_einat "$IB_SUBDIR/ark-files" "$_files_dir" "$WORK_ROOT" "$_prof" "$_preset"
	fi
	_extra_stage=""
	if [ -n "${ARK_EXTRA_FILES_DIR:-}" ] && [ -d "$ARK_EXTRA_FILES_DIR" ]; then
		_extra_stage="$IB_SUBDIR/ark-files-extra-${_prof}"
		rm -rf "$_extra_stage"
		mkdir -p "$_extra_stage"
		cp -a "$_files_dir/." "$_extra_stage/"
		cp -a "$ARK_EXTRA_FILES_DIR/." "$_extra_stage/"
		find "$_extra_stage" -name '._*' -delete 2>/dev/null || true
		chmod -R a+rX "$_extra_stage"
		for _xd in etc/init.d etc/hotplug.d usr/sbin usr/bin sbin bin; do
			if [ -d "$_extra_stage/$_xd" ]; then
				find "$_extra_stage/$_xd" -type f -exec chmod 0755 {} +
			fi
		done
		find "$_extra_stage" -type f -name '*.uc' -exec chmod 0755 {} +
		_files_dir="$_extra_stage"
		echo "[OK] Overlaid ARK_EXTRA_FILES_DIR ($ARK_EXTRA_FILES_DIR) into $_files_dir"
	fi
	echo "[BUILD] profile=${_prof} preset=${_preset} ark=${_flv} btf=${IS_BTF_BUILD}"
	# shellcheck disable=SC2086
	make -C "$IB_SUBDIR" image PROFILE="$_prof" PACKAGES="$_pkgs" FILES="$_files_dir"
	[ -n "$_extra_stage" ] && rm -rf "$_extra_stage"
	cp -f "$IB_SUBDIR"/bin/targets/*/*/*"${_prof}"* "$OUT_ROOT/release/"
}

NEED_CHAIN_16MB=0
if [ "$MODE" = "w6x" ]; then
	build_one "acer_predator-w6x-stock" "${ARK_W6X_PRESET:-router-full}" "full"
elif [ "$MODE" = "w6x-complete" ]; then
	build_one "acer_predator-w6x-stock" "w6x-73-1-complete" "full"
elif [ "$MODE" = "wr3000" ]; then
	build_one "cudy_wr3000-v1" "${ARK_WR3000_PRESET:-wr3000-v1-dual}" "lite"
elif ark_is_16mb_target "$MODE" "$MODE"; then
	if [ "${ARK_16MB_MODELS_FROM_FLAGSHIP:-0}" = "1" ]; then
		python3 -c "import json; [print(m['profile'], m['preset'], m['ark_flavor']) for m in json.load(open('$REPO_RO/presets/flagship-models.json'))['flagship_models']]" | \
		while read -r p pr fl; do
			if ark_is_16mb_target "$p" "$pr"; then
				build_one "$p" "$pr" "$fl"
			fi
		done
	else
		_prof_16="${ARK_16MB_PROFILE:-cudy_wr3000-v1}"
		_preset_16="${ARK_16MB_PRESET:-router-lite-16mb}"
		_flv_16="${ARK_16MB_FLAVOR:-$(ark_select_flavor "$_prof_16" "$MODE")}"
		build_one "$_prof_16" "$_preset_16" "$_flv_16"
	fi
elif [ "$MODE" = "flagship" ]; then
	python3 -c "import json; [print(m['profile'], m['preset'], m['ark_flavor']) for m in json.load(open('$REPO_RO/presets/flagship-models.json'))['flagship_models']]" | \
	while read -r p pr fl; do
		if ark_is_16mb_target "$p" "$pr"; then
			echo "[INFO] Deferring 16 MB SPI-NOR profile ${p} (${pr}) to BTF=n filogic-16mb stage."
			continue
		fi
		build_one "$p" "$pr" "$fl"
	done
	NEED_CHAIN_16MB=1
else
	build_one "acer_predator-w6x-stock" "router-full" "full"
	build_one "glinet_gl-mt6000" "router-full" "full"
	echo "[INFO] Deferring 16 MB SPI-NOR profile cudy_wr3000-v1 (router-lite-16mb) to BTF=n filogic-16mb stage."
	NEED_CHAIN_16MB=1
fi

echo "=== [6/6] Verifying SquashFS permissions (anti-0700 soft-brick gate) & generating SHA256SUMS ==="
UNSQUASH="$OWRT_DIR/staging_dir/host/bin/unsquashfs4"
if [ -x "$UNSQUASH" ]; then
	for _bin in "$OUT_ROOT/release"/*-sysupgrade.bin; do
		[ -f "$_bin" ] || continue
		_chk_dir="$WORK_ROOT/perm-check"
		rm -rf "$_chk_dir" && mkdir -p "$_chk_dir"
		_root_sq=""
		if tar -xf "$_bin" -C "$_chk_dir" 2>/dev/null; then
			_root_sq="$(find "$_chk_dir" -maxdepth 2 -name root -type f | head -n 1)"
		else
			# Raw SPI-NOR sysupgrade.bin (e.g. cudy_wr3000-v1): locate SquashFS magic 'hsqs'
			python3 -c '
import sys
data = open(sys.argv[1], "rb").read()
idx = data.find(b"hsqs")
if idx >= 0:
    open(sys.argv[2], "wb").write(data[idx:])
' "$_bin" "$_chk_dir/root.squashfs" 2>/dev/null || true
			[ -s "$_chk_dir/root.squashfs" ] && _root_sq="$_chk_dir/root.squashfs"
		fi
		if [ -n "$_root_sq" ]; then
			_sq_list="$("$UNSQUASH" -ll "$_root_sq")"
			_bad_dirs="$(printf '%s\n' "$_sq_list" | grep -E '^d...------' | grep -vE ' squashfs-root/(root|etc/ssl/private)$' || true)"
			_bad_web="$(printf '%s\n' "$_sq_list" | grep -E '^[-d]...------.* squashfs-root/(www(/|$)|usr/share/(luci|rpcd|ucode)(/|$)|etc/apk/keys(/|$)|etc/(passwd|group|openwrt_release)$)' || true)"
			if [ -n "$_bad_dirs" ] || [ -n "$_bad_web" ]; then
				echo "FATAL: Non-traversable/unreadable 0700/0600 paths detected inside $_bin:" >&2
				[ -n "$_bad_dirs" ] && printf '%s\n' "$_bad_dirs" >&2
				[ -n "$_bad_web" ] && printf '%s\n' "$_bad_web" >&2
				rm -rf "$_chk_dir"
				exit 1
			fi
			echo "[OK] SquashFS 0755/0644 permission gate passed for $(basename "$_bin")"
		else
			echo "WARNING: Could not extract SquashFS from $(basename "$_bin") for permission gate" >&2
		fi
		rm -rf "$_chk_dir"
	done
fi
for _bin in "$OUT_ROOT/release"/*-sysupgrade.bin; do
	[ -f "$_bin" ] || continue
	ark_check_16mb_image_size "$_bin" "" "$MODE"
done
cat > "$OUT_ROOT/build-meta.env" <<EOF
REL_TAG=${REL_TAG}
OPENWRT_TAG=${OPENWRT_TAG}
KVER_FULL=${KVER_FULL}
VERMAGIC=${VERMAGIC}
HOST_ARCH=${HOST_ARCH}
EOF
(cd "$OUT_ROOT/release" && rm -f SHA256SUMS && sha256sum * > SHA256SUMS && sha256sum -c SHA256SUMS)
echo "[DONE] Offline build complete in: $OUT_ROOT"
ls -lh "$OUT_ROOT/release"

if [ "$NEED_CHAIN_16MB" = "1" ] && [ "${ARK_SKIP_16MB:-0}" != "1" ]; then
	echo "=== [CHAIN] Building 16 MB SPI-NOR non-BTF stage (configs/filogic-16mb.diffconfig) -> ${REL_TAG}-16mb ==="
	_chain_flagship=0
	[ "$MODE" = "flagship" ] && _chain_flagship=1
	set -- sh "$SCRIPT_DIR/build-core-local.sh" filogic-16mb
	[ "$INCLUDE_ARK_UI" = "0" ] && set -- "$@" --no-ark-ui
	ARK_RELEASE_TAG="${REL_TAG}-16mb" \
	ARK_16MB_MODELS_FROM_FLAGSHIP="$_chain_flagship" \
	ARK_SKIP_16MB=1 \
	"$@"
fi
