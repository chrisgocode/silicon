# Commerce · Requirements

Requirements for the [commerce design](commerce-design.md). “The commerce service” means the Worker code that verifies App Store purchases and grants account benefits. The store is disabled for the first release, so only the first requirement is active.

## Availability

- [ ] **COM-OFF-001**: While store commerce is disabled, the commerce service shall reject purchase evidence with the disabled code and grant nothing.
- [D] **COM-OFF-002**: Where store commerce is enabled, the commerce service shall sell only products on its verified allowlist to linked accounts.
- [D] **COM-OFF-003**: Where store commerce is enabled, the commerce service shall grant no Cycles, Operations, production bonus or ranked advantage.

## Verifying purchases

- [D] **COM-VER-001**: When a device submits a signed StoreKit transaction, the commerce service shall verify its certificate chain, signature, app, environment, product, account token, transaction IDs, ownership type and revocation status before granting a benefit.
- [D] **COM-VER-002**: If a StoreKit transaction belongs to another account or uses Family Sharing, then the commerce service shall reject it without revealing the other account.
- [D] **COM-VER-003**: If StoreKit evidence is incomplete or contradictory, then the commerce service shall check Apple's transaction history before changing the benefit.
- [D] **COM-VER-004**: When the same StoreKit transaction is submitted more than once, the commerce service shall record it once.

## Benefits and refunds

- [D] **COM-GRANT-001**: While an account owns at least one valid purchase lineage for a product, the commerce service shall keep that product's benefit active.
- [D] **COM-GRANT-002**: When Apple reports a refund, revocation or reinstatement, the commerce service shall change only the named purchase lineage and then recalculate the benefit.
- [D] **COM-GRANT-003**: When a delayed refund names an older lineage while a newer lineage is valid, the commerce service shall keep the benefit active.
- [D] **COM-GRANT-004**: When a refund arrives before its purchase, the commerce service shall record the lineage as revoked and keep it revoked when the older purchase arrives.
- [D] **COM-GRANT-005**: If a benefit delivery repeats or has an older version, then the player object shall leave the current benefit unchanged.
- [D] **COM-GRANT-006**: When a verified purchase is durably granted or reversed, the app shall finish its StoreKit transaction.
- [D] **COM-GRANT-007**: While a verified purchase is not durably granted or reversed, the app shall keep its StoreKit transaction unfinished and show the benefit as pending.
- [D] **COM-GRANT-008**: When a player requests benefits, the commerce service shall page each benefit's product, version and pending, active or revoked status.
- [D] **COM-GRANT-009**: When a player restores purchases on the same linked account, the commerce service shall restore valid benefits without creating duplicates.

## Apple notifications

- [D] **COM-APPLE-001**: When a valid App Store notification arrives, the commerce service shall store its ID and required work before returning 200.
- [D] **COM-APPLE-002**: When a stored App Store notification arrives again, the commerce service shall return 200 without repeating its effect.
- [D] **COM-APPLE-003**: If an App Store notification fails verification, then the commerce service shall return 400 and make no change.
- [D] **COM-APPLE-004**: If an App Store notification cannot be stored or verified temporarily, then the commerce service shall return 503.
- [D] **COM-APPLE-005**: The commerce service shall reconcile stored purchases with Apple's records once a day.
- [D] **COM-APPLE-006**: If an App Store event belongs to a deleted account, then the commerce service shall not recreate that account.
