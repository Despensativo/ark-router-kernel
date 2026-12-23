#!/bin/sh
# Generate ROM-only hybrid distfeeds.list (embedded offline local signed kmods
# and/or ARK signed R2 kmods + official OpenWrt userspace) and ROM-only
# /usr/lib/ark-kernel/caps bound strictly to the built kernel release.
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
EMBED_LOCAL="${ARK_EMBED_LOCAL_KMOD_FEED:-1}"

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

# 2. Hybrid split-feed: embedded offline signed kmods+packages (default in ark7-lab)
#    or remote ARK signed feed + official OpenWrt CDN userspace feeds.
if [ "$EMBED_LOCAL" = "1" ]; then
	cat > "$OUT_DIR/etc/apk/repositories.d/distfeeds.list" <<EOF
# ARK Embedded Offline Signed Kmod + Target Feeds (verified by /etc/apk/keys/ark-kernel.pem)
/usr/share/ark-local-feed/kmods/packages.adb
/usr/share/ark-local-feed/packages/packages.adb
# ARK Online Signed Kmod + Target Feeds (complements local feed with full ALL_KMODS catalog)
${FEED_BASE}/${REL_TAG}/targets/${TARGET}/${SUBTARGET}/kmods/${KVER_FULL}-1-${VERMAGIC}/packages.adb
${FEED_BASE}/${REL_TAG}/targets/${TARGET}/${SUBTARGET}/packages/packages.adb
# Official OpenWrt ${OPENWRT_RELEASE} Userspace Feeds (100% untouched upstream CDN)
https://downloads.openwrt.org/releases/${OPENWRT_RELEASE}/packages/${ARCH_PKG}/base/packages.adb
https://downloads.openwrt.org/releases/${OPENWRT_RELEASE}/packages/${ARCH_PKG}/luci/packages.adb
https://downloads.openwrt.org/releases/${OPENWRT_RELEASE}/packages/${ARCH_PKG}/packages/packages.adb
https://downloads.openwrt.org/releases/${OPENWRT_RELEASE}/packages/${ARCH_PKG}/routing/packages.adb
https://downloads.openwrt.org/releases/${OPENWRT_RELEASE}/packages/${ARCH_PKG}/telephony/packages.adb
EOF
else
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
fi

# 3. Fail-closed ROM fallback capability manifest (strictly bound to kernel_release; NOT in /lib/upgrade/keep.d/)
{
	printf 'ark_rev=7\n'
	printf 'release_tag=%s\n' "$REL_TAG"
	printf 'vermagic=%s\n' "$VERMAGIC"
	printf 'kernel_release=%s\n' "$KVER_FULL"
	printf 'cake_mq_701_03=1\n'
	printf 'cake_mq_tin_fix=1\n'
	printf 'cake_timer_slack=1\n'
	printf 'sfo_post_ifb=1\n'
	printf 'sfo_bridger_999_714=1\n'
	printf 'pppoe_rcu=1\n'
	printf 'pppoe_gso_650=1\n'
	printf 'pppoe_mq_lockless=1\n'
	if [ "$TARGET" = "mediatek" ] && [ "$SUBTARGET" = "filogic" ]; then
		printf 'mtk_wan_tx_mq=1\n'
		printf 'mtk_wan_tx_queues=4\n'
		printf 'mtk_rx_dim_cap=1\n'
		printf 'mtk_tx_dim_cap=1\n'
		printf 'mtk_dsa_gro=1\n'
		printf 'mtk_dsa_multigig_guard=1\n'
		printf 'mtk_wed_dfree_738=1\n'
	fi
	printf 'profile=ark-%s\n' "$OPENWRT_RELEASE"
} > "$OUT_DIR/usr/lib/ark-kernel/caps"

echo "[OK] Generated hybrid distfeeds.list (embed_local=${EMBED_LOCAL}) and ROM caps (ark_rev=7) in $OUT_DIR (vermagic=${VERMAGIC})"
