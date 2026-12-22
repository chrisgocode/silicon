# Protocol v1

The only public inputs in the local prototype are a sync and a typed intent. The app never submits a save, a rate, a balance, a price or a duration. The local demo binds to 127.0.0.1 port 8181. Its fixed Authorization header is a development marker. Production must replace it with verified identity.

## Sync

```sh
curl -sS -X POST http://127.0.0.1:8181/v1/sync \
  -H 'Authorization: Bearer local-demo' -H 'Content-Type: application/json' -d '{}'
```

This creates the demo machine if missing, credits elapsed time and advances its checkpoint. A sync changes no purchase revision. It is a POST because it can persist progress.

```json
{
  "outcome": "synced",
  "machine": {
    "ruleset": 1, "asOf": 1800000000, "revision": 0,
    "operations": 0, "cycles": 100, "cores": 1, "memory": 1,
    "boostEnds": 0, "readyAt": 0
  }
}
```

Timestamps are whole Unix seconds. A revision counts accepted decisions. A sync at the same revision may have a later asOf value. The demo serializes requests. A future concurrent transport should accept snapshots in lexicographic order of (revision, asOf) within an account.

## Command

```sh
curl -sS -X POST http://127.0.0.1:8181/v1/commands \
  -H 'Authorization: Bearer local-demo' -H 'Content-Type: application/json' \
  -d '{"id":"2666F548-5052-45DA-824A-3F717A5403A5","expectedRevision":0,"action":"addCore"}'
```

Use the last confirmed revision. Use one UUID per deliberate action. Reuse the entire request unchanged if its outcome is uncertain. The sample assumes a new machine. Repeating it after success demonstrates a duplicate receipt.

| Action | Rule |
|---|---|
| `addCore` | Spend 40 × current core level squared. Add one core |
| `addMemory` | Spend 30 × current memory level squared. Add one memory bank |
| `overclock` | Start a 10-second effect if 120 seconds have passed since the previous activation |

## Transaction order

1. Resolve the player from the session. Parse a typed command when applicable. Unknown fields are ignored. Malformed requests have no economic effect.
2. Begin a transaction. Lock the machine with [SELECT FOR UPDATE](https://www.postgresql.org/docs/current/explicit-locking.html). If absent, insert a default row with conflict handling and lock the resulting row.
3. After acquiring the lock read [clock_timestamp()](https://www.postgresql.org/docs/current/functions-datetime.html) from the database. This avoids starting a new settlement from a timestamp sampled before waiting on another request. Ignore backwards time.
4. Integrate elapsed time from the saved checkpoint. Resolve the (player, command UUID) receipt **before** comparing revisions. A retry of a successful command must succeed even though its original revision is now behind.
5. For a new UUID, check revision, price, balance, level cap or cooldown. Apply at most one action and increment revision only on acceptance. Store the decision for both approval and denial. Store the changed machine in the same transaction.
6. Return a snapshot after commit. A duplicate returns current state and acknowledges the previous decision. A failed database write rolls back both records. Following a transport failure the client retains its pending request for recovery.

## Outcomes

| HTTP | Outcome | App behavior |
|---|---|---|
| 200 | synced, applied, duplicate | Accept snapshot, clear pending action |
| 409 | stale | Show new state and ask for a fresh decision |
| 409 | reusedID | Same ID with different action or revision. Clear pending and flag conflict |
| 422 | insufficientCycles, cooling, maxLevel | Show the reason. A later deliberate attempt needs a new ID |
| 400 | Invalid command | Fix malformed input. No receipt is recorded |
| 401 | Missing or wrong local marker | Check the local configuration |
| 5xx or timeout | Unknown outcome | Reconnect with the same command ID |

A replay of a rejected command returns its original rejection alongside the current machine. A rejected or duplicate request may still settle ordinary idle income. The receipt table currently keeps every decision. Before public deployment bound storage and define a receipt retention horizon longer than the retry window. A stale revision alone cannot protect a previously denied request if the machine revision is unchanged. Preserve denial tombstones or enforce server-issued expiry before pruning.

## Extending the contract

Add a typed `buyLevels` command with a maximum spend and a quantity bound before supporting rapid purchases. The server quotes the entire sequence at one revision. Never forward one HTTP request per simulated worker or per frame. Add version negotiation before incompatible fields or rules ship. For paid purchases and forwarded delivery use durable unique transaction IDs independent of gameplay retries.
