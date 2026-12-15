#!/bin/sh
# Generate an OpenWrt 25.12 apk ECDSA (prime256v1) signing keypair.
# Commits ONLY the public key (files-common/etc/apk/keys/ark-kernel.pem).
# NEVER commit private-key.pem! Store it in GitHub Actions Secret ARK_APK_SIGN_PRIV_PEM + offline backup.
set -eu

SCRIPT_DIR="$(CDPATH='' cd -- "$(dirname "$0")" && pwd)"
REPO_DIR="$(CDPATH='' cd -- "$SCRIPT_DIR/.." && pwd)"
PRIV="$REPO_DIR/private-key.pem"
PUB="$REPO_DIR/files-common/etc/apk/keys/ark-kernel.pem"

if [ -f "$PRIV" ]; then
	echo "ERROR: $PRIV already exists. Remove or back it up first if you intentionally want to rotate keys." >&2
	exit 1
fi

mkdir -p "$(dirname "$PUB")"
umask 077
openssl ecparam -name prime256v1 -genkey -noout -out "$PRIV"
chmod 600 "$PRIV"
openssl ec -in "$PRIV" -pubout -out "$PUB"
chmod 644 "$PUB"

echo ""
echo "[OK] Keypair generated:"
echo "  Public  (safe to commit): $PUB"
echo "  Private (DO NOT COMMIT!): $PRIV"
echo ""
echo "Next steps:"
echo "  1. Back up \"$PRIV\" in an encrypted offline vault (e.g. macOS Keychain / 1Password / encrypted disk image)."
echo "  2. Run local offline builds with 'sh scripts/build-core-local.sh pilot' (or set ARK_SIGN_PRIV_KEY=/path/to/private-key.pem)."
echo "  3. Commit ONLY \"$PUB\" so every built image trusts your signed kmod feed."
echo "  4. (Optional, only if using manual GitHub Actions) gh secret set ARK_APK_SIGN_PRIV_PEM < \"$PRIV\""
