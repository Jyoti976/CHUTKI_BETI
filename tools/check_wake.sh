#!/usr/bin/env bash
# Run from the checkout with local research models and ONNX Runtime Java 1.17.1.
set -euo pipefail
models=${1:?directory containing the three pinned ONNX models}
ort=${2:?path to onnxruntime-1.17.1.jar}
test "$(sha256sum "$ort" | cut -d' ' -f1)" = a4e57e18a04b6c1b5b0e2885af1d8557873d4ca04bfcebf79743966c4c8eb20f
tmp=$(mktemp -d)
trap 'rm -rf -- "$tmp"' EXIT
cp "$models"/{melspectrogram,embedding_model,research}.onnx "$tmp/"
echo "ab1abb3ff584611364c86c3dcfec14e1a7d916dc443469a6eead85ced09f33ff  $tmp/research.onnx" | sha256sum -c -
python3 tools/wake_reference.py "$tmp" > "$tmp/reference"
mapfile -t refs < "$tmp/reference"
kotlinc -cp "$ort" android/wake-research/OpenWakeEngine.kt test/WakeParity.kt -include-runtime -d "$tmp/test.jar"
java -cp "$ort:$tmp/test.jar" ai.chutki.chutki_beti.WakeParityKt "$tmp" "${refs[@]}"
