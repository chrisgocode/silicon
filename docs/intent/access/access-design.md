---
parent: high-level-design
prefix: ACC
---

# Worker entry points and identity

## Context and design philosophy

The TypeScript Worker uses Hono for routing and platform bindings for storage. It owns transport, caller verification and admission. A verified principal maps to exactly one player object in one environment. No app-supplied player identifier selects an object. A guest can finish an entire solo session before any request.

## HTTP contract

[OpenAPI 3.1.1](openapi.yaml) defines public, authenticated, Apple and staff operations, request limits, examples and schemas. Use separate hosts for /v1 and /ops/v1 with separate audiences. The Apple endpoint accepts only verified provider messages. Deny other host/path combinations. Example domains are placeholders. HTTPS only, UTF-8 JSON, no redirects for credentials. Reject duplicate keys, unexpected fields, invalid numeric forms, malformed IDs and unsupported media before dispatch. Body ceilings are 256 KiB decoded for replay chunks and catalogs, 64 KiB for ordinary commands, 16 KiB for auth and 512 KiB for store callbacks. No compressed requests. Responses may be compressed. UTC instants use RFC 3339 Z, elapsed values use whole seconds. Amounts use digit strings. Cursors are opaque, scoped to subject, route, filter and snapshot, valid for 15 minutes. Default page 25, maximum 100. Restart an expired page with a fresh snapshot. Accept additive response fields. New mandatory inputs, altered semantics and unknown action variants require negotiation or a major route version.

Resolve the principal and cost quota, validate the body, check idempotency, then call the domain owner. Return Cache-Control no-store except for immutable catalog GET. Every response carries X-Request-Id and the server's time in X-Server-Time. For mutations use a random Idempotency-Key persisted before sending, scoped to environment, principal, method, path and request digest. Reuse with changed input gives 409. Duplicates return the recorded disposition or existing job, subject to current authorization. A request that failed without accepting anything is not recorded, so repeating it runs it again. There are two exceptions. Replies that carry session tokens can be repeated for ten minutes only. A lost deletion receipt follows its own rule below. Keep ordinary results 30 days. Permanent economic identities and sequence fences outlive response caches. Never repeat an older unknown spend with a fresh key. Fetch the authoritative position and decision records. Apple messages use verified notification IDs instead.

## Identity lifecycle

- **Guest.** A fresh install creates a random device label and a Keychain-held 256-bit registration secret. Submit it with the device name, a request key and initial catalog. Store its digest as the guest registration identity. A retry can recover the same session envelope for ten minutes. A later retry with proof rotates the guest session against the same pending registration until first authenticated use. Then invalidate registration proof. Server initializes genesis lazily by registration ID. A lost unlinked credential cannot be recovered by device name. Offer linking before uninstall, account switch or last-session revocation.
- **Sign in with Apple.** Issue a single-use, five-minute challenge bound to purpose, installation and, for link or delete, the authenticated account. Use the returned nonce as the Apple request nonce. Exchange authorization code server-side. Verify identity token signature with trusted Apple keys, issuer, audience, expiry, nonce and subject consistency per [Apple verification](https://developer.apple.com/documentation/signinwithapple/verifying-a-user). Consume once and bind by provider and subject in a D1 unique transaction. Never match by email. Retain a protected revocation credential as required. A new sign-in creates a player if unbound. Link upgrades a guest in place. On collision, leave both accounts intact, return accountExists without save data, and offer separate sign-in with a new challenge. No economic transfer. A linked profile cannot link a second Apple identity. Reauthentication issues a single-purpose deletion proof valid five minutes.
- **Credentials.** Issue opaque random access and rotating refresh tokens with 15-minute and 30-day lifetimes. Store only digests outside encrypted, short-lived retry envelopes. Rotation atomically replaces the pair. The exact previous token with the same key and body may recover its result for ten minutes. Otherwise reuse revokes that family. Serialize refresh per device. Revocation or refresh expiry leaves local play intact. A linked user signs in again. A guest with a valid refresh may renew before expiry. After a guest credential expires, is revoked or is missing on a new phone, the app registers a new guest and continues from its [signed save](../machine/machine-design.md#continuing-from-a-signed-save). A guest that never confirmed a save uploads its complete local history instead.
- **Device control.** Use a D1 primary lookup for active session, device, player and account epoch. Record session revocation there, then fence the session at the object before reporting success. Until this finishes return a pending job. Newly authenticated calls fail immediately after revocation. A previously admitted transaction can finish before the fence. Check fences at final commit for long jobs. List device labels and last contact only to the owner. An old token or stale account epoch cannot recreate a player.
- **Deletion.** Require step-up via Apple for linked accounts or proof of current guest refresh for guests plus explicit confirmation. In a D1 batch mark deleting, revoke current sessions, block new sessions and claims, withdraw the player from [seasonal standings](../seasons/seasons-design.md#deleted-players), persist a tombstone and enqueue cleanup. The device creates the 256-bit status secret and includes it in the request. Store only its digest, the request key digest and the request body digest with the deletion record. Return the deletionId. Status lookup uses only that ID and secret. Fence the object, revoke credentials including Apple authorization, cancel work, erase online data and propagate erasure to derived tables and recovery media. Retry individual obligations until verified. Keep the permanent fence separate from any new registration. Deleting a cloud save never remotely erases an unreachable phone. On next contact quarantine it and offer explicit local erasure. Do not automatically reupload.
- **Lost deletion receipt.** Acceptance revokes the session, so an ordinary retry could not authenticate. POST /v1/account/deletion therefore has one exception. Without a valid session, a request matching both the stored key digest and the stored body digest returns the original deletionId. The body carries the original deletion proof or refresh token and the status secret. This path performs no write, starts no deletion, renews no credential and discloses no account detail. The proof's five-minute lifetime limits new deletions and does not limit this lookup. Any mismatch returns the same 401. Apply the public IP limit. Keep the lookup and status until 90 days after erasure completes, then remove the record. Both requests return 401 after that. If the device still has a valid session and no deletion is recorded, the request never took effect. Reauthenticate and confirm again.

## App download evidence

Verify the app transaction signed by Apple. The upload also carries the device verification ID that StoreKit gives the app, because the signed value can only be checked against it. Check its certificate chain and signature, bundle identifier, production app ID, environment and device verification value. Return only the [original purchase date](https://developer.apple.com/documentation/storekit/apptransaction/originalpurchasedate), which also exists for free apps and does not change after a reinstall. Store the resulting limit date with the registration and discard the signed payload. This evidence limits elapsed time. It does not identify a player or grant anything. Without it, the [first upload](../machine/machine-design.md#long-histories-and-skew) can only be limited to the registration time.

Apple's sandbox always reports a date in 2013, so it cannot test this limit. In development and staging, use the registration time minus 30 days instead. Test production dates with recorded, redacted fixtures. Apple reviews apps in its sandbox. In production, accept a sandbox transaction that passes every check except app ID and environment, with a start limit of 24 hours before registration, so a reviewer can sync and nobody gains more than a day.

## Failure handling

Use [problem details](https://www.rfc-editor.org/rfc/rfc9457) with stable code, status, title, requestId and safe optional details. A missing or invalid credential gets 401, a forbidden operation 403, an inaccessible resource 404, stale position or compatibility 409, expired cursor or archive 410, invalid domain input 422. A bad request gets 400, oversize 413 and wrong media 415. On 401 refresh once. For 429, 503, ambiguous transport failures or 5xx, honor Retry-After and exponential full jitter from one to 60 seconds. Persist retries across process death. Never retry a user choice against a different position. New IDs cannot bypass an unresolved mutation. Public limits start at 10 registrations or challenges per IP per minute, 120 authenticated requests per player per minute and 2,048 submitted decisions per player per minute. Apply an additional 20 sensitive actions per account per hour, counting sign-in links, session revocations, account deletions and restores, 30 operator writes per operator per minute and provider backpressure by verified source. Throttle uploads with 429 and retain progress. Outages leave login optional for solo play.

### Problem codes

| Status | Codes |
|---|---|
| 400 | badInput |
| 401 | unauthorized |
| 403 | forbidden, disabled |
| 404 | notFound |
| 409 | stalePosition, staleComparison, keyReuse, gap, busy, conflict, accountExists, ownershipMismatch, seasonClosed, unsupportedVersion, retired, recoveryHold, downloadProofRequired |
| 410 | expired |
| 413 | tooLarge |
| 415 | mediaType |
| 422 | illegalAction |
| 429 | throttled |
| 500 | internalFault |
| 503 | unavailable |

A clock difference or a divergent save is a comparison, not a problem response. The upload returns the review status with its conflict ID.

## Decisions & Alternatives

| Decision | Chosen | Alternatives considered | Rationale |
|---|---|---|---|
| Identity | Guest plus optional Apple link | Login before play or email merge | Anonymous starts and deliberate recovery coexist. |
| Authorization | Opaque sessions with primary checks and object fences | Long-lived stateless bearer | Revocation and deletion have a precise boundary. |
| Lost deletion receipt | Exact-match retry with a secret the device created | Keep the session alive until acknowledgment, or store a recoverable server secret | Revocation stays immediate and the server holds only digests. |

## Open Questions & Future Decisions

Production Apple identifiers and service domains are deployment inputs. Confirm during the test phase that Apple's signed data can be verified inside a Worker within its CPU budget. Review guest recovery UX and regional retention before production.

## Relies on

- [Content · Distribution](../content/content-design.md#distribution) (CAT-DIST-001, CAT-DIST-006) — Obtains compatibility metadata and cache policy. Pinned by `worker/test/access.test.ts › every response has a request ID and server time, and only catalogs may be cached`.
- [Machine · Continuing from a signed save](../machine/machine-design.md#continuing-from-a-signed-save) (MCH-SEED-001, MCH-SEED-003) — Keeps a returning guest's progress without reopening the old profile. Pinned by `worker/test/access.test.ts › a signed save brings progress to a new guest without opening the old profile`.
- [Seasons · Deleted players](../seasons/seasons-design.md#deleted-players) (SEA-DEL-001, SEA-DEL-002) — Withdraws enrollments in the deletion batch. Unpinned.

## References

[High-level design](../../high-level-design.md) · The API’s responsibilities and Operate and recover by player.
