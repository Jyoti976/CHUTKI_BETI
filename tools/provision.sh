#!/usr/bin/env bash
# Run once on a trusted owner's machine with a mounted encrypted backup.
set -euo pipefail
umask 077
repo=Jyoti976/CHUTKI_BETI
[[ $(gh api "repos/$repo" --jq .private) == true ]] || { echo "Use the private repository for signing."; exit 1; }
gh api "repos/$repo/actions/secrets/public-key" >/dev/null
dir=${1:?Pass an absolute encrypted backup directory outside Git}
[[ "$dir" = /* && -d "$dir" && ! -L "$dir" ]]
if git -C "$dir" rev-parse --is-inside-work-tree >/dev/null 2>&1; then exit 1; fi
file="$dir/chutki.jks"
if [[ ! -e "$file" ]]; then
  [[ -z $(gh api "repos/$repo/actions/variables" --jq '.variables[] | select(.name=="CERT_SHA256")') ]] || exit 1
  echo "Save the new password separately in your password manager. Use the same key password."
  keytool -genkeypair -keystore "$file" -storetype PKCS12 -alias chutki -keyalg RSA -keysize 3072 -validity 12000 -dname 'CN=Chutki Beti'
fi
read -rsp "Signing password: " TRIAL_PASSWORD
echo
export TRIAL_PASSWORD
fingerprint=$(keytool -exportcert -alias chutki -keystore "$file" -storepass:env TRIAL_PASSWORD | openssl dgst -sha256 | awk '{print $NF}')
prior=$(gh api "repos/$repo/actions/variables" --jq '.variables[] | select(.name=="CERT_SHA256") | .value')
[[ -z "$prior" || "$prior" == "$fingerprint" ]] || { echo 'Certificate mismatch'; exit 1; }
gh variable set CERT_SHA256 --repo "$repo" --body "$fingerprint"
base64 <"$file" | gh secret set TRIAL_STORE_B64 --repo "$repo"
printf %s "$TRIAL_PASSWORD" | gh secret set TRIAL_PASSWORD --repo "$repo"
unset TRIAL_PASSWORD
