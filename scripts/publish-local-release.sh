#!/bin/sh
# Publish already-built, locally validated ARK Router Kernel artifacts from out/<rel_tag>/
# to Cloudflare R2 (optional signed kmod feed) and GitHub Releases — ZERO GitHub Actions minutes used!
#
# Usage:
#   sh scripts/publish-local-release.sh <rel_tag> [--sync-r2] [--dry-run]
set -eu

if [ $# -lt 1 ]; then
	echo "Usage: $0 <rel_tag> [--sync-r2] [--dry-run]" >&2
	exit 2
fi

REL_TAG="$1"
SYNC_R2=0
DRY_RUN=0
for arg in "$@"; do
	[ "$arg" = "--sync-r2" ] && SYNC_R2=1
	[ "$arg" = "--dry-run" ] && DRY_RUN=1
done

SCRIPT_DIR="$(CDPATH='' cd -- "$(dirname "$0")" && pwd)"
REPO_DIR="$(CDPATH='' cd -- "$SCRIPT_DIR/.." && pwd)"
OUT_DIR="$REPO_DIR/out/$REL_TAG"

[ -f "$OUT_DIR/build-meta.env" ] || { echo "ERROR: Missing $OUT_DIR/build-meta.env — run build-core-local.sh first." >&2; exit 1; }
[ -f "$OUT_DIR/release/SHA256SUMS" ] || { echo "ERROR: Missing $OUT_DIR/release/SHA256SUMS" >&2; exit 1; }

# shellcheck disable=SC1090
. "$OUT_DIR/build-meta.env"

echo "[1/3] Verifying local SHA256SUMS ..."
(cd "$OUT_DIR/release" && { shasum -a 256 -c SHA256SUMS 2>/dev/null || sha256sum -c SHA256SUMS; })

if [ "$SYNC_R2" = "1" ]; then
	echo "[2/3] Syncing signed kmod feed (~43 MB) to Cloudflare R2 ..."
	: "${R2_ENDPOINT:?Set R2_ENDPOINT}"
	: "${R2_BUCKET:?Set R2_BUCKET}"
	if [ "$DRY_RUN" = "1" ]; then
		echo "[DRY-RUN] aws s3 sync \"$OUT_DIR/r2/${REL_TAG}\" \"s3://${R2_BUCKET}/${REL_TAG}\" --endpoint-url \"$R2_ENDPOINT\""
	else
		aws s3 sync "$OUT_DIR/r2/${REL_TAG}" "s3://${R2_BUCKET}/${REL_TAG}" --endpoint-url "$R2_ENDPOINT"
	fi
else
	echo "[2/3] Skipping R2 sync (pass --sync-r2 to upload kmods/)."
fi

echo "[3/3] Publishing GitHub Release v${REL_TAG} ..."
NOTES="Unified \`mediatek/filogic\` ARK Router Kernel built & verified locally offline (OpenWrt \`${OPENWRT_TAG}\`, Linux \`${KVER_FULL}\`, \`vermagic: ${VERMAGIC}\`).
Includes \`701-03\` (\`cake_mq\`), SFO post-IFB (\`999-714..717\`, OFF by default via \`module_param\`), \`625-v7.4-pppoe\`, \`990-11/12/13\`, \`999-9915\`, and \`/sys/kernel/ark_caps\`."

if [ "$DRY_RUN" = "1" ]; then
	echo "[DRY-RUN] gh release create \"v${REL_TAG}\" \"$OUT_DIR/release\"/* --title \"ARK Router Kernel v${REL_TAG}\""
else
	gh release create "v${REL_TAG}" "$OUT_DIR/release"/* \
		--title "ARK Router Kernel v${REL_TAG} (OpenWrt ${OPENWRT_TAG} / Linux ${KVER_FULL})" \
		--notes "$NOTES"
fi
echo "[OK] Publish completed for v${REL_TAG}."
