#!/usr/bin/env bash
# Run entirely on dummy bytes. Never use signing credentials in this test.
set -euo pipefail
unset TRIAL_PASSWORD TRIAL_STORE
umask 077
d=$(mktemp -d)
trap 'gpgconf --homedir "$d/gpg" --kill gpg-agent >/dev/null 2>&1 || true; rm -rf -- "$d"' EXIT
mkdir "$d/gpg" "$d/bin" "$d/out"
export GNUPGHOME="$d/gpg" TRIAL_STORE="$d/fixture" TRIAL_PASSWORD=synthetic
printf 'not a keystore' > "$TRIAL_STORE"
if java tools/VerifySigner.java >"$d/log" 2>&1; then exit 1; fi
grep -q 'Signer verification failed' "$d/log"
if grep -Fq "$TRIAL_PASSWORD" "$d/log"; then exit 1; fi
# Stub only the Java signing challenge for the encryption round trip.
printf '#!/bin/sh\nexit 0\n' > "$d/bin/java"
cat > "$d/bin/gpg" <<'STUB'
#!/usr/bin/env bash
[[ -z ${TRIAL_PASSWORD:-} && -z ${TRIAL_STORE:-} ]] || exit 1
exec /usr/bin/gpg --batch --pinentry-mode loopback --passphrase-fd 3 "$@" 3<<<"disposable-test-only"
STUB
chmod 700 "$d/bin/"*
export PATH="$d/bin:$PATH"
if bash tools/owner_backup.sh "$PWD"; then exit 1; fi
bash tools/owner_backup.sh "$d/out"
test "$(stat -c %a "$d/out/chutki.jks.gpg")" = 600
if bash tools/owner_backup.sh "$d/out"; then exit 1; fi
unset TRIAL_PASSWORD TRIAL_STORE
gpg --decrypt "$d/out/chutki.jks.gpg" | cmp -s "$d/fixture" -
echo 'Synthetic backup, restore, access mode, Git exclusion and overwrite checks passed'
