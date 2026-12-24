#!/usr/bin/env bash
# One-time: generate (or reuse) the Sparkle 2 EdDSA signing key for TokenMeter,
# store the private key in GitHub Actions secret SPARKLE_ED_PRIVATE_KEY,
# and write the public key to scripts/sparkle-public-key.txt (commit it).
set -euo pipefail
cd "$(dirname "$0")/.."

command -v gh >/dev/null || { echo "need gh: brew install gh"; exit 1; }
gh auth status >/dev/null 2>&1 || { echo "gh is not logged in: gh auth login"; exit 1; }
REPO="$(gh repo view --json nameWithOwner -q .nameWithOwner)"
echo "Repository: $REPO"

./scripts/fetch-sparkle.sh
BIN="vendor/Sparkle/bin"
ACCOUNT="tokenmeter"
PUB_FILE="scripts/sparkle-public-key.txt"

CURRENT="$(tr -d '[:space:]' < "$PUB_FILE" 2>/dev/null || true)"

echo "Creating or reusing Sparkle EdDSA key in Keychain (account: $ACCOUNT)..."
"$BIN/generate_keys" --account "$ACCOUNT" >/dev/null
PUB="$("$BIN/generate_keys" --account "$ACCOUNT" -p | tr -d '[:space:]')"
[[ -n "$PUB" ]] || { echo "error: could not read Sparkle public key"; exit 1; }

if [[ -n "$CURRENT" && "$CURRENT" != "$PUB" ]]; then
  echo "error: $PUB_FILE already contains a different public key:"
  echo "  $CURRENT"
  echo "Replacing it would stop existing installs from accepting updates. Aborting."
  exit 1
fi

TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
"$BIN/generate_keys" --account "$ACCOUNT" -x "$TMP/key" >/dev/null
gh secret set SPARKLE_ED_PRIVATE_KEY --repo "$REPO" < "$TMP/key"

printf '%s\n' "$PUB" > "$PUB_FILE"

echo
echo "Public key written to $PUB_FILE: $PUB"
echo "Secret SPARKLE_ED_PRIVATE_KEY set on $REPO."
echo "Keep a backup of Keychain item \"$ACCOUNT\" (Private key for signing Sparkle updates)."
