#!/bin/sh
# Build a ready-to-flash sysupgrade image for ANY of the 182 mediatek/filogic models in ~60s
# using an already-compiled ARK Custom ImageBuilder tarball (zero kernel compilation!).
#
# Usage:
#   scripts/build-model-local.sh <imagebuilder.tar.zst> <profile> [router-full|router-lite-16mb|clean] [extra_pkgs]
#
# Example (Acer W6x):
#   scripts/build-model-local.sh ark-imagebuilder-25.12.6-ark1-mediatek-filogic.tar.zst acer_predator-w6x-stock router-full
# Example (Cudy WR3000 v1 16 MB SPI main-router test):
#   scripts/build-model-local.sh ark-imagebuilder-25.12.6-ark1-mediatek-filogic.tar.zst cudy_wr3000-v1 router-lite-16mb
set -eu

if [ $# -lt 2 ]; then
	echo "Usage: $0 <imagebuilder.tar.zst> <profile> [router-full|router-lite-16mb|clean] [extra_pkgs]" >&2
	exit 2
fi

IB_TAR="$1"
PROFILE="$2"
PRESET="${3:-router-full}"
EXTRA_PKGS="${4:-}"

SCRIPT_DIR="$(CDPATH='' cd -- "$(dirname "$0")" && pwd)"
REPO_DIR="$(CDPATH='' cd -- "$SCRIPT_DIR/.." && pwd)"
WORK_DIR="${ARK_IB_WORKDIR:-$REPO_DIR/build/ib-work}"

[ -f "$IB_TAR" ] || { echo "ERROR: ImageBuilder tarball not found: $IB_TAR" >&2; exit 1; }

rm -rf "$WORK_DIR"
mkdir -p "$WORK_DIR"
tar --zstd -xf "$IB_TAR" -C "$WORK_DIR"
IB_DIR="$(find "$WORK_DIR" -mindepth 1 -maxdepth 1 -type d | head -n 1)"
[ -n "$IB_DIR" ] || { echo "ERROR: Could not locate extracted ImageBuilder directory" >&2; exit 1; }

PKGS=""
if [ "$PRESET" != "clean" ]; then
	PRESET_FILE="$REPO_DIR/presets/${PRESET}.pkgs"
	[ -f "$PRESET_FILE" ] || { echo "ERROR: Unknown preset: $PRESET ($PRESET_FILE not found)" >&2; exit 1; }
	PKGS="$(grep -vE '^[[:space:]]*(#|$)' "$PRESET_FILE" | tr '\n' ' ')"
fi
[ -n "$EXTRA_PKGS" ] && PKGS="${PKGS} ${EXTRA_PKGS}"

FILES_OPT=""
if [ -d "$IB_DIR/ark-files" ]; then
	FILES_OPT="FILES=$IB_DIR/ark-files"
fi

echo "[INFO] Building profile=$PROFILE preset=$PRESET ..."
# shellcheck disable=SC2086
make -C "$IB_DIR" image PROFILE="$PROFILE" PACKAGES="$PKGS" $FILES_OPT

OUT_DIR="$REPO_DIR/out/${PROFILE}"
mkdir -p "$OUT_DIR"
cp -f "$IB_DIR"/bin/targets/*/*/*"$PROFILE"* "$OUT_DIR/" 2>/dev/null || true
(cd "$OUT_DIR" && sha256sum * > SHA256SUMS 2>/dev/null || shasum -a 256 * > SHA256SUMS)
echo "[OK] Images written to: $OUT_DIR"
ls -lh "$OUT_DIR"
