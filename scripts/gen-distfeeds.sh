#!/bin/sh
# Generate ROM-only hybrid distfeeds.list (ARK signed R2 kmods + official OpenWrt userspace)
# and ROM-only /usr/lib/ark-kernel/caps bound strictly to the built kernel release.
# Usage: scripts/gen-distfeeds.sh <out_files_dir> <release_tag> <target> <subtarget> <arch_pkg> <kver_full> <vermagic> [feed_base]
set -eu

if [ $# -lt 7 ]; then
	echo "Usage: $0 <out_files_dir> <release_tag> <target> <subtarget> <arch_pkg> <kver_full> <vermagic> [feed_base]" >&2
	exit 2
fi

OUT_DIR="$1"
REL_TAG="$2"
TARGET="$3"
SUBTARGET="$4"
ARCH_PKG="$5"
KVER_FULL="$6"
VERMAGIC="$7"
FEED_BASE="${8:-}"

SCRIPT_DIR="$(CDPATH='' cd -- "$(dirname "$0")" && pwd)"
REPO_DIR="$(CDPATH='' cd -- "$SCRIPT_DIR/.." && pwd)"
# shellcheck source=../upstream.env
. "$REPO_DIR/upstream.env"

[ -n "$FEED_BASE" ] || FEED_BASE="$ARK_KMOD_FEED_BASE"
FEED_BASE="${FEED_BASE%/}"

mkdir -p "$OUT_DIR/etc/apk/repositories.d" "$OUT_DIR/etc/apk/keys" "$OUT_DIR/usr/lib/ark-kernel"

# 1. Explicitly inject ARK ECDSA public signing key (CONFIG_BUILDBOT=y skips base-files/install-key!)
#    Preserve an already-staged key (e.g. rotated/custom ARK_SIGN_PRIV_KEY) if present.
if [ ! -f "$OUT_DIR/etc/apk/keys/ark-kernel.pem" ] && [ -f "$REPO_DIR/files-common/etc/apk/keys/ark-kernel.pem" ]; then
	cp -f "$REPO_DIR/files-common/etc/apk/keys/ark-kernel.pem" "$OUT_DIR/etc/apk/keys/ark-kernel.pem"
fi

# 2. Hybrid split-feed: ARK signed kmods (~43 MB on R2) + official OpenWrt CDN userspace feeds
cat > "$OUT_DIR/etc/apk/repositories.d/distfeeds.list" <<EOF
# ARK Custom Kernel Signed Kmod + Target Feeds (verified by /etc/apk/keys/ark-kernel.pem)
${FEED_BASE}/${REL_TAG}/targets/${TARGET}/${SUBTARGET}/kmods/${KVER_FULL}-1-${VERMAGIC}/packages.adb
${FEED_BASE}/${REL_TAG}/targets/${TARGET}/${SUBTARGET}/packages/packages.adb
# Official OpenWrt ${OPENWRT_RELEASE} Userspace Feeds (100% untouched upstream CDN)
https://downloads.openwrt.org/releases/${OPENWRT_RELEASE}/packages/${ARCH_PKG}/base/packages.adb
https://downloads.openwrt.org/releases/${OPENWRT_RELEASE}/packages/${ARCH_PKG}/luci/packages.adb
https://downloads.openwrt.org/releases/${OPENWRT_RELEASE}/packages/${ARCH_PKG}/packages/packages.adb
https://downloads.openwrt.org/releases/${OPENWRT_RELEASE}/packages/${ARCH_PKG}/routing/packages.adb
https://downloads.openwrt.org/releases/${OPENWRT_RELEASE}/packages/${ARCH_PKG}/telephony/packages.adb
EOF

# 3. Fail-closed ROM fallback capability manifest (strictly bound to kernel_release; NOT in /lib/upgrade/keep.d/)
MTK_CAPS=""
if [ "$TARGET" = "mediatek" ] && [ "$SUBTARGET" = "filogic" ]; then
	MTK_CAPS="mtk_wan_tx_mq=1
mtk_wan_tx_queues=4"
fi

cat > "$OUT_DIR/usr/lib/ark-kernel/caps" <<EOF
kernel_release=${KVER_FULL}
cake_mq_701_03=1
sfo_post_ifb=1
sfo_bridger_999_714=1
pppoe_rcu=1
${MTK_CAPS}
profile=ark-${OPENWRT_RELEASE}
EOF

echo "[OK] Generated hybrid distfeeds.list and ROM caps in $OUT_DIR (vermagic=${VERMAGIC})"
