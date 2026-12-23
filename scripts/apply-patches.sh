#!/bin/sh
# Apply ARK Router Kernel surgical patch queue onto a clean OpenWrt checkout.
# Usage: scripts/apply-patches.sh <openwrt_dir> [target_scope] [--dry-run]
set -eu

if [ $# -lt 1 ]; then
	echo "Usage: $0 <openwrt_dir> [target-filogic|generic-only] [--dry-run]" >&2
	exit 2
fi

OWRT_DIR="$1"
SCOPE="${2:-target-filogic}"
DRY_RUN=0
for arg in "$@"; do
	[ "$arg" = "--dry-run" ] && DRY_RUN=1
done

SCRIPT_DIR="$(CDPATH='' cd -- "$(dirname "$0")" && pwd)"
REPO_DIR="$(CDPATH='' cd -- "$SCRIPT_DIR/.." && pwd)"
# shellcheck source=../upstream.env
. "$REPO_DIR/upstream.env"

[ -d "$OWRT_DIR/target/linux/generic" ] || {
	echo "ERROR: $OWRT_DIR does not look like an OpenWrt checkout" >&2
	exit 1
}

copy_patch_dir() {
	src_dir="$1"
	dst_dir="$2"
	[ -d "$src_dir" ] || return 0
	for p in "$src_dir"/*.patch; do
		[ -f "$p" ] || continue
		bn="$(basename "$p")"
		if [ -f "$dst_dir/$bn" ]; then
			echo "[RETIRE-CANDIDATE] Already exists in upstream: $dst_dir/$bn"
			continue
		fi
		if [ "$DRY_RUN" = "1" ]; then
			echo "[DRY-RUN] Would install patch: $bn -> $dst_dir/"
		else
			mkdir -p "$dst_dir"
			cp -f "$p" "$dst_dir/$bn"
			echo "[OK] Installed patch: $bn -> $dst_dir/"
		fi
	done
}

# 1. Generic kernel & wireless backports patches (arch-independent)
# When installing upstream 650-v7.2 (PPPoE GRO+GSO), drop legacy pending GRO-only 650 so they never double-apply.
if [ -f "$REPO_DIR/patches/generic/kernel-${LINUX_PATCHVER}/backport/650-v7.2-net-pppoe-implement-GRO-GSO-support.patch" ] \
	&& [ -f "$OWRT_DIR/target/linux/generic/pending-${LINUX_PATCHVER}/650-net-pppoe-implement-GRO-support.patch" ] \
	&& [ ! -f "$OWRT_DIR/target/linux/generic/backport-${LINUX_PATCHVER}/650-v7.2-net-pppoe-implement-GRO-GSO-support.patch" ]; then
	if [ "$DRY_RUN" = "1" ]; then
		echo "[DRY-RUN] Would drop superseded pending-${LINUX_PATCHVER}/650-net-pppoe-implement-GRO-support.patch"
	else
		rm -f "$OWRT_DIR/target/linux/generic/pending-${LINUX_PATCHVER}/650-net-pppoe-implement-GRO-support.patch"
		echo "[OK] Dropped superseded pending-${LINUX_PATCHVER}/650-net-pppoe-implement-GRO-support.patch"
	fi
fi
copy_patch_dir "$REPO_DIR/patches/generic/kernel-${LINUX_PATCHVER}/backport" "$OWRT_DIR/target/linux/generic/backport-${LINUX_PATCHVER}"
copy_patch_dir "$REPO_DIR/patches/generic/kernel-${LINUX_PATCHVER}/hack" "$OWRT_DIR/target/linux/generic/hack-${LINUX_PATCHVER}"
copy_patch_dir "$REPO_DIR/patches/generic/mac80211/subsys" "$OWRT_DIR/package/kernel/mac80211/patches/subsys"
copy_patch_dir "$REPO_DIR/patches/generic/mt76" "$OWRT_DIR/package/kernel/mt76/patches"

# 2. Target-specific kernel patches & OpenWrt tree patches (e.g. target-filogic -> target/linux/mediatek/patches-6.12)
case "$SCOPE" in
	target-filogic)
		copy_patch_dir "$REPO_DIR/patches/target-filogic/kernel-${LINUX_PATCHVER}" "$OWRT_DIR/target/linux/mediatek/patches-${LINUX_PATCHVER}"
		for p in "$REPO_DIR/patches/target-filogic/kconfig"/*.patch; do
			[ -f "$p" ] || continue
			bn="$(basename "$p")"
			if [ "$bn" = "001-filogic-hz250-preempt-voluntary.patch" ] && [ "${ARK_KERNEL_HZ250:-1}" = "0" ]; then
				echo "[INFO] ARK_KERNEL_HZ250=0; skipping $bn (keeping stock HZ=100 / PREEMPT_NONE)."
				continue
			fi
			if git -C "$OWRT_DIR" apply --reverse --check "$p" >/dev/null 2>&1; then
				echo "[RETIRE-CANDIDATE] Already merged in upstream tree: $bn"
				continue
			fi
			git -C "$OWRT_DIR" apply --check "$p"
			if [ "$DRY_RUN" = "1" ]; then
				echo "[DRY-RUN] Verified clean target tree patch: $bn"
			else
				git -C "$OWRT_DIR" apply "$p"
				echo "[OK] Applied target tree patch: $bn"
			fi
		done
		;;
	generic-only)
		echo "[INFO] Generic-only scope selected; skipping target-specific patches."
		;;
	*)
		echo "ERROR: Unknown target scope: $SCOPE" >&2
		exit 2
		;;
esac

# 3. OpenWrt tree patches (base-files) — strict git apply --check, zero fuzzy merges
for p in "$REPO_DIR/patches/generic/base-files"/*.patch; do
	[ -f "$p" ] || continue
	bn="$(basename "$p")"
	if git -C "$OWRT_DIR" apply --reverse --check "$p" >/dev/null 2>&1; then
		echo "[RETIRE-CANDIDATE] Already merged in upstream tree: $bn"
		continue
	fi
	git -C "$OWRT_DIR" apply --check "$p"
	if [ "$DRY_RUN" = "1" ]; then
		echo "[DRY-RUN] Verified clean tree patch: $bn"
	else
		git -C "$OWRT_DIR" apply "$p"
		echo "[OK] Applied tree patch: $bn"
	fi
done

echo "All ARK Router Kernel patches processed cleanly (dry_run=$DRY_RUN, scope=$SCOPE)."
