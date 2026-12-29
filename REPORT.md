# 0.2.0+4 · internal candidate · release blocked

The historical 0.2.0+3 report below refers to its own checkout. Follow [the current owner checklist](docs/OWNER-CHECKS.md) for upgrade, privacy, migration and recovery steps. The current branch is based on 3fe8224a508e208286b135ada049072ba671c702. No release APK is attached to this branch. The highest distributed code remains unknown.

## Implementation handoff

1. **Identity.** Installation-bound OTP expiration and single consumption on PostgreSQL and SQLite. Refuse refresh across subjects. Provider delivery and revocation require a coordinated staging test. SMS disabled.
2. **AI and tools.** Safe retry only while opening a socket. Duplicate requests with a reused ID under the same bearer get HTTP 409. The client never replays a submitted question. Server ceilings use the lower configured limit and at most INR 10 at the configured conservative conversion. Keep online calls off pending billing, availability and rotated secret review.
3. **Voice.** Enrollment storage separated by server and account. Existing samples remain under their original offline key. Comparisons reject mismatched model identifiers. No trusted owner authentication or speaker error rates. No family profiles.
4. **Drafts.** Strict localized affirmative phrases and financial rejection added to the isolated policy. No signer of live speech, delivery, camera or dial routes enabled.
5. **Memory and accounting.** Explicit typed diary request opens review inside protected records. No implicit save. Records close on loss of foreground. Real key migration, invoice font coverage and printing require device review.
6. **Wake.** Updated foreground and service phrases. Experimental Android recognition remains separate from research inference. Synthetic extended classifier trained on 252 clips, missed 2 of 108 positive clips and triggered on 1 of 144 negatives. These counts are not owner verification metrics. No production model import. See tools/ChutkiWake.ipynb and tools/review_wake.py.
7. **Settings and controls.** Hindi disclosure, typed nearby Maps searches, device-owner controls and financial denial. Settings and photos still have device scope. Remain on a single-owner phone.
8. **Integration.** Strict final APK permission list, debuggable rejection, reviewed source at min 23 and target 36. The local distribution inspector accepts independently supplied APK paths. Never infer completeness from a directory or repository tag.

## Current automated evidence

The isolated checkout used Flutter 3.32.8 and Corretto 17 with the unchanged lockfile. Offline enforced resolution, Flutter analysis and all 33 tests passed. This includes diary consent, cancellation, expiry and inactive-state checks plus account-specific speaker storage. Mock payment denial, single-use OTP, retry, idempotency, logout and budget tests passed. SQLite v1 to v2 preserved the three synthetic records. PostgreSQL concurrent budget and challenge consumption passed and the cap survived restart. The JVM policy, synthetic backup, both historical signer checks, eight 64-bit native library checks, malformed version and permission tests passed. The original key signed a challenge. Both restored keystores matched the certificate pin. No key or credential belongs in this repository.

No Android emulator or authorized phone was attached. No physical performance measurements exist. A provider account, successful request or health check does not prove numeric OTP delivery. The new client and server have not been rolled out.

## Dependency and model inventory

Use pubspec.lock and tools/wake-requirements.txt for versions. Flutter 3.32.8, JDK 17, SDK platform 36, build tools 35.0.0, NDK 27.0.12077973, Gradle 8.12. Node 24 uses the vendored PostgreSQL client or isolated test SQLite. See assets/MODEL-NOTICE.txt and tools/voice_assets.py for WeSpeaker and sherpa-onnx 1.12.17 pins. Runtime speech uses Android engines. The CPU-only lab uses eSpeak NG, openWakeWord 0.6.0 and ONNX Runtime Python 1.20.1 and JVM 1.17.1. Do not ship these lab models until licensing, ABI coexistence, battery, calibration and real-speech validation are complete.

[Android target requirements](https://developer.android.com/google/play/requirements/target-sdk) · [Supabase email templates](https://supabase.com/docs/guides/auth/auth-email-passwordless) · [Provider model](https://developers.openai.com/api/docs/models/gpt-4o-mini) · [Data handling](https://developers.openai.com/api/docs/guides/your-data)

---

# Chutki Beti 0.2.0+3 candidate, 27 December 2026

**Release blocked. No APK or download exists for this candidate.** The historical snapshot below describes earlier work only. Its device, build and credential statements do not apply to this checkout.

## Signing follow-up

JDK 17 rejected a non-keystore fixture without printing credentials. A separate synthetic test stubbed only the Java challenge and used real GnuPG to verify encrypted recovery, 0600 output and refusal to overwrite. Seven invalid distribution inputs were rejected. No real key, backup, APK or authorized test phone was available. The original signing challenge, hardware and provider gates remain open.

## Baseline and architecture

A clean main at 39745df reported 0.1.1+2. The issue log reserved 0.2.0+3. No tags identified a higher code. Confirm the highest installed and distributed code independently before release. The app ID and namespace remain ai.chutki.chutki_beti, minSdk 23 and signing alias chutki. Flutter 3.32.8 defaults to target 35. Source now explicitly compiles and targets 36 with AGP 8.10.1 for the [Play phone update requirement](https://support.google.com/googleplay/android-developer/answer/11926878?hl=en). Gradle compiled the Android release code. Packaging, signing and device rollout remain open. See follow-up evidence below.

Flutter handles chat, user review, settings and local records. Native Android provides a constrained MethodChannel, keyguard checks, voice sampling, SAF and experimental speech sessions. Sensitive record payloads use AES-GCM with book and row ID as associated data. File and key suffixes derive from the origin and Supabase subject. The offline database and ledger-key retain their exact old names. No row copy or schema change occurs. Schema v1 to v2 still adds the index transactionally. Row IDs and book labels remain plaintext. Never assume that signing in grants access to earlier records.

The Node service checks invitation and Supabase status and reserves budget before calling the text adapter. PostgreSQL is required on Render. Local testing used isolated SQLite and PostgreSQL. No external account was provisioned. Origin ownership, deployed service health, provider entitlement and mail delivery remain unverified. The email-only startup path needs AUTH_URL, AUTH_PUBLISHABLE_KEY, AUTH_CONTACTS, DURABLE_BUDGET=yes and durable storage. Use the host secret manager. The new installation header requires a coordinated app and backend rollout. Older OTP clients without the header will fail. A client identifier can be rotated and proxy peers can be shared. Provider limits remain necessary.

## Eight update areas

| Area | Evidence and available behavior | Gates and safe alternative |
|---|---|---|
| 1. Login and identity | Mock email send, verify, expiry, reuse, renewal, logout, offline error and atomic cooldown. SMS disabled. Authenticated manual Free naming, optional form of address and father name, Hindi default. Separate email record vaults. | Test approved email and revocation in a real session. Logout leaves encrypted records in place. Settings, portraits, chat and enrollment are device-wide. Device credentials are a shared trust boundary. Full account isolation, session expiry during an open view and recovery need work. Use a single-owner device. |
| 2. Brain and tools | Text-only OpenAI adapter, server allowlist, timeout, cancellation, budget, user disclosure and offline commands. Manual reviewed Maps, contacts viewer, social app launch, calendar handoff and Spotify search are source-only. Local date, time, help and wake-service battery. | No live API. No automatic retries for billable calls. Use destination apps manually for playback, calls, messaging, camera, research, store, calendar details or unsupported control. No navigation SDK, Hindu calendar extraction, earphone interpretation, media controls or custom directions. Six locale requests depend on installed engines. |
| 3. Owner voice | Pinned WeSpeaker and sherpa assets fetched with hash checks. Existing encrypted enrollment, sample playback and removal retained. No family profiles. Avatar, wallpaper, theme and speed retained. | Advisory comparison only. No trusted per-turn voice, spoof defense, calibration or adaptive updates. Spoken tool requests fail closed. Use manual local controls. Camera source remains disconnected and permission removed. |
| 4. Sending | Native dial, SMS, email and WhatsApp handoffs removed. Dart manual allowlist excludes these and arbitrary research. No queued sends. | The native gate is tested in isolation. No live same-utterance speaker verification, fresh spoken confirmation or final unlock-bound send. Use the other app directly. No claim of delivery. |
| 5. Memory and retention | Authenticated local diary supports explicit save, search, edit and delete. Separate learning preference selects the initial records section and supports reset. Personal and business books, Undo, single-item invoices and manual GST remain. No memory retrieval by AI. | Diary recovery, timeout and Indic invoice changes still require actual phone verification. Only consented enrollment audio is intentionally retained until removed. No diagnostic recorder or scheduled expiry system. No forensic erasure guarantee. |
| 6. Wake | New aliases and Stop handling. Android repeated speech recognition remains a labeled fallback. Separate synthetic openWakeWord study below. | Kotlin ONNX research is isolated from the Android application. Android ABI validation, custom import, VAD and quantization remain open. Use the manual mic. No assurance of lockscreen, OEM background behavior, music coexistence or battery impact. |
| 7. Settings and security | Device-authenticated settings, explicit Android components, financial phrase filters, backup exclusions. No payment, billing, installation, accessibility, device admin or automatic send permission. | Phrase filters are incomplete across languages and disguises. Audit SAF handlers, merged permissions, third-party code and signer identity on device. Tester Premium is no commercial entitlement. |
| 8. Integration and release | Local checks below. CI now requests SDK 36, runs email-only checks and Android lint, and verifies universal APK metadata before private upload. | No signed release, CI dispatch, hardware, installed owner APK or production service verification. Never distribute this candidate. |

Source manifest requests microphone, internet, biometric, notifications and microphone foreground service. Storage read/write and camera permissions are removed. Verify the merged manifest, Android 12+ transfer rules, 16 KB native library alignment and all runtime permission revocations before distribution. Pin checks are not a dependency vulnerability review.

## Earlier candidate evidence before the SDK installation

- flutter doctor -v identified Flutter 3.32.8 at edada7c56e, Dart 3.8.1, a shallow SDK checkout, no Android SDK, Linux desktop only. Java runtime 21, no javac executable. CI specifies JDK 17.
- flutter pub get --enforce-lockfile succeeded with unchanged lock. flutter analyze --no-pub reported no issues after fixes. flutter test --no-pub -r expanded passed 22 tests. The SQLite FFI profile fixture reopened three isolated databases with mock secure storage. Helvetica warnings remain.
- python3 test/migration.py preserved three synthetic payloads. No Android Keystore or physical upgrade was exercised.
- node backend/test.mjs passed 11 assertions. node backend/auth-test.mjs and node backend/email-only-test.mjs passed with provider mocks. node backend/ledger-test.mjs passed concurrent cap and cooldown checks on a disposable PostgreSQL instance. A restart followed by --restart preserved the cap.
- Kotlin 2.1.0 compiled WakeWords.kt and ToolPolicy.kt. java -ea with the compiled jar and test/WakeWordsTest.java passed phrase, denial and handler checks. No Android framework classes were compiled. python3 tools/voice_assets.py passed both checksum checks. The AAR contains JNI libraries for arm64-v8a, armeabi-v7a and x86_64. These are not verified APK ABIs.
- tools/train_wake.py ran locally on CPU with 192 synthetic training clips. Other eSpeak voice variants and speeds produced 48 positive and 144 negative trials, including noise and an Odia voice setting. At 0.5 there were zero misses and six false matches. The ONNX outputs matched scikit-learn within the script tolerance. SHA-256 of the experimental classifier was ab1abb3ff584611364c86c3dcfec14e1a7d916dc443469a6eead85ced09f33ff. This is a small synthetic clip study. No real-world rates, Colab execution or speaker identity conclusions follow.
- XML and workflow YAML parsed. git diff --check passed. No tracked keystore or APK was found. Full secret, licensing, dependency and Android lint scans remain open. tools/verify_release.py rejected absent output. No size, APK SHA-256, actual package metadata, signer comparison, upload or download can be reported.

## Follow-up verification

The reviewed changes remain on feature/owner-safety. Only local synthetic data and mock network providers were used. This supersedes the earlier candidate environment and test results.

- Flutter analysis passed and all 24 Flutter tests passed. The native sources including InvoiceRenderer compiled against Android 36. The initial Gradle compileReleaseKotlin succeeded in 27m 6s. Its intermediate manifest exposed default version 1.0+1 from direct Gradle invocation. The app now reads the version directly from pubspec.yaml and CI checks the merged manifest before private signing. The second Gradle compile completed successfully in 58 seconds. Android lint initially rejected a numeric permission comparison. After using PackageManager.PERMISSION_GRANTED, the combined compileReleaseKotlin and lintRelease run passed in 2m 53s with zero errors and 17 warnings. Remaining warnings concern storage permission removal declarations, dependency versions, API annotations, launcher resources and Kotlin convenience APIs. Gradle also warns of future Gradle 9 incompatibilities. Both generated 64-bit app.so files passed ELF alignment checks. No signed artifact was produced. test/check_manifest.py passed against the packaged manifest for ai.chutki.chutki_beti 0.2.0+3 with minSdk 23 and targetSdk 36. The exported launcher and system DUMP-protected profile installer receiver matched the allowlist. No camera, send, call or broad storage permission was present.
- Added the Android 36 platform, build-tools 35.0.0, command-line tools, Gradle 8.12 and Temurin JDK 17 to the temporary environment. The repository now consistently requests AGP 8.10.1. The SDK manager accepted the required package license. Flutter doctor still displayed unknown global license status. No authorized device appeared in adb devices.
- Separate Kotlin/JVM tests passed for the native wake parser, financial policy and DraftGate. The gate binds an immutable channel, recipient, body, account, locale and unique ID. Only a native verifier can supply turns. Tests exercise denial, stale approval, replay, edit, account change, wrong phrases and relock with a mocked handoff. There is no real verifier or handoff wired to this policy.
- The separate Kotlin ONNX engine matched Python for synthetic noise (0.000026792288), a Hindi positive (0.9999887) and a negative (0.00070533156) within 0.00001. Fifty reset cycles on silence passed. These are JVM fixtures. Phone microphone cycles, trusted speaker authentication, call interruption and battery impact remain untested. The application still uses Android recognition. Comparison mode now omits audio from the native reply. Only enrollment requests receive audio.
- Added a three-minute authenticated settings limit, five-minute records limit capped by session expiry, chat clearing on account transitions, encrypted diary backup and empty-diary restoration. The backup depends on the original key. Wrong-key and tampered data tests fail closed. Memory, profile and backup testing uses mock storage. Android SAF and hardware keys still need device checks.
- Android voice selection and wake acknowledgment, battery queries, available recognition locales and media/call checks are source changes. The system voice engine supplies the network flag. A music or call transition mid-utterance can still interrupt or overlap speech.
- Indic invoices now use Android StaticLayout and PdfDocument with installed fonts. Flutter tests cover five scripts, control character refusal, exact amounts and a missing-renderer response. Verify visual shaping, GST details and actual printing independently before use.
- Backend mock chat, financial denial, OTP expiry/logout, email-only cooldown, Python migration, PostgreSQL concurrency, restart and durable revocation checks passed. An acknowledged logout blocks that bearer even if a subsequent provider user lookup succeeds. Other devices and offline provider revocation require separate validation.
- Eight 64-bit native libraries in the pinned sherpa archive passed 16 KB ELF checks. Eight incompatible synthetic variants were rejected. This does not verify a packaged APK. The release checker also checks zip alignment, merged permission exclusions, package, version, runtimes and certificate. Read-only installed metadata tests refused wrong signers, packages and non-increasing versions. Running tools/check_installed.py stopped for lack of a device. Running tools/build_private.sh stopped before signing because TRIAL_STORE is missing. No key was generated.
- Remaining external requirements include original credentials on a restricted build host, highest distributed code, an authorized Android test device and an approved email for live tests. Do not put credentials, private images, enrollment samples or trial builds in Git.

## Before release

The [model page](https://developers.openai.com/api/docs/models/gpt-4o-mini) marked the existing model deprecated and showed USD 0.15 input and 0.60 output per million text tokens. Keep APPROVED_MODEL unset pending fresh provider access, pricing and budget review. The [data guide](https://developers.openai.com/api/docs/guides/your-data) describes default abuse monitoring retention up to 30 days with exceptions even when store is false. No AI calls, purchases, SMS, calls or messages were made.

Close the software gates first. Test synthetic fresh install and in-place upgrade, accounts, local data, permission denial, offline recovery, all six languages, headset and music interruption, wake and keyguard, spoof and replay, Stop and camera lifecycle on authorized devices. No 50-cycle runs, latency, CPU, RAM, battery or thermal measurements were made.

Use an approved restricted runner with original keystore and password mounted from the owner vault. The current public repository cannot run the private-only signing job. Never change visibility or expose secrets to enable it. Compare the installed certificate with tools/signer.sha256 and record LAST_DISTRIBUTED_CODE. Recheck locked dependencies, build universal release and run tools/verify_release.py. Only after verified delivery and a tested backup should the owner approve an in-place update via Android's trusted installer or authorized adb install -r. Abort any certificate mismatch or downgrade. Never uninstall or clear data.

---

## Historical report follows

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
