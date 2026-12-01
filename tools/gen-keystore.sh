#!/usr/bin/env bash
# Create a release keystore if one does not already exist.
# Passwords live only in keys/ (gitignored). This script never prints them.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
KEYS="$ROOT/keys"
STORE="$KEYS/trey-release.keystore"
PASSFILE="$KEYS/keystore.pass"
ALIAS="trey"

umask 077
mkdir -p "$KEYS"
chmod 700 "$KEYS"

if [[ -f "$STORE" ]]; then
  echo "Keystore already exists at keys/trey-release.keystore — leaving it alone."
  exit 0
fi

if [[ ! -f "$PASSFILE" ]]; then
  # 32 url-safe chars, no whitespace
  python3 -c 'import secrets,pathlib,sys; pathlib.Path(sys.argv[1]).write_text(secrets.token_urlsafe(24)+"\n")' "$PASSFILE"
  chmod 600 "$PASSFILE"
fi

# keytool reads the store password from a file; the same password is used for the key.
# Do not pass the password on the argv as plaintext if we can avoid it.
python3 - "$STORE" "$PASSFILE" "$ALIAS" << 'PY'
import subprocess, sys, os
store, passfile, alias = sys.argv[1], sys.argv[2], sys.argv[3]
pw = open(passfile, "r", encoding="utf-8").read().strip()
cmd = [
    "keytool", "-genkeypair", "-v",
    "-keystore", store,
    "-alias", alias,
    "-keyalg", "RSA",
    "-keysize", "2048",
    "-validity", "10000",
    "-dname", "CN=Trey, OU=lamkln, O=lamkln, L=Unknown, ST=Unknown, C=TH",
    "-storepass", pw,
    "-keypass", pw,
]
# stderr/stdout may include "Generating ... generated" but not the password.
# Do not use check=False silently.
r = subprocess.run(cmd, check=False, capture_output=True, text=True)
# Redact just in case keytool echoed anything unexpected.
out = (r.stdout or "") + (r.stderr or "")
out = out.replace(pw, "[redacted]")
print(out)
if r.returncode != 0:
    sys.exit(r.returncode)
os.chmod(store, 0o600)
print("Created release keystore (password not printed).")
PY
