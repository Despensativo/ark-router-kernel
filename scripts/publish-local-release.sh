#!/bin/sh
# Publish already-built, locally validated ARK Router Kernel artifacts from out/<rel_tag>/
# to GitHub Pages (default native signed kmod feed, 0 Actions minutes), Cloudflare R2 (optional),
# and GitHub Releases — ZERO GitHub Actions minutes used!
#
# Usage:
#   sh scripts/publish-local-release.sh <rel_tag> [--sync-gh-pages] [--sync-r2] [--skip-release] [--dry-run]
set -eu

if [ $# -lt 1 ]; then
	echo "Usage: $0 <rel_tag> [--sync-gh-pages] [--sync-r2] [--skip-release] [--dry-run]" >&2
	exit 2
fi

REL_TAG="$1"
shift
SYNC_GH_PAGES=0
SYNC_R2=0
SKIP_RELEASE=0
DRY_RUN=0
for arg in "$@"; do
	case "$arg" in
		--sync-gh-pages) SYNC_GH_PAGES=1 ;;
		--sync-r2) SYNC_R2=1 ;;
		--skip-release) SKIP_RELEASE=1 ;;
		--dry-run) DRY_RUN=1 ;;
		*) echo "ERROR: Unknown flag: $arg" >&2; exit 2 ;;
	esac
done

SCRIPT_DIR="$(CDPATH='' cd -- "$(dirname "$0")" && pwd)"
REPO_DIR="$(CDPATH='' cd -- "$SCRIPT_DIR/.." && pwd)"
# shellcheck source=../upstream.env
. "$REPO_DIR/upstream.env"

OUT_DIR="$REPO_DIR/out/$REL_TAG"
[ -f "$OUT_DIR/build-meta.env" ] || { echo "ERROR: Missing $OUT_DIR/build-meta.env — run build-core-local.sh first." >&2; exit 1; }
[ -f "$OUT_DIR/release/SHA256SUMS" ] || { echo "ERROR: Missing $OUT_DIR/release/SHA256SUMS" >&2; exit 1; }

# shellcheck disable=SC1090
. "$OUT_DIR/build-meta.env"

TARGET="${TARGET:-mediatek}"
SUBTARGET="${SUBTARGET:-filogic}"
FEED_BASE="${ARK_KMOD_FEED_BASE%/}"

echo "[1/4] Verifying local SHA256SUMS ..."
(cd "$OUT_DIR/release" && { shasum -a 256 -c SHA256SUMS 2>/dev/null || sha256sum -c SHA256SUMS; })

# Helper: extract clean sorted kmod package names from signed kmods/*.apk directory
generate_kmods_list() {
	_kmod_dir="$1"
	_out_file="$2"
	if [ ! -d "$_kmod_dir" ]; then
		: > "$_out_file"
		return 0
	fi
	find "$_kmod_dir" -maxdepth 1 -type f -name '*.apk' -exec basename {} \; \
		| sed -E 's/-[0-9].*\.apk$//' \
		| LC_ALL=C sort -u > "$_out_file"
}

KMOD_DIR="$OUT_DIR/r2/${REL_TAG}/targets/${TARGET}/${SUBTARGET}/kmods/${KVER_FULL}-1-${VERMAGIC}"
KMOD_COUNT=0
if [ -d "$KMOD_DIR" ]; then
	generate_kmods_list "$KMOD_DIR" "$OUT_DIR/r2/${REL_TAG}/kmods-list.txt"
	KMOD_COUNT="$(wc -l < "$OUT_DIR/r2/${REL_TAG}/kmods-list.txt" | tr -d ' ')"
	echo "[OK] Generated kmods-list.txt (${KMOD_COUNT} kmods) in $OUT_DIR/r2/${REL_TAG}/"
fi

if [ "$SYNC_GH_PAGES" = "1" ]; then
	echo "[2/4] Publishing signed kmod feed + preflight check.sh + catalog.txt to branch gh-pages ..."
	if [ "$DRY_RUN" = "1" ]; then
		echo "[DRY-RUN] Would update gh-pages branch with $OUT_DIR/r2/${REL_TAG}, check.sh, catalog.txt, .nojekyll"
	else
		WT_DIR="$(mktemp -d "${TMPDIR:-/tmp}/ark-gh-pages.XXXXXX")"
		cleanup_wt() {
			git -C "$REPO_DIR" worktree remove --force "$WT_DIR" >/dev/null 2>&1 || rm -rf "$WT_DIR"
		}
		trap cleanup_wt EXIT

		if git -C "$REPO_DIR" ls-remote --exit-code --heads origin gh-pages >/dev/null 2>&1; then
			git -C "$REPO_DIR" fetch origin gh-pages:gh-pages
			git -C "$REPO_DIR" worktree add "$WT_DIR" gh-pages
		elif git -C "$REPO_DIR" show-ref --verify --quiet refs/heads/gh-pages; then
			git -C "$REPO_DIR" worktree add "$WT_DIR" gh-pages
		else
			git -C "$REPO_DIR" worktree add --orphan -b gh-pages "$WT_DIR"
		fi

		touch "$WT_DIR/.nojekyll"
		rm -rf "${WT_DIR:?}/${REL_TAG:?}"
		mkdir -p "$WT_DIR/${REL_TAG}"
		cp -a "$OUT_DIR/r2/${REL_TAG}/." "$WT_DIR/${REL_TAG}/"
		cp -f "$OUT_DIR/release/SHA256SUMS" "$WT_DIR/${REL_TAG}/SHA256SUMS"
		if [ -f "$REPO_DIR/scripts/ark-kernel-check.sh" ]; then
			cp -f "$REPO_DIR/scripts/ark-kernel-check.sh" "$WT_DIR/check.sh"
			chmod 0644 "$WT_DIR/check.sh"
		fi

		# Maintain catalog.txt (idempotent upsert per board_name)
		CAT_FILE="$WT_DIR/catalog.txt"
		if [ ! -f "$CAT_FILE" ]; then
			printf '# board_name|rel_tag|target|subtarget|kver|vermagic|status|bin_filename|bin_sha256|stock_url|release_url|kmods_url|kmod_count\n' > "$CAT_FILE"
		fi
		for _bin in "$OUT_DIR/release"/*-sysupgrade.bin; do
			[ -f "$_bin" ] || continue
			_bn="$(basename "$_bin")"
			_prof="${_bn#openwrt-"${TARGET}"-"${SUBTARGET}"-}"
			_prof="${_prof%-squashfs-sysupgrade.bin}"
			_board="$(printf '%s' "$_prof" | sed 's/_/,/')"
			_sha="$(awk -v f="$_bn" '$2 == f || $2 == ("*" f) {print $1; exit}' "$OUT_DIR/release/SHA256SUMS")"
			_stock="https://downloads.openwrt.org/releases/${OPENWRT_RELEASE}/targets/${TARGET}/${SUBTARGET}/openwrt-${OPENWRT_RELEASE}-${TARGET}-${SUBTARGET}-${_prof}-squashfs-sysupgrade.bin"
			_rel_url="https://github.com/Despensativo/ark-router-kernel/releases/tag/v${REL_TAG}"
			_kmods_url="${FEED_BASE}/${REL_TAG}/kmods-list.txt"
			_status="${ARK_RELEASE_STATUS:-VALIDATED_HW}"
			awk -F'|' -v b="$_board" '($0 ~ /^#/) || ($1 != b)' "$CAT_FILE" > "${CAT_FILE}.tmp"
			printf '%s|%s|%s|%s|%s|%s|%s|%s|%s|%s|%s|%s|%s\n' \
				"$_board" "$REL_TAG" "$TARGET" "$SUBTARGET" "$KVER_FULL" "$VERMAGIC" \
				"$_status" "$_bn" "$_sha" "$_stock" "$_rel_url" "$_kmods_url" "$KMOD_COUNT" >> "${CAT_FILE}.tmp"
			mv -f "${CAT_FILE}.tmp" "$CAT_FILE"
		done

		# Generate simple landing index.html
		cat > "$WT_DIR/index.html" <<EOF
<!DOCTYPE html>
<html lang="en">
<head><meta charset="utf-8"><title>ARK Router Kernel Feed</title></head>
<body>
<h1>ARK Router Kernel — Signed APK Kmod Feed</h1>
<p>Repository: <a href="https://github.com/Despensativo/ark-router-kernel">Despensativo/ark-router-kernel</a></p>
<p>Preflight compatibility check (read-only on OpenWrt):<br>
<code>wget -qO- ${FEED_BASE}/check.sh | sh</code></p>
<ul>
<li><a href="./catalog.txt">catalog.txt</a></li>
<li><a href="./check.sh">check.sh</a></li>
<li><a href="./${REL_TAG}/kmods-list.txt">${REL_TAG}/kmods-list.txt</a></li>
<li><a href="./${REL_TAG}/SHA256SUMS">${REL_TAG}/SHA256SUMS</a></li>
</ul>
</body>
</html>
EOF

		git -C "$WT_DIR" add -A
		if ! git -C "$WT_DIR" diff --cached --quiet; then
			git -C "$WT_DIR" commit -m "pages: publish signed kmod feed and catalog for ${REL_TAG}"
			git -C "$WT_DIR" push origin gh-pages
			echo "[OK] Pushed signed kmod feed to origin/gh-pages (${FEED_BASE}/${REL_TAG}/)"
		else
			echo "[OK] gh-pages already up to date for ${REL_TAG}"
		fi
		cleanup_wt
		trap - EXIT
	fi
else
	echo "[2/4] Skipping GitHub Pages sync (pass --sync-gh-pages to publish native kmod feed)."
fi

if [ "$SYNC_R2" = "1" ]; then
	echo "[3/4] Syncing signed kmod feed to Cloudflare R2 ..."
	: "${R2_ENDPOINT:?Set R2_ENDPOINT}"
	: "${R2_BUCKET:?Set R2_BUCKET}"
	if [ "$DRY_RUN" = "1" ]; then
		echo "[DRY-RUN] aws s3 sync \"$OUT_DIR/r2/${REL_TAG}\" \"s3://${R2_BUCKET}/${REL_TAG}\" --endpoint-url \"$R2_ENDPOINT\""
	else
		aws s3 sync "$OUT_DIR/r2/${REL_TAG}" "s3://${R2_BUCKET}/${REL_TAG}" --endpoint-url "$R2_ENDPOINT"
	fi
else
	echo "[3/4] Skipping R2 sync (pass --sync-r2 to upload to Cloudflare R2)."
fi

if [ "$SKIP_RELEASE" = "1" ]; then
	echo "[4/4] Skipping GitHub Release creation (--skip-release)."
	exit 0
fi

echo "[4/4] Publishing GitHub Release v${REL_TAG} ..."
NOTES="## ARK Router Kernel \`v${REL_TAG}\` (OpenWrt \`${OPENWRT_TAG}\` / Linux \`${KVER_FULL}\`)

Built & verified locally offline (\`vermagic: ${VERMAGIC}\`, signed kmod feed: \`${FEED_BASE}/${REL_TAG}/\` with \`${KMOD_COUNT}\` kmods + official OpenWrt \`${OPENWRT_RELEASE}\` userspace CDN).

### 1. Run Read-Only Preflight Check on Your Router BEFORE Flashing
\`\`\`sh
wget -qO- ${FEED_BASE}/check.sh | sh
\`\`\`
Checks exact \`board_name\` (\`-stock\` vs \`-ubootmod\` anti-brick guard), OpenWrt release, free \`/tmp\` & \`/overlay\`, TLS to the signed kmod feed, and audits **every \`kmod-*\` currently installed on your router** against this release's \`kmods-list.txt\`.

### 2. Included Patches (26 surgical patches — 16 generic + 10 Filogic)
- **Generic (all OpenWrt 25.12 targets)**: \`cake_mq\` on \`ifb*\` (\`701-03..07\`), SFO post-\`ifb\` + \`direct_xmit\` (\`999-714..717\`, \`703-01/02\`), PPPoE RCU (\`625\`), DSA NAPI (\`999-723\`), 802.11r/WPA3 \`PR #23181\` (\`400-wifi-mac80211\`), \`/sys/kernel/ark_caps\` (\`999-999\`), \`apk\` conffiles preservation (\`001\`).
- **Filogic-only**: \`-mtune=cortex-a53\`, \`mtk_eth_soc\` 4-queue WAN TX (\`999-9915\`), DMA RX (\`990-11..13\`), \`rx_dim_max_us\` (\`990-14\`), \`dsa_gro\` (\`990-19\`), \`mtk_wed\` (\`995-01..04\`).

### 3. Missing a \`kmod-*\`?
Because Linux enforces strict \`vermagic\` matching, any extra \`kmod-*\` not included in \`kmods-list.txt\` must be compiled from this repository with the exact same \`upstream.env\` and patch queue. See \`docs/08-portar-outros-dispositivos.md\`.

> **Anti-Brick Rule:** NEVER use \`sysupgrade -F\`. Always verify \`SHA256SUMS\`, keep a backup (\`sysupgrade -b\`) and the official OpenWrt \`${OPENWRT_RELEASE}\` stock sysupgrade image ready for rollback."

if [ "$DRY_RUN" = "1" ]; then
	echo "[DRY-RUN] gh release create \"v${REL_TAG}\" \"$OUT_DIR/release\"/* --title \"ARK Router Kernel v${REL_TAG}\""
else
	if gh release view "v${REL_TAG}" --repo Despensativo/ark-router-kernel >/dev/null 2>&1; then
		gh release upload "v${REL_TAG}" "$OUT_DIR/release"/* --clobber --repo Despensativo/ark-router-kernel
		gh release edit "v${REL_TAG}" --notes "$NOTES" --repo Despensativo/ark-router-kernel
	else
		gh release create "v${REL_TAG}" "$OUT_DIR/release"/* \
			--repo Despensativo/ark-router-kernel \
			--title "ARK Router Kernel v${REL_TAG} (OpenWrt ${OPENWRT_TAG} / Linux ${KVER_FULL})" \
			--notes "$NOTES"
	fi
fi
echo "[OK] Publish completed for v${REL_TAG}."
