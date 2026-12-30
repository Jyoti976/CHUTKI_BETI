#!/usr/bin/env bash
# Kotlin 2.1 and JDK 17. No Android device or live contacts.
set -euo pipefail
base=android/app/src/main/kotlin/ai/chutki/chutki_beti
work=$(mktemp -d)
trap 'rm -rf -- "$work"' EXIT
kotlinc "$base"/{DraftGate,WakeWords,ToolPolicy}.kt test/DraftGateTest.kt -include-runtime -d "$work/check.jar"
java -jar "$work/check.jar"
java -ea -cp "$work/check.jar" test/WakeWordsTest.java
