#!/usr/bin/env bash
# macOS / Linux version of 0-fix-certificates.ps1: for "CERTIFICATE_VERIFY_FAILED ... self-signed
# certificate in certificate chain" on a company network that inspects HTTPS traffic.
# Builds one bundle from the certificates this machine already trusts (which include your company's)
# and points the Azure CLI, Azure SDKs and Python at it. Nothing is turned off.
#   ./readiness/0-fix-certificates.sh        then open a new terminal
set -euo pipefail
OUT="$HOME/.ca-bundle-with-corporate.pem"
: > "$OUT"
if [ "$(uname)" = "Darwin" ]; then
  security find-certificate -a -p /System/Library/Keychains/SystemRootCertificates.keychain >> "$OUT"
  security find-certificate -a -p /Library/Keychains/System.keychain >> "$OUT"            # company certificates live here
  security find-certificate -a -p "$HOME/Library/Keychains/login.keychain-db" >> "$OUT" 2>/dev/null || true
else
  for f in /etc/ssl/certs/ca-certificates.crt /etc/pki/tls/certs/ca-bundle.crt; do [ -f "$f" ] && cat "$f" >> "$OUT" && break; done
fi
PROFILE="$HOME/.zshrc"; [ -n "${BASH_VERSION:-}" ] && [ "$(basename "${SHELL:-}")" = "bash" ] && PROFILE="$HOME/.bashrc"
grep -q 'ca-bundle-with-corporate' "$PROFILE" 2>/dev/null || cat >> "$PROFILE" <<EOF

# Company network certificates for the Azure CLI and Python (added by 0-fix-certificates.sh)
export REQUESTS_CA_BUNDLE="$OUT"
export SSL_CERT_FILE="$OUT"
EOF
echo "Saved $OUT and added it to $PROFILE. Open a new terminal, then sign in again."
