# Chutki Beti · 0.1.0+1 readiness

This is an engineering snapshot. No owner trial or physical device tests were run. Areas marked pending have source implementations only. A parser or widget test does not establish device behavior.

## Feature status

| Status | Feature and limits |
|---|---|
| Implemented and tested | Flutter attachment menu exposes only Photo and File. Unit tests cover localized Maps phrases, punctuation, Stop patterns, example ledger drafts, denial of arbitrary app inputs, integer INR and GST calculations, GSTIN format/checksum examples and PDF signature bytes. |
| Implemented and tested | Single-owner backend using mock upstream. Token rejection, blank and oversized requests, valid mocked reply, network failure and budget refusal. SQLite migration statements tested separately on three synthetic rows. |
| Implemented but physical-device testing pending | Chat layout, name, local file selection, in-memory history, clearing data, settings, language selection, six Android STT/TTS locale requests, tap-to-talk, single utterance, sleep, cancellation, demo and basic spoken help. Device engine availability governs recognition. Most UI text and many command phrases remain English. |
| Implemented but physical-device testing pending | Explicit action review, contacts viewer, dialer, calendar event handoff, Home, Android settings, Spotify search, Google Play listing search, Maps search and navigation, Facebook and Instagram launch, SMS, WhatsApp and email drafts. No automatic send, payment or install. |
| Implemented but physical-device testing pending | Visible rear-camera preview with voice request, device biometric gate, Android runtime permission and separate voice commands for photo and silent video. Android 10+ gallery export. Recording can also be stopped manually. No speaker identity assertion. |
| Implemented but physical-device testing pending | Biometric gate, encrypted row payloads, separate personal and business views, income, expense, given, received, named customer and supplier due entries, timestamp, description, cash change, search, edit, delete and short Undo. Categories and row IDs remain visible in app-private SQLite. No automatic receipt extraction. |
| Implemented but physical-device testing pending | Single-item bill and invoice, manual GST, PDF preview, print, share and user-selected folder export. The rate is range-checked, never inferred. A checksum cannot verify GST registration. |
| Implemented but physical-device testing pending | Free and developer Premium switch, assistant name and image override, three accent themes, speed, user name, essential privacy available to both. |
| Waiting for permission | Actions signing secrets and an independent owner-controlled backup destination. A permanent key and encrypted duplicate exist in the same restricted cloud workspace. Signing provisioning refuses a different certificate. |
| Waiting for permission | Runtime microphone, biometric checks, camera and folder grants must happen on the owner's device when requested. Default photo is visible in conversation but no importable image file was available in the workspace. A one-time Gallery import is supported. A letter avatar is used until selection. Keep the image private. |
| Waiting for API credentials | Live OpenAI conversation, drafting, reasoning and translation via the HTTPS backend. Requires configured host, rate ceilings, budget, token and API key. The separate free Render backend returned HTTP 200 for health and HTTP 503 for unconfigured chat. No live API call was made. |
| Waiting for user approval | Paid speech transcription, commercial subscriptions, final Premium allocation including accounts and PDFs, paid hosting and future enhancements. |
| Blocked by Android restrictions | Unconditional background listening, lock bypass, global navigation and arbitrary hidden app data are unavailable to this ordinary app. Use the mic while visible, authenticate through Android and use target-app UI. A supported default-assistant integration may be evaluated separately. |
| Implemented but physical-device testing pending | Foreground name detection, individual consent, biometric-gated three-sample enrollment, local WeSpeaker inference, encrypted template deletion and advisory comparison. Exact sample hashes can reject identical input only. Automated checks cover synthetic comparison logic and wake phrase boundaries. No real voice or Android mic tests. |
| Planned for a future version | Continuous supported wake service, legitimate wake-to-unlock, measured speaker verification, robust replay and synthetic voice protections and up to three family profiles. Rely on device authentication. |
| Planned for a future version | Verified app research and Hindu calendar data access, wider app integrations, media session playback controls, dedicated local reminder notifications, inline social publishing drafts, broader multilingual intents, live translation, voice choices and full account-level balances. Use native app controls meanwhile. |
| Planned for a future version | Attachment processing, full customer and supplier profiles, multi-item invoices, regional tax breakdown, non-ASCII PDF fonts, tax registry verification and verified long-term upgrade recovery. Use only fictitious trial data. |

## Automated evidence

- Flutter Analyze reported no issues. All eleven tests passed, including two Linux SQLite FFI tests for encryption, cross-book isolation, editing, deletion and failure on an incorrect key or moved payload. The host provided libsqlite3.so.0, linked under the development library name for testing. PDF generation used built-in Helvetica. The font emits a Unicode limitation warning. Visual layout, printing and sharing were not tested.
- Python SQLite check passed for schema 1 to 2, adding an index and comparing payloads. It does not emulate the Android KeyStore or test reinstall.
- Node 24 mock backend suite passed six assertions. The budget check uses simulated prices. No production secrets or requests were used.
- No run on a physical device or emulator. No RAM, CPU, latency, battery, crash-rate, false accept or speaker-rejection figures are available.

## Before owner rollout

1. Use disposable test data. Check fresh install, permission denial and revocation, canceled biometric, invalid access token, airplane mode, slow TLS, 429, timeout, service refusal and server restart. Confirm no logs include prompts or credentials.
2. Try all six installed locales in quiet and noisy rooms, wired and Bluetooth headsets, interrupted playback and repeated Stop. Ensure mic indicators clear, TTS never loops and no camera starts from typed, replayed or model-generated text. Verify background, rotation, calls, screen lock and video interruption. Measure both false acceptance and false rejection with consent.
3. Confirm no financial package or transfer can be selected by name, deep link or assistant output. Check resolved Android handlers on each device. Confirm final send stays manual and demo actions remain simulated.
4. Exercise matching names in both ledgers, decimal edges, malformed GSTIN, cross-book ciphertext rejection, locked keys, low storage, date edits, export rejection, PDF readback and a real printer. Validate exported files are visible only in intended locations.
5. Profile idle and active CPU, memory and battery with Android Studio, adb dumpsys meminfo, cpuinfo and batterystats. Repeat at least 50 voice, camera and export cycles, inspect retained objects and crash logs and confirm no service or audio capture remains while sleeping.
6. Verify the first release signer offline. Seed two ledgers, invoices and settings. Install the next higher build code in place on the same test device and compare every row, profile, export and preference. Verify rollback of a failed migration in a disposable environment. Do not uninstall an owner's copy.

## Android build evidence

The cloud ARM64 debug application assembled successfully via Gradle 8.12, Corretto JDK 17 and Flutter 3.32.8. The final offline Gradle target was :app:assembleDebug with target-platform=android-arm64. Android apksigner verified Android Debug. Android aapt confirmed Chutki Beti, ai.chutki.chutki_beti, version 0.1.0 code 1, min API 23, target API 35 and arm64-v8a. The merged manifest contains Internet, microphone, camera, biometric, fingerprint and the app-specific receiver permission. No external storage read or write permission remains.

This check used a space-constrained temporary SDK with unused components pruned. Use a fresh complete SDK for CI. A broader offline assembleDebug attempt needed an uncached standalone plugin lint dependency. All-ABI and signed upgrade tests are outstanding. Gradle warned about deprecated features ahead of Gradle 9. Do not install the debug APK on the trial owner's phone. Switching certificates would prevent normal in-place upgrades.

GitHub write access was restored. The first debug CI check succeeded. Secrets management still returned 403. No key or portrait is in Git.
