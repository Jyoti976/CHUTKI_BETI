# Version history

| Version | State | Scope |
|---|---|---|
| 0.2.5+9 | Owner trial | Longer foreground utterances, Android dictation, spoken chat consent, language-aware TTS and safe retries by the owner. |
| 0.2.4+8 | Owner trial | Android TTS favorites by language, pitch, speed, gentle preset, spoken preview and stop. |
| 0.2.3+7 | Private test | First-open email verification, encrypted 30-day sign-in, automatic monthly OTP and persistent pending requests. |
| 0.2.2+6 | Owner trial | Foreground speaker comparison and local draft review. Three matching enrollment samples required. |
| 0.2.1+5 | Owner trial | Remember online chat consent per account and server in encrypted storage. Revoke in Settings or on logout. Keep local records out of chat. |
| 0.1.0+1 | Signed trial | Original ARM64 trial, signer checked against the owner pin. |
| 0.1.1+2 | Signed ARM64 trial built | Optional Android 12+ offline wake sessions, a new launcher icon, encrypted playback and individual removal of voice samples, first-run mic setup, independent wallpaper and trial token controls. Device tests pending. |
| 0.2.0+3 | Unreleased candidate | Free naming, authenticated settings, account vaults, diary, learning preference, email controls, safer tool dispatch, synthetic wake study and APK checks. Calls, messaging and camera blocked pending voice verification. |
| 0.2.0+4 | Provisional, blocked | Installation-bound email challenge, duplicate chat prevention, diary review, nearby map searches, wake aliases, account-separated voice samples and versioned comparison, stricter APK checks and synthetic training notebook. |
| 1.0.0 | Future | Stable after field testing. Assign a higher unused build code. |

Retain package, signing key, preference keys, record key and additive database migrations. Never roll a build code backwards.

## Candidate follow-up

- Added authenticated diary backup and empty-diary restore, record and settings time limits, engine voice selection, local wake reply and battery reading, and Indic invoice rendering with Android fonts.
- Restricted SAF handlers, reduced comparison audio exposure and added immediate backend denial of a logged-out bearer. Added native draft policy tests, synthetic Kotlin ONNX comparisons and installed-version checks.
- Physical verification and release remain blocked. Do not activate the research engine or outbound actions.

## Trial issue log

No owner field reports received. Before rollout, resolve the blockers in REPORT.md. During several days of use, report version, Android version and model, language, network state, permissions, exact steps with fictitious data, expected and actual result, frequency, battery impact and whether Stop worked. Exclude real contacts, faces, recordings, invoices, credentials and private chat. Record impact, owner approval, fix commit, target version and regression result before closing a report.

### Unreleased signing safeguards

Added a signing challenge, an optional owner-only GnuPG backup with recovery comparison and a shared distribution version check. No replacement signing key was generated.
