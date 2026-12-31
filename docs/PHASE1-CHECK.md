# Phase 1 verification (source branch)

The app checks for complete saved sessions. If refresh fails during logout,
offline fallback is permitted only for the unchanged session. The 30-day
deadline remains anchored to OTP verification. Revocation or missing session
data may require earlier sign-in.

Flutter 3.32.8 offline locked resolution, analysis and 51 tests passed.
Six Node mock suites passed. Isolated PostgreSQL accepted 56 of 80 synthetic
reservations under the INR 10 limit, refused 24 and preserved the cap on
restart. Synthetic migrations and native library checks passed. The branch
includes the server budget changes reviewed locally from 8aa6bef.

Supabase logs showed successful OTP and verify responses. Render health
returned chat=true without protocol 2. Do not infer successful AI delivery
or server rollout from that flag. Review server PR 2 before deployment.
No new paid request, live email or device test was performed in this run.
No APK issued. Verify a signed update on the owner's device, including
reopening offline, refresh, sign-out, expiry and one authorized chat.

Android Gradle release Kotlin compilation and packaged manifest validation passed for ai.chutki.chutki_beti 0.2.3+7 (min 23, target 36). This was a temporary unsigned compile check, not a new version or install test.
