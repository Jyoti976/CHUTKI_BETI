# Chutki Beti

**Internal Android trial source · 0.1.0+1 · Jyoti976/CHUTKI_BETI**

This is development code. Read [the implementation and test report](REPORT.md) before trying it. Use fictitious records until the device and upgrade tests pass. Keep the repository private before adding the supplied portrait or distributing a trial. No payment, subscription or voice enrollment is required.

## Build

For the private build place the supplied image at assets/chutki.jpg on the build machine. This file is ignored by Git. The APK will contain its image bytes. The public source falls back to a letter. Linux test runners require the SQLite shared library (libsqlite3-dev).

Use Flutter 3.32.8 (Dart 3.8), Android command-line tools, Android SDK platforms and build tools 34 and 35, NDK 27.0.12077973, Java 17, Python 3 and Node 24. Review and accept Android terms for your own environment. Flutter regenerates the standard ignored Gradle launchers on build.

```sh
python3 tools/voice_assets.py
flutter pub get --enforce-lockfile
flutter analyze
flutter test
python3 test/migration.py
node backend/test.mjs
flutter build apk --debug
```

Use a disposable emulator for debug builds. Never use a debug build for the owner's permanent install. Release signing has no debug fallback. The application ID is `ai.chutki.chutki_beti`. The package ID and release certificate must stay unchanged. Android 6+ is targeted. Camera capture is restricted to Android 10+.

## Private trial setup

- The original image is not in this public repository. In Settings choose **Import default Chutki portrait once** to select it from the phone gallery. This encrypted local preference survives normal upgrades. Premium custom portraits take precedence.
- Tap **Wake word** while the app is visible, then say **Chutki Beti, maps Delhi** or just the assistant name followed by a command. Recognition ends on one utterance, system timeout or Stop. Saying just the name requests one more listening turn. Android speech recognition can use an external provider. This is not continuous background listening.
- Under **Settings → Voice registration and check**, use **Register** for up to three four-second samples. Each consented enrollment recording, voice template, level display and digest is saved in encrypted local storage. **Check** lists samples even after the first one. Use Play with device biometrics or remove just one sample with its trash icon. The main **Delete** removes the whole profile. Old templates lack playable audio. Replace them individually if desired. The comparison recording is discarded. A one- or two-sample comparison is preliminary. The 0.65 threshold is uncalibrated and spoofing remains possible. A match never grants access.
- **Background wake word** is an optional experiment for supported Android 12+ devices with offline speech and TTS. It uses repeated speech recognition sessions, which can consume battery and miss words. Test lock, unlock, notification Stop and false wake-ups. The service answers time, date and battery locally. Other requests may need notification review.
- The pinned voice dependency script verifies SHA-256 before packaging [WeSpeaker VoxCeleb ResNet34 LM](https://huggingface.co/Wespeaker/wespeaker-voxceleb-resnet34-LM) under [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/). The weights are unchanged. Metadata was added for [sherpa-onnx 1.12.17](https://github.com/k2-fsa/sherpa-onnx/tree/v1.12.17) under Apache 2.0.

## Try the interface

- Tap the microphone for a single utterance or type **help**. Select the speech language under Settings. Android speech services and language packs determine availability, offline recognition and audio processing.
- In demo mode try **maps Delhi**, **navigate Delhi**, **research Spotify**, **music Lata**, **reminder Dentist**, **sms Hello**, **whatsapp Hello**, **email Hello**. Exit demo mode to review the proposed handoff. Only selected Google, Android, Samsung and Outlook packages can receive contact, calendar, dialer or private draft intents. Navigation may start after confirmation. The receiving app controls sending and calendar save. No notification is guaranteed by this handoff.
- Say **Chutki, sleep** while listening, or use Stop. During speech output use the stop button. OS actions already handed off cannot be recalled. Attachments display local selection only.
- On supported phones say **open camera**, confirm, authenticate and grant permission. The visible camera has its own mic. Say **take photo**, **start video recording** or **stop video recording** separately. Video is silent. Stop recording saves to the gallery. Closing or backgrounding ends the session. Use only test subjects with consent.
- Tap the book icon and authenticate with enrolled device biometrics. Try **आज मैंने रमेश को 500 रुपये दिए** or **Today I gave Ramesh 500 rupees** to review a personal entry. **Records for Ramesh** filters the personal ledger. Choose Business for separate cash and due entries. The displayed cash change excludes due entries. Filter using names or ISO dates. Tap an entry to correct it or use the bin and temporary Undo.
- Invoices support one item per bill and ASCII fields in this build. Enter the seller and customer details, unique number, rate and quantity. GST is optional. Supply the applicable rate and seller GSTIN for taxed bills. Verify jurisdiction, registration and tax applicability independently. No statutory compliance claim is made. Use the PDF icon to preview, print or share. Choose a writable parent folder to create an assistant-name/Invoices subfolder. Some providers restrict the Documents root. PDFs, shared files and gallery media leave encrypted app storage. Export can relock accounts.
- Free is the default. Set the manual workflow Premium checkbox or build with `--dart-define=PREMIUM_TRIAL=true` to test name, profile image, theme and speaking speed. This flag is for developer trials only. Ledger and invoice tests are available in either build. Never distribute such a flag as commercial proof of entitlement.

## Offline and online operation

The app works locally for typed commands, demo and accounts without a server. The chat UI keeps a bounded in-memory session. Clear it and the access token in Privacy Center. Do not type secrets. No OpenAI key belongs in Dart, a GitHub variable, a Dart define or a chat message.

The single-owner backend is in `backend/server.mjs`. Use a trusted TLS reverse proxy and a persistent private SQLite volume. Never expose its HTTP port directly. Do not enable a paid deployment without approval. A Render-style service can run `node backend/start.mjs` on Node 24 behind TLS with a persistent volume, platform PORT and TRUST_TLS_PROXY=yes. Otherwise it listens on loopback. Configure proxy request limits, IP throttling and no request body or Authorization logging. Disable direct ingress to the origin. Store the following in a hosting secret manager.

| Setting | Value |
| --- | --- |
| OPENAI_API_KEY | Restricted project API key kept on the server |
| TOKEN_HASH | Lowercase SHA-256 hex of the literal 64-character random lowercase hex trial token. Generate 32 random bytes in an owner's password manager. Save the raw hex privately, enter it in the app Privacy Center and rotate on loss. |
| PORT, DB_PATH | Service port and absolute writable path to a persistent private database |
| DAILY_CALLS | Owner-approved integer 1–500, with an additional 5 requests/minute |
| DAILY_INR | Daily INR ceiling. Use 10 for this trial. The lower of the USD cap and the INR cap converted at a conservative INR 125 per USD applies. |
| DAILY_MICRO_USD | Daily budget in millionths of a US dollar |
| INPUT_MICRO_USD_PER_M, OUTPUT_MICRO_USD_PER_M | Verified conservative upper prices in microdollars per million tokens for the configured model. Update when pricing changes. |

The free Render service at https://chutki-beti-976.onrender.com/health returns chat=false until configured. The service uses backend/start.mjs. Never use an ephemeral database for production budget counters. Supply a persistent DB_PATH and set DURABLE_BUDGET=yes only after verifying durability. Free Render web services do not provide a persistent disk. Keep AI disabled until a suitable persistent host and owner-approved limits are available. Verify current pricing, funding limits and endpoint ownership first. Set CHAT_ORIGIN as an HTTPS origin without a path using a GitHub Actions variable or Dart define. Only the explicitly confirmed text is sent to /chat. The server uses OpenAI Responses with store=false, no tools, 1500 characters, and 320 output tokens. It reserves an estimated maximum cost for 8192 input and 320 output tokens before each request, including failed calls. Inspect the SQLite usage table for India Standard Time buckets, reserved estimates and reported token counts. This is an application cap dependent on accurate pricing, not a provider billing guarantee. Keep provider spend alerts. The server stores no chat text. Service providers may have their own retention policies. Paid transcription remains disabled.

## Signing and installation

1. Restrict repository access, review the workflow and protect main and the internal-trial environment. Only trusted maintainers may edit release code. Actions can incur charges on private repositories exceeding included minutes. Verify available quota before running.
2. To provision the original encrypted chutki.jks file only, on a trusted owner machine with GitHub CLI, Java keytool and OpenSSL, mount an encrypted backup directory outside Git. Run `bash tools/provision.sh /absolute/path/to/encrypted-backup`. Use the existing password from separate secure storage. The certificate is pinned in tools/signer.sha256. The script targets only Jyoti976/CHUTKI_BETI. Keep a second encrypted offline copy and verify recovery before distribution. Never regenerate after install. The script needs repository secrets and variables access. It sets TRIAL_STORE_B64, TRIAL_PASSWORD and the public CERT_SHA256 fingerprint.
3. Push the reviewed source. Run **Android trial** manually on main with signed enabled. Check that tests and APK verification succeeded and download the internal artifact before expiry. Compare the certificate fingerprint against the offline original. Keep an independent release archive. On Android authorize only the trusted installer temporarily and open the verified signed APK. Disable that installer permission again afterwards.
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

The internal trial limits admission to invited addresses and numbers. Local records stay on the device and are not separated by online login. Existing encrypted trial access continues until disconnected. The OTP service is off without configuration.

1. Use a dedicated approved Supabase Auth project. Configure email OTP templates for first registration and returning users with `{{ .Token }}` and a verified email delivery provider. Set short expiry, resend cooldown and provider limits. Use the same code length for both flows (6–10 digits).
2. Set private backend environment variables `AUTH_URL` (https://PROJECTREF.supabase.co), `AUTH_PUBLISHABLE_KEY` (sb_publishable_ prefix), and `AUTH_CONTACTS` (comma-separated email addresses or E.164 numbers with +). Keep the existing trial and budget configuration. Do not supply a service-role key. Deploy the backend before testing a new APK.
3. Leave `AUTH_SMS` unset until pricing is approved, a compatible SMS provider is connected to Supabase, destination and sender requirements are met, and provider spending limits are set. Set it to `yes` to enable phone OTP. OpenAI spending limits do not cover messages. The backend caps sends at 20 per UTC day across invitees. Configure provider controls too.
4. In Settings use Send OTP and Verify OTP. The provider handles code expiry and single use. The app saves the session in encrypted storage and renews it when necessary. Disconnect clears local access and requests server logout. If renewal fails, disconnect and log in again. A previously issued access token can remain valid until expiry. Remove a contact from the server allowlist to revoke its entitlement.

Run `node backend/auth-test.mjs` for mocked provider checks. Before distribution, verify real delivery, rejection of invalid and reused codes, restart, renewal, and logout on an Android device.

#### Email-only trial delivery

In Supabase Auth, enable email sign-in and require email confirmation. Use the HTML in [email-otp.html](backend/email-otp.html) for both Confirm signup and Magic Link, with the subject `Chutki Beti • Login code`. The template uses the provider's single-use code. Leave SMS off. For testing with the built-in sender, invite only an address eligible under the Supabase project team's delivery restrictions. Other addresses require configured SMTP. Keep the backend trial allowlist in Render, never the repository. Do not store mail credentials in the app.
