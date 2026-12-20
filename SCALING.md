# Souqna — Scaling notes (Firebase, not Vercel/Supabase)

- Listings feed: realtime first page, limit 20, "load more" +20.
  Client sorts newest/price. Composite index defined in
  firestore.indexes.json (status+createdAt) — create in console
  before switching query to server orderBy.
- Chats list limit 50; messages limitToLast 100. Realtime only
  listings/chats/favorites streams; profile is one-shot get.
- No N+1: seller name denormalized on listing (sellerName);
  chat names denormalized. Minimal fields per document.
- Images: picked at maxWidth 1280, quality 70 (JPEG). WebP
  conversion + upload needs Storage (Blaze) — not enabled.
  Storage/CDN: Firebase Storage serves via Google CDN when enabled.
- Caching: Firestore offline persistence is on by default on
  Android; demo listings shown only when no real listings/error.
- Pooling/background jobs/AI cache: N/A (managed Firestore,
  no server, no AI feature).
- Timeouts/retry: generic error states + local fallback for
  publish; Firestore SDK retries transient network errors.
- Crash reporting: Crashlytics not added (needs google-services
  gradle plugin); console/approval item, Sentry alternative.
- Graceful degradation: offline banner + demo data, login gate,
  empty states Arabic/German.
- Health check: Firebase console usage + Auth/Firestore metrics;
  no custom endpoint (no server).
- Backups: Firestore export/scheduled backups need Blaze;
  restore = import export into new DB, test on a copy first.
- Load test: tools/load_test.py skeleton, dry-run default,
  never run against production without explicit approval.
- Billing alerts: set in Google Cloud Billing after Blaze.
- Log cleanup: no app logs stored; reports collection is
  admin-only, prune manually.
- Ranked failure risks at x100 users: 1) Firestore read costs
  from realtime feed, 2) spam listings/messages (no rate limit
  functions yet), 3) no image storage, 4) support/moderation
  load, 5) Google sign-in SHA-1 config.
