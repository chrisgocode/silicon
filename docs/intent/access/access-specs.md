# Access · Requirements

Requirements for the [access design](access-design.md) and its [OpenAPI contract](openapi.yaml). “The Worker” means the public Cloudflare entry point.

## HTTP contract

- [x] **ACC-HTTP-001**: The Worker shall accept only requests that match a host, path, method and body schema in the OpenAPI contract.
- [x] **ACC-HTTP-002**: If a request body contains a duplicate key, unknown field or invalid number, then the Worker shall return 400 before calling another module.
- [x] **ACC-HTTP-003**: If a decoded request body exceeds 256 KiB for a replay chunk or a catalog, 64 KiB for another player command, 16 KiB for sign-in or 512 KiB for an Apple store notification, then the Worker shall return 413.
- [x] **ACC-HTTP-004**: If a request body is compressed or is not JSON, then the Worker shall return 415.
- [x] **ACC-HTTP-005**: The Worker shall include a unique X-Request-Id in every response.
- [x] **ACC-HTTP-006**: The Worker shall return Cache-Control: no-store on every response except an immutable catalog.
- [x] **ACC-HTTP-007**: When a request fails, the Worker shall return problem details with a stable code, status, title and request ID.
- [x] **ACC-HTTP-008**: The Worker shall include no credential, player history or other account's data in a problem response.
- [x] **ACC-HTTP-009**: When a client requests a page without a limit, the Worker shall return at most 25 items.
- [x] **ACC-HTTP-010**: If a client requests a page limit above 100, then the Worker shall return 400.
- [x] **ACC-HTTP-011**: If a page cursor is older than 15 minutes, then the Worker shall return 410.
- [x] **ACC-HTTP-012**: If a page cursor was issued for a different player, route, filter or snapshot, then the Worker shall return 400.
- [x] **ACC-HTTP-013**: If a staff route is requested on the player host or a player route on the staff host, then the Worker shall return 404.
- [x] **ACC-HTTP-014**: When returning a problem code, the Worker shall use the HTTP status listed for that code under Problem codes in the access design.
- [x] **ACC-HTTP-015**: The Worker shall accept API requests only over HTTPS and shall not redirect a request that carries a credential.
- [x] **ACC-HTTP-016**: The Worker shall include its current time in the X-Server-Time header of every response.

## Repeated requests

- [x] **ACC-IDEM-001**: When a mutation that does not issue session tokens repeats with the same idempotency key, principal, route and body within 30 days, the Worker shall return the recorded outcome or existing job.
- [x] **ACC-IDEM-002**: If a mutation reuses an idempotency key with a different body, then the Worker shall return 409 keyReuse and make no change.
- [x] **ACC-IDEM-003**: When a repeated mutation is authenticated, the Worker shall apply current authorization before returning the recorded outcome.
- [x] **ACC-IDEM-004**: If a mutation other than an Apple store notification has no idempotency key, then the Worker shall return 400.
- [x] **ACC-IDEM-005**: When a mutation failed without accepting or changing anything, the Worker shall process a later identical request as new.

## Limits

- [x] **ACC-RATE-001**: If one IP address makes more than 10 guest registrations and Apple challenges combined in a minute, then the Worker shall return 429 with Retry-After.
- [x] **ACC-RATE-002**: If one player makes more than 120 authenticated requests in a minute, then the Worker shall return 429 with Retry-After.
- [x] **ACC-RATE-003**: If one player submits more than 2,048 decisions in a minute, then the Worker shall return 429 with Retry-After and preserve the upload cursor.
- [x] **ACC-RATE-004**: If one account makes more than 20 sign-in link, revoke, deletion or restore requests in an hour, then the Worker shall return 429 with Retry-After.

## Guests

- [x] **ACC-GUEST-001**: When an installation submits a new registration secret to POST /v1/guests, the Worker shall create one guest profile and return a session.
- [x] **ACC-GUEST-002**: When an installation repeats a guest registration within 10 minutes, the Worker shall return the same session response.
- [x] **ACC-GUEST-003**: When an installation repeats a guest registration after 10 minutes and before the first authenticated request, the Worker shall issue new credentials for the same guest profile.
- [x] **ACC-GUEST-004**: When a guest profile receives its first authenticated request, the Worker shall stop accepting its registration secret.
- [x] **ACC-GUEST-005**: If a caller supplies a player or device name as proof of ownership, then the Worker shall not grant access to a profile.

## Sign in with Apple

- [x] **ACC-APPLE-001**: When a client requests an Apple challenge, the Worker shall return a single-use nonce that expires after five minutes and is bound to its purpose and installation.
- [x] **ACC-APPLE-002**: If a link or deletion challenge is requested without a valid player session, then the Worker shall return 401.
- [x] **ACC-APPLE-003**: When Apple sign-in evidence is submitted, the Worker shall verify its signature, issuer, audience, expiry, nonce and subject before using it.
- [x] **ACC-APPLE-004**: If an Apple challenge has expired, has a different purpose or was already used outside the retry allowed by ACC-APPLE-009, then the Worker shall return 401 and create no session.
- [x] **ACC-APPLE-005**: When verified Apple evidence matches no profile during sign-in, the Worker shall create one profile bound to that Apple subject.
- [x] **ACC-APPLE-006**: When a guest links an Apple identity that has no profile, the Worker shall bind it to the existing guest profile without changing solo progress.
- [x] **ACC-APPLE-007**: If a guest links an Apple identity that already has a profile, then the Worker shall return 409 accountExists and leave both profiles unchanged.
- [x] **ACC-APPLE-008**: The Worker shall never match or merge profiles by email address.
- [x] **ACC-APPLE-009**: When a client repeats an identical successful sign-in or link request within 10 minutes, the Worker shall return the same session response.
- [x] **ACC-APPLE-010**: If a profile already linked to Apple submits a different Apple identity for linking, then the Worker shall return 409 conflict and change nothing.

## App download evidence

- [x] **ACC-APP-001**: When verifying a production app transaction, the Worker shall check Apple's certificate chain, signature, bundle ID, app ID, environment and device value before returning the original purchase date.
- [x] **ACC-APP-002**: If an app transaction fails any check in ACC-APP-001 other than the case in ACC-APP-005, then the Worker shall treat download evidence as missing.
- [x] **ACC-APP-003**: When app download evidence is accepted, the Worker shall store the date that limits the first upload and discard the signed payload.
- [x] **ACC-APP-004**: Where the environment is development or staging, the Worker shall use 30 days before registration in place of Apple's original purchase date.
- [x] **ACC-APP-005**: Where the environment is production, when an app transaction from Apple's sandbox passes every check in ACC-APP-001 except app ID and environment, the Worker shall use 24 hours before registration in place of the original purchase date.

## Sessions and devices

- [x] **ACC-SESS-001**: When issuing a session, the Worker shall return a random access token valid for 15 minutes and a random refresh token valid for 30 days.
- [x] **ACC-SESS-002**: The Worker shall store session tokens and registration secrets only as digests, except for an encrypted response kept for retry for at most 10 minutes.
- [x] **ACC-SESS-003**: When a client refreshes a session, the Worker shall replace both tokens in one operation.
- [x] **ACC-SESS-004**: When a client repeats the same refresh request within 10 minutes, the Worker shall return the same new tokens.
- [x] **ACC-SESS-005**: If a replaced refresh token is used outside the retry allowed by ACC-SESS-004, then the Worker shall revoke that session family.
- [x] **ACC-SESS-006**: When an owner revokes a session, the Worker shall reject every new request from it before reporting the revocation complete.
- [x] **ACC-SESS-007**: While a revoked session's fence is not yet installed in the player object, the Worker shall report the revocation as pending.
- [x] **ACC-SESS-008**: When an owner calls GET /v1/sessions, the Worker shall return only that owner's devices with their labels and last contact times.
- [x] **ACC-SESS-009**: The Worker shall select the player object only from the verified session and environment.

## Deleting an account

- [x] **ACC-DEL-001**: If a linked account's deletion request lacks an Apple reauthentication proof less than five minutes old, then the Worker shall return 403 and start no deletion.
- [x] **ACC-DEL-002**: If a guest's deletion request lacks its current refresh token, then the Worker shall return 403 and start no deletion.
- [x] **ACC-DEL-003**: When a deletion request is accepted, the Worker shall mark the account deleted, revoke its sessions, block new ones, store a tombstone and schedule cleanup in one D1 batch.
- [x] **ACC-DEL-004**: When a deletion request is accepted, the Worker shall store only digests of the status secret, request key and request body.
- [x] **ACC-DEL-005**: When a caller without a valid session repeats an accepted deletion with the identical key and body, the Worker shall return the original deletion ID and make no change.
- [x] **ACC-DEL-006**: If a caller without a valid session submits a deletion that does not match an accepted request, then the Worker shall return 401 without revealing whether an account exists.
- [x] **ACC-DEL-007**: When a caller presents a deletion ID and its status secret, the Worker shall return the current deletion status.
- [x] **ACC-DEL-008**: When 90 days have passed since erasure completed, the Worker shall remove the deletion lookup and return 401 for later status and retry requests.
- [x] **ACC-DEL-009**: When cleaning up a deleted account, the Worker shall revoke any linked Apple authorization and erase its player object, derived records and queued work within the period set by OPS-PRIV-003.
- [x] **ACC-DEL-010**: If one cleanup step for a deleted account fails, then the Worker shall retry that step and shall not report deletion complete.
- [x] **ACC-DEL-011**: If an old device, callback or restored backup presents data for a deleted account, then the Worker shall not recreate the account.
- [D] **ACC-DEL-012**: When a deletion request is accepted for a player with a season entry, the Worker shall apply SEA-DEL-001 or SEA-DEL-002 (removal from standings) in the same D1 batch as the deletion.
