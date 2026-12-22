---
parent: high-level-design
prefix: COM
---

# Store evidence and account benefits

## Context and design philosophy

Commerce is disabled for the first engineering proof. If enabled, begin with a restorable cosmetic non-consumable on a linked account. Defer paid Cycles, subscriptions and timed production buffs until liability, expiry and reversal behavior have their own review. Every benefit is an independent account record.

## Verification

After sign-in return a server-generated appAccountToken UUID. The native StoreKit purchase attaches it. Persist unfinished verified transactions locally and submit the signed transaction. A user cancellation creates no grant. A pending approval stays pending. The app also listens for transaction updates across relaunch and can resubmit current entitlements after restore.

The Worker verifies Apple signed data with a supported verifier and trusted Apple roots. Check chain, signature, bundle, environment, production app ID where present, product allowlist, account token, transaction and original identifiers, ownership type and revocation. Reject unbound, family-shared or wrong-account claims for the initial product. A 409 ownership dispute has no other account details. Route unsupported or missing account evidence to review. On uncertain or conflicting lifecycle evidence reconcile against Apple server history before changing a right. Never accept a boolean or amount asserted by the app.

## Grant lifecycle

D1 reserves (environment, transactionId) once. Enforce one owner per original purchase lineage and product. In the same transaction insert verified evidence metadata, update that lineage, recompute the desired benefit and insert a pending delivery if it changed. Use a stable grant ID per account and product. The desired benefit is active while at least one lineage owned by that account for that product is in good standing. Otherwise it is revoked. Advance the benefit version only when the desired state changes. Delivery sets desired state for that ID and version in the object alongside a receipt. Repeated or older delivery is a no-op. Advance D1 fulfillment only after acknowledgment. A timeout leaves a repairable pending record. Return 202 until delivered or definitively reversed. Finish StoreKit only after durable fulfillment or a verified terminal reversal. On retry fetch the current status via benefits and resubmit identical evidence if needed.

The [Apple notification endpoint](https://developer.apple.com/documentation/appstoreservernotifications/receiving-app-store-server-notifications) validates signedPayload and embedded signed records independently. Persist notification UUID and reconciliation work before 200. Duplicates acknowledge previous storage. Invalid messages get 400, temporary verification or storage failures get 503. Unknown valid types are recorded for reconciliation without granting. Reconcile daily and on restore.

**Refunds follow the lineage.** A refund, revocation or reinstatement changes only the lineage named by its verified original transaction identifier. Then recompute the benefit. A refund that arrives before its purchase creates a revoked lineage, and later delivery of that older purchase cannot reactivate it. Only fresh provider evidence for the same lineage can reinstate it. If a second purchase reuses an original identifier, reconcile with Apple's history before changing the lineage.

For example, a player buys a cosmetic as lineage A, receives a refund and buys it again as lineage B. A delayed or repeated refund for A leaves B in good standing, so the cosmetic stays active. A later refund for B revokes it.

Compare provider facts and reconcile ambiguous ordering instead of ordering by arrival.

## Offline and recovery

Cache confirmed cosmetics offline and refresh on reconnect. No offline grant or competitive benefit. A reversible cosmetic disappears after confirmation of reversal. A cloud save replacement overlays the latest ledger immediately. Store restoration can re-establish verified ownership on a new device for the same linked account. A deleted account cannot be reopened by callback. Quarantine unresolved purchases for support with minimal transaction references and no account disclosure.

## Decisions & Alternatives

| Decision | Chosen | Alternatives considered | Rationale |
|---|---|---|---|
| Launch scope | Optional cosmetic only | Spendable currency | Refunds remain reversible without replaying a purchase chain. |
| Refund scope | Purchase lineage, with ownership derived from all lineages | One revocation flag on the shared grant | A late refund for an old purchase cannot remove a newer paid one. |
| Delivery | Versioned desired state | Increment on callback | Out-of-order notifications and restore cannot double a benefit. |

## Open Questions & Future Decisions

Production product identifiers, StoreKit commercial terms and verifier compatibility on Workers need a release decision. Leave the endpoint disabled until these checks pass.

## Relies on

- [Access · Identity lifecycle](../access/access-design.md#identity-lifecycle) (ACC-APPLE-006, ACC-DEL-011) — Uses linked ownership and deletion state. Unpinned.
- [Machine · Divergence and archives](../machine/machine-design.md#divergence-and-archives) (MCH-ARCH-006) — Keeps benefits independent of solo generations. Unpinned.

## References

[High-level design](../../high-level-design.md) · The trust boundary and [StoreKit transaction evidence](https://developer.apple.com/documentation/storekit/transaction).
