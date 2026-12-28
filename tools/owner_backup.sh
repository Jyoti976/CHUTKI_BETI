#!/usr/bin/env bash
# Trusted private terminal only. The export passphrase is handled by GnuPG.
set -euo pipefail
umask 077
: "${TRIAL_STORE:?Mount original keystore outside Git}"
: "${TRIAL_PASSWORD:?Use the trusted runner secret manager}"
[[ $# == 1 && "$1" == /* && -d "$1" ]] || { echo "Specify a private absolute backup directory." >&2; exit 1; }
dest=$(realpath -e -- "$1")
root=$(git rev-parse --show-toplevel)
[[ "$PWD" == "$root" && "$dest/" != "$root/"* && "$dest" != / ]]
if git -C "$dest" rev-parse --git-dir >/dev/null 2>&1; then
  echo 'Backups must stay outside Git.' >&2
  exit 1
fi
[[ -O "$dest" && $(stat -c %a "$dest") == 700 ]] || { echo 'Use an owner-only directory (0700).' >&2; exit 1; }
out="$dest/chutki.jks.gpg"
[[ ! -e "$out" && ! -L "$out" ]] || { echo 'Backup already exists.' >&2; exit 1; }
java tools/VerifySigner.java
unset TRIAL_PASSWORD
sourcefile=$TRIAL_STORE
unset TRIAL_STORE
work=$(mktemp -d "$dest/.export-XXXXXXXX")
trap 'rm -f -- "$work/archive"; rmdir -- "$work"' EXIT
# Stream the decrypted comparison directly to cmp. Never write plaintext.
gpg --no-options --no-symkey-cache --cipher-algo AES256 --symmetric --output "$work/archive" < "$sourcefile"
gpg --no-options --no-symkey-cache --decrypt "$work/archive" | cmp -s -- "$sourcefile" -
ln -T -- "$work/archive" "$out"
echo 'Verified encrypted keystore backup created. Retain both passwords separately.'
