#!/usr/bin/env bash
# Trusted owner runner only. Run after code review, device checks and secure provisioning.
set -euo pipefail
umask 077
: "${TRIAL_STORE:?Original mounted keystore required}"
: "${TRIAL_PASSWORD:?Use the runner secret manager}"
: "${LAST_DISTRIBUTED_CODE:?Check distribution history}"
: "${ANDROID_HOME:?Android SDK required}"
test -s "$TRIAL_STORE"
test ! -e verified || { echo 'Use a clean build directory to avoid stale artifacts.' >&2; exit 1; }
python3 - <<'PY'
from pathlib import Path
import os,re
from urllib.parse import urlsplit
code=int(re.search(r'^version: [0-9.]+\+(\d+)$',Path('pubspec.yaml').read_text(),re.M)[1])
if not 2<=int(os.environ['LAST_DISTRIBUTED_CODE'])<code:
    raise SystemExit('Refusing a downgrade or reused version code')
origin=os.environ.get('CHAT_ORIGIN','')
parts=urlsplit(origin)
if origin and (parts.scheme!='https' or not parts.hostname or parts.username is not None or
               parts.password is not None or parts.path not in ('','/') or parts.query or parts.fragment):
    raise SystemExit('Invalid public service origin')
PY
fingerprint=$(keytool -exportcert -alias chutki -keystore "$TRIAL_STORE" -storepass:env TRIAL_PASSWORD |
  openssl dgst -sha256 | awk '{print $NF}')
test "$fingerprint" = "$(cat tools/signer.sha256)" || { echo 'Original signer mismatch.' >&2; exit 1; }
case "${PREMIUM:-false}" in true|false) ;; *) exit 1 ;; esac
flutter build apk --no-pub --release --dart-define="PREMIUM_TRIAL=${PREMIUM:-false}" --dart-define="CHAT_ORIGIN=${CHAT_ORIGIN:-}"
unset TRIAL_PASSWORD
python3 tools/verify_release.py
