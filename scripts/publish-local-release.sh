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
		| sed -E 's/-[0-9]+\.[0-9]+.*\.apk$//' \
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
		_wrote_default_man=0
		for _mf in "$OUT_DIR/release"/*.manifest; do
			[ -f "$_mf" ] || continue
			_mbn="$(basename "$_mf")"
			_mslug="${_mbn#openwrt-"${TARGET}"-"${SUBTARGET}"-}"
			_mslug="${_mslug%.manifest}"
			_mslug="$(printf '%s' "$_mslug" | sed -E 's/[^A-Za-z0-9._-]/_/g')"
			if [ -n "$_mslug" ]; then
				awk '{print $1}' "$_mf" | LC_ALL=C sort -u > "$WT_DIR/${REL_TAG}/manifest-${_mslug}.txt"
			fi
			if [ "$_wrote_default_man" = "0" ]; then
				awk '{print $1}' "$_mf" | LC_ALL=C sort -u > "$WT_DIR/${REL_TAG}/manifest.txt"
				_wrote_default_man=1
			fi
		done
		if [ -f "$REPO_DIR/scripts/ark-kernel-check.sh" ]; then
			cp -f "$REPO_DIR/scripts/ark-kernel-check.sh" "$WT_DIR/check.sh"
			chmod 0644 "$WT_DIR/check.sh"
		fi

		# Maintain catalog.txt (idempotent upsert per board_name)
		CAT_FILE="$WT_DIR/catalog.txt"
		if [ ! -f "$CAT_FILE" ]; then
			printf '# board_name|rel_tag|target|subtarget|kver|vermagic|status|bin_filename|bin_sha256|stock_url|release_url|kmods_url|kmod_count|ark_ver\n' > "$CAT_FILE"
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
			_ark_ver="${ARK_ROUTER_VER:-}"
			if [ -z "$_ark_ver" ]; then
				_man_f="$OUT_DIR/release/openwrt-${TARGET}-${SUBTARGET}-${_prof}.manifest"
				[ -f "$_man_f" ] && _ark_ver="$(awk '$1 ~ /^luci-app-ark-router(-full|-ap|-lite)?$/ && $3 != "" {print $3; exit}' "$_man_f" 2>/dev/null | sed 's/-r[0-9]*$//' || true)"
			fi
			awk -F'|' -v b="$_board" '($0 ~ /^#/) || ($1 != b)' "$CAT_FILE" > "${CAT_FILE}.tmp"
			if head -n 1 "${CAT_FILE}.tmp" | grep -q '^# board_name|.*|kmod_count$' 2>/dev/null; then
				sed -i '1s/|kmod_count$/|kmod_count|ark_ver/' "${CAT_FILE}.tmp"
			fi
			printf '%s|%s|%s|%s|%s|%s|%s|%s|%s|%s|%s|%s|%s|%s\n' \
				"$_board" "$REL_TAG" "$TARGET" "$SUBTARGET" "$KVER_FULL" "$VERMAGIC" \
				"$_status" "$_bn" "$_sha" "$_stock" "$_rel_url" "$_kmods_url" "$KMOD_COUNT" "$_ark_ver" >> "${CAT_FILE}.tmp"
			mv -f "${CAT_FILE}.tmp" "$CAT_FILE"
		done

		# Generate sleek dark-mode landing index.html dynamically from catalog.txt (lists ALL validated boards!)
		_cards_html=""
		while IFS='|' read -r _cb _ctag _ct _cs _ckv _cvm _cst _cbin _csha _cstock _crel _ckurl _ckcnt _carkver; do
			case "$_cb" in ''|\#*) continue ;; esac
			_ark_badge=""
			[ -n "$_carkver" ] && _ark_badge=" <span class=\"badge\">ARK v${_carkver}</span>"
			_cards_html="${_cards_html}
    <div style=\"border:1px solid var(--bd);border-radius:10px;padding:14px;margin-top:12px;background:#0e1420\">
      <div><strong><code>${_cb}</code></strong> <span class=\"badge ok\">${_cst}</span> <span class=\"badge\">v${_ctag}</span>${_ark_badge}</div>
      <div style=\"margin-top:8px\">
        <a class=\"btn\" href=\"https://github.com/Despensativo/ark-router-kernel/releases/download/v${_ctag}/${_cbin}\">⬇ Baixar Firmware (.bin)</a>
        <a class=\"btn sec\" href=\"${_crel}\">Release</a>
        <a class=\"btn sec\" href=\"./${_ctag}/kmods-list.txt\">${_ckcnt} kmods</a>
        <a class=\"btn sec\" href=\"./${_ctag}/SHA256SUMS\">SHA256SUMS</a>
      </div>
      <p class=\"mono\" style=\"margin:8px 0 0\">SHA-256: ${_csha}</p>
    </div>"
		done < "$CAT_FILE"
		cat > "$WT_DIR/index.html" <<EOF
<!DOCTYPE html>
<html lang="pt-BR">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width,initial-scale=1">
<title>ARK Router Kernel — Feed Nativo & Downloads</title>
<style>
:root{--bg:#0b0e14;--card:#121826;--bd:#1f2937;--txt:#e5e7eb;--mut:#9ca3af;--blue:#3b82f6;--ok:#10b981;--warn:#f59e0b}
*{box-sizing:border-box}body{margin:0;background:var(--bg);color:var(--txt);font:15px/1.6 system-ui,-apple-system,Segoe UI,Roboto,sans-serif}
.wrap{max-width:860px;margin:0 auto;padding:36px 20px 64px}
.badge{display:inline-block;padding:3px 10px;border-radius:999px;font-size:12px;font-weight:600;background:#1d4ed822;color:#60a5fa;border:1px solid #2563eb55;margin-right:6px}
.badge.ok{background:#10b98122;color:#34d399;border-color:#10b98155}
h1{font-size:30px;margin:12px 0 6px;letter-spacing:-.02em}h1 span{color:var(--blue)}
h2{font-size:18px;margin:0 0 12px}
p.sub{color:var(--mut);margin:0 0 24px}
.card{background:var(--card);border:1px solid var(--bd);border-radius:14px;padding:20px;margin-bottom:18px}
pre{background:#090c12;border:1px solid var(--bd);border-radius:10px;padding:12px 14px;overflow-x:auto;color:#93c5fd;margin:10px 0}
a{color:#60a5fa;text-decoration:none}a:hover{text-decoration:underline}
.btn{display:inline-block;background:var(--blue);color:#fff;font-weight:600;padding:8px 14px;border-radius:9px;margin:4px 6px 0 0;font-size:13.5px}
.btn.sec{background:#1f2937;color:var(--txt);border:1px solid #374151}
.btn:hover{opacity:.92;text-decoration:none}
table{width:100%;border-collapse:collapse;font-size:14px}td,th{text-align:left;padding:8px 10px;border-bottom:1px solid var(--bd)}th{color:var(--mut);font-weight:600}
.mono{font-family:ui-monospace,SFMono-Regular,Menlo,monospace;font-size:12px;word-break:break-all;color:#cbd5e1}
.foot{color:var(--mut);font-size:13px;margin-top:26px;text-align:center}
</style>
</head>
<body>
<div class="wrap">
  <div><span class="badge">OpenWrt ${OPENWRT_RELEASE} • Linux ${KVER_FULL}</span><span class="badge ok">ECDSA Signed APK Feed</span></div>
  <h1>ARK <span>KERNEL</span></h1>
  <p class="sub">Feed oficial de <code>kmods</code> assinados, pré-check anti-brick e downloads validados em hardware real para o ARK Router Kernel.</p>

  <div class="card">
    <h2>1. Pré-Check Anti-Brick (rode no SSH do roteador antes de baixar)</h2>
    <p style="color:var(--mut);margin:0 0 8px">100% somente leitura — verifica <code>board_name</code> (<code>-stock</code> vs <code>-ubootmod</code>), TLS, espaço em <code>/tmp</code> e audita todos os <code>kmod-*</code> instalados.</p>
    <pre>wget -qO- ${FEED_BASE}/check.sh | sh</pre>
  </div>

  <div class="card">
    <h2>2. Downloads Validados em Hardware Real</h2>
    <p style="color:var(--mut);margin:0">Builds oficiais validados em hardware real com feed assinado GitHub Pages nativo:</p>${_cards_html}
  </div>

  <div class="card">
    <h2>3. Índices &amp; Metadados do Feed</h2>
    <table>
      <tr><th>Recurso</th><th>Finalidade</th></tr>
      <tr><td><a href="./catalog.txt">catalog.txt</a></td><td>Catálogo oficial de modelos validados, SHA-256 e links de rollback Stock</td></tr>
      <tr><td><a href="./check.sh">check.sh</a></td><td>Script POSIX BusyBox ash de pré-check anti-brick</td></tr>
    </table>
  </div>

  <div class="foot">
    <a href="https://github.com/Despensativo/ark-router-kernel">GitHub: ark-router-kernel</a> ·
    <a href="https://github.com/Despensativo/ark-router-kernel/blob/main/AGENTS.md">AGENTS.md (AI Porting Spec)</a> ·
    <a href="https://github.com/Despensativo/ark-router">ARK Router UI (LuCI)</a>
  </div>
</div>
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
_rel_bin=""
_rel_man=""
for _f in "$OUT_DIR/release"/*-sysupgrade.bin; do [ -f "$_f" ] && { _rel_bin="$(basename "$_f")"; break; }; done
for _f in "$OUT_DIR/release"/*.manifest; do [ -f "$_f" ] && { _rel_man="$(basename "$_f")"; break; }; done
_rel_bin_mb="$(awk -v s="$(wc -c < "$OUT_DIR/release/$_rel_bin" | tr -d ' ')" 'BEGIN{printf "%.1f MB", s/1048576}')"

_rel_notes_highlights=""
if [ "${ARK_KERNEL_REV}" = "ark4" ]; then
	case "$REL_TAG" in
		*wr3000*)
			_rel_notes_highlights="### Highlights (\`ark4\` — OpenWrt \`v25.12.7\` / Linux \`6.12.122\`, \`16 MB SPI-NOR\`, \`BTF=n\`)
- **Rebased cleanly onto OpenWrt \`v25.12.7\` (\`9b2171e9\`) / Linux \`6.12.122\`**; retired **5** upstreamed patches (\`625-v7.4-pppoe\`, \`001-sysupgrade\`, \`995-01..03\`).
- **3 new surgical fixes**: \`650-v7.2\` (PPPoE GRO+GSO), \`995-05\` (\`738-v7.5\` \`mtk_wed\` double-free fix), \`999-729\` (detached fraglist \`truesize\` reclaim, \`MilkFlint 1.0.0b9\` \`skbuff.c\` hunk preserving \`CVE-2026-22979\`); \`703-02\` rebased for 2-arg \`nf_ct_refresh(ct, timeout)\`.
- **Validated live on \`Cudy WR3000 v1\` (\`MT7981B\`, \`BTF=n\`)**: reboot \`84s\`, \`215/215\` AP packages (\`wpad-mbedtls\`), \`/overlay 2.4 MB\` free (\`10%\` used), \`wed_enable=N\`, \`bridger\` + \`usteer\` + \`802.11r FT\` roaming verified live, \`0\` kernel errors.
- **Sysfs capability export**: \`/sys/kernel/ark_caps\` reports \`ark_rev=4\`, \`pppoe_gso_650=1\`, \`fraglist_truesize_729=1\`, \`mtk_wed_dfree_738=1\` (no \`btf=1\` on 16 MB SPI-NOR)."
			;;
		*)
			_rel_notes_highlights="### Highlights (\`ark4\` — OpenWrt \`v25.12.7\` / Linux \`6.12.122\`, \`BTF=y\` + \`einat v0.2.0\`)
- **Rebased cleanly onto OpenWrt \`v25.12.7\` (\`9b2171e9\`) / Linux \`6.12.122\`**; retired **5** upstreamed patches (\`625-v7.4-pppoe\`, \`001-sysupgrade\`, \`995-01..03\`).
- **3 new surgical fixes**: \`650-v7.2\` (PPPoE GRO+GSO), \`995-05\` (\`738-v7.5\` \`mtk_wed\` double-free fix), \`999-729\` (detached fraglist \`truesize\` reclaim, \`MilkFlint 1.0.0b9\` \`skbuff.c\` hunk preserving \`CVE-2026-22979\`); \`703-02\` rebased for 2-arg \`nf_ct_refresh(ct, timeout)\`.
- **Kernel BTF (\`/sys/kernel/btf/vmlinux\`) + \`/usr/bin/einat\` v0.2.0 bundled in ROM** (\`>= 32 MB\` flash): RFC 4787 Full Cone NAT (NAT 1 / Open) via eBPF TCX while preserving **post-IFB SFO + SQM \`cake\`/\`cake_mq\`**.
- **Validated live on \`Acer Predator Connect W6x\`**: \`Waveform A+\` **\`699.5 / 626.6 Mbps\`** (\`DL +0 / UL +0 ms\`, jitter \`1 ms\`, test \`3781158b\`); monitored stress suite \`0%\` loss (\`UL 650.2 Mbps / 4.58 ms\`, \`Bidir UL 645.1 Mbps / 4.25 ms\`, \`100/100\` TCP/TLS churn in \`1.29s\`, \`54.3 °C\` peak, \`0\` kernel errors).
- **Sysfs capability export**: \`/sys/kernel/ark_caps\` reports \`ark_rev=4\`, \`btf=1\`, \`pppoe_gso_650=1\`, \`fraglist_truesize_729=1\`, \`mtk_wed_dfree_738=1\`."
			;;
	esac
elif [ "${ARK_KERNEL_REV}" = "ark7" ]; then
	case "$REL_TAG" in
		*wr3000*)
			_rel_notes_highlights="### Highlights (\`ark7\` — OpenWrt \`v25.12.7\` / Linux \`6.12.122\`, \`16 MB SPI-NOR\`, \`BTF=n\`, \`ARK Router v3.0.0\`)
- **31 surgical kernel patches (19 generic + 12 Filogic) + 14 \`mt76 -r5\` Wi-Fi 6 stability patches** (\`0 fuzz / 0 rejects\`): adds \`651\` (lockless 4Q PPPoE + direct xmit), \`999-9920\` (\`mtk_eth_soc\` TX DIM cap), \`999-9921\` (DSA conduit BQL + \`q_tx_sch\` multi-gig guard), and full \`mt76 -r5\` Wi-Fi 6 patch set.
- **16 MB SPI-NOR safe budget (\`BTF=n\`, pure \`nftables\`)**: \`CONFIG_ALL_KMODS=y\` signed kmod feed (including \`sch_fq.ko\`), zero legacy \`mwan3\`/\`iptables\`/\`owut\` bloat, \`ARK Router v3.0.0\` Dual-Role (Main Router OR AP Satellite) + \`ark-shaperd\` v2 + \`ark-coned\` v1.0 bundled cleanly with \`>= 2.0 MiB\` projected \`/overlay\` free.
- **Sysfs capability export**: \`/sys/kernel/ark_caps\` reports \`ark_rev=7\`, \`pppoe_mq_lockless=1\`, \`mtk_tx_dim_cap=1\`, \`mtk_dsa_multigig_guard=1\`, \`cake_mq_tin_fix=1\`, \`cake_timer_slack=1\`, \`spi_mt65xx_fix=1\`, \`hz_250=1\`, \`preempt_voluntary=1\`, \`pppoe_gso_650=1\`, \`fraglist_truesize_729=1\`, \`mtk_wed_dfree_738=1\` (no \`btf=1\` on 16 MB SPI-NOR)."
			;;
		*)
			_rel_notes_highlights="### Highlights (\`ark7\` — OpenWrt \`v25.12.7\` / Linux \`6.12.122\`, \`BTF=y\` + \`ARK Shaper v2\` + \`ARK Cone v1.0\` + \`ARK Router v3.0.0 Full\`)
- **31 surgical kernel patches (19 generic + 12 Filogic) + 14 \`mt76 -r5\` Wi-Fi 6 stability patches** (\`0 fuzz / 0 rejects\`): adds \`651\` (lockless 4Q PPPoE + direct xmit), \`999-9920\` (\`mtk_eth_soc\` TX DIM cap), \`999-9921\` (DSA conduit BQL + \`q_tx_sch\` multi-gig guard), and full \`mt76 -r5\` Wi-Fi 6 patch set on top of \`ark6\` (\`701-08..10\`, \`995-06\`, \`HZ=250\` + \`PREEMPT_VOLUNTARY\`).
- **Complete \`v3.0.0\` Ecosystem Bundled in \`/rom\`**: **\`ARK Router v3.0.0 Full\`** (UI v3 Turbo, 5-chunk lazy load, batch RPC, 7,518-key triple i18n) + **\`ARK Shaper v2\`** (eBPF TCX + EDT \`sch_fq\` + Rust \`ark-shaperd\`) + **\`ARK Cone v1.0\`** (Full Cone NAT + UPnP/NAT-PMP/PCP + Anti-Sweep Rust \`ark-coned\`) + **\`einat v0.2.0\`** (\`BTF=y\`).
- **Sysfs capability export**: \`/sys/kernel/ark_caps\` reports \`ark_rev=7\`, \`btf=1\`, \`pppoe_mq_lockless=1\`, \`mtk_tx_dim_cap=1\`, \`mtk_dsa_multigig_guard=1\`, \`cake_mq_tin_fix=1\`, \`cake_timer_slack=1\`, \`spi_mt65xx_fix=1\`, \`hz_250=1\`, \`preempt_voluntary=1\`, \`pppoe_gso_650=1\`, \`fraglist_truesize_729=1\`, \`mtk_wed_dfree_738=1\`."
			;;
	esac
elif [ "${ARK_KERNEL_REV}" = "ark6" ]; then
	case "$REL_TAG" in
		*wr3000*)
			_rel_notes_highlights="### Highlights (\`ark6\` — OpenWrt \`v25.12.7\` / Linux \`6.12.122\`, \`16 MB SPI-NOR\`, \`BTF=n\`)
- **29 surgical patches (0 fuzz / 0 rejects)**: \`701-08\` (\`cake_mq\` tin-override fix), \`701-09\` (cached \`q->timer_slack\` for shaper waits), \`701-10\` (per-tin \`prandom\` flow-quantum dithering), \`995-06\` (\`spi-mt65xx\` timeout race fix), \`001-filogic-hz250-preempt-voluntary\` (\`HZ=250\` + \`PREEMPT_VOLUNTARY\`), and \`990-14\` refreshed for \`6.12.122\` (0-fuzz).
- **16 MB SPI-NOR safe budget (\`BTF=n\`)**: \`cudy_wr3000-v1\` built locally at \`13,631,766 B\` (\`524 KB\` below the \`14,155,776 B\` safe ceiling, \`~2,111 KiB\` projected \`/overlay\` free).
- **Sysfs capability export**: \`/sys/kernel/ark_caps\` reports \`ark_rev=6\`, \`cake_mq_tin_fix=1\`, \`cake_timer_slack=1\`, \`spi_mt65xx_fix=1\`, \`hz_250=1\`, \`preempt_voluntary=1\`, \`pppoe_gso_650=1\`, \`fraglist_truesize_729=1\`, \`mtk_wed_dfree_738=1\` (no \`btf=1\` on 16 MB SPI-NOR)."
			;;
		*)
			_rel_notes_highlights="### Highlights (\`ark6\` — OpenWrt \`v25.12.7\` / Linux \`6.12.122\`, \`BTF=y\` + \`einat v0.2.0\`)
- **29 surgical patches (0 fuzz / 0 rejects)**: adds \`701-09\` (cached \`q->timer_slack\` in \`cake_configure_rates()\` for shaper-wait sites; \`-80.0%\` \`arch_timer\` CPU0, \`-70.0%\` \`NET_TX\` CPU0, \`-5.8pp\` CPU0 on W6x \`ark5-exp\` A/B) and \`701-10\` (per-tin \`prandom_u32_state\` flow-quantum dithering) on top of \`ark5\` (\`995-06\` \`spi-mt65xx\` timeout fix, \`701-08\` \`cake_mq\` tin-override fix, \`HZ=250\` + \`PREEMPT_VOLUNTARY\`); \`990-14\` refreshed for \`6.12.122\` (0-fuzz).
- **Kernel BTF (\`/sys/kernel/btf/vmlinux\`) + \`/usr/bin/einat\` v0.2.0 bundled in ROM** (\`>= 32 MB\` flash): RFC 4787 Full Cone NAT via eBPF TCX while preserving **post-IFB SFO + SQM \`cake\`/\`cake_mq\`**.
- **Sysfs capability export**: \`/sys/kernel/ark_caps\` reports \`ark_rev=6\`, \`btf=1\`, \`cake_mq_tin_fix=1\`, \`cake_timer_slack=1\`, \`spi_mt65xx_fix=1\`, \`hz_250=1\`, \`preempt_voluntary=1\`, \`pppoe_gso_650=1\`, \`fraglist_truesize_729=1\`, \`mtk_wed_dfree_738=1\`."
			;;
	esac
else
	_rel_notes_highlights="### Highlights (\`${ARK_KERNEL_REV}\`)
- OpenWrt \`${OPENWRT_TAG}\` / Linux \`${KVER_FULL}\` (\`vermagic: ${VERMAGIC}\`)."
fi

NOTES="## ARK Router Kernel \`v${REL_TAG}\` (OpenWrt \`${OPENWRT_TAG}\` / Linux \`${KVER_FULL}\`)

Built & verified locally offline (\`vermagic: ${VERMAGIC}\`, signed kmod feed: \`${FEED_BASE}/${REL_TAG}/\` with \`${KMOD_COUNT}\` kmods + official OpenWrt \`${OPENWRT_RELEASE}\` userspace CDN).

${_rel_notes_highlights}

### Which File Should I Download? / Qual Arquivo Baixar?
| File | Size | Who Needs It |
| :--- | :---: | :--- |
| **\`${_rel_bin}\`** | ${_rel_bin_mb} | **Router Owners (hardware-validated target already running OpenWrt)** — flash via \`sysupgrade -v\` (NEVER \`-F\`). |
| \`SHA256SUMS\` | < 1 KB | Integrity checksum verification before flashing. |
| \`${_rel_man}\` | ~8 KB | Exact list of all preinstalled packages in SquashFS. |
| \`ark-imagebuilder-${REL_TAG}-mediatek-filogic.Linux-aarch64.tar.zst\` | ~100 MB | **Developers / Builders only** — assemble custom package presets in ~60 s without recompiling the kernel. |

### 1. Run Read-Only Preflight Check on Your Router BEFORE Flashing
\`\`\`sh
wget -qO- ${FEED_BASE}/check.sh | sh
\`\`\`
Checks exact \`board_name\` (\`-stock\` vs \`-ubootmod\` anti-brick guard), OpenWrt release, free \`/tmp\` & \`/overlay\`, TLS to the signed kmod feed, and audits **every \`kmod-*\` currently installed on your router** against this release's \`kmods-list.txt\`.

### 2. Included Patches (31 surgical kernel patches + 14 \`mt76 -r5\` Wi-Fi 6 patches)
- **Generic (19 patches — all OpenWrt 25.12 targets)**: PPPoE GRO+GSO (\`650-v7.2\`), **lockless 4Q PPPoE + direct xmit (\`651\`)**, \`cake_mq\` on \`ifb*\` + tin-override fix + cached shaper timer slack + per-tin \`prandom\` (\`701-03..10\`), flowtable \`MAXACK\`/\`CLOSING\` (\`703-01/02\`), SFO post-\`ifb\` + \`direct_xmit\` (\`999-714..717\`), DSA NAPI (\`999-723\`), fraglist \`truesize\` reclaim (\`999-729\`), \`/sys/kernel/ark_caps\` (\`999-999\`, \`ark_rev=7\`, \`pppoe_mq_lockless=1\`, \`mtk_tx_dim_cap=1\`, \`mtk_dsa_multigig_guard=1\`).
- **Filogic-only (12 patches)**: \`HZ=250\` + \`PREEMPT_VOLUNTARY\` (\`001-filogic-hz250-preempt-voluntary\`), \`spi-mt65xx\` timeout race fix (\`995-06\`), \`mtk_eth_soc\` 4-queue WAN TX (\`999-9915\`), **TX DIM cap (\`999-9920\`)**, **DSA conduit BQL + \`q_tx_sch\` multi-gig guard (\`999-9921\`)**, DMA RX (\`990-11..13\`), \`rx_dim_max_us\` (\`990-14\`, 0-fuzz, kept at \`0\`), \`dsa_gro\` (\`990-19\`, \`-81%\` Core 3 \`NET_RX\`), \`mtk_wed\` (\`995-04\`, \`995-05\` / \`738-v7.5\`).
- **Wi-Fi 6 \`mt76 -r5\` (14 stability patches)**: \`0401\`, \`0403..0408\`, \`0410..0416\` (clock leak fix, TWT/mutex/rate-control/regd locking, BF/LDPC masks, RX reorder & bounds fixes).
- **Retired in \`ark4\` (merged upstream in \`v25.12.7\` / \`6.12.122\`)**: \`625-v7.4-pppoe\`, \`001-sysupgrade\`, \`995-01..03\`.

### 3. Missing a \`kmod-*\` or Different Router?
Linux enforces strict \`vermagic\` matching — any extra \`kmod-*\` not in \`kmods-list.txt\` must be compiled from this repo with the exact same \`upstream.env\` and patch queue. See [\`docs/08-portar-outros-dispositivos.md\`](https://github.com/Despensativo/ark-router-kernel/blob/main/docs/08-portar-outros-dispositivos.md) or [\`AGENTS.md\`](https://github.com/Despensativo/ark-router-kernel/blob/main/AGENTS.md).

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
