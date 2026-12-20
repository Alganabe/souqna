# Souqna — Security checklist

Status: Firebase Auth + Firestore integrated in app (v1.3.0).
Firebase project `souqna-c55d2` exists (Auth Email/Google + Firestore
Frankfurt, production mode). Rules in `firestore.rules` / `storage.rules`
must be published in the Firebase Console before real users — they are
NOT live until published there.

## Done in code
- No server secrets in repo. The Firebase client `apiKey` in
  `lib/main.dart` is a public app identifier (ships in the APK),
  not a secret; GitHub secret-scanning may flag it as a Google API
  key. Protect it with Firestore/Auth rules and Google Cloud API-key
  restrictions (Android package + SHA-1), not by hiding it.
- `.gitignore` blocks `.env*`, keystores,
  `key.properties`, service-account JSON, `google-services.json`.
  (Firebase web/Android API keys are app identifiers, not secrets, but
  restrict them in Google Cloud Console to the app package + SHA-1.)
- Local trial password: salted iterated SHA-256 (10k rounds), random
  16-byte salt, constant-time compare, legacy hash upgraded on login.
  Real accounts must use Firebase Auth — never store passwords ourselves.
- Input limits: title 3–80, price 0–10,000,000 (numeric, validated),
  city ≤60, description ≤2000, chat ≤1000, password 8–128 on signup.
- Android: `allowBackup=false`, `usesCleartextTraffic=false`.
- Debug banner off; release build (debug signing only until store key).

## Before real users / payments
- Publish `firestore.rules` (default deny; users own profile only,
  listings public-read/owner-write, chats participants only,
  favorites owner only, reports create-only, admin via custom claim
  `admin: true` set server-side only).
- Publish `storage.rules` when Storage is enabled (owner write,
  images only, ≤5 MB). Storage currently needs Blaze plan.
- Server-side price verification: checkout amount must be recomputed
  on the server (Cloud Functions) from the listing document; never
  trust client-sent price/total. Same for fees/commission.
- Rate limiting: Firebase Auth throttles logins; add App Check,
  and Cloud Functions rate limits for listing creation, messages,
  reports (e.g. per-user quotas) before launch.
- CORS: only relevant if a web version / HTTP functions are added —
  allow only Souqna's own origins, never `*` with credentials.
- XSS/CSRF/SQLi: Firestore/Flutter avoid most classes; still treat
  all user text as plain text (no HTML rendering), validate in rules.
- Enable Firebase App Check + email verification; add account
  deletion + data export (GDPR), privacy policy, Impressum.
- Rotate/revoke any key ever pasted into chat, issues or commits;
  enable GitHub secret scanning + push protection on the repo.
- Store release: proper upload keystore kept outside the repo
  (GitHub secrets), Play App Signing.

## 25-point review (2026-12-20, Firebase mapping)
See chat report table. Safe code fixes applied; console items pending
owner approval: API-key restriction (package+SHA-1), App Check,
email verification enforcement, 2FA for owner Google account,
Firestore scheduled backups/export (Blaze), billing alerts,
Crashlytics (needs google-services.json + gradle plugin),
rules republish (sellerName+payment fields), Storage (Blaze).
