# Kotlin openWakeWord experiment

OpenWakeEngine implements WakeWordEngine with ONNX Runtime Java. This directory is outside the production Android source set. Do not put the Maven desktop runtime or the synthetic trial classifier into an APK. The app continues to label the Android recognition fallback separately.

Run the default training command from README.md in a scratch directory. Download the CPU test runtime from [Maven Central](https://repo.maven.apache.org/maven2/com/microsoft/onnxruntime/onnxruntime/1.17.1/onnxruntime-1.17.1.jar). With the Python training environment, JDK 17 and Kotlin 2.1.0 on PATH, run the following from the checkout.

```sh
bash tools/check_wake.sh /path/to/training-output /path/to/onnxruntime-1.17.1.jar
```

The script verifies the runtime and exact default classifier. Different training outputs will be rejected. Review and evaluate changed weights independently before changing any pin. The Python reference generates synthetic PCM for a Hindi positive and negative, plus deterministic noise. No microphone is opened. The Kotlin test checks the float32 output against Python within 0.00001, tries an invalid model, checks frame size and exercises 50 reset cycles with silence.

Each frame contains 1280 mono signed 16-bit samples at 16 kHz. A rolling two-second input produces 197 mel frames. The transform divides by ten and adds two. Sixteen windows of 76 frames at stride eight feed the embedding network. A 96-component mean feeds the classifier. Two consecutive scores at least 0.5 are needed. The energy floor is only a heuristic. Measure sustained noise, power and latency and validate a proper VAD before deployment. A detection never authenticates the speaker.

Release requires Android ABI tests and one compatible ONNX Runtime with sherpa, live foreground microphone ownership, locale and phrase validation, licensing review and real false-accept and miss measurements. No automatic download, user import, quantization or hidden listening is enabled.
