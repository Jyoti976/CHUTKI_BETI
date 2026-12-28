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
from tools.verify_release import check_version
check_version(code,os.environ['LAST_DISTRIBUTED_CODE'])
origin=os.environ.get('CHAT_ORIGIN','')
parts=urlsplit(origin)
if origin and (parts.scheme!='https' or not parts.hostname or parts.username is not None or
               parts.password is not None or parts.path not in ('','/') or parts.query or parts.fragment):
    raise SystemExit('Invalid public service origin')
PY
java tools/VerifySigner.java
case "${PREMIUM:-false}" in true|false) ;; *) exit 1 ;; esac
flutter build apk --no-pub --release --dart-define="PREMIUM_TRIAL=${PREMIUM:-false}" --dart-define="CHAT_ORIGIN=${CHAT_ORIGIN:-}"
unset TRIAL_PASSWORD
python3 tools/verify_release.py
