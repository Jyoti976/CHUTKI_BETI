# Chutki Beti

**Internal Android trial source · 0.2.5+9 · public release blocked · Jyoti976/CHUTKI_BETI**

This is development code. Read [the implementation and test report](REPORT.md) before trying it. Use fictitious records until the device and upgrade tests pass. Keep the repository private before adding the supplied portrait or distributing a trial. No payment, subscription or voice enrollment is required.

See the [owner checklist, storage architecture, privacy and rollout guide](docs/OWNER-CHECKS.md) before provisioning. Use a coordinated test environment. Updated login needs a five-minute, single-use challenge tied to the installation. Chat requires an Idempotency-Key. Keep live AI off pending rotation and pricing review.

Open [the synthetic Colab notebook](tools/ChutkiWake.ipynb) in a clean Python 3.12 runtime. For local use run tools/train_wake.py then tools/wake_multilingual.py in a fresh scratch directory with the pinned environment. Use tools/review_wake.py on each output. Models are for research only. Do not bundle or import them into the phone app.

## Build

Use the letter avatar and import personal portraits locally via the system picker. Never bundle private assets. Linux tests require libsqlite3-dev.

Use Flutter 3.32.8 (Dart 3.8), Android command-line tools, Android SDK platform 36 and build tools 35.0.0, NDK 27.0.12077973, Java 17, Python 3 and Node 24. Review and accept Android terms for your own environment. Flutter regenerates the standard ignored Gradle launchers on build.

```sh
python3 tools/voice_assets.py
flutter pub get --enforce-lockfile
flutter analyze
flutter test
python3 test/migration.py
node backend/test.mjs
flutter build apk --debug
```

Use a disposable emulator for debug builds. Never use a debug build for the owner's permanent install. Release signing has no debug fallback. The application ID is `ai.chutki.chutki_beti`. The package ID and release certificate must stay unchanged. Android 6+ is targeted. Camera activation is disabled.

## Private trial setup

- The original image is not in this public repository. In Settings choose **Import default Chutki portrait once** to select it from the phone gallery. This encrypted local preference survives normal upgrades. Premium custom portraits take precedence.
- Tap **Wake word** while the app is visible, then say **Chutki Beti, time** or just the assistant name followed by a command. Recognition ends on one utterance, system timeout or Stop. Saying just the name requests one more listening turn. Android speech recognition can use an external provider. This is not continuous background listening.
- Under **Settings → Voice registration and check**, use **Register** for up to three four-second samples. Each consented enrollment recording, voice template, level display and digest is saved in encrypted local storage. **Check** lists samples even after the first one. Use Play with device biometrics or remove just one sample with its trash icon. The main **Delete** removes the whole profile. Old templates lack playable audio. Replace them individually if desired. The comparison recording is discarded. A one- or two-sample comparison is preliminary. The 0.65 threshold is uncalibrated and spoofing remains possible. A match never grants access.
- **Background wake word** is an optional experiment for supported Android 12+ devices with offline speech and TTS. It uses repeated speech recognition sessions, which can consume battery and miss words. Test lock, unlock, notification Stop and false wake-ups. The service answers time, date and battery locally. Other requests may need notification review.
- The pinned voice dependency script verifies SHA-256 before packaging [WeSpeaker VoxCeleb ResNet34 LM](https://huggingface.co/Wespeaker/wespeaker-voxceleb-resnet34-LM) under [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/). The weights are unchanged. Metadata was added for [sherpa-onnx 1.12.17](https://github.com/k2-fsa/sherpa-onnx/tree/v1.12.17) under Apache 2.0.

## Try the interface

- Tap the microphone for a single utterance or type **help**. Select the speech language under Settings. Android speech services and language packs determine availability, offline recognition and audio processing.
- Type **maps Delhi**, **navigate Delhi**, **music Lata** or **reminder Dentist** and review before continuing. Navigation can start immediately. Calendar save remains manual. Calls, message handoffs and store searches are disabled.
- Say **Chutki, sleep** while listening, or use Stop. During speech output use the stop button. OS actions already handed off cannot be recalled. Attachments display local selection only.
- Use the Android camera directly. The in-app camera remains disconnected pending trusted command verification.
- Tap the book icon and authenticate with enrolled device biometrics. Try **आज मैंने रमेश को 500 रुपये दिए** or **Today I gave Ramesh 500 rupees** to review a personal entry. **Records for Ramesh** filters the personal ledger. Choose Business for separate cash and due entries. The displayed cash change excludes due entries. Filter using names or ISO dates. Tap an entry to correct it or use the bin and temporary Undo.
- Invoices support one item per bill. The ASCII path uses the PDF library. The Indic path uses Android system font shaping in memory. Review every line and total before exporting. A missing system font may prevent rendering. Enter the seller and customer details, unique number, rate and quantity. GST is optional. Supply the applicable rate and seller GSTIN for taxed bills. Verify jurisdiction, registration and tax applicability independently. No statutory compliance claim is made. Use the PDF icon to preview, print or share. Choose a writable parent folder to create an assistant-name/Invoices subfolder. Some providers restrict the Documents root. PDFs, shared files and gallery media leave encrypted app storage. Export can relock accounts.
- Free includes name selection in authenticated settings. Set the manual workflow Premium checkbox or build with `--dart-define=PREMIUM_TRIAL=true` to test profile image, theme and speaking speed. This flag is for developer trials only. Ledger and invoice tests are available in either build. Never distribute such a flag as commercial proof of entitlement.

## Offline and online operation

The app works locally for typed commands, demo and accounts without a server. The chat UI keeps a bounded in-memory session. Clear it and the access token in Privacy Center. Do not type secrets. No OpenAI key belongs in Dart, a GitHub variable, a Dart define or a chat message.

The single-owner backend is in `backend/server.mjs`. Use a trusted TLS reverse proxy and a persistent private SQLite volume. Never expose its HTTP port directly. Do not enable a paid deployment without approval. A Render-style service can run `node backend/start.mjs` on Node 24 behind TLS with a persistent volume, platform PORT and TRUST_TLS_PROXY=yes. Otherwise it listens on loopback. Configure proxy request limits, IP throttling and no request body or Authorization logging. Disable direct ingress to the origin. Store the following in a hosting secret manager.

| Setting | Value |
| --- | --- |
| OPENAI_API_KEY | Restricted project API key kept on the server |
| TOKEN_HASH | Only for existing private trials explicitly enabling ALLOW_LEGACY_TRIAL=yes. Leave disabled for email login. Lowercase SHA-256 hex of the literal 64-character random lowercase hex trial token. Generate 32 random bytes in an owner's password manager. Save the raw hex privately, enter it in the app Privacy Center and rotate on loss. |
| PORT, DB_PATH | Service port and absolute writable path to a persistent private database |
| DAILY_CALLS | Owner-approved integer 1–500, with an additional 5 requests/minute |
| DAILY_INR | Daily INR ceiling. Use 10 for this trial. The lower of the USD cap and the INR cap converted at a conservative INR 125 per USD applies. |
| DAILY_MICRO_USD | Daily budget in millionths of a US dollar |
| INPUT_MICRO_USD_PER_M, OUTPUT_MICRO_USD_PER_M | Verified conservative upper prices in microdollars per million tokens for the configured model. Update when pricing changes. |

Check /health on your verified host. Leave APPROVED_MODEL unset until pricing, retention and access have been checked. Only gpt-4o-mini is allowlisted in source. The service uses backend/start.mjs. Never use an ephemeral database for production budget counters. Supply a persistent DB_PATH and set DURABLE_BUDGET=yes only after verifying durability. Free Render web services do not provide a persistent disk. Keep AI disabled until a suitable persistent host and owner-approved limits are available. Verify current pricing, funding limits and endpoint ownership first. Set CHAT_ORIGIN as an HTTPS origin without a path using a GitHub Actions variable or Dart define. Only the explicitly confirmed text is sent to /chat. The server uses OpenAI Responses with store=false, no tools, 1500 characters, and 320 output tokens. It reserves an estimated maximum cost for 8192 input and 320 output tokens before each request, including failed calls. Inspect the SQLite usage table for India Standard Time buckets, reserved estimates and reported token counts. This is an application cap dependent on accurate pricing, not a provider billing guarantee. Keep provider spend alerts. The server stores no chat text. Service providers may have their own retention policies. Paid transcription remains disabled.

## Signing and installation

1. Restrict repository access, review the workflow and protect main and the internal-trial environment. Only trusted maintainers may edit release code. Actions can incur charges on private repositories exceeding included minutes. Verify available quota before running.
2. To provision the original encrypted chutki.jks file only, on a trusted owner machine with GitHub CLI, Java keytool and OpenSSL, mount an encrypted backup directory outside Git. Run `bash tools/provision.sh /absolute/path/to/encrypted-backup`. Use the existing password from separate secure storage. The certificate is pinned in tools/signer.sha256. The script targets only Jyoti976/CHUTKI_BETI. Keep a second encrypted offline copy and verify recovery before distribution. Never regenerate after install. The script needs repository secrets and variables access. It sets TRIAL_STORE_B64, TRIAL_PASSWORD and the public CERT_SHA256 fingerprint.
3. Only after all release gates pass, use a restricted owner-controlled runner. The workflow requires private visibility and reviewed main. An approved restricted owner runner can instead invoke bash tools/build_private.sh on a reviewed checkout after tests, asset retrieval and locked dependency resolution. Supply TRIAL_STORE as a secure mounted path, TRIAL_PASSWORD via the runner secret manager, and LAST_DISTRIBUTED_CODE as a non-secret integer. Run python3 tools/check_installed.py with one authorized test device to compare the installed base APK certificate and version. It reads the APK into a temporary directory and never installs or clears anything. Do not change visibility without approval. Set LAST_DISTRIBUTED_CODE to the verified highest code. Use tools/verify_release.py with Android build tools 35.0.0 after signing. Inspect verified/ and independently compare the signer and SHA-256 before installation.
4. For updates increment the pubspec build number and check the signer, then install over the existing app. Never clear storage or uninstall to resolve signing errors. Preserve a test device and compare data before and after. See [version history](CHANGELOG.md).

## Layout

- lib/main.dart contains chat, preferences, audio lifecycle and action approval.
- lib/domain.dart contains local commands, ledger parsing and money rules.
- lib/capture.dart contains foreground camera controls.
- lib/books.dart and lib/vault.dart contain accounting, PDF and encrypted SQLite records.
- android/app/src/main contains Android intents, media and directory export.
- backend, test, tools and .github/workflows contain service, checks and release operations.

### PostgreSQL on Render

For the free trial, use DATABASE_URL from the Singapore database's **Internal Database URL** in the web service environment, replacing the local-only DB_PATH requirement. Never send it in chat or put it in Git. Set DURABLE_BUDGET=yes. The connection uses the private network. No public database access is required. Missing configuration keeps chat offline, and reservation failures stop requests before OpenAI. The ledger stores only time buckets and counts, with each charge reserved by an atomic conditional upsert. Set a reminder to migrate before the free database expires. Avoid switching to a blank database during an active budget day.

Run node backend/test.mjs without any production secrets. In an isolated test environment with a fresh PostgreSQL database named postgres on 127.0.0.1:54832 and user budget, run node backend/ledger-test.mjs, restart that database and repeat with --restart. Never run tests against the live database.

### Optional one-time login for online AI

The trial accepts invited email addresses. Sign in for a separate local vault tied to the server origin and verified user ID. Disconnect and authenticate with device biometrics to reopen original offline records. No automatic reassignment or copying. Older sessions without an ID require renewal or fresh login. Settings, portraits, enrollment and offline records belong to the device owner. Do not use on a shared device.

1. Use a dedicated approved Supabase Auth project. Configure email OTP templates for first registration and returning users with `{{ .Token }}` and a verified email delivery provider. Set short expiry, resend cooldown and provider limits. Use the same code length for both flows (6–10 digits).
2. Set private backend environment variables `AUTH_URL` (https://PROJECTREF.supabase.co), `AUTH_PUBLISHABLE_KEY` (sb_publishable_ prefix), and `AUTH_CONTACTS` (comma-separated email addresses). Keep the existing trial and budget configuration. Do not supply a service-role key. Deploy the backend before testing a new APK.
3. SMS is disabled even with AUTH_SMS set. Email requests require the updated app with a random installation identifier. The server limits peer address, installation and account attempts, enforces a 60-second resend interval and caps delivery requests at 20 per UTC day. Behind a reverse proxy the peer can be shared. Enable additional provider limits.
4. In Settings use Send OTP and Verify OTP. The provider handles code expiry and single use. The app saves the session in encrypted storage and renews it when necessary. Disconnect clears local access and requests server logout. If renewal fails, disconnect and log in again. The backend now denies the exact bearer on receipt of logout. If the request never reaches the backend, an issued token can remain valid until expiry. Remove a contact from the server allowlist to revoke its entitlement.

Run `node backend/auth-test.mjs` for mocked provider checks. Before distribution, verify real delivery, rejection of invalid and reused codes, restart, renewal, and logout on an Android device.

#### Email-only trial delivery

In Supabase Auth, enable email sign-in and require email confirmation. Use the HTML in [email-otp.html](backend/email-otp.html) for both Confirm signup and Magic Link, with the subject `Chutki Beti • Login code`. The template uses the provider's single-use code. Leave SMS off. For testing with the built-in sender, invite only an address eligible under the Supabase project team's delivery restrictions. Other addresses require configured SMTP. Keep the backend trial allowlist in Render, never the repository. Do not store mail credentials in the app.

## Synthetic wake research

In a fresh Linux Python 3.12 runtime (including compatible Colab runtimes), copy only tools/train_wake.py and tools/wake-requirements.txt. In the directory with those files, execute this shell block, using a %%bash cell on Colab.

```sh
python -m pip install -r wake-requirements.txt
python -m pip install --no-deps openwakeword==0.6.0
OPENBLAS_NUM_THREADS=1 python train_wake.py
```

The ONNX path avoids a TFLite dependency. Use public synthetic phrases only. To test a custom phrase use a fresh scratch directory and pass each spelling as a quoted argument. Do not include personal names, recordings or keys. The script downloads checksum-pinned [openWakeWord](https://github.com/dscripka/openWakeWord) feature models and synthesizes short clips in RAM using eSpeak NG. Keep research.onnx and research.json outside the app. The classifier consumes the mean of 96-dimensional embeddings of a centered two-second window. It cannot run directly on raw microphone input. Renaming the assistant changes the Android speech parser only.

openWakeWord code is Apache 2.0. Its published pretrained models have a CC BY-NC-SA 4.0 notice. The Google speech embedding origin is described as Apache 2.0. Resolve conversion and redistribution rights for both feature files, the synthetic voice engine and any training data before shipping. No third-party wake classifier or training audio is bundled.

## Local memory

Authenticate with the book icon and confirm the device or email vault. The book icon within Private records opens the diary and learning controls. Diary edits require explicit local saving. Reset learning clears only the chosen starting section. Nothing in these stores grants a permission. Do not use shared devices or enter real records until the release gates in REPORT.md are closed.

## Follow-up testing and recovery

In the book view open Local memory and choose Export encrypted diary. Select a local folder in Android DocumentsUI. The file holds only diary text, authenticated with a separate format identifier and the current profile key. Maximum file size is 4 MiB. In authenticated Settings choose Restore encrypted diary, select the file, authenticate and confirm the count. Restoration is a single transaction and refuses a nonempty diary. The file cannot recover a lost installation key. Never clear app storage. A device without an allowlisted DocumentsUI system handler will refuse this operation.

Record views close on pause or after the shorter of five minutes and the current email session lifetime. The authenticated settings sheet closes after three minutes or on pause. The Android voice picker lists engine-reported voices for the selected locale. Network flags come from the engine and do not prove speech recognition is offline.

Run bash tools/check_native_policy.sh to test the wake parser, allowed tools and one-use draft state machine against synthetic inputs. The policy has no production voice verifier or send adapter. Leave all outbound handoffs blocked. Run python3 test/release_checks.py after fetching pinned voice assets. See [Kotlin wake research](android/wake-research/README.md) for separate offline model checks.

### Private signer and owner recovery

Use only a reviewed checkout on a restricted Linux runner with JDK 17. Mount the original immutable keystore outside Git at an absolute TRIAL_STORE path. Inject TRIAL_PASSWORD privately from the runner secret manager. Never paste credentials into chat or shell history. Compare tools/signer.sha256 to the independently recorded original certificate before running any code with secrets.

- Run `java tools/VerifySigner.java` to verify alias chutki and a fresh signing challenge without exporting the key.
- In a private terminal with GnuPG and pinentry, run `bash tools/owner_backup.sh /absolute/private/directory` with a new owner-only (0700) directory outside Git. Enter a strong independent export passphrase into pinentry and re-enter it for the recovery check. The script creates chutki.jks.gpg only after a byte comparison. Use a filesystem supporting hard links.
- Retain an independent encrypted copy in your private vault. Keep the export passphrase and original store password separately in your password manager. The archive contains only the keystore. A certificate fingerprint cannot restore it.
- To restore in an isolated trusted location, set umask 077 and use `gpg --output /private/new/chutki.jks --decrypt /private/backup/chutki.jks.gpg` with a fresh destination. Never overwrite the original. Verify the restored copy using the same Java check with the restored mount and original store password.
- Confirm LAST_DISTRIBUTED_CODE independently. Run tools/check_installed.py with one approved Android device. Resolve all outstanding REPORT.md gates before signing. Never upload keys, credentials or recovery archives to Git or public CI.

### 0.2.2+6 foreground microphone trial

In Settings, review three recent WeSpeaker samples in the current account. Tap the main microphone with the text field empty. Speak for four seconds, for example “चुटकी बेटी, समय बताओ”. The phone compares a new embedding with all three templates. The temporary PCM is discarded after processing. Use **साधारण माइक** for the original limited commands.

On Android 13+ a compatible on-device recognizer can also receive the same PCM through a pipe. Unsupported engines may ignore the pipe or fail to transcribe. Only an untrusted, editable draft is offered for ordinary questions. Check it before pressing Send. Stop, leaving the screen, an expired profile or a mismatch invalidate the comparison. A previous Check never authorizes a later utterance. The wake and background services do not authenticate anyone. No claim of replay resistance, liveness, or measured accuracy is made. Test with consenting speakers, including a different speaker, in quiet and noisy rooms. Verify no draft on mismatch or cancellation.

### 0.2.3+7 private sign-in trial

On the first launch, enter the invited email address and verify the numeric OTP. The app uses a 30-day device-side deadline from that verification, independent of provider access-token rotation. Reopening an unexpired session does not send a code. At expiry the foreground login screen requests a new code once for the saved address. A pending challenge survives reopening for five minutes. Use Change / resend if the email expires or the network was unavailable. The code itself is never saved.

An upgrade from an older session without a verified email and time requires one fresh login. Confirm the project sends a numeric code before installing. Local records remain scoped to their existing account or device profile. Provider revocation, logout, or a backwards clock can require earlier verification. The client policy does not change Supabase's server-side session lifetime.

## Owner voice trial 0.2.4+8

Open Settings with device authentication. Choose a language and an Android voice. Use मीठी आवाज़ for a slightly higher pitch (1.15) and slower rate (0.44). Adjust सुर and बोलने की गति, then tap आवाज़ सुनें. Tap नमूना रोकें to stop. Turn background wake off before preview. सामान्य restores the original pitch and speed. Each language remembers its selected voice. Pitch and speed are shared. The Android TTS engine determines the actual sound and available voices. Some voices require network access. The preview uses a fixed phrase and does not submit a chat request or record audio. These settings do not affect voice enrollment.

## Owner speech trial 0.2.5+9

Choose हिंदी in Settings and use साधारण माइक for Android dictation. Recognition services may process audio online. Android decides final endpointing and language availability. Partial words are for display only. The first general spoken online question requires separate consent that can be withdrawn in Settings. Only the current transcript is sent to the chat backend. Ordinary dictation does not authenticate the speaker. Do not speak secrets or personal records. No transcript authorizes a device tool. Voice enrollment still uses four-second samples. The main mic compares enrolled voices using a bounded capture of up to 15 seconds with a pause detector. Android 13 or newer and compatible local STT are needed for that same-audio transcript. If unavailable, start a new general question using साधारण माइक.

On a phone check a short Hindi greeting, a question over four seconds, Odia with the appropriate language pack, Stop, settings revocation and noisy conditions. Check that a single reply plays and a mismatched speaker cannot trigger private actions.
