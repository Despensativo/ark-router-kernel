#!/bin/sh
# ARK Router Kernel — Read-Only Preflight & Anti-Brick Compatibility Checker
# Runs directly on ANY OpenWrt router (BusyBox ash, apk or opkg, zero changes made).
#
# Usage (from router SSH):
#   wget -qO- https://despensativo.github.io/ark-router-kernel/check.sh | sh
#   # Optional: verify a downloaded sysupgrade .bin (SHA-256 + sysupgrade -T):
#   wget -qO /tmp/ark-check.sh https://despensativo.github.io/ark-router-kernel/check.sh
#   sh /tmp/ark-check.sh /tmp/ark-sysupgrade.bin
set -eu

FEED_BASE="${ARK_KMOD_FEED_BASE:-https://despensativo.github.io/ark-router-kernel}"
FEED_BASE="${FEED_BASE%/}"
CATALOG_URL="${FEED_BASE}/catalog.txt"
BIN_PATH="${1:-}"

TMP_DIR="/tmp/ark-kernel-check.$$"
mkdir -p "$TMP_DIR"
cleanup() { rm -rf "$TMP_DIR"; }
trap cleanup EXIT INT TERM

# Color helpers (auto-disabled if not a TTY)
if [ -t 1 ]; then
	C_OK="$(printf '\033[1;32m')"
	C_WARN="$(printf '\033[1;33m')"
	C_ERR="$(printf '\033[1;31m')"
	C_INFO="$(printf '\033[1;36m')"
	C_RST="$(printf '\033[0m')"
else
	C_OK=""; C_WARN=""; C_ERR=""; C_INFO=""; C_RST=""
fi

ok()   { printf '%s[OK]%s   %s\n' "$C_OK" "$C_RST" "$*"; }
warn() { printf '%s[WARN]%s %s\n' "$C_WARN" "$C_RST" "$*"; }
err()  { printf '%s[FAIL]%s %s\n' "$C_ERR" "$C_RST" "$*"; }
info() { printf '%s[INFO]%s %s\n' "$C_INFO" "$C_RST" "$*"; }

# Strict-TLS HTTP fetch helper (NEVER skips certificate validation)
fetch_url() {
	_url="$1"
	_dst="$2"
	if command -v uclient-fetch >/dev/null 2>&1; then
		uclient-fetch -q -T 15 -O "$_dst" "$_url" 2>"$TMP_DIR/fetch.err"
	elif command -v curl >/dev/null 2>&1; then
		curl -fsSL --connect-timeout 10 --max-time 20 "$_url" -o "$_dst" 2>"$TMP_DIR/fetch.err"
	elif command -v wget >/dev/null 2>&1; then
		wget -q -T 15 -O "$_dst" "$_url" 2>"$TMP_DIR/fetch.err"
	else
		printf 'No HTTPS client found (uclient-fetch/curl/wget)\n' > "$TMP_DIR/fetch.err"
		return 1
	fi
}

json_str() {
	_key="$1"
	_file="$2"
	_expr="${3:-@.$1}"
	if command -v jsonfilter >/dev/null 2>&1; then
		_out="$(jsonfilter -i "$_file" -e "$_expr" 2>/dev/null | head -n 1 | tr -d '\r\n' || true)"
		if [ -n "$_out" ]; then
			printf '%s\n' "$_out"
			return 0
		fi
	fi
	awk -v k="\"${_key}\"" '
		match($0, k "[ \t]*:[ \t]*\"[^\"]*\"") {
			val = substr($0, RSTART, RLENGTH)
			sub("^" k "[ \t]*:[ \t]*\"", "", val)
			sub("\"$", "", val)
			print val
			exit
		}
	' "$_file"
}

printf '\n====================================================================\n'
printf ' ARK Router Kernel — Pre-Check Anti-Brick & Compatibilidade (RO)\n'
printf ' (100%% somente leitura — nenhuma alteracao sera feita no roteador)\n'
printf '====================================================================\n\n'

# 1. Inspect local router identity
BOARD_JSON="$TMP_DIR/board.json"
BOARD_NAME=""
MODEL=""
TARGET=""
OWRT_VER=""
KVER="$(uname -r 2>/dev/null || echo unknown)"

if command -v ubus >/dev/null 2>&1 && ubus call system board > "$BOARD_JSON" 2>/dev/null; then
	BOARD_NAME="$(json_str board_name "$BOARD_JSON")"
	MODEL="$(json_str model "$BOARD_JSON")"
	TARGET="$(json_str target "$BOARD_JSON" '@.release.target')"
	OWRT_VER="$(json_str version "$BOARD_JSON" '@.release.version')"
fi
[ -n "$BOARD_NAME" ] || [ ! -f /tmp/sysinfo/board_name ] || BOARD_NAME="$(cat /tmp/sysinfo/board_name 2>/dev/null || true)"
[ -n "$MODEL" ] || [ ! -f /tmp/sysinfo/model ] || MODEL="$(cat /tmp/sysinfo/model 2>/dev/null || true)"
if [ -f /etc/openwrt_release ]; then
	[ -n "$OWRT_VER" ] || OWRT_VER="$(sed -n "s/^DISTRIB_RELEASE=['\"]\([^'\"]*\)['\"].*/\1/p" /etc/openwrt_release | head -n 1)"
	[ -n "$TARGET" ] || TARGET="$(sed -n "s/^DISTRIB_TARGET=['\"]\([^'\"]*\)['\"].*/\1/p" /etc/openwrt_release | head -n 1)"
fi

PKG_MGR="unknown"
if command -v apk >/dev/null 2>&1; then
	PKG_MGR="apk"
elif command -v opkg >/dev/null 2>&1; then
	PKG_MGR="opkg"
fi

TMP_FREE_MB="$(df -m /tmp 2>/dev/null | awk 'NR==2 {print $4}')"
OVL_TOTAL_MB="$(df -m /overlay 2>/dev/null | awk 'NR==2 {print $2}')"
OVL_FREE_MB="$(df -m /overlay 2>/dev/null | awk 'NR==2 {print $4}')"
RAM_TOTAL_MB="$(awk '/^MemTotal:/ {printf "%d", $2/1024}' /proc/meminfo 2>/dev/null || echo 0)"
CPU_CORES="$(grep -c '^processor[[:space:]]*:' /proc/cpuinfo 2>/dev/null || echo 1)"

info "Modelo:        ${MODEL:-desconhecido}"
info "board_name:    ${BOARD_NAME:-desconhecido}"
info "Target:        ${TARGET:-desconhecido}"
info "OpenWrt:       ${OWRT_VER:-desconhecido} (kernel ${KVER}, pkg=${PKG_MGR})"
info "Hardware:      ${CPU_CORES} CPU(s) | RAM ${RAM_TOTAL_MB} MB | /tmp livre ${TMP_FREE_MB:-?} MB | /overlay ${OVL_FREE_MB:-?}/${OVL_TOTAL_MB:-?} MB"

if [ -f /sys/kernel/ark_caps ]; then
	ok "ARK Router Kernel JA ESTA ATIVO neste roteador:"
	sed 's/^/        /' /sys/kernel/ark_caps
elif [ -f /usr/lib/ark-kernel/caps ]; then
	ok "Manifesto ROM /usr/lib/ark-kernel/caps detectado neste roteador."
fi
printf '\n'

# 2. Fetch live catalog from GitHub Pages (verifies TLS + connectivity)
CAT_FILE="$TMP_DIR/catalog.txt"
info "Consultando catalogo oficial em ${CATALOG_URL} ..."
if ! fetch_url "$CATALOG_URL" "$CAT_FILE"; then
	err "Falha ao baixar catalogo HTTPS com validacao TLS."
	[ -s "$TMP_DIR/fetch.err" ] && sed 's/^/        /' "$TMP_DIR/fetch.err"
	printf '\nVerifique:\n'
	printf '  1) Relogio do roteador (NTP): date && ntpd -q -p pool.ntp.org\n'
	printf '  2) Pacotes TLS instalados: ca-bundle ca-certificates libustream-mbedtls\n'
	exit 1
fi
ok "Conexao HTTPS/TLS com o feed ARK (${FEED_BASE}) validada com sucesso."

# 3. Match exact board_name in catalog.txt
MATCH_LINE="$(awk -F'|' -v b="$BOARD_NAME" '($0 !~ /^#/) && ($1 == b) {print; exit}' "$CAT_FILE")"

if [ -z "$MATCH_LINE" ]; then
	printf '\n'
	# Anti-brick check: -stock vs -ubootmod mismatch!
	ALT_BOARD=""
	case "$BOARD_NAME" in
		*-ubootmod) ALT_BOARD="${BOARD_NAME%-ubootmod}-stock" ;;
		*-stock)    ALT_BOARD="${BOARD_NAME%-stock}-ubootmod" ;;
	esac
	if [ -n "$ALT_BOARD" ] && awk -F'|' -v b="$ALT_BOARD" '($0 !~ /^#/) && ($1 == b) {found=1} END{exit !found}' "$CAT_FILE"; then
		err "BLOQUEIO ANTI-BRICK: seu roteador usa layout '${BOARD_NAME}', mas o binario publicado e para '${ALT_BOARD}'!"
		printf '\n  [PERIGO] Layouts -stock e -ubootmod sao INCOMPATIVEIS entre si.\n'
		printf '           NUNCA tente instalar a imagem -stock em -ubootmod (nem usar sysupgrade -F)!\n'
		printf '  [SOLUCAO] Recompile o perfil exato (%s) seguindo:\n' "$BOARD_NAME"
		printf '            https://github.com/Despensativo/ark-router-kernel/blob/main/docs/08-portar-outros-dispositivos.md\n\n'
		exit 2
	fi

	warn "Nenhum binario pre-compilado VALIDADO em hardware para '${BOARD_NAME}' no catalogo atual."
	printf '\n  Modelos com binario pronto validado hoje:\n'
	awk -F'|' '($0 !~ /^#/) && NF>=7 {printf "    - %s (%s | %s)\n", $1, $2, $7}' "$CAT_FILE"
	printf '\n'
	case "$TARGET" in
		mediatek/filogic)
			info "Seu roteador E da familia mediatek/filogic (suporta todos os 29 patches: 19 genericos + 10 Filogic)."
			if [ -n "${OVL_TOTAL_MB:-}" ] && [ "$OVL_TOTAL_MB" -lt 12 ] 2>/dev/null; then
				warn "Flash reduzida detectada (/overlay=${OVL_TOTAL_MB} MB — provavel SPI 16 MB): use o preset enxuto 'router-lite-16mb'!"
			fi
			printf '  Para gerar a imagem do seu modelo sem recompilar o kernel (~60s com ImageBuilder):\n'
			printf '    Guia: https://github.com/Despensativo/ark-router-kernel/blob/main/docs/04-build-offline-e-release.md\n\n'
			;;
		*)
			info "Seu target (${TARGET:-outro}) usa outra arquitetura — os 19 patches universais (generic-only) funcionam nela!"
			printf '  Guia passo a passo para compilar para seu dispositivo:\n'
			printf '    https://github.com/Despensativo/ark-router-kernel/blob/main/docs/08-portar-outros-dispositivos.md\n\n'
			;;
	esac
	exit 0
fi

# Parse matched catalog entry
REL_TAG="$(printf '%s' "$MATCH_LINE" | awk -F'|' '{print $2}')"
CAT_TARGET="$(printf '%s' "$MATCH_LINE" | awk -F'|' '{print $3 "/" $4}')"
CAT_KVER="$(printf '%s' "$MATCH_LINE" | awk -F'|' '{print $5}')"
CAT_VERMAGIC="$(printf '%s' "$MATCH_LINE" | awk -F'|' '{print $6}')"
CAT_STATUS="$(printf '%s' "$MATCH_LINE" | awk -F'|' '{print $7}')"
BIN_NAME="$(printf '%s' "$MATCH_LINE" | awk -F'|' '{print $8}')"
BIN_SHA="$(printf '%s' "$MATCH_LINE" | awk -F'|' '{print $9}')"
STOCK_URL="$(printf '%s' "$MATCH_LINE" | awk -F'|' '{print $10}')"
RELEASE_URL="$(printf '%s' "$MATCH_LINE" | awk -F'|' '{print $11}')"
KMODS_URL="$(printf '%s' "$MATCH_LINE" | awk -F'|' '{print $12}')"
KMOD_CNT="$(printf '%s' "$MATCH_LINE" | awk -F'|' '{print $13}')"
CAT_ARK_VER="$(printf '%s' "$MATCH_LINE" | awk -F'|' '{print $14}')"

printf '\n'
ok "MODELO COMPATIVEL ENCONTRADO NO CATALOGO OFICIAL!"
info "Release:       v${REL_TAG} (${CAT_STATUS})"
[ -n "$CAT_ARK_VER" ] && info "ARK Router:    v${CAT_ARK_VER} (embutido na ROM)"
info "Target/Kernel: ${CAT_TARGET} | Linux ${CAT_KVER} (vermagic: ${CAT_VERMAGIC})"
info "Imagem:        ${BIN_NAME}"
info "SHA-256:       ${BIN_SHA}"
info "Download:      ${RELEASE_URL}"
info "Rollback Stock:${STOCK_URL}"
printf '\n'

# 4. Pre-flight environment checks
READY=1

if [ -n "$TARGET" ] && [ "$TARGET" != "$CAT_TARGET" ]; then
	err "Target divergente: roteador='${TARGET}' vs catalogo='${CAT_TARGET}'."
	READY=0
else
	ok "Target confirmado: ${CAT_TARGET}."
fi

case "$OWRT_VER" in
	25.12*) ok "Versao base OpenWrt compativel (${OWRT_VER}, apk)." ;;
	24.10*)
		warn "Voce esta no OpenWrt ${OWRT_VER} (opkg -> 25.12 usa apk). Faca backup completo antes e revise pacotes apos o upgrade."
		;;
	*)
		warn "Versao OpenWrt '${OWRT_VER}' diferente de 25.12.x — confirme compatibilidade e faca backup antes."
		;;
esac

if [ -n "${TMP_FREE_MB:-}" ] && [ "$TMP_FREE_MB" -ge 45 ] 2>/dev/null; then
	ok "Espaco livre em /tmp suficiente (${TMP_FREE_MB} MB >= 45 MB)."
else
	warn "Espaco em /tmp baixo (${TMP_FREE_MB:-?} MB). Libere memoria em /tmp antes de copiar o .bin (~30 MB)."
	READY=0
fi

# 5. Live kmod-* audit against feed kmods-list.txt
KMODS_LIST="$TMP_DIR/kmods-list.txt"
INSTALLED_KMODS="$TMP_DIR/installed-kmods.txt"
MISSING_KMODS="$TMP_DIR/missing-kmods.txt"
: > "$INSTALLED_KMODS"
: > "$MISSING_KMODS"

if [ "$PKG_MGR" = "apk" ]; then
	apk list -I 'kmod-*' 2>/dev/null | awk '{print $1}' | sed -E 's/-[0-9]+\.[0-9]+.*$//' | LC_ALL=C sort -u > "$INSTALLED_KMODS" || true
elif [ "$PKG_MGR" = "opkg" ]; then
	opkg list-installed 2>/dev/null | awk '$1 ~ /^kmod-/ {print $1}' | LC_ALL=C sort -u > "$INSTALLED_KMODS" || true
fi

INST_CNT="$(wc -l < "$INSTALLED_KMODS" | tr -d ' ')"

if [ -n "$KMODS_URL" ] && fetch_url "$KMODS_URL" "$KMODS_LIST"; then
	ok "Indice de kmods do feed baixado (${KMOD_CNT:-?} kmods assinados disponiveis em ${FEED_BASE}/${REL_TAG}/)."
	if [ "$INST_CNT" -gt 0 ]; then
		while IFS= read -r _km; do
			[ -n "$_km" ] || continue
			if ! grep -Fxq "$_km" "$KMODS_LIST"; then
				printf '%s\n' "$_km" >> "$MISSING_KMODS"
			fi
		done < "$INSTALLED_KMODS"
		MISS_CNT="$(wc -l < "$MISSING_KMODS" | tr -d ' ')"
		if [ "$MISS_CNT" -eq 0 ]; then
			ok "Auditoria de kmods: 100% dos seus ${INST_CNT} kmods instalados existem no feed ARK!"
		else
			warn "Auditoria de kmods: ${MISS_CNT} de ${INST_CNT} kmod(s) instalados NAO constam neste feed:"
			sed 's/^/        - /' "$MISSING_KMODS"
			printf '\n  [ATENCAO] O Linux exige vermagic identico para carregar kmods.\n'
			printf '            Se voce usa esses kmods, sera necessario recompilar a partir do repo\n'
			printf '            incluindo CONFIG_PACKAGE_<kmod>=m (veja docs/08-portar-outros-dispositivos.md).\n'
			printf '            (Nota: alguns kmods basicos como kmod-crypto-* ou built-in podem ja estar embutidos no kernel.)\n'
		fi
	else
		info "Nenhum pacote kmod-* listado localmente para comparar."
	fi
else
	warn "Nao foi possivel baixar ${KMODS_URL} para auditar kmods instalados."
fi

# 6. Test signed packages.adb reachability from router
ADB_URL="${FEED_BASE}/${REL_TAG}/targets/${CAT_TARGET}/kmods/${CAT_KVER}-1-${CAT_VERMAGIC}/packages.adb"
if fetch_url "$ADB_URL" "$TMP_DIR/packages.adb"; then
	ADB_SZ="$(wc -c < "$TMP_DIR/packages.adb" | tr -d ' ')"
	ok "Feed APK assinado acessivel ao vivo (${ADB_SZ} bytes): ${ADB_URL}"
else
	warn "Nao foi possivel acessar ${ADB_URL} agora."
	READY=0
fi

# 7. Optional verification of downloaded .bin file (SHA-256 + sysupgrade -T)
if [ -n "$BIN_PATH" ]; then
	printf '\n--- Validacao do arquivo local: %s ---\n' "$BIN_PATH"
	if [ ! -f "$BIN_PATH" ]; then
		err "Arquivo nao encontrado: ${BIN_PATH}"
		exit 1
	fi
	LOCAL_SHA="$(sha256sum "$BIN_PATH" | awk '{print $1}')"
	if [ "$LOCAL_SHA" = "$BIN_SHA" ]; then
		ok "SHA-256 IDENTICO ao oficial (${LOCAL_SHA})!"
	else
		err "SHA-256 DIVERGENTE! Arquivo corrompido ou versao errada — ABORTE O FLASH!"
		printf '        Esperado: %s\n' "$BIN_SHA"
		printf '        Local:    %s\n' "$LOCAL_SHA"
		exit 1
	fi
	if command -v sysupgrade >/dev/null 2>&1; then
		if sysupgrade -T "$BIN_PATH" >"$TMP_DIR/sysup-t.log" 2>&1; then
			ok "sysupgrade -T APROVADO (imagem valida para este hardware e layout)!"
		else
			err "sysupgrade -T RECUSOU A IMAGEM! NUNCA force com -F!"
			sed 's/^/        /' "$TMP_DIR/sysup-t.log"
			exit 1
		fi
	fi
fi

printf '\n====================================================================\n'
if [ "$READY" = "1" ]; then
	ok "PRE-CHECK CONCLUIDO: Roteador pronto para backup e instalacao segura!"
else
	warn "PRE-CHECK CONCLUIDO COM ALERTAS: revise os avisos acima antes de prosseguir."
fi
printf '====================================================================\n'
printf '\nPassos seguros para instalar (SEM -F):\n'
printf '  1) Backup de configs (salve fora do roteador):\n'
printf '     sysupgrade -b /tmp/backup-antes-ark.tar.gz\n'
printf '  2) Baixe tambem a imagem Stock oficial no seu PC (rollback < 2 min):\n'
printf '     %s\n' "$STOCK_URL"
printf '  3) Baixe a imagem ARK em /tmp e revalide SHA-256 + sysupgrade -T:\n'
printf '     wget -O /tmp/ark-check.sh %s/check.sh\n' "$FEED_BASE"
printf '     sh /tmp/ark-check.sh /tmp/%s\n' "$BIN_NAME"
printf '  4) Instale preservando configuracoes (NUNCA use -F):\n'
printf '     sysupgrade -v /tmp/%s\n\n' "$BIN_NAME"
